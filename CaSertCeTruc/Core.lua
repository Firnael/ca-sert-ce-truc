-- Ça sert ce truc ?: saved settings, who the player is, and the QuestieDB handle.
--
-- CaSertCeTrucDB (account): the settings below, the quest index built from QuestieDB, quests
-- learned from quest logs, and every character's professions (for the "an alt can use it"
-- reasons). CaSertCeTrucCharDB (character): what its profession windows showed, the recipes it
-- has learned, and its hunter pet's diet.

local ADDON, ns = ...

local SETTINGS = {
    showUses = true,       -- the tooltip section at all
    allReasons = false,    -- every reason instead of the first MAX_REASONS (Tooltip.lua)
    reasonIcons = true,    -- an icon in front of each reason
    questOutline = true,   -- outline items a quest in the log wants (Outline.lua)
    appearances = false,   -- gear with an uncollected look counts as having a use
}

function ns.DB() return CaSertCeTrucDB end
function ns.CharDB() return CaSertCeTrucCharDB end

-- In combat and instances the client may hand out values an addon can hold but not read.
ns.IsSecret = issecretvalue or function() return false end

-- Forever's own races sit above the original race bits in quest race masks.
local SKYBORNE_BITS = { [95] = 2 ^ 32, [96] = 2 ^ 33 }

-- The QuestieDB library, speaking the contract this addon was written against, or nil.
local QUESTIEDB_CONTRACT = 2
local questieDB
function ns.QuestieDB()
    if questieDB == nil then
        local lib = LibQuestieDB
        local ok = lib and lib.Quest and lib.RequireContract and lib.RequireContract(QUESTIEDB_CONTRACT)
        questieDB = ok and lib or false
    end
    return questieDB or nil
end

local function Table(t) if type(t) == "table" then return t end return {} end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" then
        if name ~= ADDON then return end
        self:UnregisterEvent("ADDON_LOADED")
        CaSertCeTrucDB = Table(CaSertCeTrucDB)
        local db = CaSertCeTrucDB
        for key, value in pairs(SETTINGS) do
            if db[key] == nil then db[key] = value end
        end
        db.learnedQuests = Table(db.learnedQuests)
        db.characters = Table(db.characters)
        CaSertCeTrucCharDB = Table(CaSertCeTrucCharDB)
        local char = CaSertCeTrucCharDB
        char.windows = Table(char.windows)       -- [profession] = { [itemID] = recipe counts }, Crafts.lua
        char.learned = Table(char.learned)       -- [recipe spellID] = difficulty 0-3, or true
        char.windowsRead = Table(char.windowsRead) -- [profession] = true once its learned recipes were read
        return
    end
    local _, _, raceID = UnitRace("player")
    local _, _, classID = UnitClass("player")
    ns.me = {
        classID = classID,
        classBit = 2 ^ (classID - 1),
        raceBit = SKYBORNE_BITS[raceID] or 2 ^ (raceID - 1),
        faction = UnitFactionGroup("player"),
    }
    ns.StartQuestIndex()
    ns.BuildOptions()
end)
