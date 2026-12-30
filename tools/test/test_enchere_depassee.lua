-- Enchère dépassée (30/12/2026) : un mot à l'écran avec l'objet quand un autre joueur passe devant ta mise
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ERR_AUCTION_OUTBID_S = "Votre enchère sur %s a été dépassée."
ERR_AUCTION_SOLD_S = "Un acheteur a été trouvé pour votre enchère |2 %s."
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local T = 1000000; time = function() return T end
local said = {}
local realNotice = ns.Notice
ns.Notice = function(m) said[#said + 1] = tostring(m) end
local LINK = "|cffa335ee|Hitem:15062::::::::60:::::|h[Jambières de diablosaure]|h|r"

-- La phrase du jeu
check("phrase du jeu : le nom de l'objet", ns._OutbidName("Votre enchère sur Jambières de diablosaure a été dépassée.") == "Jambières de diablosaure", ns._OutbidName("Votre enchère sur Jambières de diablosaure a été dépassée."))
check("phrase du jeu avec un lien : le nom sans ses codes", ns._OutbidName("Votre enchère sur " .. LINK .. " a été dépassée.") == "Jambières de diablosaure")
check("autre phrase : rien", ns._OutbidName("Vous recevez un objet.") == nil and ns._OutbidName("Un acheteur a été trouvé pour votre enchère de Serre cruelle.") == nil)
check("rien à lire : rien, sans erreur", ns._OutbidName(nil) == nil and ns._OutbidName("") == nil)

-- Réglage coupé au départ : rien à l'écran
check("réglage présent, coupé au départ", ns.ConfortRow("ahOutbid") ~= nil and ns:ConfortOn("ahOutbid") == false)
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 3, "Jambières de diablosaure", 700); RunTimers()
check("réglage coupé : pas un mot", #said == 0, said[1])
ns:SetConfort("ahOutbid", true)

-- L'annonce du jeu et la phrase de la discussion, pour la même enchère : une seule alerte
FireEvent("CHAT_MSG_SYSTEM", "Votre enchère sur Jambières de diablosaure a été dépassée.")
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 3, "Jambières de diablosaure", 701)
RunTimers()
check("annonce et phrase ensemble : une seule alerte, avec le nom", #said == 1 and said[1] == "Enchère dépassée : Jambières de diablosaure", said[1])
-- (ordre inverse, et l'annonce porte la phrase entière)
said = {}
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 3, "Votre enchère sur Jambières de diablosaure a été dépassée.", 702)
FireEvent("CHAT_MSG_SYSTEM", "Votre enchère sur Jambières de diablosaure a été dépassée.")
RunTimers()
check("annonce avec la phrase entière : le nom seul, une fois", #said == 1 and said[1] == "Enchère dépassée : Jambières de diablosaure", said[1])
-- La phrase seule (pas d'annonce) : l'alerte quand même
said = {}
FireEvent("CHAT_MSG_SYSTEM", "Votre enchère sur Serre cruelle a été dépassée."); RunTimers()
check("phrase seule : alerte", #said == 1 and said[1] == "Enchère dépassée : Serre cruelle", said[1])
-- Deux enchères dépassées d'un coup
said = {}
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 3, "Serre cruelle", 703)
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 3, "Cuir de diablosaure", 704)
FireEvent("CHAT_MSG_SYSTEM", "Votre enchère sur Serre cruelle a été dépassée.")
FireEvent("CHAT_MSG_SYSTEM", "Votre enchère sur Cuir de diablosaure a été dépassée.")
RunTimers()
check("deux enchères : deux alertes", #said == 2 and said[1]:find("Serre cruelle", 1, true) and said[2]:find("Cuir de diablosaure", 1, true), #said)

-- Tes mises retenues : le lien de l'objet et ta mise
C_AuctionHouse = C_AuctionHouse or {}
local realBids = C_AuctionHouse.GetBids
C_AuctionHouse.GetBids = function() return { { auctionID = 800, itemLink = LINK, bidAmount = 453000, itemKey = { itemID = 15062 } }, { auctionID = 801 }, "x" } end
FireEvent("BIDS_UPDATED"); RunTimers()
local r = ns:MyInventory()
check("mises retenues, avec leur heure", r.bids and r.bids[800] and r.bids[800][1] == LINK and r.bids[800][2] == 453000 and r.bids[800][3] == T and r.bids[800][4] == 15062 and r.bids[801] ~= nil)
said = {}
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 3, "Jambières de diablosaure", 800); RunTimers()
check("mise connue : le lien de l'objet et ta mise", #said == 1 and said[1]:find(LINK, 1, true) ~= nil and said[1]:find("ta mise : 45", 1, true) ~= nil, said[1])
check("dépassée : ce n'est plus ta mise", r.bids[800] == nil and r.bids[801] ~= nil)
-- Vieilles mises oubliées (une enchère dure 48 h au plus)
T = T + 50 * 3600
C_AuctionHouse.GetBids = function() return {} end
FireEvent("BIDS_UPDATED"); RunTimers()
check("mises de plus de 48 h : oubliées", next(r.bids) == nil)
C_AuctionHouse.GetBids = function() error("pas prêt") end
FireEvent("BIDS_UPDATED"); RunTimers()
check("liste des mises en erreur : rien ne casse", true)
C_AuctionHouse.GetBids = realBids

-- Les autres annonces ne disent rien ; une vente reste une vente
said = {}
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 0, "Serre cruelle", 900)
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 2, "Serre cruelle", 900)
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 5, "x", 901)
FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère de Serre cruelle.")
RunTimers()
check("mise placée, enchère gagnée, expirée, vendue : pas d'alerte", #said == 0, said[1])
check("la vente est toujours comptée", ns:SalesPending() ~= nil and #ns:SalesPending().list == 1)
-- Sans nom ni numéro : l'alerte reste lisible
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 3); RunTimers()
check("annonce vide : « un objet »", #said == 1 and said[1] == "Enchère dépassée : un objet", said[1])
-- En anglais
said = {}
ns.LANG = "en"
FireEvent("AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", 3, "Devilsaur Leggings", 910); RunTimers()
check("en anglais : « Outbid »", #said == 1 and said[1] == "Outbid: Devilsaur Leggings", said[1])
ns.LANG = "fr"
ns.Notice = realNotice
print(fails == 0 and "ENCHÈRE DÉPASSÉE OK" or (fails .. " échec(s)"))
