-- Ça sert ce truc ?: every word the player reads. Code asks for L["English sentence"]; a missing
-- translation falls back to that English, so nothing ever shows blank. Loaded first, so every
-- other file can take ns.L as it loads.
--
-- Adding a language: a table like `fr` below, keyed the same, listed in BY_LOCALE. Keep whole
-- sentences and keep %s / %d in the English order: Lua's string.format can't reorder them.
-- French says "vous", as the game does.

local _, ns = ...

local L = setmetatable({}, { __index = function(_, english) return english end })
ns.L = L

local fr = {}
do
    -- Quests.lua
    fr["a quest for other classes"] = "une quête pour d'autres classes"
    fr["a %s quest"] = "une quête de %s"
    fr["an Alliance quest"] = "une quête de l'Alliance"
    fr["a Horde quest"] = "une quête de la Horde"
    fr["a quest for other races"] = "une quête pour d'autres races"
    fr["a quest"] = "une quête"

    -- Facts.lua
    fr["this kind of gear"] = "ce type d'équipement"
    fr["%d %s recipes"] = "%d recettes de %s"
    fr["Arrows, for a bow or crossbow"] = "Flèches, pour un arc ou une arbalète"
    fr["bows or crossbows"] = "arcs ou arbalètes"
    fr["Bullets, for a gun"] = "Balles, pour une arme à feu"
    fr["guns"] = "armes à feu"
    fr["Ammunition"] = "Munitions"
    fr["Your class can't use %s"] = "Votre classe ne peut pas utiliser : %s"
    fr["A consumable you can use"] = "Un consommable que vous pouvez utiliser"
    fr["A bag"] = "Un sac"
    fr["A spell reagent"] = "Un composant de sort"
    fr["A quiver or ammo pouch"] = "Un carquois ou une giberne"
    fr["A key"] = "Une clé"
    fr["Equipment you can use"] = "Équipement que vous pouvez utiliser"
    fr["Untrained: your class can learn %s"] = "Non apprise : votre classe peut apprendre %s"
    fr["A recipe you have not learned"] = "Une recette que vous n'avez pas apprise"
    fr["Has a Use effect"] = "A un effet « Utiliser »"
    fr["Can be opened"] = "Peut être ouvert"
    fr["your pet"] = "votre familier"

    -- Verdict.lua
    fr["%s and %s"] = "%s et %s"
    fr["[%d] %s"] = "[%d] %s"
    fr["Ready to hand in: "] = "Prête à rendre : "
    fr["In your log: "] = "Dans votre journal : "
    fr["Repeatable: "] = "Répétable : "
    fr[" (opens at level %d)"] = " (disponible au niveau %d)"
    fr["Chain in progress: "] = "Suite en cours : "
    fr["Starts: "] = "Démarre : "
    fr["Not started: "] = "Pas commencée : "
    fr["Its quest is complete"] = "Sa quête est terminée"
    fr["Only for %s"] = "Sert à %s"
    fr["%s recipe: %s"] = "Recette de %s : %s"
    fr[" (gives skill)"] = " (fait monter le métier)"
    fr[" (no skill left)"] = " (ne fait plus monter)"
    fr["%s recipe to learn: %s"] = "Recette de %s à apprendre : %s"
    fr["1 %s recipe"] = "1 recette de %s"
    fr["%s: not learned yet (%s has it)"] = "%s : pas encore appris (%s l'a)"
    fr["%s: not learned yet"] = "%s : pas encore appris"
    fr["Material for %s's %s"] = "Composant pour %s (%s)"
    fr["%d more"] = "%d autres"
    fr["Material for %s (not yours)"] = "Composant de %s (pas votre métier)"
    fr["Crafting material, no recipe known"] = "Composant d'artisanat, aucune recette connue"
    fr["Restores mana, which you don't use"] = "Rend du mana, que vous n'utilisez pas"
    fr["Outgrown: %d of your %d health"] = "Trop faible : %d sur vos %d points de vie"
    fr["Outgrown: %d of your %d mana"] = "Trop faible : %d sur vos %d points de mana"
    fr["Your class can't use it"] = "Votre classe ne peut pas l'utiliser"
    fr["%ss"] = "%ss"
    fr["Only %s can use it"] = "Réservé aux %s"
    fr["Tool for %s"] = "Outil pour %s"
    fr["Tool for %s and %d more"] = "Outil pour %s et %d autres"
    fr["Reagent for %s"] = "Composant pour %s"
    fr["Reagent for %s and %d more"] = "Composant pour %s et %d autres"
    fr["Food for %s"] = "Nourriture pour %s"
    fr["Your class uses %s from level %d"] = "%s : accessible à votre classe au niveau %d"
    fr["Equipment set: %s"] = "Ensemble d'équipement : %s"
    fr["Bonus: %s"] = "Bonus : %s"
    fr["Appearance not collected"] = "Apparence non collectée"
    fr["Needs %s %d (you have %d)"] = "Requiert %s %d (vous avez %d)"
    fr["A %s recipe you can learn now"] = "Une recette de %s que vous pouvez apprendre"
    fr["Usable at level %d"] = "Utilisable au niveau %d"
    fr["A reagent for %s spells"] = "Composant des sorts de %s"
    fr["A tool for %s spells"] = "Outil des sorts de %s"
    fr["Tool for %s (not yours)"] = "Outil de %s (pas votre métier)"
    fr["Recipe already known"] = "Recette déjà connue"
    fr["Needs %s, which you don't have"] = "Requiert %s, que vous n'avez pas"
    fr["Too low level for %s to eat"] = "Niveau trop bas pour que %s le mange"
    fr["What is inside may have a use"] = "Son contenu peut avoir une utilité"
    fr["A quest not yet known might use it"] = "Une quête encore inconnue pourrait le demander"
    fr["A quest item, but its quest is not in the quest data"] =
        "Objet de quête, mais sa quête n'est pas dans les données"
    fr["No quest, recipe or use found"] = "Aucune quête, recette ou utilité trouvée"
    fr["No use found for you"] = "Aucune utilité trouvée pour vous"
    fr["New to Forever"] = "Nouveau dans Forever"
    fr["Quests not known"] = "Quêtes inconnues"
    fr["Has a use"] = "A une utilité"

    -- Tooltip.lua
    fr["...and %d more"] = "...et %d de plus"

    -- Options.lua
    fr["Outline colour"] = "Couleur du contour"
    fr["Default"] = "Par défaut"
    fr["Show what items are for"] = "Montrer à quoi servent les objets"
    fr["Adds a short section under an item's tooltip: what still wants it, or why it's no use to you."] =
        "Ajoute une courte section sous l'infobulle d'un objet : ce qui le demande encore, ou pourquoi il ne vous sert plus."
    fr["List every reason"] = "Lister toutes les raisons"
    fr["Instead of the first three."] = "Au lieu des trois premières."
    fr["An icon before each reason"] = "Une icône devant chaque raison"
    fr["A quest mark, a profession's icon, a wrench for a tool."] =
        "Un point d'exclamation pour une quête, l'icône du métier, une clé pour un outil."
    fr["Extras"] = "Extras"
    fr["Outline items your quests want"] = "Entourer les objets de vos quêtes"
    fr["A coloured ring on items a quest in your log asks for, where the game doesn't already ring them in gold: white drops, meat, herbs, things you might sell by mistake."] =
        "Un contour coloré sur les objets qu'une quête de votre journal demande, là où le jeu ne les entoure pas déjà de doré : butin blanc, viande, herbes, ce que vous pourriez vendre par erreur."
    fr["Count uncollected appearances"] = "Compter les apparences non collectées"
    fr["Gear whose look you haven't collected counts as having a use."] =
        "L'équipement dont vous n'avez pas collecté l'apparence compte comme utile."
    fr["Says on an item's tooltip what it is still good for: a quest, a recipe, a tool, your gear. Quests come from QuestieDB."] =
        "Dit dans l'infobulle d'un objet à quoi il sert encore : une quête, une recette, un outil, votre équipement. Les quêtes viennent de QuestieDB."
    fr["%s can't open its options during combat."] = "%s ne peut pas ouvrir ses options en combat."
end

local BY_LOCALE = { frFR = fr }
for english, text in pairs(BY_LOCALE[GetLocale and GetLocale() or "enUS"] or {}) do rawset(L, english, text) end
