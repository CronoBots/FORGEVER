-- Génère FORGEVER/HarmonisationsData.lua : pour chaque quête des harmonisations et du set de donjon (FORGEVER/Guild.lua,
-- FORGEVER/SetDonjon.lua), son niveau, le niveau requis, son objectif (français et anglais), où la prendre et où la rendre.
-- Source : QuestieDB (données WoW Forever, licence GPL-3.0) : quêtes, PNJ, objets du décor, noms français, cartes.
-- Usage : QDB=<dossier QuestieDB> lua tools/gen_harmonisations.lua
local QDB = assert(os.getenv("QDB"), "QDB=<dossier QuestieDB>")
local OUT = os.getenv("OUT") or "FORGEVER/HarmonisationsData.lua"
loadstring, tinsert, sort = loadstring or load, table.insert, table.sort
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
local modules = {}
local function module(name) modules[name] = modules[name] or { private = {} } return modules[name] end
QuestieLoader = { ImportModule = function(_, n) return module(n) end, CreateModule = function(_, n) return module(n) end }
function GetLocale() return "frFR" end
function UnitFactionGroup() return "Alliance" end
local l10n = module("l10n"); l10n.npcNameLookup, l10n.questLookup, l10n.objectLookup, l10n.itemLookup = {}, {}, {}, {}
local X = module("Expansions"); X.Current, X.Era, X.Tbc, X.Wotlk, X.Cata = 0, 0, 1, 2, 3
local DB, ZDB = module("QuestieDB"), module("ZoneDB")
local function run(f) assert(loadfile(QDB .. f))() end
for _, f in ipairs({ "/data/Forever/foreverQuestDB.lua", "/data/Forever/foreverNpcDB.lua", "/data/Forever/foreverObjectDB.lua",
  "/support/Forever/Zones/areaIdToUiMapId.lua", "/support/Forever/Zones/dungeons.lua" }) do run(f) end
local quests, npcs, objects = assert(load(DB.questData))(), assert(load(DB.npcData))(), assert(load(DB.objectData))()
local QK, NK, OK = DB.questKeys, DB.npcKeys, DB.objectKeys
local toMap = assert(load(ZDB.private.areaIdToUiMapId))()
for k, v in pairs(assert(load(ZDB.private.areaIdToUiMapIdOverride))()) do toMap[k] = v end
-- Instances : numéro de zone principal de chaque donjon (les autres numéros de ses parties y renvoient), écrit comme
-- l'addon le connaît (ns.InstanceEntrance, LieuxData.lua : Pic Rochenoire, Stratholme et Hache-tripes y ont le leur)
local FORGEVER_ZONE = { [1583] = 9015831, [2017] = 9020171, [2557] = 9025571, [796] = 9007961 }
local INST = {}
for id, d in pairs(ZDB.private.dungeons) do
  INST[id] = { id = FORGEVER_ZONE[id] or id, name = d[1] }
  for _, a in ipairs(d[2] or {}) do INST[a] = INST[id] end
end
-- Noms français : la liste de base, complétée par les noms vus en jeu (traces)
local function names(kind, field)
  local out = {}
  for _, dir in ipairs({ "/l10n/Forever/", "/l10n/Forever/traces/" }) do
    l10n[field].frFR = nil
    local ok = pcall(run, dir .. kind .. "/frFR.lua")
    local t = l10n[field].frFR
    if type(t) == "function" then t = t() end
    for k, v in pairs(ok and type(t) == "table" and t or {}) do out[k] = v end
  end
  return out
end
local QF, NF, OF = names("lookupQuests", "questLookup"), names("lookupNpcs", "npcNameLookup"), names("lookupObjects", "objectLookup")
local IF = names("lookupItems", "itemLookup")
-- Corrections propres à Forever (PNJ, objets et quêtes ajoutés ou changés) : « _add » ajoute, le reste remplace
DB.npcRanks = setmetatable({}, { __index = function() return 0 end })
ZDB.zoneIDs = setmetatable({}, { __index = function(_, k) return 0 end })
DB.factionTemplates, DB.waypointPresets = setmetatable({}, { __index = function() return 0 end }), setmetatable({}, { __index = function() return {} end })
DB.raceKeys = setmetatable({}, { __index = function() return 0 end })
DB.classKeys = setmetatable({}, { __index = function() return 0 end })
DB.sortKeys = setmetatable({}, { __index = function() return 0 end })
DB.specialFlags = setmetatable({}, { __index = function() return 0 end })
DB.questFlags = setmetatable({}, { __index = function() return 0 end })
for _, c in ipairs({ { "ForeverBaseNpc", "/src/corrections/Forever/generated/foreverBaseNpc.lua", npcs, NK },
  { "ForeverBaseObject", "/src/corrections/Forever/generated/foreverBaseObject.lua", objects, OK },
  { "ForeverBaseQuest", "/src/corrections/Forever/generated/foreverBaseQuest.lua", quests, QK } }) do
  local keys = c[4]
  local named = {}
  for k, v in pairs(keys) do named[k] = v end
  setmetatable(keys, { __index = function(_, k)
    local base = type(k) == "string" and k:match("^(.-)_add$")
    if base and named[base] then return "add:" .. named[base] end
    return "?" .. tostring(k)
  end })
  run(c[2])
  for id, x in pairs(module(c[1]):Load()) do
    local t = c[3][id] or {}
    c[3][id] = t
    for k, v in pairs(x) do
      if type(k) == "number" then t[k] = v
      elseif type(k) == "string" and k:find("^add:") then
        local f = tonumber(k:sub(5))
        if type(v) == "table" then
          t[f] = t[f] or {}
          for i, e in pairs(v) do
            if type(e) == "table" then t[f][i] = t[f][i] or {}; for _, z in ipairs(e) do table.insert(t[f][i], z) end
            else table.insert(t[f], e) end
          end
        end
      end
    end
  end
  setmetatable(keys, nil)
end

-- 99435 : seconde version de « La grande mascarade » (6403), lancée par l'écuyer Rowe quand Windsor n'est plus là ; même
-- texte, même suite (Wowhead Forever, 02/01/2027)
if quests[6403] and not quests[99435] then
  local t = {}; for k, v in pairs(quests[6403]) do t[k] = v end
  t[QK.startedBy] = { { 17804 } }; quests[99435] = t; QF[99435] = QF[6403]
end

-- Quêtes des harmonisations et du set de donjon : les numéros des « q = { … } » des deux fichiers, et ceux des tables
-- du set de donjon (quêtes 8900 à 9100, selon la classe et le camp)
local want, order = {}, {}
local function add(id) id = tonumber(id); if id and id >= 100 and not want[id] then want[id] = true; order[#order + 1] = id end end
for _, f in ipairs({ "FORGEVER/Guild.lua", "FORGEVER/SetDonjon.lua" }) do
  local src = assert(io.open(f, "rb")):read("a")
  for list in src:gmatch("q%s*=%s*(%b{})") do for id in list:gmatch("%d+") do add(id) end end
  if f:find("SetDonjon") then for id in src:gmatch("%d+") do if tonumber(id) >= 8900 and tonumber(id) <= 9100 then add(id) end end end
end
sort(order)

local function first(t) return type(t) == "table" and t[1] or nil end
local function clean(s) return (tostring(s or ""):gsub("[|\"\\]", ""):gsub("[\r\n]+", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")) end
local function short(s, n) s = clean(s); if #s > n then s = s:sub(1, n):gsub("[\128-\191]*$", ""):gsub("[\192-\255]$", "") .. "…" end return s end
-- Où se trouve un PNJ ou un objet : la zone où il apparaît le plus, son premier point. Dans un donjon : le numéro du
-- donjon (l'addon pose alors le repère à son entrée, LieuxData.lua).
local function where(spawns, zone)
  local bestZ, bestN
  for z, pts in pairs(type(spawns) == "table" and spawns or {}) do
    local n = type(pts) == "table" and #pts or 0
    local inst = INST[z]
    local ok = inst or (toMap[z] and toMap[z] ~= 0 and type(pts[1]) == "table" and pts[1][1] and pts[1][1] > 0)
    -- (une vraie carte du monde passe devant un donjon, à nombre égal)
    if ok and (not bestN or n > bestN or (n == bestN and INST[bestZ] and not inst)) then bestZ, bestN = z, n end
  end
  if not bestZ and zone and INST[zone] then return { inst = INST[zone].id } end
  if not bestZ then return nil end
  if INST[bestZ] then return { inst = INST[bestZ].id } end
  local p = spawns[bestZ][1]
  return { map = toMap[bestZ], x = p[1], y = p[2] }
end
-- qzone : zone de la quête ; un PNJ sans lieu connu, pour une quête de donjon, est dans ce donjon
local function place(by, kind, qzone)
  by = type(by) == "table" and by or {}
  for _, id in ipairs(by[1] or {}) do
    local n = npcs[id]
    if n then
      local w = where(n[NK.spawns], n[NK.zoneID]) or (INST[qzone] and { inst = INST[qzone].id })
      if w then
        local fr = NF[id]
        w.who, w.whoEN = clean(type(fr) == "table" and fr[1] or fr or n[NK.name]), clean(n[NK.name])
        return w
      end
    end
  end
  for _, id in ipairs(by[2] or {}) do
    local o = objects[id]
    if o then
      local w = where(o[OK.spawns], o[OK.zoneID]) or (INST[qzone] and { inst = INST[qzone].id })
      if w then
        local fr = OF[id]
        w.who, w.whoEN = clean(type(fr) == "table" and fr[1] or fr or o[OK.name]), clean(o[OK.name])
        return w
      end
    end
  end
  -- Quête commencée par un objet trouvé : son nom, sans lieu (sauf le donjon de la quête)
  if kind == "start" then
    for _, id in ipairs(by[3] or {}) do
      local fr = IF[id]
      return { item = id, who = clean(type(fr) == "table" and fr[1] or fr or ("objet " .. id)) }
    end
  end
end
local function text(w)
  if not w then return "" end
  local at = w.inst and ("i" .. w.inst) or (w.map and string.format("%d,%.1f,%.1f", w.map, w.x, w.y)) or (w.item and ("o" .. w.item)) or ""
  return at .. "," .. (w.who or "") .. (w.whoEN and w.whoEN ~= w.who and ("~" .. w.whoEN) or "")
end

local rows, missing = {}, {}
for _, id in ipairs(order) do
  local q = quests[id]
  if not q then missing[#missing + 1] = id
  else
    local fr = QF[id]
    local objEN = first(q[QK.objectivesText]) or ""
    local objFR = type(fr) == "table" and first(fr[2]) or objEN
    local zone = q[QK.zoneOrSort]
    local s = place(q[QK.startedBy], "start", zone)
    -- Objet trouvé dans un donjon : la quête y commence
    if s and s.item and type(zone) == "number" and INST[zone] then s.inst = INST[zone].id end
    local e = place(q[QK.finishedBy], "end", zone)
    rows[#rows + 1] = string.format('  [%d] = { %d, %d, "%s", "%s", "%s", "%s" },', id, q[QK.questLevel] or 0, q[QK.requiredLevel] or 0,
      text(s), text(e), short(objFR, 230), short(objEN, 230))
  end
end
-- Quêtes de la clé des égouts de Dalaran que QuestieDB n'a pas encore (20/12/2026) : niveaux, donneurs et positions de
-- OneForAll - Forever 6.19.1 (GPL-3, Data/DungeonKeys.lua, d'après QuestieDB Forever), objectifs de Wowhead Forever
local EXTRA = {
  [92432] = [[{ 33, 30, "1424,48.3,60.0,Emissary Jacques", "1421,68.4,45.2,Image de l'archimage Modera~Image of Archmage Modera", "Allez voir l’image de l’archimage Modera près de la cité de Dalaran.", "Report to the Image of Archmage Modera near the City of Dalaran." }]],
  [92458] = [[{ 33, 24, "1421,68.4,45.2,Image de l'archimage Modera~Image of Archmage Modera", "1421,68.4,45.2,Image de l'archimage Modera~Image of Archmage Modera", "Collectez le granule arcanique pour l’image de l’archimage Modera, près de la cité de Dalaran.", "Collect the Arcane Mote for the Image of Archmage Modera near the City of Dalaran." }]],
  [96984] = [[{ 33, 24, "1421,68.4,45.2,Image de l'archimage Modera~Image of Archmage Modera", "1424,61.6,20.9,Magus Wordeen Voidglare", "Récupérez le granule arcanique pour le magus Wordeen Toisevide à Moulin-de-Tarren.", "Collect the Arcane Mote in the City of Dalaran for Magus Wordeen Voidglare in Tarren Mill." }]],
}
local have = {}
for _, r in ipairs(rows) do have[tonumber(r:match("%[(%d+)%]"))] = true end
for id, r in pairs(EXTRA) do if not have[id] then rows[#rows + 1] = string.format("  [%d] = %s,", id, r) end end
table.sort(rows, function(a, b) return tonumber(a:match("%[(%d+)%]")) < tonumber(b:match("%[(%d+)%]")) end)
local f = assert(io.open(OUT, "wb"))
f:write("local ADDON, ns = ...\n\n")
f:write("-- Quêtes des harmonisations et du set de donjon : niveau, niveau requis, où la prendre, où la rendre, objectif (français,\n")
f:write("-- anglais). Lieu : « carte,x,y,nom » ; « i<zone>,nom » : dans ce donjon (repère à son entrée) ; « o<objet>,nom » : commence\n")
f:write("-- avec un objet trouvé ; « nom~nom anglais » quand ils diffèrent.\n")
f:write("-- Source : QuestieDB (données WoW Forever, licence GPL-3.0). Généré par tools/gen_harmonisations.lua : ne pas modifier.\n")
f:write("ns.ATTUNE_QUESTS = {\n")
f:write(table.concat(rows, "\n"), "\n}\n")
f:close()
print(#rows .. " quêtes" .. (#missing > 0 and (", absentes de QuestieDB : " .. table.concat(missing, " ")) or ""))
