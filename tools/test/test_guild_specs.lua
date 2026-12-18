dofile("tools/test/test_drakotan.lua")
-- Annuaire des recettes de la guilde simulé : la recette 99001 est réservée au forgeron de marteaux ; celles du cuir
-- sont connues de l'addon (ns.SPEC_RECIPES)
-- (liste fixe de What's Training vidée : la recherche dans les infobulles est celle qu'on éprouve ici)
local FIXED = ns.RECIPE_SPEC
ns.RECIPE_SPEC = {}
table.insert(ns.RECIPES[164], "99001|250|1|||||||||||")
C_Spell = C_Spell or {}
local names = { [17040] = "Forgeron de marteaux" }
C_Spell.GetSpellName = function(id) return names[id] or ("Sort " .. id) end
local read, seen, twice = 0, {}, 0
C_TooltipInfo = { GetSpellByID = function(id)
  read = read + 1
  if seen[id] then twice = twice + 1 end
  seen[id] = true
  return { lines = { { leftText = "Recette" }, { leftText = id == 99001 and "Requiert Forgeron de marteaux" or "" } } }
end }
IsInGuild = function() return true end
local fight = true
InCombatLockdown = function() return fight end
local asked, all = nil, {}
QueryGuildMembersForRecipe = function(line, recipe) asked = { line, recipe }; all[recipe] = line end
GetGuildRecipeInfoPostQuery = function() return asked[1], asked[2], 2 end
GetGuildRecipeMember = function(i) return ({ "Tannerine-Hurlesang", "Peaudure-Hurlesang" })[i] end
local function drain() for _ = 1, 30 do if #TIMERS == 0 then return end RunTimers() end end
ns.db.specMarkers, ns.db.specMarkersT = nil, nil
ns:GuildDB().gameSpecs, ns:GuildDB().gameSpecsT = nil, nil
ns:QueryGuildSpecs(true)
assert(read == 0 and not asked, "en combat : rien n'est lu")
fight = false
local step, most = C_Timer.After, 0
C_Timer.After = function(d, fn) step(d, function() local r0 = read; fn(); most = math.max(most, read - r0) end) end
drain()
print("infobulles lues", read, "au plus par image", most, "lues deux fois", twice)
assert(read > 0 and most <= 25 and twice == 0, "recherche étalée, chaque infobulle lue une fois")
local m = ns.db.specMarkers
print("témoins : tribal", m[10660], "marteaux", m[17040])
assert(m[10660] == 10621 and m[10656] == 10619 and m[10658] == 10630 and m[17040] == 99001)
assert(all[10621] == 165 and all[99001] == 164, "annuaire interrogé pour chaque témoin")
-- Réponse de l'annuaire à une recherche en cours
ns:QueryGuildSpecs(true)
while asked[2] ~= 10621 do assert(#TIMERS > 0); local tm = table.remove(TIMERS, 1); tm.fn() end
ns:OnGuildRecipeMembers()
local d = ns:GuildDB()
print("spé", d.gameSpecs and d.gameSpecs["Tannerine-Hurlesang"] and d.gameSpecs["Tannerine-Hurlesang"]["Travail du cuir"])
assert(d.gameSpecs["Peaudure-Hurlesang"]["Travail du cuir"] == "Tribal")
-- Le lendemain : rien n'est relu (les spécialisations introuvables sont retenues une semaine)
drain()
local r0 = read
ns:QueryGuildSpecs(true); drain()
assert(read == r0, "recherche pas refaite avant une semaine")
ns.db.specMarkersT = time() - 8 * 86400
ns:QueryGuildSpecs(true); drain()
assert(read > r0, "recherche refaite après une semaine")
