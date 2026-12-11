-- Génère FORGEVER/RecoltesData.lua : où poussent les herbes et où se trouvent les filons de WoW Forever, carte par carte.
-- Source : QuestieDB (données WoW Forever, GPL-3) ; compétences et noms : FORGEVER/ConfortCadresData.lua.
-- Usage : QDB=<dossier QuestieDB> lua tools/gen_recoltes.lua
local QDB = assert(os.getenv("QDB"), "QDB=<dossier QuestieDB>")
local OUT = os.getenv("OUT") or "FORGEVER/RecoltesData.lua"
loadstring = loadstring or load
local modules = {}
local function module(name) modules[name] = modules[name] or { private = {} } return modules[name] end
QuestieLoader = { ImportModule = function(_, n) return module(n) end, CreateModule = function(_, n) return module(n) end }
local DB, ZDB = module("QuestieDB"), module("ZoneDB")
for _, f in ipairs({ "/data/Forever/foreverObjectDB.lua", "/data/Forever/foreverItemDB.lua", "/support/Forever/Zones/areaIdToUiMapId.lua" }) do assert(loadfile(QDB .. f))() end
local objects, items = assert(load(DB.objectData))(), assert(load(DB.itemData))()
local K = DB.objectKeys
local toMap = assert(load(ZDB.private.areaIdToUiMapId))()
for k, v in pairs(assert(load(ZDB.private.areaIdToUiMapIdOverride))()) do toMap[k] = v end

-- Ce que donne chaque herbe et chaque filon (nom vérifié dans la base d'objets)
local GIVES = {
  ["Peacebloom"] = 2447, ["Silverleaf"] = 765, ["Earthroot"] = 2449, ["Mageroyal"] = 785, ["Briarthorn"] = 2450, ["Stranglekelp"] = 3820,
  ["Bruiseweed"] = 2453, ["Wild Steelbloom"] = 3355, ["Grave Moss"] = 3369, ["Kingsblood"] = 3356, ["Liferoot"] = 3357, ["Fadeleaf"] = 3818,
  ["Goldthorn"] = 3821, ["Khadgar's Whisker"] = 3358, ["Wintersbite"] = 3819, ["Firebloom"] = 4625, ["Purple Lotus"] = 8831, ["Arthas' Tears"] = 8836,
  ["Sungrass"] = 8838, ["Blindweed"] = 8839, ["Ghost Mushroom"] = 8845, ["Gromsblood"] = 8846, ["Golden Sansam"] = 13464, ["Dreamfoil"] = 13463,
  ["Mountain Silversage"] = 13465, ["Plaguebloom"] = 13466, ["Icecap"] = 13467, ["Black Lotus"] = 13468,
  ["Copper Vein"] = 2770, ["Tin Vein"] = 2771, ["Incendicite Mineral Vein"] = 3340, ["Silver Vein"] = 2775, ["Lesser Bloodstone Deposit"] = 4278,
  ["Iron Deposit"] = 2772, ["Indurium Mineral Vein"] = 5833, ["Gold Vein"] = 2776, ["Mithril Deposit"] = 3858, ["Truesilver Deposit"] = 7911,
  ["Dark Iron Deposit"] = 11370, ["Small Thorium Vein"] = 10620, ["Rich Thorium Vein"] = 10620, ["Hakkari Thorium Vein"] = 10620,
}
-- Filons couverts de limon : comptés avec le filon ordinaire
local SAME = { ["Ooze Covered Silver Vein"] = "Silver Vein", ["Ooze Covered Gold Vein"] = "Gold Vein", ["Ooze Covered Mithril Deposit"] = "Mithril Deposit",
  ["Ooze Covered Truesilver Deposit"] = "Truesilver Deposit", ["Ooze Covered Thorium Vein"] = "Small Thorium Vein", ["Ooze Covered Rich Thorium Vein"] = "Rich Thorium Vein",
  ["Hakkari Thorium Vein"] = "Rich Thorium Vein" }

local ns = {}
assert(loadfile("FORGEVER/ConfortCadresData.lua"))("FORGEVER", ns)
local nodes, at = {}, {}
for _, prof in ipairs({ 182, 186 }) do
  for _, r in ipairs(ns.NODE_SKILLS[prof]) do
    if not SAME[r[2]] then
      local item = assert(GIVES[r[2]], r[2])
      local n = items[item] and items[item][DB.itemKeys.name]
      assert(n, "objet inconnu : " .. item)
      nodes[#nodes + 1] = { prof = prof, skill = r[1], item = item, en = r[2], fr = r[3] }
      at[r[2]] = #nodes
    end
  end
end

-- Deux points du même filon à moins d'un centième de carte n'en font qu'un
local NEAR = 0.9
local spots, read, kept = {}, 0, 0
local ids = {}
for id in pairs(objects) do ids[#ids + 1] = id end
table.sort(ids)
for _, id in ipairs(ids) do
  local o = objects[id]
  local n = o[K.name]
  local i = at[SAME[n] or n]
  if i then
    local zones = {}
    for z in pairs(type(o[K.spawns]) == "table" and o[K.spawns] or {}) do zones[#zones + 1] = z end
    table.sort(zones)
    for _, z in ipairs(zones) do
      local map = toMap[z]
      if map and map ~= 0 then
        for _, p in ipairs(o[K.spawns][z]) do
          if p[1] > 0 and p[1] < 100 and p[2] > 0 and p[2] < 100 then
            read = read + 1
            spots[map] = spots[map] or {}
            local l = spots[map][i] or {}
            spots[map][i] = l
            local hit
            for _, q in ipairs(l) do if (q[1] - p[1]) ^ 2 + ((q[2] - p[2]) * 0.667) ^ 2 < NEAR * NEAR then hit = q break end end
            if not hit then l[#l + 1] = { p[1], p[2] }; kept = kept + 1 end
          end
        end
      end
    end
  end
end

-- Un point tient en trois lettres : x × 854 + y (en 853es de carte), en base 90 ; ni guillemet, ni apostrophe, ni barre
local ALPHA = {}
for c = 33, 126 do if c ~= 34 and c ~= 39 and c ~= 92 and c ~= 124 then ALPHA[#ALPHA + 1] = string.char(c) end end
assert(#ALPHA == 90)
local function enc(p)
  local x, y = math.min(853, math.floor(p[1] * 8.53 + 0.5)), math.min(853, math.floor(p[2] * 8.53 + 0.5))
  local v = x * 854 + y
  assert(v < 90 ^ 3)
  return ALPHA[math.floor(v / 8100) + 1] .. ALPHA[math.floor(v / 90) % 90 + 1] .. ALPHA[v % 90 + 1]
end

local NL = string.char(10)
local f = assert(io.open(OUT, "wb"))
f:write([[
local _, ns = ...

-- Herbes et filons de WoW Forever, carte par carte. Généré par tools/gen_recoltes.lua : ne pas modifier à la main.
-- Source : QuestieDB (GPL-3). Ce sont tous les endroits où ils peuvent apparaître ; le jeu ne dit pas aux addons lesquels
-- sont là en ce moment.

-- { métier, compétence, objet récolté, nom anglais, nom français }
ns.NODES = {
]])
for _, n in ipairs(nodes) do f:write(string.format("  { %d, %d, %d, %q, %q },\n", n.prof, n.skill, n.item, n.en, n.fr)) end
f:write([[
}
-- [carte] = { [numéro dans ns.NODES] = "points" } : trois lettres par point (Recoltes.lua les lit)
ns.NODE_SPOTS = {
]])
local maps = {}
for m in pairs(spots) do maps[#maps + 1] = m end
table.sort(maps)
for _, m in ipairs(maps) do
  f:write("  [" .. m .. "] = {\n")
  for i = 1, #nodes do
    local l = spots[m][i]
    if l then
      table.sort(l, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
      local s = {}
      for k, p in ipairs(l) do s[k] = enc(p) end
  f:write("    [" .. i .. "] = '" .. table.concat(s) .. "',"..NL)
    end
  end
  f:write("  },\n")
end
f:write("}\n")
f:close()
print(string.format("%d herbes et filons, %d cartes, %d emplacements lus, %d gardés", #nodes, #maps, read, kept))
