local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)

-- FORGEVER — Tournée de quêtes : dans ta zone, l'ordre le plus court pour prendre, faire et rendre tes quêtes, par les
-- chemins à pied (Chemins.lua). La flèche (ConfortFleche.lua) te mène d'étape en étape ; la carte montre le trajet.
-- Lieux : donneurs et PNJ où rendre (ConfortQuetesData.lua), lieux des objectifs (ObjectifsData.lua), sinon ce que montre le jeu.
-- Rien n'est fait à ta place : la tournée montre où aller, c'est tout.

local C = ns.Chemins
local unpack = unpack or table.unpack
-- Un souffle : dans un calcul en arrière-plan, rend la main au jeu quand l'image a assez duré
local function breathe() if C and C.breathe then C.breathe() end end
local function num(v) return ns.isNum(v) and v or nil end
local function str(v) return ns.isStr(v) and v or nil end
local function yes(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v and true or false end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c = pcall(f, ...)
  if ok then return a, b, c end
end
local function now() return GetTime and GetTime() or 0 end
local MAX_QUESTS = 24 -- quêtes regardées au plus (les plus proches)
local SAME = 30 -- deux lieux à moins de 30 m n'en font qu'un

---------------------------------------------------------------------------
-- Lieux des objectifs (ObjectifsData.lua), lus carte par carte
---------------------------------------------------------------------------
local ABC = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+-"
local VAL = {}
for i = 1, #ABC do VAL[ABC:byte(i)] = i - 1 end
local spotMemo = {}
-- { [quête] = { ["m1"] = { { x, y, r }, … } } } ; x, y de 0 à 100, r en mètres
local function spots(map)
  local s = spotMemo[map]
  if s ~= nil then return s end
  s = {}
  local raw = ns.QUEST_SPOTS and ns.QUEST_SPOTS[map]
  for line in (raw or ""):gmatch("[^\n]+") do
    local q, rest = line:match("^(%d+) (.*)$")
    if q then
      local t = {}
      for key, code in rest:gmatch("(%a%d)(%S+)") do
        local list = {}
        for i = 1, #code - 4, 5 do
          local b = { code:byte(i, i + 4) }
          list[#list + 1] = { x = (VAL[b[1]] * 64 + VAL[b[2]]) / 40.95, y = (VAL[b[3]] * 64 + VAL[b[4]]) / 40.95, r = VAL[b[5]] * 5 }
        end
        t[key] = list
      end
      s[tonumber(q)] = t
    end
  end
  spotMemo[map] = s
  return s
end
ns._QuestSpots = spots -- (tests, fenêtre du donjon)

-- Ce qu'il reste à faire d'une quête du journal : les clés « m1 », « i2 »… des objectifs pas finis, dans l'ordre du jeu
local KIND = { monster = "m", item = "i", object = "o", event = "e", area = "e" }
local function remaining(q)
  local objs = ask(C_QuestLog and C_QuestLog.GetQuestObjectives, q)
  local out, rank = {}, {}
  for _, o in ipairs(type(objs) == "table" and objs or {}) do
    if type(o) == "table" then
      local k = KIND[str(o.type) or ""] or "?"
      rank[k] = (rank[k] or 0) + 1
      if not yes(o.finished) then out[#out + 1] = { key = k .. rank[k], text = str(o.text) } end
    end
  end
  return out, type(objs) == "table" and #objs or 0
end

---------------------------------------------------------------------------
-- Les étapes possibles dans la zone
---------------------------------------------------------------------------
local L -- outils de ConfortQuetes.lua
local skip = {} -- étapes passées à la main : [quête .. sorte] = true, pour la session
local function inDungeon(q)
  local d = ns._DungeonQuest
  if not d then
    d = {}
    for _, list in pairs(ns.INST_QUESTS or {}) do for _, raw in ipairs(list) do local id = tonumber(raw:match("^(%d+)|")); if id then d[id] = true end end end
    ns._DungeonQuest = d
  end
  return d[q]
end

-- Où se trouve un point de la carte, en mètres ; nil si le jeu ne sait pas
local function place(map, x, y)
  local f = ns._Fleche
  if not f then return nil end
  local c, n, w = f.world(map, x / 100, y / 100)
  if c then return { c = c, n = n, w = w, map = map, x = x, y = y } end
end

-- Actions : { q, kind (take, do, give), key, title, opts = { lieux }, after = { actions d'abord } }
local lowLeft = 0 -- quêtes peu utiles laissées de côté à la dernière tournée
local function collect(zone, me)
  if not L then L = ns._QuestLib end
  if not L then return {} end
  L.refresh()
  local acts, byQuest = {}, {}
  local function act(q, kind, key, opts, title, text)
    if #opts == 0 or skip[q .. kind .. (key or "")] then return nil end
    local a = { q = q, kind = kind, key = key, opts = opts, title = title, text = text, after = {} }
    acts[#acts + 1] = a
    byQuest[q] = byQuest[q] or {}
    table.insert(byQuest[q], a)
    return a
  end
  local data = L.mapData(zone) or { starts = {}, ends = {} }
  local function ends(q)
    local out = {}
    for _, e in ipairs(data.ends) do
      for _, id in ipairs(e.ids) do if id == q then local p = place(zone, e.x, e.y); if p then p.who = e.who; out[#out + 1] = p end end end
    end
    return out
  end
  local sp = spots(zone)
  local function objectives(q, keys)
    local out = {}
    for _, k in ipairs(keys) do
      local list = sp[q] and sp[q][k.key]
      local opts = {}
      for _, s in ipairs(list or {}) do local p = place(zone, s.x, s.y); if p then p.r = s.r; opts[#opts + 1] = p end end
      out[#out + 1] = { key = k.key, text = k.text, opts = opts }
    end
    -- Étape particulière (autel, levier) quand rien d'autre n'a de lieu
    local any = false
    for _, o in ipairs(out) do if #o.opts > 0 then any = true end end
    if not any and sp[q] and sp[q].x1 then
      local opts = {}
      for _, s in ipairs(sp[q].x1) do local p = place(zone, s.x, s.y); if p then p.r = s.r; opts[#opts + 1] = p end end
      out = { { key = "x1", opts = opts } }
    end
    return out
  end
  local f = ns._Fleche
  -- Quêtes du journal
  local mine = 0
  -- (copie : le journal peut être relu pendant que le calcul fait une pause)
  local list = {}
  for i, q in ipairs(L.log.list) do list[i] = q end
  for _, q in ipairs(list) do
    breathe()
    local title = L.questName(q) or ns.FrEn("Quête", "Quest")
    if L.log.complete[q] then
      local opts = ends(q)
      if #opts == 0 and f and f.questPlace then
        local m, x, y = f.questPlace(q, true)
        if m and f.zoneOf(m) == zone then local p = place(m, x * 100, y * 100); if p then opts[1] = p end end
      end
      if act(q, "give", nil, opts, title) then mine = mine + 1 end
    elseif not inDungeon(q) then
      local keys = remaining(q)
      local dos, known = {}, false
      for _, o in ipairs(objectives(q, keys)) do
        if #o.opts > 0 then known = true end
        local a = act(q, "do", o.key, o.opts, title, o.text)
        if a then dos[#dos + 1] = a end
      end
      -- Rien de connu : la place que montre le jeu, si elle est dans ta zone (pas si tu as passé ces étapes)
      if not known and #keys > 0 and f and f.questPlace then
        local m, x, y = f.questPlace(q, false)
        if m and f.zoneOf(m) == zone then
          local p = place(m, x * 100, y * 100)
          if p then dos[1] = act(q, "do", "?", { p }, title, keys[1].text) end
        end
      end
      if #dos > 0 then
        mine = mine + 1
        -- Et la rendre ensuite, si c'est ici
        local g = act(q, "give", nil, ends(q), title)
        if g then for _, a in ipairs(dos) do g.after[#g.after + 1] = a end end
      end
    end
  end
  -- Quêtes à prendre ici : celles qui sont pour toi maintenant, pas trop dures, hors donjon ; celles qui valent le
  -- détour d'abord (Recompenses.lua), puis les plus proches ; sans celles qui ne rapportent presque rien (option)
  local takes, low = {}, {}
  local valued = ns.QuestValue and ns:ConfortOn("questValue")
  local skipLow = valued and ns:ConfortOn("questTourLow")
  for _, g in ipairs(data.starts) do
    breathe()
    for _, q in ipairs(g.quests) do
      if L.available(q) and (q.lvl <= 0 or q.lvl <= me.level + 2) and not inDungeon(q.id) and not byQuest[q.id] then
        local v = valued and ns.QuestValue(q.id, q.lvl) or nil
        if skipLow and v and v.tier == "low" then low[q.id] = true
        else
          local p = place(zone, g.x, g.y)
          if p then p.who = g.who; takes[#takes + 1] = { q = q, p = p, top = v and v.tier == "top" or false, d = me.c == p.c and (p.n - me.n) ^ 2 + (p.w - me.w) ^ 2 or 1e12 } end
        end
      end
    end
  end
  lowLeft = 0
  for _ in pairs(low) do lowLeft = lowLeft + 1 end
  table.sort(takes, function(a, b)
    if a.top ~= b.top then return a.top end
    if a.d ~= b.d then return a.d < b.d end
    return a.q.id < b.q.id
  end)
  for _, t in ipairs(takes) do
    if mine >= MAX_QUESTS then break end
    breathe()
    local q = t.q.id
    if not byQuest[q] then
      local title = L.questName(q) or ns.FrEn("Quête", "Quest")
      local take = act(q, "take", nil, { t.p }, title)
      -- (passée à la main : ni ses objectifs ni son rendu, tu ne l'as pas)
      if take then
      mine = mine + 1
      -- Puis ses objectifs dans la zone, et la rendre si c'est ici
      local keys = {}
      for k in pairs(sp[q] or {}) do if k ~= "x1" then keys[#keys + 1] = { key = k } end end
      table.sort(keys, function(a, b) return a.key < b.key end)
      if #keys == 0 and sp[q] and sp[q].x1 then keys[1] = { key = "x1" } end
      local dos = {}
      for _, o in ipairs(objectives(q, keys)) do
        local a = act(q, "do", o.key, o.opts, title)
        if a then a.after[1] = take; dos[#dos + 1] = a end
      end
      local g = act(q, "give", nil, ends(q), title)
      if g then
        g.after[1] = take
        for _, a in ipairs(dos) do g.after[#g.after + 1] = a end
      end
      end
    end
  end
  return acts, mine
end
-- (tests)
ns._TourCollect = collect

---------------------------------------------------------------------------
-- L'ordre le plus court : chaque action garde ses préalables avant elle (prendre, puis faire, puis rendre)
---------------------------------------------------------------------------
-- Lieux numérotés de 0 (ton départ) à P ; D[i][j] : distance de i à j. budget : tours de « défaire et refaire ».
local function solve(acts, D, budget, seed)
  local n = #acts
  if n == 0 then return {}, 0 end
  local function dist(i, j) return D[i][j] end
  -- (Park et Miller : les produits restent sous 2^53, exacts avec les nombres du Lua du jeu)
  local rand = (seed or 12345) % 2147483646 + 1
  local function random(k) rand = rand * 16807 % 2147483647; return rand % k + 1 end
  local idx = {}
  for i, a in ipairs(acts) do idx[a] = i end
  local before, after = {}, {}
  for i = 1, n do before[i], after[i] = {}, {} end
  for i, a in ipairs(acts) do
    for _, b in ipairs(a.after) do local j = idx[b]; if j then table.insert(before[i], j); table.insert(after[j], i) end end
  end
  local opt = {} -- lieu choisi pour chaque action
  local seq, pos = {}, {}
  -- Plus proche d'abord, parmi les actions dont les préalables sont faits
  local done, here = {}, 0
  for _ = 1, n do
    breathe()
    local bi, bo, bd
    for i = 1, n do
      if not done[i] then
        local ok = true
        for _, j in ipairs(before[i]) do if not done[j] then ok = false break end end
        if ok then
          for _, o in ipairs(acts[i].opts) do
            local d = dist(here, o)
            if not bd or d < bd then bi, bo, bd = i, o, d end
          end
        end
      end
    end
    if not bi then break end
    done[bi] = true; seq[#seq + 1] = bi; opt[bi] = bo; here = bo
  end
  local function at(k) if k == 0 then return 0 end return opt[seq[k]] end
  local function total()
    local s, p = 0, 0
    for k = 1, #seq do s = s + dist(p, opt[seq[k]]); p = opt[seq[k]] end
    return s
  end
  local function index() for k, i in ipairs(seq) do pos[i] = k end end
  index()
  -- Déplacer une action ailleurs (et changer son lieu), tant que ça raccourcit
  local function relocate()
    local better = false
    for i = 1, n do
      local k = pos[i]
      if i % 4 == 0 then breathe() end
      if k then
        local prev, nxt = at(k - 1), seq[k + 1] and opt[seq[k + 1]]
        local gain = dist(prev, opt[i]) + (nxt and dist(opt[i], nxt) or 0) - (nxt and dist(prev, nxt) or 0)
        local lo, hi = 1, #seq - 1
        for _, j in ipairs(before[i]) do if pos[j] then lo = math.max(lo, pos[j] < k and pos[j] + 1 or pos[j]) end end
        for _, j in ipairs(after[i]) do if pos[j] then hi = math.min(hi, (pos[j] > k and pos[j] - 1 or pos[j]) - 1) end end
        -- Positions dans la suite sans elle : insérée avant l'élément m (m de 1 à #seq, #seq = à la fin)
        local bestM, bestO, bestD
        table.remove(seq, k)
        for m = lo, hi + 1 do
          local p0 = m == 1 and 0 or opt[seq[m - 1]]
          local p1 = seq[m] and opt[seq[m]]
          for _, o in ipairs(acts[i].opts) do
            local d = dist(p0, o) + (p1 and dist(o, p1) or 0) - (p1 and dist(p0, p1) or 0)
            if not bestD or d < bestD - 1e-6 then bestM, bestO, bestD = m, o, d end
          end
        end
        if bestD and bestD < gain - 0.5 then
          table.insert(seq, bestM, i); opt[i] = bestO; better = true
        else table.insert(seq, k, i) end
        index()
      end
    end
    return better
  end
  -- Retourner un morceau du trajet, s'il ne contient aucune action et son préalable
  local function reverse()
    local better = false
    for a = 1, #seq - 1 do
      if a % 4 == 0 then breathe() end
      for b = a + 1, #seq do
        local p0, pa, pb, p1 = at(a - 1), opt[seq[a]], opt[seq[b]], seq[b + 1] and opt[seq[b + 1]]
        local d = dist(p0, pb) + (p1 and dist(pa, p1) or 0) - dist(p0, pa) - (p1 and dist(pb, p1) or 0)
        if d < -0.5 then
          local ok = true
          for k = a, b do
            for _, j in ipairs(before[seq[k]]) do if pos[j] and pos[j] >= a and pos[j] <= b then ok = false break end end
            if not ok then break end
          end
          if ok then
            for k = 0, math.floor((b - a - 1) / 2) do seq[a + k], seq[b - k] = seq[b - k], seq[a + k] end
            index(); better = true
          end
        end
      end
    end
    return better
  end
  local function polish() for _ = 1, 30 do if not (relocate() or reverse()) then break end end end
  polish()
  -- Défaire un morceau et le refaire au mieux, plusieurs fois : on garde la meilleure tournée
  local best, bestOpt, bestLen = { unpack(seq) }, {}, total()
  for i = 1, n do bestOpt[i] = opt[i] end
  for round = 1, budget or 0 do
    breathe()
    local cut = math.min(#seq, 2 + random(6))
    local from = random(#seq - cut + 1)
    local out = {}
    for _ = 1, cut do out[#out + 1] = table.remove(seq, from) end
    index(); for _, i in ipairs(out) do pos[i] = nil end
    -- Remis un par un à la meilleure place permise, dans un ordre qui change à chaque tour
    for k = #out, 2, -1 do local j = random(k); out[k], out[j] = out[j], out[k] end
    local pending = out
    for _ = 1, #out * 2 do
      local rest = {}
      for _, i in ipairs(pending) do
        local lo, hi = 1, #seq + 1
        local ok = true
        for _, j in ipairs(before[i]) do if pos[j] then lo = math.max(lo, pos[j] + 1) else ok = false end end
        for _, j in ipairs(after[i]) do if pos[j] then hi = math.min(hi, pos[j]) end end
        if ok and lo <= hi then
          local bestM, bestO, bestD
          for m = lo, hi do
            local p0 = m == 1 and 0 or opt[seq[m - 1]]
            local p1 = seq[m] and opt[seq[m]]
            for _, o in ipairs(acts[i].opts) do
              local d = dist(p0, o) + (p1 and dist(o, p1) or 0) - (p1 and dist(p0, p1) or 0)
              if not bestD or d < bestD then bestM, bestO, bestD = m, o, d end
            end
          end
          table.insert(seq, bestM, i); opt[i] = bestO; index()
        else rest[#rest + 1] = i end
      end
      pending = rest
      if #pending == 0 then break end
    end
    for _, i in ipairs(pending) do seq[#seq + 1] = i; index() end -- (ne devrait pas arriver)
    polish()
    local len = total()
    if len < bestLen - 0.5 then
      best, bestLen = { unpack(seq) }, len
      for i = 1, n do bestOpt[i] = opt[i] end
    else
      seq = { unpack(best) }
      for i = 1, n do opt[i] = bestOpt[i] end
      index()
    end
  end
  local out = {}
  for k, i in ipairs(best) do out[k] = { act = acts[i], at = bestOpt[i] } end
  return out, bestLen
end
ns._TourSolve = solve -- (tests)

---------------------------------------------------------------------------
-- La tournée de ta zone, calculée en arrière-plan
---------------------------------------------------------------------------
local tour = { steps = {}, zone = nil, job = nil, dirty = true, at = 0, focus = nil }
local function me()
  local ok, n, w, _, c = pcall(UnitPosition or function() end, "player")
  if ok and ns.isNum(n) and ns.isNum(w) and ns.isNum(c) then
    return { c = c, n = n, w = w, level = num(ask(UnitLevel, "player")) or 1 }
  end
end
local function straight(a, b) return math.sqrt((a.n - b.n) ^ 2 + (a.w - b.w) ^ 2) end

-- Étapes : actions au même lieu, à la suite, réunies
local function group(order)
  local steps = {}
  for _, x in ipairs(order) do
    local s = steps[#steps]
    if s and straight(s.at, x.at) < SAME then table.insert(s.acts, x.act)
    else steps[#steps + 1] = { at = x.at, acts = { x.act } } end
  end
  return steps
end

-- Distances à pied déjà mesurées, d'une case à l'autre (en coût du relief) ; false : pas de chemin. Gardées tant que tu
-- restes dans la zone : en refaisant la tournée, seul ton point de départ est à mesurer.
local rows, nRows = {}, 0
local NEARBY = 60 -- cases (1 km) : autour d'un lieu, toutes les distances sont mesurées d'un coup
local function compute(zone, from, prefer)
  local acts, mine = collect(zone, from)
  if #acts == 0 or mine == 0 then return {}, 0 end
  -- Lieux : départ (toi) puis chaque lieu possible ; ceux à moins de 30 m l'un de l'autre n'en font qu'un
  local places = { [0] = from }
  local list = {}
  for _, a in ipairs(acts) do
    breathe()
    for k, o in ipairs(a.opts) do
      local same
      for _, p in ipairs(list) do if p.c == o.c and straight(p, o) < SAME then same = p break end end
      if not same then list[#list + 1] = o; same = o end
      a.opts[k] = same
    end
  end
  local id = {}
  for i, p in ipairs(list) do places[i] = p; id[p] = i end
  for _, a in ipairs(acts) do for k, o in ipairs(a.opts) do a.opts[k] = id[o] end end
  -- Cases où l'on marche
  local cont = from.c
  local walk = C and C.has(cont)
  local cells = {}
  for i = 0, #list do
    if i % 8 == 0 then breathe() end
    local p = places[i]
    cells[i] = walk and p.c == cont and C.cell(cont, p.n, p.w, i == 0 and 4 or 8) or nil
  end
  -- Distances : mesurées à pied quand on les connaît, sinon à vol d'oiseau un peu allongé
  local function walked(i, j)
    local a, b = cells[i], cells[j]
    if not (a and b) then return nil end
    if a == b then return 0 end
    local r = rows[a] and rows[a][b]
    if r == nil then r = rows[b] and rows[b][a] end
    if r == false then return straight(places[i], places[j]) * 3 end -- (pas de chemin connu : un grand détour)
    return r and C.metres(r)
  end
  local function dist(i, j)
    if i == j then return 0 end
    return walked(i, j) or straight(places[i], places[j]) * 1.3
  end
  -- Mesure depuis le lieu i : les lieux proches, et ceux demandés (need)
  local function measure(i, need)
    local ci = cells[i]
    if not ci then return end
    local wanted, any = {}, false
    local r0, c0 = math.floor(ci / 4096), ci % 4096
    for j = 0, #list do
      local c = cells[j]
      if c and c ~= ci and math.abs(math.floor(c / 4096) - r0) < NEARBY and math.abs(c % 4096 - c0) < NEARBY then wanted[c] = true end
    end
    for _, j in ipairs(need) do if cells[j] and cells[j] ~= ci then wanted[cells[j]] = true end end
    local row = rows[ci]
    for c in pairs(wanted) do if not row or row[c] == nil then any = true break end end
    if not any then return end
    local d = C.spread(cont, ci, wanted)
    if not row then
      row = {}
      nRows = nRows + 1
      if nRows > 300 then wipe(rows); nRows = 1 end
      rows[ci] = row
    end
    for c in pairs(wanted) do row[c] = d[c] or false end
  end
  local function matrix()
    local D = {}
    for i = 0, #list do
      if i % 8 == 0 then breathe() end
      local row = {}
      for j = 0, #list do row[j] = dist(i, j) end
      D[i] = row
    end
    -- La première étape d'avant reste la première, sauf si une autre est nettement plus près : la flèche ne saute pas
    -- d'un objectif à l'autre à chaque fois que la tournée se refait
    for j = 1, #list do if prefer and straight(places[j], prefer) < SAME then D[0][j] = D[0][j] * 0.8 end end
    return D
  end
  local order, len
  for _ = 1, 8 do
    order, len = solve(acts, matrix(), 4, zone)
    -- Les trajets retenus et pas encore mesurés : mesurés, puis on recommence
    local missing = false
    local prev = 0
    for _, x in ipairs(order) do
      if walk and cells[prev] and cells[x.at] and walked(prev, x.at) == nil then
        measure(prev, { x.at }); missing = true
      end
      prev = x.at
    end
    if not missing then break end
  end
  order = solve(acts, matrix(), 40, zone)
  -- Longueur vraie (sans la préférence pour l'étape d'avant)
  len = 0
  local prev = 0
  for _, x in ipairs(order) do len = len + dist(prev, x.at); prev = x.at end
  for _, x in ipairs(order) do x.at = places[x.at] end
  return group(order), len
end

local listeners = {}
local function changed() for _, fn in ipairs(listeners) do pcall(fn) end end
local function zoneNow() local f = ns._Fleche; return f and f.zoneOf(num(ask(C_Map and C_Map.GetBestMapForUnit, "player"))) end
local function wanted() return ns:ConfortOn("questTour") and not yes(ask(IsInInstance)) end

local function rebuild()
  tour.dirty = false
  if tour.job then tour.job.cancelled = true; tour.job = nil end
  local zone, from = zoneNow(), me()
  if not (wanted() and zone and from) then
    if #tour.steps > 0 then tour.steps = {}; changed() end
    return
  end
  local stamp = {}
  tour.stamp = stamp
  local first = tour.zone == zone and tour.steps[1]
  local prefer = first and first.at.c == from.c and first.at or nil
  -- (pas de pcall autour du calcul : il se met en pause, ce que le Lua du jeu refuse dans un pcall ; une erreur va à fail)
  local function finish(steps, len)
    if tour.stamp ~= stamp then return end
    tour.job = nil
    tour.steps, tour.len, tour.zone, tour.at = steps, len, zone, now()
    tour.from = from
    changed()
  end
  local function run() finish(compute(zone, from, prefer)) end
  local function fail() finish({}, 0) end
  if C and C.start then tour.job = C.start(run, false, fail)
  else
    local ok, err = pcall(run)
    if not ok then if ns.LogError then pcall(ns.LogError, ns, err) end fail() end
  end
end
local soon = false
local function later(delay)
  tour.dirty = true
  if soon then return end
  soon = true
  C_Timer.After(delay or 1, function() soon = false; if tour.dirty then rebuild() end end)
end

-- Étape en cours : la première ; le texte de chaque action
local VERB = { take = { "Prendre", "Pick up" }, give = { "Rendre", "Turn in" }, ["do"] = { "Faire", "Do" } }
local function verb(a) local v = VERB[a.kind]; return ns.FrEn(v[1], v[2]) end
-- Nom de la quête relu à chaque affichage : le jeu le donne parfois un peu après le calcul de la tournée
local function actTitle(a)
  local t = L and L.questName(a.q)
  return ns.isStr(t) and t ~= "" and t or a.title
end
local function stepTitle(s)
  local a = s.acts[1]
  local more = #s.acts > 1 and string.format(" (+%d)", #s.acts - 1) or ""
  return verb(a) .. " : " .. actTitle(a) .. more
end
ns.Tournee = {
  steps = function() return tour.steps end,
  len = function() return tour.len or 0 end,
  low = function() return lowLeft end,
  zone = function() return tour.zone end,
  title = stepTitle, verb = verb,
  -- Cible pour la flèche : { key, map, x, y (0 à 1), name, sub }
  target = function()
    if not wanted() or tour.off or tour.zone ~= zoneNow() then return nil end
    local s = tour.steps[1]
    if not s then return nil end
    local a = s.at
    return { key = "t" .. a.map .. ":" .. a.x .. ":" .. a.y, map = a.map, x = a.x / 100, y = a.y / 100, name = stepTitle(s),
      sub = string.format(ns.Tr("Étape 1 sur %d"), #tour.steps), tour = true }
  end,
  -- Passer l'étape en cours (clic droit sur la flèche) : pour la session
  skip = function()
    local s = tour.steps[1]
    if not s then return end
    for _, a in ipairs(s.acts) do skip[a.q .. a.kind .. (a.key or "")] = true end
    table.remove(tour.steps, 1); changed(); later(0.2)
  end,
  stop = function() tour.off = true; changed() end,
  resume = function() tour.off = nil; wipe(skip); later(0.1) end,
  off = function() return tour.off end,
  refresh = function(delay) later(delay) end,
  listen = function(fn) listeners[#listeners + 1] = fn end,
  -- (tests) tout calculer tout de suite
  now = function() rebuild(); if C and C.finish then C.finish() end return tour.steps end,
}

-- Le journal change très souvent (chaque monstre tué, chaque objet ramassé) : regardé au plus deux fois par seconde, et la
-- tournée n'est refaite que si un objectif est fini ou une quête complète
local looking = false
local function lookAtLog()
  looking = false
  local sig = {}
  if not L then L = ns._QuestLib end
  if L then
    L.readLog() -- (sans relire les milliers de quêtes déjà rendues)
    for _, q in ipairs(L.log.list) do
      local done = 0
      for _, o in ipairs(ask(C_QuestLog.GetQuestObjectives, q) or {}) do if type(o) == "table" and yes(o.finished) then done = done + 1 end end
      sig[#sig + 1] = q .. ":" .. done .. (L.log.complete[q] and "!" or "")
    end
  end
  sig = table.concat(sig, ",")
  if sig == tour.sig then return end
  tour.sig = sig
  later(1)
end
ns.ConfortEvent("questTour", { "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE", "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" },
  function(event)
    if event == "QUEST_LOG_UPDATE" then
      if not looking then looking = true; C_Timer.After(0.5, lookAtLog) end
      return
    end
    later(event == "ZONE_CHANGED_NEW_AREA" and 2 or 1)
  end)
ns.ConfortWhen("questTour", function() later(0.5) end)
-- Toutes les 20 secondes : la tournée repart de là où tu es (si tu as bougé d'au moins 60 m)
C_Timer.NewTicker(20, function()
  if not (wanted() and not tour.off and #tour.steps > 0) then return end
  local p, f = me(), tour.from
  if p and f and p.c == f.c and straight(p, f) < 60 then return end
  later(0)
end)

---------------------------------------------------------------------------
-- Carte du monde : les étapes numérotées, et le chemin à pied de l'une à l'autre
---------------------------------------------------------------------------
local DOT = "Interface\\AddOns\\FORGEVER\\Media\\circle"
local MAX_DRAWN = 12
local map = { marks = {}, lines = {}, nLines = 0, paths = {} }
local function canvas() return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child end
-- Coins de la carte dans le monde : pour passer d'une case à sa place sur la carte
local function corners(m)
  local f = ns._Fleche
  local c, n0, w0 = f.world(m, 0, 0)
  local c1, n1, w1 = f.world(m, 1, 1)
  if c and c1 == c and n0 ~= n1 and w0 ~= w1 then return { c = c, n0 = n0, w0 = w0, n1 = n1, w1 = w1 } end
end
-- Chemin d'un lieu à l'autre, en points de la carte (0 à 1) ; calculé une fois, en arrière-plan
local nPaths = 0
local function legPath(a, b, box, mine)
  if not (C and C.has(box.c) and a.c == box.c and b.c == box.c) then return nil end
  local ka, kb = C.cell(box.c, a.n, a.w, 6), C.cell(box.c, b.n, b.w, 6)
  if not (ka and kb) then return nil end
  -- Depuis toi : une clé par carré de 4 × 4 cases (65 m), sinon chaque pas relancerait un calcul
  local key = mine and ("m" .. math.floor(ka / 4096 / 4) .. ":" .. math.floor(ka % 4096 / 4) .. ":" .. kb) or (ka .. ":" .. kb)
  local p = map.paths[key]
  if p ~= nil then return p or nil end
  if nPaths >= 300 then wipe(map.paths); nPaths = 0 end
  nPaths = nPaths + 1
  map.paths[key] = false
  C.start(function()
    local field = C.spread(box.c, kb, { [ka] = true })
    local cells = C.follow(box.c, field, ka)
    if not cells then return end
    local pts = {}
    for i, k in ipairs(cells) do
      local n, w = C.pos(k)
      pts[i] = { (box.w0 - w) / (box.w0 - box.w1), (box.n0 - n) / (box.n0 - box.n1) }
    end
    map.paths[key] = pts
    if map.draw then map.draw() end
  end)
  return nil
end
local function line(x0, y0, x1, y1)
  map.nLines = map.nLines + 1
  local l = map.lines[map.nLines]
  if not l then l = map.layer:CreateLine(nil, "ARTWORK", nil, 0); map.lines[map.nLines] = l end
  l.x0, l.y0, l.x1, l.y1 = x0, y0, x1, y1
  l:Show()
  return l
end
local function layout()
  local cv = canvas()
  if not (cv and map.layer) then return end
  local w, h = num(cv:GetWidth()), num(cv:GetHeight())
  local z = num(WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale()) or 1
  if not (w and h) then return end
  for _, m in ipairs(map.marks) do
    if m:IsShown() then
      m:SetScale(1 / z); m:ClearAllPoints()
      m:SetPoint("CENTER", map.layer, "TOPLEFT", m.x * w * z, -m.y * h * z)
    end
  end
  for i = 1, map.nLines do
    local l = map.lines[i]
    l:SetThickness(3 / z)
    l:SetStartPoint("TOPLEFT", map.layer, l.x0 * w, -l.y0 * h); l:SetEndPoint("TOPLEFT", map.layer, l.x1 * w, -l.y1 * h)
  end
end
local function markTip(m)
  local s = m.step
  GameTooltip:SetOwner(m, "ANCHOR_RIGHT")
  GameTooltip:AddLine(string.format(ns.Tr("Étape %d"), m.i), 1, 0.82, 0)
  for _, a in ipairs(s.acts) do GameTooltip:AddLine(verb(a) .. " : " .. actTitle(a) .. (a.text and ("  |cffa0a0a8" .. a.text .. "|r") or ""), 1, 1, 1, true) end
  GameTooltip:Show()
end
local function mark(i)
  local m = map.marks[i]
  if m then return m end
  m = CreateFrame("Frame", nil, map.layer)
  m:SetSize(20, 20)
  m.back = m:CreateTexture(nil, "ARTWORK"); m.back:SetAllPoints(); m.back:SetTexture(DOT)
  m.ring = m:CreateTexture(nil, "BACKGROUND"); m.ring:SetPoint("TOPLEFT", -2, 2); m.ring:SetPoint("BOTTOMRIGHT", 2, -2); m.ring:SetTexture(DOT); m.ring:SetVertexColor(0.05, 0.06, 0.08)
  m.num = ns.GameText and ns.GameText(m, "bold", 11) or m:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  m.num:SetPoint("CENTER", 0, 0)
  m:SetScript("OnEnter", markTip); m:SetScript("OnLeave", function() GameTooltip:Hide() end)
  map.marks[i] = m
  return m
end
local function draw()
  for _, m in ipairs(map.marks) do m:Hide() end
  for i = 1, map.nLines do map.lines[i]:Hide() end
  map.nLines = 0
  local cv = canvas()
  local shown = cv and WorldMapFrame:IsShown() and num(WorldMapFrame:GetMapID())
  local steps = tour.steps
  if not (shown and shown == tour.zone and #steps > 0 and wanted() and not tour.off) then if map.layer then map.layer:Hide() end return end
  if not map.layer then
    map.layer = CreateFrame("Frame", nil, cv)
    map.layer:SetAllPoints(cv)
  end
  map.layer:SetFrameLevel((ns.MapPinLevel and ns.MapPinLevel() or 2017) + 2)
  map.layer:Show()
  local box = corners(shown)
  local a = ns.Theme and ns.Theme.accent() or { 1, 0.82, 0 }
  -- Le chemin : de toi à la première étape, puis d'étape en étape
  local function onMap(p)
    if box and p.c == box.c then return (box.w0 - p.w) / (box.w0 - box.w1), (box.n0 - p.n) / (box.n0 - box.n1) end
    if p.map == shown then return p.x / 100, p.y / 100 end
  end
  local from = me()
  local prev = from and box and from.c == box.c and { c = from.c, n = from.n, w = from.w } or nil
  for i, s in ipairs(steps) do
    if i > MAX_DRAWN then break end
    local at = s.at
    local x1, y1 = onMap(at)
    if prev and box and x1 then
      local pts = legPath(prev, at, box, i == 1)
      local x0, y0 = onMap(prev)
      if pts then
        -- (depuis toi : le trait part de là où tu es)
        if i == 1 then line(x0, y0, pts[math.min(2, #pts)][1], pts[math.min(2, #pts)][2]):SetColorTexture(a[1], a[2], a[3], 0.95) end
        for k = i == 1 and 3 or 2, #pts do line(pts[k - 1][1], pts[k - 1][2], pts[k][1], pts[k][2]):SetColorTexture(a[1], a[2], a[3], i == 1 and 0.95 or 0.6) end
      else line(x0, y0, x1, y1):SetColorTexture(a[1], a[2], a[3], 0.35) end
    end
    local m = mark(i)
    m.i, m.step, m.x, m.y = i, s, x1 or -1, y1 or -1
    m.back:SetVertexColor(i == 1 and a[1] or 0.85, i == 1 and a[2] or 0.85, i == 1 and a[3] or 0.85)
    m.num:SetText(i); m.num:SetTextColor(0.05, 0.06, 0.08)
    m:SetShown(x1 ~= nil)
    prev = at
  end
  layout()
end
map.draw = draw
local hooked = false
local function hook()
  if hooked or not (WorldMapFrame and WorldMapFrame.HookScript) then return end
  hooked = true
  WorldMapFrame:HookScript("OnShow", function() draw() end)
  if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", function() draw() end) end
  if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", function() layout() end) end
end
ns.Tournee.listen(function() if WorldMapFrame and WorldMapFrame:IsShown() then draw() end end)
ns.ConfortWhen("questTour", function() hook() end)
ns.ConfortEvent("questTour", "ZONE_CHANGED_NEW_AREA", function() map.paths = {}; wipe(rows); nRows = 0; tour.off = nil end)
ns._TourMap = map -- (tests)
