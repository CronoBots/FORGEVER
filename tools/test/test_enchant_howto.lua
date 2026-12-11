dofile("tools/test/test_drakotan.lua")
-- Bottes à 7 agilité et brassards à 5 agilité (recettes de butin) : comment les avoir, option plus facile. Les gants à
-- 15 agilité viennent des raids d'Ahn'Qiraj, pas encore ouverts : plus dans la liste
local boots, gloves
local function find(n) for _, e in ipairs(ns.EnchantList()) do if e.nameEN == n then return e end end end
boots, gloves = find("Enchant Boots - Greater Agility"), find("Enchant Bracer - Agility")
assert(boots and gloves, "enchantements trouvés")
assert(not find("Enchant Gloves - Superior Agility"), "enchantement d'un raid fermé : pas proposé")
ns.TrainerKnown = function() return false end
local r = ns.EnchantRecipe(gloves)
assert(r and r.skillLine == 333 and r.skill == 190, "recette des brassards : enchantement 190")
local t, easy = ns:EnchantHowTo(gloves)
print(t)
assert(t:find("Enchantement 190") and t:find("butin") and not easy, "brassards : recette de butin")
assert(ns:EnchantStatsText(gloves):find("%+5 Agilité"), "stats en clair")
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
