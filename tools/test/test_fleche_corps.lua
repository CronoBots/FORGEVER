-- La flèche te ramène à ton corps (FlecheCorps.lua) : en fantôme, ton corps avant tout ; après une mort en donjon,
-- l'entrée du donjon, celle de l'aile où tu es tombé ou la plus proche ; la note s'efface quand tu revis.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local MAPS = dofile("tools/test/cartes_monde.lua")
NOW = 1000
function GetTime() return NOW end
local COMBAT, INSTANCE, TAXI = false, false, false
InCombatLockdown = function() return COMBAT end
IsInInstance = function() return INSTANCE end
UnitOnTaxi = function() return TAXI end
local F = MockFrame
F.SetAlpha = function(s, v) s._alpha = v end
F.SetVertexColor = function(s, r, g, b) s._color = { r, g, b } end
F.SetRotation = function(s, r) s._rot = r end
F.SetShown = function(s, v) if v then s:Show() else s:Hide() end end
local TIP = {}
GameTooltip.SetOwner = function() TIP = {} end
GameTooltip.AddLine = function(_, t) TIP[#TIP + 1] = tostring(t) end

-- Le monde : position du joueur en nord et ouest, carte, continent
local HERE, N, W, FACING = 1411, 0, 0, 0
local function worldOf(map, x, y) local m = MAPS[map]; return m[4] - (m[4] - m[2]) * y, m[5] - (m[5] - m[3]) * x end
local function standAt(map, x, y) HERE = map; N, W = worldOf(map, x / 100, y / 100) end
CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(s) return s.x, s.y end } end
UnitPosition = function() if INSTANCE then return nil end return N, W, 0, MAPS[HERE][1] end
GetPlayerFacing = function() return FACING end
local WAY
C_Map = {
  GetAreaInfo = function(id) return "Zone" .. id end,
  GetBestMapForUnit = function() return HERE end,
  GetPlayerMapPosition = function() end,
  GetMapInfo = function(id)
    if id == 9001 then return { mapID = id, name = "Grotte", mapType = 5, parentMapID = 1411 } end
    local m = MAPS[id]; return m and { mapID = id, name = m[8], mapType = m[6], parentMapID = m[7] } or nil
  end,
  GetMapInfoAtPosition = function(id, x, y) if id == 1414 then return { mapID = 1411 } end end,
  GetWorldPosFromMapPos = function(map, p) local n, w = worldOf(map, p.x, p.y); return MAPS[map][1], CreateVector2D(n, w) end,
  GetUserWaypoint = function() return WAY end,
  ClearUserWaypoint = function() WAY = nil; CLEARED = true end,
  SetUserWaypoint = function(p) WAY = p end,
}
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = { x = x, y = y } } end }
local TRACK, QUEST, CORPSE = nil, nil, false
C_SuperTrack = {
  IsSuperTrackingCorpse = function() return CORPSE end, IsSuperTrackingUserWaypoint = function() return TRACK == "pin" end,
  GetSuperTrackedQuestID = function() return TRACK == "quest" and QUEST or nil end, IsSuperTrackingAnything = function() return TRACK ~= nil end,
  SetSuperTrackedUserWaypoint = function(v) TRACK = v and "pin" or nil end, ClearAllSuperTracked = function() TRACK = nil end,
}
C_DeathInfo = { GetCorpseMapPosition = function() return { x = 0.5, y = 0.5 } end }
C_Navigation = { GetNextWaypointForMap = function() return 0.6, 0.6, "Objet suivi" end }
local NEXT, POI, WATCH, DIST, READY = {}, {}, {}, {}, {}
C_QuestLog.GetNextWaypoint = function(q) if NEXT[q] then return unpack(NEXT[q]) end end
C_QuestLog.GetQuestsOnMap = function(m) return POI[m] or {} end
C_QuestLog.GetTitleForQuestID = function(q) return "Quête " .. q end
C_QuestLog.ReadyForTurnIn = function(q) return READY[q] or false end
C_QuestLog.IsComplete = C_QuestLog.ReadyForTurnIn
C_QuestLog.GetNumQuestWatches = function() return #WATCH end
C_QuestLog.GetQuestIDForQuestWatchIndex = function(i) return WATCH[i] end
C_QuestLog.GetDistanceSqToQuest = function(q) return DIST[q], DIST[q] ~= nil end
GetQuestUiMapID = function(q) return q == 77 and 1411 or 0 end
local GHOST, DEAD = false, false
UnitIsGhost = function() return GHOST end
UnitIsDeadOrGhost = function() return GHOST or DEAD end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local fails = 0
local function check(ok, label, v) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local A, C = ns._Fleche, ns._FlecheCorps
local function read() A.refresh(true); return A.get() end
local function txt(t) return t._text or t:GetText() end
local CORPSE_AT = { [1411] = { x = 0.4, y = 0.6 } }
C_DeathInfo.GetCorpseMapPosition = function(map) return CORPSE_AT[map] end

check(ns.ConfortRow("arrowCorpse") ~= nil and ns.ConfortRow("arrowCorpse").parent == "arrow", "le réglage existe, sous la flèche")
ns:SetConfort("arrow", true)
standAt(1411, 50, 50)
-- 1) Vivant : rien de changé
local win, t = read()
check(not t and ns.ArrowCorpse() == nil, "vivant : pas de flèche vers un corps")
-- 2) Mort dehors, en fantôme : la flèche vise ton corps sans que le jeu le suive, et passe devant ta destination
ns.GoTo(1411, 10, 10, "Ailleurs")
DEAD = true; FireEvent("PLAYER_DEAD"); GHOST = true
win, t = read()
check(t and t.key == "corps" and math.abs(t.x - 0.4) < 1e-9 and t.name == "Ton corps" and t.walk, "fantôme : ton corps d'abord", t and t.key)
-- 3) Tu revis : la destination d'avant revient
GHOST, DEAD = false, false; FireEvent("PLAYER_UNGHOST"); RunTimers()
win, t = read()
check(t and t.name == "Ailleurs", "revenu à la vie : ta destination revient", t and t.name)
-- 4) Corps dans la zone d'à côté : lu sur la carte du continent
CORPSE_AT = { [1411] = { x = 1.4, y = 0.5 }, [1414] = { x = 0.55, y = 0.45 } }
GHOST = true; win, t = read()
check(t and t.key == "corps" and t.map == 1414 and math.abs(t.x - 0.55) < 1e-9, "corps hors de ta zone : sur le continent", t and t.map)
GHOST = false; CORPSE_AT = { [1411] = { x = 0.4, y = 0.6 } }
-- 5) Les entrées d'un donjon : celle de l'aile d'abord
local e = C.entrances(2017, 9020171)
check(#e == 1 and e[1][1] == 1423 and math.abs(e[1][2] - 26.52) < 0.01, "Stratholme, côté principal : sa porte", #e)
e = C.entrances(2017, 9020172)
check(#e == 2, "Stratholme, entrée de service : deux portes y mènent", #e)
e = C.entrances(2017, nil)
check(#e == 2, "aile inconnue : toutes les entrées du donjon", #e)
e = C.entrances(1337, nil)
check(#e == 2, "Uldaman : l'entrée et la porte de derrière", #e)
-- 6) Mort en donjon : noté à la mort, et la flèche ramène à l'entrée
local keepHere, keepState = ns.HereInstance, ns._DungeonState.zid
ns.HereInstance = function() return 2437 end -- (Gouffre de Ragefeu, sous Orgrimmar)
ns._DungeonState.zid = 2437
INSTANCE = true; DEAD = true; FireEvent("PLAYER_DEAD")
check(C.note() and C.note().parent == 2437 and C.note().wing == nil, "mort en donjon : noté", C.note() and C.note().parent)
INSTANCE = false; GHOST = true; standAt(1454, 40, 40)
win, t = read()
check(t and t.dungeon and t.map == 1454 and math.abs(t.x - 0.526) < 1e-9 and math.abs(t.y - 0.49) < 1e-9, "fantôme dehors : l'entrée du donjon", t and t.key)
check(txt(win.name) == "Ton corps" and txt(win.step):find("^Entrée"), "« Ton corps », « Entrée : … »", txt(win.step))
-- (elle passe devant le corps que montre la carte, qui n'est pas là où il faut aller)
check(t.key ~= "corps", "pas le repère de corps de la carte")
-- 7) Plusieurs entrées : la plus proche de toi
ns.HereInstance = function() return 1337 end; ns._DungeonState.zid = 1337
GHOST = false; INSTANCE = true; FireEvent("PLAYER_DEAD"); INSTANCE = false; GHOST = true
standAt(1418, 60, 40); t = ns.ArrowCorpse()
check(t and math.abs(t.x - 0.652) < 1e-9, "Uldaman, près de la porte de derrière : c'est elle", t and t.x)
standAt(1418, 45, 15); t = ns.ArrowCorpse()
check(t and math.abs(t.x - 0.446) < 1e-9, "… près de l'entrée : c'est elle", t and t.x)
-- 8) L'aile où tu es tombé l'emporte sur la plus proche
ns.HereInstance = function() return 2017 end; ns._DungeonState.zid = 9020171
GHOST = false; INSTANCE = true; FireEvent("PLAYER_DEAD"); INSTANCE = false; GHOST = true
check(C.note().parent == 2017 and C.note().wing == 9020171, "aile notée")
standAt(1423, 41, 18); t = ns.ArrowCorpse()
check(t and math.abs(t.x - 0.2652) < 1e-9, "Stratholme : la porte de ton aile, pas la plus proche", t and t.x)
-- 9) Clic droit sur la flèche : elle se tait, sans toucher au suivi du jeu
TRACK = "pin"; win = read(); win:GetScript("OnMouseUp")(win, "RightButton")
check(TRACK == "pin" and not win:IsShown(), "clic droit : la flèche se tait, le suivi du jeu reste")
-- 10) La note se garde d'une session à l'autre, et s'efface quand tu revis
check(ns.ConfortChar().corpse ~= nil, "gardée avec le personnage")
GHOST, DEAD = false, false; FireEvent("PLAYER_UNGHOST"); RunTimers()
check(C.note() == nil and ns.ArrowCorpse() == nil, "tu revis : note effacée")
-- 11) Ressuscité dans le donjon (sans passer par le fantôme) : effacée aussi
INSTANCE = true; DEAD = true; FireEvent("PLAYER_DEAD"); check(C.note() ~= nil, "(noté)")
DEAD = false; FireEvent("PLAYER_ALIVE"); RunTimers()
check(C.note() == nil, "ressuscité sur place : note effacée")
INSTANCE = false
-- 12) Réglage coupé : comme avant
INSTANCE = true; DEAD = true; FireEvent("PLAYER_DEAD"); INSTANCE = false; GHOST = true
ns:SetConfort("arrowCorpse", false)
check(ns.ArrowCorpse() == nil, "coupé : la flèche ne vise plus ton corps d'elle-même")
ns:SetConfort("arrowCorpse", true)
check(ns.ArrowCorpse() ~= nil, "rallumé")
ns.HereInstance, ns._DungeonState.zid = keepHere, keepState

print(fails == 0 and "RETOUR AU CORPS : OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
