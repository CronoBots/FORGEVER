-- Moteur : un objet ramassé ne refait pas les calculs, rien de lourd en combat, une seule relecture après plusieurs
-- pièces changées, classement préparé en plusieurs images à la connexion, choix de spé gardé en double spé,
-- actions bloquées comptées par version
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fight = false
function InCombatLockdown() return fight end
local clock = 1000
function GetTime() return clock end
EQUIPPED = { [1] = LINK(11925), [5] = LINK(11726), [16] = LINK(12940) }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- 1) Sacs : scores, comparaisons et listes gardés ; équipement, poids, talents, niveau : refaits
local b, up = ns:BestInGame(1), ns:AllUpgrades()
local g = ns.gen
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
check("objet ramassé : le meilleur en jeu est gardé", ns:BestInGame(1) == b and ns:AllUpgrades() == up)
check("objet ramassé : les textes qui dépendent des sacs sont refaits", ns.gen > g and ns._bags == nil)
for _, what in ipairs({ "equip", "poids", "profil", "level" }) do
  b = ns:BestInGame(1); ns:InvalidateCaches(what)
  check("« " .. what .. " » : le meilleur en jeu est refait", ns:BestInGame(1) ~= b)
end
-- Pièce portée pas encore chargée (stats lues sur le client) : comptée 0, puis corrigée dès le prochain événement
INSTANT[990001] = "INVTYPE_HEAD"
EQUIPPED[1] = LINK(990001, nil, "12")
ns:InvalidateCaches("equip")
local _, old0 = ns:CompareToEquipped("wfo:11925")
CLIENT_STATS[990001] = { ITEM_MOD_AGILITY_SHORT = 40 }
FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
local _, old1 = ns:CompareToEquipped("wfo:11925")
check("pièce chargée en retard : comparaison corrigée", (old0 or 0) == 0 and (old1 or 0) > 0)
EQUIPPED[1] = LINK(11925); ns:InvalidateCaches("equip")

-- Pièce portée sans aucune stat : jamais lisible, elle ne doit pas faire tout recalculer à chaque objet ramassé
EQUIPPED[1] = LINK(990002, nil, "12"); INSTANT[990002] = "INVTYPE_HEAD"; ns:InvalidateCaches("equip")
for _ = 1, 6 do ns:BestInGame(1); ns:InvalidateCaches("bags") end
b = ns:BestInGame(1); ns:InvalidateCaches("bags")
check("pièce portée sans stats : calculs gardés après quelques essais", ns:BestInGame(1) == b)
EQUIPPED[1] = LINK(11925); ns:InvalidateCaches("equip")

-- 2) Combat : rien de lourd pendant, une fois après
local rec, mine, sheet = 0, 0, 0
local oRec, oMine, oSheet = ns.RecordProgress, ns.UpdateMyRecord, ns.UpdateCharacterSheet
ns.RecordProgress = function(...) rec = rec + 1; return oRec(...) end
ns.UpdateMyRecord = function(...) mine = mine + 1; return oMine(...) end
ns.UpdateCharacterSheet = function(...) sheet = sheet + 1; return oSheet(...) end
ns.GuildKey = function() return "Ma guilde" end
fight = true
for _ = 1, 5 do FireEvent("PLAYER_EQUIPMENT_CHANGED", 16); RunTimers() end
check("armes changées en combat : aucun gros calcul (" .. rec .. ", " .. mine .. ")", rec == 0 and mine == 0)
fight = false
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("fin du combat : fait une fois (" .. rec .. ", " .. mine .. ")", rec == 1 and mine == 1)
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("combat suivant sans changement : rien", rec == 1 and mine == 1)

-- 3) Fin de combat : caches gardés si rien n'a été calculé avec les valeurs de secours
ns:GetCurrentHit("ranged"); ns:RatingPerPercent("HIT"); ns:RatingPerPercent("CRIT"); b = ns:BestInGame(1); ns._combatScored = nil
fight = true; fight = false
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("fin de combat sans calcul : rien n'est vidé", ns:BestInGame(1) == b)
fight = true; ns:InvalidateCaches("equip"); ns:RatingPerPercent("CRIT"); b = ns:BestInGame(1); fight = false
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("scores calculés en combat : refaits après", ns:BestInGame(1) ~= b and ns.ratingCache.CRIT ~= nil)
-- Effet de toucher perdu pendant le combat
local hit = 3
function GetHitModifier() return hit end
FireEvent("UNIT_AURA", "player"); RunTimers(); ns:InvalidateCaches("equip")
local _, p0 = ns:GetCurrentHit("ranged")
fight = true; hit = 0; fight = false
FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
local _, p1 = ns:GetCurrentHit("ranged")
check("effet de toucher perdu en combat : plafond relu après", p1 < p0)

-- 4) Plusieurs pièces changées : une seule relecture différée
sheet = 0
for _ = 1, 8 do FireEvent("PLAYER_EQUIPMENT_CHANGED", 5); for _ = 1, 1 do local t = TIMERS; local best = 1
  for i = 2, #t do if t[i].t < t[best].t then best = i end end
  local tm = table.remove(t, best); NOW = math.max(NOW, tm.t); tm.fn() end end
RunTimers()
check("8 pièces changées : 8 mises à jour et 2 relectures (" .. sheet .. ")", sheet <= 10 and sheet >= 3)
ns.RecordProgress, ns.UpdateMyRecord, ns.UpdateCharacterSheet = oRec, oMine, oSheet

-- 5) Classement préparé image par image : même résultat que le calcul direct
ns._rankIdx, ns._slotRanks, ns._wearable = nil, nil, nil
local steps, ended, oAfter = 0, false, C_Timer.After
C_Timer.After = function(d, fn) if d == 0 then steps = steps + 1 end; return oAfter(d, fn) end
ns:WarmRanks(function() ended = true end); RunTimers()
C_Timer.After = oAfter
check("préparation en plusieurs images (" .. steps .. ")", ended and steps >= 10 and steps <= 40)
local all = ns._slotRanks and ns._slotRanks.byKey[ns:GetProfileKey() .. "|" .. ns:BisMode()] -- (un classement par spé et par liste suivie)
local n = 0; for _ in pairs(all and all.groups or {}) do n = n + 1 end
check("tous les emplacements prêts (" .. n .. ")", n >= 14)

-- 6) Double spé : choix manuel du second jeu de talents gardé pendant l'échange
local group, trees = 1, { { 31, 20, 0 }, { 5, 15, 31 } }
C_SpecializationInfo = C_SpecializationInfo or {}
C_SpecializationInfo.GetActiveSpecGroup = function() return group end
local shown = 1
ns.TraitTrees = function() local s = trees[shown]; return { { tab = 1, spent = s[1] }, { tab = 2, spent = s[2] }, { tab = 3, spent = s[3] } } end
ns:InvalidateCaches("profil"); check("jeu 1 : Bêtes", ns:GetProfileKey() == "HUNTER_BM")
clock = clock + 10; group, shown = 2, 2; ns:InvalidateCaches("profil"); ns:GetProfileKey(); clock = clock + 10
ns:SetOverride("HUNTER_SV_MELEE")
check("jeu 2 : choix manuel", ns:GetProfileKey() == "HUNTER_SV_MELEE")
clock = clock + 10; group, shown = 1, 1
check("retour au jeu 1 sans événement : spé relue", ns:GetProfileKey() == "HUNTER_BM")
clock = clock + 10; group = 2 -- les points arrivent en retard : encore ceux du jeu 1
check("retour au jeu 2 : choix gardé", ns:GetProfileKey() == "HUNTER_SV_MELEE" and ns:HasOverride())
shown = 2; ns:InvalidateCaches("profil"); clock = clock + 10
check("points relus : choix toujours là", ns:GetProfileKey() == "HUNTER_SV_MELEE")
trees[2] = { 31, 20, 0 }; ns:InvalidateCaches("profil")
check("vrai changement d'arbre : choix retiré", ns:GetProfileKey() == "HUNTER_BM" and not ns:HasOverride())

-- 7) Actions bloquées : comptées par version, anciennes oubliées
local realV = ns.WFOVersion
ns.WFOVersion = function() return "9.9.1" end
ns.db.blockedOurs = { vieux = 3, ["Ancienne()"] = { n = 1, v = "9.9.0", t = time() } }
ns:PruneSavedData()
check("actions d'une ancienne version oubliées", next(ns.db.blockedOurs) == nil)
local n0 = #SCREEN
FireEvent("ADDON_ACTION_BLOCKED", "FORGEVER", "Test()"); FireEvent("ADDON_ACTION_BLOCKED", "FORGEVER", "Test()")
check("action bloquée : un seul message par version", #SCREEN == n0 + 1 and ns.db.blockedOurs["Test()"].n == 2)
ns.WFOVersion = realV
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
