-- Trajet à plusieurs arrêts (FlecheArrets.lua) : le premier arrêt est le repère du jeu ; Maj + « M'y emmener » ajoute un
-- arrêt ; arrivé, la flèche passe au suivant ; numéros et barre sur la carte ; pause, ordre le plus court, effacer.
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

check(ns.ConfortRow("arrowStops") ~= nil and ns.ConfortRow("arrowStops").parent == "arrow", "le réglage existe, sous la flèche")
ns:SetConfort("arrow", true)
standAt(1411, 50, 50)
WorldMapFrame:Show()
-- 1) Un seul repère : comme avant, ni numéro ni barre
ns.GoTo(1411, 50, 30, "A"); A.refresh(true)
check(S.count() == 1 and names() == "A" and pinsShown() == 0 and barKeys() == "", "un repère : rien de plus qu'avant", S.count() .. " / " .. pinsShown())
-- 2) Maj + « M'y emmener » : un arrêt de plus, la destination ne change pas
SHIFT = true; local ok = ns.GoTo(1411, 60, 40, "B"); SHIFT = false
local wx, wy = way()
check(ok and S.count() == 2 and names() == "A,B" and wx == 50 and wy == 30, "Maj : arrêt ajouté, destination gardée", names())
check(NOTE and NOTE:find("Arrêt 2"), "… et un mot le dit", NOTE)
check(pinsShown() == 2 and barKeys() == "short,next,clear", "numéros et barre sur la carte", pinsShown() .. " / " .. barKeys())
check(S._pins[1].t:GetText() == 1 and math.abs(S._pins[2].x - 0.6) < 1e-6 and math.abs(S._pins[2].y - 0.4) < 1e-6, "chaque numéro à sa place")
-- 3) Le même lieu deux fois : pas de doublon
SHIFT = true; ns.GoTo(1411, 60, 40, "B"); SHIFT = false
check(S.count() == 2 and NOTE:find("déjà"), "pas de doublon", NOTE)
-- 4) Une nouvelle destination pendant le trajet : elle passe devant, les arrêts restent derrière
ns.GoTo(1411, 40, 60, "C")
wx, wy = way()
check(names() == "C,A,B" and wx == 40 and wy == 60, "nouvelle destination : devant", names())
-- 5) Infobulle de la flèche : la suite du trajet
A.refresh(true); local win = A.get(); win:GetScript("OnEnter")(win)
local seen = table.concat(TIP, "|")
check(seen:find("Ensuite") and seen:find("2. A") and seen:find("3. B"), "infobulle : les arrêts suivants", seen)
-- 6) Le chemin relie les arrêts sur la carte
ns.Chemins.finish()
local pc = ns._FlecheChemin.pieces()
check(pc and #pc == 3, "le tracé va d'arrêt en arrêt", pc and #pc)
-- 7) Arrivé : au suivant, avec un son
local PING = 0
SOUNDKIT = SOUNDKIT or {}; SOUNDKIT.MAP_PING = 3175
local keepSound = PlaySound
PlaySound = function(id) if id == 3175 then PING = PING + 1 end end
standAt(1411, 40, 60.05); A.refresh(true); tick(1)
wx, wy = way()
check(names() == "A,B" and wx == 50 and wy == 30 and PING == 1, "arrivé : la flèche passe à l'arrêt suivant", names() .. " / " .. PING)
tick(1); check(names() == "A,B", "… une seule fois")
PlaySound = keepSound
-- 8) Clic droit sur la flèche : le trajet se met en pause, rien n'est perdu
A.refresh(true); win = A.get(); win:GetScript("OnMouseUp")(win, "RightButton")
check(S.paused() and names() == "A,B" and WAY == nil, "clic droit : en pause", tostring(S.paused()))
check(barKeys() == "resume,clear" and pinsShown() == 2, "barre : reprendre ou effacer", barKeys())
check(ns._FlecheChemin.pieces() == nil, "en pause : pas de tracé")
S._bar().links.resume:GetScript("OnClick")()
wx, wy = way()
check(not S.paused() and wx == 50 and wy == 30, "reprendre : le repère revient")
-- 8 bis) Le trajet en pause : retirer, effacer, choisir, passer au suivant
do
  local function pause() A.refresh(true); local f = A.get(); f:GetScript("OnMouseUp")(f, "RightButton") end
  local function start()
    S.clear(); ns.GoTo(1411, 50, 30, "A"); SHIFT = true; ns.GoTo(1411, 60, 40, "B"); ns.GoTo(1411, 70, 50, "C"); SHIFT = false
    pause()
  end
  start()
  check(S.paused() and WAY == nil and S.remove(1) and S.paused() and WAY == nil and names() == "B,C", "en pause : retirer le premier ne rallume pas la flèche", names())
  S.remove(2)
  local x, y = way()
  check(not S.paused() and names() == "B" and x == 60 and y == 40, "en pause : à un seul arrêt, son repère revient", tostring(x))
  start(); CLEARED = false; S.clear()
  check(S.count() == 0 and not S.paused() and not CLEARED, "en pause : effacer ne touche pas au repère du jeu")
  start(); S.first(3); x, y = way()
  check(not S.paused() and names() == "C,A,B" and x == 70 and y == 50, "en pause : choisir un arrêt relance vers lui", names())
  start(); S.next(); x, y = way()
  check(not S.paused() and names() == "B,C" and x == 60 and y == 40, "en pause : au suivant, la flèche repart", names())
  start(); SHIFT = true; ns.GoTo(1411, 20, 20, "D"); SHIFT = false; x, y = way()
  check(not S.paused() and names() == "A,B,C,D" and x == 50 and y == 30, "en pause : un arrêt ajouté relance le trajet depuis le premier", names())
  S.clear(); ns.GoTo(1411, 50, 30, "A"); SHIFT = true; ns.GoTo(1411, 60, 40, "B"); SHIFT = false
end
-- 9) Ordre le plus court : au plus proche d'abord, croisements défaits
local o = S.order({ n = 0, w = 0 }, { { n = 10, w = 0, k = "a" }, { n = 1, w = 0, k = "b" }, { n = 5, w = 0, k = "c" } })
check(o[1].k == "b" and o[2].k == "c" and o[3].k == "a", "le plus proche d'abord")
o = S.order({ n = 0, w = 0 }, { { n = 2, w = 0, k = "a" }, { n = 0, w = 10, k = "b" }, { n = 3, w = 0, k = "c" }, { n = 0, w = 11, k = "d" } })
local len = 0
do local at = { n = 0, w = 0 }; for _, p in ipairs(o) do len = len + math.sqrt((p.n - at.n) ^ 2 + (p.w - at.w) ^ 2); at = p end end
check(len < 16, "pas de va-et-vient", len)
S.clear()
standAt(1411, 50, 50)
ns.GoTo(1411, 50, 10, "Loin")
SHIFT = true; ns.GoTo(1411, 50, 45, "Près"); ns.GoTo(1411, 50, 25, "Milieu"); SHIFT = false
check(names() == "Loin,Près,Milieu", "trois arrêts dans l'ordre des clics", names())
check(S.shortest() == true and names() == "Près,Milieu,Loin", "ordre le plus court", names())
wx, wy = way(); check(wx == 50 and wy == 45, "… et la flèche vise le nouveau premier")
check(S.shortest() == false, "déjà dans l'ordre : rien ne bouge")
-- 10) Clic sur un numéro : y aller maintenant ; clic droit : le retirer
S._draw()
local third
for _, p in ipairs(S._pins) do if p:IsShown() and p.i == 3 then third = p end end
third:GetScript("OnClick")(third, "LeftButton")
check(names() == "Loin,Près,Milieu", "clic sur le 3 : il passe en tête", names())
S._draw()
for _, p in ipairs(S._pins) do if p:IsShown() and p.i == 2 then third = p end end
third:GetScript("OnClick")(third, "RightButton")
check(names() == "Loin,Milieu", "clic droit : arrêt retiré", names())
-- 11) Retirer le premier : le suivant devient la destination ; à un seul arrêt, la barre s'en va
S.remove(1); wx, wy = way()
check(names() == "Milieu" and wx == 50 and wy == 25 and barKeys() == "" and pinsShown() == 0, "retirer le premier", names() .. " / " .. barKeys())
-- 12) Douze arrêts au plus
SHIFT = true
for i = 1, 14 do ns.GoTo(1411, 10 + i * 5, 80, "N" .. i) end
SHIFT = false
check(S.count() == 12 and NOTE:find("plein"), "douze arrêts au plus", S.count())
-- 13) Effacer : plus rien, le repère du jeu s'en va
S._bar().links.clear:GetScript("OnClick")()
check(S.count() == 0 and WAY == nil and barKeys() == "", "effacer", S.count())
-- 14) Retour en jeu avec un trajet en cours et plus de repère : il reprend
ns.GoTo(1411, 50, 30, "A"); SHIFT = true; ns.GoTo(1411, 60, 40, "B"); SHIFT = false
WAY = nil
FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
wx, wy = way(); check(wx == 50 and wy == 30, "retour en jeu : le trajet reprend")
-- 15) Le joueur retire lui-même le repère sur la carte : pause, pas de perte
C_Map.ClearUserWaypoint()
check(S.paused() and S.count() == 2, "repère retiré à la main : en pause")
-- (un nouveau repère posé à la main relance le trajet, devant)
C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(1411, 0.2, 0.2))
check(not S.paused() and S.count() == 3 and S.list()[1].x == 20, "nouveau repère à la main : devant, trajet relancé", S.count())
-- 16) Réglage coupé : tout redevient comme avant, rien n'est gardé
ns:SetConfort("arrowStops", false)
check(S.count() == 0 and #S.list() == 0 and barKeys() == "" and pinsShown() == 0, "coupé : plus de trajet")
SHIFT = true; ns.GoTo(1411, 70, 70, "Z"); SHIFT = false
wx, wy = way(); check(wx == 70 and wy == 70 and #S.list() == 0, "coupé : Maj ne change rien, le repère est remplacé")
ns:SetConfort("arrowStops", true)

print(fails == 0 and "TRAJET À PLUSIEURS ARRÊTS : OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
