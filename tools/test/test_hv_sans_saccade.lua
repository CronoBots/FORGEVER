-- Lecture des prix sans saccade (02/01/2027, « quand il scanne l'HV, gros pics de lag ») : chaque image ne fait qu'une
-- petite tranche, un objet inconnu n'est demandé au jeu qu'une fois par passage et peu à la fois, et le résultat est le même
-- que calculé d'un coup.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
local fails = 0
local function check(label, ok, why) if not ok then fails = fails + 1; print("ÉCHEC  " .. label .. (why ~= nil and (" · " .. tostring(why)) or "")) end end
GetTime = function() return 1000 + NOW end
-- Horloge fine du jeu : 0,05 ms par objet lu chez nous (compté par les appels ci-dessous)
local ms = 0
local loaded, asked, perFrame, worstAsk = {}, {}, 0, 0
GetItemInfo = function(id)
  id = tonumber(id); ms = ms + 0.05
  if loaded[id] then return "Objet " .. id, "|Hitem:" .. id .. "|h[x]|h", 1, 10, 1, "", "", 20, "", 1, id % 7 == 0 and 50000 or 10 end
end
C_Item.GetItemInfo = GetItemInfo
C_Item.RequestLoadItemDataByID = function(id) asked[id] = (asked[id] or 0) + 1; perFrame = perFrame + 1; if id % 3 ~= 0 or asked[id] > 1 then loaded[id] = true end end
ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true
FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
-- 300 objets simples, puis 4 200 variantes de 70 objets
local R = {}
for i = 1, 300 do R[#R + 1] = { itemKey = { itemID = 900000 + i, itemLevel = 0, itemSuffix = 0 }, minPrice = 1000 + i, totalQuantity = 2, containsOwnerItem = i == 5 } end
for i = 1, 70 do for s = 1, 60 do R[#R + 1] = { itemKey = { itemID = 910000 + i, itemLevel = 20, itemSuffix = s }, minPrice = 2000 + s, totalQuantity = 1 } end end
local at, pend, browse = 0, nil, {}
C_AuctionHouse.SendBrowseQuery = function() at, browse, pend = 0, {}, "UPDATED" end
C_AuctionHouse.RequestMoreBrowseResults = function() pend = "ADDED" end
C_AuctionHouse.HasFullBrowseResults = function() return at >= #R end
C_AuctionHouse.GetBrowseResults = function() return browse end
C_AuctionHouse.SendSearchQuery = function() end
local function play(slow)
  loaded, asked, worstAsk = {}, {}, 0
  debugprofilestop = slow and function() ms = ms + 0.5 return ms end or nil
  local d = ns:AHData(); d.prices, d.hist, d.variants, d.deals, d.n, d.fullT, d.rp, d.rt = {}, {}, {}, nil, 0, 0, {}, {}
  ns:ScanAH()
  local images = 0
  local firstDeals, read
  while images < 1500 and (ns:IsScanning() or ns:AHFindingDeals() or #TIMERS > 0) do
    images = images + 1; NOW = NOW + 0.02; perFrame = 0
    if pend then
      local p, t = pend, {}; pend = nil
      for i = at + 1, math.min(at + 500, #R) do t[#t + 1] = R[i]; browse[#browse + 1] = R[i] end
      at = math.min(at + 500, #R)
      FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_" .. p, p == "ADDED" and t or nil)
    end
    local due = {}
    for i = #TIMERS, 1, -1 do if TIMERS[i].t <= NOW then due[#due + 1] = table.remove(TIMERS, i) end end
    table.sort(due, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.s < b.s end)
    for _, t in ipairs(due) do t.fn() end
    for f in pairs(EVENT_FRAMES) do if f._events.AUCTION_HOUSE_BROWSE_RESULTS_ADDED and f._scripts.OnUpdate then f._scripts.OnUpdate(f, 0.02) end end
    if perFrame > worstAsk then worstAsk = perFrame end
    if not read and not ns:IsScanning() then read = images end
    if d.deals and not firstDeals then firstDeals = images end
  end
  local o = { images = read or 0, n = d.n, first = firstDeals, worst = worstAsk }
  local function text(t) local l = {}; for k, v in ns._AHPairs(t) do l[#l + 1] = k .. "=" .. (type(v) == "table" and v.p .. "/" .. v.n or v) end table.sort(l); return table.concat(l, ";") end
  o.prices, o.hist = text(d.prices), text(d.hist)
  local v = {}
  for id, s in pairs(d.variants) do local l = {}; for a in s:gmatch("([^,@]+)@") do l[#l + 1] = a end table.sort(l); v[id] = table.concat(l, ",") end
  o.variants = text(v)
  local l = {}; for _, x in ipairs(d.deals and d.deals.list or {}) do l[#l + 1] = x.kind .. x.id .. ":" .. x.suf .. ":" .. x.g end
  o.deals, o.nd = table.concat(l, ";"), #l
  o.asked = 0; for _, n in pairs(asked) do o.asked = o.asked + n end
  return o
end
local once, slow = play(false), play(true)
check("tout est lu", once.n == #R and slow.n == #R, once.n .. " / " .. slow.n)
check("lecture étalée sur plus d'images", slow.images > once.images, slow.images .. " / " .. once.images)
check("mêmes prix", once.prices == slow.prices and #slow.prices > 100)
check("même historique", once.hist == slow.hist and #slow.hist > 100)
check("mêmes variantes", once.variants == slow.variants and #slow.variants > 100)
check("mêmes bonnes affaires, cent au plus", once.deals == slow.deals and slow.nd == 100, once.nd .. " / " .. slow.nd)
check("370 objets différents : une demande chacun, une de plus pour ceux qui n'ont pas répondu", slow.asked < 370 * 1.5, slow.asked)
check("quinze demandes par image au plus", slow.worst <= 15, slow.worst)
-- Une lecture coupée en plein rangement : ce qui est arrivé est gardé
debugprofilestop = function() ms = ms + 5 return ms end
ns:AHData().prices = {}
ns:ScanAH(); pend = nil; at = 500; browse = {}; for i = 1, 500 do browse[i] = R[i] end
FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
check("rien rangé dans l'image où le lot arrive", next(ns._AHCol(ns:AHData().prices)) == nil)
FireEvent("AUCTION_HOUSE_CLOSED")
check("fenêtre fermée : le lot reçu est rangé", not ns:IsScanning() and ns:AHData().prices[900001] ~= nil)
debugprofilestop = nil; RunTimers()
-- Le tri avec pauses de l'envoi à la guilde : le même ordre que le tri du jeu
for _, n in ipairs({ 0, 1, 2, 31, 32, 33, 64, 65, 1000 }) do
  local a, b = {}, {}
  for i = 1, n do a[i] = (i * 7919) % 100003; b[i] = a[i] end
  table.sort(a); ns._AHSortSlow(b, function(x, y) return x < y end, function() end)
  local same = #a == #b; for i = 1, n do same = same and a[i] == b[i] end
  check("tri de " .. n, same)
end
print(fails == 0 and "HÔTEL DES VENTES SANS SACCADE : OK" or ("HÔTEL DES VENTES SANS SACCADE : " .. fails .. " défaut(s)"))
if fails > 0 then os.exit(1) end
