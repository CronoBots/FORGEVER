dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns:SetOverride("HUNTER_BM")
local eq = "1:13404,2:15411:904,3:275737,5:275708:8490,6:22232,7:15062,8:17728:8490,9:226885,10:15063,11:9533,12:275831,13:19120,14:276337,15:15789,16:279910:2646,18:18738:664"
for slot, id, ench in eq:gmatch("(%d+):(%d+):?(%d*)") do EQUIPPED[tonumber(slot)] = LINK(tonumber(id), ench) end
local n = 0
for id in ("7005,13963,11122,13289"):gmatch("%d+") do n = n + 1; BAGS[0][n] = LINK(tonumber(id)) end
FireEvent("PLAYER_EQUIPMENT_CHANGED"); FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
for slot = 1, 18 do local l = EQUIPPED[slot]; if l then local i = ns.ItemInfo(l); io.write(slot, "=", i.id, i.db and "" or "(hors base)", " ") end end print()
local r = ns:BuildReport()
print((r:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")))
print("== progression"); print((ns:GuideText("progress"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
assert(EQUIPPED[1] and r:find("Maîtrise des bêtes", 1, true), "ÉCHEC rapport du chasseur : spécialisation absente")
assert(ns:GuideText("progress"):find("Score porté", 1, true), "ÉCHEC progression : score absent")
print("OK rapport du chasseur")
