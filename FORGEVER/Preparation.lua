-- FORGEVER — Quêtes d'un donjon (Donjons › un donjon › Quêtes) : les quêtes à prendre avant d'y entrer, la plus proche d'abord, avec leur place sur la
-- carte. Quêtes : InstQuestsData.lua et ConfortQuetesData.lua (QuestieDB Forever) ; l'état vient de ton journal de quêtes.
-- Rien n'est pris à la place du joueur : la page montre où aller, et pose un repère quand on le demande.
local _, ns = ...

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
    if raw:find("\n" .. id .. "|", 1, true) then
      for _, g in ipairs(L.mapData(map).starts) do
        for _, q in ipairs(g.quests) do if q.id == id then p[#p + 1] = { map = map, x = g.x, y = g.y, who = g.who } end end
      end
    end
  end
  places[id] = p
  return p
end
-- Donneur d'une quête (recettes de métier) : { name, sub, map, x, y } du premier donneur connu, nil sinon
function ns.QuestGiverAt(id)
  if not (tonumber(id) and ready()) then return nil end
  local p = placesOf(tonumber(id))[1]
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
            for _, p in ipairs(placesOf(step)) do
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
-- « Me guider » : le repère passe seul à la quête suivante dès qu'une est prise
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
          ns.Notice("« " .. ns.InstanceName(guide) .. " » : finis d'abord « " .. (l.stepName or l.name) .. " », elle est dans ton journal. Le guide reprendra ensuite tout seul.")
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
function ns:PrepGuide(zid, open) guide, lastStep = zid or false, nil; if guide then nextStop(open) end end
function ns:PrepGuiding() return guide end
function ns:PrepHide(qid, on)
  self.db.prepHide = self.db.prepHide or {}
  local t = self.db.prepHide[self.charKey] or {}
  self.db.prepHide[self.charKey] = t
  t[qid] = on or nil
  if guide then nextStop(false) end -- (le repère était peut-être sur elle)
end
function ns.UiMapName(map)
  local ok, i = pcall((C_Map and C_Map.GetMapInfo) or function() end, map)
  return ok and type(i) == "table" and ns.isStr(i.name) and i.name or ("carte " .. tostring(map))
end
local f = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED" }) do pcall(f.RegisterEvent, f, e) end
local pending = false
f:SetScript("OnEvent", function()
  if pending or not ns.db then return end
  pending = true
  C_Timer.After(1.5, function()
    pending = false
    if guide then nextStop(false) end
    ns:RefreshHubSoon("instances")
  end)
end)
