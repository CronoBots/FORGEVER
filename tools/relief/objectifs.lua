-- Places de chaque objectif de quête de WoW Forever, en points bruts ; tools/relief/gen.js les regroupe ensuite.
-- Source : QuestieDB Forever (GPL-3.0), corrections comprises. À lancer DEPUIS le dossier de QuestieDB :
--   lua <dépôt>/tools/relief/objectifs.lua <dépôt> <areaIdToUiMapId.lua de l'addon Questie> <sortie.tsv>
-- Sortie : W quête sorte rang carte x,y;x,y… (monde) · D quête sorte rang pnj/pnj/… (donjon)
-- F quête qui carte nom x,y;x,y… : où la rendre (tools/completer_quetes.py ; « o » devant un objet du décor)
-- Sorte : m monstre, o objet du décor, i objet à rapporter, e lieu à découvrir. Le rang compte dans sa sorte, comme le jeu.
local ROOT, AREAS, OUT = arg[1], arg[2], arg[3]
if _VERSION ~= "Lua 5.1" then -- leur chargeur veut Lua 5.1 : les quelques fonctions qui manquent
  _VERSION = "Lua 5.1"
  unpack = unpack or table.unpack
  math.pow = math.pow or function(a, b) return a ^ b end
  table.getn = table.getn or function(t) return #t end
  loadstring = function(s, n) return load(s, n) end
  getfenv = function() return _G end
  setfenv = function(f, env)
    for i = 1, 250 do
      local n = debug.getupvalue(f, i)
      if n == "_ENV" then debug.upvaluejoin(f, i, function() return env end, 1) return f elseif not n then return f end
    end
    return f
  end
end
local config = dofile("src/config.lua")
local flavor
for _, f in pairs(config.flavors) do if f.name == "Forever" then flavor = f end end
local L = dofile("generator/flavor.lua").load(flavor, nil, true)
local Q, N, O, I = L.Quest.entities, L.Npc.entities, L.Object.entities, L.Item.entities

-- Zones et sous-zones du jeu → carte
local ZONES, WORLD = {}, { [2482] = true, [2521] = true, [2548] = true, [2652] = true }
for m = 1411, 1458 do WORLD[m] = true end
do
  local f = assert(io.open(AREAS, "rb"))
  for a, m in f:read("a"):gmatch("%[(%d+)%]%s*=%s*(%d+)") do if WORLD[tonumber(m)] then ZONES[tonumber(a)] = tonumber(m) end end -- (les donjons ont aussi leur carte)
  f:close()
end
assert(ZONES[12] == 1429, "table des zones introuvable")

-- Chance de chaque monstre de donner l'objet (déjà dans l'addon)
local ns = {}; FORGEVER_NS = ns -- (les modules lisent la table partagée)
assert(loadfile(ROOT .. "/FORGEVER_Quetes/ConfortButinQuetesData.lua"))("FORGEVER", ns)
local function chances(item)
  local out, max = {}, 0
  for p, list in ((ns.CONFORT_DROP_CHANCES or {})[item] or ""):gmatch("([%d.]+):([%d,%-]+)") do
    p = tonumber(p); max = math.max(max, p)
    for a, b in list:gmatch("(%d+)%-?(%d*)") do for n = tonumber(a), tonumber(b) or tonumber(a) do out[n] = p end end
  end
  return out, max
end

local function each(t) local out = {} for k in pairs(t or {}) do if type(k) == "number" then out[#out + 1] = k end end table.sort(out) local i = 0 return function() i = i + 1 if out[i] then return out[i], t[out[i]] end end end
local MAX_NPC = 45 -- au-delà, l'objet tombe un peu partout : pas de lieu à montrer
local function add(list, spawns, who)
  for area, pts in each(type(spawns) == "table" and spawns or {}) do
    for _, p in each(type(pts) == "table" and pts or {}) do
      if type(p) == "table" and tonumber(p[1]) and tonumber(p[2]) then
        if p[1] >= 0 and ZONES[area] then
          local m = ZONES[area]
          list.maps[m] = list.maps[m] or {}
          table.insert(list.maps[m], string.format("%.2f,%.2f", p[1], p[2]))
        else list.inside[who or 0] = true end
      end
    end
  end
end
local function fromItem(list, id, deep)
  local it = I[id]
  if not it then return end
  local drops, objects = it[2] or {}, it[3] or {}
  local rate, best = chances(id)
  local n = 0
  for _ in pairs(drops) do n = n + 1 end
  if n <= MAX_NPC then
    for _, npc in each(drops) do
      if N[npc] and not (rate[npc] and rate[npc] < best / 3) then add(list, N[npc][7], npc) end
    end
  end
  for _, o in each(objects) do if O[o] then add(list, O[o][4]) end end
  if not next(list.maps) then -- (même s'il tombe aussi en donjon : le marchand est plus près)
    local v = 0
    for _ in pairs(it[14] or {}) do v = v + 1 end
    if v <= 12 then for _, npc in each(it[14] or {}) do if N[npc] then add(list, N[npc][7], npc) end end end
  end
  if not deep and not next(list.maps) and not next(list.inside) then for _, c in each(it[4] or {}) do fromItem(list, c, true) end end
end

local out, nW, nD = assert(io.open(OUT, "wb")), 0, 0
for qid, q in each(Q) do
  do -- où la rendre : personnages et objets du décor (« o » devant)
    local fin = type(q[3]) == "table" and q[3] or {}
    local function back(who, e, spawns)
      local list = { maps = {}, inside = {} }
      if e then add(list, spawns) end
      for m, pts in each(list.maps) do out:write("F\t", qid, "\t", who, "\t", m, "\t", tostring(e[1]), "\t", table.concat(pts, ";"), "\n") end
    end
    for _, n in each(fin[1]) do back(n, N[n], N[n] and N[n][7]) end
    for _, n in each(fin[2]) do back("o" .. n, O[n], O[n] and O[n][4]) end
  end
  local function emit(kind, rank, fill)
    local list = { maps = {}, inside = {} }
    fill(list)
    for m, pts in each(list.maps) do out:write("W\t", qid, "\t", kind, "\t", rank, "\t", m, "\t", table.concat(pts, ";"), "\n"); nW = nW + 1 end
    local npcs = {}
    for n in each(list.inside) do if n > 0 then npcs[#npcs + 1] = n end end
    if #npcs > 0 and #npcs <= MAX_NPC then out:write("D\t", qid, "\t", kind, "\t", rank, "\t", table.concat(npcs, "/"), "\n"); nD = nD + 1 end
    return next(list.maps) ~= nil
  end
  local o = type(q[10]) == "table" and q[10] or {}
  local rank, any = { m = 0, o = 0, i = 0, e = 0 }, false
  local function obj(kind, fill) rank[kind] = rank[kind] + 1; if emit(kind, rank[kind], fill) then any = true end end
  for _, c in each(o[1]) do obj("m", function(l) if N[c[1]] then add(l, N[c[1]][7], c[1]) end end) end
  for _, c in each(o[2]) do obj("o", function(l) if O[c[1]] then add(l, O[c[1]][4]) end end) end
  for _, c in each(o[3]) do obj("i", function(l) fromItem(l, c[1]) end) end
  for _, c in each(o[5]) do obj("m", function(l) for _, n in each(type(c[1]) == "table" and c[1] or { c[1] }) do if N[n] then add(l, N[n][7], n) end end end) end
  if type(q[9]) == "table" then obj("e", function(l) add(l, q[9][2]) end) end
  -- Étape particulière (autel, levier, personne à qui parler) quand les objectifs n'ont pas de place à eux
  if not any then
    for _, x in each(q[29]) do
      if type(x) == "table" then
        emit("x", 1, function(l)
          add(l, x[1])
          for _, r in each(x[5]) do
            local t = r[1] == "monster" and N[r[2]] and N[r[2]][7] or r[1] == "object" and O[r[2]] and O[r[2]][4]
            if t then add(l, t, r[1] == "monster" and r[2] or nil) end
          end
        end)
      end
    end
  end
end
out:close()
print(nW .. " objectifs dans le monde, " .. nD .. " en donjon")
