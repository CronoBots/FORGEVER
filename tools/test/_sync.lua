dofile("tools/test/test_hub.lua")
ns.db.rares = { [123] = { name = "Rare test", cls = "rare", zone = "Tanaris", x = 50.1, y = 40.2, t = 1796500000, by = "Drakotan", n = 2 } }
ns.db.treasures = { ["Coffre@Tanaris"] = { name = "Coffre", zone = "Tanaris", x = 1, y = 2, t = 1796500001, n = 1 } }
ns:ScanInventory()
ns:WriteSync()
print("AH", (ns.db.syncAH or "nil"):sub(1, 160))
print("INV", (ns.db.syncInv or "nil"):sub(1, 200))
print("RARES", ns.db.syncRares)
