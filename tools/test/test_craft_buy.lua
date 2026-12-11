dofile("tools/test/test_drakotan.lua")
-- Armure de l'aube (15063 n'importe : un id fictif) : 2 composants, l'un moins cher à fabriquer
ns.db.crafts = ns.db.crafts or {}
ns.db.crafts[90001] = { r = { [90002] = 2, [90003] = 1 }, m = 1, p = "Travail du cuir", by = { "Moi" } }
ns.db.crafts[90003] = { r = { [90004] = 1 }, m = 1, p = "Travail du cuir", by = { "Moi" } }
local P = { [90002] = 10000, [90003] = 50000, [90004] = 20000, [90001] = 200000 }
local realAH, realV = ns.AHPrice, ns.VendorPrice
ns.AHPrice = function(_, id) return P[id] end
ns.VendorPrice = function() return nil end
local l = ns:CraftTooltipLines(90001)
for _, x in ipairs(l) do print(x[1], "|", x[2]) end
-- Infobulle courte : le coût le plus bas (sous-composant fabriqué : 2×1 po + 2 po = 4 po), puis le bénéfice à l'HV
-- (20 po − 5 % − 4 po = 15 po), sans ligne de formule
assert(#l == 2 and not l.note, "deux lignes, sans formule")
assert(l[1][1] == "Coût de fabrication" and l[1][2]:find("^4"), "coût le plus bas : 4 po")
assert(l[2][1] == "Bénéfice à l'HV" and l[2][2]:find("+14", 1, true), "bénéfice de presque 15 po, dépôt retiré")
P[90001] = 30000
l = ns:CraftTooltipLines(90001)
assert(l[2][1] == "Perte à l'HV" and l[2][2]:find("1", 1, true), "perte affichée")
P[90001] = 200000
P[90003] = nil
l = ns:CraftTooltipLines(90001)
assert(l[1][2]:find("^4"), "composant sans prix mais fabricable : coût connu")
P[90004] = nil
l = ns:CraftTooltipLines(90001)
assert(l[1][2]:find("1 composant sans prix", 1, true), "composant sans prix signalé")
-- Montants arrondis : or seul dès 100 po, or et argent dès 1 po
local function plain(x) return (x:gsub("|T.-|t", "")) end
assert(plain(ns.MoneyShort(2779886)) == "278", "277 po 98 pa 86 pc → 278 po : " .. plain(ns.MoneyShort(2779886)))
assert(plain(ns.MoneyShort(157396)) == "15 74", "15 po 73 pa 96 pc → 15 po 74 pa : " .. plain(ns.MoneyShort(157396)))
assert(plain(ns.MoneyShort(5432)) == "54 32", "moins d'1 po : inchangé")
ns.AHPrice, ns.VendorPrice = realAH, realV
assert(ns.DEFAULT_OPTS.tooltipSpecs == false, "autres spés masquées par défaut")
print("OK coût de fabrication et bénéfice en deux lignes ; autres spés désactivées par défaut")
