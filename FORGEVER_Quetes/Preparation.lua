-- FORGEVER — Quêtes d'un donjon (Donjons › un donjon › Quêtes) : les quêtes à prendre avant d'y entrer, la plus proche d'abord, avec leur place sur la
-- carte. Quêtes : InstQuestsData.lua et ConfortQuetesData.lua (QuestieDB Forever) ; l'état vient de ton journal de quêtes.
-- Rien n'est pris à la place du joueur : la page montre où aller, et pose un repère quand on le demande.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)

-- (sortie d'Instances.lua le 18/12/2026 avec le module Quêtes ; ici et pas dans InstQuestsForever.lua, régénéré par tools/)
-- Quête de Hache-tripes absente de la base (QuestieDB ne la range pas au donjon) : « Fragment de la Gangrevigne », après
-- « Un reliquaire de pureté » (5527). Wowhead Classic, quête 5526 (anglais et français), relevé le 18/12/2026
do
  local dm = ns.INST_QUESTS and ns.INST_QUESTS[2557]
  local has = false
  for _, raw in ipairs(dm or {}) do if raw:find("^5526|") then has = true end end
  if dm and not has then
    dm[#dm + 1] = "5526|60|60||11801|Rabine Saturna|493|5527|Fragment de la Gangrevigne|Trouvez la Gangrevigne à Hache-tripes et prenez-en un fragment, après la mort d'Alzzin le Modeleur.||Shards of the Felvine|Find the Felvine in Dire Maul and acquire a shard from it, after Alzzin the Wildshaper dies.|Rabine Saturna|"
  end
end

-- Marche de l'Ouest : « Testing the Wells » (92742), la première quête d'Alba Lunepâle vers « Destruction dans les
-- Mortemines », absente du tri par carte. QuestieDB Forever (foreverBaseQuest : donnée par 253092, niveau 12, dès le 9,
-- Alliance), relevé le 02/01/2027 ; la place d'Alba est déjà dans la base.
do
  local pins = ns.CONFORT_QUEST_PINS
  for map, raw in pairs(pins or {}) do
    local _, at = raw:find("\n![%d.]+,[%d.]+,253092\n")
    if at and raw:find("\n92745|", at, true) and not raw:find("\n92742|", 1, true) then
      pins[map] = raw:sub(1, at) .. "92742|12|9|0|A||0\n" .. raw:sub(at + 1)
    end
  end
end


local L -- outils de ConfortQuetes.lua : journal, conditions d'une quête, donneurs d'une carte
local function ready() L = L or ns._QuestLib; return L ~= nil end
local DEPTH = 15 -- étapes préalables remontées au plus

-- Où se prend une quête : { { map, x, y, who }, … } (plusieurs donneurs possibles)
local places = {}
local function placesOf(id)
  local p = places[id]
  if p then return p end
  p = {}
  for map, raw in pairs(ns.CONFORT_QUEST_PINS or {}) do
    local at = raw:find("\n" .. id .. "|", 1, true)
    while at do -- (son donneur : la ligne « ! » juste au-dessus)
      local i = at
      while i > 1 and raw:byte(i) ~= 33 do i = i - 1 end
      local x, y, who = raw:match("^!([%d.]+),([%d.]+),(o?%d+)", i)
      if x then p[#p + 1] = { map = map, x = tonumber(x), y = tonumber(y), who = who } end
      at = raw:find("\n" .. id .. "|", at + 1, true)
    end
  end
  places[id] = p
  return p
end
-- Les donneurs qui te parlent ; tous, si aucun n'est de ton camp (rien à conseiller de mieux)
local function mine(list)
  local out = {}
  for _, p in ipairs(list) do if ns.BestPlace({ p }) then out[#out + 1] = p end end
  return #out > 0 and out or list
end
-- Donneur d'une quête (recettes de métier) : { name, sub, map, x, y } du premier donneur connu, nil sinon
function ns.QuestGiverAt(id)
  if not (tonumber(id) and ready()) then return nil end
  -- (plusieurs donneurs, souvent un par capitale : le plus proche de ceux qui te parlent)
  local p = ns.BestPlace(placesOf(tonumber(id)))
  if not p then return nil end
  return { name = L.giverName(p.who) or ns.Tr("donneur de quête"), sub = ns.Tr("quête"), map = p.map, x = p.x, y = p.y }
end

-- Place du joueur : carte, continent et position en mètres
local function world(map, x, y)
  local f = C_Map and C_Map.GetWorldPosFromMapPos
  if not (f and CreateVector2D) then return nil end
  local ok, cont, v = pcall(f, map, CreateVector2D(x, y))
  if not ok or type(v) ~= "table" then return nil end
  local okV, a, b = pcall(function() return v.x, v.y end)
  if okV and ns.isNum(cont) and ns.isNum(a) and ns.isNum(b) then return cont, a, b end
end
local function here()
  local ok, map = pcall((C_Map and C_Map.GetBestMapForUnit) or function() end, "player")
  if not (ok and ns.isNum(map)) then return nil end
  local okP, p = pcall((C_Map and C_Map.GetPlayerMapPosition) or function() end, map, "player")
  if not (okP and type(p) == "table") then return { map = map } end
  local okX, x, y = pcall(function() return p.x, p.y end)
  if not (okX and ns.isNum(x) and ns.isNum(y)) then return { map = map } end
  local c, wx, wy = world(map, x, y)
  return { map = map, c = c, wx = wx, wy = wy, x = x * 100, y = y * 100 }
end
-- Distance en mètres ; nil : autre continent ou inconnue
local function distance(a, b)
  if a and b and a.c and a.c == b.c and a.wx and b.wx then return math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2) end
end

-- Première quête à prendre pour arriver à celle-ci : id, nombre d'étapes restantes (celle-ci comprise), raison si bloquée
local function firstStep(id, seen, depth)
  if seen[id] or depth > DEPTH then return nil end
  seen[id] = true
  local log = L.log
  if log.done[id] then return nil, 0, "done" end
  if log.on[id] then return id, 1, "log" end
  local q = L.questInfo(id)
  if not q then return id, 1, "unknown" end
  if L.available(q, true) then return id, 1, "take" end
  local why = L.whyNot(q)
  if why ~= "before" then return nil, 0, why end
  -- Toutes ces quêtes d'abord, puis une au choix parmi « one »
  for _, p in ipairs(q.all or {}) do
    if not log.done[p] then
      local s, n, r = firstStep(p, seen, depth + 1)
      return s, (n or 0) + 1, r
    end
  end
  local one = q.one or {}
  for _, p in ipairs(one) do if log.done[p] then one = {} end end
  local best, bn, br
  for _, p in ipairs(one) do
    local s, n, r = firstStep(p, seen, depth + 1)
    if s and (not best or (r ~= "unknown" and br == "unknown") or (n < bn and (r == br))) then best, bn, br = s, n, r end
  end
  if best then return best, bn + 1, br end
  return nil, 0, "before"
end

-- Suite de quêtes qui mène à cette quête (celle d'un objet donné en récompense) : ses préalables remontés un par un
-- (DEPTH au plus ; parmi plusieurs au choix, celui déjà fait, sinon un de ton camp et de ta classe), de la première à
-- elle. { steps = { { id, name, state = "done" / "log" / "todo" } }, next = première quête à prendre (nil : rien à
-- prendre), giver = son donneur et sa place (ns.QuestGiverAt) }
function ns:QuestChain(qid)
  qid = tonumber(qid)
  if not (qid and ready()) then return nil end
  L.refresh()
  local log, ids, seen, id = L.log, {}, {}, qid
  while id and not seen[id] and #ids < DEPTH do
    seen[id] = true
    table.insert(ids, 1, id)
    local q, prev = L.questInfo(id), nil
    for _, p in ipairs(q and q.all or {}) do if not seen[p] then prev = p; break end end
    if not prev then
      local one, mine = q and q.one or {}, nil
      for _, p in ipairs(one) do
        if log.done[p] then prev = p; break end
        local pq = L.questInfo(p)
        if not mine and pq and L.whyNot(pq) ~= "never" then mine = p end
      end
      prev = prev or mine or one[1]
    end
    id = prev
  end
  local r = { steps = {} }
  for _, i in ipairs(ids) do
    r.steps[#r.steps + 1] = { id = i, name = L.questName(i), state = log.done[i] and "done" or (log.on[i] and "log") or "todo" }
  end
  if not log.done[qid] then
    local s = firstStep(qid, {}, 0)
    if s and not log.on[s] then r.next = s; r.giver = ns.QuestGiverAt(s) end
  end
  return r
end

-- Suite affichée d'une quête de donjon : toutes les quêtes à faire avant, même quand plusieurs sont demandées à la fois
-- (la suite écrite dans InstQuestsData.lua n'en garde qu'une par étape). Mêmes conditions que « Suivre ». Parmi
-- plusieurs au choix : celle déjà faite, sinon celle de ton journal, sinon le chemin le plus court qui te soit ouvert.
local function needs(id, c) -- conditions d'une quête ; inconnue de la base : l'étape écrite juste avant elle
  return L.questInfo(id) or { one = c.prev[id] and { c.prev[id] }, unknown = true }
end
-- Longueur du chemin jusqu'à une quête, comptée une seule fois par quête (sinon les choix multiples se multiplient)
local function size(id, c)
  local n = c.size[id]
  if n then return n end
  c.size[id] = 1000 -- (quête qui reviendrait à elle-même : jamais choisie)
  local q = needs(id, c)
  n = q.unknown and 101 or 1 -- (une quête sans fiche en dernier)
  for _, p in ipairs(q.all or {}) do n = n + size(p, c) end
  local best
  for _, p in ipairs(q.one or {}) do
    local pq = L.questInfo(p)
    if not pq or L.whyNot(pq) ~= "never" then local m = size(p, c); if not best or m < best then best = m end end
  end
  n = n + (best or 0)
  c.size[id] = n
  return n
end
local function before(id, c, depth, out)
  if depth > 60 then return out end
  local q = needs(id, c)
  local function take(p)
    if c.seen[p] then return end
    c.seen[p] = true
    before(p, c, depth + 1, out)
    out[#out + 1] = p
  end
  for _, p in ipairs(q.all or {}) do take(p) end
  local pick, best
  for _, p in ipairs(q.one or {}) do
    if c.seen[p] then return out end
    if L.log.done[p] then pick = p; break end
    if L.log.on[p] then pick, best = p, -1 end
    local pq = L.questInfo(p)
    if best ~= -1 and (not pq or L.whyNot(pq) ~= "never") then
      local n = size(p, c)
      if not best or n < best then pick, best = p, n end
    end
  end
  if not pick then -- (aucune n'est pour toi, race ou classe : la première de ton camp, pour montrer la suite quand même)
    local side = ((UnitFactionGroup and UnitFactionGroup("player")) or ""):sub(1, 1)
    for _, p in ipairs(q.one or {}) do
      local pq = L.questInfo(p)
      if not pick and (not pq or pq.side == "" or pq.side == side) then pick = p end
    end
  end
  if pick then take(pick) end
  return out
end
function ns.FullQuestChain(q)
  if not (q and q.qid and not q.chainFull and ready()) then return q end
  q.chainFull = true
  L.refresh()
  local prev = {}
  for n = 2, #(q.chain or {}) do prev[q.chain[n].qid] = q.chain[n - 1].qid end
  local list = before(q.qid, { seen = { [q.qid] = true }, size = {}, prev = prev }, 0, {})
  if #list == 0 then return q end
  local known, chain, have = {}, {}, { [q.qid] = true }
  for _, c in ipairs(q.chain or {}) do known[c.qid] = c.name end
  local function add(id)
    chain[#chain + 1] = { qid = id, name = ns.QuestTitle(id, known[id] or L.questName(id)), done = L.log.done[id] or false, cur = id == q.qid }
  end
  for _, id in ipairs(list) do if not have[id] then have[id] = true; add(id) end end
  add(q.qid)
  local step = #chain
  for i = (q.step or 0) + 1, #(q.chain or {}) do
    if q.step and not have[q.chain[i].qid] then chain[#chain + 1] = q.chain[i] end
  end
  q.chain, q.step = chain, step
  return q
end
-- Quêtes facultatives qui envoient vers celle-ci (« Allez voir Shoni ») : pas demandées, mais elles donnent de l'expérience
local leads = {}
function ns.QuestLeads(id)
  id = tonumber(id)
  if not (id and ready()) then return {} end
  local all = leads[id]
  if not all then
    all = {}
    local seen = {}
    for _, raw in pairs(ns.CONFORT_QUEST_PINS or {}) do
      for from in raw:gmatch("\n(%d+)|[^\n]*|" .. id .. "%f[^%d]") do
        from = tonumber(from)
        local q = not seen[from] and L.questInfo(from)
        seen[from] = true
        if q and q.to == id then all[#all + 1] = from end
      end
    end
    table.sort(all)
    leads[id] = all
  end
  local out = {}
  for _, from in ipairs(all) do
    local q = L.questInfo(from)
    if not L.log.done[from] and (L.log.on[from] or L.whyNot(q) ~= "never") then out[#out + 1] = from end
  end
  return out
end

-- Donneur dans le donjon : sa zone est le donjon (la carte du jeu donne deux numéros aux Profondeurs de Rochenoire)
local SAME = { [1585] = 1584 }
local function insideOf(q, zid, dungeon)
  local z = SAME[q.npcZone or 0] or q.npcZone
  if z then return z == zid or z == dungeon end
  return not q.npcName and q.level > 0 -- (ni PNJ ni zone dans la base : un objet trouvé sur place la commence)
end

-- Métier qu'une quête demande (BossInfoData.lua, d'après OneForAll) : { line, rank, name, have, ok } ; nil si aucun
local PROF_NAME = { [164] = "Forge", [186] = "Minage", [171] = "Alchimie", [165] = "Travail du cuir", [197] = "Couture",
  [202] = "Ingénierie", [333] = "Enchantement", [182] = "Herboristerie", [393] = "Dépeçage", [185] = "Cuisine", [129] = "Secourisme", [356] = "Pêche" }
function ns.QuestProfNeed(qid)
  local e = ns.INST_QUEST_EXTRA and ns.INST_QUEST_EXTRA[qid]
  if not (e and e.prof) then return nil end
  local line, rank, have, name = e.prof[1], e.prof[2] or 0, nil, nil
  if GetProfessions and GetProfessionInfo then
    local ok0, a, b, c, d, f, g = pcall(GetProfessions)
    for _, p in ipairs(ok0 and { a or false, b or false, c or false, d or false, f or false, g or false } or {}) do
      if p then
        local ok, n, _, r, _, _, _, sl = pcall(GetProfessionInfo, p)
        if ok and sl == line and ns.isNum(r) then have, name = r, ns.isStr(n) and n or nil end
      end
    end
  end
  return { line = line, rank = rank, name = name or PROF_NAME[line] or ns.FrEn("un métier", "a profession"), have = have, ok = have ~= nil and have >= rank }
end

-- Tout ce que la page montre : take (à prendre, la plus proche d'abord), inside (dans le donjon), log (dans le journal),
-- later (niveau trop bas, métier qui manque), lost (donneur sans place sur la carte), hidden (enlevées par le joueur),
-- missed (plus possible : une autre l'a remplacée), gone (pas encore dans WoW Forever), done, total
function ns:DungeonPrep(zid)
  local r = { take = {}, inside = {}, log = {}, later = {}, lost = {}, hidden = {}, missed = {}, gone = {}, done = 0, total = 0 }
  if not ready() then return r end
  L.refresh()
  local hide = (self.db.prepHide or {})[self.charKey] or {}
  local me, dungeon, taken = here(), ns.WingParent(zid), {}
  local lvl = UnitLevel("player") or 1
  local quests, byId = self:InstanceQuests(zid), {}
  for _, q in ipairs(quests) do byId[q.qid] = q end
  for _, q in ipairs(quests) do
    local why, info = nil, L.questInfo(q.qid)
    local extra = ns.INST_QUEST_EXTRA and ns.INST_QUEST_EXTRA[q.qid]
    local open = not q.done and not q.inLog
    local missed
    if info and open and not L.available(info, true) then why, missed = L.whyNot(info)
    elseif not info and open and L.missedBy then missed = L.missedBy(q.qid) end
    if open and extra and extra.gone then
      r.gone[#r.gone + 1] = { qid = q.qid, name = q.name, q = q, level = q.level, items = q.items, gone = true }
    elseif missed then
      -- (manquée : une quête qui la remplace est faite ou prise ; dite à part, plus à faire)
      r.missed[#r.missed + 1] = { qid = q.qid, name = q.name, q = q, level = q.level, items = q.items, missedBy = missed }
    elseif why ~= "never" then -- (autre camp, autre classe)
      r.total = r.total + 1
      local name = q.name
      if info and name:find("^Quête n°") then name = L.questName(q.qid) or name end -- (nouvelle quête de Forever : autre liste)
      local x = { qid = q.qid, name = name, q = q, level = q.level, items = q.items }
      local prof = open and ns.QuestProfNeed(q.qid)
      if q.done then r.done = r.done + 1
      elseif hide[q.qid] then r.hidden[#r.hidden + 1] = x
      elseif q.inLog then x.ready = L.log.complete[q.qid] or false; r.log[#r.log + 1] = x
      elseif prof and not prof.ok then x.why, x.prof = "prof", prof; r.later[#r.later + 1] = x
      elseif math.max(q.req or 0, info and info.req or 0) > lvl then x.req = math.max(q.req or 0, info and info.req or 0); r.later[#r.later + 1] = x
      else
        -- Quête à prendre tout de suite : elle, ou la première de celles qui y mènent
        local step, n, state = q.qid, 1, "take"
        if info then step, n, state = firstStep(q.qid, {}, 1)
        elseif q.state == "pre" then -- (pas de conditions connues : les étapes d'avant viennent de la base des quêtes)
          for _, p in ipairs(q.preNames) do
            local s, m, st = firstStep(p.qid, {}, 2)
            if s then step, n, state = s, m + 1, st; break end
          end
        end
        if not step then
          local low = state == "level"
          x.req = low and true or nil; x.why = state
          r.later[#r.later + 1] = x
        else
          x.step, x.left, x.onStep = step, n, state == "log"
          local sq = byId[step]
          x.stepName = step ~= q.qid and (sq and sq.name or L.questName(step)) or nil
          if x.onStep then r.log[#r.log + 1] = x
          elseif taken[step] then -- (deux quêtes du donjon commencent par la même : une seule ligne)
            taken[step].also, taken[step].alsoId = taken[step].also or {}, taken[step].alsoId or {}
            table.insert(taken[step].also, name); taken[step].alsoId[q.qid] = true
          else
            taken[step] = x
            local best
            for _, p in ipairs(mine(placesOf(step))) do
              local c, wx, wy = world(p.map, p.x / 100, p.y / 100)
              local at = { map = p.map, x = p.x, y = p.y, who = p.who, c = c, wx = wx, wy = wy }
              at.d = distance(me, at)
              if not best or (at.d or 1e9) < (best.d or 1e9) or (not at.d and not best.d and me and at.map == me.map and best.map ~= me.map) then best = at end
            end
            x.giver = best and L.giverName(best.who) or (sq and sq.npcName) or nil
            x.object = best and best.who:sub(1, 1) == "o" or false -- (une affiche, un objet du décor)
            x.zone = not best and sq and sq.npcZone or nil
            x.at = best
            if best then r.take[#r.take + 1] = x
            elseif sq and insideOf(sq, zid, dungeon) then r.inside[#r.inside + 1] = x
            else r.lost[#r.lost + 1] = x end
          end
        end
      end
    end
  end
  -- De proche en proche, une zone à la fois : la plus proche de toi, les autres de sa zone, puis la plus proche de là… ;
  -- les autres continents à la fin
  local left, from, zone = r.take, me, nil
  r.take = {}
  while #left > 0 do
    local bi, bd = 1, nil
    local stay = false
    for _, x in ipairs(left) do stay = stay or x.at.map == zone end
    for i, x in ipairs(left) do
      local d = stay and x.at.map ~= zone and 1e9 or distance(from, x.at) or (from and from.map == x.at.map and 5e4) or (me and me.c and me.c == x.at.c and 1e5) or (from and from.c and from.c == x.at.c and 2e5) or 1e6
      if not bd or d < bd or (d == bd and (x.level or 0) < (left[bi].level or 0)) then bi, bd = i, d end
    end
    from = left[bi].at; zone = from.map
    r.take[#r.take + 1] = table.remove(left, bi)
  end
  r.here = me
  return r
end
---------------------------------------------------------------------------
-- Objectif d'une quête de ton journal : le lieu le plus proche de toi pour un objectif pas encore fait
-- (ObjectifsData.lua, QuestieDB Forever ; Tournee.lua le lit carte par carte). { map, x, y, text } ou nil
---------------------------------------------------------------------------
function ns.QuestObjectiveSpot(id)
  id = tonumber(id)
  local maps = id and ns._QuestMaps and ns._QuestMaps(id)
  if not (maps and maps[1]) then return nil end
  -- Objectifs pas finis, dans l'ordre du jeu : « m1 », « i2 »…
  local open = {}
  local ok, objs = pcall((C_QuestLog and C_QuestLog.GetQuestObjectives) or function() end, id)
  local keys = ns.QuestKeys(id, ok and objs)
  for i, o in ipairs(ok and type(objs) == "table" and objs or {}) do
    if type(o) == "table" and o.finished ~= true then open[#open + 1] = { key = keys[i], text = ns.isStr(o.text) and o.text or nil } end
  end
  local me = here()
  local best, bd, bText
  local function try(map, list, text)
    for _, p in ipairs(list or {}) do
      local c, wx, wy = world(map, p.x / 100, p.y / 100)
      local d = distance(me, { c = c, wx = wx, wy = wy }) or (me and me.map == map and 5e4) or 1e6
      if not bd or d < bd then best, bd, bText = { map = map, x = p.x, y = p.y }, d, text end
    end
  end
  for _, map in ipairs(maps) do
    local t = ns._QuestSpots(map)[id] or {}
    if #open > 0 then
      -- le premier objectif pas fini qui a un lieu connu
      for _, o in ipairs(open) do if t[o.key] then try(map, t[o.key], o.text) end end
    else
      for _, list in pairs(t) do try(map, list, nil) end
    end
  end
  if best then best.text = bText end
  return best
end
-- La quête de ton journal la plus proche de toi (30/12/2026, accueil « Que faire maintenant ») : son prochain objectif,
-- ou l'endroit où la rendre si elle est finie. { q, title, map, x, y, text, who, turnIn, dist (mètres, nil si inconnue) }.
-- Une quête sans lieu connu est laissée de côté ; sur un autre continent, elle passe après celles du tien.
function ns.NearestQuest()
  if not ready() then return nil end
  local log = L.readLog and L.readLog() or L.log
  local me = here()
  local best, bd
  for _, id in ipairs(log and log.list or {}) do
    local spot, turnIn = nil, log.complete[id] and true or false
    if turnIn then
      local t = ns.QuestTurnIn(id)
      if t and t.map and t.x then spot = { map = t.map, x = t.x, y = t.y, who = t.name } end
    else
      spot = ns.QuestObjectiveSpot(id)
    end
    if spot then
      local c, wx, wy = world(spot.map, spot.x / 100, spot.y / 100)
      local real = distance(me, { c = c, wx = wx, wy = wy })
      local d = real or (me and me.map == spot.map and 5e4) or 1e6
      if not bd or d < bd or (d == bd and id < best.q) then
        bd = d
        best = { q = id, title = ns.isStr(log.on[id]) and log.on[id] or L.questName(id), map = spot.map, x = spot.x, y = spot.y,
          text = spot.text, who = spot.who, turnIn = turnIn, dist = real }
      end
    end
  end
  return best
end

-- « Tout remettre » : les quêtes enlevées de la liste reviennent
function ns:PrepReset()
  if self.db.prepHide then self.db.prepHide[self.charKey] = nil end
  if ns.PrepWindowRefresh then ns.PrepWindowRefresh() end
end

---------------------------------------------------------------------------
-- Sans les objectifs à l'écran (réglage coupé) : le repère passe seul à la quête suivante dès qu'une est prise. Avec eux, c'est
-- l'objectif du donjon qui les enchaîne (G.followQuests, ButsApprendre.lua)
---------------------------------------------------------------------------
local guide = false -- donjon suivi
local lastStep
local function nextStop(open)
  if not guide then return end
  local r = ns:DungeonPrep(guide)
  local x = r.take[1]
  if not x then
    -- La suite attend une quête déjà prise : le guide le dit une fois, et reprend seul quand elle est rendue
    for _, l in ipairs(r.log) do
      if l.onStep then
        if lastStep ~= -l.step then
          lastStep = -l.step
          -- Repère sur l'objectif de cette étape, quand on sait où il se fait
          local spot = ns.QuestObjectiveSpot(l.step)
          if spot then ns.GoTo(spot.map, spot.x, spot.y, l.stepName or l.name, open) end
          ns.Notice("« " .. ns.InstanceName(guide) .. " » : finis d'abord « " .. (l.stepName or l.name) .. " », elle est dans ton journal. Le guide reprendra ensuite tout seul."
            .. (spot and " Repère posé sur son objectif." or ""))
        end
        return
      end
    end
    ns.Notice(#r.lost + #r.inside + #r.later == 0 and ("Toutes les quêtes de « " .. ns.InstanceName(guide) .. " » sont prises. Bon donjon !")
      or ("« " .. ns.InstanceName(guide) .. " » : plus rien à prendre pour l'instant. Les autres sont sur la page."))
    guide, lastStep = false, nil
    return
  end
  if x.step == lastStep and not open then return end
  lastStep = x.step
  ns.GoTo(x.at.map, x.at.x, x.at.y, x.stepName or x.name, open)
  ns.Notice("Quête suivante : « " .. (x.stepName or x.name) .. " »" .. (x.giver and (x.object and " : " or ", chez ") .. x.giver or "") .. " (" .. ns.UiMapName(x.at.map) .. ").")
end
function ns:PrepGuide(zid, open)
  guide, lastStep = zid or false, nil
  if guide then nextStop(open) end
  if ns.PrepWindowFollow then ns.PrepWindowFollow(guide) end -- (petite fenêtre, PrepWindow.lua)
end
function ns:PrepGuiding() return guide end
function ns:PrepHide(qid, on)
  self.db.prepHide = self.db.prepHide or {}
  local t = self.db.prepHide[self.charKey] or {}
  self.db.prepHide[self.charKey] = t
  t[qid] = on or nil
  if guide then nextStop(false) end -- (le repère était peut-être sur elle)
  if ns.Goals and ns.Goals.forgetPrep then ns.Goals.forgetPrep(); ns.Goals.soon("PREP") end
end
-- (ns.UiMapName : Commun.lua)
local f = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED" }) do pcall(f.RegisterEvent, f, e) end
local pending = false
f:SetScript("OnEvent", function()
  if pending or not ns.db then return end
  pending = true
  C_Timer.After(1.5, function()
    pending = false
    if guide then nextStop(false) end
    if ns.PrepWindowRefresh then ns.PrepWindowRefresh() end
    ns:RefreshHubSoon("instances")
  end)
end)
