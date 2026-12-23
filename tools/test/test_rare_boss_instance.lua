-- Boss rares de donjon et de raid : traités comme les autres boss. Listés avec leur butin dans la page des donjons
-- (fenêtre du donjon, alerte avant un boss s'ils peuvent faire tomber une amélioration), sans alerte de rare à part.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
WFO_DB = { opts = { rareBossAlert = true }, optsV = 9 }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- 1) Pas de réglage ni d'alerte à part pour les rares, même en donjon
check("pas de réglage « boss rares » (effacé de la sauvegarde)", ns.db.opts.rareBossAlert == nil and ns.DEFAULT_OPTS.rareBossAlert == nil)
ns:ShowHub("settings")
ns._EachSetting(function(r) if r.key:lower():find("rareboss", 1, true) then check("réglages : pas d'alerte de rare (" .. r.key .. ")", false) end end)
IsInInstance = function() return true, "party" end
UnitExists = function(u) return u == "target" or u == "player" end
UnitGUID = function(u) if u == "target" then return "Creature-0-0-0-0-10393-0000ABCD" end return "Player-0-1" end
UnitClassification = function() return "rareelite" end
UnitCanAttack = function() return true end
local realUnitName = UnitName
UnitName = function(u) if u == "target" then return "Krân" end return realUnitName(u) end
local banners = 0
RaidWarningFrame = {}
RaidNotice_AddMessage = function() banners = banners + 1 end
CHAT = {}
ns:SetConfort("rareAlert", true); RunTimers() -- (l'alerte des rares du monde se tait en instance)
FireEvent("PLAYER_TARGET_CHANGED"); FireEvent("NAME_PLATE_UNIT_ADDED", "target")
local said = false
for _, m in ipairs(CHAT) do if m:find("rare", 1, true) then said = true end end
check("donjon : aucun bandeau ni message de rare", banners == 0 and not said and ns._RareCard() == nil)
check("le nom du boss est toujours appris", ns.db.npcNames and ns.db.npcNames[10393] == "Krân")
UnitName = realUnitName

-- 2) Listés comme les autres boss, avec leur butin
local function hasBoss(zid, npc)
  for _, g in ipairs(ns:InstanceContent(zid)) do if g.kind == "boss" and g.npc == npc and #g.items > 0 then return true end end
  return false
end
check("Stratholme vivante : Krân", hasBoss(ns.WingOf(2017, "d", 10393), 10393))
check("Stratholme mort-vivante : Échine-de-pierre", hasBoss(ns.WingOf(2017, "d", 10809), 10809))
check("Profondeurs de Rochenoire : Panzor l'Invincible", hasBoss(1584, 8923))
check("Zul'Farrak : Zerillis, Sandarr et l'âme en peine", hasBoss(1176, 10082) and hasBoss(1176, 10080) and hasBoss(1176, 10081))
check("Pic Rochenoire inférieur : les Pierre-du-pic", hasBoss(ns.WingOf(1583, "d", 9218), 9218) and hasBoss(ns.WingOf(1583, "d", 9219), 9219))

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("BOSS RARES = BOSS NORMAUX OK") end
