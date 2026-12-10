-- Hôtel des ventes : le scan n'ouvre jamais la fenêtre de l'addon
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
if WFOHubFrame then WFOHubFrame:Hide() end
AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true
FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
AH_RESULTS = { { itemKey = { itemID = 22673 }, minPrice = 123456, totalQuantity = 2 } }
ns:ScanAH(); RunTimers()
check("scan fait : fenêtre de l'addon toujours fermée", ns:AHPrice(22673) == 123456 and not (WFOHubFrame and WFOHubFrame:IsShown()))
if fails > 0 then os.exit(1) end
