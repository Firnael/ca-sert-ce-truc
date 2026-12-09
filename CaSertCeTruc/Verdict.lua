-- Ça sert ce truc ?: the verdict on an item, a category and the reasons behind it.
--
-- In order: something still wants it (a quest, a profession, a spell, the pet, gear reasons); or
-- it's no use to this character for a reason that can be named; or it's usable as it is; or the
-- data knows nothing. Never "no use" on the data's silence alone: an item Forever added may be
-- wanted by a quest nobody has recorded, and destroying it can't be undone.
--
-- A reason is a line { text, color, kind (its icon, Look.lua), icon (a profession's own) }.

local _, ns = ...
local L = ns.L

-- Reasons to keep, strongest first; an item with several is filed under the strongest.
local KEEPS = { "active", "ahead", "tool", "craft", "craftAlt", "pet", "set", "situational", "appearance", "later", "repeatable" }
local KEEP_RANK = {}
for rank, category in ipairs(KEEPS) do KEEP_RANK[category] = rank end
-- Other categories: open, ownUse, spent, unknown (new to Forever), unchecked (quest item whose
-- quest isn't in the data), none (not loaded yet).

local KIND = { tool = "tool", craft = "profession", craftAlt = "profession", pet = "pet", set = "gear",
    situational = "gear", appearance = "gear", later = "later" }

local PROFESSION_NAMES_MAX = 2
local TOOL_NAMES_MAX = 2
local CLASS_NAMES_MAX = 2
local WEAK_FOOD = 0.25          -- food restoring less than this share has been outgrown
local MAX_SKILL = 300           -- past it, nothing raises the skill: no "(gives skill)" note
local QUEST_ITEM = Enum.ItemClass and Enum.ItemClass.Questitem or 12
local RECIPE = Enum.ItemClass and Enum.ItemClass.Recipe or 9

local function Line(text, color, kind, icon) return { text = text, color = color, kind = kind, icon = icon } end

local function Stamp(lines, kind)
    for _, line in ipairs(lines) do line.kind = line.kind or kind end
    return lines
end

-- "A", "A and B", "A, B and C".
local function Join(list)
    if #list <= 1 then return list[1] end
    return L["%s and %s"]:format(table.concat(list, ", ", 1, #list - 1), list[#list])
end

-----------------------------
-- Quests
-----------------------------
local function QuestName(use)
    if use.status == ns.REPEATABLE then return use.name, ns.REPEATABLE end   -- its level misleads
    local name = use.questLevel and L["[%d] %s"]:format(use.questLevel, use.name) or use.name
    return name, ns.QuestColor(use.questLevel)
end

-- One line per chain: where the player stands (its own colour), then level and name in the
-- quest log's colour, which is the line's so a name cut short keeps it.
local function QuestLine(use, begun)
    local name, color = QuestName(use)
    local lead
    if use.status == ns.ACTIVE then
        lead = use.ready and ns.Paint(L["Ready to hand in: "], ns.READY) or ns.Paint(L["In your log: "], ns.UNDERWAY)
        return Line(lead .. name, color, use.ready and "questReady" or "questActive")
    elseif use.status == ns.REPEATABLE then
        return Line(ns.Paint(L["Repeatable: "], ns.FACT) .. name, color, "questRepeatable")
    end
    local opens = use.level > UnitLevel("player") and ns.Paint(L[" (opens at level %d)"]:format(use.level), ns.FACT) or ""
    if begun then lead = ns.Paint(L["Chain in progress: "], ns.UNDERWAY)
    elseif use.starts then lead = ns.Paint(L["Starts: "], ns.NOT_STARTED)
    else lead = ns.Paint(L["Not started: "], ns.NOT_STARTED) end
    return Line(lead .. name .. opens, color, "questAhead")
end

local LIVE = { [ns.ACTIVE] = "active", [ns.AHEAD] = "ahead", [ns.REPEATABLE] = "repeatable" }

-- (category when a quest still wants it, lines: one per live chain, or one saying none does)
local function Quests(itemID)
    local uses = ns.QuestUses(itemID)
    if not uses then return nil, {} end
    -- uses come most advanced first, so a chain's first use says where the player stands
    local chains, byChain = {}, {}
    for _, use in ipairs(uses) do
        local chain = byChain[use.chain]
        if not chain then
            chain = { use = use, begun = false }
            byChain[use.chain] = chain
            chains[#chains + 1] = chain
        end
        if use.status == ns.DONE or use.status == ns.ACTIVE or use.begun then chain.begun = true end
    end
    local lines, category, anyDone, barrier = {}, nil, false, nil
    for _, chain in ipairs(chains) do
        local use = chain.use
        if LIVE[use.status] then
            category = category or LIVE[use.status]
            lines[#lines + 1] = QuestLine(use, chain.begun)
        elseif use.status == ns.DONE then anyDone = true
        else barrier = barrier or use.barrier end
    end
    if not category then
        lines[1] = Line(anyDone and L["Its quest is complete"] or L["Only for %s"]:format(barrier or UNKNOWN), ns.NO_USE)
    end
    return category, lines
end

-----------------------------
-- Professions
-----------------------------
local function OwnProfession(use)
    local w = use.window
    local maxed = type(use.skill) == "number" and use.skill >= MAX_SKILL
    if w and w.known > 0 then
        local text = w.known == 1 and L["%s recipe: %s"]:format(use.name, w.example) or L["%d %s recipes"]:format(w.known, use.name)
        if maxed then return text end
        return text .. (w.skillUps > 0 and L[" (gives skill)"] or L[" (no skill left)"])
    elseif w and w.unlearned > 0 then
        return L["%s recipe to learn: %s"]:format(use.name, w.example)
    end
    return use.recipes == 1 and L["1 %s recipe"]:format(use.name) or L["%d %s recipes"]:format(use.recipes, use.name)
end

-- (state, lines). State: "mine" (the character's profession, or one anyone can still learn),
-- "alt" (an alt's, and the item can be mailed), "unused" (a trade good only others use), "aside"
-- (others use it but it's something else first), "unclear" (a material no recipe uses), nil.
local function Crafting(itemID, mailable)
    local mine, alts, others, firstOther = {}, {}, {}, nil
    for _, use in ipairs(ns.ProfessionUses(itemID)) do
        local icon = ns.ProfessionIcon(use.skillLine)
        if use.have then
            mine[#mine + 1] = Line(OwnProfession(use), ns.PROFESSION, "profession", icon)
        elseif use.secondary then
            local alt = mailable and use.alts[1]
            local text = alt and L["%s: not learned yet (%s has it)"]:format(use.name, alt) or L["%s: not learned yet"]:format(use.name)
            mine[#mine + 1] = Line(text, ns.PROFESSION, "profession", icon)
        else
            others[#others + 1] = use.name
            firstOther = firstOther or use.skillLine
            if mailable and use.alts[1] then
                alts[#alts + 1] = Line(L["Material for %s's %s"]:format(use.alts[1], use.name), ns.PROFESSION, "profession", icon)
            end
        end
    end
    if #mine > 0 then return "mine", mine end
    if #alts > 0 then return "alt", alts end
    if #others > 0 then
        if #others > PROFESSION_NAMES_MAX then
            local extra = #others - PROFESSION_NAMES_MAX
            for i = #others, PROFESSION_NAMES_MAX + 1, -1 do others[i] = nil end
            others[#others + 1] = L["%d more"]:format(extra)
        end
        local line = Line(L["Material for %s (not yours)"]:format(Join(others)), ns.NO_USE, nil, ns.ProfessionIcon(firstOther))
        return ns.IsTradeGood(itemID) and "unused" or "aside", { line }
    end
    if ns.IsMaterial(itemID) then return "unclear", { Line(L["Crafting material, no recipe known"], ns.NO_USE) } end
    return nil, {}
end

-----------------------------
-- The rest
-----------------------------
-- Why a food or drink is no use, or nil: mana for a class without it, or outgrown (a lasting
-- buff excepted). Food is judged on its health; only a pure drink on its mana.
local function Outgrown(facts)
    local health, mana = facts.health, facts.mana
    if mana and not health and not ns.UsesMana() then return L["Restores mana, which you don't use"] end
    if facts.buff then return nil end
    local maxHealth = health and ns.MaxHealth()
    if maxHealth and health < maxHealth * WEAK_FOOD then return L["Outgrown: %d of your %d health"]:format(health, maxHealth) end
    if mana and not health then
        local maxMana = ns.MaxMana()
        if maxMana and mana < maxMana * WEAK_FOOD then return L["Outgrown: %d of your %d mana"]:format(mana, maxMana) end
    end
end

-- "Tool for A, B" or "Tool for A, B and 3 more".
local function NameSpells(spells, more, one, many)
    local named = table.concat(spells, ", ", 1, math.min(#spells, TOOL_NAMES_MAX))
    local rest = math.max(#spells - TOOL_NAMES_MAX, 0) + more
    return rest > 0 and many:format(named, rest) or one:format(named)
end

local function LacksProfession(facts)
    local needed = facts.profession and ns.ProfessionByName(facts.profession)
    return needed ~= nil and not ns.Skill(needed)
end

local function OnlyClasses(classes)
    if #classes > CLASS_NAMES_MAX then return L["Your class can't use it"] end
    local plural = {}
    for i, name in ipairs(classes) do plural[i] = L["%ss"]:format(name) end
    return L["Only %s can use it"]:format(Join(plural))
end

-- Every reason to keep the item, strongest first: { category, lines }.
local function Keeps(itemID, facts, questCategory, questLines, craft, craftLines)
    local keep = {}
    local function Add(category, lines) keep[#keep + 1] = { category = category, lines = Stamp(lines, KIND[category]) } end

    if questCategory then Add(questCategory, questLines) end
    local tools, more = ns.ToolUses(itemID, facts)
    if #tools > 0 then Add("tool", { Line(NameSpells(tools, more, L["Tool for %s"], L["Tool for %s and %d more"]), ns.TOOL) }) end
    local spells = ns.ReagentUses(itemID)
    if #spells > 0 then Add("tool", { Line(NameSpells(spells, 0, L["Reagent for %s"], L["Reagent for %s and %d more"]), ns.TOOL) }) end
    if craft == "mine" then Add("craft", craftLines) end
    if craft == "alt" then Add("craftAlt", craftLines) end
    local pet, tooLow = ns.PetFood(itemID, facts)
    if pet and not tooLow then Add("pet", { Line(L["Food for %s"]:format(pet), ns.KEEP) }) end

    local fit = facts.gear and ns.GearFit(itemID, facts) or nil
    -- gear this character can never wear has no bonus, set or later level worth keeping it for
    if facts.gear and not facts.notMine and not (fit and fit.state == "never") then
        if fit and fit.state == "level" then Add("later", { Line(L["Your class uses %s from level %d"]:format(fit.kind, fit.level), ns.FACT) }) end
        local set = ns.SetName(itemID)
        if set then Add("set", { Line(L["Equipment set: %s"]:format(set), ns.KEEP) }) end
        if #facts.situational > 0 then
            local lines = {}
            for _, bonus in ipairs(facts.situational) do lines[#lines + 1] = Line(L["Bonus: %s"]:format(bonus), ns.KEEP) end
            Add("situational", lines)
        end
        if ns.DB().appearances and ns.LookMissing(itemID) then Add("appearance", { Line(L["Appearance not collected"], ns.KEEP) }) end
    end
    -- needs a profession: usable once the skill is there; a recipe learnable now is as good as a use
    local needed = facts.profession and ns.ProfessionByName(facts.profession)
    local skill = needed and ns.Skill(needed)
    if skill then
        if type(skill) == "number" and facts.skill and skill < facts.skill then
            Add("later", { Line(L["Needs %s %d (you have %d)"]:format(facts.profession, facts.skill, skill), ns.FACT) })
        elseif facts.classID == RECIPE and not facts.known then
            Add("craft", { Line(L["A %s recipe you can learn now"]:format(facts.profession), ns.PROFESSION, "profession", ns.ProfessionIcon(needed)) })
        end
    end
    -- a level to reach keeps only what the character will then use
    if facts.minLevel > UnitLevel("player") and not LacksProfession(facts) then
        local own, vague = ns.OwnUse(facts, fit)
        if own and not vague then Add("later", { Line(L["Usable at level %d"]:format(facts.minLevel), ns.FACT) }) end
    end
    table.sort(keep, function(a, b) return KEEP_RANK[a.category] < KEEP_RANK[b.category] end)
    return keep
end

-- The verdict: (category, lines), or nil while the player or the quest index isn't ready.
-- `bound`: this copy is soulbound, when the caller knows.
function ns.Verdict(itemID, bound)
    if not (ns.me and ns.QuestIndexReady()) then return nil, {} end
    local facts = ns.Facts(itemID)
    local questCategory, questLines = Quests(itemID)
    local craft, craftLines = Crafting(itemID, not bound and not facts.boundOnPickup)

    local keep = Keeps(itemID, facts, questCategory, questLines, craft, craftLines)
    if #keep > 0 then
        local lines = {}
        for _, reason in ipairs(keep) do
            for _, line in ipairs(reason.lines) do lines[#lines + 1] = line end
        end
        return keep[1].category, lines
    end
    if not facts.classID then return "none", {} end

    -- why it's no use to this character
    local spent = {}
    -- a finished quest spends only what exists for quests: a tool or gear a quest once asked
    -- for still does what it did
    local questOver = #questLines > 0 and facts.classID == QUEST_ITEM
    if questOver then spent[#spent + 1] = questLines[1] end
    if craft == "unused" then spent[#spent + 1] = craftLines[1] end
    local _, reagentClasses = ns.ReagentUses(itemID)
    if #reagentClasses > 0 then spent[#spent + 1] = Line(L["A reagent for %s spells"]:format(Join(reagentClasses)), ns.NO_USE) end
    local _, _, othersTool = ns.ToolUses(itemID, facts)
    if othersTool and othersTool.classes then
        spent[#spent + 1] = Line(L["A tool for %s spells"]:format(Join(othersTool.classes)), ns.NO_USE)
    elseif othersTool and not LacksProfession(facts) then   -- one that requires the profession says so below
        spent[#spent + 1] = Line(L["Tool for %s (not yours)"]:format(Join(othersTool.professions)), ns.NO_USE, nil,
            ns.ProfessionIcon(othersTool.skillLines and othersTool.skillLines[1]))
    end
    if facts.notMine then spent[#spent + 1] = Line(OnlyClasses(facts.classes), ns.NO_USE) end
    if facts.known then spent[#spent + 1] = Line(L["Recipe already known"], ns.NO_USE) end
    if LacksProfession(facts) then
        spent[#spent + 1] = Line(L["Needs %s, which you don't have"]:format(facts.profession), ns.NO_USE, nil,
            ns.ProfessionIcon(ns.ProfessionByName(facts.profession)))
    end
    local _, ammoProblem = ns.AmmoUse(facts)
    if ammoProblem then spent[#spent + 1] = Line(ammoProblem, ns.NO_USE) end
    local outgrown = Outgrown(facts)
    if outgrown then spent[#spent + 1] = Line(outgrown, ns.NO_USE) end
    local pet, tooLow = ns.PetFood(itemID, facts)
    if pet and tooLow and outgrown then spent[#spent + 1] = Line(L["Too low level for %s to eat"]:format(pet), ns.NO_USE) end
    local fit = facts.gear and ns.GearFit(itemID, facts) or nil
    local never = fit ~= nil and fit.state == "never"
    if never then spent[#spent + 1] = Line(L["Your class can't use %s"]:format(fit.kind), ns.NO_USE) end

    local new = ns.IsNew(itemID)
    if #spent == 0 and not facts.junk then
        -- something to open is worth what's inside, which the data doesn't say
        if facts.opens then return "open", Stamp({ Line(L["What is inside may have a use"], ns.FACT) }, "open") end
        local own, vague = ns.OwnUse(facts, fit)
        -- gear, food and the like are what they are; a new item that can merely be used or
        -- opened may well be for a quest not yet recorded
        if own and not (new and vague) then return "ownUse", { Line(own, ns.FACT) } end
        if new then
            local lines = { own and Line(own, ns.FACT) or nil }
            lines[#lines + 1] = Line(L["A quest not yet known might use it"], ns.NO_USE)
            return "unknown", Stamp(lines, "new")
        end
        -- only now is a "material" no recipe uses called one: a crate the game flags as a
        -- material is opened or filled, not crafted with
        local leftover = (craft == "aside" or craft == "unclear") and craftLines[1] or nil
        if facts.questItem then   -- a quest item the data has no quest for: the data falls short
            local lines = { leftover }
            lines[#lines + 1] = Line(L["A quest item, but its quest is not in the quest data"], ns.NO_USE)
            return "unchecked", Stamp(lines, "new")
        end
        spent[1] = leftover or Line(L["No quest, recipe or use found"], ns.NO_USE)
    end
    -- a new item isn't "no use" on the quest data's word alone, except for what's ruled out
    -- whatever a quest might want: junk, gear never wearable, another class's item, a finished
    -- quest's item, a recipe that can't be used
    local ruledOut = never or questOver or facts.notMine or (facts.classID == RECIPE and #spent > 0)
    if new and not facts.junk and not ruledOut then
        spent[#spent + 1] = Line(L["A quest not yet known might use it"], ns.NO_USE)
        return "unknown", Stamp(spent, "new")
    end
    return "spent", Stamp(spent, "noUse")
end

-----------------------------
-- Headings
-----------------------------
local HEADINGS = {
    open = { text = L["Can be opened"], color = ns.HEADING },
    spent = { text = L["No use found for you"], color = ns.HEADING_NO_USE },
    unknown = { text = L["New to Forever"], color = ns.HEADING_NEW },
    unchecked = { text = L["Quests not known"], color = ns.HEADING },
}
local KEEP_HEADING = { text = L["Has a use"], color = ns.HEADING }
for _, category in ipairs(KEEPS) do HEADINGS[category] = KEEP_HEADING end

-- The heading over a verdict on a tooltip, or nil: "usable as it is" and "not loaded yet" get
-- none ("Equipment you can use" on a sword's own tooltip would only be noise).
function ns.Heading(category) return HEADINGS[category] end
