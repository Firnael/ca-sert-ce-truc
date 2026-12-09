-- Ça sert ce truc ?: a blue outline around items a quest in the log wants, where the game
-- doesn't already ring them in gold (it does for quest-bound items): the white drops a quest
-- asks for, the meat, the herbs, things that could be sold by mistake.
--
-- Nearly every item button, the game's and bag addons' alike, gets its border coloured through
-- the game's SetItemButtonQuality, which is also told the item: one hook covers bags, bank,
-- merchant and loot. Baganator's buttons are followed through SetItemDetails.

local _, ns = ...

local ART = TEXTURE_ITEM_QUEST_BORDER or "Interface\\ContainerFrame\\UI-Icon-QuestBorder"
local LEVEL = 7   -- above the game's own quest border, on the same layer

local outlines = {}   -- [button] = its outline texture
local items = {}      -- [button] = the item last seen in it, to redraw when settings change

local function Color()
    local c = ns.DB().outlineColor
    if type(c) ~= "table" or type(c.r) ~= "number" then c = ns.OUTLINE_DEFAULT end
    return c.r, c.g, c.b
end

-- The part a button's outline goes around: the whole button in bags, the icon on a wide button
-- (a quest reward, a recipe's reagent).
local function IconOf(button)
    local name = button.GetName and button:GetName()
    local icon = button.icon or button.Icon or (name and _G[name .. "IconTexture"])
    if type(icon) == "table" and icon.GetObjectType and icon:GetObjectType() == "Texture" then return icon end
    return button
end

local function Draw(button, itemID)
    items[button] = itemID
    local show = itemID ~= nil and ns.DB().questOutline and ns.WantedInLog(itemID)
    local outline = outlines[button]
    if show and not outline then
        outline = (button.widgetContainer or button):CreateTexture(nil, "OVERLAY", nil, LEVEL)   -- Baganator's top layer
        outline:SetAllPoints(IconOf(button))
        outline:SetTexture(ART)
        outline:SetDesaturated(true)   -- the art is yellow: grey first, so the tint comes out true
        outlines[button] = outline
    end
    if show then outline:SetVertexColor(Color()) end
    if outline then outline:SetShown(show and true or false) end
end

function ns.RedrawOutlines()
    for button, itemID in pairs(items) do Draw(button, itemID) end
end

-- A bag's own slot on the bag bar or in the bank: an outline there would mark the whole bag.
local function HoldsBag(button)
    if button.isBag then return true end
    local name = button.GetName and button:GetName()
    return name ~= nil and (name:find("Bag%d+Slot$") ~= nil or name:find("BackpackButton$") ~= nil)
end

-- What a recipe makes, in the profession window: not an item the player has.
local function RecipeResult(button)
    return button.GetParentKey ~= nil and button:GetParentKey() == "OutputIcon"
end

local function OnQuality(button, quality, item)
    if type(button) ~= "table" or ns.IsSecret(item) or HoldsBag(button) or RecipeResult(button) then return end
    local itemID = type(item) == "number" and item or (type(item) == "string" and tonumber(item:match("item:(%d+)")))
    -- a quality with no item is something this can't identify: left alone; neither is an empty slot
    if itemID or quality == nil then Draw(button, itemID or nil) end
end

if SetItemButtonQuality then hooksecurefunc("SetItemButtonQuality", OnQuality) end

-- Baganator: its item buttons are hooked as they're handed items.
local function Follow(button)
    if not button.SetItemDetails then return end
    hooksecurefunc(button, "SetItemDetails", function(self, details)
        Draw(self, type(details) == "table" and details.itemID or nil)
    end)
end

local followed = {}
local function FollowBaganator()
    local api = Baganator and Baganator.API
    if not (api and api.RegisterCornerWidget) then return end
    -- Baganator hands each button to corner widgets; a widget that draws nothing is how to meet them all.
    api.RegisterCornerWidget("Ça sert ce truc ?", "ca-sert-ce-truc-outline",
        function(_, details)
            local button = details and details.button
            if button and not followed[button] then
                followed[button] = true
                Follow(button)
            end
            if button then Draw(button, details.itemID) end
            return false
        end,
        function(parent) return parent:CreateTexture() end,
        nil, true)
end

local start = CreateFrame("Frame")
start:RegisterEvent("PLAYER_LOGIN")
start:SetScript("OnEvent", FollowBaganator)

-- The log changing changes which items are wanted.
local logWatch = CreateFrame("Frame")
for _, event in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE" }) do
    logWatch:RegisterEvent(event)
end
logWatch:SetScript("OnEvent", function() C_Timer.After(0, ns.RedrawOutlines) end)
