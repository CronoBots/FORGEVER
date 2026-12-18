-- Donneurs des quêtes qui apprennent une recette de métier -> FORGEVER/RecipeQuestGiversData.lua
-- Données : addon What's Training? (WhatsTraining_RecipeSources/Camelot, version Forever), licence MIT, Copyright (c) 2019.
-- Aussi : quêtes à finir avant une quête de recette (Index.lua de WhatsTraining/Crafting/RecipeSources, 12.1.0) et
-- marchands qui ne vendent une recette qu'après une quête (vendorOffers).
-- Usage : lua tools/gen_recipe_quest_givers.lua <dossier WhatsTraining_RecipeSources/Camelot> <Index.lua de WhatsTraining>
local src = assert(arg[1], "dossier WhatsTraining_RecipeSources/Camelot")
local index = assert(arg[2], "Index.lua de WhatsTraining/Crafting/RecipeSources")
GetLocale = function() return "enUS" end
local env = setmetatable({}, { __index = _G })
local function load(name) assert(loadfile(src .. "/" .. name, "t", env))("WhatsTraining_RecipeSources", {}) end
load("Data.lua")
local D = env.WhatsTraining_RecipeSourcesData
for _, p in ipairs({ "Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering", "FirstAid", "Fishing", "Herbalism",
  "Leatherworking", "Mining", "Skinning", "Tailoring" }) do load(p .. ".lua") end
local S = D.sources
local out, n = {}, 0
local function place(s)
  for _, p in ipairs(s.places or {}) do
    if p.map and p.pins and p.pins[1] then return p.map, p.pins[1], p.pins[2] end
    if p.map and p.areaWaypoints and p.areaWaypoints[1] then return p.map, p.areaWaypoints[1] * 100, p.areaWaypoints[2] * 100 end
  end
end
local seen = {}
for _, rec in pairs(D.recipes) do
  for _, q in ipairs(rec.quests or {}) do
    for _, alt in ipairs(q.alternatives or {}) do
      if alt.id and not seen[alt.id] then
        for _, i in ipairs(alt.starts or {}) do
          local s = S[i]
          local map, x, y
          if s then map, x, y = place(s) end
          if map and (s.kind == "npc" or s.kind == "object") then
            seen[alt.id] = true
            out[#out + 1] = { alt.id, string.format("%s|%d|%s|%d|%.1f|%.1f", s.kind == "npc" and "n" or "o", s.id, ((s.name or ""):gsub("|", "/")), map, x, y) }
            n = n + 1
            break
          end
        end
      end
    end
  end
end
table.sort(out, function(a, b) return a[1] < b[1] end)
local f = assert(io.open("FORGEVER/RecipeQuestGiversData.lua", "wb"))
f:write("local ADDON, ns = ...\n\n")
f:write("-- Qui donne les quêtes qui apprennent une recette de métier : « n (PNJ) ou o (objet)|numéro|nom anglais|carte|x|y ».\n")
f:write("-- Source : addon « What's Training? » (WhatsTraining_RecipeSources/Camelot), licence MIT, Copyright (c) 2019.\n")
f:write("-- Généré par tools/gen_recipe_quest_givers.lua. Ne pas modifier à la main.\n")
f:write("ns.RECIPE_QUEST_GIVERS = {\n")
for _, r in ipairs(out) do f:write(string.format("  [%d] = %q,\n", r[1], r[2])) end
f:write("}\n")
-- Quêtes préalables : « a:id,id » (toutes), « o:id,id » (l'une d'elles), « s:sort » (spécialisation), séparés par « ; »
local wt = { RecipeSources = {} }
assert(loadfile(index, "t", env))("WhatsTraining", wt)
local RS = wt.RecipeSources
local qids = {}
for id in pairs(RS.questRequirements or {}) do qids[#qids + 1] = id end
table.sort(qids)
f:write("\n-- Quêtes à finir avant une quête de recette : a = toutes, o = l'une d'elles, s = spécialisation (sort)\n")
f:write("ns.RECIPE_QUEST_REQ = {\n")
for _, id in ipairs(qids) do
  local r, parts = RS.questRequirements[id], {}
  if r.all then parts[#parts + 1] = "a:" .. table.concat(r.all, ",") end
  if r.any then parts[#parts + 1] = "o:" .. table.concat(r.any, ",") end
  if r.spec then parts[#parts + 1] = "s:" .. r.spec end
  f:write(string.format("  [%d] = %q,\n", id, table.concat(parts, ";")))
end
f:write("}\n")
local names = {}
for id in pairs(RS.prerequisiteNames or {}) do names[#names + 1] = id end
table.sort(names)
f:write("-- Leur nom anglais, quand le jeu ne le donne pas encore\n")
f:write("ns.RECIPE_QUEST_REQ_NAMES = {\n")
for _, id in ipairs(names) do f:write(string.format("  [%d] = %q,\n", id, RS.prerequisiteNames[id])) end
f:write("}\n")
local vq = {}
for spell, rec in pairs(D.recipes) do
  for _, o in ipairs(rec.vendorOffers or {}) do if o.requiredQuest then vq[#vq + 1] = { spell, o.requiredQuest } end end
end
table.sort(vq, function(a, b) return a[1] < b[1] end)
f:write("-- Recette vendue seulement après une quête : sort = quête\n")
f:write("ns.RECIPE_VENDOR_QUEST = {\n")
for _, x in ipairs(vq) do f:write(string.format("  [%d] = %d,\n", x[1], x[2])) end
f:write("}\n")
f:close()
print(#qids .. " quêtes préalables, " .. #vq .. " recettes de marchand après une quête")
print("RecipeQuestGiversData.lua : " .. n .. " quêtes")
