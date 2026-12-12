-- Objets de campement de chaque métier → FORGEVER/CampementData.lua
--
-- Source : addon OneForAll - Forever (GPL-3.0-or-later), ExtraData.lua (FLT.CAMPING_PROFESSIONS : effet de chaque objet)
-- et Locales/frFR.lua (leur traduction). Les composants et le sort de chaque objet viennent des données de l'addon
-- (RecipesData.lua, RecipeDetailsData.lua) : ils sont lus en jeu, dans ta langue.
--
-- Usage, depuis la racine du dépôt : lua tools/gen_camping.lua <OneForAll>
local OFA = assert(arg[1], "usage : lua tools/gen_camping.lua <OneForAll>")
local FLT = { LOCALES = {} }
assert(loadfile(OFA .. "/ExtraData.lua"))("OneForAll", FLT)
assert(loadfile(OFA .. "/Locales/frFR.lua"))("OneForAll", FLT)
local FR = FLT.LOCALES.frFR()
local LINE = { Alchemy = 171, Blacksmithing = 164, Enchanting = 333, Engineering = 202, Herbalism = 182, Leatherworking = 165,
  Mining = 186, Skinning = 393, Tailoring = 197, Cooking = 185, ["First Aid"] = 129, Fishing = 356 }
-- Feux de camp : la trousse qui les pose (Cuisine)
local KIT = { ["Basic Campfire"] = 279981, ["Journeyman Campfire"] = 279961, ["Expert Campfire"] = 279974 }

-- Sort qui fabrique chaque objet (RecipesData.lua : « sort|compétence|objet|… »)
local f = assert(io.open("FORGEVER/RecipesData.lua", "rb"))
local recipes = f:read("*a"); f:close()
local spellOf = {}
for spell, item in recipes:gmatch('"(%d+)|%d+|(%d+)|') do spellOf[tonumber(item)] = spellOf[tonumber(item)] or tonumber(spell) end

local out, n, miss = {}, 0, {}
for _, p in ipairs(FLT.CAMPING_PROFESSIONS) do
  local line = assert(LINE[p.profession], "métier inconnu : " .. p.profession)
  local rows = {}
  for _, o in ipairs(p.items) do
    local item = o.id or KIT[o.name]
    assert(item, "objet sans numéro : " .. o.name)
    local fr = FR[o.effect]
    if not fr then miss[#miss + 1] = o.effect; fr = "" end
    -- objet|objet de l'Alliance|compétence|sort|effet français|effet anglais
    rows[#rows + 1] = string.format("    %q,", table.concat({ item, o.idA or "", o.skill or 0, spellOf[item] or "", fr, o.effect }, "|"))
    n = n + 1
  end
  out[#out + 1] = string.format("  [%d] = {\n%s\n  },", line, table.concat(rows, "\n"))
end
for _, m in ipairs(miss) do print("sans traduction : " .. m) end

local w = assert(io.open("FORGEVER/CampementData.lua", "wb"))
w:write([[
local ADDON, ns = ...

-- Fichier généré par tools/gen_camping.lua : ne pas modifier à la main.
-- Objets de campement de chaque métier et leur effet, d'après l'addon OneForAll - Forever (GPL-3.0-or-later), textes
-- français compris. Composants et noms : lus en jeu.

-- Métier → { « objet|objet de l'Alliance|compétence|sort|effet français|effet anglais » }, dans l'ordre des rangs
ns.CAMPING = {
]] .. table.concat(out, "\n") .. "\n}\n")
w:close()
print(n .. " objets de campement")
