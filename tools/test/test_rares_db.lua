dofile("tools/test/test_drakotan.lua")
local n = 0
for _ in pairs(ns.RARES_DB) do n = n + 1 end
print("base", n)
local r = ns:RareInfo(462)
print("Vultros", r.name, r.rank, r.lo, r.zone, r.map, #r.pts, #r.drops, ns:RareZoneName(r))
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function() return 1436 end
C_Map.GetAreaInfo = function(id) return ({ [40] = "Marche de l'Ouest" })[id] end
for _, tabk in ipairs({ "zone", "level", "all", "seen" }) do
  ns:ShowHub("rares"); WFOHubFrame.rareTab = tabk; ns:ShowHub("rares")
  print(tabk, WFOHubFrame.pageSub._text)
end
WFOHubFrame.rareTab = "zone"; WFOHubFrame.rareOpen = { [462] = true }; ns:ShowHub("rares")
print("ouvert", WFOHubFrame.pageSub._text)
-- Détection par la base même sans classification
UnitExists = function() return true end
UnitClassification = function() return "normal" end
UnitGUID = function() return "Creature-0-0-0-0-462-0000" end
UnitName = function() return "Vultros" end
UnitIsDead = function() return false end
UnitLevel = function() return 26 end
ns.opts.rareAlert = true
local ok, err = pcall(ns.CheckRareUnit, ns, "target")
print("détection", ok, err, ns:RareLog()[462] and ns:RareLog()[462].cls)
