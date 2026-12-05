dofile("tools/test/test_drakotan.lua")
-- Hôtel des ventes : deux offres (une amélioration connue de la base, une non)
AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true
FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
AH_RESULTS = { { itemKey = { itemID = 22673 }, minPrice = 123456, totalQuantity = 2 }, { itemKey = { itemID = 13340 }, minPrice = 900000, totalQuantity = 1 }, { itemKey = { itemID = 2589 }, minPrice = 10, totalQuantity = 5 } }
CHAT = {}
ns:ScanAH(); RunTimers()
print("requête HV :", AH_QUERY and #AH_QUERY.filters, AH_QUERY and AH_QUERY.maxLevel)
for _, m in ipairs(CHAT) do print("CHAT", (m:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", ""))) end
-- Pages de la fenêtre
ns:ToggleWish(22673)
for _, p in ipairs({ "home", "gear", "upgrades", "ah", "wish", "progress", "chars", "settings" }) do
  ns:ShowHub(p)
  local n = 0
  for _, r in ipairs({}) do end
  local rows = WFOHubFrame and WFOHubFrame.rows or {}
  for _, r in ipairs(rows) do if r._shown then n = n + 1 end end
  print(("page %-9s : titre=%s, lignes=%d %s"):format(p, WFOHubFrame.pageTitle._text, n, WFOHubFrame.free._text ~= "" and ("texte=" .. WFOHubFrame.free._text:sub(1,150)) or ""))
  if p == "gear" then for i = 1, 4 do local r = rows[i]; print("   ", r.name._text, "|", (r.sub._text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")), "|", r.right._text, r.right2._text) end end
end
WFOHubFrame.category = "dungeon"; ns:ShowHub("upgrades"); print("filtre donjons :", WFOHubFrame.rows[1].sub._text)
ns.db.skin = "gold"; ns:RebuildHub(); print("thème doré OK", WFOHubFrame.page)
print("enchant conseillé jambes :", ns:EnchantName((ns:BestEnchant(7, EQUIPPED[7]))))
