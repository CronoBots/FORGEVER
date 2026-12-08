-- Anneaux et bijoux : les deux meilleurs forment la meilleure paire (tous deux 1ers) ; toutes les pièces WoWSims sont 1res
-- dans les variantes classées par la simulation (les 28 spés des guides suivent les sources : test_bis_consensus.lua)
dofile("tools/test/wowmock.lua")
-- Date figée avant l'ouverture des raids : les sets comparés sont ceux d'avant raid
local T0 = os.time({ year = 2026, month = 12, day = 8, hour = 12 })
time = function(t) return t and os.time(t) or T0 end
date = function(f, t) return os.date(f, t or T0) end
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
local BIS = dofile("tools/rank_check/bis.lua")
local byClass = {}
for _, b in ipairs(BIS) do local c = b[1]:match("^(%u+)_"); byClass[c] = byClass[c] or {}; table.insert(byClass[c], b) end
local total, first, pairs1, other = 0, 0, 0, 0
for cls, list in pairs(byClass) do
  PLAYER = { class = cls, level = 60, faction = "Horde", name = "Test" }
  local ns = LoadAddon("WowForeverOptimizer")
  FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
  for _, b in ipairs(list) do
    if ns.DBItem(b[4]) and not (ns.BIS_CONSENSUS and ns.BIS_CONSENSUS[b[1]]) then
      local ok, r, _, _, _, pair = pcall(ns.SlotRank, ns, "wfo:" .. b[4], b[1])
      if ok and r then
        total = total + 1
        if r == 1 then first = first + 1 end
        if pair then pairs1 = pairs1 + 1 end
        if pair and not b[3]:match("^finger") and not b[3]:match("^trinket") then other = other + 1 end
      end
    end
  end
end
check(string.format("pièces WoWSims des variantes classées 1res : %d / %d", first, total), total >= 80 and first == total)
check("« meilleure paire » seulement pour anneaux et bijoux", pairs1 > 0 and other == 0)
if fails > 0 then os.exit(1) end
