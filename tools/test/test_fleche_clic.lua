-- Ctrl + clic droit sur la carte (FlecheClic.lua) : le repère se pose sous le curseur ; avec Maj, un arrêt de plus.
-- La feuille ne prend les clics que Ctrl enfoncé ; sur un continent, le repère va dans la zone sous le curseur.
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
-- La carte du monde : une toile de 1000 × 600, la carte affichée et son zoom
local SHOWN, ZOOM = 1411, 1
local cv = CreateFrame("Frame")
cv.GetWidth = function() return 1000 end; cv.GetHeight = function() return 600 end
hooksecurefunc = function(t, name, fn)
  if type(t) == "string" then t, name, fn = _G, t, name end
  local old = t[name]
  if type(old) == "function" then t[name] = function(...) local r = { old(...) }; fn(...); return unpack(r) end end
end
WorldMapFrame = CreateFrame("Frame")
WorldMapFrame.ScrollContainer = CreateFrame("Frame")
WorldMapFrame.ScrollContainer.Child = cv
WorldMapFrame.ScrollContainer.GetChildren = function() end
WorldMapFrame.GetChildren = function() end
WorldMapFrame.GetMapID = function() return SHOWN end
WorldMapFrame.GetCanvasScale = function() return ZOOM end
WorldMapFrame.OnMapChanged = function() end
WorldMapFrame.OnCanvasScaleChanged = function() end
WorldMapFrame:Hide()

ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local fails = 0
local function check(ok, label, v) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local A, C = ns._Fleche, ns._FlecheChemin
local function go(map, x, y) TRACK = "pin"; WAY = UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100); A.forget(); A.refresh(true); ns.Chemins.finish() end
local function dotsNow() C.draw(); ns.Chemins.finish(); C.draw(); return C.shown() end
local function list() local o = {}; for _, d in ipairs(C.dots) do if d.on then o[#o + 1] = d end end return o end

local S = ns.Stops
local SHIFT, NOTE = false, nil
IsShiftKeyDown = function() return SHIFT end
ns.Notice = function(m) NOTE = m end
-- Comme le jeu : poser ou retirer le repère prévient tout le monde
C_Map.SetUserWaypoint = function(p) WAY = p; FireEvent("USER_WAYPOINT_UPDATED") end
C_Map.ClearUserWaypoint = function() WAY = nil; TRACK = nil; CLEARED = true; FireEvent("USER_WAYPOINT_UPDATED") end
local function way() return WAY and math.floor(WAY.position.x * 100 + 0.5), WAY and math.floor(WAY.position.y * 100 + 0.5) end
local function names() local o = {}; for i, s in ipairs(S.list()) do o[i] = s.label or "?" end return table.concat(o, ",") end
local function pinsShown() local n = 0; for _, p in ipairs(S._pins) do if p:IsShown() then n = n + 1 end end return n end
local function barKeys() local b = S._bar(); return b and b:IsShown() and table.concat(b.shown, ",") or "" end
local function tick(s) NOW = NOW + s; local w = A.get(); A.step(w, s) end

local K = ns._FlecheClic
local CTRL, CUR = false, { 0.5, 0.5 }
IsControlKeyDown = function() return CTRL end
WorldMapFrame.ScrollContainer.GetNormalizedCursorPosition = function() return CUR[1], CUR[2] end
local MOUSE = {}
MockFrame.EnableMouse = function(s, v) MOUSE[s] = v and true or false end
local function press(key, down) CTRL = down; FireEvent("MODIFIER_STATE_CHANGED", key, down and 1 or 0) end
local function rightClick() local s = K.sheet(); s:GetScript("OnMouseUp")(s, "RightButton") end

check(ns.ConfortRow("arrowMapClick") ~= nil and ns.ConfortRow("arrowMapClick").parent == "arrow", "le réglage existe, sous la flèche")
ns:SetConfort("arrow", true)
standAt(1411, 50, 50)
-- 1) Sans Ctrl, ou carte fermée : la feuille ne prend aucun clic
WorldMapFrame:Show(); K.update()
check(K.sheet() ~= nil and not MOUSE[K.sheet()], "sans Ctrl : la feuille existe mais ne prend rien")
WorldMapFrame:Hide(); press("LCTRL", true)
check(not MOUSE[K.sheet()], "carte fermée : elle ne prend rien")
WorldMapFrame:Show(); K.update()
check(K.sheet() ~= nil and MOUSE[K.sheet()] == true, "Ctrl enfoncé, carte ouverte : la feuille prend les clics")
press("LCTRL", false)
check(MOUSE[K.sheet()] == false, "Ctrl relâché : la carte reprend ses clics")
-- 2) Ctrl + clic droit : le repère sous le curseur, avec le nom de la zone et l'endroit
press("LCTRL", true)
CUR = { 0.42, 0.31 }; rightClick()
local wx, wy = way()
check(WAY and WAY.uiMapID == 1411 and wx == 42 and wy == 31, "repère posé sous le curseur", tostring(wx) .. "," .. tostring(wy))
check(ns.GoLabel.label:find("42, 31") ~= nil and ns.GoLabel.label:find(MAPS[1411][8], 1, true) ~= nil, "nommé d'après la zone et l'endroit", ns.GoLabel.label)
check(S.count() == 1, "un seul repère : pas de trajet")
-- 3) Un autre bouton, ou Ctrl relâché entre-temps : rien
local keep = WAY
local s = K.sheet(); s:GetScript("OnMouseUp")(s, "LeftButton")
CTRL = false; CUR = { 0.1, 0.1 }; rightClick(); CTRL = true
check(WAY == keep, "clic gauche ou sans Ctrl : rien ne bouge")
-- 4) Avec Maj : un arrêt de plus, la destination reste
SHIFT = true; CUR = { 0.6, 0.7 }; rightClick(); SHIFT = false
wx, wy = way()
check(S.count() == 2 and wx == 42 and wy == 31 and S.list()[2].x == 60 and S.list()[2].y == 70, "Maj : arrêt ajouté", S.count())
S.clear()
-- 5) Hors de la carte : rien
CUR = { 1.2, 0.5 }; rightClick()
check(WAY == nil, "curseur hors de la carte : rien")
-- 6) Sur la carte du continent : le repère va dans la zone sous le curseur
SHOWN = 1414
local zx, zy = ns.PathPlace(1411, 0.5, 0.5, 1414) -- (le milieu de Durotar, vu de Kalimdor)
CUR = { zx, zy }; rightClick()
wx, wy = way()
check(WAY and WAY.uiMapID == 1411 and wx == 50 and wy == 50, "continent : la zone sous le curseur", WAY and WAY.uiMapID)
SHOWN = 1411; S.clear()
-- 7) La carte d'un seul tenant : le lieu vient du lien commun
OpenMapAPI = {
  IsStitched = function() return true end,
  CursorPosition = function() return 7, 9 end,
  MapAt = function(u, v) return u == 7 and v == 9 and 1413 or nil end,
  MapFromWorld = function(m, u, v) return 0.25, 0.75 end,
  RegisterCallback = function() end,
}
rightClick()
wx, wy = way()
check(WAY and WAY.uiMapID == 1413 and wx == 25 and wy == 75, "carte d'un seul tenant : par le lien", WAY and WAY.uiMapID)
OpenMapAPI = nil; S.clear()
-- 8) Une carte où le jeu refuse les repères : un mot, pas de repère
C_Map.CanSetUserWaypointOnMap = function() return false end
CUR = { 0.5, 0.5 }; NOTE = nil; rightClick()
check(WAY == nil and NOTE and NOTE:find("repère"), "carte sans repère : un mot", NOTE)
C_Map.CanSetUserWaypointOnMap = nil
-- 9) En donjon : un mot, pas de repère
INSTANCE = true; NOTE = nil; rightClick()
check(WAY == nil and NOTE and NOTE:find("donjon"), "en donjon : un mot", NOTE)
INSTANCE = false
-- 9 bis) En combat : le jeu refuse de laisser passer le clic gauche ; réglé avant, tout marche ; pas réglé, rien n'est pris
local PASS = 0
MockFrame.SetPassThroughButtons = function() if COMBAT then error("combat") end PASS = PASS + 1 end
press("LCTRL", false); COMBAT = true; press("LCTRL", true)
check(MOUSE[K.sheet()] == true and PASS == 0, "réglée avant le combat : elle sert en combat")
press("LCTRL", false); COMBAT = false
do
  -- (une deuxième lecture du fichier : la carte ouverte pour la première fois en plein combat)
  local keepK, first = ns._FlecheClic, K.sheet()
  COMBAT = true
  assert(loadfile("FORGEVER/FlecheClic.lua"))("FORGEVER", ns)
  local K2 = ns._FlecheClic
  CTRL = true; K2.update()
  check(K2.sheet() ~= first and MOUSE[K2.sheet()] == false, "faite en plein combat : elle ne prend aucun clic")
  COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED")
  check(MOUSE[K2.sheet()] == true and PASS == 1, "le combat fini : réglée, elle sert")
  CTRL = false; K2.update()
  ns._FlecheClic = keepK
end
CTRL = true; K.update()
-- 10) Réglage coupé : la feuille ne prend plus rien
ns:SetConfort("arrowMapClick", false)
check(MOUSE[K.sheet()] == false, "coupé : la carte garde ses clics")
ns:SetConfort("arrowMapClick", true)
check(MOUSE[K.sheet()] == true, "rallumé")

print(fails == 0 and "CTRL + CLIC DROIT SUR LA CARTE : OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
