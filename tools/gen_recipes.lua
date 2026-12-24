-- Génère FORGEVER/RecipesData.lua depuis les recettes de What's Training? (version Forever, licence MIT).
-- Usage : python3 tools/test/runlua.py tools/gen_recipes.lua   (fichiers sources dans tools/wt/)
local files = { "Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering", "FirstAid", "Fishing", "Herbalism",
  "Leatherworking", "Mining", "Skinning", "Tailoring" }
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
for _, f in ipairs(files) do assert(loadfile("tools/wt/" .. f .. ".lua"))(nil, ns) end
-- Depuis la 12.1.0, vendeurs et quêtes des recettes sont dans WhatsTraining_RecipeSources/Camelot (copié dans
-- tools/wt/sources) : relus ici quand la fiche de la recette ne les porte plus
local senv = setmetatable({}, { __index = _G })
GetLocale = GetLocale or function() return "enUS" end
local function loadSrc(name) assert(loadfile("tools/wt/sources/" .. name .. ".lua", "t", senv))("WhatsTraining_RecipeSources", {}) end
loadSrc("Data")
for _, f in ipairs(files) do loadSrc(f) end
local RSD = senv.WhatsTraining_RecipeSourcesData
local function sideOf(list) return list and #list == 1 and list[1] or nil end
for _, rows in pairs(ns.Recipes) do
  for _, r in ipairs(rows) do
    local d = RSD.recipes[r.spell]
    if d and not r.vendors and d.vendors then
      r.vendors = {}
      for _, i in ipairs(d.vendors) do
        local v = RSD.sources[i]
        if v and v.kind == "npc" then
          local areas = {}
          for _, pl in ipairs(v.places or {}) do if pl.area then areas[#areas + 1] = pl.area end end
          r.vendors[#r.vendors + 1] = { npc = v.id, areas = areas, faction = v.side }
        end
      end
    end
    if d and not r.quests and d.quests then
      r.quests = {}
      for _, q in ipairs(d.quests) do
        for _, alt in ipairs(q.alternatives or {}) do
          if alt.id then
            r.quests[#r.quests + 1] = { id = alt.id, area = alt.areas and alt.areas[1], faction = sideOf(alt.sides), level = q.level }
          end
        end
      end
    end
  end
end
-- Noms français des factions (fichier de localisation de What's Training?)
local loc = {}
local env = setmetatable({}, { __index = _G })
local chunk = assert(loadfile("tools/wt/LocalizationFallbacks.lua", "t", env))
local okL, res = pcall(chunk, nil, { })
local src = io.open("tools/wt/LocalizationFallbacks.lua"):read("a")
local fr = src:match("frFR%s*=%s*(%b{})")
for id, name in (fr or ""):gmatch("FACTION_(%d+)%s*=%s*\"(.-)\"") do loc[tonumber(id)] = name end
local SRC = { trainer = "t", vendor = "v", quest = "q", drop = "d", reputation = "r", world = "w", fishing = "f", container = "c",
  pickpocket = "p", crafted = "x", world_object = "w" }
local function clean(s) return (tostring(s or ""):gsub("[|;:,]", " ")) end
local out = {}
out[#out + 1] = "local ADDON, ns = ..."
out[#out + 1] = ""
out[#out + 1] = "-- Recettes des métiers de WoW Forever : niveau de compétence, sources (maître t, vendeur v, quête q, butin d…),"
out[#out + 1] = "-- coût, livre, réputation, faveur de marchand, zones des vendeurs et des quêtes."
out[#out + 1] = "-- Source : addon « What's Training? » (Sveng), données Forever, licence MIT, Copyright (c) 2019."
out[#out + 1] = "-- Généré par tools/gen_recipes.lua. Ne pas modifier à la main."
out[#out + 1] = "-- Champs : sort|compétence|objet créé|livre|sources|coût|niveau|rang|lié|camp|réputation|faveur|vendeurs|quêtes|auto"
out[#out + 1] = "ns.RECIPES = {"
-- Recettes que What's Training 12.1.0 a retirées (Zul'Gurub, Ahn'Qiraj, Naxxramas… pas encore ouverts sur Forever) :
-- gardées depuis la version précédente (tools/wt/RecipesData_avant_12.1.lua) ; le livre les cache tant que leur contenu
-- est fermé et les montre d'elles-mêmes à son ouverture
local kept, nkept = {}, 0
do
  local have = {}
  for _, rows in pairs(ns.Recipes) do for _, r in ipairs(rows) do have[r.spell] = true end end
  local old = io.open("tools/wt/RecipesData_avant_12.1.lua")
  local skill
  for l in (old and old:read("a") or ""):gmatch("[^\n]+") do
    local sk = l:match("^  %[(%d+)%] = {$")
    if sk then skill = tonumber(sk) end
    local row = l:match('^    "(%d+|[^"]*)",$')
    if row and skill and not have[tonumber(row:match("^(%d+)"))] then
      kept[skill] = kept[skill] or {}; table.insert(kept[skill], row); nkept = nkept + 1
    end
    if l:match("^ns%.RECIPE_FACTIONS") then break end
  end
  if old then old:close() end
end
local ids = {}
for id in pairs(ns.Recipes) do ids[#ids + 1] = id end
table.sort(ids)
local n = 0
-- Compétence demandée par le livre sur Forever (tools/gen_niveaux_livres.py, tables du client) : elle remplace celle de
-- la source quand Forever l'a changée (plans de forge : 25 points de moins que dans le jeu d'origine). 24/12/2026.
local BOOKS, bookFixes = {}, 0
do
  local f = loadfile("tools/wt/niveaux_livres.lua")
  if f then BOOKS = f() else print("ATTENTION : tools/wt/niveaux_livres.lua absent, compétences des livres non recoupées") end
end
for _, skill in ipairs(ids) do
  out[#out + 1] = "  [" .. skill .. "] = {"
  for _, r in ipairs(ns.Recipes[skill]) do
    local bk = r.teach and BOOKS[tonumber(r.teach)]
    if bk and bk[1] == tonumber(skill) and bk[2] ~= (r.skill or 0) then r.skill = bk[2]; bookFixes = bookFixes + 1 end
    local srcs = {}
    for _, s in ipairs(r.source or {}) do srcs[#srcs + 1] = SRC[s] or s:sub(1, 1) end
    local rep = {}
    if r.reputation then for i = 1, #r.reputation, 3 do rep[#rep + 1] = r.reputation[i] .. ":" .. r.reputation[i + 1] end end
    local vend = {}
    for _, v in ipairs(r.vendors or {}) do
      local areas = v.areas and table.concat(v.areas, "/") or tostring(v.area or "")
      vend[#vend + 1] = (v.npc or "") .. ":" .. areas .. ":" .. ((v.faction == "Alliance" and "A") or (v.faction == "Horde" and "H") or "")
    end
    local qs = {}
    for _, q in ipairs(r.quests or {}) do
      qs[#qs + 1] = q.id .. ":" .. (q.area or "") .. ":" .. ((q.faction == "Alliance" and "A") or (q.faction == "Horde" and "H") or "") .. ":" .. (q.level or "")
    end
    local f = { r.spell, r.skill or 0, r.creates or "", r.teach or "", table.concat(srcs, ""), r.cost or "", r.level or "",
      clean(r.rank), r.bound and 1 or "", ((r.side or r.faction) == "Alliance" and "A") or ((r.side or r.faction) == "Horde" and "H") or "",
      table.concat(rep, ","), r.merchantFavor or "", table.concat(vend, ","), table.concat(qs, ","), r.autoLearned and 1 or "" }
    for i = 1, #f do f[i] = tostring(f[i]) end
    out[#out + 1] = '    "' .. table.concat(f, "|") .. '",'
    n = n + 1
  end
  for _, row in ipairs(kept[skill] or {}) do out[#out + 1] = '    "' .. row .. '",' end
  out[#out + 1] = "  },"
end
out[#out + 1] = "}"
out[#out + 1] = ""
-- Spécialisation exigée par une recette (sort de la spécialisation), relevée par What's Training (champ spec)
out[#out + 1] = "-- Spécialisation exigée : sort de la recette = sort de la spécialisation"
out[#out + 1] = "ns.RECIPE_SPEC = {"
local nspec = 0
for _, skill in ipairs(ids) do
  for _, r in ipairs(ns.Recipes[skill]) do
    if r.spec then out[#out + 1] = string.format("  [%d] = %d,", r.spell, r.spec); nspec = nspec + 1 end
  end
end
out[#out + 1] = "}"
out[#out + 1] = ""
out[#out + 1] = "-- Noms français des factions des recettes"
out[#out + 1] = "ns.RECIPE_FACTIONS = {"
local fids = {}
for id in pairs(loc) do fids[#fids + 1] = id end
table.sort(fids)
for _, id in ipairs(fids) do out[#out + 1] = string.format("  [%d] = %q,", id, loc[id]) end
out[#out + 1] = "}"
out[#out + 1] = ""
print(bookFixes .. " compétences reprises du livre de Forever")
local fh = io.open("FORGEVER/RecipesData.lua", "w")
fh:write(table.concat(out, "\n"))
fh:close()
print(n .. " recettes (+ " .. nkept .. " gardées), " .. #ids .. " métiers, " .. #fids .. " factions, " .. nspec .. " spécialisations")
