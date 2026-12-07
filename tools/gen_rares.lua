-- Génère WowForeverOptimizer/RaresData.lua : monstres rares de WoW Forever (rare et rare élite),
-- avec niveau, zone (identifiant de zone du jeu), positions, carte, nom français et butin.
--
-- Source : base QuestieDB (https://github.com/Questie/QuestieDB), données WoW Forever (data/Forever),
-- noms français (l10n/Forever) et correspondances de cartes (support/Forever/Zones). Licence GPL-3
-- (voir LICENSE.md de QuestieDB et NOTICE.md de Forever Optimizer).
--
-- Usage : python3 tools/test/runlua.py tools/gen_rares.lua   (QDB=chemin vers QuestieDB, défaut ../ext/qdb)

local QDB = os.getenv("QDB") or "/home/claude/ext/qdb"
local OUT = os.getenv("OUT") or "WowForeverOptimizer/RaresData.lua"

-- Environnement minimal pour charger les fichiers de QuestieDB
loadstring = loadstring or load
local modules = {}
local function module(name) modules[name] = modules[name] or { private = {}, correctionKeys = {} } return modules[name] end
QuestieLoader = { ImportModule = function(_, n) return module(n) end, CreateModule = function(_, n) return module(n) end }
function GetLocale() return "frFR" end
local l10n = module("l10n"); l10n.npcNameLookup = {}; l10n.itemLookup = {}

local function run(path)
  local f = assert(loadfile(path), path)
  f()
end
local function evalStr(s) return assert(load(s))() end

run(QDB .. "/data/Forever/foreverNpcDB.lua")
run(QDB .. "/data/Forever/foreverItemDB.lua")
run(QDB .. "/l10n/Forever/lookupNpcs/frFR.lua")
run(QDB .. "/l10n/Forever/lookupItems/frFR.lua")
run(QDB .. "/support/Forever/Zones/areaIdToUiMapId.lua")

local DB = module("QuestieDB")
local npcs = evalStr(DB.npcData)
local items = evalStr(DB.itemData)
local K, IK = DB.npcKeys, DB.itemKeys
local frN = l10n.npcNameLookup.frFR or {}
if type(frN) == "function" then frN = frN() end
local ZP = module("ZoneDB").private
local toMap = evalStr(ZP.areaIdToUiMapId)
for k, v in pairs(evalStr(ZP.areaIdToUiMapIdOverride)) do toMap[k] = v end

-- Butin : objet -> PNJ qui le laissent tomber
local loot = {}
for id, it in pairs(items) do
  -- Butin qui compte : armes, armures et recettes (pas la nourriture, les tissus ni les objets gris communs)
  local cls = it[IK.class]
  local keep = cls == 2 or cls == 4 or cls == 9
  for _, npc in ipairs(keep and it[IK.npcDrops] or {}) do
    loot[npc] = loot[npc] or {}
    loot[npc][#loot[npc] + 1] = id
  end
end

-- Rangs (cmangos) : 2 = rare élite, 4 = rare
local RANK = { [2] = 2, [4] = 1 }
local rows = {}
for id, n in pairs(npcs) do
  local rank = RANK[n[K.rank] or 0]
  local spawns = n[K.spawns]
  -- Écarte les rares sans position connue et ceux des donjons (pas de carte de zone extérieure)
  if rank and type(spawns) == "table" and next(spawns) then
    local zone, pts
    for z, list in pairs(spawns) do
      if (not pts or #list > #pts) and toMap[z] and toMap[z] ~= 0 then zone, pts = z, list end
    end
    if zone and pts and #pts > 0 then
      local fr = frN[id]
      local name = (type(fr) == "table" and fr[1]) or n[K.name]
      local coords = {}
      for i, p in ipairs(pts) do
        if i > 12 then break end
        if p[1] and p[2] and p[1] >= 0 and p[2] >= 0 then coords[#coords + 1] = string.format("%.1f,%.1f", p[1], p[2]) end
      end
      local drops = loot[id] or {}
      table.sort(drops)
      rows[#rows + 1] = { id = id, name = name, en = n[K.name], rank = rank, lo = n[K.minLevel] or 0, hi = n[K.maxLevel] or 0,
        zone = zone, map = toMap[zone], coords = table.concat(coords, ";"), drops = table.concat(drops, ","),
        fac = n[K.friendlyToFaction] }
    end
  end
end
table.sort(rows, function(a, b) return a.id < b.id end)

local function q(s) return string.format("%q", s or ""):gsub("\\\n", "\\n") end
local out = {
  "local ADDON, ns = ...",
  "",
  "-- Monstres rares de WoW Forever : GÉNÉRÉ par tools/gen_rares.lua, ne pas modifier à la main.",
  "-- Source : QuestieDB (données WoW Forever, noms français), licence GPL-3. Voir NOTICE.md.",
  "-- Champs : nom français | nom anglais | rang (1 rare, 2 rare élite) | niveau min | niveau max | zone | carte | positions x,y;… | butin (objets)",
  "ns.RARES_DB = {",
}
for _, r in ipairs(rows) do
  local line = table.concat({ r.name, r.en ~= r.name and r.en or "", r.rank, r.lo, r.hi, r.zone, r.map, r.coords, r.drops }, "|")
  out[#out + 1] = string.format("  [%d] = %s,", r.id, q(line))
end
out[#out + 1] = "}"
out[#out + 1] = ""
-- Noms (français si connus) du butin, affichés tant que le jeu n'a pas encore chargé l'objet
local frI = l10n.itemLookup.frFR or {}
if type(frI) == "function" then frI = frI() end
local seen, ids = {}, {}
for _, r in ipairs(rows) do for id in r.drops:gmatch("%d+") do id = tonumber(id); if not seen[id] then seen[id] = true; ids[#ids + 1] = id end end end
table.sort(ids)
out[#out + 1] = "ns.RARE_ITEM_NAMES = {"
for _, id in ipairs(ids) do
  local fr = frI[id]
  local nm = (type(fr) == "table" and fr[1]) or (type(fr) == "string" and fr) or (items[id] and items[id][IK.name])
  if nm then out[#out + 1] = string.format("  [%d] = %s,", id, q(nm)) end
end
out[#out + 1] = "}"
out[#out + 1] = ""
local f = assert(io.open(OUT, "w"))
f:write(table.concat(out, "\n"))
f:close()
local withLoot = 0
for _, r in ipairs(rows) do if r.drops ~= "" then withLoot = withLoot + 1 end end
print(#rows .. " rares, " .. withLoot .. " avec butin")
