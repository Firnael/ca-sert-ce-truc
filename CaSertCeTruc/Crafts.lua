-- Ça sert ce truc ?: which professions use an item, and what this character knows of them.
--
-- Data/Reagents.lua (the client's recipe tables) says which recipes use each item, with no help
-- from the player. A profession window, read each time one opens and kept per character, adds
-- what the tables can't: the recipes this character has learned and whether they still raise
-- the skill. Every character's professions are kept on the account, so an item can be "for your
-- alt's Tailoring" (same faction only: items can't be mailed across).

local _, ns = ...

local TRADE_GOODS = Enum.ItemClass and Enum.ItemClass.Tradegoods or 7
local TRIVIAL = 3                                              -- difficulty that no longer gives skill
local SECONDARY = { [129] = true, [185] = true, [356] = true } -- First Aid, Cooking, Fishing
local KNOWN_FOR = 10                                           -- seconds the profession list is trusted
local DIFFICULTY = { optimal = 0, medium = 1, easy = 2, trivial = 3 } -- the old window's words

local GetItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
local GetItemInfoInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant

-----------------------------
-- Names
-----------------------------
local names   -- [skillLine] = name in the client's language

local function Names()
    if not names then
        names = {}
        local display = C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName
        for skillLine, english in pairs(ns.PROFESSION_NAMES) do
            local name = display and display(skillLine)
            names[skillLine] = (name and name ~= "") and name or english
        end
    end
    return names
end

function ns.ProfessionName(skillLine) return Names()[skillLine] or UNKNOWN end

function ns.ProfessionByName(name)
    for skillLine, known in pairs(Names()) do
        if known == name then return skillLine end
    end
end

function ns.IsSecondary(skillLine) return SECONDARY[skillLine] == true end

-----------------------------
-- Profession windows
-----------------------------
-- Adds one recipe's use of an item: learned or not, and whether it still gives skill. The
-- example kept is the recipe most worth naming: one giving skill, then any learned, then not.
local function Count(record, itemID, recipe, learned, skillUp)
    if type(itemID) ~= "number" then return end
    local use = record[itemID]
    if not use then
        use = { known = 0, skillUps = 0, unlearned = 0 }
        record[itemID] = use
    end
    if learned then
        use.known = use.known + 1
        if skillUp then use.skillUps = use.skillUps + 1 end
    else
        use.unlearned = use.unlearned + 1
    end
    local worth = learned and (skillUp and 3 or 2) or 1
    if worth > (use.worth or 0) then use.example, use.worth = recipe, worth end
end

-- Notes a learned recipe and its difficulty; true when the recipe is one Data/Reagents.lua knows
-- (the window and the data number recipes alike).
local function Learned(spellID, difficulty)
    if not spellID then return false end
    ns.CharDB().learned[spellID] = difficulty or true
    return ns.RECIPES[spellID] ~= nil
end

local function SpellOfLink(link)
    return link and tonumber(link:match("enchant:(%d+)") or link:match("spell:(%d+)"))
end

-- The modern recipe API. Returns (profession id or name, record, learned recipes read).
local function ReadModern()
    local ui = C_TradeSkillUI
    if not (ui and ui.GetAllRecipeIDs and ui.GetRecipeInfo and ui.GetRecipeSchematic and ui.GetBaseProfessionInfo) then return end
    if (ui.IsTradeSkillLinked and ui.IsTradeSkillLinked()) or (ui.IsTradeSkillGuild and ui.IsTradeSkillGuild()) then return end
    local profession, ids = ui.GetBaseProfessionInfo(), ui.GetAllRecipeIDs()
    if not (profession and profession.professionName and ids and #ids > 0) then return end
    local record, read = {}, false
    for _, id in ipairs(ids) do
        local info = ui.GetRecipeInfo(id)
        if info and info.learned and Learned(id, info.relativeDifficulty) then read = true end
        local schematic = info and ui.GetRecipeSchematic(id, false)
        local skillUp = info and info.relativeDifficulty ~= nil and info.relativeDifficulty < TRIVIAL
        for _, slot in ipairs(schematic and schematic.reagentSlotSchematics or {}) do
            for _, reagent in ipairs(slot.reagents or {}) do
                Count(record, reagent.itemID, info.name, info.learned == true, skillUp)
            end
        end
    end
    return profession.professionID or profession.professionName, record, read
end

-- The original Classic windows: the trade skill window, and the craft window older clients use
-- for Enchanting (and hunters for pet training, which is no profession). Both list learned
-- recipes only.
local function ReadOld(api)
    if not api then return end
    local name = api.line()
    local count = api.count()
    if not name or name == "UNKNOWN" or count == 0 or (api.profession and not ns.ProfessionByName(name)) then return end
    local record, read = {}, false
    for i = 1, count do
        local recipe, difficulty = api.info(i)
        if recipe and difficulty ~= "header" then
            if Learned(SpellOfLink(api.link and api.link(i)), DIFFICULTY[difficulty]) then read = true end
            for r = 1, api.reagents(i) do
                local link = api.reagent(i, r)
                Count(record, link and tonumber(link:match("item:(%d+)")), recipe, true, difficulty ~= "trivial")
            end
        end
    end
    return name, record, read
end

local TRADE = GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillLine and GetTradeSkillReagentItemLink and {
    line = GetTradeSkillLine, count = GetNumTradeSkills, link = GetTradeSkillRecipeLink,
    info = function(i) local recipe, difficulty = GetTradeSkillInfo(i) return recipe, difficulty end,
    reagents = GetTradeSkillNumReagents, reagent = GetTradeSkillReagentItemLink,
    linked = IsTradeSkillLinked,
}
local CRAFT = GetNumCrafts and GetCraftInfo and GetCraftDisplaySkillLine and GetCraftReagentItemLink and {
    line = GetCraftDisplaySkillLine, count = GetNumCrafts, link = GetCraftItemLink, profession = true,
    info = function(i) local recipe, _, difficulty = GetCraftInfo(i) return recipe, difficulty end,
    reagents = GetCraftNumReagents, reagent = GetCraftReagentItemLink,
}

local function Keep(profession, record, read)
    if not profession then return end
    local char = ns.CharDB()
    char.windows[profession] = record
    if read then char.windowsRead[profession] = true end
end

local function ReadWindows()
    local profession, record, read = ReadModern()
    if not profession and not (TRADE and TRADE.linked and TRADE.linked()) then profession, record, read = ReadOld(TRADE) end
    Keep(profession, record, read)
    Keep(ReadOld(CRAFT))
end

local windowWatch = CreateFrame("Frame")
for _, event in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE", "NEW_RECIPE_LEARNED" }) do
    pcall(windowWatch.RegisterEvent, windowWatch, event)
end
windowWatch:SetScript("OnEvent", function(_, event, recipeID)
    -- a recipe learned from a trainer or a recipe item counts without reopening the window
    if event == "NEW_RECIPE_LEARNED" and type(recipeID) == "number" and not ns.CharDB().learned[recipeID] then
        ns.CharDB().learned[recipeID] = true
    end
    C_Timer.After(0.5, ReadWindows)   -- the list fills in just after the window opens
end)

local function Window(skillLine)
    local windows = ns.CharDB().windows
    return windows[skillLine] or windows[Names()[skillLine]]
end

-----------------------------
-- The character's professions
-----------------------------
local known, knownAt = {}, nil   -- [skillLine] = skill, or true when it couldn't be read

local function Remember()
    local guid = UnitGUID("player")
    if not guid then return end
    local list = {}
    for skillLine in pairs(known) do list[skillLine] = true end
    ns.DB().characters[guid] = { name = UnitName("player"), faction = UnitFactionGroup("player"), professions = list }
end

-- Clients list professions in different ways: every one is asked.
local function Known()
    local now = GetTime()
    if knownAt and now - knownAt < KNOWN_FOR then return known end
    knownAt = now
    wipe(known)
    local byLine = C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID
    for skillLine in pairs(Names()) do
        local info = byLine and byLine(skillLine)
        if info and (info.skillLevel or 0) > 0 then known[skillLine] = info.skillLevel
        elseif Window(skillLine) then known[skillLine] = true end
    end
    if GetProfessions and GetProfessionInfo then
        for _, i in pairs({ GetProfessions() }) do
            local _, _, level, _, _, _, skillLine = GetProfessionInfo(i)
            if skillLine then known[skillLine] = level or known[skillLine] or true end
        end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        local byName = {}
        for skillLine, name in pairs(Names()) do byName[name] = skillLine end
        for i = 1, GetNumSkillLines() do
            local name, header, _, level = GetSkillLineInfo(i)
            local skillLine = name and not header and byName[name]
            if skillLine then known[skillLine] = level or known[skillLine] or true end
        end
    end
    Remember()
    return known
end

-- The character's skill in a profession: a number, true (has it, level unread), or nil.
function ns.Skill(skillLine) return Known()[skillLine] end

-- The player's other characters of this faction with the profession, by name.
local function Alts(skillLine)
    local list, me, faction = {}, UnitGUID("player"), UnitFactionGroup("player")
    for guid, char in pairs(ns.DB().characters) do
        if guid ~= me and char.faction == faction and type(char.professions) == "table" and char.professions[skillLine] then
            list[#list + 1] = char.name
        end
    end
    table.sort(list)
    return list
end

-- Every profession whose recipes use the item, the character's own first, then by how many:
-- { skillLine, name, recipes, have, secondary, alts, window, skill }.
function ns.ProfessionUses(itemID)
    local counts = {}
    for _, spellID in ipairs(ns.REAGENT_RECIPES[itemID] or {}) do
        local skillLine = ns.RECIPES[spellID][1]
        counts[skillLine] = (counts[skillLine] or 0) + 1
    end
    local mine, uses = Known(), {}
    for skillLine, recipes in pairs(counts) do
        local window = Window(skillLine)
        uses[#uses + 1] = {
            skillLine = skillLine, name = Names()[skillLine], recipes = recipes,
            have = mine[skillLine] ~= nil, skill = mine[skillLine],
            secondary = SECONDARY[skillLine] == true, alts = Alts(skillLine),
            window = window and window[itemID],
        }
    end
    table.sort(uses, function(a, b)
        if a.have ~= b.have then return a.have end
        if a.recipes ~= b.recipes then return a.recipes > b.recipes end
        return a.name < b.name
    end)
    return uses
end

-- Something whose only purpose is crafting (a potion some recipe also uses is still a potion).
function ns.IsTradeGood(itemID)
    return select(6, GetItemInfoInstant(itemID)) == TRADE_GOODS
end

-- A crafting material by the game's own word: a trade good, or flagged as a reagent.
function ns.IsMaterial(itemID)
    local classID = select(6, GetItemInfoInstant(itemID))
    if classID == TRADE_GOODS then return true end
    return classID ~= nil and select(17, GetItemInfo(itemID)) == true
end
