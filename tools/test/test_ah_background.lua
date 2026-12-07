-- Hôtel des ventes : le scan (en arrière-plan ou demandé) n'ouvre jamais la fenêtre de l'addon
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
if WFOHubFrame then WFOHubFrame:Hide() end
AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true
FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
AH_RESULTS = { { itemKey = { itemID = 22673 }, minPrice = 123456, totalQuantity = 2 } }
ns._ahAutoScan = true
ns:ScanAH(); RunTimers()
check("scan en arrière-plan : fenêtre de l'addon fermée", not (WFOHubFrame and WFOHubFrame:IsShown()))
ns:ScanAH(); RunTimers()
check("scan demandé : fenêtre de l'addon toujours fermée", not (WFOHubFrame and WFOHubFrame:IsShown()))
if fails > 0 then os.exit(1) end
