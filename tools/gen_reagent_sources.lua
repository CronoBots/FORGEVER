-- Où trouver chaque composant des recettes de l'addon → FORGEVER/ComposantsData.lua
--
-- Sources :
--   * addon OneForAll - Forever (GPL-3.0-or-later), Data/ReagentSources.lua : vendeurs, créatures qui le donnent, dépeçage,
--     pêche, contenants (lui-même d'après QuestieDB Forever et les pages d'objets de Wowhead Forever) ;
--     Data/ProfessionFees.lua : composants que les marchands n'ont qu'en quantité limitée (VENDOR_LIMITED) ;
--   * QuestieDB (GPL-3) : zone et nom français de chaque PNJ (data/Forever/foreverNpcDB.lua, l10n/Forever).
-- Les herbes et les filons n'y sont pas : l'addon a les siens (RecoltesData.lua).
--
-- Usage, depuis la racine du dépôt : lua tools/gen_reagent_sources.lua <OneForAll> <QuestieDB>
local OFA, QDB = arg[1], arg[2]
assert(OFA and QDB, "usage : lua tools/gen_reagent_sources.lua <OneForAll> <QuestieDB>")
local MAX_VENDORS, MAX_DROPS, MAX_SKIN = 18, 16, 4 -- (16 créatures : avec 5, la plus proche manquait souvent, 24/12/2026)
local BOX = { ["Big-mouth Clam"] = 7973, ["Evergreen Herb Casing"] = 11024 } -- (QuestieDB, foreverItemDB.lua)
-- Zones de pêche : numéro de la carte du jeu (qui en donne le nom dans ta langue)
local MAP = { ["Alterac Mountains"] = 1416, ["Alterac Valley"] = 1459, ["Arathi Highlands"] = 1417, ["Azshara"] = 1447,
  ["Deadwind Pass"] = 1430, ["Desolace"] = 1443, ["Dun Morogh"] = 1426, ["Eastern Plaguelands"] = 1423, ["Elwynn Forest"] = 1429,
  ["Felwood"] = 1448, ["Hillsbrad Foothills"] = 1424, ["Loch Modan"] = 1432, ["Moonglade"] = 1450, ["Mulgore"] = 1412,
  ["Silithus"] = 1451, ["Silverpine Forest"] = 1421, ["Stonetalon Mountains"] = 1442, ["Stranglethorn Vale"] = 1434,
  ["Tanaris"] = 1446, ["The Barrens"] = 1413, ["The Hinterlands"] = 1425, ["Thousand Needles"] = 1441, ["Un'Goro Crater"] = 1449,
  ["Western Plaguelands"] = 1422, ["Westfall"] = 1436, ["Wetlands"] = 1437, ["Winterspring"] = 1452 }

local function read(path)
  local f = assert(io.open(path, "rb"))
  local s = f:read("*a"); f:close()
  return s
end
local function run(path, ...) return assert(loadfile(path))(...) end

-- Composants des recettes de l'addon
local ns = {}
run("FORGEVER/RecipeDetailsData.lua", "FORGEVER", ns)
local wanted = {}
for _, rows in pairs(ns.RECIPE_DETAILS) do
  for _, raw in ipairs(rows) do
    local reag = raw:match("^%d+|%d+|%d+|%d+|%d+|(.*)$")
    for id in (reag or ""):gmatch("(%d+):%d+") do wanted[tonumber(id)] = true end
  end
end
-- PNJ déjà connus de l'addon (RecipeSourcesData.lua) : pas recopiés
local known = {}
for id in read("FORGEVER/RecipeSourcesData.lua"):gmatch("\n  %[(%d+)%] = \"") do known[tonumber(id)] = true end

-- OneForAll
local FLT = {}
run(OFA .. "/Data/ReagentSources.lua", "OneForAll", FLT)
local limited = {}
for id in (read(OFA .. "/Data/ProfessionFees.lua"):match("FLT%.VENDOR_LIMITED = (%b{})") or ""):gmatch("%[(%d+)%]=true") do limited[#limited + 1] = tonumber(id) end
table.sort(limited)

-- QuestieDB : zone et nom français
local npcData = assert(load(read(QDB .. "/data/Forever/foreverNpcDB.lua"):match("QuestieDB%.npcData = %[%[(.-)%]%]")))()
local npcFR = {}
for id, n in read(QDB .. "/l10n/Forever/lookupNpcs/frFR.lua"):gmatch('\n%[(%d+)%] = {"(.-)"') do npcFR[tonumber(id)] = (n:gsub("\\", "")) end

-- PNJ cités : « nom français (vide : le même ; ? : inconnu)|nom anglais|zone|carte|x|y|camp »
local npcs = {}
local function cite(id, t)
  if not t then return false end
  if known[id] and not (t[5] == "A" or t[5] == "H") then return true end -- (déjà là ; un vendeur d'un camp est recopié avec son camp)
  local q = npcData[id]
  local fr = npcFR[id] or "?"
  if fr == t[1] then fr = "" end
  npcs[id] = table.concat({ fr, t[1], q and tonumber(q[9]) and tonumber(q[9]) > 0 and tostring(q[9]) or "", t[2] or "", t[3] or "", t[4] or "", (t[5] == "A" or t[5] == "H") and t[5] or "" }, "|")
  return true
end

local out, n = {}, 0
local ids = {}
for id in pairs(FLT.REAGENT_SOURCES) do if wanted[id] then ids[#ids + 1] = id end end
table.sort(ids)
for _, id in ipairs(ids) do
  local s, parts = FLT.REAGENT_SOURCES[id], {}
  local function list(key, src, max, tbl)
    local t, all = {}, 0
    for _, npc in ipairs(src or {}) do
      if cite(npc, tbl[npc]) then
        all = all + 1
        if #t < max then t[#t + 1] = npc end
      end
    end
    if #t > 0 then parts[#parts + 1] = key .. (all > #t and all or "") .. ":" .. table.concat(t, ",") end
  end
  -- Vendeurs : de chaque camp, autant que possible (le plus proche se choisit en jeu)
  if s.v then
    local A, H, both = {}, {}, {}
    for _, v in ipairs(s.v) do
      local t = FLT.REAGENT_VENDORS[v]
      if t then table.insert(t[5] == "A" and A or t[5] == "H" and H or both, v) end
    end
    local pick = {}
    local per = math.floor(MAX_VENDORS / 3)
    for _, g in ipairs({ both, A, H }) do for i = 1, math.min(#g, per) do pick[#pick + 1] = g[i] end end
    for _, g in ipairs({ both, A, H }) do for i = per + 1, #g do if #pick < MAX_VENDORS then pick[#pick + 1] = g[i] end end end
    local t = {}
    for _, v in ipairs(pick) do if cite(v, FLT.REAGENT_VENDORS[v]) then t[#t + 1] = v end end
    if #t > 0 then parts[#parts + 1] = "v" .. (#s.v > #t and #s.v or "") .. ":" .. table.concat(t, ",") end
  end
  -- Créatures : seulement quand on ne l'achète pas déjà partout (l'eau, le fil…)
  if not (s.v and #s.v >= 3 and (s.dn or #(s.d or {})) > 20) then list("d", s.d, MAX_DROPS, FLT.REAGENT_MOBS) end
  if s.dn and parts[#parts] and parts[#parts]:find("^d") then parts[#parts] = parts[#parts]:gsub("^d%d*:", "d" .. s.dn .. ":") end
  list("k", s.sk, MAX_SKIN, FLT.REAGENT_MOBS)
  if s.f then
    local maps = {}
    for z in s.f:gmatch("[^,]+") do
      z = z:gsub("^%s+", ""):gsub("%s+$", "")
      if MAP[z] then maps[#maps + 1] = MAP[z] else print("zone de pêche sans carte : " .. z) end
    end
    if #maps > 0 then parts[#parts + 1] = "f:" .. table.concat(maps, ",") end
  end
  -- Contenant : son numéro d'objet (le jeu en donne le nom dans ta langue)
  if s.ci then parts[#parts + 1] = "c:" .. assert(BOX[s.ci], "contenant sans numéro : " .. s.ci) end
  if #parts > 0 then n = n + 1; out[#out + 1] = string.format("  [%d] = %q,", id, table.concat(parts, ";")) end
end

local nl = {}
local nids = {}
for id in pairs(npcs) do nids[#nids + 1] = id end
table.sort(nids)
for _, id in ipairs(nids) do nl[#nl + 1] = string.format("  [%d] = %q,", id, npcs[id]) end

local f = assert(io.open("FORGEVER/ComposantsData.lua", "wb"))
f:write([[
local ADDON, ns = ...

-- Fichier généré par tools/gen_reagent_sources.lua : ne pas modifier à la main.
-- Où trouver les composants des recettes. Données de l'addon OneForAll - Forever (GPL-3.0-or-later ; vendeurs,
-- créatures, dépeçage, pêche, contenants, d'après QuestieDB et Wowhead Forever), noms français et zones des PNJ de
-- QuestieDB (GPL-3). Les herbes et les filons : RecoltesData.lua.

-- Composant : « v[nombre]:vendeurs;d[nombre]:créatures;k:dépecées;f:cartes où le pêcher;c:objet qui le contient » (PNJ : ns.REAGENT_NPCS ou
-- ns.RECIPE_NPCS)
ns.REAGENT_WHERE = {
]] .. table.concat(out, "\n") .. [[

}
-- PNJ : « nom français (vide : le même ; ? : inconnu)|nom anglais|zone|carte|x|y|camp »
ns.REAGENT_NPCS = {
]] .. table.concat(nl, "\n") .. [[

}
-- Vendus en quantité limitée : le marchand n'en a que quelques-uns, revenus avec le temps
ns.VENDOR_LIMITED = "]] .. table.concat(limited, " ") .. [["
]])
f:close()
print(n .. " composants, " .. #nids .. " PNJ, " .. #limited .. " en quantité limitée")
