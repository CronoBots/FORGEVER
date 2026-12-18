-- Récompenses des quêtes de WoW Forever : expérience, réputations et objets. Écrit FORGEVER_Quetes/RecompensesData.lua.
-- Source : QuestieDB Forever (GPL-3.0), corrections comprises :
--   - expérience : support/Forever/QuestXP/xpDB-traces.lua (relevée en jeu sur Forever par les joueurs de Questie),
--     sinon xpDB-classic.lua (base Classic reprise par QuestieDB Forever) ;
--   - réputations : champ reputationReward des quêtes ;
--   - objets : champ questRewards des objets (au choix ou donnés, le jeu ne les distingue pas ici) ;
--   - suite : la quête est demandée avant une autre (champs preQuestGroup et preQuestSingle de l'autre) : « + » après le niveau.
-- À lancer DEPUIS le dossier de QuestieDB :
--   lua <dépôt>/tools/gen_quest_rewards.lua <dépôt>
local ROOT = arg[1] or "."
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
local Q, I = L.Quest.entities, L.Item.entities

-- Expérience : base Classic, puis les relevés de Forever par-dessus
local QXP = { db = {} }
QuestieLoader = { ImportModule = function() return QXP end }
dofile("support/Forever/QuestXP/xpDB-classic.lua")
local seed = QXP.db
QXP.db = setmetatable({}, { __index = seed })
dofile("support/Forever/QuestXP/xpDB-traces.lua")
local traced = 0
for _ in pairs(rawget(QXP, "db")) do traced = traced + 1 end

-- Objets donnés par chaque quête
local items = {}
for id, it in pairs(I) do
  local qr = type(it) == "table" and it[6]
  if type(qr) == "table" then
    for _, q in ipairs(qr) do
      items[q] = items[q] or {}
      table.insert(items[q], id)
    end
  end
end

-- Quêtes qui en ouvrent une autre (jamais « peu utiles » : sans elles, pas de suite)
local leads = {}
for _, q in pairs(Q) do
  if type(q) == "table" then
    for _, k in ipairs({ 12, 13 }) do
      for _, p in ipairs(type(q[k]) == "table" and q[k] or {}) do if tonumber(p) then leads[tonumber(p)] = true end end
    end
  end
end

local rows, byLevel, n = {}, {}, 0
for id, q in pairs(Q) do
  if type(q) == "table" then
    local x = QXP.db[id]
    local lvl, xp = 0, 0
    if type(x) == "table" then lvl, xp = tonumber(x[1]) or 0, tonumber(x[2]) or 0 end
    if lvl <= 0 then lvl = tonumber(q[5]) or 0 end
    local reps = {}
    for _, r in ipairs(type(q[26]) == "table" and q[26] or {}) do
      if type(r) == "table" and tonumber(r[1]) and tonumber(r[2]) and r[2] ~= 0 then reps[#reps + 1] = r[1] .. "=" .. math.floor(r[2]) end
    end
    local its = items[id] or {}
    table.sort(its)
    if xp > 0 or #reps > 0 or #its > 0 or leads[id] then
      n = n + 1
      rows[#rows + 1] = { id = id, s = table.concat({ id, lvl .. (leads[id] and "+" or ""), xp, table.concat(reps, ","), table.concat(its, ",") }, ":") }
      if xp > 0 and lvl > 0 and lvl <= 60 then byLevel[lvl] = byLevel[lvl] or {}; table.insert(byLevel[lvl], xp) end
    end
  end
end
table.sort(rows, function(a, b) return a.id < b.id end)

-- Expérience d'une vraie quête de chaque niveau (les trois quarts des quêtes de ce niveau en donnent moins : les simples
-- messages à porter tirent la médiane vers le bas), jamais moins qu'au niveau d'avant : repère pour « beaucoup » ou « peu »
-- Lissé : la médiane des niveaux voisins (2 de chaque côté), sans qu'une poignée de quêtes d'élite fasse un saut
local p75 = {}
for lvl = 1, 60 do
  local t = byLevel[lvl]
  if t and #t >= 5 then table.sort(t); p75[lvl] = t[math.floor(#t * 0.75) + 1] or t[#t] end
end
local ref, last = {}, 0
for lvl = 1, 60 do
  local w = {}
  for k = lvl - 2, lvl + 2 do if p75[k] then w[#w + 1] = p75[k] end end
  table.sort(w)
  if #w > 0 then last = math.max(last, w[math.floor((#w + 1) / 2)]) end
  ref[lvl] = last
end

local buckets, order = {}, {}
for _, r in ipairs(rows) do
  local b = math.floor(r.id / 256)
  if not buckets[b] then buckets[b] = {}; order[#order + 1] = b end
  table.insert(buckets[b], r.s)
end

local out = {}
out[#out + 1] = "local _, ns = ...\n"
out[#out + 1] = "-- Récompenses des quêtes de WoW Forever : expérience, réputations et objets. Source : QuestieDB Forever (GPL-3.0),"
out[#out + 1] = "-- corrections comprises ; expérience relevée en jeu sur Forever (xpDB-traces), sinon la base Classic de QuestieDB."
out[#out + 1] = "-- Généré par tools/gen_quest_rewards.lua, ne pas modifier à la main."
out[#out + 1] = "-- Par tranche de 256 numéros : « quête:niveau:expérience:faction=points,…:objet,…; » (« + » après le niveau : elle en ouvre une autre)"
out[#out + 1] = "ns.QUEST_REWARDS = {"
for _, b in ipairs(order) do out[#out + 1] = "  [" .. b .. "] = \"" .. table.concat(buckets[b], ";") .. "\"," end
out[#out + 1] = "}"
local r = {}
for lvl = 1, 60 do r[#r + 1] = tostring(ref[lvl] or 0) end
out[#out + 1] = "-- Expérience d'une vraie quête de ce niveau (les trois quarts en donnent moins), du niveau 1 au niveau 60"
out[#out + 1] = "ns.QUEST_XP_REF = { " .. table.concat(r, ", ") .. " }"
local f = assert(io.open(ROOT .. "/FORGEVER_Quetes/RecompensesData.lua", "wb"))
f:write(table.concat(out, "\n") .. "\n")
f:close()
print(string.format("%d quêtes (%d tranches), expérience relevée sur Forever pour %d", n, #order, traced))
