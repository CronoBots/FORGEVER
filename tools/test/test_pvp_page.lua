dofile("tools/test/test_drakotan.lua")
UnitPVPRank = function() return 8 end            -- Forever : numéro direct (rang 8)
GetPVPRankInfo = function(r) return "Sergent", r - 4 end
GetPVPLifetimeStats = function() return 1234, 8 end
GetPVPSessionStats = function() return 5, 120 end
UnitFactionGroup = function() return "Horde", "Horde" end
C_CurrencyInfo = C_CurrencyInfo or {}
C_CurrencyInfo.GetCurrencyListSize = function() return 3 end
C_CurrencyInfo.GetCurrencyListInfo = function(i)
  return ({ { name = "Points d'honneur", quantity = 4200, maxQuantity = 15000 }, { name = "Points de rang", quantity = 3000 }, { name = "Insigne", quantity = 1 } })[i]
end
local p = ns:PvPInfo()
assert(p.rank == 8 and p.honor == 4200 and p.rankPoints == 3000, "rang, honneur, points de rang")
ns:ShowHub("pvp")
print(WFOHubFrame.pageSub._text)
assert(WFOHubFrame.page == "pvp")
print("OK page JcJ")
