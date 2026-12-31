-- Onglet FORGEVER de l'hôtel des ventes : vendre, acheter, bonnes affaires, mes enchères. Un faux serveur répond comme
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
bags({ { id = 2589, n = 20 }, { id = 2589, n = 20 }, { id = 15267, link = SINGE, suf = 77 }, { id = 6522, n = 5 }, { id = 2447, n = 3, bound = true }, { id = 7005 } })
MARKET = {
  ["2589:0:0"] = { { p = 50, n = 20, id = 11 }, { p = 52, n = 100, id = 12, by = "Zoé" } },
  ["2770:0:0"] = { { p = 3, n = 10, id = 21 }, { p = 4, n = 20, id = 22 }, { p = 40, n = 500, id = 23 } },
  ["15267:0:77"] = { { p = 30000, n = 1, id = 31, link = SINGE }, { p = 45000, n = 1, id = 32, link = SINGE, by = "Zoé" } },
  ["6522:0:0"] = { { p = 400, n = 10, id = 41 } },
}
FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
local S, P, tab = ns._AHPanelState, WFOAuctionPanel, WFOAuctionTab
check("onglet posé, panneau fermé, rien demandé au jeu", tab and P and not P:IsShown() and #LOG == 0)
local function press(b) CLOCK = CLOCK + 1; b._scripts.OnClick(b, "LeftButton") end -- (un vrai clic, pas un double-clic)
local function click(b) press(b); RunTimers() end
local function rows() local t = {}; for _, b in ipairs(P.left.rows) do if b:IsShown() and b.e then t[#t + 1] = b end end return t end
local function find(name) for _, b in ipairs(rows()) do if not b.e.head and tostring(b.name._text):find(name, 1, true) then return b end end end
local function head(name) for _, b in ipairs(rows()) do if b.e.head and b.e.head:find(name, 1, true) then return b end end end
local function typed(e, v) e:SetText(tostring(v)); e._scripts.OnTextChanged(e, true); RunTimers() end
local function priceShown() local f = P.form; return f.gold:Num() * 10000 + f.silver:Num() * 100 + f.copper:Num() end

---------------------------------------------------------------------------
-- Vendre
---------------------------------------------------------------------------
tab._scripts.OnClick(tab); RunTimers()
check("un clic sur l'onglet : la vue Vendre, les prix de tout le sac en une seule demande", P:IsShown() and S.view == "sell" and sent("keys") == 1 and last("keys")[2] == 3 and sent("browse") == 0)
check("sacs : l'objet lié et l'objet refusé par le jeu n'y sont pas", #S.bag == 3 and not find("Pacifique") and not find("Couteau"))
check("le poisson va chez le marchand (500 contre 400 à l'HV)", head("marchand en donne autant") and find("Poisson").right2._text == "au marchand")
check("la variante « du singe » a son prix à elle", find("du singe") and ns:AHPriceInfo(15267, SINGE) == 30000)
click(find("Étoffe"))
check("étoffe choisie : 40 exemplaires, au prix le plus bas", P.form.qty:Num() == 40 and priceShown() == 50 and S.why == "low")
check("conseil : même prix, inutile de baisser", P.form.note._text:find("inutile de baisser", 1, true) ~= nil)
check("total, commission de 5 % et dépôt affichés", P.form.total._text:find(ns.MoneyText(2000), 1, true) and P.form.total._text:find(ns.MoneyText(1900), 1, true) and P.form.total._text:find(ns.MoneyText(120), 1, true))
check("rien n'est parti tout seul", acts() == 0)
click(P.offers.rows[2])
check("clic sur une offre : son prix est repris", priceShown() == 52)
typed(P.form.copper, 10)
check("prix sous celui du marchand : prévenu", P.form.note._text:find("Le marchand en donne", 1, true) ~= nil)
-- Prix en rouge : une question avant de mettre en vente (protection d'Auctionator, 12/12/2026)
do
  local realAsk, asked = ns.Ask, nil
  ns.Ask = function(o) asked = o end
  typed(P.form.qty, 5)
  press(P.form.main)
  check("prix sous le marchand : une question, rien de posté", asked ~= nil and sent("post") == 0 and tostring(asked.text):find("Le marchand en donne", 1, true) ~= nil)
  ns.Ask = realAsk
end
typed(P.form.copper, 50); typed(P.form.qty, 99)
check("plus que ce que tu as : bouton éteint", P.form.main.disabled and P.form.note._text:find("Tu n'en as que 40", 1, true) ~= nil)
typed(P.form.qty, 30)
bags({ { id = 2589, n = 10 }, { id = 15267, link = SINGE, suf = 77 }, { id = 6522, n = 5 } })
click(P.form.main)
check("sacs changés entre-temps : rien n'est posté", sent("post") == 0 and P.form.note._text:find("plus dans tes sacs", 1, true))
bags({ { id = 2589, n = 20 }, { id = 2589, n = 20 }, { id = 15267, link = SINGE, suf = 77 }, { id = 6522, n = 5 } })
press(P.form.main)
local l = last("post")
check("un clic = une mise en vente (30 à 50 pc, 24 h)", sent("post") == 1 and l[2] == 2589 and l[3] == 3 and l[4] == 30 and l[5] == 50)
press(P.form.main)
check("second clic pendant l'envoi : ignoré", sent("post") == 1)
bags({ { id = 2589, n = 10 }, { id = 15267, link = SINGE, suf = 77 }, { id = 6522, n = 5 } })
RunTimers()
check("posté : le reste du même objet est proposé", S.sel and S.sel.id == 2589 and P.form.qty:Num() == 10 and S.phase == false)
check("ta mise en vente est notée", ns:AHPosts(2589)[1].p == 50 and ns:AHPosts(2589)[1].n == 30)
-- Le jeu demande de confirmer (maintenance)
WARN = true
click(P.form.main)
check("le jeu demande une confirmation : second clic attendu, rien de confirmé tout seul", S.phase == "confirm" and sent("confirmpost") == 0 and P.form.main.text._text == "Confirmer la vente")
WARN = false
bags({ { id = 2589, n = 10 }, { id = 15267, link = SINGE, suf = 77 }, { id = 6522, n = 5 } })
press(P.form.main)
check("second clic : confirmé, une seule fois", sent("confirmpost") == 1 and last("confirmpost")[4] == 10)
bags({ { id = 15267, link = SINGE, suf = 77 }, { id = 6522, n = 5 } })
RunTimers()
check("plus d'étoffe : l'objet suivant est choisi", S.sel and S.sel.id ~= 2589)
READY = false
click(find("du singe"))
check("offres pas encore lues : impossible de vendre à l'aveugle", P.form.main.disabled and P.form.main.text._text == "Lecture des offres…")
CLOCK = CLOCK + 5; RunTimers()
check("le jeu ne répond pas : au bout de quelques secondes, c'est toi qui décides", not P.form.main.disabled)
READY = true
click(find("du singe"))
check("équipement : prix de la variante, une seule offre", priceShown() == 30000 and P.form.qty:Num() == 1 and #S.offers == 2)
-- Cacher un objet
local b = find("Poisson")
b._scripts.OnClick(b, "RightButton"); RunTimers()
check("clic droit : l'objet n'est plus proposé", not find("Poisson") and P.left.foot._text:find("1 objet caché", 1, true))
PickChoice(P.left.menu, "Objets cachés"); RunTimers()
check("« Objets cachés » le remontre", head("Objets cachés") and find("Poisson"))
b = find("Poisson"); b._scripts.OnClick(b, "RightButton"); PickChoice(P.left.menu, "Objets cachés"); RunTimers()
check("second clic droit : proposé à nouveau", find("Poisson") and not head("Objets cachés"))
-- Une petite offre bradée n'entraîne pas ton prix
check("offre bradée passée", select(2, ns:AHAdvice({ { p = 10, n = 1 }, { p = 100, n = 50 } }, 20)) == "skip")
ns:SetConfort("ahUndercut", "p5")
check("réglage « 5 % de moins »", ns:AHAdvice({ { p = 100, n = 50 } }, 20) == 95)
ns:SetConfort("ahUndercut", "same")

---------------------------------------------------------------------------
-- Bonnes affaires : trouvées par la lecture complète
---------------------------------------------------------------------------
-- (prix de quelques cuivres dans ce décor : le seuil de 10 pa est vérifié dans test_ah_prices.lua)
ns.AH_DEAL_MIN = 1
CHAT = {}
local before = sent("browse")
click(P.scan)
local deals = ns:AHDeals()
check("lecture complète : un clic, une recherche sans nom", sent("browse") == before + 1 and last("browse")[2].searchString == "")
check("affaires : le poisson (400 pour 500) et le minerai (3 pour 5) moins chers que le marchand", #deals == 2 and deals[1].id == 6522 and deals[1].g == 100 and deals[2].id == 2770 and deals[2].kind == "vendor")
check("rien n'est écrit dans la discussion", #CHAT == 0)
click(P.tabs[3])
check("vue Bonnes affaires : groupe et gain", head("Moins cher que le prix du marchand (2)") and find("Minerai") and P.tabs[3] ~= nil)
click(find("Minerai"))
check("affaire choisie : seules les offres sous le prix du marchand comptent (30, +40 pc)", S.units and S.units.n == 30 and S.units.gain == 40 and P.form.qty:Num() == 30)
-- Achat en deux clics, au prix exact
click(P.form.main)
check("premier clic : le prix exact est demandé, rien n'est acheté", sent("start") == 1 and last("start")[3] == 30 and sent("buy") == 0 and S.phase == "confirm" and S.quote.total == 110)
click(P.form.main)
check("second clic : acheté", sent("buy") == 1 and last("buy")[2] == 2770 and last("buy")[3] == 30 and S.phase == false)
-- Le prix monte entre-temps
RISE = 10
click(P.form.main)
check("prix monté : prévenu avant de payer", S.phase == "confirm" and P.form.note._text:find("le prix a monté", 1, true) and sent("buy") == 1)
typed(P.form.qty, 5)
check("quantité changée : le prix demandé est abandonné", S.phase == false and sent("drop") >= 1)
RISE, GONE = 0, true
click(P.form.main)
check("offres parties : prévenu, rien d'acheté", S.phase == false and P.form.note._text:find("viennent de changer", 1, true) and sent("buy") == 1)
GONE = false
MARKET["6522:0:0"] = {}
click(find("Poisson"))
check("affaire partie : retirée de la liste", not find("Poisson") and #ns:AHDeals() == 1)
-- Sous le prix habituel : après trois jours de lectures
local d, day = ns:AHData(), math.floor(os.time() / 86400)
d.hist = d.hist or {}
d.hist[2447] = (day - 3) .. ":4000," .. (day - 2) .. ":4200," .. (day - 1) .. ":3900"
MARKET["2447:0:0"] = { { p = 1500, n = 10, id = 51 } }
check("historique lu", ns:AHHistory(2447) == 4000)
click(P.scan)
local m
for _, x in ipairs(ns:AHDeals()) do if x.id == 2447 then m = x end end
check("bien sous le prix habituel : « market », commission comptée", m and m.kind == "market" and m.v == 4000 and m.g == 2300)

---------------------------------------------------------------------------
-- Acheter : recherche, listes
---------------------------------------------------------------------------
click(P.tabs[2])
check("vue Acheter : tes listes d'abord", S.view == "buy" and head("Tes listes") and find("Nouvelle liste"))
typed(P.left.search, "bruta")
check("recherche : une demande, un seul résultat choisi d'office", last("browse")[2].searchString == "bruta" and S.sel and S.sel.id == 15267)
check("équipement : la moins chère est choisie", S.offer and S.offer.p == 30000)
click(P.offers.rows[2])
check("ou celle que tu cliques", S.offer.p == 45000)
GOLD = 100
FireEvent("PLAYER_MONEY"); RunTimers()
check("pas assez d'or : dit", P.form.note._text:find("Pas assez d'or", 1, true))
local n0 = acts()
GOLD = 500000
FireEvent("PLAYER_MONEY"); RunTimers()
click(P.form.main)
check("premier clic : confirmation seulement", acts() == n0 and S.phase == "confirm")
P.form.main._scripts.OnClick(P.form.main); RunTimers()
check("double-clic : le second ne valide rien", acts() == n0 and S.phase == "confirm")
-- L'offre à confirmer est partie : la suivante ne s'achète pas avec ce clic-là
local keepOffers = MARKET["15267:0:77"]
MARKET["15267:0:77"] = { { p = 90000, n = 1, id = 99 } }
FireEvent("ITEM_SEARCH_RESULTS_UPDATED", key(15267, 0, 77)); RunTimers()
check("offre partie pendant la confirmation : rien à valider, et c'est dit", S.phase == false and S.offer.id == 99 and P.form.note._text:find("viennent de changer", 1, true) and P.form.main.text._text == "Acheter")
MARKET["15267:0:77"] = keepOffers
FireEvent("ITEM_SEARCH_RESULTS_UPDATED", key(15267, 0, 77)); RunTimers()
for _, r in ipairs(P.offers.rows) do if r.o and r.o.id == 32 then click(r) end end
click(P.form.main)
click(P.form.main)
check("second clic : cette enchère-là, à ce prix-là", sent("bid") == 1 and last("bid")[2] == 32 and last("bid")[3] == 45000)
-- Prix exagéré
MARKET["2447:0:0"] = { { p = 9000, n = 10, id = 52 } }
typed(P.left.search, "pacifique")
check("plus du double de son prix habituel : prévenu avant d'acheter", S.sel and S.sel.id == 2447 and P.form.note._text:find("Bien plus cher que d'habitude", 1, true) ~= nil)
-- Listes
ns.db.ahLists = { { name = "Couture", items = {} } }
typed(P.left.search, "toffe")
P.form.qty:Put(60)
PickChoice(P.form.second, "Couture"); RunTimers()
check("ajouté à la liste avec sa quantité", ns.db.ahLists[1].items[1].id == 2589 and ns.db.ahLists[1].items[1].q == 60)
typed(P.left.search, "")
local k0 = sent("keys")
click(find("Couture"))
check("liste ouverte : tous ses prix en une demande, total affiché", sent("keys") == k0 + 1 and find("Étoffe").right._text == ns.MoneyShort(50) and P.left.foot._text:find("Toute la liste", 1, true))
-- (25/12/2026) le total de la ligne, et ton or en face du total de la liste
check("liste : ce que la ligne coûte en tout", (find("Étoffe").sub._text or ""):find("en tout " .. ns.MoneyShort(60 * 50), 1, true) ~= nil, find("Étoffe").sub._text)
do
  local g = GOLD
  GOLD = 60 * 50 + 1; ns._AHSetView("buy"); RunTimers()
  check("liste : assez d'or, « tu as … »", P.left.foot._text:find("tu as ", 1, true) ~= nil, P.left.foot._text)
  GOLD = 100; ns._AHSetView("buy"); RunTimers()
  check("liste : pas assez d'or, ce qu'il manque", P.left.foot._text:find("il te manque " .. ns.MoneyShort(60 * 50 - 100), 1, true) ~= nil, P.left.foot._text)
  GOLD = g; ns._AHSetView("buy"); RunTimers()
end
-- Rappel de la liste de courses : nombre sur l'onglet, bouton du jeu sous la fenêtre, rien qui s'ouvre tout seul
do
  local realTot = ns.CraftListTotals
  ns.CraftListTotals = function() return { flat = { { id = 2589, miss = 3 }, { id = 2447, miss = 0 }, { id = 4306, miss = 2 } } } end
  local n, hint = ns._AHShopHint()
  check("rappel : deux composants manquent, comptés sur l'onglet", n == 2 and tab:GetText() == "FORGEVER · 2", tostring(n) .. " " .. tostring(tab:GetText()))
  check("rappel : bouton caché tant que notre panneau est ouvert", hint and P._shown and not hint._shown)
  click(tab); RunTimers()
  n, hint = ns._AHShopHint()
  check("panneau rangé : le bouton « Mes courses » paraît sous la fenêtre du jeu", not P._shown and hint._shown and (hint:GetText() or ""):find("Mes courses : 2 à acheter", 1, true) ~= nil, hint:GetText())
  click(hint); RunTimers()
  check("clic sur le bouton : la liste de courses ouverte dans « Acheter », bouton rangé", P._shown and S.view == "buy" and S.list and S.list.craft == true and not hint._shown)
  -- Nouvelle visite : le premier clic sur l'onglet ouvre la liste, le suivant la dernière vue
  click(tab); RunTimers()
  for _, f in ipairs(AuctionHouseFrame._hooks and AuctionHouseFrame._hooks.OnShow or {}) do f(AuctionHouseFrame) end
  local hooks = AuctionHouseFrame._scripts and AuctionHouseFrame._scripts.OnShow
  if hooks then hooks(AuctionHouseFrame) end
  RunTimers()
  S.list = nil
  click(tab); RunTimers()
  check("nouvelle visite, premier clic sur l'onglet : la liste de courses", P._shown and S.list and S.list.craft == true)
  click(tab); RunTimers(); S.list = nil
  click(tab); RunTimers()
  check("clic suivant : la dernière vue, pas la liste forcée", P._shown and S.list == nil)
  -- Liste complète, ou rappel coupé : ni nombre ni bouton
  ns.CraftListTotals = function() return { flat = { { id = 2589, miss = 0 } } } end
  click(tab); RunTimers()
  n, hint = ns._AHShopHint()
  check("rien à acheter : onglet « FORGEVER », pas de bouton", n == 0 and tab:GetText() == "FORGEVER" and not hint._shown, tab:GetText())
  ns.CraftListTotals = function() return { flat = { { id = 2589, miss = 3 } } } end
  ns:SetConfort("ahShopHint", false); RunTimers()
  n, hint = ns._AHShopHint()
  check("rappel coupé dans les Réglages : ni nombre ni bouton", n == 0 and tab:GetText() == "FORGEVER" and not hint._shown)
  ns:SetConfort("ahShopHint", true); RunTimers()
  ns.CraftListTotals = realTot
  ns._AHShopHint()
  if not P._shown then click(tab); RunTimers() end
  ns._AHSetView("buy"); typed(P.left.search, ""); click(find("Couture")); RunTimers()
end
click(find("Étoffe"))
check("objet de la liste : sa quantité est reprise", P.form.qty:Num() == 60 and P.form.total._text:find(ns.MoneyText(20 * 50 + 40 * 52), 1, true))
local txt = ns._AHListText({ name = "Raid", items = { { id = 2589, q = 60 }, { id = 15267, suf = 77, q = 1 } } })
local got = ns._AHReadList(txt)
check("liste copiée puis importée, variante comprise", got and got.name == "Raid" and #got.items == 2 and got.items[1].q == 60 and got.items[2].suf == 77)
check("texte étranger refusé", ns._AHReadList("bonjour") == nil and ns._AHReadList("FORGEVER:x:") == nil)
check("rien d'affiché n'est enregistré avec la liste", ns.db.ahLists[1].items[1].x == nil)
-- (30/12/2026) liste écrite à la main : « 3 x nom », « nom x3 », « 3 nom », « nom (3) », lien, nom inconnu gardé en recherche
do
  local realFind = ns.FindItem
  local NAMES = { ["etoffe de lin"] = 2589, ["barre de fer"] = 3575, ["potion de soins"] = 929 }
  ns.FindItem = function(t) t = ns._FoldName(t); local id = NAMES[t]; if id then return id, 1, 1 end; if t == "potion" then return 929, 3, 2 end return nil, 0 end
  local l, found, asked = ns._AHReadPlain("3 x Étoffe de lin\nBarre de fer x12\n- 2 x Potion de soins (manque 2)\n5 Étoffe de lin\nÉpée inconnue (4)\n|cffffffff|Hitem:4306:0|h[Étoffe de soie]|h|r x7\nab")
  local function it(id) for _, e in ipairs(l and l.items or {}) do if e.id == id then return e end end end
  check("liste à la main : objets reconnus avec leur quantité", l and found == 4 and it(3575).q == 12 and it(929).q == 2 and it(4306).q == 7, found)
  check("… un objet écrit deux fois : quantités ajoutées", it(2589).q == 8, it(2589) and it(2589).q)
  local search
  for _, e in ipairs(l.items) do if e.s then search = e end end
  check("… nom inconnu : gardé comme recherche au nom exact", asked == 1 and search and search.s == "Épée inconnue" and search.f.exact == true, search and search.s)
  check("… ligne trop courte ignorée", #l.items == 5, #l.items)
  local one = ns._AHReadPlain("3 x Étoffe de lin 12 x Barre de fer, 2 Potion de soins; Potion")
  check("collée sur une seule ligne : chaque « N x » ouvre une ligne", one and #one.items == 4 and one.items[1].q == 3 and one.items[2].id == 3575 and one.items[2].q == 12 and one.items[3].id == 929, one and #one.items)
  check("… un nom seulement approchant reste une recherche", one.items[4].s == "Potion")
  check("pas assez en vente : « seulement 2 sur 5 »", ns._AHForSale(2, 5) == "seulement 2 sur 5 en vente" and ns._AHForSale(12, 5) == "12 en vente" and ns._AHForSale(5, 5) == "5 en vente", ns._AHForSale(2, 5))
  -- (seconde vérification) le signe « × » dans toutes ses places, et des numéros d'objet impossibles
  for _, t in ipairs({ "3 × Étoffe de lin", "3× Étoffe de lin", "Étoffe de lin ×3", "Étoffe de lin × 3", "×3 Étoffe de lin", "x3 Étoffe de lin" }) do
    local m = ns._AHReadPlain(t)
    check("« " .. t .. " » : trois étoffes", m and #m.items == 1 and m.items[1].id == 2589 and m.items[1].q == 3, m and (tostring(m.items[1].id or m.items[1].s) .. " " .. tostring(m.items[1].q)))
  end
  local bad = ns._AHReadPlain("|Hitem:99999999999999999999|h[Zz inconnu]|h")
  check("numéro d'objet démesuré : jamais gardé", not (bad and bad.items[1] and bad.items[1].id), bad and tostring(bad.items[1].id))
  bad = ns._AHReadList("FORGEVER:Essai:99999999999999999999*2,0*3,2589*4")
  check("… liste partagée : pareil, le reste est lu", bad and #bad.items == 1 and bad.items[1].id == 2589 and bad.items[1].q == 4, bad and #bad.items)
  check("texte vide ou illisible : rien", ns._AHReadPlain("") == nil and ns._AHReadPlain("a\n1") == nil)
  ns.FindItem = realFind
end

---------------------------------------------------------------------------
-- Filtres : type, qualité, niveau requis, niveau d'objet, prix
---------------------------------------------------------------------------
local B, a0 = P.filters, acts()
local function enter(e) e._scripts.OnEnterPressed(e); RunTimers() end
typed(P.left.search, "")
local nb = sent("browse")
click(P.left.menu)
check("Filtres : le panneau s'ouvre sur la liste, rien demandé au jeu", B:IsShown() and sent("browse") == nb and B.title._text == "Filtres de la recherche")
check("Tab passe d'un champ à l'autre et revient au premier", B.fields.lo.nextField == B.fields.hi and B.money.phi.copper.nextField == B.fields.lo)
PickChoice(B.class, "Armes"); PickChoice(B.qual, "Vert et mieux")
B.fields.lo:SetText("60"); B.fields.hi:SetText("50")
check("réglages pas encore validés : rien ne part", sent("browse") == nb and S.f.class == nil)
click(B.main)
local q = last("browse")[2]
check("type et niveau requis : cherchés par le jeu, même sans nom", sent("browse") == nb + 1 and q.searchString == "" and q.itemClassFilters[1].classID == 2 and not B:IsShown())
check("niveaux à l'envers : remis dans l'ordre", q.minLevel == 50 and q.maxLevel == 60)
check("nombre de filtres sur le bouton", P.left.menu.text._text == "Filtres (3)")
click(P.left.menu)
check("panneau rouvert : il montre tes réglages", B.fields.lo:GetText() == "50" and B.fields.hi:GetText() == "60" and B.class.text._text == "Armes")
click(B.clear)
check("Effacer : plus aucun filtre, retour au départ", next(S.f) == nil and S.results == nil and head("Tes listes") and P.left.menu.text._text == "Filtres")
-- Prix à l'unité : trié sur place (le jeu n'a pas ce filtre)
MARKET["6522:0:0"] = { { p = 400, n = 10, id = 41 } }
click(P.left.menu); PickChoice(B.class, "Artisanat"); click(B.main)
check("recherche large : minerai, pacifique, brutaliseur, poisson…", find("Minerai") and find("Pacifique") and find("singe") and find("Poisson") and last("browse")[2].minLevel == nil)
click(P.left.menu)
B.money.plo.copper:SetText("10"); B.money.phi.silver:SetText("50"); enter(B.money.phi.silver)
check("prix de 10 pc à 50 pa : le reste n'est plus montré", find("Poisson") and not find("Minerai") and not find("Pacifique") and not find("singe"))
check("recherche relancée par Entrée, le type est resté", last("browse")[2].itemClassFilters[1].classID == 7 and not B:IsShown() and S.f.plo == 10 and S.f.phi == 5000)
-- Niveau d'objet : celui de l'offre, sinon celui de l'objet
MARKET["15267:0:77"], MARKET["15267:44:0"] = nil, { { p = 70000, n = 1, id = 61 } }
S.f = { class = 7 }
click(P.left.menu); B.fields.ilo:SetText("40"); click(B.main)
check("niveau d'objet 40 et plus : un seul, choisi d'office", #rows() == 1 and S.sel and S.sel.id == 15267)
click(P.left.menu); B.fields.ilo:SetText(""); B.fields.ihi:SetText("12"); click(B.main)
check("niveau d'objet 12 au plus : l'inverse", #rows() == 4 and not find("Brutaliseur"))
S.f = {}
-- Un filtre que le jeu ne sait pas chercher seul : gardé, et c'est dit
typed(P.left.search, "")
nb = sent("browse")
click(P.left.menu); B.money.phi.gold:SetText("1"); click(B.main)
check("prix seul, sans nom : pas de demande géante, le joueur est prévenu", sent("browse") == nb and S.f.phi == 10000 and P.hint._text:find("Filtres gardés", 1, true))
S.f = {}

---------------------------------------------------------------------------
-- Filtres par ligne de liste
---------------------------------------------------------------------------
-- Prix maximum d'un objet
click(find("Couture")); click(find("Étoffe"))
check("objet d'une liste : le bouton devient « Prix max »", P.left.menu.text._text == "Prix max")
click(P.left.menu)
check("un seul réglage montré, Tab reste dedans", B.money.phi.gold:IsShown() and not B.money.plo.gold:IsShown() and not B.class:IsShown() and B.money.phi.copper.nextField == B.money.phi.gold)
B.money.phi.copper:SetText("45"); click(B.main)
local e = ns.db.ahLists[1].items[1]
check("prix maximum gardé avec la ligne", e.max == 45)
check("plus cher que ton maximum : dit sur la ligne, hors du total", find("Étoffe").right2._text == "trop cher" and P.left.foot._text:find("1 trop cher", 1, true) and P.left.foot._text:find(ns.MoneyShort(0), 1, true))
check("et à côté du bouton d'achat", P.form.note._text:find("Au-dessus de ton prix maximum", 1, true))
click(P.left.menu); B.money.phi.copper:SetText("55"); click(B.main)
check("sous ton maximum : compté, sans avertissement", e.max == 55 and find("Étoffe").right2._text == "max " .. ns.MoneyShort(55) and not P.form.note._text:find("Au-dessus", 1, true))
-- Une recherche gardée dans la liste, avec ses filtres à elle
PickChoice(P.left.more, "Ajouter une recherche"); nb = sent("browse")
LAST_ASK.onAccept("in"); RunTimers()
local s = ns.db.ahLists[1].items[2]
check("recherche ajoutée à la liste et ouverte", s.s == "in" and S.line == s and sent("browse") == nb + 1 and find("Minerai") and find("Étoffe"))
click(P.left.menu)
check("ses filtres à elle", B:IsShown() and B.title._text == "Filtres de cette ligne")
PickChoice(B.class, "Artisanat"); B.money.phi.copper:SetText("20"); click(B.main)
check("filtres gardés avec la ligne, pas avec la recherche générale", s.f.class == 7 and s.f.phi == 20 and next(S.f) == nil and last("browse")[2].itemClassFilters[1].classID == 7)
check("la ligne ouverte ne montre que ce qui convient", find("Minerai") and not find("Étoffe"))
click(find("Minerai"))
check("un objet trouvé s'achète comme les autres", S.sel.id == 2770 and P.form.main.text._text == "Acheter" and P.form.second.text._text == "Ajouter à une liste")
typed(P.form.qty, 200)
check("acheter au-delà du prix de la recherche : prévenu", P.form.note._text:find("Au-dessus de ton prix maximum", 1, true))
click(find("Couture"))
local function line() for _, b in ipairs(rows()) do if b.name._text == "in" then return b end end end
local b = line()
check("retour à la liste : le moins cher de la ligne, ses filtres en clair", b and b.right._text == ns.MoneyShort(3) and b.right2._text == "1 trouvé" and b.sub._text:find("Artisanat", 1, true) and b.sub._text:find("max " .. ns.MoneyShort(20), 1, true))
check("rien d'affiché n'est enregistré avec la ligne", (function() for k in pairs(s) do if k ~= "s" and k ~= "f" then return false end end return true end)())
-- Réouverture : une demande pour les objets, une par recherche
typed(P.left.search, ""); nb = sent("browse"); local nk = sent("keys")
click(find("Couture"))
check("liste rouverte : tout est demandé d'un seul clic", sent("keys") == nk + 1 and sent("browse") == nb + 1 and line().right._text == ns.MoneyShort(3))
check("filtres et listes : rien n'est acheté ni vendu tout seul", acts() == a0)
-- Hôtel des ventes fermé pendant la recherche d'une ligne : elle repart quand on l'ouvre
local answer = C_AuctionHouse.SendBrowseQuery
C_AuctionHouse.SendBrowseQuery = function() end
typed(P.left.search, ""); click(find("Couture"))
check("recherche en route : pas de prix inventé", line().right._text == "—" and line().right2._text == "")
C_AuctionHouse.SendBrowseQuery = answer
-- (fermé puis rouvert : comme en jeu, l'addon n'écoute les réponses de l'HV que pendant qu'il est ouvert)
FireEvent("AUCTION_HOUSE_CLOSED"); RunTimers(); FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
click(line())
check("ligne ouverte : sa recherche repart", find("Minerai") and not find("Étoffe"))
click(find("Couture"))
-- Garder la recherche du moment dans une liste
typed(P.left.search, "pacifique"); S.f = { qual = 2, hi = 60 }
PickChoice(P.left.more, "Nouvelle liste"); PickChoice(P.left.more, "Couture"); RunTimers()
typed(P.left.search, "pacifique")
for _, w in ipairs({ 1, 2 }) do
  P.left.more._scripts.OnClick(P.left.more)
  local under = false
  for _, c in ipairs(WFOChoiceMenu.items) do
    if c._shown and c.header and c.header:find("Garder cette recherche", 1, true) then under = true elseif c._shown and under and c.t._text == "Couture" then c._scripts.OnClick(c) break end
  end
  RunTimers()
end
local items = ns.db.ahLists[1].items
check("recherche gardée avec ses filtres, une seule fois", #items == 3 and items[3].s == "pacifique" and items[3].f.qual == 2 and items[3].f.hi == 60)
S.f = {}
-- Copier, importer
txt = ns._AHListText({ name = "Raid", items = { { id = 2589, q = 60, max = 5000000000 }, { s = "potion, mana; 100% |x", f = { class = 0, lo = 50, phi = 12345, cheap = true } }, { id = 2770, q = 5 } } })
got = ns._AHReadList(txt)
check("liste avec filtres copiée puis importée", got and #got.items == 3 and got.items[1].max == 5000000000 and got.items[2].s == "potion, mana; 100% x" and got.items[2].f.class == 0 and got.items[2].f.lo == 50
  and got.items[2].f.phi == 12345 and got.items[2].f.cheap == true and got.items[3].id == 2770 and got.items[3].max == nil)
local seen = 0
for part in txt:match("^FORGEVER:[^:]+:(.*)$"):gmatch("[^,%s]+") do if part:match("^(%d+)([%d%.%-]*)%*(%d+)$") then seen = seen + 1 end end
check("une version plus ancienne y lit encore les objets", seen == 2)
got = ns._AHReadList("FORGEVER:x:?;c99;n500;zz,?;P10,?" .. ("a"):rep(90) .. ",<50,2589*3,<0,?lin;c99;N5;n9")
check("liste reçue : filtres inconnus ou vides écartés", got and #got.items == 3 and got.items[1].f.lo == 99 and got.items[1].f.class == nil and got.items[2].max == nil and got.items[3].f.lo == 5 and got.items[3].f.hi == 9)
-- Ligne sans nom : elle garde un type ou un niveau
ns.db.ahLists[1].items = { { s = "", f = { class = 7 } } }
typed(P.left.search, ""); click(find("Couture")); click(find("Artisanat")); click(P.left.menu); click(B.clear)
check("ligne sans nom : ses derniers filtres ne s'effacent pas, et c'est dit", B:IsShown() and ns.db.ahLists[1].items[1].f.class == 7 and P.hint._text:find("Choisis un type", 1, true))
click(P.tabs[1])
check("autre vue : le panneau se ferme", not B:IsShown())
MARKET["15267:44:0"], MARKET["15267:0:77"] = nil, keepOffers
click(P.tabs[2])

---------------------------------------------------------------------------
-- Mes enchères
---------------------------------------------------------------------------
MARKET["2589:0:0"] = { { p = 45, n = 20, id = 11 }, { p = 50, n = 30, id = 901, own = true } }
MARKET["2770:0:0"] = { { p = 40, n = 5, id = 902, own = true } }
OWNED = {
  { auctionID = 901, itemKey = key(2589), itemLink = link(2589), status = 0, quantity = 30, buyoutAmount = 50, timeLeftSeconds = 7200 },
  { auctionID = 902, itemKey = key(2770), itemLink = link(2770), status = 0, quantity = 5, buyoutAmount = 40, timeLeftSeconds = 900 },
  { auctionID = 903, itemKey = key(15267, 0, 77), itemLink = SINGE, status = 0, quantity = 1, buyoutAmount = 60000, bidder = "Zoé", timeLeftSeconds = 7200 },
  { auctionID = 904, itemKey = key(2447), itemLink = link(2447), status = 1, quantity = 2, buyoutAmount = 1500, bidder = "Bob" },
}
click(P.tabs[4])
check("mes enchères : battues, en vente, vendues", head("Moins cher ailleurs (2)") and head("En vente (1)") and head("Vendu, l'or arrive par courrier (1)"))
check("prix du concurrent affiché", find("Étoffe").right2._text == "ailleurs " .. ns.MoneyShort(45))
click(find("Étoffe"))
local c0 = sent("cancel")
click(P.form.main)
check("annuler : un clic, une enchère", sent("cancel") == c0 + 1 and last("cancel")[2] == 901 and not find("Étoffe"))
click(find("du singe"))
click(P.form.main)
check("quelqu'un a fait une offre : le coût est dit, second clic attendu", sent("cancel") == c0 + 1 and S.phase == "confirm" and P.form.note._text:find(ns.MoneyText(250), 1, true))
click(P.form.main)
check("second clic : annulée", sent("cancel") == c0 + 2 and last("cancel")[2] == 903)

---------------------------------------------------------------------------
-- Garde-fous
---------------------------------------------------------------------------
-- Le jeu ne répond pas : la page se libère
click(P.tabs[1])
bags({ { id = 2589, n = 10 } }); FireEvent("BAG_UPDATE_DELAYED"); RunTimers()
click(find("Étoffe"))
local real = C_AuctionHouse.PostCommodity
C_AuctionHouse.PostCommodity = function(...) note("post", "muet") return false end
P.form.main._scripts.OnClick(P.form.main)
CLOCK = CLOCK + 30
RunTimers()
check("sans réponse du jeu : la page se libère et le dit", S.phase == false and P.form.note._text:find("n'a pas répondu", 1, true))
C_AuctionHouse.PostCommodity = real
-- Le jeu n'est pas prêt : la demande attend
READY = false
local o0 = sent("offers")
click(find("Étoffe"))
check("jeu pas prêt : rien n'est envoyé", sent("offers") == o0)
READY = true
for _, f in ipairs(FRAMES) do if f._scripts.OnUpdate and f._shown then f._scripts.OnUpdate(f, 0.1) end end -- (une image du jeu)
RunTimers()
check("jeu prêt : la demande part", sent("offers") == o0 + 1)
-- Un onglet de Blizzard, le réglage, la fermeture
ns.opts.ahTab = false; ns:UpdateAHTab()
check("réglage coupé : onglet et panneau cachés", not tab:IsShown() and not P:IsShown())
ns.opts.ahTab = true; ns:UpdateAHTab()
check("réglage remis : l'onglet revient, sans ouvrir le panneau", tab:IsShown() and not P:IsShown())
AuctionHouseFrame._shown = false; FireEvent("AUCTION_HOUSE_CLOSED"); RunTimers()
check("par défaut, l'hôtel des ventes s'ouvre sur la page du jeu", not P:IsShown())
AuctionHouseFrame._shown = true
ns:SetConfort("ahOpen", true); FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
check("« Ouvrir directement cet onglet » : le panneau s'ouvre, dernière vue gardée", P:IsShown() and S.view == "sell")
check("aucune action réservée au clic n'est partie seule pendant tout ça", acts() == n0 + 1 + 2 + 1)

---------------------------------------------------------------------------
-- « Tout acheter » : ce qui est sous le prix du marchand, un achat par clic, jamais au-dessus
---------------------------------------------------------------------------
local function affaires(list) ns:AHData().deals = { t = time(), list = list } end
local function affaire(id, p, v, kind, suf) return { id = id, lvl = 0, suf = suf or 0, p = p, v = v, g = v - p, kind = kind or "vendor", n = 1 } end
GOLD = 500000
MARKET["6522:0:0"] = { { p = 400, n = 2, id = 41 }, { p = 450, n = 3, id = 42 }, { p = 600, n = 9, id = 43 } }
MARKET["15267:0:77"] = { { p = 9000, n = 1, id = 51, link = SINGE }, { p = 11000, n = 1, id = 52, link = SINGE }, { p = 45000, n = 1, id = 53, link = SINGE } }
MARKET["2447:0:0"] = { { p = 100, n = 1, id = 61 } }
affaires({ affaire(6522, 400, 500), affaire(15267, 9000, 12000, nil, 77), affaire(2447, 100, 4000, "market") })
click(P.tabs[3])
local all = P.left.all
check("le bouton dit combien d'affaires sûres il prendra (pas celles au prix habituel)", all:IsShown() and all.text._text == "Tout acheter (2)")
local a1 = acts()
click(all)
check("un clic : la première affaire est ouverte, rien d'acheté", S.sel and S.sel.id == 6522 and acts() == a1)
check("quantité : tout ce qui est sous le prix du marchand (5), pas le reste", P.form.qty:Num() == 5)
click(all)
check("clic suivant : le jeu annonce son prix", S.phase == "confirm" and S.quote.total == 2 * 400 + 3 * 450)
local b1, d1 = sent("buy"), sent("bid")
click(all)
check("clic suivant : acheté, et l'affaire d'après est prête", sent("buy") == b1 + 1 and S.sel and S.sel.id == 15267 and S.offer and S.offer.id == 51)
click(all)
check("équipement : un clic, une enchère, la suivante de la même affaire", sent("bid") == d1 + 1 and last("bid")[2] == 51 and last("bid")[3] == 9000 and S.offer and S.offer.id == 52)
click(all)
check("la dernière au-dessus du prix du marchand n'est jamais prise", sent("bid") == d1 + 2 and last("bid")[2] == 52 and S.run == nil)
check("à la fin : le compte", P.hint._text:find("7 objets achetés", 1, true) and P.hint._text:find(ns.MoneyText(2150 + 20000), 1, true))
check("plus rien de sûr à prendre : le bouton s'en va", not all:IsShown())
-- Le prix monte entre l'affiche et la demande : pas d'achat à perte
MARKET["6522:0:0"] = { { p = 400, n = 2, id = 41 } }
affaires({ affaire(6522, 400, 500) })
click(P.tabs[1]); click(P.tabs[3]); click(all)
RISE = 200; click(all)
b1 = sent("buy"); click(all)
check("prix monté au-dessus du marchand : rien n'est acheté", sent("buy") == b1 and S.run == nil)
RISE = 0
-- Pas assez d'or
GOLD = 450
affaires({ affaire(6522, 400, 500) })
click(P.tabs[1]); click(P.tabs[3]); click(all)
check("or pour un seul : un seul est pris", P.form.qty:Num() == 1)
GOLD = 10
affaires({ affaire(6522, 400, 500) })
click(P.tabs[1]); click(P.tabs[3]); click(all)
check("pas assez d'or : c'est dit, rien n'est acheté", sent("buy") == b1 and S.run == nil and P.hint._text:find("Pas assez d'or", 1, true))
GOLD = 500000
-- Tu choisis autre chose : la suite s'arrête
affaires({ affaire(6522, 400, 500), affaire(2447, 100, 4000, "market") })
click(P.tabs[1]); click(P.tabs[3]); click(all)
check("suite en route", S.run ~= nil)
click(find("Pacifique"))
check("autre ligne choisie : « Tout acheter » s'arrête", S.run == nil)

-- Achat refusé pendant la suite : la raison reste à l'écran, l'affaire d'après est prête, ses offres demandées une fois
MARKET["6522:0:0"] = { { p = 400, n = 2, id = 41 } }
MARKET["15267:0:77"] = { { p = 9000, n = 1, id = 51, link = SINGE } }
affaires({ affaire(6522, 400, 500), affaire(15267, 9000, 12000, nil, 77) })
click(P.tabs[1]); click(P.tabs[3]); click(all); click(all)
check("prix annoncé, prêt à confirmer", S.phase == "confirm" and S.run ~= nil)
do
  local asks, ask = 0, ns.AHAskOffers
  ns.AHAskOffers = function(...) asks = asks + 1; return ask(...) end
  FireEvent("COMMODITY_PURCHASE_FAILED"); RunTimers()
  ns.AHAskOffers = ask
  check("achat refusé : la raison est dite, l'affaire suivante est là, une seule demande (" .. asks .. ")",
    P.form.note._text:find("Achat refusé", 1, true) ~= nil and S.sel and S.sel.id == 15267 and S.run ~= nil and asks == 1)
end
click(P.tabs[1]); click(P.tabs[3])

---------------------------------------------------------------------------
-- À fabriquer pour revendre : prix de vente - 5 % - dépôt - composants
---------------------------------------------------------------------------
ITEMS[90001], ITEMS[90002], ITEMS[90004] = { "Heaume de test", 2, 1000, false }, { "Barre de test", 1, 0, true }, { "Bricole de test", 1, 300, true }
local D = ns:AHData()
ns.db.crafts = {
  [90001] = { n = "Heaume de test", p = "Forge", m = 1, r = { [90002] = 2 }, by = { [ns.charKey] = true } },
  [90004] = { n = "Bricole de test", p = "Forge", m = 1, r = { [90002] = 1 }, by = { ["Reroll-Hurlesang"] = true } },
}
D.prices[90001], D.prices[90002] = { p = 20000, n = 5 }, { p = 100, n = 50 }
D.t = (D.t or 0) + 1
ns.db.ahDuration, ns.db.ahDepRate = 3, nil
local realDep = C_AuctionHouse.CalculateCommodityDeposit
C_AuctionHouse.CalculateCommodityDeposit = function() return nil end -- (le jeu ne répond pas)
check("bénéfice minimum : 1 pièce d'or au départ", ns:Confort("profitMin") == 10000 and ns.ProfitMin() == 10000)
ns:SetConfort("profitMin", 100)
local ps = ns:CraftProfits()
check("dépôt sans tarif du jeu : 60 % du prix marchand pour 24 h", ns:AHDepositFor(90001) == 600)
check("bénéfice : 20000 - 5 % - 600 de dépôt - 200 de composants", ps[1] and ps[1].id == 90001 and math.abs(ps[1].g - 18200) <= 1 and ps[1].p == 200 and ps[1].dep == 600)
check("rien à l'HV mais le marchand paie plus que les composants : gain sûr, sans dépôt", ps[2] and ps[2].id == 90004 and ps[2].via == "vendor" and ps[2].g == 200 and ps[2].dep == 0)
-- Bénéfice minimum au choix : à 1 pièce d'or, le gain de 2 pièces d'argent au marchand ne compte plus
check("à 1 pièce d'argent : les deux recettes", #ps == 2)
ns:SetConfort("profitMin", 10000)
ps = ns:CraftProfits()
check("1 pièce d'or : seule la recette qui rapporte assez reste", #ps == 1 and ps[1].id == 90001, #ps)
ns:SetConfort("profitMin", 100); ps = ns:CraftProfits()
ns.db.ahDuration = 1; D.t = D.t + 1
check("2 h : dépôt plus petit", ns:AHDepositFor(90001) == 50 and math.abs(ns:CraftProfits()[1].g - 18750) <= 1)
ns.db.ahDuration = 3
-- Le tarif du jeu est appris tout seul, avec un objet des sacs, sans rien mettre en vente
local a9 = acts()
C_AuctionHouse.CalculateCommodityDeposit = function(id, _, q) return ITEMS[id][3] * q * 3 end
CLOCK = CLOCK + 60; ns:AHDepositFor(90001)
check("hôtel des ventes neutre (cinq fois le tarif) : pas retenu", ns.db.ahDepRate == nil)
C_AuctionHouse.CalculateCommodityDeposit = function(id, _, q) return ITEMS[id][3] * q * 0.3 end
CLOCK = CLOCK + 60
check("à l'hôtel des ventes : le tarif vient du jeu", math.abs(ns:AHDepositFor(90001) - 300) < 0.01 and math.abs(ns.db.ahDepRate[3] - 0.3) < 1e-6 and acts() == a9)
C_AuctionHouse.CalculateCommodityDeposit = function() return nil end
ns.db.ahDepRate = nil
-- Ce que vaut le bénéfice (26/12/2026) : rapporté à la mise, concurrence, prix frais, marge fragile
do
  local keepT = D.t
  D.t = time(); ns._ProfitsReset()
  local p2 = ns:CraftProfits()
  local helm, toy
  for _, d in ipairs(p2) do if d.id == 90001 then helm = d elseif d.id == 90004 then toy = d end end
  check("prix lus à l'instant : bénéfice rapporté à la mise, nombre en vente", helm and helm.pct and helm.pct > 1000 and not helm.old and not helm.thin and helm.rank == 1 and (ns.AHCountInfo == nil or helm.n == 5), helm and (tostring(helm.pct) .. " " .. tostring(helm.rank) .. " " .. tostring(helm.n)))
  check("revente au marchand, composants frais : sûre aussi, rangée par bénéfice", toy and toy.rank == 1 and p2[1] == helm and p2[2] == toy, toy and toy.rank)
  -- marge fragile : 230 de composants (2 × 115), vendu 300 au mieux → moins de 10 % ? on règle les prix pour 5 %
  D.prices[90001], D.prices[90002] = { p = 2000, n = 5 }, { p = 610, n = 50 }; D.t = D.t + 1; ns._ProfitsReset()
  ns:SetConfort("profitMin", 1)
  p2 = ns:CraftProfits(); helm = nil
  for _, d in ipairs(p2) do if d.id == 90001 then helm = d end end
  check("bénéfice sous 10 % de la mise : marge fragile, rangée après", helm and helm.thin and helm.rank == 2 and helm.pct < 10, helm and (tostring(helm.pct) .. " " .. tostring(helm.g)))
  ns:SetConfort("profitMin", 100)
  D.prices[90001], D.prices[90002] = { p = 20000, n = 5 }, { p = 100, n = 50 }
  D.t = time() - 3 * 86400; ns._ProfitsReset()
  p2 = ns:CraftProfits(); helm = nil
  for _, d in ipairs(p2) do if d.id == 90001 then helm = d end end
  check("prix de trois jours : prix ancien, rangé à la fin", helm and helm.old and helm.rank == 3)
  D.t = keepT; ns._ProfitsReset()
end
-- Une seule offre jamais vue : signalé et rangé à la fin
D.prices[90001] = { p = 20000, n = 1 }; D.t = D.t + 1
ps = ns:CraftProfits()
check("une seule offre jamais vue : prix pas sûr, après les autres", ps[2] and ps[2].id == 90001 and ps[2].unsure and not ps[1].unsure)
D.prices[90001] = { p = 20000, n = 5 }
-- Perte : pas dans la liste
D.prices[90002] = { p = 50000, n = 5 }; D.t = D.t + 1
check("composants trop chers : rien n'est proposé", #ns:CraftProfits() == 0)
D.prices[90002] = { p = 100, n = 50 }; D.t = D.t + 1
MARKET["90001:0:0"], MARKET["90002:0:0"] = { { p = 20000, n = 1, id = 71 } }, { { p = 100, n = 50, id = 72 } }
affaires({ affaire(6522, 400, 500), affaire(2447, 100, 4000, "market") })
click(P.tabs[1]); click(P.tabs[3])
local order = {}
for _, b in ipairs(rows()) do if b.e.head then order[#order + 1] = b.e.head end end
check("groupe « À fabriquer pour revendre » juste après les affaires du marchand", order[2] == "À fabriquer pour revendre (2)" and order[3]:find("Sous le prix habituel", 1, true))
check("« Tout acheter » ne compte pas les fabrications", all.text._text == "Tout acheter (1)")
local spell = ns.RecipeSpellOfItem
ns.RecipeSpellOfItem = function(id) return id == 90001 and 777001 or spell(id) end
local bySpell = ns.RecipeBySpell
ns.RecipeBySpell = function(s, id) if id == 777001 then return { s = 777001, reag = { 90002, 2 } } end return bySpell(s, id) end
click(find("Heaume de test"))
check("fiche : vendu, composants, bénéfice", P.form.total._text:find(ns.MoneyText(18200), 1, true) and P.form.note._text:find(ns.MoneyText(600), 1, true) and P.form.main.text._text == "Acheter les composants")
typed(P.form.qty, 3)
check("pour trois : tout est multiplié", P.form.total._text:find(ns.MoneyText(3 * 18200), 1, true))
a1 = acts()
click(P.form.main)
check("« Acheter les composants » : la liste de courses s'ouvre avec ce qu'il manque, rien d'acheté", S.view == "buy" and S.list and S.list.craft and find("Barre de test") and S.list.items[1].q == 6 and acts() == a1)
check("composants de la liste : leur prix est trouvé (plus de « pas en vente » à tort)", find("Barre de test").right._text == ns.MoneyShort(100))
ns.RecipeSpellOfItem, ns.RecipeBySpell = spell, bySpell
C_AuctionHouse.CalculateCommodityDeposit = realDep

-- Un objet, deux recettes (Essence d'eau : air en eau, ou mort-vivant en eau) : celle que le personnage connaît
do
  local parts = ns.RecipeParts
  ns.RecipeParts = function(s) return s == 17561 and { item = 7080, r = { [7082] = 1 } } or s == 17563 and { item = 7080, r = { [12808] = 1 } } or parts(s) end
  check("deux recettes pour un objet : celle qui a ses composants", ns.RecipeSpellOfItem(7080, { r = { [12808] = 1 } }) == 17563
    and ns.RecipeSpellOfItem(7080, { r = { [7082] = 1 } }) == 17561 and ns.RecipeSpellOfItem(7080) == 17561)
  ns.RecipeParts = parts
end

---------------------------------------------------------------------------
-- Mes achats
---------------------------------------------------------------------------
D.buys = nil
click(P.tabs[5])
check("mes achats, au début : dit que ça commence maintenant", #rows() == 0 and P.left.empty._text:find("à partir de maintenant", 1, true))
MARKET["2770:0:0"] = { { p = 3, n = 30, id = 21 } }
ns.AHNoteBid(999, 30000, key(15267, 0, 77), SINGE, "Zoé")
FireEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 999); RunTimers()
FireEvent("AUCTION_HOUSE_PURCHASE_COMPLETED", 999); RunTimers()
C_AuctionHouse.StartCommoditiesPurchase(2770, 30, 3); RunTimers(); FireEvent("COMMODITY_PURCHASE_SUCCEEDED"); RunTimers()
local got = ns:AHBuys()
check("achats notés une fois, avec leur vrai prix, même depuis la fenêtre du jeu", #got == 2 and got[1].id == 2770 and got[1].n == 30 and got[1].p == 90 and got[2].id == 15267 and got[2].p == 30000)
check("vue : groupe du jour, dépense du jour", head("Aujourd'hui") and find("Minerai") and P.left.foot._text:find(ns.MoneyShort(30090), 1, true))
click(find("Minerai"))
check("choisi : les offres du moment, pour en racheter", P.form.qty:Num() == 30 and P.form.main.text._text == "Acheter")
got[2].t = time() - 10 * 86400; click(P.tabs[5])
check("vieux achat : rangé dans « Plus ancien »", head("Plus ancien") ~= nil)
local old = find("singe"); old._scripts.OnClick(old, "RightButton"); RunTimers()
check("clic droit : retiré de la liste", #ns:AHBuys() == 1)

---------------------------------------------------------------------------
-- Onglet allumé, éteint, et celui du jeu rallumé
---------------------------------------------------------------------------
do
  local picked = {}
  PanelTemplates_SelectTab = function(t) picked[t] = true; t.LeftActive:Show() end
  PanelTemplates_DeselectTab = function(t) picked[t] = false; t.LeftActive:Hide() end
  tab.LeftActive = MockFrame.new()
  tab._scripts.OnClick(tab); RunTimers()
  if not P:IsShown() then tab._scripts.OnClick(tab); RunTimers() end
  check("panneau ouvert : notre onglet a une seule image, l'allumée", picked[tab] == true)
  ns.opts.ahTab = false; ns:UpdateAHTab(); RunTimers()
  check("panneau fermé : notre onglet est éteint", picked[tab] == false)
  ns.opts.ahTab = true; ns:UpdateAHTab()
  PanelTemplates_SelectTab, PanelTemplates_DeselectTab = nil, nil
  tab.LeftActive = nil
end

-- « Chercher à l'HV » (composants, caisses, guide de métier) : dans notre onglet, vue Acheter ; la fenêtre de Blizzard
-- n'est jamais touchée (rapports de la guilde du 08 et 10/12/2026 : son mode d'affichage changé par l'addon bloquait
-- ensuite le clic droit dans les sacs, UseContainerItem au nom de FORGEVER)
do
  local touched = {}
  AuctionHouseFrameDisplayMode = { Buy = "BUY" }
  AuctionHouseFrame.SetDisplayMode = function() touched[#touched + 1] = "SetDisplayMode" end
  AuctionHouseFrame.SearchBar = { SetSearchText = function() touched[#touched + 1] = "SetSearchText" end,
    StartSearch = function() touched[#touched + 1] = "StartSearch" end }
  local hidden = HideUIPanel
  HideUIPanel = function() touched[#touched + 1] = "HideUIPanel" end

  local before = sent("browse")
  P:Hide(); ns._AHSetView("sell")
  local id = 2770
  local ok = ns:SearchAH(id)
  RunTimers()
  check("« Chercher à l'HV » : notre onglet s'ouvre sur Acheter, l'objet cherché", ok == true and P:IsShown() and S.view == "buy"
    and P.left.search:GetText() == "Minerai de cuivre" and sent("browse") == before + 1 and last("browse")[2].searchString == "Minerai de cuivre",
    tostring(ok) .. " " .. tostring(S.view) .. " " .. tostring(P.left.search:GetText()))
  check("… la fenêtre de Blizzard n'est pas touchée (ni onglet, ni recherche)", #touched == 0, table.concat(touched, ","))
  -- Le × de notre onglet : le jeu range sa fenêtre lui-même
  local closed = 0
  C_AuctionHouse.CloseAuctionHouse = function() closed = closed + 1 end
  P.close._scripts.OnClick(P.close, "LeftButton")
  check("× : on demande au jeu de fermer l'hôtel des ventes, sa fenêtre n'est pas fermée par l'addon", closed == 1 and #touched == 0, table.concat(touched, ","))
  HideUIPanel = hidden
  AuctionHouseFrame.SetDisplayMode, AuctionHouseFrame.SearchBar, C_AuctionHouse.CloseAuctionHouse = nil, nil, nil
end

---------------------------------------------------------------------------
-- Graphique des prix (option « ahChart », 13/12/2026) : 30 jours gardés, aujourd'hui heure par heure, et le graphique
-- à la place des offres
---------------------------------------------------------------------------
do
  MockFrame.CreateLine = function() local l = MockFrame.new(); l._line = true; return l end
  local d = ns:AHData()
  d.hist = d.hist or {}
  local today = math.floor(time() / 86400)
  check("graphique coupé au départ, parmi les nouveautés", ns:Confort("ahChart") ~= true and table.concat(ns.NEW_FEATURES, ","):find("ahChart", 1, true) ~= nil)
  local h = {}
  for k = 25, 1, -1 do h[#h + 1] = (today - k) .. ":" .. (1000 + k * 10) end
  d.hist[2770], d.prices[2770] = table.concat(h, ","), { p = 900, n = 5 }
  ns._AHHistoryWork(d)(math.huge)
  check("option coupée : 14 jours gardés, rien heure par heure", #ns:AHDays(2770) == 14 and d.today == nil and #ns:AHHours(2770) == 0)
  ns:SetConfort("ahChart", true)
  d.hist[2770] = table.concat(h, ",")
  ns._AHHistoryWork(d)(math.huge)
  check("option allumée : 30 jours gardés", #ns:AHDays(2770) == 26)
  local _, days = ns:AHHistory(2770)
  check("le prix habituel reste celui des 14 derniers jours", days == 13)
  check("aujourd'hui : un point à la lecture", #ns:AHHours(2770) == 1 and ns:AHHours(2770)[1][2] == 900)
  C_AuctionHouse.SendSearchQuery(key(2770)); RunTimers()
  check("même heure, moins cher lu en passant : un seul point, le plus bas", #ns:AHHours(2770) == 1 and ns:AHHours(2770)[1][2] == 3)
  d.today.d = today - 1
  check("le lendemain : les points de la veille oubliés", #ns:AHHours(2770) == 0)
  C_AuctionHouse.SendSearchQuery(key(2770)); RunTimers()
  check("… et un nouveau jour commence", d.today.d == today and #ns:AHHours(2770) == 1)

  -- Dans la fenêtre
  d.hist[2589] = (today - 9) .. ":60," .. (today - 6) .. ":55," .. (today - 3) .. ":48," .. (today - 1) .. ":52"
  bags({ { id = 2589, n = 20 }, { id = 15267, link = SINGE, suf = 77 }, { id = 6522, n = 5 } })
  if not P:IsShown() then tab._scripts.OnClick(tab); RunTimers() end
  ns._AHSetView("buy"); ns._AHSetView("sell"); RunTimers()
  S.hist = false
  click(find("Étoffe"))
  local O = P.offers
  check("objet choisi : bouton « Prix sur 30 jours », offres affichées", O.switch:IsShown() and O.rows[1]:IsShown() and not O.chart:IsShown())
  click(O.switch)
  local dots, lines, tips = 0, 0, {}
  for _, t in ipairs(O.chart.dots) do if t:IsShown() then dots = dots + 1 end end
  for _, l in ipairs(O.chart.lines) do if l:IsShown() then lines = lines + 1 end end
  for _, b in ipairs(O.chart.hits) do if b:IsShown() then tips[#tips + 1] = b.tip end end
  local hours = #ns:AHHours(2589)
  check("clic : le graphique à la place des offres", O.chart:IsShown() and not O.rows[1]:IsShown() and O.switch.text._text == "Offres en cours")
  check("un point par jour connu, plus ceux d'aujourd'hui, reliés", hours >= 1 and dots == 4 + hours and lines == 3 + hours - 1, dots .. " " .. lines .. " " .. hours)
  check("survol : la date du jour, puis l'heure d'aujourd'hui", tips[1] == date("%d/%m", (today - 9) * 86400 + 43200) and tostring(tips[5]):find("^Aujourd'hui, ") ~= nil, tostring(tips[1]) .. " / " .. tostring(tips[5]))
  check("prix habituel en pointillé", O.chart.usual:IsShown() and tostring(O.chart.usual._text):find("d'habitude", 1, true) ~= nil and O.chart.dash[1]:IsShown())
  check("prix le plus haut et le plus bas sur le côté", O.chart.hi._text ~= nil and O.chart.lo._text ~= nil and not O.chart.empty:IsShown())
  click(find("du singe"))
  check("variante « du singe » : pas d'historique, ses offres", not O.switch:IsShown() and not O.chart:IsShown())
  click(find("Étoffe"))
  check("objet suivant : le graphique reste choisi", O.chart:IsShown())
  click(O.switch)
  check("second clic : retour aux offres", not O.chart:IsShown() and O.rows[1]:IsShown())
  click(O.switch)
  ns:SetConfort("ahChart", false); click(find("Étoffe"))
  check("option coupée : plus de bouton, les offres", not O.switch:IsShown() and not O.chart:IsShown() and O.rows[1]:IsShown())
  S.hist = false
  MockFrame.CreateLine = nil
end

-- Place de l'onglet (capture du 11/12/2026) : trois onglets du jeu posés sur la fenêtre, quatre d'un autre addon rangés
-- dans un cadre à part. Le nôtre doit être à droite du dernier, jamais dessous, et accroché à la fenêtre seule.
local function at(kind, l, r, top, h, kids)
  local f = MockFrame.new(); f._shown = true
  f.GetLeft, f.GetRight, f.GetTop, f.GetHeight = function() return l end, function() return r end, function() return top end, function() return h end
  f.GetBottom = function() return top - h end
  f.IsObjectType = function(_, k) return k == kind end
  f.IsForbidden = function() return false end
  f.GetChildren = function() return table.unpack(kids or {}) end
  return f
end
local ah, pts = AuctionHouseFrame, nil
ah.GetBottom, ah.GetLeft, ah.GetFrameLevel = function() return 300 end, function() return 40 end, function() return 5 end
local function setup(...) local l = { ... }; ah.GetChildren = function() return table.unpack(l) end end
tab.SetPoint = function(_, ...) pts = { ... } end
tab.SetFrameLevel = function(s, n) s._lvl = n end
local function shown() pts = nil; for _, fn in ipairs(ah._hooks.OnShow) do fn(ah) end RunTimers(); return pts end
local game = { at("Button", 60, 160, 304, 32), at("Button", 163, 250, 304, 32), at("Button", 253, 340, 304, 32) }
local x = at("Button", 780, 804, 850, 24) -- la croix de la fenêtre, en haut
setup(game[1], game[2], game[3], x)
local p = shown()
check("onglet : à droite de ceux du jeu, à la même hauteur", p and p[2] == ah and p[1] == "TOPLEFT" and p[3] == "BOTTOMLEFT" and p[4] == 340 - 40 + 3 and p[5] == 4)
local box = at("Frame", 340, 350, 304, 10, { at("Button", 343, 430, 304, 32), at("Button", 433, 520, 304, 32), at("Button", 523, 640, 304, 32), at("Button", 643, 760, 304, 32) })
setup(game[1], game[2], game[3], x, box)
p = shown()
check("onglets rangés dans un cadre à part : le nôtre se met après le dernier, pas dessous", p and p[2] == ah and p[4] == 760 - 40 + 3 and p[5] == 4)
check("onglet au-dessus des autres (il ne peut pas être caché)", tab._lvl == 35)
local locked = at("Button", 900, 990, 304, 32); locked.IsForbidden = function() return true end; locked.GetRight = function() error("interdit") end
local gone = at("Button", 900, 990, 304, 32); gone._shown = false
local inside = at("Button", 700, 790, 320, 22) -- bouton du bas, à l'intérieur de la fenêtre
setup(game[1], game[2], game[3], locked, gone, inside)
p = shown()
check("cadre réservé au jeu, bouton caché ou dans la fenêtre : ignorés", p and p[4] == 303)
setup()
p = shown()
check("aucun onglet trouvé : sous le coin gauche de la fenêtre", p and p[2] == ah and p[4] == 20)

-- Fenêtre redessinée par un autre addon (captures du 25/12/2026) : ses onglets sont de simples cadres qui prennent les
-- clics, la rangée du bas est pleine, et ses listes sont posées plus haut que notre panneau
ah.GetRight = function() return 840 end
tab.GetWidth = function() return 110 end
local function clicky(l, r) local f = at("Frame", l, r, 302, 28); f.IsMouseEnabled = function() return true end; return f end
setup(clicky(60, 150), clicky(153, 240), clicky(243, 330))
p = shown()
check("onglets faits de simples cadres cliquables : vus, le nôtre se met après", p and p[4] == 330 - 40 + 3 and p[5] == 2)
local deco = at("Frame", 60, 700, 302, 28) -- (un simple fond, qui ne prend pas les clics)
setup(clicky(60, 150), deco)
p = shown()
check("un fond sans clic n'est pas pris pour un onglet", p and p[4] == 150 - 40 + 3)
setup(clicky(60, 150), clicky(153, 240), clicky(243, 330), clicky(333, 560), at("Button", 563, 780, 302, 28))
p = shown()
check("rangée pleine : notre onglet passe dessous, à gauche, sur aucun bouton", p and p[2] == ah and p[4] == 20 and p[5] == (302 - 28) - 300 - 2, p and (p[4] .. " " .. p[5]))
-- Un bouton du bas cliqué : la place est revue
local toggled = at("Button", 333, 460, 302, 28)
local clicks = {}
toggled.HookScript = function(_, ev, fn) if ev == "OnClick" then clicks[#clicks + 1] = fn end end
setup(clicky(60, 150), toggled)
p = shown()
check("… à droite du dernier bouton", p and p[4] == 460 - 40 + 3)
toggled._shown = false
pts = nil
for _, fn in ipairs(clicks) do fn(toggled) end
RunTimers()
check("un bouton du bas cliqué puis caché : notre onglet reprend sa place", #clicks >= 1 and pts and pts[4] == 150 - 40 + 3, pts and pts[4])
-- Panneau devant ce qui est posé sur la fenêtre
local function layer(strata, level, kids) local f = at("Frame", 0, 800, 800, 500, kids); f.GetFrameStrata = function() return strata end; f.GetFrameLevel = function() return level end; return f end
local panelF = WFOAuctionPanel or _G.WFOAuctionPanel
local got = {}
if panelF then
  panelF.GetParent = function() return ah end
  panelF.SetFrameStrata = function(_, s) got.s = s end
  panelF.SetFrameLevel = function(_, n) got.l = n end
  panelF.GetFrameLevel = function() return got.l or 6 end
end
setup(layer("MEDIUM", 40), layer("HIGH", 12, { layer("HIGH", 57) }))
local s, l = ns._AHRaisePanel()
check("panneau : au-dessus de tout ce qui est dans sa couche", s == "HIGH" and l == 67 and got.s == "HIGH" and got.l == 67, tostring(s) .. " " .. tostring(l))
setup(layer("HIGH", 12), layer("DIALOG", 3, { layer("DIALOG", 8) }))
s, l = ns._AHRaisePanel()
check("éléments d'un autre addon dans une couche plus haute : le panneau y monte, au-dessus", s == "DIALOG" and l == 18 and got.s == "DIALOG")
local hidden = layer("FULLSCREEN", 90); hidden._shown = false
setup(layer("HIGH", 5), hidden, layer("TOOLTIP", 500), layer("FULLSCREEN_DIALOG", 200))
s, l = ns._AHRaisePanel()
check("cadre caché, infobulles et menus : jamais suivis (nos menus restent devant)", s == "HIGH" and l == 15)
setup()
print(fails == 0 and "=== ONGLET HV OK ===" or ("=== " .. fails .. " ÉCHECS ==="))
if fails > 0 then os.exit(1) end
