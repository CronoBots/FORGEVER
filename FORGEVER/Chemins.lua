local _, ns = ...

-- FORGEVER — Chemins à pied. Le relief officiel du jeu (ReliefData.lua) dit, case par case (16,7 m), où l'on peut marcher ou
-- nager : un chemin contourne donc montagnes et ravins, au lieu de viser tout droit. Sert à la flèche (ConfortFleche.lua)
-- et à la tournée de quêtes (Tournee.lua).
-- Un calcul ne bloque jamais le jeu : il avance de quelques millisecondes par image, et rend sa réponse quand il a fini.

local R = ns.RELIEF or {}
local TILE, CELL = 1600 / 3, 50 / 3 -- côté d'un morceau de carte et d'une case, en mètres
local TOP = 32 * TILE -- bord nord et bord ouest d'un continent
local ROW = 4096 -- numéro d'une case : rang × 4096 + colonne
local floor, byte, sqrt, max, abs = math.floor, string.byte, math.sqrt, math.max, math.abs
local UNIT = CELL / 10 -- un pas tout droit coûte 10, en biais 14

---------------------------------------------------------------------------
-- Les cases
---------------------------------------------------------------------------
-- Voisines : est, sud, sud-est, sud-ouest, puis les mêmes dans l'autre sens
local DELTA = { 1, ROW, ROW + 1, ROW - 1, -1, -ROW, -ROW - 1, -ROW + 1 }
local STEP = { 10, 10, 14, 14, 10, 10, 14, 14 }
local NEAR = {} -- [voisines ouvertes, de 0 à 255] = { écart, coût, écart, coût… }
for m = 0, 255 do
  local t = {}
  for i = 1, 8 do if floor(m / 2 ^ (i - 1)) % 2 == 1 then t[#t + 1] = DELTA[i]; t[#t + 1] = STEP[i] end end
  NEAR[m] = t
end
-- Ce que coûte une case : la terre, l'eau (on nage deux fois moins vite), une ville de l'autre camp (à contourner)
local WATER, ENEMY = 256, 512
local COST = { [0] = 1, 2, 3, 3 }
local ALL_OPEN = { [0] = 1, 2, 1, 2 } -- (départ dans une ville de l'autre camp : on en sort par le plus court)
local RING = 14 * 6 + 1

local digTunnels
local land -- { c, tiles (morceaux dépliés), node (cases déjà lues), links, towns }
local function unfold(s) return (s:gsub("([#-C])([_-~])", function(c, n) return c:rep(byte(n) - 93) end)) end
local function open(c)
  if land and land.c == c then return land end
  if not R[c] then return nil end
  land = { c = c, tiles = {}, node = {}, links = {}, nodes = 0, near = {}, ring = RING }
  for a, b, cost in ((ns.RELIEF_LIENS or {})[c] or ""):gmatch("(%d+),(%d+),(%d+)") do
    a, b, cost = tonumber(a), tonumber(b), tonumber(cost)
    -- (la roue des distances doit dépasser le plus long passage, sinon il serait jeté avant son tour)
    if cost + 1 > land.ring then land.ring = cost + 1 end
    land.links[a] = land.links[a] or {}; land.links[b] = land.links[b] or {}
    table.insert(land.links[a], { b, cost }); table.insert(land.links[b], { a, cost })
  end
  digTunnels(land)
  return land
end
-- Villes de l'autre camp : autour de ses maîtres de vol
local CAPITAL = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }
local function towns(l)
  if l.towns then return l.towns end
  l.towns = {}
  local f = ns._Fleche
  local mine = UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A"
  for _, v in ipairs(f and ns.LIEUX and ns.LIEUX.vols or {}) do
    if not v[5]:find(mine, 1, true) then
      local c, n, w = f.world(v[2], v[3] / 100, v[4] / 100)
      if c == l.c then l.towns[#l.towns + 1] = { (TOP - n) / CELL, (TOP - w) / CELL, CAPITAL[v[2]] and 20 or 6 } end
    end
  end
  return l.towns
end
-- Les villes qui touchent un morceau de 32 × 32 cases (le plus souvent aucune)
local function townsNear(l, r, c)
  local t = floor(r / 32) * 64 + floor(c / 32)
  local list = l.near[t]
  if list then return list end
  list = {}
  local r0, c0 = floor(r / 32) * 32, floor(c / 32) * 32
  for _, x in ipairs(towns(l)) do
    if x[1] + x[3] >= r0 and x[1] - x[3] <= r0 + 32 and x[2] + x[3] >= c0 and x[2] - x[3] <= c0 + 32 then list[#list + 1] = x end
  end
  l.near[t] = list
  return list
end
local function raw(l, k)
  local r, c = floor(k / ROW), k % ROW
  local t = floor(r / 32) * 64 + floor(c / 32)
  local s = l.tiles[t]
  if s == nil then
    s = R[l.c][t]
    s = s and unfold(s) or false
    l.tiles[t] = s
  end
  return s and byte(s, (r % 32) * 32 + c % 32 + 1) - 35 or 0
end
-- Une case : ses voisines ouvertes (0 à 255), plus 256 si c'est de l'eau, plus 512 en ville ennemie ; false si on n'y va pas
local function node(l, k)
  local v = l.node[k]
  if v ~= nil then return v end
  local a = raw(l, k)
  if a == 0 then l.node[k] = false; l.nodes = l.nodes + 1 return false end
  a = a - 1
  v = a % 16
  if a >= 16 then v = v + WATER end
  local b = raw(l, k - 1); if b > 0 and (b - 1) % 2 == 1 then v = v + 16 end
  b = raw(l, k - ROW); if b > 0 and floor((b - 1) / 2) % 2 == 1 then v = v + 32 end
  b = raw(l, k - ROW - 1); if b > 0 and floor((b - 1) / 4) % 2 == 1 then v = v + 64 end
  b = raw(l, k - ROW + 1); if b > 0 and floor((b - 1) / 8) % 2 == 1 then v = v + 128 end
  local r, c = floor(k / ROW), k % ROW
  for _, t in ipairs(townsNear(l, r, c)) do
    if (r - t[1]) ^ 2 + (c - t[2]) ^ 2 < t[3] * t[3] then v = v + ENEMY break end
  end
  -- (pas plus de 150 000 cases en mémoire : au-delà, on repart de zéro, elles se relisent vite)
  l.nodes = l.nodes + 1
  if l.nodes > 150000 then l.node, l.nodes = {}, 0 end
  l.node[k] = v
  return v
end

local posOf
-- Le dedans des tunnels (ns.RELIEF_TUNNELS) : { pts = { n, w, … }, cum = { mètres depuis le début }, len, a, b (cases des deux
-- bouches) }. Le passage d'une bouche à l'autre coûte alors la vraie longueur du couloir.
function digTunnels(l)
  l.tunnels = {}
  for _, raw in ipairs((ns.RELIEF_TUNNELS or {})[l.c] or {}) do
    local t = { pts = {}, cum = {}, len = 0 }
    for n, w in raw:gmatch("(-?%d+),(-?%d+)") do
      local p = t.pts
      p[#p + 1] = tonumber(n); p[#p + 1] = tonumber(w)
      if #p > 2 then t.len = t.len + sqrt((p[#p - 1] - p[#p - 3]) ^ 2 + (p[#p] - p[#p - 2]) ^ 2) end
      t.cum[#t.cum + 1] = t.len
    end
    local p, best = t.pts, 200
    for a, list in pairs(l.links) do
      local an, aw = posOf(a)
      local d = sqrt((an - p[1]) ^ 2 + (aw - p[2]) ^ 2)
      if d < best then
        for _, x in ipairs(list) do
          local bn, bw = posOf(x[1])
          local e = d + sqrt((bn - p[#p - 1]) ^ 2 + (bw - p[#p]) ^ 2)
          if e < best then best, t.a, t.b = e, a, x[1] end
        end
      end
    end
    if t.a then
      local cost = floor(t.len / UNIT + 0.5)
      if cost + 1 > l.ring then l.ring = cost + 1 end
      for _, x in ipairs(l.links[t.a]) do if x[1] == t.b then x[2] = cost end end
      for _, x in ipairs(l.links[t.b]) do if x[1] == t.a then x[2] = cost end end
      l.tunnels[#l.tunnels + 1] = t
    end
  end
end

local function keyAt(n, w) return floor((TOP - n) / CELL) * ROW + floor((TOP - w) / CELL) end
function posOf(k) return TOP - (floor(k / ROW) + 0.5) * CELL, TOP - (k % ROW + 0.5) * CELL end
-- La case où l'on marche la plus proche d'un lieu (un toit, une grotte, un comptoir dans une maison)
local function cellAt(c, n, w, reach)
  local l = open(c)
  if not l then return nil end
  local k = keyAt(n, w)
  if node(l, k) then return k end
  for ring = 1, reach or 8 do
    local best, bd
    for dr = -ring, ring do
      for dc = -ring, ring, (dr == ring or dr == -ring) and 1 or 2 * ring do
        local o = k + dr * ROW + dc
        if node(l, o) then
          local a, b = posOf(o)
          local d = (a - n) ^ 2 + (b - w) ^ 2
          if not bd or d < bd then best, bd = o, d end
        end
      end
    end
    if best then return best end
  end
end

---------------------------------------------------------------------------
-- Les calculs, un peu à chaque image
---------------------------------------------------------------------------
local jobs, runner = {}, nil
local clock = debugprofilestop or function() return 0 end
local started, budget, inside = 0, 3, false
-- (hors d'un calcul en cours, rien à attendre : on continue)
local function breathe() if inside and clock() - started > budget then coroutine.yield() end end
local function work()
  started = clock()
  budget = (InCombatLockdown and InCombatLockdown()) and 1 or 3
  while jobs[1] do
    local j = jobs[1]
    if j.cancelled then table.remove(jobs, 1)
    else
      inside = true
      local ok, err = coroutine.resume(j.co)
      inside = false
      if not ok then
        if ns.LogError then pcall(ns.LogError, ns, err) end
        if j.fail then pcall(j.fail, err) end
      end
      if jobs[1] == j and coroutine.status(j.co) == "dead" then table.remove(jobs, 1) end
      if clock() - started > budget then return end
    end
  end
  if runner then runner:Hide() end
end
-- first : passe devant les autres (la flèche, pendant que la tournée se calcule) ; fail : appelé si le calcul échoue.
-- Lua 5.1 du jeu : jamais de pcall autour de ce qui se met en pause (breathe) ; l'erreur arrive ici, à fail.
local function start(fn, first, fail)
  local j = { co = coroutine.create(fn), fail = fail }
  if first then
    local at = 1
    while jobs[at] and jobs[at].first do at = at + 1 end
    j.first = true
    table.insert(jobs, at, j)
  else jobs[#jobs + 1] = j end
  if not runner then runner = CreateFrame("Frame"); runner:SetScript("OnUpdate", work) end
  runner:Show()
  return j
end

-- Distances à pied depuis une case, de proche en proche. wanted : { [case] = true }, arrêt quand toutes sont atteintes ;
-- extra : ce qu'on explore encore après la dernière (la flèche garde ainsi le chemin si tu t'écartes un peu).
-- Pas plus loin que quatre fois et demie la plus longue ligne droite (Hyjal : on y entre par un bout, on en fait le tour) : une case qu'on ne peut pas atteindre ne fait pas lire tout le
-- continent. from : une case, ou plusieurs { [case] = coût de départ } (les bouches d'un tunnel où se trouve l'arrivée).
-- Rend { [case] = coût } et le nombre de cases voulues jamais atteintes. À appeler dans un calcul (start).
local LIMIT = 60000 -- cases lues au plus
local function spread(c, from, wanted, extra)
  local l = open(c)
  local left, far = 0, 0
  local src = type(from) == "table" and from or { [from] = 0 }
  for k in pairs(wanted or {}) do
    left = left + 1
    for s in pairs(src) do far = max(far, sqrt((floor(k / ROW) - floor(s / ROW)) ^ 2 + (k % ROW - s % ROW) ^ 2)) end
  end
  local cap = far * 45 + 300 + (extra or 0)
  local dist = {}
  local settled, ring = {}, {}
  local RN = l.ring
  for i = 0, RN - 1 do ring[i] = {} end
  local d, waiting, count, stop = 0, 0, 0, nil
  local enemy = false
  for k, v in pairs(src) do
    dist[k] = v; waiting = waiting + 1
    local b = ring[v % RN]; b[#b + 1] = k
    if (node(l, k) or 0) >= ENEMY then enemy = true end
  end
  local cells = l.node
  local cost = enemy and ALL_OPEN or COST
  while waiting > 0 do
    local b = ring[d % RN]
    local i = 1
    while b[i] do
      local k = b[i]
      i = i + 1
      waiting = waiting - 1
      if dist[k] == d and not settled[k] then
        settled[k] = true
        count = count + 1
        if wanted and wanted[k] then left = left - 1; if left == 0 and not stop then stop = d + (extra or 0) end end
        -- (toutes les 16 cases : chacune lit ses 8 voisines, 128 à la suite prenaient jusqu'à 22 ms)
        if count % 16 == 0 then breathe() end
        local v = cells[k]; if v == nil then v = node(l, k) end
        local near = v and NEAR[v % 256] or NEAR[0]
        for j = 1, #near, 2 do
          local o = k + near[j]
          if not settled[o] then
            local u = cells[o]; if u == nil then u = node(l, o) end
            if u then
              local e = d + near[j + 1] * cost[floor(u / 256)]
              local was = dist[o]
              if not was or e < was then
                dist[o] = e
                local t = ring[e % RN]
                t[#t + 1] = o
                waiting = waiting + 1
              end
            end
          end
        end
        for _, x in ipairs(l.links[k] or {}) do -- (pont, ascenseur, rampe : ce que le relief seul ne montre pas)
          local e = d + x[2]
          if not settled[x[1]] and (not dist[x[1]] or e < dist[x[1]]) then
            dist[x[1]] = e
            local t = ring[e % RN]
            t[#t + 1] = x[1]
            waiting = waiting + 1
          end
        end
      end
    end
    if i > 1 then ring[d % RN] = {} end
    if (stop and d >= stop) or d > cap or count > LIMIT then break end
    d = d + 1
  end
  -- Seules les distances sûres restent
  for k in pairs(dist) do if not settled[k] then dist[k] = nil end end
  if type(from) == "table" then dist.src = from end -- (follow : où s'arrêter)
  return dist, left
end

---------------------------------------------------------------------------
-- Suivre un chemin : field = distances depuis l'arrivée
---------------------------------------------------------------------------
local function downhill(l, field, k)
  local v = node(l, k)
  if not v then return nil end
  local best, bd
  local near = NEAR[v % 256]
  for j = 1, #near, 2 do
    local o = k + near[j]
    local e = field[o]
    if e and (not bd or e + near[j + 1] * 0.001 < bd) then best, bd = o, e + near[j + 1] * 0.001 end
  end
  -- (un passage ne se prend que s'il est vraiment sur le plus court chemin)
  for _, x in ipairs(l.links[k] or {}) do local e = field[x[1]]; if e and e + x[2] <= field[k] and (not bd or e < bd) then best, bd = x[1], e end end
  if bd and field[k] and bd < field[k] then return best end
end
-- Peut-on aller tout droit d'une case à l'autre sans que ça coûte plus que le chemin ?
local function straight(l, a, b, allowed)
  local r, c = floor(a / ROW), a % ROW
  local dr, dc = floor(b / ROW) - r, b % ROW - c
  local n = max(abs(dr), abs(dc))
  local at, cost = a, 0
  for i = 1, n do
    local k = floor(r + dr * i / n + 0.5) * ROW + floor(c + dc * i / n + 0.5)
    local near, ok = NEAR[(node(l, at) or 0) % 256], false
    for j = 1, #near, 2 do
      if at + near[j] == k then cost = cost + near[j + 1] * COST[floor(node(l, k) / 256)]; ok = true break end
    end
    if not ok or cost > allowed + 4 then return false end
    at = k
  end
  return true
end
-- Chemin d'une case à l'arrivée : les cases où il tourne. most : pas plus de cases que ça (la flèche regarde devant toi)
local function follow(c, field, from, most)
  local l = open(c)
  if not (l and field[from]) then return nil end
  local cells, k = { from }, from
  local src = field.src
  while field[k] > (src and src[k] or 0) and #cells < (most or 5000) do
    if #cells % 64 == 0 then breathe() end
    k = downhill(l, field, k)
    if not k then return nil end
    cells[#cells + 1] = k
  end
  local out, i = { from }, 1
  while i < #cells do
    if #out % 16 == 0 then breathe() end
    local j = i + 1
    -- Par bonds : on essaie loin d'abord
    local hop = 32
    while hop >= 1 do
      local t = j + hop
      if t <= #cells and straight(l, cells[i], cells[t], field[cells[i]] - field[cells[t]]) then j = t else hop = floor(hop / 2) end
    end
    out[#out + 1] = cells[j]
    i = j
  end
  return out
end

---------------------------------------------------------------------------
-- D'un lieu à un autre, tournant par tournant : dehors, dans un tunnel connu, ou hors d'une grotte par où tu es entré
---------------------------------------------------------------------------
-- Le point d'une ligne { n, w, n, w… } le plus proche : début de son segment (indice du n), écart, part du segment (0 à 1).
-- from, to : seulement ces segments-là
local function project(pts, n, w, from, to)
  local best, bd, bt
  for i = from or 1, math.min(to or #pts, #pts - 3), 2 do
    local an, aw = pts[i], pts[i + 1]
    local dn, dw = pts[i + 2] - an, pts[i + 3] - aw
    local len = dn * dn + dw * dw
    local t = len > 0 and ((n - an) * dn + (w - aw) * dw) / len or 0
    t = t < 0 and 0 or t > 1 and 1 or t
    local d = (an + dn * t - n) ^ 2 + (aw + dw * t - w) ^ 2
    if not bd or d < bd then best, bd, bt = i, d, t end
  end
  return best, bd and sqrt(bd), bt
end
-- Les couloirs où l'on se trouve : { t, at = mètres depuis le début, i = segment }
local function under(l, n, w, reach)
  local out, least = {}, reach
  for _, t in ipairs(l.tunnels) do
    local i, d, part = project(t.pts, n, w)
    if i and d <= reach then
      local k = (i + 1) / 2
      out[#out + 1] = { t = t, d = d, i = i, at = t.cum[k] + (t.cum[k + 1] - t.cum[k]) * part }
      least = math.min(least, d)
    end
  end
  for j = #out, 1, -1 do if out[j].d > least + 6 then table.remove(out, j) end end
  return out
end
-- Le long d'un couloir, d'un point (segment i) à une bouche, ou à un autre point (segment j)
local function along(pts, t, i, back, j)
  if back then for k = i, j and j + 2 or 1, -2 do pts[#pts + 1] = t.pts[k]; pts[#pts + 1] = t.pts[k + 1] end
  else for k = i + 2, j or #t.pts - 1, 2 do pts[#pts + 1] = t.pts[k]; pts[#pts + 1] = t.pts[k + 1] end end
end
-- À appeler dans un calcul (start). o.inside : tu es sous un toit ; o.trail : tes pas depuis l'entrée { n, w, … }.
-- Rend la ligne { n, w, n, w… } de a jusqu'à b, ou nil
local function way(c, an, aw, bn, bw, o)
  local l = open(c)
  if not l then return nil end
  o = o or {}
  local exits, goals, src, wanted = {}, {}, {}, {}
  local mine = o.inside and under(l, an, aw, 40) or {}
  for _, u in ipairs(mine) do
    exits[#exits + 1] = { k = u.t.a, cost = u.at / UNIT, u = u, back = true }
    exits[#exits + 1] = { k = u.t.b, cost = (u.t.len - u.at) / UNIT, u = u }
  end
  if not exits[1] and o.inside and o.trail and #o.trail >= 4 then
    local k = cellAt(c, o.trail[1], o.trail[2], 4)
    if k then exits[1] = { k = k, cost = 0, trail = o.trail } end
  end
  -- (sous un toit sans savoir par où tu es entré, et rien ne se marche à cet endroit : on ne devine pas)
  if not exits[1] and not (o.inside and not node(l, keyAt(an, aw))) then
    local k = cellAt(c, an, aw, 3)
    if k then exits[1] = { k = k, cost = 0 } end
  end
  -- L'arrivée : sous terre quand elle touche un couloir, ou quand rien ne se marche au-dessus
  local there = under(l, bn, bw, node(l, keyAt(bn, bw)) and 12 or 30)
  for _, u in ipairs(there) do
    for _, g in ipairs({ { k = u.t.a, cost = u.at, u = u }, { k = u.t.b, cost = u.t.len - u.at, u = u, back = true } }) do
      g.cost = floor(g.cost / UNIT + 0.5)
      if not src[g.k] or g.cost < src[g.k] then src[g.k], goals[g.k] = g.cost, g end
    end
  end
  if not there[1] then local k = cellAt(c, bn, bw, 6); if k then src[k] = 0 end end
  if not (exits[1] and next(src)) then return nil end
  -- Tous deux dans le même couloir
  local best, cost
  for _, u in ipairs(mine) do
    for _, v in ipairs(there) do
      if u.t == v.t and (not cost or abs(u.at - v.at) / UNIT < cost) then best, cost = { u = u, v = v }, abs(u.at - v.at) / UNIT end
    end
  end
  local pts = { an, aw }
  if not best then
    for _, e in ipairs(exits) do wanted[e.k] = true end
    local field = spread(c, src, wanted, 0)
    for _, e in ipairs(exits) do
      local f = field[e.k]
      if f and (not cost or e.cost + f < cost) then best, cost = e, e.cost + f end
    end
    local path = best and follow(c, field, best.k, 5000)
    if not path then return nil end
    if best.u then along(pts, best.u.t, best.u.i, best.back)
    elseif best.trail then for i = #best.trail - 1, 1, -2 do pts[#pts + 1] = best.trail[i]; pts[#pts + 1] = best.trail[i + 1] end end
    for i = 2, #path do
      for _, t in ipairs(l.tunnels) do
        if t.a == path[i - 1] and t.b == path[i] then along(pts, t, -1)
        elseif t.b == path[i - 1] and t.a == path[i] then along(pts, t, #t.pts - 1, true) end
      end
      -- (la dernière case : le lieu exact la remplace)
      if i < #path or goals[path[i]] then local n, w = posOf(path[i]); pts[#pts + 1] = n; pts[#pts + 1] = w end
    end
    local g = goals[path[#path]]
    if g then
      if g.back then along(pts, g.u.t, #g.u.t.pts - 1, true, g.u.i) else along(pts, g.u.t, -1, false, g.u.i) end
    end
  elseif best.u.at <= best.v.at then along(pts, best.u.t, best.u.i, false, best.v.i)
  else along(pts, best.u.t, best.u.i, true, best.v.i) end
  pts[#pts + 1] = bn; pts[#pts + 1] = bw
  return pts
end

ns.Chemins = {
  way = way, project = project,
  tunnel = function(c, n, w) local l = open(c); return l and under(l, n, w, 40)[1] ~= nil or false end,
  has = function(c) return R[c] ~= nil end,
  cell = cellAt, pos = posOf, start = start, spread = spread, follow = follow, breathe = breathe,
  metres = function(cost) return cost * UNIT end,
  towns = function() land = nil end, -- (changement de personnage : tests)
  -- (tests) finir tous les calculs d'un coup
  finish = function() local n = 0; while jobs[1] and n < 1e5 do work(); n = n + 1 end return n end,
  tick = function() work(); return #jobs end, -- (tests) une image
  node = function(c, k) local l = open(c); return l and node(l, k) end,
}
-- La mémoire se vide en changeant de continent ou en entrant dans un donjon
local f = CreateFrame("Frame")
pcall(f.RegisterEvent, f, "PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function() if not jobs[1] then land = nil end end)
