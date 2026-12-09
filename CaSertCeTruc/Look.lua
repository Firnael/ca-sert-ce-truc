-- Ça sert ce truc ?: colours and icons. Wherever the game already gives a colour a meaning,
-- that meaning is kept:
--   gold          headings, as in the game's own tooltips; orange for "no use found"
--   sky blue      the "New to Forever" heading
--   quest colours a quest's name, as the quest log colours it for the character's level, and
--                 the daily blue for a repeatable one
--   recipe colours a recipe, as its profession window colours it
--   light blue    the character's professions; soft violet a tool or class reagent
--   green         gear in a set or with a bonus, pet food; white a plain fact; grey no use
-- A quest line's leading words say where the player stands with it, in soft tints that can't be
-- taken for the quest log's strong colours beside them.

local _, ns = ...

local function RGB(r, g, b) return CreateColor(r, g, b) end

ns.HEADING = NORMAL_FONT_COLOR
ns.HEADING_NO_USE = ORANGE_FONT_COLOR or NORMAL_FONT_COLOR
ns.HEADING_NEW = RGB(0.6, 0.85, 1)
ns.KEEP = GREEN_FONT_COLOR
ns.FACT = HIGHLIGHT_FONT_COLOR or NORMAL_FONT_COLOR
ns.NO_USE = GRAY_FONT_COLOR
ns.PROFESSION = LIGHTBLUE_FONT_COLOR or NORMAL_FONT_COLOR
ns.TOOL = RGB(0.62, 0.5, 0.95)
ns.REPEATABLE = RGB(0.35, 0.6, 1)
ns.NOT_STARTED = RGB(1, 0.45, 0.38)
ns.UNDERWAY = RGB(1, 0.84, 0.62)
ns.READY = RGB(0.4, 0.95, 0.4)

-- The outline's colour unless the player picked one (Options.lua): blue, apart from the game's
-- own gold ring around quest-bound items.
ns.OUTLINE_DEFAULT = { r = 0.25, g = 0.55, b = 1 }

-- The quest log's difficulty colours, for a quest `level` against the character's.
local TRIVIAL, EASY, NORMAL = RGB(0.5, 0.5, 0.5), RGB(0.25, 0.75, 0.25), RGB(1, 0.82, 0)
local HARD, VERY_HARD = RGB(1, 0.5, 0.25), RGB(1, 0.1, 0.1)

function ns.QuestColor(level)
    if not level then return ns.FACT end
    local gap = level - UnitLevel("player")
    if gap >= 5 then return VERY_HARD end
    if gap >= 3 then return HARD end
    if gap >= -2 then return NORMAL end
    local green = GetQuestGreenRange and GetQuestGreenRange("player") or 8
    if -gap <= green then return EASY end
    return TRIVIAL
end

-- Text in its own colour inside a line of another.
function ns.Paint(text, color)
    local r, g, b = color:GetRGB()
    return ("|cff%02x%02x%02x%s|r"):format(r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5, text)
end

-----------------------------
-- Icons
-----------------------------
-- What a reason is about decides its icon. Quests use the game's own quest marks.
ns.ICONS = {
    questAhead = "Interface\\GossipFrame\\AvailableQuestIcon",
    questActive = "Interface\\GossipFrame\\IncompleteQuestIcon",
    questReady = "Interface\\GossipFrame\\ActiveQuestIcon",
    questRepeatable = "Interface\\GossipFrame\\DailyQuestIcon",
    tool = "Interface\\Icons\\INV_Misc_Wrench_01",
    profession = "Interface\\Icons\\Trade_BlackSmithing",
    pet = "Interface\\Icons\\Ability_Hunter_BeastTraining",
    gear = "Interface\\Icons\\INV_Sword_04",
    later = "Interface\\Icons\\INV_Misc_PocketWatch_01",
    open = "Interface\\Icons\\INV_Box_01",
    noUse = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
    new = "Interface\\Icons\\INV_Misc_QuestionMark",
}

-- Each profession's spellbook icon, by skill line.
local PROFESSION_ICONS = {
    [40] = "Interface\\Icons\\Trade_BrewPoison",
    [129] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
    [142] = "Interface\\Icons\\Spell_Fire_Fire",        -- Forever's Survival: a campfire
    [164] = "Interface\\Icons\\Trade_BlackSmithing",
    [165] = "Interface\\Icons\\Trade_LeatherWorking",
    [171] = "Interface\\Icons\\Trade_Alchemy",
    [182] = "Interface\\Icons\\Trade_Herbalism",
    [185] = "Interface\\Icons\\INV_Misc_Food_15",
    [186] = "Interface\\Icons\\Trade_Mining",
    [197] = "Interface\\Icons\\Trade_Tailoring",
    [202] = "Interface\\Icons\\Trade_Engineering",
    [333] = "Interface\\Icons\\Trade_Engraving",
    [356] = "Interface\\Icons\\Trade_Fishing",
    [393] = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
}

function ns.ProfessionIcon(skillLine)
    return skillLine and PROFESSION_ICONS[skillLine] or ns.ICONS.profession
end
