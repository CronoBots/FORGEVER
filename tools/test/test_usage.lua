-- Choix d'utilisation : un seul dossier ; le choix est enregistré et s'applique au rechargement (les parties non
-- choisies ne tournent pas : test_one_addon.lua). Aucun dossier n'est plus activé ni désactivé.
dofile("tools/test/test_drakotan.lua")
assert(ns:UsageMode() == "all", "tout chargé : mode Tout")
assert(WFOWelcomeFrame and WFOWelcomeFrame._shown, "premier lancement : fenêtre de bienvenue")
ns:SetUsageMode("guild")
assert(ns.db.usageMode == "guild", "guilde : choix enregistré")
assert(next(ADDON_STATE) == nil, "aucun dossier activé ni désactivé")
assert(ns:UsageMode() == "all", "jusqu'au rechargement, la session garde son mode")
assert(LAST_POPUP == "WFO_USAGE_RELOAD", "guilde : rechargement proposé")
assert(ns.opts.tooltip == false and ns.opts.autoRecipes ~= false and ns.opts.cdAlert ~= false, "guilde : infobulles coupées, recettes et recharges gardées")
assert(not WFOWelcomeFrame._shown, "bienvenue fermée après le choix")
ns:SetUsageMode("gear")
assert(ns.db.usageMode == "gear" and LAST_POPUP == "WFO_USAGE_RELOAD", "mon personnage : enregistré, rechargement proposé")
LAST_POPUP = nil
ns:SetUsageMode("all")
assert(ns.db.usageMode == "all" and LAST_POPUP == nil, "retour au mode de la session : pas de rechargement")
assert(next(ADDON_STATE) == nil, "toujours aucun dossier touché")
assert(ns.opts.tooltip ~= false, "tout : infobulles revenues")
ns:ShowHub("settings")
local found = false
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and r.isHead and tostring(r.head._text):find("Utilisation") then found = true end end
assert(found, "réglages : section Utilisation")
print("OK choix d'utilisation")
