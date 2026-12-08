-- Boss rares de donjon et de raid : gardés malgré le retrait de la détection des rares du monde. Dans une instance
-- de groupe ou de raid, un ennemi rare ou rare élite vu donne un bandeau, un son et un message (une fois par passage) ;
-- hors instance, rien. Ils restent aussi listés avec leur butin dans la page des donjons (fenêtre du donjon, alerte de boss).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Monde simulé : instance, unité ciblée (PNJ, classification, ennemi ou non)
local inst, unitNpc, unitCls, unitName, foe = "party", 10393, "rareelite", "Krân", true
IsInInstance = function() return inst ~= "none", inst end
UnitExists = function(u) return u == "target" or u == "mouseover" or u == "player" end
UnitGUID = function(u) if u == "target" or u == "mouseover" then return "Creature-0-0-0-0-" .. unitNpc .. "-0000ABCD" end return "Player-0-1" end
UnitClassification = function(u) return unitCls end
UnitCanAttack = function() return foe end
UnitIsDead = function() return false end
UnitIsPlayer = function(u) return u == "player" end
local realUnitName, realUnitLevel = UnitName, UnitLevel
UnitName = function(u) if u == "target" or u == "mouseover" then return unitName end return realUnitName(u) end
UnitLevel = function(u) if u == "target" or u == "mouseover" then return 60 end return realUnitLevel(u) end
local banners, sounds = {}, 0
RaidWarningFrame = {}
RaidNotice_AddMessage = function(_, msg) banners[#banners + 1] = msg end
PlaySound = function() sounds = sounds + 1 end
local function said(pat) for _, m in ipairs(CHAT) do if m:find(pat, 1, true) then return true end end return false end
local function reset() banners, sounds, CHAT = {}, 0, {} end

-- 1) Donjon : boss rare élite ciblé → bandeau, son, message
reset()
FireEvent("PLAYER_TARGET_CHANGED")
check("donjon : bandeau « Boss rare élite »", #banners == 1 and banners[1]:find("Boss rare élite dans l'instance : Krân (niv. 60)", 1, true) ~= nil)
check("donjon : son joué", sounds == 1)
check("donjon : message dans la discussion", said("Boss rare élite dans l'instance : Krân") and said("il n'apparaît pas à chaque passage"))

-- 2) Même boss revu (barre de nom, survol) : pas de nouvelle alerte pendant le passage
reset()
FireEvent("UPDATE_MOUSEOVER_UNIT"); FireEvent("NAME_PLATE_UNIT_ADDED", "target")
check("même boss revu : une seule alerte par passage", #banners == 0 and sounds == 0)
NOW = NOW + 1000
FireEvent("PLAYER_TARGET_CHANGED")
check("passage suivant (plus de 15 minutes) : nouvelle alerte", #banners == 1)

-- 3) Raid : un rare (non élite) aussi
reset(); inst, unitNpc, unitCls, unitName = "raid", 99001, "rare", "Rare du raid"
FireEvent("PLAYER_TARGET_CHANGED")
check("raid : bandeau « Boss rare »", #banners == 1 and banners[1]:find("Boss rare dans l'instance : Rare du raid", 1, true) ~= nil)

-- 4) Hors instance : la détection des rares du monde reste retirée
reset(); inst, unitNpc, unitCls, unitName = "none", 462, "rare", "Vultros"
FireEvent("PLAYER_TARGET_CHANGED")
check("hors instance : aucune alerte de rare", #banners == 0 and sounds == 0 and not said("Vultros"))
-- Champ de bataille : pas une instance de donjon ou de raid
inst = "pvp"; FireEvent("PLAYER_TARGET_CHANGED")
check("champ de bataille : aucune alerte", #banners == 0)

-- 5) Dans l'instance mais pas rare (élite, boss du raid) : rien
reset(); inst, unitNpc, unitName = "party", 99002, "Garde élite"
for _, c in ipairs({ "elite", "worldboss", "normal" }) do unitCls = c; FireEvent("PLAYER_TARGET_CHANGED") end
check("élite, boss de raid, normal : aucune alerte", #banners == 0)

-- 6) Rare amical : rien
reset(); unitNpc, unitCls, unitName, foe = 99003, "rareelite", "Allié rare", false
FireEvent("PLAYER_TARGET_CHANGED")
check("rare amical : aucune alerte", #banners == 0)
foe = true

-- 7) Réglage coupé : rien ; réglage présent dans la page des réglages
reset(); unitNpc, unitName = 99004, "Autre rare"
ns.db.opts.rareBossAlert = false
FireEvent("PLAYER_TARGET_CHANGED")
check("réglage coupé : aucune alerte", #banners == 0)
ns.db.opts.rareBossAlert = true
FireEvent("PLAYER_TARGET_CHANGED")
check("réglage remis : alerte", #banners == 1)
check("réglage actif par défaut", ns.DEFAULT_OPTS.rareBossAlert == true)
local listed = false
for _, l in ipairs(ns.OPTION_LABELS) do if l[1] == "rareBossAlert" then listed = true end end
check("réglage « Alerte des boss rares » dans les options", listed)

-- 8) Boss rares toujours listés avec leur butin dans la page des donjons (fenêtre du donjon, alerte avant un boss)
local function hasBoss(zid, npc)
  for _, g in ipairs(ns:InstanceContent(zid)) do if g.kind == "boss" and g.npc == npc then return true end end
  return false
end
check("Stratholme vivante : Krân listé", hasBoss(ns.WingOf(2017, "d", 10393), 10393))
check("Stratholme mort-vivante : Échine-de-pierre listé", hasBoss(ns.WingOf(2017, "d", 10809), 10809))
check("Profondeurs de Rochenoire : Panzor l'Invincible listé", hasBoss(1584, 8923))
check("Zul'Farrak : Zerillis, Sandarr et l'âme en peine listés", hasBoss(1176, 10082) and hasBoss(1176, 10080) and hasBoss(1176, 10081))
check("Pic Rochenoire inférieur : les Pierre-du-pic listés", hasBoss(ns.WingOf(1583, "d", 9218), 9218) and hasBoss(ns.WingOf(1583, "d", 9219), 9219))

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("BOSS RARES D'INSTANCE OK") end
