-- Boss confirmés sur Wowhead Forever (20/12/2026, écarts relevés avec DungeonJournal) : les pièces de Bas-Rochenoire de
-- l'intendant Zigris, les Brassards de la faille du marcheur du Vide d'Arugal, le grattoir de Kroog.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, info)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. (info ~= nil and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end
end
local function src(id) return (ns.ITEMS_DB[id] or ""):match("([^|]*)$") end
local function inLoot(npc, id) for x in tostring(ns.NPC_LOOT[npc] or ""):gmatch("%d+") do if tonumber(x) == id then return true end end end
for _, id in ipairs({ 16673, 16680, 16683, 16696, 16703, 16713, 16716, 16735 }) do
  check(id .. " : intendant Zigris", src(id) == "d:1583:9736:1" and inLoot(9736, id), src(id))
end
check("Brassards de la faille : marcheur du Vide d'Arugal", src(5943) == "d:209:4627:1" and inLoot(4627, 5943) and ns.ITEMS_NPC[4627] == "Arugal's Voidwalker")
check("Grattoir de Kroog : Kroog", src(279857) == "d:16842:262716:1" and inLoot(262716, 279857))
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
