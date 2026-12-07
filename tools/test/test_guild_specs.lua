dofile("tools/test/test_drakotan.lua")
-- Annuaire des recettes de la guilde simulé : la recette 99001 est réservée au travail du cuir tribal
ns.RECIPES[165] = ns.RECIPES[165] or {}
table.insert(ns.RECIPES[165], 1, "99001|250|1|||||||||||")
C_Spell = C_Spell or {}
local names = { [10660] = "Travail du cuir tribal", [10656] = "Travail du cuir d'écailles de dragon", [10658] = "Travail du cuir élémentaire" }
C_Spell.GetSpellName = function(id) return names[id] or ("Sort " .. id) end
C_TooltipInfo = { GetSpellByID = function(id) return { lines = { { leftText = "Recette" }, id == 99001 and { leftText = "Requiert Travail du cuir tribal" } or { leftText = "" } } } end }
IsInGuild = function() return true end
local asked
QueryGuildMembersForRecipe = function(line, recipe) asked = { line, recipe } end
GetGuildRecipeInfoPostQuery = function() return asked[1], asked[2], 2 end
GetGuildRecipeMember = function(i) return ({ "Tannerine-Hurlesang", "Peaudure-Hurlesang" })[i] end
local m = ns:SpecMarkerRecipes()
print("témoin tribal", m[10660])
ns:QueryGuildSpecs(true)
print("demandé", asked and asked[1], asked and asked[2])
ns:OnGuildRecipeMembers()
local d = ns:GuildDB()
print("spé", d.gameSpecs and d.gameSpecs["Tannerine-Hurlesang"] and d.gameSpecs["Tannerine-Hurlesang"]["Travail du cuir"])
assert(d.gameSpecs["Peaudure-Hurlesang"]["Travail du cuir"] == "Tribal")
