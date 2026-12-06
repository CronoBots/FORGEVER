-- Génère WowForeverOptimizer/RecipesData.lua depuis les recettes de What's Training? (version Forever, licence MIT).
-- Usage : python3 tools/test/runlua.py tools/gen_recipes.lua   (fichiers sources dans tools/wt/)
local files = { "Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering", "FirstAid", "Fishing", "Herbalism",
  "Leatherworking", "Mining", "Skinning", "Tailoring" }
local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
for _, f in ipairs(files) do assert(loadfile("tools/wt/" .. f .. ".lua"))(nil, ns) end
-- Noms français des factions (fichier de localisation de What's Training?)
local loc = {}
local env = setmetatable({}, { __index = _G })
local chunk = assert(loadfile("tools/wt/LocalizationFallbacks.lua", "t", env))
local okL, res = pcall(chunk, nil, { })
local src = io.open("tools/wt/LocalizationFallbacks.lua"):read("a")
local fr = src:match("frFR%s*=%s*(%b{})")
for id, name in (fr or ""):gmatch("FACTION_(%d+)%s*=%s*\"(.-)\"") do loc[tonumber(id)] = name end
local SRC = { trainer = "t", vendor = "v", quest = "q", drop = "d", reputation = "r", world = "w", fishing = "f", container = "c" }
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
local ids = {}
for id in pairs(ns.Recipes) do ids[#ids + 1] = id end
table.sort(ids)
local n = 0
for _, skill in ipairs(ids) do
  out[#out + 1] = "  [" .. skill .. "] = {"
  for _, r in ipairs(ns.Recipes[skill]) do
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
      clean(r.rank), r.bound and 1 or "", (r.side == "Alliance" and "A") or (r.side == "Horde" and "H") or "",
      table.concat(rep, ","), r.merchantFavor or "", table.concat(vend, ","), table.concat(qs, ","), r.autoLearned and 1 or "" }
    for i = 1, #f do f[i] = tostring(f[i]) end
    out[#out + 1] = '    "' .. table.concat(f, "|") .. '",'
    n = n + 1
  end
  out[#out + 1] = "  },"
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
local fh = io.open("WowForeverOptimizer/RecipesData.lua", "w")
fh:write(table.concat(out, "\n"))
fh:close()
print(n .. " recettes, " .. #ids .. " métiers, " .. #fids .. " factions")
