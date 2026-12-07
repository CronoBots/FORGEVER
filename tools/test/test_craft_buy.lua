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
assert(l[1][1]:find("achetant") and l[1][2]:find("7"), "tout acheté = 2×1 po + 5 po = 7 po")
assert(l[2] and l[2][1]:find("sous%-composants"), "moins cher en fabriquant le sous-composant (4 po)")
assert(l[3] and (l[3][2]:find("gain") or l[3][2]:find("perte")) and l.note, "gain ou perte affiché")
P[90003] = nil
l = ns:CraftTooltipLines(90001)
assert(l[1][2]:find("1 sans prix"), "composant sans prix signalé")
ns.AHPrice, ns.VendorPrice = realAH, realV
assert(ns.DEFAULT_OPTS.tooltipSpecs == false, "autres spés masquées par défaut")
print("OK coût en achetant tous les composants ; autres spés désactivées par défaut")
