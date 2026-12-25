dofile("tools/test/test_drakotan.lua")
-- Drakotan (chasseur) : une arme de jet n'est jamais conseillée, et une arme de jet portée vaut 0
local thrown = nil
for id, s in pairs(ns.ITEMS_DB) do if s:match("^21|2|16|") then local d = ns.DBItem(id); if d.req <= 60 and (not thrown or d.ilvl > ns.DBItem(thrown).ilvl) then thrown = id end end end
print("arme de jet testée", thrown, ns.ITEMS_NAME[thrown])
print("CanWear chasseur :", ns:CanWear(ns.DBItem(thrown)))
print("Compare (doit être nil) :", ns:CompareToEquipped("wfo:" .. thrown))
local bad = 0
for _, r in ipairs(ns:BestInGame(5)) do for _, x in ipairs(r.list) do if x.d.loc == "INVTYPE_THROWN" then bad = bad + 1 end end end
for _, x in ipairs(ns:AllUpgrades()) do if x.d.loc == "INVTYPE_THROWN" then bad = bad + 1 end end
print("armes de jet proposées :", bad)
print("score d'une arme de jet portée :", ns:ScoreItem("wfo:" .. thrown, { slot = 18 }))
assert(thrown, "ÉCHEC aucune arme de jet dans la base")
assert(not ns:CanWear(ns.DBItem(thrown)), "ÉCHEC un chasseur peut porter une arme de jet")
assert(ns:CompareToEquipped("wfo:" .. thrown) == nil, "ÉCHEC arme de jet comparée à l'équipement")
assert(bad == 0, "ÉCHEC armes de jet proposées : " .. bad)
assert(ns:ScoreItem("wfo:" .. thrown, { slot = 18 }) == 0, "ÉCHEC une arme de jet portée ne vaut pas 0")
print("OK arme de jet du chasseur")
