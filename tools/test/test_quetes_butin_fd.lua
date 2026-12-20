-- Quêtes de donjon et boss d'objets ajoutés après la relecture de ForeverDungeons (20/12/2026, « 47 quêtes de donjon,
-- Butin à recouper ») : QuestieDB pour les quêtes de classe ou rangées ailleurs, quêtes propres à Forever ajoutées aux
-- donjons de Classic sans écraser leurs quêtes QuestieDB, 11 objets sous leur boss (Wowhead Forever)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Drakotan" }
local ns = LoadAddon("FORGEVER")
local ok = true
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local fails = 0
local function check(label, c, why) print((c and "OK     " or "ÉCHEC  ") .. label .. ((not c and why ~= nil) and (" · " .. tostring(why)) or "")); if not c then fails = fails + 1 end end
local function has(zid, qid)
  for _, r in ipairs(ns.INST_QUESTS and ns.INST_QUESTS[zid] or {}) do if r:match("^(%d+)|") == tostring(qid) then return true end end
  return false
end
check("module Quêtes chargé", ok and ns.INST_QUESTS ~= nil)
check("Temple d'Atal'Hakkar : Le drake vert (8232)", has(1477, 8232))
check("Pic Rochenoire : Discordance des flammes (3906)", has(1584, 3906))
check("Mortemines : quête de Forever 92753, et les quêtes QuestieDB restent", has(1581, 92753) and #ns.INST_QUESTS[1581] > 5, #(ns.INST_QUESTS[1581] or {}))
check("Maraudon : 93404 et 96776", has(2100, 93404) and has(2100, 96776))
check("Repaire des Noiregueules : 97327", has(16554, 97327))
local items = io.open("FORGEVER/ItemsData.lua"):read("*a")
check("275001 sous War Handler Ashka", items:find('[275001] = "16|2|8|40|45|3|||AGI=14,SPI=10,STA=17|39.7|3.6||||d:16842:259281:1"', 1, true) ~= nil)
check("280013 sous Tor'Rel", items:find("d:16667:261811:1\",", 1, true) ~= nil and items:find('[261811] = "280012,280013,280014"', 1, true) ~= nil)
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
