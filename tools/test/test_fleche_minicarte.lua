-- Chemin de la flèche sur la minicarte (FlecheMinicarte.lua) : les points du chemin à pied près de toi, fixés au sol,
-- qui suivent le zoom, la rotation et la forme de la minicarte (31/12/2026)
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
local RADIUS, ROTATE, SHAPE = 200, "0", nil
C_Minimap = { GetViewRadius = function() return RADIUS end }
C_CVar = C_CVar or {}
C_CVar.GetCVar = function(n) if n == "rotateMinimap" then return ROTATE end end
GetMinimapShape = function() return SHAPE end
Minimap.GetWidth = function() return 140 end

local A, C, M = ns._Fleche, ns._FlecheChemin, ns._FlecheMinicarte
local function go(map, x, y) TRACK = "pin"; WAY = UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100); A.forget(); A.refresh(true); ns.Chemins.finish() end
local known = ns.ConfortChar()
known.vols = { known = {}, seen = {} }
local function near(a, b, tol) return math.abs(a - b) <= (tol or 0.01) end

check(ns.ConfortRow("arrowPathMini") ~= nil and ns.ConfortRow("arrowPathMini").parent == "arrow", "le réglage existe, sous la flèche")

---------------------------------------------------------------------------
-- 1) Le calcul seul : un chemin tout droit vers le nord, minicarte ronde de 100 m (70 pixels)
---------------------------------------------------------------------------
local north = { { c = 1, pts = { 0, 0, 500, 0 } } }
local out, k = M.points(north, 1, 0, 0, 100, 70, 0, false)
check(k >= 6 and k <= 8, "tout droit : quelques points", k)
local okX, okY, okGap = true, true, true
local ys = {}
for i = 1, k do
  local x, y = out[i * 3 - 2], out[i * 3 - 1]
  ys[#ys + 1] = y
  if not near(x, 0) then okX = false end
  if y <= 8 or y >= 70 * 0.94 then okY = false end
end
table.sort(ys)
for i = 2, #ys do if not near(ys[i] - ys[i - 1], 8, 0.01) then okGap = false end end
check(okX, "vers le nord : droit vers le haut")
check(okY, "ta flèche reste dégagée au centre, rien ne dépasse du bord", ys[1] .. " à " .. ys[#ys])
check(okGap, "un point tous les 8 pixels")
-- Le fondu : plein au milieu, estompé près du bord
local aMin, aMax = 1, 0
for i = 1, k do aMin, aMax = math.min(aMin, out[i * 3]), math.max(aMax, out[i * 3]) end
check(aMax == 1 and aMin < 1 and aMin > 0, "les points s'estompent près du bord", aMin .. " à " .. aMax)

-- 2) Fixés au sol : tu avances de 3 m, chaque point garde sa place dans le monde
local function ground(o, n0, count)
  local t = {}
  for i = 1, count do t[#t + 1] = o[i * 3 - 1] / 0.7 + n0 end
  table.sort(t)
  return t
end
local g0 = ground(out, 0, k)
local out2, k2 = M.points(north, 1, 3, 0, 100, 70, 0, false)
local g2 = ground(out2, 3, k2)
local same = 0
for _, a in ipairs(g0) do for _, b in ipairs(g2) do if near(a, b, 0.01) then same = same + 1 end end end
check(same >= math.min(k, k2) - 1, "tu avances : les points ne glissent pas", same .. " sur " .. k)

-- 3) Le zoom : deux fois plus près, les points s'écartent au sol mais gardent leur pas à l'écran
local out3, k3 = M.points(north, 1, 0, 0, 50, 70, 0, false)
local y3 = {}
for i = 1, k3 do y3[#y3 + 1] = out3[i * 3 - 1] end
table.sort(y3)
check(k3 >= 6 and near(y3[2] - y3[1], 8, 0.01), "zoom : toujours 8 pixels entre deux points", k3)

-- 4) Minicarte qui tourne : tu regardes l'ouest, le nord est à ta droite
local out4, k4 = M.points(north, 1, 0, 0, 100, 70, math.pi / 2, false)
local right = k4 > 0
for i = 1, k4 do if not (out4[i * 3 - 2] > 8 and near(out4[i * 3 - 1], 0)) then right = false end end
check(right, "minicarte qui tourne : le chemin tourne avec toi", k4)

-- (le nord seul ne voit pas une rotation en miroir) l'est est derrière toi, l'ouest devant
local oE, kE = M.points({ { c = 1, pts = { 0, 0, 0, -500 } } }, 1, 0, 0, 100, 70, math.pi / 2, false)
local oW, kW = M.points({ { c = 1, pts = { 0, 0, 0, 500 } } }, 1, 0, 0, 100, 70, math.pi / 2, false)
local behind, ahead = kE > 0, kW > 0
for i = 1, kE do if not (oE[i * 3 - 1] < -8 and near(oE[i * 3 - 2], 0)) then behind = false end end
for i = 1, kW do if not (oW[i * 3 - 1] > 8 and near(oW[i * 3 - 2], 0)) then ahead = false end end
check(behind and ahead, "minicarte qui tourne : l'est derrière, l'ouest devant")

-- 5) Minicarte carrée : les coins montrent plus loin que la ronde
local diag = { { c = 1, pts = { 0, 0, 500, -500 } } } -- (vers le nord-est)
local _, round = M.points(diag, 1, 0, 0, 100, 70, 0, false)
local oSq, sq = M.points(diag, 1, 0, 0, 100, 70, 0, true)
check(sq > round, "carrée : le chemin va jusque dans le coin", sq .. " contre " .. round)
local inSq = true
for i = 1, sq do if math.abs(oSq[i * 3 - 2]) >= 66 or math.abs(oSq[i * 3 - 1]) >= 66 then inSq = false end end
check(inSq, "carrée : rien ne sort du cadre")

-- 6) Un tournant : le pas continue d'un trait au suivant (ni trou ni point double)
--    60 m en équerre, un point tous les 11,43 m depuis l'arrivée : 5 points, dont un trop près de toi
local bend = { { c = 1, pts = { 0, 0, 30, 0, 30, 30 } } }
local oB, kB = M.points(bend, 1, 0, 0, 100, 70, 0, false)
check(kB == 4, "tournant : le bon nombre de points", kB)
local onPath = true
for i = 1, kB do
  local e, u = oB[i * 3 - 2] / 0.7, oB[i * 3 - 1] / 0.7 -- (est, nord ; l'ouest grandit vers la gauche)
  if not ((near(e, 0, 0.01) and u >= 0 and u <= 30) or (near(u, 30, 0.01) and e <= 0 and e >= -30)) then onPath = false end
end
check(onPath, "tournant : tous les points sont sur le chemin")

-- 6 bis) Après un tournant, un trait dont tu n'es pas « en face » : ses points proches du bord sont bien là
--    (ils manquaient : la portion visible était mesurée depuis le bout du trait au lieu de la droite entière)
local corner = { { c = 1, pts = { 0, 0, 60, 60, 60, 200 } } }
local oC, kC = M.points(corner, 1, 0, 0, 100, 70, 0, false)
local after = 0
for i = 1, kC do if near(oC[i * 3 - 1], 42, 0.01) and oC[i * 3 - 2] < -42.5 then after = after + 1 end end
check(after >= 1, "après le tournant : le trait suivant est tracé jusqu'au bord", after .. " sur " .. kC)

-- 7) Ce qui ne se suit pas au sol : un vol, un autre continent
local _, kRide = M.points({ { ride = true, c = 1, pts = { 0, 0, 500, 0 } } }, 1, 0, 0, 100, 70, 0, false)
local _, kElse = M.points({ { c = 0, pts = { 0, 0, 500, 0 } } }, 1, 0, 0, 100, 70, 0, false)
check(kRide == 0 and kElse == 0, "un vol ou un autre continent : aucun point")

-- 8) Un trait de 200 km qui passe près de toi : seuls les points visibles sont comptés, et jamais plus de 90
local far = { { c = 1, pts = { -100000, 0, 100000, 0 } } }
local t0 = os.clock()
local _, kFar = M.points(far, 1, 0, 0, 100, 70, 0, false)
check(kFar >= 10 and kFar <= 90 and os.clock() - t0 < 0.05, "très long trait : rien de calculé hors de la minicarte", kFar)
local _, kAway = M.points(north, 1, 0, 5000, 100, 70, 0, false)
check(kAway == 0, "chemin à 5 km : aucun point")
local many = { c = 1, pts = {} }
for i = 0, 400 do many.pts[#many.pts + 1] = (i % 2) * 90; many.pts[#many.pts + 1] = i * 0.2 - 40 end
local _, kMany = M.points({ many }, 1, 0, 0, 100, 70, 0, false)
check(kMany == 90, "chemin très sinueux : 90 points au plus", kMany)

---------------------------------------------------------------------------
-- 2) En jeu : la flèche mène quelque part, les points se posent sur la minicarte, carte du monde fermée
---------------------------------------------------------------------------
local function draw() M.tick(); ns.Chemins.finish(); M.tick(); return M.shown() end
ns:SetConfort("arrow", true); ns:SetConfort("arrowPathMini", true)
standAt(1411, 50, 50)
WorldMapFrame:Hide()
go(1411, 50, 30)
local n = draw()
check(n >= 5, "des points sur la minicarte, carte du monde fermée", n)
local visible = 0
for i = 1, n do if M.dots[i].core:IsShown() and M.dots[i].shade:IsShown() then visible = visible + 1 end end
check(visible == n, "chaque point a son ombre")
check(not (M.dots[n + 1] and M.dots[n + 1].core:IsShown()), "rien de trop")
-- Zoom de la minicarte : le tracé suit
RADIUS = 60
NOW = NOW + 1
M.step()
local nZoom = M.shown()
check(nZoom >= 5, "zoom de la minicarte : toujours tracé", nZoom)
RADIUS = 200
-- Immobile : rien n'est refait
NOW = NOW + 0.1
M.step()
local moved = 0
local old = M.dots[1].core.SetPoint
for i = 1, #M.dots do M.dots[i].core.SetPoint = function(...) moved = moved + 1; return old(...) end end
NOW = NOW + 0.1
M.step()
check(moved == 0, "immobile : aucun point reposé", moved)
for i = 1, #M.dots do M.dots[i].core.SetPoint = nil end
-- La place donnée à chaque point : minicarte qui tourne, puis carrée (lu sur les points eux-mêmes, pas sur le calcul)
local function placed()
  NOW = NOW + 1
  M.tick() -- (les points qui manquent sont créés avant d'être écoutés)
  for i = 1, #M.dots do M.dots[i].core.SetPoint = function(self, _, _, _, x, y) self._x, self._y = x, y end end
  NOW = NOW + 1
  M.tick()
  local t = {}
  for i = 1, M.shown() do t[i] = { M.dots[i].core._x, M.dots[i].core._y } end
  for i = 1, #M.dots do M.dots[i].core.SetPoint = nil end
  return t
end
local up = placed()
local okUp = #up >= 5
for _, q in ipairs(up) do if not (q[1] and q[2] > 8 and math.abs(q[1]) < q[2] * 0.5) then okUp = false end end
check(okUp, "en jeu, vers le nord : les points montent", #up .. " " .. tostring(up[1] and up[1][1]) .. "," .. tostring(up[1] and up[1][2]))
ROTATE, FACING = "1", math.pi / 2
local side = placed()
local okSide = #side >= 5
for _, q in ipairs(side) do if not (q[1] and q[1] > 8 and math.abs(q[2]) < q[1] * 0.5) then okSide = false end end
check(okSide, "en jeu, minicarte qui tourne, tourné vers l'ouest : le nord est à droite", #side)
ROTATE, FACING = "0", 0
standAt(1411, 50, 50)
go(1411, 20, 20)
draw()
local function farthest(t) local m = 0 for _, q in ipairs(t) do m = math.max(m, math.sqrt(q[1] ^ 2 + q[2] ^ 2)) end return m end
local rnd = farthest(placed())
SHAPE = "SQUARE"
local sqr = placed()
local inside = #sqr > 0
for _, q in ipairs(sqr) do if math.max(math.abs(q[1]), math.abs(q[2])) >= 66 then inside = false end end
check(rnd < 66 and farthest(sqr) > rnd + 5 and inside, "en jeu, minicarte carrée : le chemin va dans le coin sans sortir du cadre", rnd .. " puis " .. farthest(sqr))
SHAPE = nil
go(1411, 50, 30); draw()
-- Tout ce qui change le dessin le refait, par la minuterie seule (sans rien appeler d'autre)
do
  local function lit() local c = 0 for _, d in ipairs(M.dots) do if d.core:IsShown() or d.shade:IsShown() then c = c + 1 end end return c end
  local sets = 0
  for _, d in ipairs(M.dots) do local o = d.core.SetPoint; d.core.SetPoint = function(...) sets = sets + 1; return o(...) end end
  local function after(label, f)
    M.step(); NOW = NOW + 0.1; M.step(); sets = 0
    f(); NOW = NOW + 0.1; M.step()
    check(sets > 0, "redessiné : " .. label, sets)
  end
  after("zoom", function() RADIUS = 120 end); RADIUS = 200
  after("tu avances vers le nord", function() N = N + 5 end)
  after("tu avances vers l'est", function() W = W - 5 end)
  ROTATE = "1"
  after("tu tournes", function() FACING = 1 end); FACING, ROTATE = 0, "0"
  after("minicarte carrée", function() SHAPE = "SQUARE" end); SHAPE = nil
  local acc = ns.Theme.accent
  after("autre couleur de thème", function() ns.Theme.accent = function() return { 0.1, 0.2, 0.3 } end end)
  ns.Theme.accent = acc
  -- Plus de points hier qu'aujourd'hui : ceux en trop s'éteignent tous
  standAt(1411, 50, 50); go(1411, 50, 30); draw()
  local most = lit()
  standAt(1411, 50, 31); NOW = NOW + 1; M.step(); ns.Chemins.finish(); NOW = NOW + 1; M.step()
  check(M.shown() < most and lit() == M.shown(), "près de l'arrivée : aucun point en trop ne reste allumé", lit() .. " pour " .. M.shown())
  -- Le trajet change sans que tu bouges : relu dans la demi-seconde
  standAt(1411, 50, 50); go(1411, 50, 30); draw(); sets = 0
  go(1411, 80, 50); NOW = NOW + 0.6; M.step(); ns.Chemins.finish(); NOW = NOW + 0.6; M.step()
  check(sets > 0, "nouvelle destination, immobile : redessiné", sets)
  for _, d in ipairs(M.dots) do d.core.SetPoint = nil end
  go(1411, 50, 30); draw()
end
-- Sans destination : la minuterie ne touche plus aucun point
TRACK = nil; WAY = nil; A.forget(); A.refresh(true); draw()
local hides = 0
for i = 1, #M.dots do M.dots[i].core.Hide = function() hides = hides + 1 end end
for _ = 1, 20 do NOW = NOW + 0.05; M.step() end
check(hides == 0, "sans destination : vingt passages, aucun point touché", hides)
for i = 1, #M.dots do M.dots[i].core.Hide = nil end
go(1411, 50, 30); draw()
-- Plus de destination : plus de points
TRACK = nil; WAY = nil; A.forget(); A.refresh(true)
check(draw() == 0, "plus de destination : plus de points", M.shown())
go(1411, 50, 30)
check(draw() >= 5, "nouvelle destination : les points reviennent")
-- En donjon (pas de position) : rien
INSTANCE = true
check(draw() == 0, "en donjon : rien")
INSTANCE = false
check(draw() >= 5, "sorti : les points reviennent")
-- Les réglages
ns:SetConfort("arrowPathMini", false)
check(M.shown() == 0 and not M.dots[1].core:IsShown(), "réglage coupé : les points partent tout de suite")
M.step()
check(M.shown() == 0, "réglage coupé : rien ne revient")
ns:SetConfort("arrowPathMini", true)
check(draw() >= 5, "réglage remis : les points reviennent")
ns:SetConfort("arrow", false)
check(M.shown() == 0, "flèche coupée : plus de points")
ns:SetConfort("arrow", true)
-- Le chemin de la carte du monde reste indépendant
ns:SetConfort("arrowPath", false)
go(1411, 50, 30)
check(draw() >= 5, "chemin de la carte coupé : celui de la minicarte reste")
ns:SetConfort("arrowPath", true); ns:SetConfort("arrowPathMini", false)
WorldMapFrame:Show()
C.draw(); ns.Chemins.finish(); C.draw()
check(C.shown() >= 10 and M.shown() == 0, "et l'inverse : la carte seule", C.shown())

print(fails == 0 and "CHEMIN SUR LA MINICARTE : OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
