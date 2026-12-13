-- Chemins à pied (Chemins.lua) et tournée de quêtes (Tournee.lua), sur le vrai relief du jeu (ReliefData.lua) et les vraies
-- places des cartes : le chemin contourne les montagnes, la tournée garde « prendre, faire, rendre » dans l'ordre, la flèche
-- suit la tournée et vise le prochain tournant, et aucun calcul ne prend plus de quelques millisecondes d'un coup.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 6, faction = "Horde", name = "Grosbras" }
local MAPS = dofile("tools/test/cartes_monde.lua")
NOW = 1000
function GetTime() return NOW end
debugprofilestop = function() return os.clock() * 1000 end
InCombatLockdown = function() return false end
IsInInstance = function() return false end
UnitOnTaxi = function() return false end
function UnitRace() return "Orc", "Orc", 2 end
function UnitClass() return "Guerrier", "WARRIOR", 1 end
local F = MockFrame
F.SetAlpha = function(s, v) s._alpha = v end
F.SetVertexColor = function(s, r, g, b) s._color = { r, g, b } end
F.SetRotation = function(s, r) s._rot = r end
F.SetShown = function(s, v) if v then s:Show() else s:Hide() end end
local TIP = {}
GameTooltip.SetOwner = function() TIP = {} end
GameTooltip.AddLine = function(_, t) TIP[#TIP + 1] = tostring(t) end

-- Le monde : vraies places des cartes
local HERE, N, W, FACING = 1411, 0, 0, 0
local function worldOf(map, x, y) local m = MAPS[map]; return m[4] - (m[4] - m[2]) * y, m[5] - (m[5] - m[3]) * x end
local function standAt(map, x, y) HERE = map; N, W = worldOf(map, x / 100, y / 100) end
CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(s) return s.x, s.y end } end
UnitPosition = function() return N, W, 0, MAPS[HERE][1] end
GetPlayerFacing = function() return FACING end
C_Map = {
  GetAreaInfo = function(id) return "Zone" .. id end,
  GetBestMapForUnit = function() return HERE end,
  GetPlayerMapPosition = function() end,
  GetMapInfo = function(id) local m = MAPS[id]; return m and { mapID = id, name = m[8], mapType = m[6], parentMapID = m[7] } or nil end,
  GetWorldPosFromMapPos = function(map, p) local n, w = worldOf(map, p.x, p.y); return MAPS[map][1], CreateVector2D(n, w) end,
  GetUserWaypoint = function() return nil end,
}
C_SuperTrack = { IsSuperTrackingCorpse = function() return false end, IsSuperTrackingUserWaypoint = function() return false end,
  GetSuperTrackedQuestID = function() return 0 end, IsSuperTrackingAnything = function() return false end }
-- Journal de quêtes
local LOG, DONE, OBJ = {}, {}, {}
C_QuestLog = C_QuestLog or {}
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.IsComplete = function(id) for _, q in ipairs(LOG) do if q.questID == id then return q.fini end end return false end
C_QuestLog.ReadyForTurnIn = C_QuestLog.IsComplete
C_QuestLog.GetAllCompletedQuestIDs = function() local t = {} for id in pairs(DONE) do t[#t + 1] = id end return t end
C_QuestLog.GetQuestObjectives = function(id) return OBJ[id] or {} end
C_QuestLog.GetTitleForQuestID = function(q) return "Quête " .. q end
C_QuestLog.GetNextWaypoint = function() end
C_QuestLog.GetQuestsOnMap = function() return {} end
local function quete(id, fini, objs) LOG[#LOG + 1] = { questID = id, title = "Quête " .. id, fini = fini, isHeader = false }; OBJ[id] = objs end

ns = LoadAddon("FORGEVER")
-- (aides des quêtes coupées pour tout le monde depuis la 3.10.2, Confort.lua : testées telles qu'elles reviendront)
for k in pairs(ns.CONFORT_PAUSED) do ns.CONFORT_PAUSED[k] = nil end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
for _, k in ipairs({ "questTour", "questValue" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
local fails = 0
local function check(label, ok, extra)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end
end
local C = ns.Chemins
local function dist(a, b) return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2) end
local function world(map, x, y) local n, w = worldOf(map, x / 100, y / 100); return { n, w } end
-- Chemin à pied entre deux points d'une carte : longueur en mètres et cases où il tourne
local function walk(map, a, b)
  local c = MAPS[map][1]
  local pa, pb = world(map, a[1], a[2]), world(map, b[1], b[2])
  local ka, kb = C.cell(c, pa[1], pa[2]), C.cell(c, pb[1], pb[2])
  local field, cells
  C.start(function() field = C.spread(c, kb, { [ka] = true }); cells = C.follow(c, field, ka) end)
  C.finish()
  return field[ka] and C.metres(field[ka]), cells, dist(pa, pb), c
end

---------------------------------------------------------------------------
-- 1) Le relief
---------------------------------------------------------------------------
check("relief des deux continents", ns.RELIEF and ns.RELIEF[0] and ns.RELIEF[1] and next(ns.RELIEF[0]) and next(ns.RELIEF[1]))
-- Durotar : de Tranchecolline au village de Sen'jin, un chemin presque droit
local len, cells, straight = walk(1411, { 52.0, 43.5 }, { 55.9, 74.7 })
check("Tranchecolline → Sen'jin : un chemin", len ~= nil)
check("presque tout droit (moins de 25 % de détour)", len and len < straight * 1.25 and len >= straight * 0.95, len and (math.floor(len) .. " m pour " .. math.floor(straight)))
-- Elwynn, au nord-ouest de Comté-de-l'Or : une crête qu'on ne grimpe pas entre les deux points, le chemin en fait le tour
local len2, cells2, straight2, c2 = walk(1429, { 48.7, 40.1 }, { 35.1, 27.0 })
check("de part et d'autre de la crête : un chemin", len2 ~= nil)
check("il contourne la crête (plus long que tout droit)", len2 and len2 > straight2 * 1.15 and len2 < straight2 * 2.5, len2 and (math.floor(len2) .. " m pour " .. math.floor(straight2)))
check("il tourne quelques fois, pas à chaque case", cells2 and #cells2 >= 3 and #cells2 < 40, cells2 and #cells2)
-- Chaque tournant tient dans la vallée : aucune case du chemin n'est fermée
local ok = true
for _, k in ipairs(cells2 or {}) do if not C.node(c2, k) then ok = false end end
check("chaque tournant est sur une case où l'on marche", ok)
if os.getenv("CHEMIN") then -- (contrôle à l'œil : tools/relief/voir.js)
  local f = io.open(os.getenv("CHEMIN"), "w")
  for _, k in ipairs(cells2 or {}) do local n, w = C.pos(k); f:write(n, ",", w, "\n") end
  f:close()
end
-- Un lieu sur un toit ou dans la montagne : la case où l'on marche la plus proche
local p = world(1429, 48.9, 41.6)
check("un lieu sans case : la plus proche", C.cell(0, p[1], p[2]) ~= nil)
check("rien en dehors du relief connu", C.cell(0, 30000, 30000) == nil and not C.has(530))
-- Passages (ponts, rampes) plus chers que la roue des distances : toujours pris (le plus cher de chaque continent)
for c = 0, 1 do
  local best
  for a, b, cost in (ns.RELIEF_LIENS[c] or ""):gmatch("(%d+),(%d+),(%d+)") do
    if not best or tonumber(cost) > best[3] then best = { tonumber(a), tonumber(b), tonumber(cost) } end
  end
  local d
  C.start(function() d = C.spread(c, best[1], { [best[2]] = true }) end); C.finish()
  check("continent " .. c .. " : le passage le plus cher (" .. best[3] .. ") est pris", d[best[2]] and d[best[2]] <= best[3], d[best[2]])
end

---------------------------------------------------------------------------
-- 2) Un calcul ne bloque jamais le jeu
---------------------------------------------------------------------------
-- (Mémoire vidée avant de mesurer : les 30 Mo laissés par les tests d'avant faisaient tomber une pause du ramasse-miettes
-- de Lua, 20 ms, au milieu de la mesure ; elle ne dit rien du découpage du calcul)
collectgarbage("collect")
local slices, worst, over = 0, 0, 0
do
  local c = 1
  local a, b = world(1411, 45, 10), world(1411, 55, 90)
  local ka, kb = C.cell(c, a[1], a[2]), C.cell(c, b[1], b[2])
  ns.Chemins.towns()
  local done = false
  C.start(function() local f = C.spread(c, kb, { [ka] = true }); done = f[ka] ~= nil end)
  while not done and slices < 5000 do
    local t0 = os.clock()
    local left = C.tick() -- (une image : le calcul s'arrête de lui-même au bout de 3 ms)
    local ms = (os.clock() - t0) * 1000
    worst = math.max(worst, ms)
    if ms > 8 then over = over + 1 end
    slices = slices + 1
    if left == 0 then break end
  end
  check("toute la longueur de Durotar : calcul fini", done)
end

---------------------------------------------------------------------------
-- 3) La tournée de quêtes : Durotar, niveau 6
---------------------------------------------------------------------------
standAt(1411, 52.0, 43.5) -- Tranchecolline
DONE[788], DONE[789], DONE[4641], DONE[792], DONE[1499], DONE[794] = true, true, true, true, true, true
-- Sarkoth : la griffe à rapporter (pas encore) ; plans d'attaque : 3 à détruire, le 2e fait
quete(790, false, { { type = "item", finished = false, text = "Griffe de Sarkoth : 0/1" } })
quete(786, false, { { type = "object", finished = false, text = "Plan 1" }, { type = "object", finished = true, text = "Plan 2" }, { type = "object", finished = false, text = "Plan 3" } })
quete(825, false, { { type = "item", finished = false, text = "Outils gnomes : 0/3" } })
quete(805, true, {})
-- Calculée image par image, comme en jeu (mémoire vidée d'abord, comme plus haut)
collectgarbage("collect")
ns.Tournee.refresh(0); RunTimers()
local tourSlices, tourWorst, tourOver = 0, 0, 0
while tourSlices < 20000 do
  local t0 = os.clock()
  local left = C.tick()
  local ms = (os.clock() - t0) * 1000
  tourWorst = math.max(tourWorst, ms)
  if ms > 8 then tourOver = tourOver + 1 end
  tourSlices = tourSlices + 1
  if left == 0 then break end
end
local steps = ns.Tournee.steps()
print(string.format("tournée calculée en %d images, la plus longue : %.1f ms", tourSlices, tourWorst))
-- (horloge du test à la milliseconde, autres programmes en même temps : une image sur toutes peut déborder un peu)
check("tournée : images de 8 ms au plus (une exception tolérée, jamais 15 ms)", tourOver <= 1 and tourWorst < 15, tourOver .. " au-delà, pire " .. tourWorst)
check("une tournée", #steps > 0, #steps)
local seen, order = {}, {}
for i, s in ipairs(steps) do for _, a in ipairs(s.acts) do order[#order + 1] = a; seen[a.q .. a.kind .. (a.key or "")] = i end end
check("la griffe de Sarkoth est à aller chercher", seen["790doi1"] ~= nil)
check("plans 1 et 3 à détruire, pas le 2e déjà fait", seen["786doo1"] and seen["786doo3"] and not seen["786doo2"])
local function before(a, b) return seen[a] and seen[b] and seen[a] <= seen[b] end
check("rendre après avoir fait (Sarkoth)", not seen["790give"] or before("790doi1", "790give"))
check("rendre après avoir fait (plans)", not seen["786give"] or (before("786doo1", "786give") and before("786doo3", "786give")))
-- Toute quête prise en route a ses objectifs et son rendu après elle
local bad = 0
for _, a in ipairs(order) do
  for _, b in ipairs(a.after) do if not seen[b.q .. b.kind .. (b.key or "")] or seen[b.q .. b.kind .. (b.key or "")] > seen[a.q .. a.kind .. (a.key or "")] then bad = bad + 1 end end
end
check("chaque étape après ses préalables", bad == 0, bad)
-- L'ordre trouvé n'est pas plus long qu'en allant toujours au plus proche
local len = ns.Tournee.len()
check("longueur connue", len > 0, len)
-- Refaite un peu plus loin : la même première étape (la flèche ne saute pas d'un objectif à l'autre)
local firstTitle = ns.Tournee.title(steps[1])
standAt(1411, 52.3, 44.0)
ns.Tournee.now()
check("refaite deux pas plus loin : même première étape", ns.Tournee.steps()[1] and ns.Tournee.title(ns.Tournee.steps()[1]) == firstTitle, ns.Tournee.steps()[1] and ns.Tournee.title(ns.Tournee.steps()[1]))
standAt(1411, 52.0, 43.5)
steps = ns.Tournee.now()
-- Deux lieux voisins ne font qu'une étape
local close = 0
for i = 2, #steps do if dist({ steps[i].at.n, steps[i].at.w }, { steps[i - 1].at.n, steps[i - 1].at.w }) < 30 then close = close + 1 end end
check("deux étapes de suite ne sont jamais au même endroit", close == 0, close)
-- Quêtes qui ne rapportent presque rien (Recompenses.lua) : laissées de côté et comptées ; celles qui valent le détour d'abord
do
  local function takes(tier)
    local n = 0
    for _, s in ipairs(ns.Tournee.steps()) do
      for _, a in ipairs(s.acts) do
        local v = a.kind == "take" and ns.QuestValue(a.q)
        if v and v.tier == tier then n = n + 1 end
      end
    end
    return n
  end
  ns:SetConfort("questTourLow", false); ns.Tournee.now()
  local withLow = takes("low")
  ns:SetConfort("questTourLow", true); ns.Tournee.now()
  check("tournée : aucune quête peu utile à prendre", takes("low") == 0)
  check("… elles sont comptées (" .. withLow .. " dans la tournée sans l'option)", withLow > 0 and ns.Tournee.low() >= withLow, ns.Tournee.low())
  check("… et celles qui valent le détour y sont", takes("top") > 0, takes("top"))
  standAt(1411, 52.0, 43.5); steps = ns.Tournee.now()
end

-- Journal qui bouge sans cesse : lu une fois pour toute une rafale ; un objectif fini refait la tournée
do
  local calls, get = 0, C_QuestLog.GetQuestObjectives
  local doneCalls, getDone = 0, C_QuestLog.GetAllCompletedQuestIDs
  C_QuestLog.GetQuestObjectives = function(id) calls = calls + 1; return get(id) end
  C_QuestLog.GetAllCompletedQuestIDs = function() doneCalls = doneCalls + 1; return getDone() end
  for _ = 1, 40 do FireEvent("QUEST_LOG_UPDATE") end
  check("rafale de 40 mises à jour du journal : rien lu tout de suite", calls == 0, calls)
  RunTimers()
  check("puis lu une seule fois", calls > 0 and calls <= #LOG * 2, calls)
  check("sans relire les quêtes déjà rendues", doneCalls == 0, doneCalls)
  C_QuestLog.GetQuestObjectives, C_QuestLog.GetAllCompletedQuestIDs = get, getDone
  OBJ[790][1].finished = true
  FireEvent("QUEST_LOG_UPDATE"); RunTimers(); C.finish()
  local still = false
  for _, s in ipairs(ns.Tournee.steps()) do for _, a in ipairs(s.acts) do if a.q == 790 and a.kind == "do" then still = true end end end
  check("griffe ramassée : plus à aller chercher", not still)
  OBJ[790][1].finished = false
  FireEvent("QUEST_LOG_UPDATE"); RunTimers(); C.finish()
  steps = ns.Tournee.steps()
end

-- Étapes passées à la main (clic droit) : une quête à prendre passée emporte ses objectifs et son rendu ; les objectifs
-- passés d'une quête du journal ne reviennent pas par la place que montre le jeu
do
  local qp = ns._Fleche.questPlace
  ns._Fleche.questPlace = function() return 1411, 0.45, 0.6 end -- (le jeu montre une place pour toute quête)
  local function acts(q, kind, key)
    local n = 0
    for _, s in ipairs(ns.Tournee.steps()) do for _, a in ipairs(s.acts) do
      if a.q == q and (not kind or a.kind == kind) and (not key or a.key == key) then n = n + 1 end
    end end
    return n
  end
  ns.Tournee.now()
  local taken, sarkoth
  for round = 1, 60 do
    local s = ns.Tournee.steps()[1]
    if not s then break end
    local a = s.acts[1]
    if a.kind == "take" and #s.acts == 1 and not taken then taken = a.q end
    if a.q == 790 and a.kind == "do" then sarkoth = true end
    ns.Tournee.skip(); RunTimers(); C.finish(); RunTimers(); C.finish()
    if taken and sarkoth then break end
  end
  check("quête à prendre passée : ni ses objectifs ni son rendu", taken and acts(taken) == 0, taken)
  check("objectif passé : pas remplacé par la place du jeu", sarkoth and acts(790, "do") == 0, acts(790, "do"))
  ns._Fleche.questPlace = qp
  ns.Tournee.resume(); RunTimers(); C.finish()
  check("reprise : les étapes passées reviennent", acts(790, "do") > 0)
end

-- Une erreur pendant le calcul : notée, la tournée se vide proprement, le calcul suivant repart
do
  local lib, logged = ns._QuestLib, nil
  local md, le = lib.mapData, ns.LogError
  lib.mapData = function() error("panne") end
  ns.LogError = function(_, e) logged = tostring(e) end
  ns.Tournee.now()
  check("erreur de calcul : notée, tournée vide", logged and logged:find("panne", 1, true) and #ns.Tournee.steps() == 0, logged)
  lib.mapData, ns.LogError = md, le
  steps = ns.Tournee.now()
  check("puis le calcul suivant repart", #steps > 0)
end

-- La solution : jamais plus longue que le plus proche d'abord, sur des lieux tirés au hasard (sans relief)
do
  local seed = 7
  local function rnd() seed = (seed * 16807) % 2147483647; return seed / 2147483647 end
  local worse = 0
  for round = 1, 12 do
    local pts = { [0] = { 0, 0 } }
    local acts = {}
    for q = 1, 10 do
      local t = { q = q, kind = "take", opts = {}, after = {} }
      local d = { q = q, kind = "do", key = "m1", opts = {}, after = { t } }
      local g = { q = q, kind = "give", opts = {}, after = { d } }
      for _, a in ipairs({ t, d, g }) do
        local n = a.kind == "do" and 3 or 1
        for _ = 1, n do pts[#pts + 1] = { rnd() * 2000, rnd() * 2000 }; a.opts[#a.opts + 1] = #pts end
        acts[#acts + 1] = a
      end
    end
    local D = {}
    for i = 0, #pts do D[i] = {}; for j = 0, #pts do D[i][j] = dist(pts[i], pts[j]) end end
    -- Plus proche d'abord, pour comparer
    local doneA, here, greedy = {}, 0, 0
    for _ = 1, #acts do
      local bi, bo, bd
      for i, a in ipairs(acts) do
        local ready = not doneA[i]
        for _, b in ipairs(a.after) do for j, x in ipairs(acts) do if x == b and not doneA[j] then ready = false end end end
        if ready then for _, o in ipairs(a.opts) do if not bd or D[here][o] < bd then bi, bo, bd = i, o, D[here][o] end end end
      end
      doneA[bi] = true; greedy = greedy + bd; here = bo
    end
    local _, best = ns._TourSolve(acts, D, 40, round)
    if best > greedy + 0.5 then worse = worse + 1 end
  end
  check("jamais plus long qu'au plus proche d'abord (12 essais)", worse == 0, worse)
end

---------------------------------------------------------------------------
-- 4) La flèche suit la tournée, par le chemin à pied
---------------------------------------------------------------------------
local A = ns._Fleche
standAt(1411, 50.0, 50.0) -- (un peu à l'écart de la première étape)
ns.Tournee.now()
A.refresh(true)
local win, target, leg = A.get()
check("la flèche vise la première étape de la tournée", target and target.tour and target.name == ns.Tournee.title(ns.Tournee.steps()[1]), target and target.name)
check("« Étape 1 sur … » sous le nom", target and target.sub and target.sub:find("1") ~= nil, target and target.sub)
C.finish()
win, target, leg = A.get()
check("chemin à pied calculé pour l'étape", leg and leg.field ~= nil)
A.step(win, 0.3)
check("distance à pied affichée", win and win.dist and (win.dist._text or ""):find("m") ~= nil, win and win.dist and win.dist._text)
-- Clic droit : l'étape est passée, la flèche va à la suivante
local first = target and target.name
local n0 = #ns.Tournee.steps()
ns.Tournee.skip(); RunTimers(); C.finish(); RunTimers(); C.finish()
check("étape passée : une de moins", #ns.Tournee.steps() < n0 or ns.Tournee.steps()[1] and ns.Tournee.title(ns.Tournee.steps()[1]) ~= first)
-- Coupée : plus de tournée
ns:SetConfort("questTour", false); RunTimers()
check("option coupée : la flèche ne suit plus la tournée", ns.Tournee.target() == nil)
ns:SetConfort("questTour", true); RunTimers(); C.finish()
check("option remise : la tournée revient", #ns.Tournee.steps() > 0)
-- Dans une autre zone, avant que la tournée y soit refaite : pas d'étape de l'ancienne zone
standAt(1412, 50, 50)
check("autre zone : plus d'étape de la zone d'avant", ns.Tournee.target() == nil)
standAt(1411, 52.0, 43.5)
-- Quête suivie : choisie par toi, la flèche la suit ; changée par le jeu juste après une quête prise, la tournée continue
do
  local TRACK = 0
  C_SuperTrack.GetSuperTrackedQuestID = function() return TRACK end
  local wp = C_QuestLog.GetNextWaypoint
  C_QuestLog.GetNextWaypoint = function(q) if q == 790 or q == 786 then return 1411, 0.41, 0.67 end end
  NOW = NOW + 60; TRACK = 790; FireEvent("SUPER_TRACKING_CHANGED"); RunTimers()
  local _, t1 = A.get()
  check("quête choisie à la main : la flèche la suit", t1 and not t1.tour, t1 and t1.name)
  NOW = NOW + 60; FireEvent("QUEST_ACCEPTED", 1, 805); NOW = NOW + 1; TRACK = 786; FireEvent("SUPER_TRACKING_CHANGED"); RunTimers()
  local _, t2 = A.get()
  check("le jeu suit une autre quête juste après une quête prise : la tournée continue", t2 and t2.tour, t2 and t2.name)
  NOW = NOW + 60; FireEvent("QUEST_TURNED_IN", 805); NOW = NOW + 1; TRACK = 790; FireEvent("SUPER_TRACKING_CHANGED"); RunTimers()
  local _, t3 = A.get()
  check("puis revient tout seul à l'ancienne : la tournée continue", t3 and t3.tour, t3 and t3.name)
  NOW = NOW + 60; TRACK = 0; FireEvent("SUPER_TRACKING_CHANGED"); RunTimers()
  C_QuestLog.GetNextWaypoint = wp
end

---------------------------------------------------------------------------
-- 5) Carte du monde : les étapes numérotées et le chemin à pied
---------------------------------------------------------------------------
do
  local cv = CreateFrame("Frame")
  cv.GetWidth = function() return 1000 end
  cv.GetHeight = function() return 667 end
  local made = 0
  cv.CreateLine = function()
    made = made + 1
    local l = CreateFrame("Frame")
    l.SetThickness = function() end; l.SetStartPoint = function() end; l.SetEndPoint = function() end
    l.SetColorTexture = function(s, r, g, b, a) s._alpha = a end
    return l
  end
  WorldMapFrame = CreateFrame("Frame")
  WorldMapFrame.ScrollContainer = { Child = cv }
  WorldMapFrame.GetMapID = function() return 1411 end
  WorldMapFrame.GetCanvasScale = function() return 1 end
  WorldMapFrame:Show()
  local M = ns._TourMap
  M.draw()
  local shown = 0
  for _, m in ipairs(M.marks) do if m._shown then shown = shown + 1 end end
  local want = math.min(#ns.Tournee.steps(), 12)
  check("carte : une marque numérotée par étape (12 au plus)", shown == want, shown .. " pour " .. want)
  check("carte : la 1re marque porte le 1", M.marks[1] and tostring(M.marks[1].num._text) == "1")
  check("carte : en attendant le chemin, un trait droit", M.nLines >= want)
  local before = M.nLines
  C.finish(); RunTimers()
  M.draw()
  check("carte : puis le chemin à pied, trait par trait", M.nLines > before, M.nLines .. " traits (avant " .. before .. ")")
  -- Carte ouverte, tu fais quelques pas : pas de nouveau calcul (sinon un à chaque pas). (Le dessin d'avant a pu
  -- demander le dernier bout de chemin : fini d'abord.)
  C.finish()
  local n0, w0 = N, W
  N = N + 5; W = W + 5
  M.draw()
  check("carte : quelques pas, pas de nouveau calcul", C.finish() == 0)
  N, W = n0, w0
  -- Survol : l'infobulle dit l'étape et ce qu'on y fait
  M.marks[1]._scripts.OnEnter(M.marks[1])
  check("carte : infobulle « Étape 1 »", TIP[1] and TIP[1]:find("1") ~= nil and TIP[2] ~= nil, TIP[1])
  -- Une autre carte : rien
  WorldMapFrame.GetMapID = function() return 1429 end
  M.draw()
  check("carte d'une autre zone : pas de tournée", not M.layer._shown)
  WorldMapFrame:Hide()
end

---------------------------------------------------------------------------
-- 6) Donjon : les monstres de chaque objectif
---------------------------------------------------------------------------
check("boss des objectifs de donjon connus", ns.QUEST_BOSSES and next(ns.QUEST_BOSSES) ~= nil)
local vanCleef = false
for _, raw in pairs(ns.QUEST_BOSSES or {}) do if raw:find("639") then vanCleef = true end end
check("Edwin VanCleef dans un objectif des Mortemines", vanCleef)
check("lieux des objectifs : Sarkoth à Durotar", ns._QuestSpots(1411)[790] and ns._QuestSpots(1411)[790].i1 and #ns._QuestSpots(1411)[790].i1 >= 1)
local s = ns._QuestSpots(1411)[790].i1[1]
check("Sarkoth : près de 40,67 sur la carte", s and math.abs(s.x - 40.5) < 1 and math.abs(s.y - 66.8) < 1, s and (s.x .. "," .. s.y))

print(string.format("calcul découpé en %d images, la plus longue : %.1f ms", slices, worst))
check("images de 8 ms au plus (une exception tolérée, jamais 15 ms)", over <= 1 and worst < 15, over .. " au-delà, pire " .. worst)
print(fails == 0 and "tout est bon" or (fails .. " ÉCHEC(S)"))
