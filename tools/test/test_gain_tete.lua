-- Gain des pièces mises en tête (22/12/2026, capture : Gantelets diablosaures à +241 % avant raid, +151 % en raid, la
-- suivante à +104 %) : compté comme les autres, toucher au plafond compris ; jamais de « +0 % » dans les améliorations
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns:SetOverride("HUNTER_BM")
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and ("  · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local KEY = "HUNTER_BM"
local function hands(n) for _, r in ipairs(ns:BestInGame(n)) do if r.group.slots[1] == 10 then return r.list end end end
-- Gants portés sans grande valeur ; toucher à 0 puis au plafond
EQUIPPED[10] = LINK(15063); EQUIPPED[10] = nil
local weak
for id in pairs(ns.ITEMS_DB) do
  local d = ns.DBItem(id)
  if d and d.loc == "INVTYPE_HAND" and (ns:ScoreItem("wfo:" .. id, { profileKey = KEY, intrinsic = true }) or 0) > 5 and (ns:ScoreItem("wfo:" .. id, { profileKey = KEY, intrinsic = true }) or 0) < 15 and (not weak or id < weak) then weak = id end
end
EQUIPPED[10] = LINK(weak); FireEvent("PLAYER_EQUIPMENT_CHANGED"); RunTimers()
for _, cap in ipairs({ 8, 0 }) do
  ns.db.caps.ranged, ns.db.caps.melee = cap, cap
  for _, mode in ipairs({ "pre", "raid" }) do
    ns:SetBisMode(mode); ns:InvalidateCaches()
    local list = hands(40)
    local head, other
    for _, x in ipairs(list) do if ns:IsRankBis(x.d.id, KEY) then head = head or x else other = other or x end end
    check("plafond " .. cap .. ", " .. mode .. " : une pièce en tête et une autre", head and other)
    if head and other then
      local real = 0 -- (sa propre valeur, sans plancher)
      local fl = ns.BisFloor; ns.BisFloor = nil; ns.valGen = ns.valGen + 1
      real = ns:CompareToEquipped("wfo:" .. head.d.id, KEY); ns.BisFloor = fl; ns.valGen = ns.valGen + 1
      check("… en tête, et pas plus haut que sa valeur ou juste au-dessus de la suivante", list[1] == head and head.s <= math.max(real, other.s) + 0.2,
        string.format("tête %.1f (%.0f %%), sa valeur %.1f, suivante %.1f (%.0f %%)", head.s, head.pct, real, other.s, other.pct))
    end
    local tiny = 0
    for _, r in ipairs(ns:BestInGame(3)) do for _, x in ipairs(r.list) do if x.pct < 0.5 then tiny = tiny + 1 end end end
    check("… aucun « +0 % »", tiny == 0, tiny)
  end
end
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") end
