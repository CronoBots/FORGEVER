dofile("tools/test/test_hunter.lua")
for _, tab in ipairs({ "dungeon", "raid", "quest", "rep", "other" }) do
  local t0 = os.clock()
  local s = ns:GuideText(tab)
  assert(type(s) == "string" and s ~= "", "ÉCHEC guide vide : " .. tab)
  print(("== %s (%.1f ms)"):format(tab, (os.clock() - t0) * 1000))
  print((s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")):sub(1, 700))
end
ns:ShowGuide("quest")
-- PNJ
local npc
for id in pairs(ns.NPC_LOOT) do if #ns:UpgradesAmong(ns.NPC_LOOT[id]) > 0 then npc = id break end end
MOUSE_GUID = "Creature-0-1-2-3-" .. npc .. "-0000"
local lines = {}
local tip = setmetatable({}, { __index = { AddLine = function(_, l) lines[#lines + 1] = l end, GetUnit = function() return "x", "mouseover" end } })
for _, fn in ipairs(TOOLTIP_POSTCALLS) do fn(tip) end
print("Infobulle PNJ", npc, ":", #lines, lines[1], lines[2])
CHAT = {}
GetRealZoneText = function() return "Zone2557" end
ns:InstanceSummary(true)
for _, m in ipairs(CHAT) do print("CHAT", (m:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))) end
assert(npc and #lines > 0, "ÉCHEC infobulle du PNJ vide")
assert(#CHAT > 0, "ÉCHEC résumé de l'instance vide")
print("OK guide")
