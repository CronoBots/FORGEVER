-- Hôtel des ventes, achats depuis la fenêtre FORGEVER (lot C2) : tes propres enchères hors du « prix le plus bas »,
-- objets à suffixe proposés, clic sur une amélioration ou un souhait = l'objet prêt à l'achat (jamais acheté sans tes
-- clics), fourchette de niveau, plusieurs emplacements, prix maximum libre, tris.
-- (Faux hôtel des ventes repris de test_ahtab.lua)
-- le jeu (événements) et note chaque demande : rien ne part sans un clic, et un clic ne fait qu'une chose.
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
bags({ { id = 2589, n = 20 } })
MARKET = {
  -- Étoffe : ta propre offre est la moins chère (40), les autres vendent à 50
  ["2589:0:0"] = { { p = 40, n = 5, id = 11, own = true }, { p = 50, n = 20, id = 12, by = "Zoé" } },
  -- Minerai : tu es le seul vendeur
  ["2770:0:0"] = { { p = 3, n = 10, id = 21, own = true } },
  ["6522:0:0"] = { { p = 400, n = 10, id = 41 } },
  -- Brutaliseur : l'objet de base et la variante « du singe »
  ["15267:0:0"] = { { p = 20000, n = 1, id = 30 } },
  ["15267:0:77"] = { { p = 30000, n = 1, id = 31, link = SINGE }, { p = 45000, n = 1, id = 32, link = SINGE, by = "Zoé" } },
}
FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
local S, P = ns._AHPanelState, WFOAuctionPanel

---------------------------------------------------------------------------
-- Tes propres enchères ne font pas le prix le plus bas
---------------------------------------------------------------------------
ns:ScanAH(); RunTimers(); RunTimers()
local d = ns:AHData()
check("lecture : l'étoffe relue (une des tiennes dedans), prix des autres vendeurs gardé", d.prices[2589] and d.prices[2589].p == 50 and not d.prices[2589].own)
check("minerai vendu par toi seul : plus de prix", d.prices[2770] == nil)
check("poisson sans enchère à toi : prix tel quel, pas relu", d.prices[6522] and d.prices[6522].p == 400)
check("seuls les objets avec une de tes enchères sont relus", sent("offers") == 2)
check("rien n'est acheté ni posté", acts() == 0)
-- Prix lu en passant (une fiche ouverte) : ta propre offre n'y compte pas non plus
d.reagents = {}
C_AuctionHouse.SendSearchQuery(key(2589)); RunTimers()
check("fiche de l'étoffe lue : 50, pas ta propre offre à 40", ns.AHReagent(d, 2589) == 50)

---------------------------------------------------------------------------
-- Objets à suffixe : la variante « du singe » est proposée comme amélioration
---------------------------------------------------------------------------
ns.db.ahSuffix = { [12721] = 77 }
check("suffixe 77 ↔ bonus 12721", ns._AHBonusFor(77) == 12721 and ns.AHVariantLink(15267, 77, 60) == "item:15267::::::::60::::1:12721")
ns.db.ahSuffix = { [12721] = 77, [12725] = 81 }
check("bonus d'un suffixe jamais vu, d'après l'écart constant", ns._AHBonusFor(90) == 12734)
local realWear, realGain = ns.CanWear, ns.UpgradeGain
ns.CanWear = function(_, it, maxLevel) return it.req <= (maxLevel or 60) end
ns._noRawFilter = true -- (une masse pour un chasseur : le tri sur la ligne brute l'écarterait)
ns.UpgradeGain = function(_, k)
  if k == "item:15267::::::::60::::1:12721" then return 9, 12, "Deux mains" end
  if k == "wfo:15267" then return 2, 3, "Deux mains" end
end
local ups = ns:AHUpgrades()
local base, singe
for _, x in ipairs(ups) do if x.id == 15267 and not x.suf then base = x elseif x.id == 15267 and x.suf == 77 then singe = x end end
check("la variante « du singe » est proposée, avec son prix et son gain", singe and singe.price == 30000 and singe.gain == 9 and singe.link:find("12721", 1, true))
check("l'objet de base aussi, à son prix", base and base.price == 20000 and base.gain == 2)
check("la variante passe en tête (plus gros gain)", ups[1] == singe)
-- Niveau requis : le Brutaliseur demande le niveau 58
check("fourchette de niveau : rien au-delà du maximum choisi", #ns:AHUpgrades({ maxLevel = 50 }) == 0)

---------------------------------------------------------------------------
-- Page « Hôtel des ventes » de la fenêtre : filtres, tris, clic = prêt à l'achat
---------------------------------------------------------------------------
local H = WFOHubFrame
ns:ShowHub("ah"); H = WFOHubFrame
local function shown()
  local t = {}
  for _, r in ipairs(H.list or {}) do if not r.header and r.id then t[#t + 1] = r end end
  return t
end
local rows = shown()
check("page : les deux Brutaliseurs listés", #rows == 2)
check("hôtel des ventes ouvert : chaque ligne se clique pour l'achat", rows[1].onClick ~= nil)
-- Tri par prix, puis ordre inversé
ns.db.ahSort = "price"; ns:ShowHub("ah"); rows = shown()
check("tri par prix : le moins cher d'abord", rows[1].id == 15267 and not rows[1].key)
ns.db.ahSortRev = true; ns:ShowHub("ah"); rows = shown()
check("ordre inversé : le plus cher d'abord", rows[1].key == "ah:15267:77")
ns.db.ahSort, ns.db.ahSortRev = nil, nil
-- Prix maximum libre : 2,5 po
ns.db.ahBudget = 2.5; ns:ShowHub("ah"); rows = shown()
local cheapOnly = true
for _, r in ipairs(rows) do if r.key == "ah:15267:77" then cheapOnly = false end end
check("prix maximum 2,5 po : la variante à 3 po n'y est plus", cheapOnly and #rows >= 1)
ns.db.ahBudget = nil
-- Coût réel : le prix, moins ce que le marchand en redonne ; dit sur la ligne, triable, et coupable
do
  local realSell = ns.VendorSellPrice
  local SELL = 4000
  ns.VendorSellPrice = function(_, id) if id == 15267 then return SELL end end
  check("coût réel : prix moins la revente", ns._AHRealCost({ id = 15267, price = 20000 }) == 16000 and select(2, ns._AHRealCost({ id = 15267, price = 20000 })) == 4000)
  check("… jamais négatif", ns._AHRealCost({ id = 15267, price = 3000 }) == 0)
  check("… revente pas connue ou prix absent : rien", ns._AHRealCost({ id = 1, price = 20000 }) == nil and ns._AHRealCost({ id = 15267 }) == nil and ns._AHRealCost(nil) == nil)
  ns.db.ahSort = "real"; ns:ShowHub("ah"); rows = shown()
  check("tri par coût réel : le moins cher d'abord", rows[1].id == 15267 and not rows[1].key and rows[1].realCost == 16000 and rows[2].realCost == 26000, rows[1].realCost)
  check("… dit sur la ligne", rows[1].sub:find("coût réel " .. ns.MoneyText(16000), 1, true) ~= nil, rows[1].sub)
  check("… et expliqué au survol", table.concat(rows[1].tipLines, " "):find(ns.MoneyText(4000), 1, true) ~= nil)
  ns.db.ahNoRealCost = true; ns:ShowHub("ah"); rows = shown()
  check("coupé : plus sur la ligne, le tri reste juste", rows[1].realCost == nil and not rows[1].sub:find("coût réel", 1, true) and not rows[1].key)
  ns.db.ahNoRealCost = nil
  SELL = nil; ns:ShowHub("ah"); rows = shown()
  check("revente pas connue : la ligne ne dit rien, classée à son prix", rows[1].realCost == nil and not rows[1].sub:find("coût réel", 1, true) and not rows[1].key)
  ns.db.ahSort = nil
  ns.VendorSellPrice = realSell
end
-- Gain minimum (en % du score) : la variante gagne 12 %, l'objet de base 3 %
do
  local F = ns._AHHubFilters
  F.minPct = 10; ns:ShowHub("ah"); rows = shown()
  check("gain minimum 10 % : seule la variante reste", #rows == 1 and rows[1].key == "ah:15267:77", #rows)
  F.minPct = 20; ns:ShowHub("ah"); rows = shown()
  local head
  for _, r in ipairs(H.list or {}) do if r.header and tostring(r.header):find("Rien avec tes filtres", 1, true) then head = true end end
  check("gain minimum trop haut : tout est montré, et l'en-tête le dit", #rows == 2 and head)
  F.minPct = nil; ns:ShowHub("ah"); rows = shown()
  check("filtre retiré : les deux reviennent", #rows == 2)
end
-- Plusieurs emplacements à la fois
ns._AHHubFilters.slots = { INVTYPE_HEAD = true, weapon = true }; ns:ShowHub("ah")
check("emplacements Tête + Armes : l'arme y est", #shown() == 2)
ns._AHHubFilters.slots = { INVTYPE_HEAD = true, INVTYPE_FEET = true }; ns:ShowHub("ah")
local none = false
for _, r in ipairs(H.list or {}) do if r.header and tostring(r.header):find("Rien avec tes filtres", 1, true) then none = true end end
check("emplacements Tête + Pieds : rien, et l'en-tête le dit", none)
ns._AHHubFilters.slots = {}
-- Fourchette de niveau requis 50-55 : le Brutaliseur (niveau 58) n'y est pas
ns._AHHubFilters.lo, ns._AHHubFilters.hi = 50, 55; ns:ShowHub("ah")
check("niveaux 50 à 55 : rien", #shown() == 0)
ns._AHHubFilters.lo, ns._AHHubFilters.hi = 58, 60; ns:ShowHub("ah")
check("niveaux 58 à 60 : les deux Brutaliseurs", #shown() == 2)
ns._AHHubFilters.lo, ns._AHHubFilters.hi = nil, nil
-- Clic sur la variante : elle est cherchée et choisie dans l'onglet FORGEVER, rien n'est acheté
ns:ShowHub("ah"); rows = shown()
local before = acts()
local v
for _, r in ipairs(rows) do if r.key == "ah:15267:77" then v = r end end
v.onClick(); RunTimers()
check("clic : onglet FORGEVER ouvert, vue Acheter, la variante « du singe » choisie", P:IsShown() and S.view == "buy" and S.sel and S.sel.id == 15267 and S.sel.key.itemSuffix == 77)
check("clic : rien n'est acheté", acts() == before)
CLOCK = CLOCK + 1; P.form.main._scripts.OnClick(P.form.main, "LeftButton"); RunTimers()
check("premier clic sur « Acheter » : à confirmer, rien d'acheté", S.phase == "confirm" and sent("bid") == 0)
CLOCK = CLOCK + 1; P.form.main._scripts.OnClick(P.form.main, "LeftButton"); RunTimers()
check("second clic : un seul achat, l'offre la moins chère", sent("bid") == 1 and last("bid")[3] == 30000)
-- Souhait : même clic
ns:Wishlist()[15267] = true
ns:ShowHub("wish")
local w
for _, r in ipairs(H.list or {}) do if r.id == 15267 then w = r end end
check("liste de souhaits : prix de l'HV et clic pour l'achat", w and w.onClick ~= nil and tostring(w.sub):find("HV", 1, true))
w.onClick(); RunTimers()
check("souhait cliqué : l'objet de base choisi", S.sel and S.sel.id == 15267 and S.sel.key.itemSuffix == 0)
-- Hôtel des ventes fermé : pas de clic d'achat, un mot à l'écran
AuctionHouseFrame._shown = false
ns:ShowHub("wish")
for _, r in ipairs(H.list or {}) do if r.id == 15267 then w = r end end
check("hôtel des ventes fermé : la ligne garde son clic habituel", w.onClick == nil)
check("achat demandé HV fermée : refusé, avec un mot", ns._AHBuyClick(15267) == false)
ns.CanWear, ns.UpgradeGain = realWear, realGain

if fails > 0 then print(fails .. " ÉCHEC(S)") os.exit(1) end
print("HV ACHAT OK")
