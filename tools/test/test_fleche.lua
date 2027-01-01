-- Flèche à l'écran (ConfortFleche.lua) : direction, distance et temps vers la quête suivie ou le repère, trajet par les
-- vols appris, les quais et les passages, sur les places réelles des cartes du client. Coupée, elle ne fait rien.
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
GetQuestUiMapID = function(q) return q == 990077 and 1411 or 0 end

ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local A = ns._Fleche
local function check(c, m) if not c then error("ÉCHEC : " .. m, 2) end end
local function read() A.refresh(true); return A.get() end
local function near(a, b, e) return math.abs(a - b) <= (e or 0.01) end
local function tick(s) NOW = NOW + s; local w = A.get(); A.step(w, s) end
local function txt(t) return t._text or t:GetText() end

-- Rien de suivi : pas de flèche
local win, t = read()
check(not t and not (win and win:IsShown()), "flèche sans destination")

-- Un repère posé par « Me guider » : le nom donné par l'addon, la distance, la direction
standAt(1411, 50, 50)
ns.GoTo(1411, 50, 30, "Le forgeron")
local leg
win, t, leg = read()
check(t and t.name == "Le forgeron" and win:IsShown() and leg.last, "repère de l'addon")
tick(1)
local metres = (MAPS[1411][4] - MAPS[1411][2]) * 0.2
check(near(win.tex._rot, 0) and txt(win.dist):find(string.format("^%d m", math.floor(metres + 0.5))), "plein nord, " .. txt(win.dist))
FACING = math.pi / 2; tick(1) -- (tourné vers l'ouest : le nord est à droite, sens des aiguilles d'une montre)
check(near(win.tex._rot, -math.pi / 2), "flèche à droite")
FACING = 0
-- Le temps qui reste, seulement si on avance : 7 mètres par seconde
for _ = 1, 25 do N = N + 7; tick(1) end
local left, mn, sec = metres - 175, txt(win.dist):match(" · (%d+):(%d+)$")
check(mn and near(mn * 60 + sec, left / 7, 2), "temps restant : " .. txt(win.dist))
for _ = 1, 25 do tick(1) end
check(not txt(win.dist):find("·"), "arrêté : plus de temps annoncé")
standAt(1411, 50, 30.1); tick(1)
check(txt(win.dist) == "Tu y es" and not win.tex:IsShown(), "arrivée : " .. txt(win.dist))
-- Un repère posé à la main sur la carte, ailleurs : « Ton repère »
WAY = UiMapPoint.CreateFromCoordinates(1411, 0.4, 0.6)
win, t = read(); check(t.name == "Ton repère", "repère du joueur")

-- Clic droit : on ne suit plus, le repère s'en va
win:GetScript("OnMouseUp")(win, "RightButton")
check(CLEARED and not TRACK and not win:IsShown(), "clic droit")

-- La quête suivie : étape donnée par le jeu, sinon son repère sur la carte, sinon la carte du jeu
TRACK, QUEST = "quest", 12
NEXT[12] = { 1411, 0.5, 0.4 }
win, t = read(); check(t and t.name == "Quête 12" and t.y == 0.4, "étape de quête")
QUEST, POI[1411] = 990077, { { questID = 990077, x = 0.3, y = 0.3 } }
standAt(1411, 35, 35); win, t = read(); check(t and t.x == 0.3, "repère de quête")
READY[990077] = true; win, t = read(); check(txt(win.step) == "À rendre", "quête à rendre"); READY[990077] = nil
QUEST = 99; win, t = read(); check(t and t.x == 0.6 and t.name == "Quête 99", "ce que le jeu montre")
TRACK = "autre"; win, t = read(); check(t and t.name == "Objet suivi", "autre chose suivi par le jeu")
CORPSE = true; win, t = read(); check(t and t.name == "Ton corps", "corps"); CORPSE = false

-- Rien choisi : la quête suivie la plus proche seulement si l'option est allumée
TRACK = nil; WATCH, DIST = { 12, 990077 }, { [12] = 900, [990077] = 400 }
win, t = read(); check(not t, "rien choisi, rien montré")
ns:SetConfort("arrowNear", true); win, t = read(); check(t and t.key == "q990077", "quête la plus proche")
ns:SetConfort("arrowNear", false)

-- « Ambre de sang à Hyjal ? » (01/01/2027) : le jeu place la quête au mont Hyjal, ses vrais lieux sont à Gangrebois
do
  local nq, gi, go_ = C_QuestLog.GetNumQuestLogEntries, C_QuestLog.GetInfo, C_QuestLog.GetQuestObjectives
  local head = "Felwood"
  C_QuestLog.GetNumQuestLogEntries = function() return 2 end
  C_QuestLog.GetInfo = function(i) return i == 1 and { isHeader = true, title = head } or { questID = 4102, title = "Purifie Gangrebois" } end
  local amber = { type = "item", text = "Ambre de sang : 0/15", finished = false }
  C_QuestLog.GetQuestObjectives = function() return { amber } end
  TRACK, QUEST = "quest", 4102; NEXT[4102] = { 2482, 0.66, 0.72 }
  standAt(2482, 72.8, 79.6); win, t = read()
  check(t and t.map == 1448 and near(t.x, 0.57, 0.03) and near(t.y, 0.19, 0.04), "Ambre de sang : aux Bois d'Arbrefer, pas à Hyjal (" .. tostring(t and t.map) .. " " .. tostring(t and t.x) .. ")")
  NEXT[4102] = { 1448, 0.5, 0.4 }; win, t = read(); check(t and t.x == 0.5, "le jeu la place dans la bonne zone : on le suit")
  NEXT[4102] = { 1448, 0.778, 0.716 }; win, t = read(); check(t and t.x < 0.6, "… donnée sur la carte de Gangrebois, mais en plein Hyjal : corrigée")
  check(t.unsure == false, "lieu vérifié")
  -- « Ça ne doit jamais arriver d'envoyer où il ne faut pas » : toutes les quêtes dont on connaît les lieux, placées par le
  -- jeu dans une zone où elles n'ont rien à faire
  local all, bad, n = {}, nil, 0
  for map, raw in pairs(ns.QUEST_SPOTS) do for q, key in ("\n" .. raw):gmatch("\n(%d+) (%a%d)") do q = tonumber(q); all[q] = all[q] or { maps = {}, key = key }; all[q].maps[map] = true end end
  local TYPE = { m = "monster", i = "item", o = "object", e = "event" }
  for q, a in pairs(all) do
    if MAPS[next(a.maps)] and not a.maps[2482] and TYPE[a.key:sub(1, 1)] then
      local objs = {}; for i = 1, tonumber(a.key:sub(2)) do objs[i] = { type = TYPE[a.key:sub(1, 1)], finished = false } end
      C_QuestLog.GetQuestObjectives = function() return objs end
      QUEST, NEXT[q] = q, { 2482, 0.66, 0.72 }; n = n + 1
      local got = A.target(); local step = false; for _, st in ipairs(ns._QuestFirst[q] or {}) do if got and st[1] == got.map then step = true end end -- (une étape à faire avant)
      if not (got and (a.maps[got.map] or step)) then bad = q .. " → " .. tostring(got and got.map) end
      NEXT[q] = nil
    end
  end
  check(n > 1000 and not bad, n .. " quêtes placées au mauvais endroit : toutes ramenées chez elles " .. tostring(bad))
  -- À rendre : pareil, chez celui à qui la rendre ; aucun lieu connu : celui du jeu, et la flèche le dit
  QUEST, READY[4102], NEXT[4102] = 4102, true, { 2482, 0.7, 0.8 }; win, t = read(); check(t and t.map == 1448, "à rendre : à Gangrebois, " .. tostring(t and t.map)); READY[4102] = nil
  QUEST, NEXT[999999] = 999999, { 2482, 0.66, 0.72 }; win, t = read(); check(t and t.map == 2482 and t.unsure, "aucun lieu connu : celui du jeu, annoncé comme non vérifié"); NEXT[999999] = nil
  NEXT[4102] = nil; C_QuestLog.GetNumQuestLogEntries, C_QuestLog.GetInfo, C_QuestLog.GetQuestObjectives = nq, gi, go_
  standAt(1411, 35, 35)
end

-- En instance, en vol : rien. En combat : discrète.
TRACK, QUEST = "quest", 990077
INSTANCE = true; win, t = read(); check(not t and not win:IsShown(), "instance"); INSTANCE = false
TAXI = true; win, t = read(); check(not t and not win:IsShown(), "en vol"); TAXI = false
win = read(); COMBAT = true; tick(1); check(win._alpha < 0.6, "combat"); COMBAT = false; tick(1); check(win._alpha == 1, "fin du combat")
-- Une grotte a sa propre carte : on garde la zone
HERE = 9001; check(A.zoneOf(9001) == 1411, "grotte"); HERE = 1411

-- Trajets, sur les places réelles
local function go(map, x, y) TRACK = "pin"; WAY = UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100); A.forget(); local _, _, l, p = read(); return l, p end
local function names(p) local o = {}; for i, s in ipairs(p or {}) do o[i] = s.p.kind .. (s.air and "+" or "") end return table.concat(o, " ") end
local known = ns.ConfortChar()
known.vols = { known = {}, seen = {} }
-- D'Orgrimmar aux Tarides, aucun vol appris : la porte ouest, la plus proche ; jusqu'à Un'Goro, par Mille pointes et Tanaris
standAt(1454, 50, 50)
local l, p = go(1413, 52, 30)
check(names(p) == "passage" and l.text == "Vers The Barrens", "à pied : " .. names(p) .. " / " .. tostring(l.text))
l, p = go(1449, 45, 50)
check(#p == 5 and p[4].p.zones[1446] and p[5].p.zones[1449], "jusqu'à Un'Goro : " .. names(p))
-- Mont Hyjal (01/01/2027) : du Berceau-de-l'Hiver, par la gorge du sud, même quand le jeu donne le lieu sur la carte de Gangrebois
standAt(1452, 58.7, 39.7)
l, p = go(2482, 55, 82.8)
check(names(p) == "passage" and p[1].p.zones[2482] and l.text == "Vers Mount Hyjal", "Hyjal : " .. names(p) .. " / " .. tostring(l.text))
l, p = go(1448, 77.8, 71.6)
check(names(p) == "passage" and p[1].p.zones[2482], "Hyjal, donné sur la carte de Gangrebois : " .. names(p))
l, p = go(1448, 55, 19)
check(names(p) == "passage" and p[1].p.zones[1448], "Gangrebois reste Gangrebois : " .. names(p))
standAt(1433, 30, 50); l, p = go(2548, 59.6, 45.1)
check(names(p) == "passage" and p[1].p.zones[2548], "Rives Claires : " .. names(p))
standAt(1454, 50, 50)
-- Les deux vols appris : la flèche mène au maître de vol
for _, v in ipairs(ns.LIEUX.vols) do if v[2] == 1454 or v[2] == 1413 then known.vols.known[v[1]] = true end end
l, p = go(1413, 52, 30)
check(p[1].air and l.text:find("^Vol pour "), "vol : " .. names(p) .. " / " .. tostring(l.text))
ns:SetConfort("arrowTravel", false); l, p = go(1413, 52, 30); check(l.last, "sans trajet : tout droit"); ns:SetConfort("arrowTravel", true)
-- Vol, zeppelin et vol : d'Un'Goro à la Chapelle de l'Espoir de Lumière, tout appris
for _, v in ipairs(ns.LIEUX.vols) do if v[5]:find("H") then known.vols.known[v[1]] = true end end
standAt(1449, 45, 50); l, p = go(1423, 60, 50)
check(l.text:find("^Vol pour ") and names(p):find("vol%+ vol .*quai quai .*vol%+ vol"), "les deux continents : " .. names(p))
standAt(1454, 50, 50)
-- L'autre continent : le zeppelin
l, p = go(1420, 60, 60)
check(l.text == "Vers Durotar" and names(p):find("quai quai"), "zeppelin : " .. names(p))
standAt(1411, 50.8, 14.5); l, p = go(1420, 60, 60)
check(l.text == "Zeppelin pour Fossoyeuse", "au quai : " .. tostring(l.text))
win = A.get(); win:GetScript("OnEnter")(win)
check(TIP[1] == "Ton trajet" and TIP[2] == "Zeppelin pour Fossoyeuse" and TIP[#TIP]:find("Clic droit"), "infobulle du trajet")
-- À côté : tout droit, sans détour par un passage
standAt(1411, 50, 50); l, p = go(1411, 52, 52); check(l.last, "tout près : direct")
-- Un repère posé sur la carte du continent vise la zone qui s'y trouve
l = go(1414, 60, 40); check(l, "repère sur un continent")

-- Coupée : rien
ns:SetConfort("arrow", false); win = A.get(); check(not win:IsShown() and not win:GetScript("OnUpdate"), "coupée")
-- Quête à rendre dans la ville où tu es (26/12/2026, « bug flèche ? » : 727 m annoncés à Orgrimmar) : l'étape du jeu est
-- sur la carte d'à côté, mais on connaît le PNJ ici — c'est lui que la flèche vise
do
  local keepLib, keepHere = ns._QuestLib, HERE
  HERE = 1454
  ns._QuestLib = { mapData = function(map) return map == 1454 and { starts = {}, ends = { { x = 56.3, y = 46.7, ids = { 32 } } } } or false end }
  NEXT[32] = { 1411, 0.45, 0.12 }
  local m, x, y = A.questPlace(32, true)
  check(m == 1454 and math.abs(x - 0.563) < 1e-6 and math.abs(y - 0.467) < 1e-6, "à rendre, PNJ connu dans ta zone : lui, pas l'étape de la carte d'à côté")
  m = A.questPlace(32, false)
  check(m == 1411, "pas encore à rendre : l'étape du jeu")
  NEXT[32] = { 1454, 0.5, 0.5 }
  m, x = A.questPlace(32, true)
  check(m == 1454 and x == 0.5, "étape du jeu déjà dans ta zone : gardée")
  NEXT[33] = { 1411, 0.45, 0.12 }
  m = A.questPlace(33, true)
  check(m == 1411, "PNJ inconnu ici : l'étape du jeu")
  ns._QuestLib = nil
  NEXT[32] = { 1411, 0.45, 0.12 }
  m = A.questPlace(32, true)
  check(m == 1411, "module Quêtes absent : l'étape du jeu")
  NEXT[32], NEXT[33] = nil, nil
  ns._QuestLib, HERE = keepLib, keepHere
end
print("OK : flèche (" .. (function() local n = 0 for _ in pairs(MAPS) do n = n + 1 end return n end)() .. " cartes)")
