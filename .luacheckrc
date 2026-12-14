-- luacheck: WoW runs Lua 5.1 and hands addons its API as globals, so every one the addon reads is
-- listed below; a name that isn't (a typo, an API that doesn't exist) is reported. Add a global
-- here when the code starts using a new one.
std = "lua51"
max_line_length = false   -- descriptions and translations are kept whole, one string a line
ignore = { "212/self" }   -- callbacks take `self` whether they use it or not
exclude_files = { "tools/" }

-- Globals the addon writes: its API for other addons, its saved data and its slash command.
globals = {
    "CaSertCeTruc", "CaSertCeTrucDB", "CaSertCeTrucCharDB", "SlashCmdList", "SLASH_CASERTCETRUC1",
    "ColorPickerFrame",   -- the older colour picker reads its callbacks off the frame
}

-- The game's API and UI, other addons' globals, read only.
read_globals = {
    "Baganator", "C_AddOns", "C_EquipmentSet", "C_Item", "C_PetInfo", "C_QuestLog", "C_Spell",
    "C_Timer", "C_TooltipInfo", "C_TradeSkillUI", "C_TransmogCollection",
    "CreateColor", "CreateFrame", "Enum", "GRAY_FONT_COLOR", "GREEN_FONT_COLOR", "GameTooltip",
    "GetAddOnMetadata", "GetClassInfo", "GetCraftDisplaySkillLine", "GetCraftInfo",
    "GetCraftItemLink", "GetCraftNumReagents", "GetCraftReagentItemLink", "GetItemInfo",
    "GetItemInfoInstant", "GetLocale", "GetNumCrafts", "GetNumQuestLogEntries", "GetNumSkillLines",
    "GetNumTradeSkills", "GetPetFoodTypes", "GetProfessionInfo", "GetProfessions",
    "GetQuestGreenRange", "GetQuestLogIndexByID", "GetQuestLogSpecialItemInfo", "GetQuestLogTitle",
    "GetSkillLineInfo", "GetSpellInfo", "GetTime", "GetTradeSkillInfo", "GetTradeSkillLine",
    "GetTradeSkillNumReagents", "GetTradeSkillReagentItemLink", "GetTradeSkillRecipeLink",
    "HIGHLIGHT_FONT_COLOR", "ITEM_CLASSES_ALLOWED", "ITEM_MIN_SKILL", "ITEM_OPENABLE",
    "ITEM_SPELL_KNOWN", "ITEM_SPELL_TRIGGER_ONEQUIP", "ITEM_SPELL_TRIGGER_ONUSE",
    "InCombatLockdown", "IsTradeSkillLinked", "IsUsableItem", "ItemRefTooltip",
    "LIGHTBLUE_FONT_COLOR", "LibQuestieDB", "NORMAL_FONT_COLOR", "ORANGE_FONT_COLOR", "PixelUtil",
    "PlaySound", "SOUNDKIT", "SetItemButtonQuality", "Settings", "TEXTURE_ITEM_QUEST_BORDER",
    "TooltipDataProcessor", "UNKNOWN", "UnitClass", "UnitExists", "UnitFactionGroup", "UnitGUID",
    "UnitHealthMax", "UnitLevel", "UnitName", "UnitPowerMax", "UnitRace", "WorldFrame",
    "hooksecurefunc", "issecretvalue", "wipe",
}
