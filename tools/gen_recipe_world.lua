-- Génère FORGEVER/RecipeWorldData.lua : niveau des monstres qui laissent tomber une recette « dans le monde ».
-- Source : What's Training? v12 (github.com/fusionpit/WhatsTraining, licence MIT), dossier WhatsTraining_RecipeSources/Camelot.
-- Usage : python tools/test/runlua.py tools/gen_recipe_world.lua   (dossier du dépôt dans la variable WT_DIR)
local W = assert(os.getenv("WT_DIR"), "WT_DIR : dossier du dépôt What's Training?") .. "/WhatsTraining_RecipeSources/Camelot/"
GetLocale = function() return "enUS" end
for _, p in ipairs({ "Data", "Alchemy", "Blacksmithing", "Cooking", "Enchanting", "Engineering", "FirstAid", "Fishing", "Herbalism",
  "Leatherworking", "Mining", "Skinning", "Tailoring" }) do dofile(W .. p .. ".lua") end
local rows, n = {}, 0
for spell, u in pairs(WhatsTraining_RecipeSourcesData.recipes) do
  local t = {}
  for _, d in ipairs(u.drops or {}) do
    if d.levels and (d.category == "world" or d.category == "zone") then
      t[#t + 1] = (d.area and (d.area .. ":") or "") .. d.levels[1] .. "-" .. (d.levels[2] or d.levels[1])
    end
  end
  if #t > 0 then table.sort(t); rows[#rows + 1] = { spell, table.concat(t, ",") }; n = n + 1 end
end
table.sort(rows, function(a, b) return a[1] < b[1] end)
-- Regroupées par niveaux : « 45-60 = sort sort… »
local by, keys = {}, {}
for _, r in ipairs(rows) do
  if not by[r[2]] then by[r[2]] = {}; keys[#keys + 1] = r[2] end
  table.insert(by[r[2]], r[1])
end
table.sort(keys, function(a, b)
  local x, y = tonumber(a:match("(%d+)%-")), tonumber(b:match("(%d+)%-"))
  if x ~= y then return x < y end
  return a < b
end)
local out = {
  "local _, ns = ...", "",
  "-- Recettes qui tombent « dans le monde » : niveau des monstres à chasser, et zone quand il n'y en a qu'une.",
  "-- Source : What's Training? v12 (données Forever, licence MIT). Généré par tools/gen_recipe_world.lua. Ne pas modifier à la main.",
  "-- Format : « niveaux = recettes… » ; « zone:niveaux » pour une seule zone", "ns.RECIPE_WORLD = {}",
  "for line in ([[",
}
for _, k in ipairs(keys) do out[#out + 1] = k .. "=" .. table.concat(by[k], " ") end
out[#out + 1] = ']]):gmatch("[^%c]+") do'
out[#out + 1] = '  local levels, list = line:match("^([%d:,%-]+)=(.*)$")'
out[#out + 1] = '  for id in (list or ""):gmatch("%d+") do ns.RECIPE_WORLD[tonumber(id)] = levels end'
out[#out + 1] = "end"
out[#out + 1] = ""
local f = assert(io.open("FORGEVER/RecipeWorldData.lua", "w")); f:write(table.concat(out, "\n")); f:close()
print(n .. " recettes, " .. #keys .. " tranches")
