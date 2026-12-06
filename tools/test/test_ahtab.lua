dofile("tools/test/test_drakotan.lua")
AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true
local ok, err = pcall(ns.AttachAHTab, ns)
print("onglet", ok, err, WFOAuctionTab ~= nil, WFOAuctionPanel ~= nil)
if WFOAuctionTab and WFOAuctionTab._scripts and WFOAuctionTab._scripts.OnClick then
  local ok2, e2 = pcall(WFOAuctionTab._scripts.OnClick, WFOAuctionTab)
  print("clic", ok2, e2, WFOAuctionPanel._shown)
  print("texte", WFOAuctionPanel.gear and WFOAuctionPanel.gear._text, WFOAuctionPanel.preview and WFOAuctionPanel.preview._text)
end
print("auto", pcall(ns.AHOnOpen, ns))
