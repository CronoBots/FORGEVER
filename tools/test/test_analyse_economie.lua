-- Analyse du 24/12/2026, hôtel des ventes : objets postés un par un, tendance sur le dernier prix lu, variantes à part
-- dans le Portefeuille ; recettes : compétence du livre de Forever ; classement : la parole du joueur fait foi.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
ERR_AUCTION_SOLD_S = "Un acheteur a été trouvé pour votre enchère |2 %s."
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local DAY = 86400

-- 1) Trois objets postés d'un clic : trois enchères, chaque vente compte pour un
do
  ns.AHDepositFor = function() return 100 end
  ns.AHCutRate = function() return 0.05 end
  hooksecurefunc = function(t, k, f) local old = t[k]; t[k] = function(...) local x = old(...); f(...); return x end end
  local AH = C_AuctionHouse
  for _, k in ipairs({ "PlaceBid", "StartCommoditiesPurchase", "PostItem", "PostCommodity", "ConfirmPostItem", "ConfirmPostCommodity" }) do AH[k] = function() end end
  AH.GetNumOwnedAuctions = function() return 0 end
  local names = { [7075] = "Essence de terre", [22] = "Bottes du vent" }
  C_Item.GetItemID = function(loc) return loc end
  C_Item.GetItemNameByID = function(id) return names[id] end
  local r = ns:MyInventory()
  r.sales, r.ah = nil, nil
  local d = ns:AHData(true)
  d.sold, d.posts = nil, nil
  FireEvent("AUCTION_HOUSE_SHOW")
  AH.PostItem(22, 1, 3, nil, 80000)
  FireEvent("AUCTION_HOUSE_AUCTION_CREATED", 901); FireEvent("AUCTION_HOUSE_AUCTION_CREATED", 902); FireEvent("AUCTION_HOUSE_AUCTION_CREATED", 903)
  FireEvent("AUCTION_HOUSE_CLOSED")
  check("trois enchères d'un objet chacune", #r.ah == 3 and r.ah[1][2] == 1 and r.ah[3][4] == 903 and r.ah[2][5] == 80000, #(r.ah or {}))
  check("une seule ligne dans tes mises en vente, pour 3", #d.posts[22] == 1 and d.posts[22][1].n == 3 and d.posts[22][1].each == true)
  FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère de Bottes du vent."); RunTimers()
  local o = ns:SalesPending()
  check("une vente annoncée : le montant d'un seul objet", o and #o.list == 1 and o.coming == 76000 + 100, o and o.coming)
  check("deux enchères encore en vente", #r.ah == 2, #r.ah)
  local sold = 0
  for _, s in ipairs(d.sold or {}) do if s.id == 22 then sold = sold + s.n end end
  check("relevé des ventes : un objet", sold == 1, sold)
  -- liste perdue (rechargement) : la vente suivante vaut toujours un objet
  r.ah = {}
  FireEvent("CHAT_MSG_SYSTEM", "Un acheteur a été trouvé pour votre enchère de Bottes du vent."); RunTimers()
  o = ns:SalesPending()
  check("sans la liste : encore un seul objet par vente", o and o.coming == 2 * (76000 + 100), o and o.coming)
  -- une marchandise garde son lot entier
  r.sales, r.ah = nil, nil
  FireEvent("AUCTION_HOUSE_SHOW")
  AH.PostCommodity(7075, 3, 4, 30000); FireEvent("AUCTION_HOUSE_AUCTION_CREATED", 910)
  check("marchandise : une enchère pour le lot", #r.ah == 1 and r.ah[1][2] == 4)
  -- un seul objet posté, puis un autre : rien ne traîne
  AH.PostItem(22, 1, 1, nil, 50000); FireEvent("AUCTION_HOUSE_AUCTION_CREATED", 911)
  check("un seul objet : une enchère", #r.ah == 2 and r.ah[2][2] == 1 and r.ah[2][5] == 50000)
  FireEvent("AUCTION_HOUSE_CLOSED")
end

-- 2) Tendances : « maintenant » est le dernier prix lu aujourd'hui
do
  local old = C_Item.GetItemInfoInstant
  C_Item.GetItemInfoInstant = function(l)
    local id = tonumber(l) or tonumber(tostring(l):match("item:(%d+)"))
    if id == 2589 or id == 2592 then return id, "x", "x", "", 134400, 7, 5 end
    return old and old(l)
  end
  GetItemInfoInstant = C_Item.GetItemInfoInstant
  local d = ns:AHData()
  local now = time()
  local day = math.floor(now / DAY)
  d.t = now
  d.hist = { [2589] = (day - 4) .. ":100," .. (day - 3) .. ":100," .. (day - 2) .. ":100," .. (day - 1) .. ":100," .. day .. ":100",
    [2592] = (day - 4) .. ":100," .. (day - 3) .. ":100," .. (day - 2) .. ":100," .. (day - 1) .. ":300" }
  d.prices[2589] = { p = 300, n = 5 } -- (lu à 100 ce matin, à 300 ce soir : l'historique garde le plus bas du jour)
  d.prices[2592] = nil
  ns._AHTrendsStale()
  local t = ns:AHTrends()
  local up, yday
  for _, x in ipairs(t.up) do if x.id == 2589 then up = x elseif x.id == 2592 then yday = x end end
  check("hausse dans la journée : montrée, au dernier prix lu", up and up.now == 300 and math.abs(up.pct - 200) < 0.01 and not up.old, up and up.now)
  check("dernier relevé d'hier : la ligne le dit", yday and yday.old == true and yday.now == 300)
  check("même lecture : pas de recalcul", ns:AHTrends() == t)
  ns._AHTrendsStale()
  check("un prix noté : la liste est refaite", ns:AHTrends() ~= t)
end

-- 3) Portefeuille : chaque variante a sa ligne
do
  local d = ns:AHData(true)
  local now = time()
  d.buys = {
    { t = now - 2 * DAY, id = 15267, suf = 77, n = 1, p = 100000, link = "|cff1eff00|Hitem:15267::::::77:::::|h[Objet du singe]|h|r" },
    { t = now - 2 * DAY, id = 15267, suf = 78, n = 1, p = 10000, link = "|cff1eff00|Hitem:15267::::::78:::::|h[Objet de l'ours]|h|r" },
    { t = now - 2 * DAY, id = 601, n = 2, p = 2000 },
  }
  d.sold = { { t = now - DAY, id = 15267, n = 1, a = 20000, k = 1 }, { t = now - DAY, id = 601, n = 1, a = 3000, k = 2 } }
  local p = ns:AHPortfolio(30)
  local a, b, c
  for _, x in ipairs(p.rows) do if x.id == 15267 and x.suf == 77 then a = x elseif x.id == 15267 and x.suf == 78 then b = x elseif x.id == 601 then c = x end end
  check("deux variantes : deux lignes, chacune à son prix", a and b and a.avg == 100000 and b.avg == 10000 and p.n == 3, p.n)
  check("leur revente n'est attribuée à aucune : pas de fausse perte", a.sold == 0 and b.sold == 0 and a.mixed and b.mixed and a.gain == 0 and b.gain == 0)
  check("un objet sans variante : compté comme avant", c and c.sold == 1 and c.gain == 2000 and not c.mixed, c and c.gain)
  check("gain total : seulement ce qui est sûr", p.gain == 2000, p.gain)
end

-- 4) Recettes : la compétence est celle du livre de Forever
do
  local books = dofile("tools/wt/niveaux_livres.lua")
  local n, bad, rapier = 0, nil, nil
  for line, rows in pairs(ns.RECIPES) do
    for _, row in ipairs(rows) do
      local f = {}
      for v in (row .. "|"):gmatch("([^|]*)|") do f[#f + 1] = v end
      local book = tonumber(f[4])
      local b = book and books[book]
      if b and b[1] == line then
        n = n + 1
        if tonumber(f[2]) ~= b[2] then bad = bad or (f[1] .. " : " .. f[2] .. " au lieu de " .. b[2]) end
      end
      if f[1] == "10005" then rapier = tonumber(f[2]) end
    end
  end
  check("chaque recette à livre changé par Forever porte la compétence du livre (" .. n .. ")", bad == nil and n >= 60, bad or n)
  check("Plans : rapière étincelante en mithril : 215, comme l'infobulle du jeu", rapier == 215, rapier)
  check("Transmutation : feu élémentaire a une recharge", ns.COOLDOWN_RECIPES[25146] == true)
end

-- 5) Classement de tous les joueurs : ce que le joueur dit lui-même fait foi
if ns.WorldMessage and ns.db then
  ns.db.worldRankOff = nil
  ns.db.world = {}
  local t = (GetServerTime and GetServerTime()) or time()
  local victim, cheat = "Victime Honnete-Hurlesang", "Tricheur X-Hurlesang"
  local fake = "1~D~" .. victim .. "^MAGE^" .. t .. "^1584.180.e"
  local kept = ns.WorldMessage(fake, "Tricheur X-", "PARTY")
  if kept then
    local w = ns.db.world[victim]
    local k, fakeS = next(w.runs)
    check("un record relayé est pris tant que le joueur n'a rien dit", fakeS == 180)
    ns.WorldMessage("1~D~" .. victim .. "^MAGE^" .. t .. "^1584.1500.e", "Victime Honnete-", "PARTY")
    check("le joueur lui-même : sa fiche remplace le faux record", ns.db.world[victim].runs[k] == 1500, ns.db.world[victim].runs[k])
    ns.WorldMessage(fake, "Tricheur X-", "PARTY")
    check("le faux record relayé de nouveau n'est plus pris", ns.db.world[victim].runs[k] == 1500, ns.db.world[victim].runs[k])
    -- la table ne grossit pas sans limite (dix envoyeurs : un seul est limité à 100 noms par heure, 25/12/2026)
    for i = 1, 650 do ns.WorldMessage("1~D~Joueur" .. i .. " Test-Hurlesang^MAGE^" .. (t - 1000 + i) .. "^1584.900.e", "Relais" .. i % 10 .. " Y-", "PARTY") end
    local n = 0
    for _ in pairs(ns.db.world) do n = n + 1 end
    check("au plus 600 fiches en mémoire", n <= 600, n)
    check("les plus récentes restent", ns.db.world["Joueur650 Test-Hurlesang"] ~= nil and ns.db.world["Joueur1 Test-Hurlesang"] == nil)
  else
    check("message de classement accepté", false, "refusé")
  end
end
-- 6) Vente faite hors ligne, lue dans son courrier définitif : une fois dans le relevé, à sa date
do
  unpack = unpack or table.unpack
  local now = time()
  local names = { [11] = "Serre cruelle", [12] = "Cuir épais" }
  C_Item.GetItemNameByID = function(id) return names[id] end
  local d = ns:AHData(true)
  d.buys = { { t = now - 6 * DAY, id = 11, n = 2, p = 20000, w = ns.charKey }, { t = now - 6 * DAY, id = 12, n = 1, p = 500, w = ns.charKey } }
  d.sold, d.posts = nil, { [11] = { { t = now - 5 * DAY, p = 20000, n = 1, each = true } } }
  local r = ns:MyInventory(); r.sales, r.ah, r.invSeen = nil, {}, nil
  -- (type, nom, acheteur, enchère, achat immédiat, dépôt, commission, délai, heure, minute, quantité)
  local BOX = { { "seller", "Serre cruelle", "Ana", 20000, 20000, 150, 1000, 0, 0, 0, 1 } }
  local LEFT = { 28 }
  GetInboxNumItems = function() return #BOX end
  GetInboxHeaderInfo = function(i) return nil, nil, "HV", "s", 19150, 0, LEFT[i] end
  GetInboxInvoiceInfo = function(i) return unpack(BOX[i], 1, 11) end
  GetGameTime = function() return 21, 10 end
  FireEvent("MAIL_SHOW"); FireEvent("MAIL_INBOX_UPDATE")
  check("courrier définitif : la vente entre dans le relevé", d.sold and #d.sold == 1 and d.sold[1].id == 11 and d.sold[1].a == 19000 and d.sold[1].n == 1, d.sold and #d.sold)
  check("à sa date (courrier vieux de deux jours)", d.sold and d.sold[1] and math.abs(d.sold[1].t - (now - 2 * DAY)) < 5)
  FireEvent("MAIL_INBOX_UPDATE"); FireEvent("MAIL_SHOW"); FireEvent("MAIL_INBOX_UPDATE")
  check("boîte relue : rien n'est compté deux fois", #d.sold == 1, #d.sold)
  local p = ns:AHPortfolio(30)
  local row
  for _, x in ipairs(p.rows) do if x.id == 11 then row = x end end
  check("Portefeuille : un revendu, un restant, gain réel", row and row.sold == 1 and row.left == 1 and row.gain == 9000, row and row.gain)
  -- un second courrier identique (même acheteur, même prix) : une seconde vente
  BOX[2], LEFT[2] = { "seller", "Serre cruelle", "Ana", 20000, 20000, 150, 1000, 0, 0, 0, 1 }, 30
  FireEvent("MAIL_INBOX_UPDATE")
  check("deux courriers pareils : deux ventes", #d.sold == 2 and d.sold[1].t > d.sold[2].t, #d.sold)
  -- une vente déjà notée par son courrier provisoire n'est pas recomptée quand le courrier devient définitif
  BOX, LEFT = { { "seller_temp_invoice", "Cuir épais", "Bob", 3000, 3000, 10, 150, 60, 21, 40, 1 } }, { 30 }
  FireEvent("MAIL_INBOX_UPDATE")
  local n12 = 0
  for _, o in ipairs(d.sold) do if o.id == 12 then n12 = n12 + 1 end end
  check("courrier provisoire : noté", n12 == 1, n12)
  BOX[1][1] = "seller"
  FireEvent("MAIL_INBOX_UPDATE"); FireEvent("MAIL_INBOX_UPDATE")
  n12 = 0
  for _, o in ipairs(d.sold) do if o.id == 12 then n12 = n12 + 1 end end
  check("le même courrier devenu définitif : toujours une seule vente", n12 == 1 and #d.sold == 3, n12 .. " / " .. #d.sold)
  -- un objet que tu n'as ni posté ni acheté avec l'addon : pas dans le relevé (le Portefeuille ne suit que tes achats)
  BOX[2], LEFT[2] = { "seller", "Objet inconnu", "Zed", 500, 500, 1, 25, 0, 0, 0, 1 }, 30
  FireEvent("MAIL_INBOX_UPDATE")
  check("objet inconnu : rien d'ajouté, sans erreur", #d.sold == 3, #d.sold)
end
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("ÉCONOMIE ET DIVERS (ANALYSE) OK")
