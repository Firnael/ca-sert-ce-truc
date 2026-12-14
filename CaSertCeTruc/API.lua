-- Ça sert ce truc ?: the verdict, for other addons (Sac Plein uses it to choose what to offer).
--
-- CaSertCeTruc.Verdict(itemID, bound) returns nil while nothing can be said (quest index not
-- built yet, item not loaded), else { status, text, icon, r, g, b }: the strongest reason, as the
-- tooltip shows it. `bound`: this copy is soulbound, so an alt can't be sent it. Statuses:
--   keep        something still wants it: a quest, a recipe, a tool, the pet, gear reasons
--   repeatable  only a repeatable quest wants it
--   usable      nothing wants it, but it can be used as it is (food, a potion, gear)
--   unsure      the data can't tell: to open, new to Forever, a quest item of an unknown quest
--   useless     no use to this character, which says nothing of what it sells for

local _, ns = ...

-- Categories not listed are reasons to keep (Verdict.lua, KEEPS).
local STATUS = {
    repeatable = "repeatable", ownUse = "usable", spent = "useless",
    open = "unsure", unknown = "unsure", unchecked = "unsure",
}

CaSertCeTruc = {}

function CaSertCeTruc.Verdict(itemID, bound)
    local category, lines = ns.Verdict(itemID, bound)
    if not category or category == "none" then return nil end
    local verdict, line = { status = STATUS[category] or "keep" }, lines[1]
    if line then
        verdict.text, verdict.icon = line.text, line.icon or ns.ICONS[line.kind]
        verdict.r, verdict.g, verdict.b = line.color:GetRGB()
    end
    return verdict
end
