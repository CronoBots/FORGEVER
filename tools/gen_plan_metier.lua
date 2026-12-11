-- Génère FORGEVER/PlanMetierData.lua : outils et ateliers des recettes, et qui enseigne les rangs que les maîtres n'ont pas.
-- Sources : tables SpellTotems, TotemCategory, SpellCastingRequirements et SpellFocusObject du client WoW Forever (wago.tools,
-- produit « wowf ») ; positions : QuestieDB (GPL-3).
-- Usage : QDB=<dossier QuestieDB> CSV=<dossier des quatre tables> lua tools/gen_plan_metier.lua
local QDB, CSV = assert(os.getenv("QDB"), "QDB=<dossier QuestieDB>"), assert(os.getenv("CSV"), "CSV=<dossier des tables>")
local OUT = os.getenv("OUT") or "FORGEVER/PlanMetierData.lua"
loadstring = loadstring or load

-- Recettes connues de l'addon
local mine, nMine = {}, 0
for line in io.lines("FORGEVER/RecipeDetailsData.lua") do
  for s in line:gmatch('"(%d+)|%d+|%d+|%d+|%d+|') do mine[tonumber(s)] = true; nMine = nMine + 1 end
end
assert(nMine > 2000, "recettes illisibles")

local function rows(name, fn)
  local cols
  for line in io.lines(CSV .. "/" .. name .. ".csv") do
    line = line:gsub("\r", "")
    local f = {}
    for v in (line .. ","):gmatch('([^,]*),') do f[#f + 1] = (v:gsub('"', "")) end
    if not cols then cols = {}; for i, c in ipairs(f) do cols[c] = i end
    else fn(function(c) return f[assert(cols[c], c)] end) end
  end
end
-- Outil demandé → objet
local TOOL = { [12] = 9149, [14] = 6219, [15] = 10498, [162] = 5956, [165] = 2901, [166] = 7005, [373] = 6218, [374] = 6339, [375] = 11130, [376] = 11145, [377] = 16207 }
-- Ateliers qu'on trouve partout ; les autres gardent leur nom anglais (RARE : le plan les évite)
local PLACE = { ["Anvil"] = "anvil", ["Forge"] = "forge", ["Cooking Fire"] = "fire" }
local focus, tools, at = {}, {}, {}
rows("SpellFocusObject", function(g) focus[tonumber(g("ID"))] = g("Name_lang") end)
rows("SpellTotems", function(g)
  local s = tonumber(g("SpellID"))
  if not mine[s] then return end
  local t = {}
  for i = 0, 1 do
    local c, o = tonumber(g("RequiredTotemCategoryID_" .. i)), tonumber(g("Totem_" .. i))
    if c > 0 then t[#t + 1] = assert(TOOL[c], "outil inconnu : " .. c) end
    if o > 0 then t[#t + 1] = o end
  end
  table.sort(t)
  if #t > 0 then tools[s] = table.concat(t, " ") end
end)
rows("SpellCastingRequirements", function(g)
  local s, f = tonumber(g("SpellID")), tonumber(g("RequiresSpellFocus"))
  if mine[s] and f > 0 then at[s] = PLACE[focus[f]] or "rare" end
end)
local sigs, order = {}, {}
for s in pairs(mine) do
  if tools[s] or at[s] then
    local k = (at[s] or "") .. "|" .. (tools[s] or "")
    if not sigs[k] then sigs[k] = {}; order[#order + 1] = k end
    table.insert(sigs[k], s)
  end
end
table.sort(order)

-- Rangs appris hors des maîtres : livre d'un marchand, ou quête
local D = {}
do
  local modules = {}
  local function module(name) modules[name] = modules[name] or { private = {} } return modules[name] end
  QuestieLoader = { ImportModule = function(_, n) return module(n) end, CreateModule = function(_, n) return module(n) end }
  function GetLocale() return "frFR" end
  module("l10n").npcNameLookup = {}
  for _, f in ipairs({ "/data/Forever/foreverNpcDB.lua", "/data/Forever/foreverItemDB.lua", "/data/Forever/foreverQuestDB.lua", "/l10n/Forever/lookupNpcs/frFR.lua", "/support/Forever/Zones/areaIdToUiMapId.lua" }) do assert(loadfile(QDB .. f))() end
  local DB, ZP = module("QuestieDB"), module("ZoneDB").private
  local function get(s) return type(s) == "string" and assert(load(s))() or s end
  D.npcs, D.items, D.quests, D.NK, D.IK, D.QK = get(DB.npcData), get(DB.itemData), get(DB.questData), DB.npcKeys, DB.itemKeys, DB.questKeys
  D.map = get(ZP.areaIdToUiMapId); for k, v in pairs(get(ZP.areaIdToUiMapIdOverride) or {}) do D.map[k] = v end
  local fr = module("l10n").npcNameLookup.frFR; D.fr = type(fr) == "function" and fr() or fr or {}
end
local RANKS = { { 185, 225, item = 16072 }, { 129, 225, item = 16084 }, { 356, 225, item = 16083 }, { 185, 300, quest = { 6610 } }, { 129, 300, quest = { 6622, 6624 } }, { 356, 300, quest = { 6607 } } }
local function quote(s) return string.format("%q", s) end
local out = { [=[
local _, ns = ...

-- Monter son métier (PlanMetier.lua) : ce qu'il faut pour fabriquer, et qui enseigne les rangs que les maîtres n'ont pas.
-- Généré par tools/gen_plan_metier.lua : ne pas modifier à la main. Sources : tables SpellTotems et SpellCastingRequirements
-- du client WoW Forever (wago.tools, produit « wowf »), QuestieDB (GPL-3).

-- { atelier (anvil : enclume, forge, fire : feu de camp, rare : atelier particulier), outils (objets), recettes (sorts) }
ns.PLAN_NEEDS = {]=] }
for _, k in ipairs(order) do
  local a, t = k:match("^(.-)|(.*)$")
  table.sort(sigs[k])
  out[#out + 1] = string.format("  { %s, { %s },\n    %s },", quote(a), t:gsub(" ", ", "), quote(table.concat(sigs[k], " ")))
end
out[#out + 1] = "}\n-- [métier] = { [plafond du rang] = { { camp, nom anglais, nom français, carte, x, y }, … } }\nns.PLAN_RANKS = {"
for _, line in ipairs({ 129, 185, 356 }) do
  out[#out + 1] = "  [" .. line .. "] = {"
  for _, r in ipairs(RANKS) do
    if r[1] == line then
      local who = {}
      local ids = {}
      if r.item then ids = D.items[r.item][D.IK.vendors] else for _, q in ipairs(r.quest) do for _, n in ipairs(D.quests[q][D.QK.startedBy][1]) do ids[#ids + 1] = n end end end
      for _, n in ipairs(ids) do
        local p = assert(D.npcs[n], n)
        local zone, spot = next(p[D.NK.spawns])
        local f = D.fr[n]; f = type(f) == "table" and f[1] or f or p[D.NK.name]
        who[#who + 1] = string.format("{ %s, %s, %s, %d, %.1f, %.1f }", quote(p[D.NK.friendlyToFaction]), quote(p[D.NK.name]), quote(f), assert(D.map[zone], zone), spot[1][1], spot[1][2])
      end
      out[#out + 1] = string.format("    [%d] = { %s },", r[2], table.concat(who, ", "))
    end
  end
  out[#out + 1] = "  },"
end
out[#out + 1] = "}\n"
do
  -- Bêtes à dépecer : groupes de créatures voisines ; niveaux, noms et endroit le plus fourni lus dans la base.
  -- Choix des endroits : wow-professions.com/forever (guide du dépeçage), lu le 11/12/2026
  local SPOTS = { { "H", 1411, "Mottled Boar" }, { "A", 1429, "Timber Wolf", "Young Wolf" }, { "H", 1411, "Dire Mottled Boar" }, { "A", 1429, "Prowler", "Gray Forest Wolf" },
    { "H", 1413, "Sunscale Screecher" }, { "A", 1436, "Goretusk" }, { "H", 1413, "Sunscale Scytheclaw" }, { "A", 1433, "Great Goretusk" },
    { "AH", 1437, "Mottled Raptor", "Mottled Screecher", "Mottled Scytheclaw", "Mottled Razormaw" }, { "AH", 1441, "Highperch Wyvern" }, { "AH", 1424, "Cave Yeti", "Ferocious Yeti" },
    { "AH", 1416, "Giant Yeti", "Mountain Yeti" }, { "AH", 1444, "Feral Scar Yeti", "Frayfeather Hippogryph", "Enraged Feral Scar", "Frayfeather Stagwing" },
    { "AH", 1449, "Ravasaur", "Venomhide Ravasaur", "Ravasaur Hunter", "Ravasaur Runner" }, { "AH", 1449, "Elder Diemetradon", "Stegodon", "Diemetradon" } }
  local byName = {}
  for id, p in pairs(D.npcs) do byName[p[D.NK.name]] = byName[p[D.NK.name]] or {}; table.insert(byName[p[D.NK.name]], id) end
  out[#out + 1] = "-- Bêtes à dépecer : { camp, niveau bas, niveau haut, carte, x, y, noms anglais, noms français }\nns.PLAN_SKIN = {"
  for _, s in ipairs(SPOTS) do
    local lo, hi, pts, en, fr = 99, 0, {}, {}, {}
    for i = 3, #s do
      local got
      for _, id in ipairs(byName[s[i]] or {}) do
        local p = D.npcs[id]
        for zone, l in pairs(p[D.NK.spawns] or {}) do
          if D.map[zone] == s[2] then
            got = id
            for _, c in ipairs(l) do pts[#pts + 1] = c end
          end
        end
        if got == id then lo, hi = math.min(lo, p[D.NK.minLevel]), math.max(hi, p[D.NK.maxLevel]) end
      end
      assert(got, s[i] .. " absent de " .. s[2])
      local f = D.fr[got]; f = type(f) == "table" and f[1] or f or s[i]
      if #en < 2 then en[#en + 1] = s[i]; fr[#fr + 1] = f end
    end
    -- L'endroit le plus fourni : le point qui a le plus de voisins
    local best, most = pts[1], -1
    for _, a in ipairs(pts) do
      local n = 0
      for _, b in ipairs(pts) do if (a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 < 25 then n = n + 1 end end
      if n > most then best, most = a, n end
    end
    out[#out + 1] = string.format("  { %s, %d, %d, %d, %.1f, %.1f, %s, %s },", quote(s[1]), lo, hi, s[2], best[1], best[2], quote(table.concat(en, ", ")), quote(table.concat(fr, ", ")))
  end
  out[#out + 1] = "}\n"
end
local h = assert(io.open(OUT, "wb")); h:write(table.concat(out, "\n")); h:close()
print(OUT, #order .. " groupes")
