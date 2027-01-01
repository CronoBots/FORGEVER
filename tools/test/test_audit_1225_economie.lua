-- Audit du 25/12/2026, économie : ventes partielles, ton propre prix, lectures interrompues, paliers d'offres trop vieux,
-- hôtel des ventes neutre, prix maximum, recherche pendant une lecture, vente en combat, composant à temps de recharge.
-- Un faux serveur répond comme le jeu (événements) et note chaque demande.
dofile("tools/test/wowmock.lua")
local FRAMES, make = {}, CreateFrame
function CreateFrame(...) local f = make(...); FRAMES[#FRAMES + 1] = f return f end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

---------------------------------------------------------------------------
-- Faux jeu
---------------------------------------------------------------------------
local CLOCK = 1000
function GetTime() return CLOCK end
GOLD = 500000
function GetMoney() return GOLD end
local ITEMS = { -- nom, qualité, vente marchand, vendu à l'unité
  [2589] = { "Étoffe de lin", 1, 13, true }, [2770] = { "Minerai de cuivre", 1, 5, true }, [2447] = { "Pacifique", 1, 10, true },
  [15267] = { "Brutaliseur", 2, 12000, false }, [6522] = { "Poisson difforme", 1, 500, true }, [7005] = { "Couteau à dépecer", 1, 82, false },
}
GetItemInfo = function(x)
  local id = tonumber(x) or tonumber(tostring(x):match("item:(%d+)"))
  local i = ITEMS[id]
  if i then return i[1], "|cffffffff|Hitem:" .. id .. "|h[" .. i[1] .. "]|h|r", i[2], 10, 1, "", "", 20, "", "icon" .. id, i[3], 0, 0 end
end
C_Item.GetItemInfo = GetItemInfo
local function link(id, name, tail) return "|cffffffff|Hitem:" .. id .. (tail or "::::::::60") .. "|h[" .. (name or ITEMS[id][1]) .. "]|h|r" end
local SINGE = link(15267, "Brutaliseur du singe", "::::::::60:1485::1:1:12721")
local CONTENT = {}
local function bags(list) CONTENT = list end
C_Container.GetContainerNumSlots = function(b) return b == 0 and 16 or 0 end
C_Container.GetContainerItemInfo = function(b, s)
  local x = b == 0 and CONTENT[s]
  if x then return { hyperlink = x.link or link(x.id), itemID = x.id, stackCount = x.n or 1, isBound = x.bound or false, quality = ITEMS[x.id][2], iconFileID = "icon" .. x.id } end
end
ItemLocation = { CreateFromBagAndSlot = function(_, b, s) return { b = b, s = s } end }
local LOG = {}
local function sent(name) local n = 0; for _, l in ipairs(LOG) do if l[1] == name then n = n + 1 end end return n end
local function last(name) for i = #LOG, 1, -1 do if LOG[i][1] == name then return LOG[i] end end end
local function note(...) LOG[#LOG + 1] = { ... } end
local function key(id, lvl, suf) return { itemID = id, itemLevel = lvl or 0, itemSuffix = suf or 0, battlePetSpeciesID = 0 } end
local function later(...) local a = { ... }; C_Timer.After(0.05, function() FireEvent(table.unpack(a)) end) end
-- Les offres en vente, par objet (« id:niveau:suffixe ») ; la liste du jeu s'en déduit
local MARKET, OWNED, BROWSE = {}, {}, {}
local function kt(k) return k.itemID .. ":" .. (k.itemLevel or 0) .. ":" .. (k.itemSuffix or 0) end
local function rowOf(k)
  local l = MARKET[kt(k)]
  if not l or #l == 0 then return nil end
  local low, n, own = math.huge, 0, false
  for _, o in ipairs(l) do low = math.min(low, o.p); n = n + o.n; own = own or o.own or false end
  return { itemKey = k, minPrice = low, totalQuantity = n, containsOwnerItem = own }
end
local READY, WARN, RISE, GONE = true, false, 0, false
C_AuctionHouse = {
  IsThrottledMessageSystemReady = function() return READY end,
  SendBrowseQuery = function(q)
    note("browse", q); BROWSE = {}
    for k in pairs(MARKET) do
      local id, lvl, suf = k:match("(%d+):(%d+):(%d+)")
      local r = rowOf(key(tonumber(id), tonumber(lvl), tonumber(suf)))
      if r and (q.searchString == "" or ITEMS[tonumber(id)][1]:lower():find(q.searchString:lower(), 1, true)) then BROWSE[#BROWSE + 1] = r end
    end
    table.sort(BROWSE, function(a, b) return a.minPrice < b.minPrice end)
    later("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
  end,
  SearchForItemKeys = function(keys) note("keys", #keys); BROWSE = {}; for _, k in ipairs(keys) do BROWSE[#BROWSE + 1] = rowOf(k) end later("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") end,
  GetBrowseResults = function() return BROWSE end, HasFullBrowseResults = function() return true end, RequestMoreBrowseResults = function() end,
  SendSearchQuery = function(k)
    note("offers", kt(k))
    if ITEMS[k.itemID][4] then later("COMMODITY_SEARCH_RESULTS_UPDATED", k.itemID) else later("ITEM_SEARCH_RESULTS_UPDATED", k) end
  end,
  GetNumCommoditySearchResults = function(id) return #(MARKET[id .. ":0:0"] or {}) end,
  GetCommoditySearchResultInfo = function(id, i) local o = MARKET[id .. ":0:0"][i]; return { itemID = id, quantity = o.n, unitPrice = o.p, auctionID = o.id or i, owners = { o.by or "Bob" }, totalNumberOfOwners = 1, containsOwnerItem = o.own or false, numOwnerItems = o.own and o.n or 0 } end,
  GetNumItemSearchResults = function(k) return #(MARKET[kt(k)] or {}) end,
  GetItemSearchResultInfo = function(k, i) local o = MARKET[kt(k)][i]; return { itemKey = k, quantity = o.n, buyoutAmount = o.p, auctionID = o.id or i, owners = { o.by or "Bob" }, containsOwnerItem = o.own or false, itemLink = o.link } end,
  GetItemKeyInfo = function(k) local i = ITEMS[k.itemID]; return i and { itemID = k.itemID, itemName = i[1] .. (k.itemSuffix == 77 and " du singe" or ""), iconFileID = "icon" .. k.itemID, quality = i[2], isCommodity = i[4], isEquipment = not i[4] } end,
  MakeItemKey = key,
  IsSellItemValid = function(loc) return CONTENT[loc.s] ~= nil and CONTENT[loc.s].id ~= 7005 end,
  GetItemKeyFromItem = function(loc) local x = CONTENT[loc.s]; return x and key(x.id, 0, x.suf) end,
  GetItemCommodityStatus = function(loc) return ITEMS[CONTENT[loc.s].id][4] and 2 or 1 end,
  SupportsCopperValues = function() return true end,
  CalculateCommodityDeposit = function(_, d, q) return d * q end, CalculateItemDeposit = function(_, d) return d * 100 end,
  PostCommodity = function(loc, d, q, p) note("post", CONTENT[loc.s].id, d, q, p); if WARN then later("AUCTION_HOUSE_POST_WARNING"); return true end later("AUCTION_HOUSE_AUCTION_CREATED", 1) return false end,
  PostItem = function(loc, d, q, bid, buy) note("post", CONTENT[loc.s].id, d, q, buy, bid); later("AUCTION_HOUSE_AUCTION_CREATED", 1) return false end,
  ConfirmPostCommodity = function(loc, d, q, p) note("confirmpost", CONTENT[loc.s].id, d, q, p); later("AUCTION_HOUSE_AUCTION_CREATED", 1) end,
  ConfirmPostItem = function() note("confirmpost") end,
  StartCommoditiesPurchase = function(id, q, u)
    note("start", id, q, u)
    if GONE then later("COMMODITY_PRICE_UNAVAILABLE") return end
    local cost, left = 0, q
    for _, o in ipairs(MARKET[id .. ":0:0"]) do local n = math.min(left, o.own and 0 or o.n); cost, left = cost + n * (o.p + RISE), left - n end
    later("COMMODITY_PRICE_UPDATED", cost / q, cost)
  end,
  ConfirmCommoditiesPurchase = function(id, q) note("buy", id, q); later("COMMODITY_PURCHASE_SUCCEEDED") end,
  CancelCommoditiesPurchase = function() note("drop") end, GetQuoteDurationRemaining = function() return 15 end,
  PlaceBid = function(id, p) note("bid", id, p); later("AUCTION_HOUSE_PURCHASE_COMPLETED", id) end,
  QueryOwnedAuctions = function() note("owned"); later("OWNED_AUCTIONS_UPDATED") end,
  GetNumOwnedAuctions = function() return #OWNED end, GetOwnedAuctionInfo = function(i) return OWNED[i] end,
  GetCancelCost = function(id) return id == 903 and 250 or 0 end, CanCancelAuction = function() return true end,
  CancelAuction = function(id) note("cancel", id); for i, a in ipairs(OWNED) do if a.auctionID == id then table.remove(OWNED, i) break end end later("AUCTION_CANCELED", id) end,
}
-- Actions que le jeu réserve à un vrai clic
local function acts() return sent("post") + sent("confirmpost") + sent("start") + sent("buy") + sent("bid") + sent("cancel") end

-- Suivi des achats : le jeu prévient l'addon après l'appel (hooksecurefunc)
function hooksecurefunc(t, name, fn)
  if type(t) == "string" then t, name, fn = _G, t, name end
  local old = t[name]
  t[name] = function(...) local r = table.pack(old(...)); fn(...); return table.unpack(r, 1, r.n) end
end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true
bags({ { id = 2589, n = 20 }, { id = 2589, n = 20 }, { id = 15267, link = SINGE, suf = 77 }, { id = 6522, n = 5 }, { id = 2447, n = 3, bound = true }, { id = 7005 } })
MARKET = {
  ["2589:0:0"] = { { p = 50, n = 20, id = 11 }, { p = 52, n = 100, id = 12, by = "Zoé" } },
  ["2770:0:0"] = { { p = 3, n = 10, id = 21 }, { p = 4, n = 20, id = 22 }, { p = 40, n = 500, id = 23 } },
  ["15267:0:77"] = { { p = 30000, n = 1, id = 31, link = SINGE }, { p = 45000, n = 1, id = 32, link = SINGE, by = "Zoé" } },
  ["6522:0:0"] = { { p = 400, n = 10, id = 41 } },
}
FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
local S, P, tab = ns._AHPanelState, WFOAuctionPanel, WFOAuctionTab
local DAY = 86400
local function reset() ns.db.ah = {}; MARKET = {}; for i = #LOG, 1, -1 do LOG[i] = nil end end
local function plain(x) return (tostring(x or ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- Les cadres vivent : une demande qui attend repart
local function tick() for _, f in ipairs(FRAMES) do local u = f._scripts and f._scripts.OnUpdate; if u and f:IsShown() then pcall(u, f, 0.1) end end RunTimers() end
local function size(t) local n = 0; for _ in pairs(t) do n = n + 1 end return n end

-- Ton propre prix n'est pas celui du marché
reset(); MARKET["2589:0:0"] = { { p = 40, n = 5, own = true, id = 1 }, { p = 90, n = 20, id = 2 } }
ns:AHAskOffers(key(2589), true); RunTimers()
ns:AHLookKeys({ key(2589) }, function() end); RunTimers()
check("recherche groupée : le prix des autres reste, pas le tien", ns:AHPrice(2589) == 90)
reset(); MARKET["6522:0:0"] = { { p = 99999, n = 5, own = true, id = 1 } }
ns:AHSearchName("Poisson", function() end); RunTimers()
check("seul vendeur, trouvé par une recherche : pas de prix", ns:AHPrice(6522) == nil)
reset(); MARKET["6522:0:0"] = { { p = 99999, n = 5, own = true, id = 1 } }; MARKET["2589:0:0"] = { { p = 40, n = 5, own = true, id = 1 }, { p = 90, n = 20, id = 2 } }
ns:ScanAH(); RunTimers(); tick(); tick()
local d = ns:AHData()
check("seul vendeur, après une lecture : ni prix ni historique", ns:AHPrice(6522) == nil and d.hist[6522] == nil)
check("les autres vendent aussi : leur prix dans l'historique du jour", ns:AHPrice(2589) == 90 and tostring(d.hist[2589]):match(":(%d+)$") == "90")

-- Lecture interrompue : rien n'est perdu, rien n'est rajeuni
for _, age in ipairs({ 2 * DAY, DAY / 2 }) do
  reset(); d = ns:AHData()
  for i = 1, 100 do d.prices[100000 + i] = { p = 500, n = 1 } end
  d.prices[2770] = { p = 7, n = 1 }
  local old = time() - age
  d.n, d.t, d.fullT = 101, old, old
  MARKET["2589:0:0"] = { { p = 90, n = 20, id = 2 } }; MARKET["2770:0:0"] = { { p = 3, n = 5, id = 3, own = true } }
  local full = C_AuctionHouse.HasFullBrowseResults
  C_AuctionHouse.HasFullBrowseResults = function() return false end
  ns:ScanAH(); RunTimers()
  FireEvent("AUCTION_HOUSE_CLOSED"); RunTimers()
  C_AuctionHouse.HasFullBrowseResults = full
  local p, t = ns:AHPriceInfo(100001)
  local q, u = ns:AHPriceInfo(2589)
  local tag = " (dernière lecture il y a " .. age / DAY .. " j)"
  check("lecture coupée : les prix d'avant restent, à leur date" .. tag, size(ns._AHCol(d.prices)) == 102 and p == 500 and t == old and d.n == 101 and d.fullT == old)
  check("lecture coupée : ce qui a été lu est daté de maintenant" .. tag, q == 90 and time() - u < 5 and tostring(d.hist[2589]):find(":90"))
  check("lecture coupée : un vieux prix n'entre pas dans la journée" .. tag, d.hist[100001] == nil)
  check("lecture coupée : ton propre prix ne remplace pas celui d'avant" .. tag, ns:AHPrice(2770) == 7)
  FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
end
reset(); MARKET["2589:0:0"] = { { p = 90, n = 20, id = 2 } }
ns:ScanAH(); RunTimers()
d = ns:AHData()
check("lecture complète : datée de maintenant", d.n == 1 and time() - d.fullT < 5 and time() - d.t < 5 and ns.ahStatus:find("terminée"))

-- Hôtel des ventes neutre
do
  reset()
  local where = 1446
  C_Map.GetBestMapForUnit = function() return where end
  C_Map.GetMapInfo = function() return { parentMapID = 947 } end
  local home = ns:AHData(true)
  home.deals = { t = 1, list = {} }
  FireEvent("AUCTION_HOUSE_CLOSED"); FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
  local far = ns:AHData()
  MARKET["15267:0:0"] = { { p = 100, n = 1, id = 31 } }
  local full = C_AuctionHouse.HasFullBrowseResults
  C_AuctionHouse.HasFullBrowseResults = function() return false end
  ns:ScanAH(); RunTimers(); FireEvent("AUCTION_HOUSE_CLOSED"); RunTimers()
  C_AuctionHouse.HasFullBrowseResults = full
  check("fermé pendant une lecture : les bonnes affaires du camp restent", far ~= home and #home.deals.list == 0 and home.deals.t == 1)
  check("celles de l'hôtel des ventes neutre sont rangées chez lui", far.deals and #far.deals.list == 1 and far.deals.list[1].id == 15267)
  local r = ns:MyInventory(); r.ah, r.sales, home.sold = {}, {}, nil
  FireEvent("AUCTION_HOUSE_SHOW"); ns:NotePosted(77, { id = 15267, n = 1, p = 100000, dur = 3 }); FireEvent("AUCTION_HOUSE_CLOSED")
  where = 1454
  ns:HearSale(77, "x"); RunTimers()
  check("vendu à l'hôtel des ventes neutre, annoncé en ville : 15 % de commission", home.sold and home.sold[1].a == 85000)
  FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
  ns:NotePosted(78, { id = 15267, n = 1, p = 100000, dur = 3 }); ns:HearSale(78, "x"); RunTimers()
  check("vendu à celui de ton camp : 5 %", home.sold[1].a == 95000)
end

-- Vente partielle d'une pile
do
  reset(); d = ns:AHData(true)
  local r = ns:MyInventory(); r.ah, r.sales, r.invSeen = {}, {}, nil
  ns._AHNoteBuy({ id = 2589, n = 20, p = 1000 })
  ns:NotePosted(500, { id = 2589, n = 20, p = 100, dur = 3 }); r.ah[1][6] = "Étoffe de lin"
  d.posts = { [2589] = { { t = time(), p = 100, n = 20 } } }
  C_Item.GetItemNameByID = function(id) return ITEMS[id] and ITEMS[id][1] end
  ns:HearSale(500, "Étoffe de lin"); RunTimers()
  local kind = "seller_temp_invoice"
  GetInboxNumItems = function() return 1 end
  GetInboxHeaderInfo = function() return nil, nil, "HV", "", 0, 0, 30 end
  GetInboxInvoiceInfo = function() return kind, "Étoffe de lin", "Bob", 500, 500, 0, 25, 60, nil, nil, 5 end
  ns:ScanSaleMail()
  local p = ns:AHPortfolio(30).rows[1]
  check("courrier provisoire pour 5 sur 20 : 5 revendus, un gain, 15 à revendre", p.sold == 5 and p.gain == 225 and p.left == 15)
  check("vente en route : 5 exemplaires", r.sales[1].n == 5)
  d.sold[1].n, d.sold[1].a = 20, 1900
  kind = "seller"; ns:ScanSaleMail()
  p = ns:AHPortfolio(30).rows[1]
  check("courrier définitif : la quantité est corrigée aussi", #d.sold == 1 and p.sold == 5 and p.gain == 225 and p.left == 15)
  GetInboxNumItems = function() return 0 end
end

-- Lot du jour
do
  reset(); d = ns:AHData()
  d.prices[2770], d.prices[15267] = { p = 100, n = 500 }, { p = 60000, n = 20 }
  d.t = time(); d.fullT = d.t
  d.hist = { [15267] = (math.floor(time() / DAY) - 2) .. ":60000" }
  ns.db.crafts = { [15267] = { n = "B", p = "Forge", m = 1, r = { [2770] = 20 }, by = { [ns.charKey] = true }, t = time() } }
  local function lot() local b = ns:CraftBatch({ { key = 15267, r = ns.db.crafts[15267], cost = ns:RecipeCost(15267) } }, nil); return b and b.rows[1].n end
  check("sans paliers : la moitié de ce qui est en vente", lot() == 10)
  d.depth = { [2770] = (time() - 12 * DAY) .. "|5000:3000" }
  check("paliers plus vieux que la lecture : le prix du jour", lot() == 10 and ns:AHDepth(2770) == nil)
  d.depth = { [15267] = (time() - 12 * DAY) .. "|60000:2" }
  check("quantité en vente : celle du jour", lot() == 10)
  d.depth = { [2770] = time() .. "|100:10,900:3000" }
  check("paliers lus depuis : ils comptent", ns:AHDepth(2770) ~= nil and ns:AHQuantityCost(2770, 20, 100) == 10000)
  -- Composant à temps de recharge : barre d'arcanite
  d.depth = nil
  local AR, TH, CR = 12360, 12359, 12363
  d.prices[AR], d.prices[TH], d.prices[CR], d.prices[99001] = { p = 500000, n = 40 }, { p = 10000, n = 40 }, { p = 50000, n = 40 }, { p = 3000000, n = 40 }
  local by = { [ns.charKey] = true }
  ns.db.crafts = { [AR] = { n = "Arcanite", p = "Alchimie", m = 1, r = { [TH] = 1, [CR] = 1 }, by = by, t = 1 }, [99001] = { n = "Lame", p = "Forge", m = 1, r = { [AR] = 10 }, by = by, t = 1 },
    [2589] = { n = "Lin", p = "Couture", m = 1, r = { [2770] = 1 }, by = by, t = 1 }, [99002] = { n = "Sac", p = "Couture", m = 1, r = { [2589] = 1 }, by = by, t = 1 } }
  local c = ns:RecipeCost(99001)
  check("arcanite : comptée au prix d'achat, pas fabriquée dix fois", c.total == 5000000 and c.lines[1].cost.src == "ah" and c.lines[1].cost.craft ~= nil)
  check("le conseil le dit", ns:ComponentAdvice(c.lines[1]):find("une seule fois par temps de recharge", 1, true) and not ns:ComponentAdvice(c.lines[1]):find("reste moins cher", 1, true))
  d.prices[2589] = { p = 400, n = 5 }
  c = ns:RecipeCost(99002)
  check("composant sans recharge : toujours fabriqué s'il revient moins cher", c.total == 100 and c.lines[1].cost.src == "craft")
  local keep = ns.FrEn
  ns.FrEn = function(_, en) return en end
  local en = ns:ComponentAdvice(c.lines[1])
  ns.FrEn = keep
  check("conseil en anglais : plus de « à l'achat »", en:find("to buy, saving", 1, true) and not en:find("à l'achat", 1, true))
  check("conseil en français : inchangé", ns:ComponentAdvice(c.lines[1]):find("à l'achat, soit ", 1, true))
end

-- Onglet : prix maximum, recherche pendant une lecture, vente en combat
do
  reset(); S.f = { phi = 60 }
  if not P:IsShown() then tab._scripts.OnClick(tab) end RunTimers()
  MARKET["2589:0:0"] = { { p = 50, n = 90, id = 1 }, { p = 140, n = 10, id = 2 } }
  ns.AHTabFind("lin"); RunTimers()
  local function want(n) P.form.qty:SetText(n); P.form.qty._scripts.OnTextChanged(P.form.qty, true); RunTimers() end
  want("100")
  check("les derniers exemplaires dépassent le plafond : c'est dit", plain(P.form.note._text):find("Les derniers dépassent ton prix maximum", 1, true))
  want("90")
  check("tous sous le plafond : rien", not plain(P.form.note._text):find("prix maximum", 1, true))
  S.f = {}; READY = false
  ns.AHTabFind("lin")
  READY = true; ns:ScanAH(); RunTimers(); tick(); tick(); tick()
  check("recherche en attente quand la lecture commence : elle aboutit après", not ns:IsScanning() and S.searching == false and S.results and #S.results == 1)
  bags({ { id = 2589, n = 20 } })
  local fight, posts = true, sent("post")
  local real = ns.Restricted
  ns.Restricted = function() return fight end
  local x = ns:AHSellable()[1]
  check("mise en vente en combat : rien ne part", ns:AHPost(x, 5, 3, 100) == false and sent("post") == posts)
  S.view = "sell"; S.sel, S.phase, S.loaded, S.offers = x, false, true, {}
  P.form.gold:SetText("0"); P.form.silver:SetText("5"); P.form.copper:SetText("0"); P.form.qty:SetText("5")
  P.form.main._scripts.OnClick(P.form.main)
  check("bouton « Mettre en vente » en combat : attends la fin", sent("post") == posts and S.phase == false and plain(S.msg and (type(S.msg) == "table" and S.msg[1] or S.msg)):find("fin du combat", 1, true))
  fight = false
  check("combat fini : la vente part", ns:AHPost(x, 5, 3, 100) == true and sent("post") == posts + 1)
  ns.Restricted = real
end

print(fails == 0 and "=== AUDIT ÉCONOMIE OK ===" or ("=== " .. fails .. " ÉCHECS ==="))
if fails > 0 then os.exit(1) end
