-- Banc (hors tests) : rang donné par l'addon aux pièces des sets « meilleur équipement » de WoWSims
local CLASS = os.getenv("CLS")
dofile("tools/test/wowmock.lua")
PLAYER = { class = CLASS, level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("WowForeverOptimizer")
FireEvent("ADDON_LOADED", "WowForeverOptimizer"); FireEvent("PLAYER_LOGIN"); RunTimers()
local BIS = dofile("tools/rank_check/bis.lua")
for _, b in ipairs(BIS) do
  local prof, set, slot, id = b[1], b[2], b[3], b[4]
  if prof:match("^" .. CLASS) then
    local d = ns.DBItem(id)
    local r, n = nil, nil
    if d then local ok, a, c = pcall(ns.SlotRank, ns, "wfo:" .. id, prof); if ok then r, n = a, c end end
    print(string.format("%s\t%s\t%s\t%d\t%s\t%s\t%s", prof, set, slot, id, d and "db" or "NODB", tostring(r), tostring(n)))
  end
end
