-- Où trouver chaque recette : créatures et boss qui la donnent, vendeurs, contenants → FORGEVER/RecipeSourcesData.lua
--
-- Sources :
--   * addon OneForAll - Forever (GPL-3.0-or-later), Data/Professions/*.lua : créatures, vendeurs et leur position
--     (données QuestieDB et Wowhead Forever), BossDrops.lua : recettes données par les boss (fiches de Wowhead Forever) ;
--     Locales/Names_frFR.lua : noms français des contenants et de quelques lieux ;
--   * QuestieDB (GPL-3) : zone de chaque PNJ (data/Forever/foreverNpcDB.lua), noms français (l10n/Forever) ;
--   * table AreaTable du client Forever (wago.tools, produit « wowf ») : numéro des lieux, que le jeu traduit lui-même ;
--   * FORGEVER/ItemsData.lua : instance des boss que QuestieDB ne place pas ;
--   * infobulles publiques de Wowhead Forever (nether.wowhead.com, « Dropped by »), lues le 10 décembre 2026 : qui donne
--     les recettes que les deux autres ne placent pas (table SEEN, à la main).
--
-- Usage, depuis la racine du dépôt : lua tools/gen_recipe_sources.lua <OneForAll> <QuestieDB> <AreaTable en.csv>
local OFA, QDB, AREAS = arg[1], arg[2], arg[3]
assert(OFA and QDB and AREAS, "usage : lua tools/gen_recipe_sources.lua <OneForAll> <QuestieDB> <AreaTable en.csv>")
local MAX_LISTED = 6 -- créatures citées par recette (le nombre total est gardé)
local MAX_BOSS = 4

-- Recettes que ces données ne placent pas, vérifiées une par une.
-- Créature constatée (numéro : PNJ connu ; sinon nom anglais et lieu) : infobulle de la recette sur Wowhead Forever
local SEEN = {
  [7776] = 3715, [3969] = 677, [9070] = 423, [24940] = 441, [9072] = 2103, [23399] = 3919, [4096] = 1036, [3778] = 6427,
  [22711] = 2318, [19050] = 5259, [19062] = 2644, [19084] = 6498, [3862] = 4844, [12081] = 4506, [18405] = 7458, [15906] = 4323,
  -- Plans du campement (Forever)
  [1262975] = "b260326", [1263071] = "b9156", [1262980] = "b260325", [1263070] = "b11489", [1262985] = "b3671",
  [1262990] = "b6243", [1262998] = "b5710",
}
local FROM = {
  -- Maîtres et quêtes qui apprennent le sort sans livre (QuestieDB : quêtes réservées au métier ; ProfessionFees.lua de
  -- OneForAll : premiers soins au-delà de 225)
  [10841] = "t|12920:H,12939:A", [18629] = "t|12920:H,12939:A", [18630] = "t|12920:H,12939:A",
  [23486] = "t|14742", [23489] = "t|14743",
  -- Potions décolorées (Forever) : seuls l'Enfant bizarre (Alliance) et l'apothicaire Renferrel (Horde) les apprennent,
  -- après leurs quêtes ; aucun maître d'alchimie ordinaire (ProfessionFees.lua de OneForAll, groupe « special »)
  [1244645] = "t|249713:A,1937:H", [1244646] = "t|249713:A,1937:H", [1244647] = "t|249713:A,1937:H",
  [1244648] = "t|249713:A,1937:H", [1231583] = "t|249713:A,1937:H",
  [11452] = "q|2203:H,2501:A", [14891] = "q|4083", [22813] = "q|5518", [22815] = "q|5518", [19093] = "q|7493:H,7497:A",
  -- Recettes épiques ajoutées par Forever : butin rare du monde
  [1306520] = "n|Blackmaw Shaman|16554", [1306529] = "n|Blackmaw Totemic|16554", [1306528] = "n|Doomed Naturalist|",
  [1306530] = "n|Frost Elemental|", [1306534] = "n|Frost Elemental|", [1306539] = "n|Frost Elemental|",
  [1306541] = "n|Frost Elemental|", [1306531] = "n|Rotting Keeper|", [1306536] = "n|Deepscar Brute|", [1306544] = "n|Deepscar Brute|",
  [7153] = "w", [1262982] = "w",
  -- (créatures de raids fermés seules citées, mais WoWSims Forever range l'arme dans le contenu déjà ouvert)
  [27830] = "w", [27832] = "w",
}
-- (même série, même genre de butin ; plusieurs créatures la donnent : Wowhead n'en nomme aucune dans l'infobulle)
for s = 1306520, 1306547 do FROM[s] = FROM[s] or "w" end
-- Recettes liées à un raid sans que leur source le dise : Gurubashi et chimaerok (la suite demande Zul'Gurub, l'Aile noire),
-- élémentium (Aile noire), vignefer (Ahn'Qiraj, comme la ronceraie et l'habit sylvestre)
local NEEDS = { [24266] = 1977, [25659] = 2677, [22967] = 2677, [28461] = 3428, [28462] = 3428, [28463] = 3428 }
-- Raids sans date d'ouverture (Instances.lua) : leurs créatures ne sont citées que si la recette n'a pas d'autre source
local SHUT = { [1977] = true, [2677] = true, [2717] = true, [3428] = true, [3429] = true, [3456] = true }
-- Maîtres de ces recettes que QuestieDB ne place pas : nom anglais, zone, carte, x, y (ProfessionTrainers.lua de OneForAll)
local TEACHERS = { [249713] = { "Odd Child", "Westfall", 1436, 42.8, 72.8 },
  [1937] = { "Apothecary Renferrel", "Silverpine Forest", 1421, 42.8, 40.9 } }
local ZONE_FIX = { [11352] = 1977 } -- berserker gurubashi : QuestieDB le place en Alterac

local unpack = unpack or table.unpack
local function run(path, ...)
  local f = assert(loadfile(path))
  return f(...)
end
local function read(path)
  local f = assert(io.open(path, "rb"))
  local s = f:read("*a"); f:close()
  return s
end

-- Recettes de l'addon : seules celles-ci sont gardées
local ns = {}
run("FORGEVER/RecipesData.lua", "FORGEVER", ns)
local ours = {} -- [sort] = { livre, sources, vendeurs }
for _, rows in pairs(ns.RECIPES) do
  for _, raw in ipairs(rows) do
    local f = {}
    for x in (raw .. "|"):gmatch("([^|]*)|") do f[#f + 1] = x end
    if f[8] == "" then ours[tonumber(f[1])] = { book = tonumber(f[4]), src = f[5], vendors = f[13] or "", auto = f[15] == "1" } end
  end
end

-- OneForAll
local FLT = {}
for _, f in ipairs({ "Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering", "FirstAid", "Leatherworking", "Tailoring", "BossDrops" }) do
  run(OFA .. "/Data/Professions/" .. f .. ".lua", "OneForAll", FLT)
end
local FR = {}
for k, v in read(OFA .. "/Locales/Names_frFR.lua"):gmatch('%["([^"\n]*)"%]%s*=%s*"([^"\n]*)"') do FR[k] = v end

-- QuestieDB : zone et nom de chaque PNJ
local npcSrc = read(QDB .. "/data/Forever/foreverNpcDB.lua")
local npcData = assert(load(npcSrc:match("QuestieDB%.npcData = %[%[(.-)%]%]")))()
local npcFR = {}
for id, n in read(QDB .. "/l10n/Forever/lookupNpcs/frFR.lua"):gmatch('\n%[(%d+)%] = {"(.-)"') do npcFR[tonumber(id)] = (n:gsub("\\", "")) end

-- Lieux : nom anglais → numéro (le plus petit quand plusieurs portent le même nom : la zone, pas ses lieux-dits).
-- Les ailes des donjons portent dans l'addon le numéro de leur instance ou le leur (Instances.lua).
local AREA = {}
for id, name in read(AREAS):gmatch('\n(%d+),[^,\n]*,"?([^",\n]+)"?,') do
  id = tonumber(id)
  if not AREA[name] or id < AREA[name] then AREA[name] = id end
end
for name, id in pairs({ ["The Temple of Atal'Hakkar"] = 1477, ["Stratholme: Living"] = 2017, ["Stratholme: Undead"] = 2017,
  ["Dire Maul: North"] = 2557, ["Dire Maul: East"] = 2557, ["Dire Maul: West"] = 2557, ["Scarlet Monastery: Library"] = 796,
  ["Scarlet Monastery: Armory"] = 796, ["Scarlet Monastery: Cathedral"] = 796, ["Scarlet Monastery: Graveyard"] = 796,
  ["Zul'Gurub"] = 1977, ["Blackwing Lair"] = 2677, ["Molten Core"] = 2717, ["Ahn'Qiraj"] = 3428, ["Ruins of Ahn'Qiraj"] = 3429,
  ["Naxxramas"] = 3456, ["Shaper's Terrace"] = 16667, ["Lower Blackrock Spire"] = 1583, ["Upper Blackrock Spire"] = 1583 }) do AREA[name] = id end
-- Instance des boss d'après les objets de l'addon (« d:instance:PNJ:… »)
local bossZone = {}
for z, n in read("FORGEVER/ItemsData.lua"):gmatch("|d:(%d+):(%d+):") do bossZone[tonumber(n)] = z end

-- PNJ cités : { fr, en, zone, carte, x, y }
local npcs = {}
local function cite(id, name, zone, map, x, y)
  if id == 0 then return false end
  local n = npcs[id]
  if not n then n = {}; npcs[id] = n end
  local q = npcData[id]
  n.en = n.en or name or (q and q[1])
  -- (« ? » : nom français absent de ces données, demandé au jeu par l'addon)
  n.fr = n.fr or npcFR[id] or FR[name or ""]
  if not n.area then
    local area = ZONE_FIX[id] or q and tonumber(q[9]) or 0
    if area > 0 then n.area = tostring(area)
    elseif zone and AREA[zone] then n.area = tostring(AREA[zone])
    elseif bossZone[id] then n.area = bossZone[id]
    elseif zone and not zone:find("^Zone %d") then print("lieu sans numéro : " .. zone) end
  end
  if map and x and not n.map then n.map, n.x, n.y = map, x, y end
  return n.en ~= nil
end

local bossOf = {} -- [recette (objet)] = { npc, … }
for npc, list in pairs(FLT.RECIPE_BOSS_DROPS) do
  for _, id in ipairs(list) do bossOf[id] = bossOf[id] or {}; table.insert(bossOf[id], { npc, #list }) end
end
-- Le boss qui a le moins de recettes d'abord : on a plus de chances d'y trouver celle-ci
for _, l in pairs(bossOf) do table.sort(l, function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return a[1] < b[1] end) end

local drops, from, none = {}, {}, {}
local seen = {}
for _, list in pairs(FLT.PROFESSION_RECIPES) do
  for _, r in ipairs(list) do
    local o = ours[r.s]
    if o and not seen[r.s] then
      seen[r.s] = true
      local src = r.src or {}
      -- Vendeurs : nom et position
      for _, v in ipairs(src.v or {}) do cite(v[1], v[2], v[3], v[4], v[5], v[6]) end
      -- Créatures : les boss d'abord
      -- (celles des raids fermés à part : citées seulement quand il n'y a qu'elles)
      local t, got, n, away, nAway = {}, {}, 0, {}, 0
      local function shut(id) return npcs[id] and SHUT[tonumber(npcs[id].area)] end
      for _, b in ipairs(bossOf[o.book or r.ri or 0] or {}) do
        if cite(b[1]) and shut(b[1]) then
          nAway = nAway + 1; got[b[1]] = true
          if #away < MAX_BOSS then away[#away + 1] = "b" .. b[1] end
        else
          n = n + 1
          if #t < MAX_BOSS and cite(b[1]) then t[#t + 1] = "b" .. b[1]; got[b[1]] = true end
        end
      end
      for _, d in ipairs(src.d or {}) do
        if d[1] == 0 then
          -- (sans nom : les monstres ordinaires de ce lieu)
          local z = AREA[d[3] or ""]
          if z and not SHUT[z] and #t < MAX_LISTED then n = n + 1; t[#t + 1] = "z" .. z end
        elseif not got[d[1]] and cite(d[1], d[2], d[3], d[4], d[5], d[6]) and shut(d[1]) then
          nAway = nAway + 1; got[d[1]] = true
          if #away < MAX_LISTED then away[#away + 1] = tostring(d[1]) end
        elseif not got[d[1]] then
          n = n + 1
          if #t < MAX_LISTED and cite(d[1], d[2], d[3], d[4], d[5], d[6]) then t[#t + 1] = tostring(d[1]); got[d[1]] = true end
        end
      end
      local seenBy = SEEN[r.s]
      if #t == 0 and seenBy then
        local id = tostring(seenBy):match("%d+")
        assert(cite(tonumber(id), tostring(seenBy):find("^b") and ({ [260325] = "Shadetooth", [260326] = "Relic Guardian" })[tonumber(id)] or nil), id)
        t[1], n = tostring(seenBy), 1
      end
      if #t > 0 then drops[r.s] = math.max(n, (src.dn or 0) - nAway) .. "|" .. table.concat(t, ",")
      elseif #away > 0 and not FROM[r.s] then drops[r.s] = math.max(nAway, src.dn or 0) .. "|" .. table.concat(away, ",") end
      if src.ci then from[r.s] = "c|" .. (FR[src.ci] or src.ci) .. "|" .. src.ci
      elseif src.o then
        local z = src.o[1][3]
        from[r.s] = "o|" .. assert(AREA[z], z)
      elseif src.mk then from[r.s] = "m|" .. src.mk[2]
      elseif r.start and o.src == "" and not o.auto then from[r.s] = "s" end
    end
  end
end
-- Métiers de récolte : absents de OneForAll
for s, b in pairs(SEEN) do
  local id = tonumber(tostring(b):match("%d+"))
  if ours[s] and not drops[s] and cite(id, ({ [260325] = "Shadetooth", [260326] = "Relic Guardian" })[id]) then drops[s] = "1|" .. b end
end
for s, f in pairs(FROM) do
  if ours[s] and not from[s] then
    from[s] = f
    if f:find("^t") then for id in f:gmatch("%d+") do assert(cite(tonumber(id), unpack(TEACHERS[tonumber(id)] or {})), id) end end
  end
end
-- Vendeurs des recettes de l'addon que OneForAll ne cite pas
for s, o in pairs(ours) do
  for v in o.vendors:gmatch("[^,]+") do local id = tonumber(v:match("^%d+")); if id then cite(id) end end
  if o.src == "" and not o.auto and not drops[s] and not from[s] then none[#none + 1] = s end
end

local out = { "local ADDON, ns = ...", "",
  "-- Où trouver chaque recette. Données de l'addon OneForAll - Forever (GPL-3.0-or-later ; créatures, boss, vendeurs et",
  "-- contenants, d'après QuestieDB et Wowhead Forever), noms français et zones des PNJ de QuestieDB (GPL-3).",
  "-- Généré par tools/gen_recipe_sources.lua. Ne pas modifier à la main.", "",
  "-- PNJ : « nom français (vide : le même ; ? : inconnu)|nom anglais|zone (numéro du jeu)|carte|x|y »", "ns.RECIPE_NPCS = {" }
local function sorted(t) local k = {}; for x in pairs(t) do k[#k + 1] = x end table.sort(k); return k end
local function q(s) return (tostring(s):gsub("\\", ""):gsub('"', "'"):gsub("|", "/")) end
local count = 0
for _, id in ipairs(sorted(npcs)) do
  local n = npcs[id]
  if n.en then
    count = count + 1
    local pos = n.map and string.format("|%d|%g|%g", n.map, n.x, n.y) or ""
    out[#out + 1] = string.format('  [%d] = "%s|%s|%s%s",', id, not n.fr and "?" or n.fr == n.en and "" or q(n.fr), q(n.en), q(n.area or ""), pos)
  end
end
out[#out + 1] = "}"
out[#out + 1] = "-- Créatures qui la donnent : « nombre connu|PNJ,PNJ… » (b devant un boss, z devant une zone : ses monstres)"
out[#out + 1] = "ns.RECIPE_DROPS = {"
local nd, nf = 0, 0
for _, s in ipairs(sorted(drops)) do nd = nd + 1; out[#out + 1] = string.format('  [%d] = "%s",', s, drops[s]) end
out[#out + 1] = "}"
out[#out + 1] = "-- Autres : c = dans un contenant, o = à ramasser (lieu), m = se fabrique (sort), s = connue avec le métier, t = maître,"
out[#out + 1] = "-- q = quête (camp), n = créature sans numéro (nom, lieu), w = butin rare du monde"
out[#out + 1] = "ns.RECIPE_FROM = {"
for _, s in ipairs(sorted(from)) do nf = nf + 1; out[#out + 1] = string.format('  [%d] = "%s",', s, (from[s]:gsub('"', "'"))) end
out[#out + 1] = "}"
out[#out + 1] = "-- Recettes liées à une instance sans que leur source le dise"
out[#out + 1] = "ns.RECIPE_NEEDS = {"
for _, s in ipairs(sorted(NEEDS)) do out[#out + 1] = string.format("  [%d] = %d,", s, NEEDS[s]) end
out[#out + 1] = "}"
local f = assert(io.open("FORGEVER/RecipeSourcesData.lua", "wb"))
f:write(table.concat(out, "\n"), "\n"); f:close()
table.sort(none)
print(count .. " PNJ, " .. nd .. " recettes en butin, " .. nf .. " autres ; sans source connue : " .. #none)
print(table.concat(none, " "))
