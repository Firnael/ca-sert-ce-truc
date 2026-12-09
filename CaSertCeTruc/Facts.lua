-- Ça sert ce truc ?: what the game says about an item itself, before any quest or recipe.
--
-- Most comes from GetItemInfo. A few things only show in the item's tooltip text, which is read
-- once per item: a situational bonus, what food restores, a lasting food buff, a required
-- profession or class, "already known", "right-click to open". The text depends on the client's
-- language: French is recognised first, English after (both are listed below, French from the
-- client's own spell descriptions, 1.60.1).

local _, ns = ...
local L = ns.L

local CLASS = Enum.ItemClass or {}
local CONSUMABLE, CONTAINER, WEAPON = CLASS.Consumable or 0, CLASS.Container or 1, CLASS.Weapon or 2
local ARMOR, REAGENT, PROJECTILE = CLASS.Armor or 4, CLASS.Reagent or 5, CLASS.Projectile or 6
local RECIPE, QUIVER, QUEST, KEY = CLASS.Recipe or 9, CLASS.Quiver or 11, CLASS.Questitem or 12, CLASS.Key or 13
local BIND_PICKUP, BIND_QUEST, POOR = 1, 4, 0
local MANA = Enum.PowerType and Enum.PowerType.Mana or 0

local GetItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
local GetItemInfoInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
local SpellName = C_Spell and C_Spell.GetSpellName or GetSpellInfo
local IsUsable = C_Item and C_Item.IsUsableItem or IsUsableItem

-----------------------------
-- Reading the tooltip text
-----------------------------
-- A situational bonus names a creature type after a lead-in, or works only somewhere.
local WORDS = {
    creatures = {
        "morts%-vivants", "mort%-vivant", "bêtes", "bête", "démons", "démon", "dragons", "draconiens",
        "élémentaires", "élémentaire", "humanoïdes", "humanoïde", "géants", "géant", "mécaniques", "mécanismes", "bestioles",
        "beasts", "beast", "undead", "demons", "demon", "dragonkin", "elementals", "elemental",
        "humanoids", "humanoid", "giants", "giant", "mechanicals", "mechanical", "critters",
    },
    creatureLeads = { "contre les", "infligés aux", "aux", "against", "fighting", "slaying", "damage to", "done to", "versus" },
    placeLeads = { "lorsque vous êtes dans ", "tant que vous êtes dans ", "quand vous êtes dans ", "pendant que vous êtes dans ",
        "aux cibles en ", "aux cibles dans ",
        "while in ", "when in ", "while you are in ", "while inside " },
    -- "while in" also starts conditions that aren't places
    notPlaces = { "combat", "camoufl", "forme", "portée", "groupe", "raid", "stealth", "form", "range", "party", "group" },
    -- food that leaves a lasting buff is worth eating for it, whatever it heals
    buff = { "bien nourri", "expérience", "well fed", "experience" },
}
-- what food or drink restores ("Rend 73 points de vie en 21 sec.", "Rend instantanément 30
-- points de vie", "Restores 200 health and 300 mana over 21 sec."); the line that says to stay
-- seated is what tells food and drink from a bandage or a potion
local HEALTH = { "[Rr]end%D-([%d%s,%.]+) points? de vie", "[Rr]estores ([%d,%.]+) health" }
local MANA_BACK = { "([%d%s,%.]+) points? de mana en", "([%d,%.]+) mana over" }
local SEATED = { "rester assis", "en position assise", "remain seated" }

local function Has(text, words, plain)
    for _, word in ipairs(words) do
        if text:find(word, 1, plain) then return true end
    end
    return false
end

-- A pattern reading values back out of one of the game's format strings ("Requires %s (%d)").
local function Pattern(format)
    if not format then return nil end
    local p = format:gsub("%%s", "\1"):gsub("%%d", "\2"):gsub("[%(%)%.%+%-%*%?%[%]%^%$%%]", "%%%0")
    return "^" .. p:gsub("\1", "(.+)"):gsub("\2", "(%%d+)") .. "$"
end
local NEEDS_SKILL = Pattern(ITEM_MIN_SKILL)
local CLASSES_ONLY = Pattern(ITEM_CLASSES_ALLOWED)
local ON_EQUIP, ON_USE = ITEM_SPELL_TRIGGER_ONEQUIP, ITEM_SPELL_TRIGGER_ONUSE

local function Number(text)
    if not text then return nil end
    local digits = text:gsub("\194\160", ""):gsub("\226\128\175", ""):gsub("[%s,]", "")
    return tonumber(digits)
end

local function First(text, patterns)
    for _, p in ipairs(patterns) do
        local v = Number(text:match(p))
        if v then return v end
    end
end

local function Situational(text)
    local lower = text:lower()
    if Has(lower, WORDS.creatureLeads, true) then
        for _, creature in ipairs(WORDS.creatures) do
            -- whole words; %f can't see accented letters as letters, so French words go as they are
            local pattern = creature:find("[\128-\255]") and creature or "%f[%a]" .. creature .. "%f[%A]"
            if lower:find(pattern) then return true end
        end
    end
    return Has(lower, WORDS.placeLeads, true) and not Has(lower, WORDS.notPlaces, true)
end

-- "Équipé : +15 ..." keeps only the bonus.
local function Bonus(text)
    for _, prefix in ipairs({ ON_EQUIP, ON_USE }) do
        if prefix and text:sub(1, #prefix) == prefix then return (text:sub(#prefix + 1):gsub("^%s+", "")) end
    end
    return (text:gsub("^%a[%a ]-: ", ""))   -- "Chance on hit: " and the like
end

local scanner
local function TooltipLines(itemID)
    local data = C_TooltipInfo and C_TooltipInfo.GetItemByID and C_TooltipInfo.GetItemByID(itemID)
    if data and data.lines then
        local lines = {}
        for i, line in ipairs(data.lines) do lines[i] = line.leftText end
        return lines
    end
    if not scanner then
        scanner = CreateFrame("GameTooltip", "CaSertCeTrucScan", nil, "GameTooltipTemplate")
        scanner:SetOwner(WorldFrame, "ANCHOR_NONE")
    end
    scanner:ClearLines()
    if not pcall(scanner.SetHyperlink, scanner, "item:" .. itemID) then return nil end
    local lines = {}
    for i = 1, scanner:NumLines() do
        local left = _G["CaSertCeTrucScanTextLeft" .. i]
        lines[i] = left and left:GetText() or ""
    end
    return lines
end

local scans = {}   -- [itemID] = what its text says, once the item has loaded

local function Scan(itemID)
    if scans[itemID] then return scans[itemID] end
    local scan = { situational = {}, known = false, buff = false, onUse = false, opens = false }
    for _, text in ipairs(TooltipLines(itemID) or {}) do
        if type(text) == "string" and not ns.IsSecret(text) then
            if text == ITEM_SPELL_KNOWN then scan.known = true
            elseif text == ITEM_OPENABLE then scan.opens = true
            elseif Situational(text) then scan.situational[#scan.situational + 1] = Bonus(text) end
            if NEEDS_SKILL and not scan.profession then
                local profession, skill = text:match(NEEDS_SKILL)
                if profession then scan.profession, scan.skill = profession, tonumber(skill) end
            end
            local classes = CLASSES_ONLY and text:match(CLASSES_ONLY)
            if classes then
                scan.classes = {}
                for name in classes:gmatch("[^,]+") do scan.classes[#scan.classes + 1] = name:match("^%s*(.-)%s*$") end
            end
            if Has(text:lower(), WORDS.buff, true) then scan.buff = true end
            if ON_USE and text:sub(1, #ON_USE) == ON_USE then scan.onUse = true end
            if Has(text, SEATED, true) then scan.seated = true end
            scan.health = scan.health or First(text, HEALTH)
            scan.mana = scan.mana or First(text, MANA_BACK)
        end
    end
    if GetItemInfo(itemID) then scans[itemID] = scan end   -- text read before loading is a placeholder
    return scan
end

-- parts of a tooltip (a Use effect) arrive a moment after it's first asked for
local rescan = CreateFrame("Frame")
if pcall(rescan.RegisterEvent, rescan, "TOOLTIP_DATA_UPDATE") then rescan:SetScript("OnEvent", function() wipe(scans) end) end

-----------------------------
-- The facts
-----------------------------
local function NotMine(classes)
    if not classes then return false end
    local mine = UnitClass("player")
    for _, name in ipairs(classes) do
        if name == mine then return false end
    end
    return true
end

-- Everything known about an item. Fields the client hasn't loaded are nil, `loaded` false.
function ns.Facts(itemID)
    local name, _, quality, itemLevel, minLevel, _, subType, _, equipLoc, _, _, classID, subclassID, bind = GetItemInfo(itemID)
    if not name then
        if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
        local _, _, sub, loc, _, class, subclass = GetItemInfoInstant(itemID)
        subType, equipLoc, classID, subclassID = sub, loc, class, subclass
    end
    local scan = Scan(itemID)
    local food = classID == CONSUMABLE and scan.seated
    return {
        loaded = name ~= nil, classID = classID, subclassID = subclassID, subType = subType,
        equipLoc = equipLoc, itemLevel = itemLevel, minLevel = minLevel or 0,
        junk = quality == POOR,
        boundOnPickup = bind == BIND_PICKUP or bind == BIND_QUEST,
        questItem = classID == QUEST or bind == BIND_QUEST,
        gear = (classID == WEAPON or classID == ARMOR) and equipLoc ~= nil and equipLoc ~= "",
        situational = scan.situational, known = scan.known, buff = scan.buff, onUse = scan.onUse,
        profession = scan.profession, skill = scan.skill,   -- a required profession, by name, and level
        classes = scan.classes, notMine = NotMine(scan.classes),
        opens = scan.opens or ns.OPENABLE_ITEMS[itemID] == true,
        -- what food and drink restore: a bandage heals too, but it's no meal to outgrow
        health = food and scan.health or nil, mana = food and scan.mana or nil,
    }
end

-- Forever added it: not among original Classic's items (runs of ids, binary search). The quest
-- data is thinnest for these, so its silence about them proves nothing.
function ns.IsNew(itemID)
    local runs = ns.VANILLA_ITEMS
    local low, high = 1, #runs / 2
    while low <= high do
        local mid = math.floor((low + high) / 2)
        if itemID < runs[2 * mid - 1] then high = mid - 1
        elseif itemID > runs[2 * mid] then low = mid + 1
        else return false end
    end
    return true
end

function ns.UsesMana()
    local max = UnitPowerMax("player", MANA)
    return type(max) == "number" and not ns.IsSecret(max) and max > 0
end

function ns.MaxHealth()
    local max = UnitHealthMax("player")
    if type(max) ~= "number" or ns.IsSecret(max) or max <= 0 then return nil end
    return max
end

function ns.MaxMana()
    local max = UnitPowerMax("player", MANA)
    if type(max) ~= "number" or ns.IsSecret(max) then return nil end
    return max
end

function ns.SetName(itemID)
    local sets = C_EquipmentSet
    if not (sets and sets.GetEquipmentSetIDs and sets.GetItemIDs and sets.GetEquipmentSetInfo) then return nil end
    for _, setID in ipairs(sets.GetEquipmentSetIDs() or {}) do
        for _, id in pairs(sets.GetItemIDs(setID) or {}) do
            if id == itemID then return (sets.GetEquipmentSetInfo(setID)) end
        end
    end
end

-----------------------------
-- Gear
-----------------------------
local WEAPON_SKILL = { [0] = 44, [1] = 172, [2] = 45, [3] = 46, [4] = 54, [5] = 160, [6] = 229, [7] = 43,
    [8] = 55, [10] = 136, [13] = 473, [15] = 173, [16] = 176, [18] = 226, [19] = 228 }
local ARMOR_SKILL = { [1] = 415, [2] = 414, [3] = 413, [4] = 293, [6] = 433 }

-- Whether this class can wear the gear: { state = usable | level | train | never, kind, level }, or
-- nil for gear no skill gates (rings, trinkets, and cloaks, filed as cloth but for everyone).
function ns.GearFit(itemID, facts)
    if facts.equipLoc == "INVTYPE_CLOAK" then return nil end
    local skill = (facts.classID == WEAPON and WEAPON_SKILL[facts.subclassID]) or (facts.classID == ARMOR and ARMOR_SKILL[facts.subclassID])
    local classes = skill and ns.GEAR_SKILLS[skill]
    if not classes then return nil end
    local kind = facts.subType or L["this kind of gear"]
    local from = classes[ns.me.classID]
    if not from then return { state = "never", kind = kind } end
    if from > UnitLevel("player") then return { state = "level", kind = kind, level = from } end
    -- the class has the skill by now: unusable for no level reason means untrained
    if IsUsable and IsUsable(itemID) == false and facts.loaded and facts.minLevel <= UnitLevel("player") then
        return { state = "train", kind = kind }
    end
    return { state = "usable", kind = kind }
end

-- A look not yet in the appearance collection, from this item or one sharing it. False whenever
-- the client can't say for sure.
function ns.LookMissing(itemID)
    local api = C_TransmogCollection
    if not (api and api.GetItemInfo and api.GetSourceInfo and api.AccountCanCollectSource) then return false end
    local ok, _, source = pcall(api.GetItemInfo, itemID)
    if not ok or not source then return false end
    local asked, _, collectable = pcall(api.AccountCanCollectSource, source)
    if not asked or not collectable then return false end
    local info = api.GetSourceInfo(source)
    if not info or info.isCollected ~= false then return false end
    for _, other in ipairs(info.visualID and api.GetAllAppearanceSources and api.GetAllAppearanceSources(info.visualID) or {}) do
        local o = api.GetSourceInfo(other)
        if o and o.isCollected then return false end
    end
    return true
end

-----------------------------
-- Tools, reagents, ammunition
-----------------------------
local function ClassNames(ids)
    local out = {}
    for _, id in ipairs(ids) do
        local name = GetClassInfo(id)
        if name then out[#out + 1] = name end
    end
    return out
end

local function Contains(list, value)
    for _, v in ipairs(list) do
        if v == value then return true end
    end
    return false
end

-- A profession the character has or could still pick up beside the main two.
local function CanPractise(skillLine) return ns.Skill(skillLine) ~= nil or ns.IsSecondary(skillLine) end

-- What the item is a tool for, for this character: spell names, or "441 Blacksmithing recipes".
-- Returns (uses, how many more, whose it is when it's only others': { classes } or { professions, skillLines }).
function ns.ToolUses(itemID, facts)
    local uses, seen = {}, {}
    local function Add(name)
        if name and not seen[name] then
            seen[name] = true
            uses[#uses + 1] = name
        end
    end
    local tool = ns.TOOLS[itemID]
    if tool and tool.classes and not Contains(tool.classes, ns.me.classID) then
        return uses, 0, { classes = ClassNames(tool.classes) }
    end
    local lines = tool and tool.professions
    if tool and tool.recipes then
        lines = {}
        for skillLine in pairs(tool.recipes) do lines[#lines + 1] = skillLine end
        table.sort(lines)
    end
    if lines then
        local mine, names = false, {}
        for _, skillLine in ipairs(lines) do
            mine = mine or CanPractise(skillLine)
            names[#names + 1] = ns.ProfessionName(skillLine)
        end
        if not mine then return uses, 0, { professions = names, skillLines = lines } end
    end
    for _, spellID in ipairs(tool and tool.spells or {}) do Add(SpellName(spellID)) end
    if tool and tool.recipes then
        for _, skillLine in ipairs(lines) do
            if CanPractise(skillLine) then Add(L["%d %s recipes"]:format(tool.recipes[skillLine], ns.ProfessionName(skillLine))) end
        end
    end
    local kinds = ns.TOOL_KINDS[facts.classID]
    local spellID = kinds and kinds[facts.subclassID]   -- worn rather than carried: a fishing pole
    if spellID then Add(SpellName(spellID)) end
    return uses, tool and tool.more or 0
end

-- The class's own spells that use the item up; else the classes whose spells do.
function ns.ReagentUses(itemID)
    local spells, byClass = {}, ns.SPELL_REAGENTS[itemID]
    if not byClass then return spells, {} end
    for _, spellID in ipairs(byClass[ns.me.classID] or {}) do
        local name = SpellName(spellID)
        if name then spells[#spells + 1] = name end
    end
    if #spells > 0 then return spells, {} end
    local ids = {}
    for classID in pairs(byClass) do ids[#ids + 1] = classID end
    table.sort(ids)
    return spells, ClassNames(ids)
end

local AMMO = {
    [2] = { use = L["Arrows, for a bow or crossbow"], weapons = L["bows or crossbows"], skills = { 45, 226 } },
    [3] = { use = L["Bullets, for a gun"], weapons = L["guns"], skills = { 46 } },
}

-- Ammunition: what it's for when the class can fire it, else why not.
function ns.AmmoUse(facts)
    if facts.classID ~= PROJECTILE then return nil end
    local ammo = AMMO[facts.subclassID]
    if not ammo then return L["Ammunition"] end
    for _, skill in ipairs(ammo.skills) do
        if ns.GEAR_SKILLS[skill] and ns.GEAR_SKILLS[skill][ns.me.classID] then return ammo.use end
    end
    return nil, L["Your class can't use %s"]:format(ammo.weapons)
end

local OWN = {
    [CONSUMABLE] = L["A consumable you can use"], [CONTAINER] = L["A bag"], [REAGENT] = L["A spell reagent"],
    [QUIVER] = L["A quiver or ammo pouch"], [KEY] = L["A key"],
}

-- What the item is in itself when nothing else wants it, or nil. `vague` when all that's known
-- is that it can be used or opened, which says nothing of what for.
function ns.OwnUse(facts, fit)
    if facts.notMine then return nil end
    if facts.gear then
        if not fit or fit.state == "usable" then return L["Equipment you can use"] end
        if fit.state == "train" then return L["Untrained: your class can learn %s"]:format(fit.kind) end
        return nil
    end
    if facts.classID == RECIPE then return not facts.known and L["A recipe you have not learned"] or nil end
    local use = OWN[facts.classID] or ns.AmmoUse(facts)
    if use then return use end
    local vague = (facts.onUse and L["Has a Use effect"]) or (facts.opens and L["Can be opened"]) or nil
    return vague, vague ~= nil
end

-----------------------------
-- A hunter's pet
-----------------------------
-- The pet's diet is read while it's out and kept, so its food still counts while it's away. It
-- won't eat food more than PET_GAP levels below it; raw meat and fish count as cooked.
local HUNTER, PET_GAP = 3, 30
local RAW = { [7] = 1, [8] = 2 }
local PetFoodTypes = C_PetInfo and C_PetInfo.GetPetFoodTypes or GetPetFoodTypes

local function Kind(food) return RAW[food] or food end

local function ReadPet()
    if not (ns.me and ns.me.classID == HUNTER and PetFoodTypes and UnitExists("pet")) then return end
    local byName = {}
    for kind, name in pairs(ns.PET_FOOD_NAMES[GetLocale()] or ns.PET_FOOD_NAMES.enUS) do byName[name] = kind end
    local foods = { PetFoodTypes() }
    if type(foods[1]) == "table" then foods = foods[1] end   -- Forever gives a list
    local diet = {}
    for _, name in ipairs(foods) do
        if not ns.IsSecret(name) and byName[name] then diet[Kind(byName[name])] = true end
    end
    if not next(diet) then C_Timer.After(1, ReadPet) return end   -- not known right after calling it
    ns.CharDB().pet = { name = UnitName("pet"), level = UnitLevel("pet"), diet = diet }
    if ns.RedrawOutlines then ns.RedrawOutlines() end
end

local petWatch = CreateFrame("Frame")
petWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
petWatch:RegisterUnitEvent("UNIT_PET", "player")
petWatch:RegisterUnitEvent("UNIT_LEVEL", "pet")
petWatch:RegisterUnitEvent("UNIT_NAME_UPDATE", "pet")
petWatch:SetScript("OnEvent", ReadPet)

-- The pet's name when it eats this kind of food, and whether the item is too low for it.
function ns.PetFood(itemID, facts)
    local pet, food = ns.CharDB().pet, ns.PET_FOODS[itemID]
    if not (type(pet) == "table" and food and pet.diet[Kind(food)]) then return nil end
    return pet.name or L["your pet"], facts.itemLevel ~= nil and facts.itemLevel < pet.level - PET_GAP
end
