-- Argent des ventes en route (23/12/2026) : le jeu annonce une vente, l'argent arrive plus tard par courrier
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ERR_AUCTION_SOLD_S = "Un acheteur a été trouvé pour votre enchère |2 %s."
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (v ~= nil and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local T = 1000000; time = function() return T end
ns.AHDepositFor = function() return 100 end
ns.AHCutRate = function() return 0.05 end
local r = ns:MyInventory()
r.sales, r.mailGold = nil, nil
check("rien vendu : rien à dire", ns:SalesPending() == nil)
check("message français : le nom", ns._SaleName("Un acheteur a été trouvé pour votre enchère de Serre cruelle.") == "de Serre cruelle", ns._SaleName("Un acheteur a été trouvé pour votre enchère de Serre cruelle."))
check("autre message : rien", ns._SaleName("Vous recevez un objet.") == nil)
-- Annonce (numéro) et message (nom) de la même vente ; autre vente connue du message seulement ; un lot pareil reste en vente
r.ah = { { 11, 1, T + 9000, 501, 20000, "Serre cruelle" }, { 12, 2, T + 9000, 502, 50000, "Cuir de diablosaure" }, { 12, 2, T + 9000, 503, 60000, "Cuir de diablosaure" } }
FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère de Serre cruelle.")
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 4, "Un acheteur a été trouvé pour votre enchère de Serre cruelle.", 501)
FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère de Cuir de diablosaure.")
RunTimers()
local o = ns:SalesPending()
check("deux ventes, chacune une fois", o and #o.list == 2, o and #o.list)
check("montant : prix, moins 5 %, plus le dépôt", o and o.coming == 19000 + 100 + 95000 + 200, o and o.coming)
check("le lot le moins cher est parti, l'autre reste", #r.ah == 1 and r.ah[1][4] == 503)
check("une heure par défaut", o.list[1].eta == T + 3600)
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 5, "x", 503); RunTimers()
check("expirée : retirée, pas d'argent", #r.ah == 0 and #ns:SalesPending().list == 2)
-- Boîte ouverte : montant exact et heure ; relue, rien n'est compté deux fois
local BOX = { { "seller_temp_invoice", "Serre cruelle", "A", 20000, 20000, 150, 1000, 60, 21, 40 } }
local GOLD = { 0 }
GetInboxNumItems = function() return #BOX end
GetInboxHeaderInfo = function(i) return nil, nil, "HV", "s", GOLD[i] end
GetInboxInvoiceInfo = function(i) return unpack(BOX[i], 1, 10) end
unpack = unpack or table.unpack
GetGameTime = function() return 21, 10 end
FireEvent("MAIL_INBOX_UPDATE"); check("boîte fermée : rien ne change", ns:SalesPending().coming == 114300)
FireEvent("MAIL_SHOW"); FireEvent("MAIL_INBOX_UPDATE"); FireEvent("MAIL_INBOX_UPDATE")
o = ns:SalesPending()
check("montant exact du courrier", #o.list == 2 and o.coming == 19150 + 95200 and o.list[1].exact, o.coming)
check("heure du courrier", o.list[1].eta == T + 1800, o.list[1].eta - T)
FireEvent("MAIL_CLOSED")
-- Plus tard : arrivé, puis pris
T = T + 4000; o = ns:SalesPending()
check("arrivé : à prendre", #o.list == 0 and o.here == 19150 + 95200, o.here)
BOX, GOLD = { { "seller" }, { "seller" } }, { 19150, 95200 }
FireEvent("MAIL_SHOW"); FireEvent("MAIL_INBOX_UPDATE")
check("dans la boîte : une seule fois", ns:SalesPending().here == 114350, ns:SalesPending().here)
BOX, GOLD = {}, {}
FireEvent("MAIL_INBOX_UPDATE"); check("pris : plus rien", ns:SalesPending() == nil)
FireEvent("MAIL_CLOSED")
-- Vente dont le prix n'a jamais été vu : dite sans montant
FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère de Truc."); RunTimers()
o = ns:SalesPending(); check("prix jamais vu : montant inconnu", o and o.unknown == 1 and o.coming == 0)
-- Liste de tes ventes : une vendue donne le temps avant l'argent
r.sales = nil
C_AuctionHouse = C_AuctionHouse or {}
C_AuctionHouse.GetNumOwnedAuctions = function() return 1 end
C_AuctionHouse.GetOwnedAuctionInfo = function() return { auctionID = 601, itemKey = { itemID = 11 }, itemLink = "|Hitem:11|h[Serre cruelle]|h", status = 1, quantity = 1, timeLeftSeconds = 600, buyoutAmount = 20000 } end
ns:NoteOwnedAuctions(); ns:NoteOwnedAuctions()
o = ns:SalesPending(); check("liste du jeu : vendue, arrive dans 10 min", o and #o.list == 1 and o.list[1].eta == T + 600)
r.sales = nil
FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère de Serre cruelle."); RunTimers(); ns:NoteOwnedAuctions()
o = ns:SalesPending(); check("message puis liste : une seule vente, avec son montant", #o.list == 1 and o.list[1].name == "Serre cruelle" and o.coming == 19100, #o.list .. " / " .. o.coming)
local L = {}; local tt = { AddLine = function(_, a) L[#L + 1] = tostring(a) end, AddDoubleLine = function(_, a, b) L[#L + 1] = a .. " = " .. b end }
ns.SalesTip(tt); check("infobulle : objet, montant, minutes", table.concat(L, "\n"):find("Serre cruelle = .*10 min") ~= nil, table.concat(L, " / "))
-- Mise en vente depuis la fenêtre du jeu, hôtel des ventes refermé aussitôt : la vente a son montant
do
  hooksecurefunc = function(t, k, f) local old = t[k]; t[k] = function(...) local x = old(...); f(...); return x end end
  local AH = C_AuctionHouse
  for _, k in ipairs({ "PlaceBid", "StartCommoditiesPurchase", "PostItem", "PostCommodity", "ConfirmPostItem", "ConfirmPostCommodity" }) do AH[k] = function() end end
  AH.GetNumOwnedAuctions = function() return 0 end
  local names = { [7075] = "Essence de terre", [22] = "Bottes du vent" }
  C_Item.GetItemID = function(loc) return loc end
  C_Item.GetItemNameByID = function(id) return names[id] end
  r.sales, r.ah = nil, nil
  FireEvent("AUCTION_HOUSE_SHOW")
  AH.PostCommodity(7075, 3, 2, 30000); FireEvent("AUCTION_HOUSE_AUCTION_CREATED", 801)
  AH.PostItem(22, 1, 1, nil, 80000); FireEvent("AUCTION_HOUSE_AUCTION_CREATED", 802)
  FireEvent("AUCTION_HOUSE_CLOSED")
  check("notées dès le clic, avec leur prix", #r.ah == 2 and r.ah[1][4] == 801 and r.ah[1][5] == 30000 and r.ah[2][3] == T + 7200, #(r.ah or {}))
  FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère d'Essence de terre."); RunTimers()
  o = ns:SalesPending()
  check("vente juste après : son montant", o and #o.list == 1 and o.unknown == 0 and o.coming == 57000 + 200, o and o.coming)
  -- La liste n'est plus là (rechargement, autre session) : le prix de ta dernière mise en vente
  r.sales, r.ah = nil, {}
  FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère d'Essence de terre."); RunTimers()
  o = ns:SalesPending(); check("sans la liste : la dernière mise en vente", o and o.coming == 57200 and o.list[1].name == "Essence de terre", o and o.coming)
end
print(fails == 0 and "VENTES EN ROUTE OK" or fails .. " échec(s)"); os.exit(fails == 0 and 0 or 1)
