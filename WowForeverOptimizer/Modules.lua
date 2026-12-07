local ADDON, ns = ...

-- Modules : « Mon personnage » (WowForeverOptimizer_Perso) et « Guilde » (WowForeverOptimizer_Guilde) sont deux
-- dossiers à part, chargés après celui-ci. Quand l'un est désactivé (choix d'utilisation), ses fonctions
-- n'existent pas : on les remplace ici par des fonctions vides, que le module remplace à son tour s'il est chargé.
local function noop() end
for _, k in ipairs({ "InitTooltip", "CheckNewLoot", "CheckQuestRewards", "ScheduleBagArrows", "UpdateBagArrows", "UpdateCharacterSheet",
  "AHOnOpen", "RefreshUI", "ShowReport", "ToggleMain", "ToggleWeights", "AttachAHButton" }) do
  if not ns[k] then ns[k] = noop end
end
ns.IsMainShown = ns.IsMainShown or function() return false end

ns.MODULE_PERSO, ns.MODULE_GUILD = "WowForeverOptimizer_Perso", "WowForeverOptimizer_Guilde"
local function loaded(name)
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  return f and f(name) and true or false
end
function ns.PersoLoaded() return loaded(ns.MODULE_PERSO) end
function ns.GuildLoaded() return loaded(ns.MODULE_GUILD) end
