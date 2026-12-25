dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 30, faction = "Alliance", name = "Test" }
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
-- objet hors base avec une stat inconnue
INSTANT[999999] = "INVTYPE_HEAD"; CLIENT_STATS[999999] = { ITEM_MOD_STRENGTH_SHORT = 10, ITEM_MOD_WEIRD_STAT = 5 }
EQUIPPED[1] = LINK(999999)
-- objet à suffixe aléatoire : stats du client
INSTANT[15000] = "INVTYPE_CHEST"; CLIENT_STATS[15000] = { ITEM_MOD_AGILITY_SHORT = 7 }
EQUIPPED[5] = LINK(15000, nil, "1234")
FireEvent("PLAYER_EQUIPMENT_CHANGED"); RunTimers()
local r = ns:BuildReport()
print((r:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")):sub(1, 1500))
print("score torse (suffixe, stats client) :", ns:ScoreItem(EQUIPPED[5]))
for _, k in ipairs(ns:ClassProfileKeys()) do io.write(k, " ") end print()
-- Druide : 4 spés (ours)
assert(r:find("%S"), "ÉCHEC rapport vide")
assert((ns:ScoreItem(EQUIPPED[5]) or 0) > 0, "ÉCHEC objet à suffixe : les stats du client ne comptent pas")
assert(#ns:ClassProfileKeys() >= 3, "ÉCHEC spécialisations du guerrier")
print("OK guerrier, objets hors base")
