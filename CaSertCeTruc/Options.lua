-- Ça sert ce truc ?: the page under Options > AddOns. Tooltip switches, then the extras: the
-- quest outline with its colour, and counting uncollected appearances. Built once at login
-- (Core.lua calls ns.BuildOptions). A change that touches the outlines redraws them.

local _, ns = ...
local L = ns.L

ns.TITLE = "Ça sert ce truc ?"

local CHECK = 26
local LABEL_X = CHECK + 2
local SUB = 24        -- a switch that only matters under another sits this much to the right
local RIGHT_MARGIN = 16

local category

local function Blurb(page, anchor, x, y, text, font)
    local fs = page:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x, y)
    fs:SetPoint("RIGHT", page, "RIGHT", -RIGHT_MARGIN, 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

local function Below(page, anchor, x)
    local p = CreateFrame("Frame", nil, page)
    p:SetSize(1, 1)
    p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x or 0, 0)
    return p
end

-- A check box bound to a setting, with its description. Returns the point under it and the box.
local function Switch(page, anchor, x, gap, key, label, text, after)
    local box = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
    box:SetSize(CHECK, CHECK)
    box:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", x, gap)
    box:SetChecked(ns.DB()[key] and true or false)
    local name = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("LEFT", box, "RIGHT", 2, 1)
    name:SetText(label)
    box:SetHitRectInsets(0, -(name:GetStringWidth() + 4), 0, 0)
    box:SetScript("OnClick", function(self)
        ns.DB()[key] = self:GetChecked() and true or false
        if after then after() end
    end)
    box:SetScript("PostClick", function(self)
        if PlaySound and SOUNDKIT then
            PlaySound(self:GetChecked() and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        end
    end)
    local about = Blurb(page, name, 0, -2, text)
    return Below(page, about, -LABEL_X), box
end

local function Heading(page, anchor, text)
    local fs = page:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    fs:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -20)
    fs:SetText(text)
    return fs
end

-- The outline's colour, a swatch that opens the game's colour picker. Cancel puts the old one back.
local function Swatch(page, anchor)
    local button = CreateFrame("Button", nil, page)
    button:SetSize(18, 18)
    button:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", LABEL_X + SUB, -8)
    local border = button:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.8, 0.8, 0.8, 1)
    local fill = button:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 2, -2)
    fill:SetPoint("BOTTOMRIGHT", -2, 2)
    local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("LEFT", button, "RIGHT", 6, 0)
    label:SetText(L["Outline colour"])
    local reset = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    reset:SetSize(90, 22)
    reset:SetPoint("LEFT", label, "RIGHT", 12, 0)
    reset:SetText(L["Default"])

    local function Current()
        local c = ns.DB().outlineColor
        if type(c) ~= "table" or type(c.r) ~= "number" then c = ns.OUTLINE_DEFAULT end
        return c.r, c.g, c.b
    end
    local function Set(r, g, b)
        ns.DB().outlineColor = r and { r = r, g = g, b = b } or nil
        fill:SetColorTexture(Current())
        ns.RedrawOutlines()
    end
    fill:SetColorTexture(Current())

    button:SetScript("OnClick", function()
        local r, g, b = Current()
        local function Picked()
            local nr, ng, nb = ColorPickerFrame:GetColorRGB()
            Set(nr, ng, nb)
        end
        local info = {
            r = r, g = g, b = b, hasOpacity = false,
            swatchFunc = Picked,
            cancelFunc = function() Set(r, g, b) end,
        }
        if ColorPickerFrame.SetupColorPickerAndShow then
            ColorPickerFrame:SetupColorPickerAndShow(info)
        else   -- the older picker reads its fields off the frame
            ColorPickerFrame.func, ColorPickerFrame.cancelFunc = Picked, info.cancelFunc
            ColorPickerFrame.hasOpacity = false
            ColorPickerFrame:SetColorRGB(r, g, b)
            ColorPickerFrame:Hide()
            ColorPickerFrame:Show()
        end
    end)
    reset:SetScript("OnClick", function() Set(nil) end)
    return Below(page, button, -(LABEL_X + SUB))
end

local function Rows(page, top)
    local at = Switch(page, top, 0, -16, "showUses", L["Show what items are for"],
        L["Adds a short section under an item's tooltip: what still wants it, or why it's no use to you."])
    at = Switch(page, at, SUB, -6, "allReasons", L["List every reason"],
        L["Instead of the first three."])
    at = Switch(page, at, SUB, -6, "reasonIcons", L["An icon before each reason"],
        L["A quest mark, a profession's icon, a wrench for a tool."])
    at = Heading(page, Below(page, at, -SUB), L["Extras"])
    at = Switch(page, at, 0, -8, "questOutline", L["Outline items your quests want"],
        L["A coloured ring on items a quest in your log asks for, where the game doesn't already ring them in gold: white drops, meat, herbs, things you might sell by mistake."],
        ns.RedrawOutlines)
    at = Swatch(page, at)
    at = Switch(page, at, 0, -12, "appearances", L["Count uncollected appearances"],
        L["Gear whose look you haven't collected counts as having a use."])
    return at
end

function ns.BuildOptions()
    if category or not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local panel = CreateFrame("Frame")
    panel.name = ns.TITLE
    local page = CreateFrame("Frame", nil, panel)
    page:SetPoint("TOPLEFT")
    page:SetPoint("BOTTOMRIGHT")
    local heading = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 18, -14)
    heading:SetText(ns.TITLE)
    local intro = Blurb(page, heading, 0, -12,
        L["Says on an item's tooltip what it is still good for: a quest, a recipe, a tool, your gear. Quests come from QuestieDB."],
        "GameFontHighlight")
    Rows(page, intro)
    category = Settings.RegisterCanvasLayoutCategory(panel, ns.TITLE)
    Settings.RegisterAddOnCategory(category)
end

SLASH_CASERTCETRUC1 = "/cst"
SlashCmdList.CASERTCETRUC = function()
    if InCombatLockdown() then
        print(L["%s can't open its options during combat."]:format(ns.TITLE))
    elseif category and Settings.OpenToCategory then
        Settings.OpenToCategory(category:GetID())
    end
end
