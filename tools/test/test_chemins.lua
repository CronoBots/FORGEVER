-- Chemins à pied (Chemins.lua), sur le vrai relief du jeu (ReliefData.lua) et les vraies places des cartes : le chemin
-- contourne les montagnes ; lieux des objectifs (QuetesCarte.lua) ; et aucun calcul ne prend plus de quelques millisecondes d'un coup.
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
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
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
-- Les gros arbres se contournent (01/01/2027, « je dois passer dans l'arbre ») : Gangrebois 41.5, 62.0, un tronc de 40 m
-- entre le joueur et les forces de Jaedenar (tools/relief/obstacles.js)
do
  local me = world(1448, 41.5, 62.0)
  local tree = { me[1] - 4, me[2] + 33 }
  for _, to in ipairs({ { 38.3, 59.5 }, { 36.6, 61.3 }, { 35, 59 } }) do
    local len3, cells3, direct = walk(1448, { 41.5, 62.0 }, to)
    local near = 1e9
    for i = 1, #(cells3 or {}) - 1 do
      local an, aw = C.pos(cells3[i]); local bn, bw = C.pos(cells3[i + 1])
      for s = 0, 20 do near = math.min(near, dist({ an + (bn - an) * s / 20, aw + (bw - aw) * s / 20 }, tree)) end
    end
    check("Gangrebois " .. to[1] .. ", " .. to[2] .. " : le chemin fait le tour de l'arbre", near > 25 and near < 1e9, math.floor(near))
    check("… sans détour absurde", len3 and len3 < direct * 2.5, len3)
  end
end
-- … et un arbre n'isole jamais un lieu : la rampe du plateau de départ de Mulgore reste ouverte
local up = walk(1412, { 47.5, 60 }, { 45.9, 84.3 })
check("Mulgore : du village au plateau du sud", up and up < 1500, up)
-- Le mont Hyjal (01/01/2027, capture : le chemin coupait les montagnes) : par les cinq tunnels de la gorge du Sombre murmure,
-- au sud du Berceau-de-l'Hiver ; les trois bouches du repaire des Grumegueules ; les Rives Claires ; l'île de Zéphras
do
  check("la zone de Hyjal a son relief", C.cell(1, world(2482, 55, 82.8)[1], world(2482, 55, 82.8)[2], 2) ~= nil)
  local function trip(m1, x1, y1, m2, x2, y2)
    local p1, p2 = world(m1, x1, y1), world(m2, x2, y2)
    local c, d, t = MAPS[m1][1], nil, nil
    local from, goal = C.cell(c, p1[1], p1[2], 6), C.cell(c, p2[1], p2[2], 6)
    C.start(function() local f = C.spread(c, goal, { [from] = true }); d = f[from] and C.metres(f[from]); t = d and C.follow(c, f, from, 5000) end); C.finish()
    return d, t
  end
  local d, t = trip(1452, 58.7, 39.7, 2482, 55, 82.8)
  check("Long-Guet → Contreforts souillés : à pied", d and d > 3500 and d < 5000, d)
  local mouth, near = world(1452, 51.3, 84.1), 1e9
  for _, k in ipairs(t or {}) do local n, w = C.pos(k); near = math.min(near, dist({ n, w }, mouth)) end
  check("… par le tunnel du sud", near < 60, near)
  d = trip(1452, 58.7, 39.7, 2482, 68.7, 46.8); check("… et jusqu'au Sommet d'Éternité, de l'autre côté du cratère", d and d > 6000, d)
  d = trip(1452, 58.7, 39.7, 1448, 55, 19); check("Berceau-de-l'Hiver → Gangrebois, par le repaire des Grumegueules", d and d < 4500, d)
  d = trip(1452, 58.7, 39.7, 1450, 50, 45); check("… et → Reflet-de-Lune", d and d < 5000, d)
  d = trip(1433, 30, 50, 2548, 59.6, 45.1); check("Carmines → Rives Claires", d and d < 4500, d)
  d = trip(2665, 65.8, 83.8, 2665, 57.7, 81); check("île de Zéphras : d'un quai à l'autre", d and d < 1500, d)
end
-- Passages (ponts, rampes) plus chers que la roue des distances : toujours pris (le plus cher de chaque continent)
for c = 0, 1 do
  local best
  for a, b, cost in (ns.RELIEF_LIENS[c] or ""):gmatch("(%d+),(%d+),(%d+)") do
    if not best or tonumber(cost) > best[3] then best = { tonumber(a), tonumber(b), tonumber(cost) } end
  end
  local d
  C.start(function() d = C.spread(c, best[1], { [best[2]] = true }) end); C.finish()
  check("continent " .. c .. " : le passage le plus cher (" .. best[3] .. ") est pris", d[best[2]] and d[best[2]] <= best[3] * 1.5, d[best[2]]) -- (un tunnel : la longueur de son couloir)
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
-- 3) Donjon : les monstres de chaque objectif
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
