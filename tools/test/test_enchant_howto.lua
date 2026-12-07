dofile("tools/test/test_drakotan.lua")
-- Bottes à 7 agilité (recette butin) et gants à 15 agilité (butin rare) : comment les avoir, option plus facile
local boots, gloves
local function find(n) for _, e in ipairs(ns.EnchantList()) do if e.nameEN == n then return e end end end
boots, gloves = find("Enchant Boots - Greater Agility"), find("Enchant Gloves - Superior Agility")
assert(boots and gloves, "enchantements trouvés")
ns.TrainerKnown = function() return false end
local r = ns.EnchantRecipe(gloves)
assert(r and r.skillLine == 333 and r.skill == 300, "recette des gants : enchantement 300")
local t, easy = ns:EnchantHowTo(gloves)
print(t)
assert(t:find("Enchantement 300") and t:find("butin") and not easy, "gants : recette de butin, rare")
assert(ns:EnchantStatsText(gloves):find("%+15 Agilité"), "stats en clair")
-- Un enchanteur de la guilde la connaît : facile
ns.GuildMembers = function() return { ["Enchanteur-Forever"] = { recipes = { Enchantement = "s" .. r.spell } } } end
t, easy = ns:EnchantHowTo(gloves)
print(t)
assert(easy and t:find("Guilde : Enchanteur"), "connue de la guilde")
-- Renfort d'armure : recette de travail du cuir
local kit
kit = find("Forceful Rugged Armor Kit")
local rk = kit and ns.EnchantRecipe(kit)
print(rk and rk.skillLine, rk and rk.skill, rk and rk.src)
assert(rk and rk.skillLine == 165, "renfort : travail du cuir")
local adv = ns:EnchantAdvice()
for _, x in ipairs(adv) do print(x.slot, x.status, x.best and ns:EnchantName(x.best), x.easy and ns:EnchantName(x.easy)) end
print("OK enchantements : comment les avoir")
