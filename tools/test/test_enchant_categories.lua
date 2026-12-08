-- Guilde › Métiers : les recettes d'enchantement rangées par emplacement enchanté (arme, arme à deux mains,
-- bouclier, main gauche, poignets, mains, pieds, dos, torse…) et non toutes dans « Autres ».
--  - d'après les enchantements des fichiers du jeu (type d'emplacement, type d'arme) quand le sort y est ;
--  - sinon d'après le nom de la recette, en français (« Ench. de bottes », « Enchantement d'arme 2M ») ou en anglais.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Noms des sorts tels que le client français les donne (capture en jeu du 08/12/2026)
local NAMES = {
  [900001] = "Ench. d'arme 2M (Esprit majeur)", [900002] = "Ench. de bracelets (Endurance excellente)",
  [900003] = "Enchantement de brassards (Puissance des sorts supérieure)", [900004] = "Enchantement de gants (Force excellente)",
  [900005] = "Enchantement d’arme 2M (Explosion de sort)", [900006] = "Enchantement d’objet en main gauche (Sagesse)",
  [900007] = "Ench. de bottes (Agilité supérieure)", [900008] = "Ench. de cape (Agilité mineure)",
  [900009] = "Ench. de plastron (Santé inférieure)", [900010] = "Ench. de bouclier (Endurance mineure)",
  [900011] = "Ench. d'arme (Frappe inférieure)",
}
C_Spell = { GetSpellName = function(id) return NAMES[id] end, GetSpellTexture = function() return nil end }

ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local cat = ns._RecipeCategory
check("fonction de classement présente", type(cat) == "function")

-- 1) Noms français du jeu
local want = { [900001] = "Arme à deux mains", [900002] = "Poignets", [900003] = "Poignets", [900004] = "Mains",
  [900005] = "Arme à deux mains", [900006] = "Main gauche", [900007] = "Pieds", [900008] = "Dos", [900009] = "Torse",
  [900010] = "Bouclier", [900011] = "Arme" }
for id, w in pairs(want) do
  local got = cat("s", id, NAMES[id])
  check(NAMES[id] .. " → " .. w .. " (" .. tostring(got) .. ")", got == w)
end
-- 2) Noms anglais
check("Enchant Boots - Minor Agility → Pieds", cat("s", 1, "Enchant Boots - Minor Agility") == "Pieds")
check("Enchant 2H Weapon - Major Spirit → Arme à deux mains", cat("s", 1, "Enchant 2H Weapon - Major Spirit") == "Arme à deux mains")
check("Enchant Off-Hand - Wisdom → Main gauche", cat("s", 1, "Enchant Off-Hand - Wisdom") == "Main gauche")
-- 3) Données des enchantements du jeu (nom du sort inconnu)
check("sort 1219579 (main gauche, Sagesse) → Main gauche", cat("s", 1219579, "#1219579") == "Main gauche")
check("sort 19985 (poignets, Endurance excellente) → Poignets", cat("s", 19985, "#19985") == "Poignets")
-- (dans ces fichiers, le sort 19985 sert aux bracelets et au bouclier : le nom de la recette l'emporte)
check("nom d'abord : « Ench. de bouclier » sur le sort 19985 → Bouclier", cat("s", 19985, "Ench. de bouclier (Endurance supérieure)") == "Bouclier")
-- 4) Autre sort qu'un enchantement : toujours « Autres »
check("sort sans enchantement → Autres", cat("s", 2, "Fonte du cuivre") == "Autres")

-- 5) Liste des recettes d'un enchanteur : des groupes par emplacement, plus de « Autres »
local codes = {}
for id in pairs(NAMES) do codes[#codes + 1] = "s" .. id end
local rows = ns._RecipeRows(table.concat(codes, ","), "Enchantement", "")
local heads, autres = {}, false
for _, r in ipairs(rows) do if r.header then heads[r.header] = true; if r.header == "Autres" then autres = true end end end
check("groupes : Arme à deux mains, Poignets, Mains, Main gauche, Pieds, Dos, Torse, Bouclier, Arme ; pas d'« Autres »",
  heads["Arme à deux mains"] and heads["Poignets"] and heads["Mains"] and heads["Main gauche"] and heads["Pieds"] and heads["Dos"]
  and heads["Torse"] and heads["Bouclier"] and heads["Arme"] and not autres)

-- 6) Anglais
EVENT_FRAMES, WFO_DB = {}, { lang = "en", langV2 = true }
local en = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
check("anglais : noms des groupes", en.Tr("Arme à deux mains") == "Two-Hand" and en.Tr("Main gauche") == "Off Hand" and en.Tr("Arme") == "Weapon"
  and en.Tr("Poignets") == "Wrist" and en.Tr("Arme à distance") == "Ranged")

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
print("ENCHANTEMENTS PAR EMPLACEMENT OK")
