-- Ça sert ce truc ?: which quests want an item, and where this character stands with each.
--
-- QuestieDB keeps quests → items; the reverse is built once in the background (BATCH quests
-- every TICK seconds) and saved with the QuestieDB version it came from, so it's rebuilt only
-- when QuestieDB changes. A quest wants an item through its item objectives, the items it needs
-- along the way (requiredSourceItems) or the item it hands over (sourceItemId). Nothing of
-- QuestieDB's is shipped: it's read through its public API on the player's machine.
--
-- Forever has quests QuestieDB doesn't know. Two more sources cover some: the client's own item
-- table (Data/Starts.lua) for items that begin a quest, and the quest log, whose item objectives
-- and quest items are remembered for every character of the same faction.

local _, ns = ...
local L = ns.L

local BATCH = 40
local TICK = 0.05
local ITEM_OBJECTIVES = 3        -- the item group in QuestieDB's objectives field
local REPEATABLE_FLAG = 1        -- in specialFlags
local CHAIN_DEPTH = 5            -- prerequisites followed to tie two quests into one chain
local BIND_QUEST = 4
local GetItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo

ns.ACTIVE, ns.AHEAD, ns.REPEATABLE, ns.DONE, ns.OTHER = "active", "ahead", "repeatable", "done", "other"
local RANK = { active = 1, ahead = 2, repeatable = 3, done = 4, other = 5 }

local function Table(t) if type(t) == "table" then return t end return {} end

-----------------------------
-- The index: item → quests
-----------------------------
local index            -- [itemID] = { questID, ... }, nil until ready

function ns.QuestIndexReady() return index ~= nil end

local function Note(items, itemID, questID)
    if type(itemID) ~= "number" or itemID <= 0 then return end
    local quests = items[itemID]
    if not quests then
        items[itemID] = { questID }
        return
    end
    for _, known in ipairs(quests) do
        if known == questID then return end
    end
    quests[#quests + 1] = questID
end

local function IndexQuest(db, items, questID)
    local objectives = db.Quest.Get(questID, "objectives")
    for _, entry in ipairs(type(objectives) == "table" and type(objectives[ITEM_OBJECTIVES]) == "table" and objectives[ITEM_OBJECTIVES] or {}) do
        Note(items, type(entry) == "table" and entry[1] or entry, questID)
    end
    local needed = db.Quest.Get(questID, "requiredSourceItems")
    for _, itemID in ipairs(type(needed) == "table" and needed or {}) do Note(items, itemID, questID) end
    Note(items, db.Quest.Get(questID, "sourceItemId"), questID)
end

local function DataVersion(db)
    local addon = db.addonName or "QuestieDB"
    local meta = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    return table.concat({ meta(addon, "Version") or "?", meta(addon, "X-BUILD-COMMIT") or "?", meta(addon, "X-Flavor") or "?" }, "/")
end

function ns.StartQuestIndex()
    local db = ns.QuestieDB()
    if not db then return end
    local version = DataVersion(db)
    local saved = ns.DB().questIndex
    if type(saved) == "table" and saved.version == version and type(saved.items) == "table" then
        index = saved.items
        return
    end
    local ids, at, items = db.Quest.GetAllIds(), 1, {}
    C_Timer.NewTicker(TICK, function(ticker)
        for _ = 1, BATCH do
            local questID = ids[at]
            if not questID then
                ticker:Cancel()
                index = items
                ns.DB().questIndex = { version = version, items = items }
                return
            end
            at = at + 1
            IndexQuest(db, items, questID)
        end
    end)
end

-----------------------------
-- The quest log
-----------------------------
local wantedByName     -- [item name] = { questID, name, level }; nil once the log has changed
local wantedByID       -- [itemID] = the same, for the item a quest hands over to use

-- "Name: 3/8" or "3/8 Name". French writes "Name : 3/8" with a no-break space before the colon,
-- which %s doesn't match, so both kinds are trimmed too.
local OBJECTIVE_FORMS = { "^(.-): %d+/%d+$", "^%d+/%d+ (.+)$" }
local NBSP = { "\194\160", "\226\128\175" }

local function Trim(text)
    local before
    repeat
        before = text
        text = text:match("^(.-)%s*$")
        for _, space in ipairs(NBSP) do
            if text:sub(-#space) == space then text = text:sub(1, -#space - 1) end
        end
    until text == before
    return text
end

local function ObjectiveItem(text)
    for _, form in ipairs(OBJECTIVE_FORMS) do
        local name = text:match(form)
        if name then return Trim(name) end
    end
end

-- One quest log line as (questID, title, level), nil for a zone header. Older clients only have
-- GetQuestLogTitle.
local function LogLine(i)
    if C_QuestLog.GetInfo then
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader then return info.questID, info.title, info.level end
    elseif GetQuestLogTitle then
        local title, level, _, header, _, _, _, questID = GetQuestLogTitle(i)
        if not header then return questID, title, level end
    end
end

local function ReadLog()
    wantedByName, wantedByID = {}, {}
    local count = C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries()
        or GetNumQuestLogEntries and GetNumQuestLogEntries() or 0
    for i = 1, count do
        local questID, title, level = LogLine(i)
        if questID then
            local quest = { questID = questID, name = title, level = level }
            local link = GetQuestLogSpecialItemInfo and GetQuestLogSpecialItemInfo(i)
            local usedID = type(link) == "string" and not ns.IsSecret(link) and tonumber(link:match("item:(%d+)"))
            if usedID then wantedByID[usedID] = quest end
            for _, objective in ipairs(C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(questID) or {}) do
                if objective.type == "item" and type(objective.text) == "string" and not ns.IsSecret(objective.text) then
                    local name = ObjectiveItem(objective.text)
                    if name and name ~= "" then wantedByName[name] = quest end
                end
            end
        end
    end
end

local logWatch = CreateFrame("Frame")
for _, event in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE" }) do
    logWatch:RegisterEvent(event)
end
logWatch:SetScript("OnEvent", function() wantedByName = nil end)

-- Quests a quest log has shown asking for the item, minus those in `known`: remembered per item.
local function Learned(itemID, known)
    if not wantedByName then ReadLog() end
    local learned = ns.DB().learnedQuests
    local name = GetItemInfo(itemID)
    local quest = wantedByID[itemID] or (name and wantedByName[name])
    if quest and not known[quest.questID] then
        learned[itemID] = learned[itemID] or {}
        learned[itemID][quest.questID] = { name = quest.name, level = quest.level, faction = ns.me.faction }
    end
    return learned[itemID]
end

-----------------------------
-- One quest, for this character
-----------------------------
local function Bit(mask, bit) return mask % (2 * bit) >= bit end

local function Complete(questID)
    if C_QuestLog.IsComplete then return C_QuestLog.IsComplete(questID) == true end
    local i = GetQuestLogIndexByID and GetQuestLogIndexByID(questID)
    if not i or i == 0 or not GetQuestLogTitle then return false end
    local done = select(6, GetQuestLogTitle(i))
    return done == 1 or done == true
end

-- Race masks that mean a whole faction (original and Burning Crusade races); other masks are
-- read bit by bit, Forever's Skyborne included.
local ALLIANCE_MASKS, HORDE_MASKS = { [77] = true, [1101] = true }, { [178] = true, [690] = true }
local ALLIANCE_BITS = { 1, 4, 8, 64, 1024, 2 ^ 32 }
local HORDE_BITS = { 2, 16, 32, 128, 512, 2 ^ 33 }
local CLASSES = 13
local CLASS_NAMES_MAX = 2

local function AnyBit(mask, bits)
    for _, bit in ipairs(bits) do
        if Bit(mask, bit) then return true end
    end
    return false
end

-- Why this character can't take a quest ("a Horde quest", "a Warrior quest"), or nil.
local function Barrier(races, classes)
    local me = ns.me
    if classes and classes ~= 0 and not Bit(classes, me.classBit) then
        local names = {}
        for c = 1, CLASSES do
            if Bit(classes, 2 ^ (c - 1)) then names[#names + 1] = GetClassInfo(c) end
        end
        if #names == 0 or #names > CLASS_NAMES_MAX then return L["a quest for other classes"] end
        return L["a %s quest"]:format(table.concat(names, "/"))
    end
    if not races or races == 0 then return nil end
    if ALLIANCE_MASKS[races] then return me.faction ~= "Alliance" and L["an Alliance quest"] or nil end
    if HORDE_MASKS[races] then return me.faction ~= "Horde" and L["a Horde quest"] or nil end
    if Bit(races, me.raceBit) then return nil end
    local alliance, horde = AnyBit(races, ALLIANCE_BITS), AnyBit(races, HORDE_BITS)
    if alliance and not horde and me.faction ~= "Alliance" then return L["an Alliance quest"] end
    if horde and not alliance and me.faction ~= "Horde" then return L["a Horde quest"] end
    return L["a quest for other races"]
end

local function Prerequisites(db, questID)
    local list = {}
    for _, field in ipairs({ "preQuestSingle", "preQuestGroup" }) do
        for _, id in ipairs(Table(db.Quest.Get(questID, field))) do
            if id > 0 then list[#list + 1] = id end   -- negative: a quest that must NOT be done
        end
    end
    return list
end

local FIELDS = { "name", "questLevel", "requiredLevel", "requiredRaces", "requiredClasses", "specialFlags" }

local function FromQuestie(db, questID, starts)
    local values = db.Quest.GetAll(questID, FIELDS)
    if not values or not values[1] then return nil end
    local name, questLevel, requiredLevel, races, classes, flags = unpack(values, 1, 6)
    local barrier = Barrier(races, classes)
    local status
    if C_QuestLog.IsOnQuest(questID) then status = ns.ACTIVE
    elseif barrier then status = ns.OTHER
    elseif flags and Bit(flags, REPEATABLE_FLAG) then status = ns.REPEATABLE
    elseif C_QuestLog.IsQuestFlaggedCompleted(questID) then status = ns.DONE
    else status = ns.AHEAD end
    local begun = false
    for _, earlier in ipairs(Prerequisites(db, questID)) do
        if C_QuestLog.IsQuestFlaggedCompleted(earlier) then begun = true break end
    end
    return {
        questID = questID, name = name, status = status, starts = starts, begun = begun,
        level = requiredLevel or 0,                                      -- when it opens
        questLevel = questLevel and questLevel > 0 and questLevel or nil, -- as the log shows it
        ready = status == ns.ACTIVE and Complete(questID),
        barrier = status == ns.OTHER and barrier or nil,
    }
end

-- A quest only the client knows of (an item begins it): its title, and whether it's done.
local function FromClient(questID)
    local status = C_QuestLog.IsOnQuest(questID) and ns.ACTIVE
        or C_QuestLog.IsQuestFlaggedCompleted(questID) and ns.DONE or ns.AHEAD
    local title = C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questID)
    return { questID = questID, name = title ~= "" and title or L["a quest"], level = 0, status = status,
        starts = true, ready = status == ns.ACTIVE and Complete(questID) }
end

-- A quest seen in a quest log. One seen by the other faction says nothing for this character.
local function FromLog(questID, seen)
    local status
    if C_QuestLog.IsOnQuest(questID) then status = ns.ACTIVE
    elseif seen.faction ~= ns.me.faction then return nil
    elseif C_QuestLog.IsQuestFlaggedCompleted(questID) then status = ns.DONE
    else status = ns.AHEAD end
    return { questID = questID, name = seen.name or L["a quest"], level = 0, status = status,
        questLevel = seen.level and seen.level > 0 and seen.level or nil,
        ready = status == ns.ACTIVE and Complete(questID) }
end

-----------------------------
-- An item's quests
-----------------------------
local function Follows(db, later, earlier, depth)
    for _, id in ipairs(Prerequisites(db, later)) do
        if id == earlier or (depth > 1 and Follows(db, id, earlier, depth - 1)) then return true end
    end
    return false
end

-- Uses of one quest line share a chain number: same name, or one leads to the other.
local function Chains(db, uses)
    local count = 0
    for i, use in ipairs(uses) do
        for j = 1, i - 1 do
            local other = uses[j]
            if other.name == use.name or Follows(db, use.questID, other.questID, CHAIN_DEPTH)
                or Follows(db, other.questID, use.questID, CHAIN_DEPTH) then
                use.chain = other.chain
                break
            end
        end
        if not use.chain then
            count = count + 1
            use.chain = count
        end
    end
end

local cache = {}   -- [itemID] = uses, or false for none

-- Every quest tied to the item, most useful first, or nil (none known, or the index isn't ready:
-- not knowing is never the same as no use).
function ns.QuestUses(itemID)
    local hit = cache[itemID]
    if hit ~= nil then return hit or nil end
    local db = ns.QuestieDB()
    if not (ns.me and db and index) then return nil end

    local uses, seen = {}, {}
    local function Add(use) if use then uses[#uses + 1] = use end end
    for _, questID in ipairs(index[itemID] or {}) do
        seen[questID] = true
        Add(FromQuestie(db, questID, false))
    end
    local starts = db.Item.Get(itemID, "startQuest")
    if not starts or starts == 0 then starts = ns.STARTS_QUEST[itemID] end
    if starts and starts ~= 0 and not seen[starts] then
        seen[starts] = true
        Add(FromQuestie(db, starts, true) or FromClient(starts))
    end
    for questID, quest in pairs(Learned(itemID, seen) or {}) do
        if not seen[questID] then Add(FromLog(questID, quest)) end
    end
    table.sort(uses, function(a, b)
        if RANK[a.status] ~= RANK[b.status] then return RANK[a.status] < RANK[b.status] end
        return a.level < b.level
    end)
    Chains(db, uses)
    cache[itemID] = #uses > 0 and uses or false
    return cache[itemID] or nil
end

-- Statuses change with the log: the cache goes with it.
logWatch:HookScript("OnEvent", function() wipe(cache) end)

-- A quest in the log wants the item, and the game doesn't already ring it in gold (it does so
-- for items bound to a quest; that it follows the binding is read off the bags, not the code).
function ns.WantedInLog(itemID)
    if ns.IsSecret(itemID) then return false end
    if select(14, GetItemInfo(itemID)) == BIND_QUEST then return false end
    for _, use in ipairs(ns.QuestUses(itemID) or {}) do
        if use.status == ns.ACTIVE then return true end
    end
    return false
end
