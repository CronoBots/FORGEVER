-- Choix d'utilisation : enregistré, appliqué au rechargement (les parties non choisies ne tournent pas :
-- test_one_addon.lua). Depuis les modules (18/12/2026), la partie Guilde coche ou décoche aussi le module FORGEVER_Guilde
-- pour ce personnage, et rien d'autre.
dofile("tools/test/test_drakotan.lua")
assert(ns:UsageMode() == "all", "tout chargé : mode Tout")
assert(WFOWelcomeFrame and WFOWelcomeFrame._shown, "premier lancement : fenêtre de bienvenue")
ns:SetUsageMode("guild")
assert(ns.db.usageMode == "guild", "guilde : choix enregistré")
assert(ADDON_STATE.FORGEVER_Guilde == nil and next(ADDON_STATE) == nil, "guilde : le module Guilde reste coché, rien d'autre touché")
assert(ns:UsageMode() == "all", "jusqu'au rechargement, la session garde son mode")
assert(RELOAD_ASKED(), "guilde : rechargement proposé")
assert(ns.opts.tooltip == false and ns.opts.autoRecipes ~= false and ns.opts.cdAlert ~= false, "guilde : infobulles coupées, recettes et recharges gardées")
assert(not WFOWelcomeFrame._shown, "bienvenue fermée après le choix")
ns:SetUsageMode("gear")
assert(ns.db.usageMode == "gear" and RELOAD_ASKED(), "mon personnage : enregistré, rechargement proposé")
assert(ADDON_STATE.FORGEVER_Guilde and ADDON_STATE.FORGEVER_Guilde.on == false, "mon personnage : module Guilde décoché avec")
LAST_ASK = nil
ns:SetUsageMode("all")
assert(ns.db.usageMode == "all" and LAST_ASK == nil, "retour au mode de la session : pas de rechargement")
assert(ADDON_STATE.FORGEVER_Guilde.on == true, "tout : module Guilde recoché")
ADDON_STATE.FORGEVER_Guilde = nil
assert(next(ADDON_STATE) == nil, "aucun autre dossier touché")
assert(ns.opts.tooltip ~= false, "tout : infobulles revenues")
ns:ShowHub("settings")
local _, keys = SettingsShown(ns)
assert(keys["module:perso"] and keys["module:guild"], "réglages : « Mon personnage » et « Guilde »")
print("OK choix d'utilisation")
