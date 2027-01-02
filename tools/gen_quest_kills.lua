-- Génère FORGEVER_Quetes/QuetesMonstresData.lua : les monstres à tuer de chaque quête, objectif par objectif.
-- Source : QuestieDB Forever (GPL-3.0), corrections et quêtes propres à Forever comprises (02/01/2027 : l'ancien générateur
-- ne lisait que la base brute ; aucune des 1 662 quêtes de Forever n'avait son monstre, donc pas de visage à l'écran).
-- À lancer DEPUIS le dossier de QuestieDB :  lua <dépôt>/tools/gen_quest_kills.lua <dépôt>
-- Une quête : ses objectifs à tuer séparés par « ; », dans l'ordre de la base ; un objectif : ses monstres séparés par
-- « , » (plusieurs monstres comptent pour le même objectif). Un « ? » devant : la base range ces objectifs en deux listes
-- (monstres simples, monstres au choix) dont l'ordre en jeu n'est pas sûr ; l'addon ne montre alors pas de chiffre.
local ROOT = arg[1]
if _VERSION ~= "Lua 5.1" then -- leur chargeur veut Lua 5.1 : les quelques fonctions qui manquent (comme tools/relief/objectifs.lua)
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
local flavor
for _, f in pairs(dofile("src/config.lua").flavors) do if f.name == "Forever" then flavor = f end end
local L = dofile("generator/flavor.lua").load(flavor, nil, true)
local Q, I = L.Quest.entities, L.Item.entities

local function keys(t) local out = {} for k in pairs(type(t) == "table" and t or {}) do if type(k) == "number" then out[#out + 1] = k end end table.sort(out) return out end
local lines, unsure = {}, 0
for _, q in ipairs(keys(Q)) do
  local o = type(Q[q][10]) == "table" and Q[q][10] or {}
  local parts, simple, choice = {}, 0, 0
  for _, i in ipairs(keys(o[1])) do
    local c = o[1][i]
    if type(c) == "table" and type(c[1]) == "number" then simple = simple + 1; parts[#parts + 1] = tostring(c[1]) end
  end
  for _, i in ipairs(keys(o[5])) do
    local c = o[5][i]
    if type(c) == "table" then
      local ids, seen = {}, {}
      for _, n in pairs(type(c[1]) == "table" and c[1] or { c[1] }) do if type(n) == "number" and not seen[n] then seen[n] = true; ids[#ids + 1] = n end end
      if type(c[2]) == "number" and not seen[c[2]] then ids[#ids + 1] = c[2] end
      table.sort(ids)
      if ids[1] then choice = choice + 1; parts[#parts + 1] = table.concat(ids, ",") end
    end
  end
  if parts[1] then
    local mix = simple > 0 and choice > 0
    if mix then unsure = unsure + 1 end
    lines[#lines + 1] = string.format('  [%d] = "%s%s",\n', q, mix and "?" or "", table.concat(parts, ";"))
  end
end
local f = assert(io.open(ROOT .. "/FORGEVER_Quetes/QuetesMonstresData.lua", "wb"))
f:write([[
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)

-- Monstres à tuer de chaque quête, objectif par objectif. Source : QuestieDB Forever (GPL-3.0), corrections comprises.
-- Généré par tools/gen_quest_kills.lua. Ne pas modifier à la main.
-- [quête] = "monstre,monstre;monstre" : « ; » entre deux objectifs, « , » entre les monstres d'un même objectif.
-- « ? » devant : l'ordre de ces objectifs en jeu n'est pas sûr, aucun chiffre n'est montré pour cette quête.
ns.QUEST_KILLS = {
]], table.concat(lines), "}\n")
f:close()
print(#lines .. " quêtes avec des monstres à tuer ; " .. unsure .. " à l'ordre incertain")

-- Second fichier demandé : quête, objet, classe de l'objet, ses porteurs (tools/completer_butin_quetes.py)
if arg[2] then
  f = assert(io.open(arg[2], "wb"))
  for _, q in ipairs(keys(Q)) do
    local o = type(Q[q][10]) == "table" and Q[q][10][3]
    for _, i in ipairs(keys(o)) do
      local id = o[i][1]
      local it, who = I[id], {}
      for _, n in pairs(it and type(it[2]) == "table" and it[2] or {}) do who[#who + 1] = n end
      table.sort(who)
      f:write(q, "\t", id, "\t", tostring(it and it[12] or ""), "\t", table.concat(who, ","), "\n")
    end
  end
  f:close()
end
