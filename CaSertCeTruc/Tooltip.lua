-- Ça sert ce truc ?: the section added to item tooltips. A thin rule, a heading ("Has a use",
-- "No use found for you"), the reasons under it. No addon name: it reads as part of the item.
--
-- Other addons write on tooltips too, in whatever order they load. To stay last, the section is
-- written as the finished tooltip shows (a hook on Show), not when the item is set; and a frame
-- later in case it's never shown afresh. A tooltip is one frame reused for everything, so what
-- was waiting is dropped when it's cleared or hidden.

local _, ns = ...
local L = ns.L

local MAX_REASONS = 3
local ICON_SIZE = 13
local INSET = 10                          -- the tooltip's own margin, each side
local RULE = { 1, 0.9, 0.6, 0.55 }        -- warm, fading out to both ends

-----------------------------
-- The rule
-----------------------------
local rules = {}   -- [tooltip] = { left, right }

local function Half(tooltip, fromAlpha, toAlpha)
    local tex = tooltip:CreateTexture(nil, "OVERLAY")
    tex:SetColorTexture(1, 1, 1, 1)
    local r, g, b = RULE[1], RULE[2], RULE[3]
    if tex.SetGradient then
        tex:SetGradient("HORIZONTAL", CreateColor(r, g, b, fromAlpha), CreateColor(r, g, b, toAlpha))
    else
        tex:SetVertexColor(r, g, b, RULE[4])
    end
    if PixelUtil and PixelUtil.SetHeight then PixelUtil.SetHeight(tex, 1, 1) else tex:SetHeight(1) end
    return tex
end

local function Fit(rule, width)
    local half = math.max((width - 2 * INSET) / 2, 1)
    rule.left:SetWidth(half)
    rule.right:SetWidth(half)
end

local function HideRule(tooltip)
    local rule = rules[tooltip]
    if rule then
        rule.left:Hide()
        rule.right:Hide()
    end
end

-- An empty row with the rule across it.
local function AddRule(tooltip)
    tooltip:AddLine(" ")
    local name = tooltip:GetName()
    local row = name and _G[name .. "TextLeft" .. tooltip:NumLines()]
    if not row then return end
    local rule = rules[tooltip]
    if not rule then
        rule = { left = Half(tooltip, 0, RULE[4]), right = Half(tooltip, RULE[4], 0) }
        rule.right:SetPoint("LEFT", rule.left, "RIGHT")
        rules[tooltip] = rule
        tooltip:HookScript("OnSizeChanged", function(_, width)
            if rule.left:IsShown() then Fit(rule, width) end
        end)
    end
    rule.left:ClearAllPoints()
    rule.left:SetPoint("LEFT", row, "LEFT")
    Fit(rule, tooltip:GetWidth())
    rule.left:Show()
    rule.right:Show()
end

-----------------------------
-- The section
-----------------------------
-- Reasons are short enough for one row each and never wrap: a wrapped reason would read as two.
local function AddLine(tooltip, text, color)
    local r, g, b = color:GetRGB()
    tooltip:AddLine(text, r, g, b, false)
end

local function Text(line)
    local icon = ns.DB().reasonIcons and (line.icon or ns.ICONS[line.kind])
    if not icon then return line.text end
    return ("|T%s:%d|t %s"):format(icon, ICON_SIZE, line.text)
end

local function AddSection(tooltip, itemID)
    local category, lines = ns.Verdict(itemID)
    local heading = ns.Heading(category)
    if not heading or #lines == 0 then return false end
    AddRule(tooltip)
    AddLine(tooltip, heading.text, heading.color)
    local shown = ns.DB().allReasons and #lines or math.min(#lines, MAX_REASONS)
    for i = 1, shown do AddLine(tooltip, Text(lines[i]), lines[i].color) end
    if shown < #lines then AddLine(tooltip, L["...and %d more"]:format(#lines - shown), ns.NO_USE) end
    return true
end

local waiting = {}   -- [tooltip] = the item whose section is still to come

local function AddWaiting(tooltip)
    local itemID = waiting[tooltip]
    if not itemID then return end
    waiting[tooltip] = nil
    if not ns.DB().showUses then return end
    if AddSection(tooltip, itemID) then tooltip:Show() end   -- showing again fits the new rows
end

for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
    hooksecurefunc(tooltip, "Show", AddWaiting)
    local function Forget()
        waiting[tooltip] = nil
        HideRule(tooltip)
    end
    if tooltip:HasScript("OnTooltipCleared") then tooltip:HookScript("OnTooltipCleared", Forget) end
    tooltip:HookScript("OnHide", Forget)
end

local function OnItem(tooltip, itemID)
    if type(itemID) ~= "number" or ns.IsSecret(itemID) then return end
    waiting[tooltip] = itemID
    C_Timer.After(0, function() AddWaiting(tooltip) end)
end

-- The comparison tooltips beside the main one would only repeat it.
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType and GameTooltip.GetPrimaryTooltipData then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
        OnItem(tooltip, data and data.id)
    end)
else
    for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip }) do
        if tooltip:HasScript("OnTooltipSetItem") then
            tooltip:HookScript("OnTooltipSetItem", function(self)
                local _, link = self:GetItem()
                OnItem(self, type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil)
            end)
        end
    end
end
