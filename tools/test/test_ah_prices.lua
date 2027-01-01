-- Prix de l'hôtel des ventes (demande du 11/12/2026 : « le prix de vente hv n'est pas souvent le bon ») : le plus récent
-- l'emporte, d'où qu'il vienne ; trop vieux, il n'est plus montré ; les variantes (« du singe ») ont le leur ; ce que la
-- fenêtre du jeu affiche met les prix à jour ; bonnes affaires ; prix d'un lot en vente ; partage avec la guilde.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local CLOCK = 1000
function GetTime() return CLOCK end
local SELL = {}
GetItemInfo = function(x)
  local id = tonumber(x) or tonumber(tostring(x):match("item:(%d+)"))
  if id and id < 900000 then return "Objet " .. id, "|Hitem:" .. id .. "|h[x]|h", 2, 10, 1, "", "", 20, "", "i", SELL[id] or 1 end
end
C_Item.GetItemInfo = GetItemInfo
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
AuctionHouseFrame = MockFrame.new("AuctionHouseFrame"); AuctionHouseFrame._shown = true
local d, DAY, now = ns:AHData(), 86400, time()
local day = math.floor(now / DAY)

-- Qui a raison ? Le dernier à avoir lu
d.t, d.prices[100] = now - 5 * DAY, { p = 1000, n = 1 }
local p, t, who = ns:AHPriceInfo(100)
check("ta lecture d'il y a 5 jours, faute de mieux", p == 1000 and who == "me" and ns.AHAge(t) == "il y a 5 j", ns.AHAge(t))
d.guild = { [100] = { p = 800, t = now - DAY, by = "Thrallia-Hurlesang" } }
local _, by
p, t, who, by = ns:AHPriceInfo(100)
check("prix d'hier lu par un membre : il passe devant", p == 800 and who == "guild" and by == "Thrallia-Hurlesang" and ns.AHAge(t) == "hier")
d.reagents = { [100] = { p = 900, t = now - 60 } }
p, t, who = ns:AHPriceInfo(100)
check("vu par toi à l'instant : il passe devant, sans âge affiché", p == 900 and who == "me" and ns.AHAge(t) == nil)
ns.AHSetReagent(d, 101, 50, now - 20 * DAY)
check("lu il y a 20 jours : plus montré", ns:AHPriceInfo(101) == nil)
d.hist = { [102] = (day - 3) .. ":400," .. (day - 2) .. ":600," .. (day - 1) .. ":500" }
check("plus en vente : le dernier jour où on l'a vu", ns:AHPrice(102) == 500 and ns.AHAge(select(2, ns:AHPriceInfo(102))) == "hier")
check("prix habituel : celui du milieu, pas la moyenne", ns:AHHistory(102) == 500)
-- Autre addon : plus ancien que le tien, il ne passe pas devant
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return id == 100 and 777 or id == 103 and 42 or nil end, GetAuctionAgeByItemID = function() return 2 end } } }
CLOCK = CLOCK + 1000
check("autre addon, plus vieux : ton prix reste", ns:AHPrice(100) == 900)
check("autre addon, seul à connaître : utilisé", ns:AHPrice(103) == 42)
Auctionator = nil
CLOCK = CLOCK + 1000

-- Variantes : le lien porte un bonus, l'hôtel des ventes un suffixe ; la correspondance s'apprend
local SINGE = "|cff1eff00|Hitem:15267::::::::60:1485::1:1:12721|h[Brutaliseur du singe]|h|r"
check("lien d'une variante : son bonus", ns._AHBonus(SINGE) == 12721 and ns._AHBonus("item:15267") == nil)
local ROWS, KEYS, SENT_KEYS = {}, {}, {}
local function key(id, suf) return { itemID = id, itemLevel = 0, itemSuffix = suf or 0 } end
local ITEMS = {}
C_AuctionHouse = {
  SendBrowseQuery = function() C_Timer.After(0, function() FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") end) end,
  GetBrowseResults = function() return ROWS end, HasFullBrowseResults = function() return true end,
  SearchForItemKeys = function(keys)
    SENT_KEYS[#SENT_KEYS + 1] = #keys
    ROWS = {}
    for _, k in ipairs(keys) do ROWS[#ROWS + 1] = { itemKey = k, minPrice = k.itemID * 10, totalQuantity = 3 } end
    C_Timer.After(0, function() FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") end)
  end,
  GetNumItemSearchResults = function() return #ITEMS end, GetItemSearchResultInfo = function(_, i) return ITEMS[i] end,
  GetNumCommoditySearchResults = function() return 0 end,
  GetNumOwnedAuctions = function() return #KEYS end, GetOwnedAuctionInfo = function(i) return KEYS[i] end,
}
FireEvent("AUCTION_HOUSE_SHOW"); RunTimers()
check("sans correspondance apprise : aucun prix inventé", ns:AHPriceInfo(15267, SINGE) == nil)
ITEMS = { { itemKey = key(15267, 77), quantity = 1, buyoutAmount = 30000, auctionID = 1, itemLink = SINGE }, { itemKey = key(15267, 77), quantity = 1, buyoutAmount = 0, auctionID = 2, itemLink = SINGE } }
FireEvent("ITEM_SEARCH_RESULTS_UPDATED", key(15267, 77)); RunTimers()
check("fiche ouverte dans la fenêtre du jeu : prix de la variante noté en passant, enchère sans achat immédiat ignorée", ns:AHPriceInfo(15267, SINGE) == 30000)
check("variante pas dite : la moins chère connue", ns:AHPriceInfo(15267) == 30000)
-- Variante absente de la liste du jour (23/12/2026 : « du singe » à 8 po 40, lu 7 jours plus tôt, devant une liste à 2 po 60)
do
  local real = time
  local keep = ITEMS
  time = function(t) if t then return real(t) end return real() + 7 * 86400 end
  ITEMS = { { itemKey = key(15267, 78), quantity = 1, buyoutAmount = 26000, auctionID = 3, itemLink = "x" }, { itemKey = key(15267, 79), quantity = 1, buyoutAmount = 34900, auctionID = 4, itemLink = "x" } }
  FireEvent("ITEM_SEARCH_RESULTS_UPDATED", key(15267)); RunTimers()
  local p, t = ns:AHPriceInfo(15267, SINGE)
  check("vieux prix d'une variante : jamais plus que la moins chère du moment", p == 26000 and ns.AHAge(t) == nil, tostring(p) .. " " .. tostring(ns.AHAge(t)))
  ITEMS = { { itemKey = key(15267, 0), quantity = 1, buyoutAmount = 41000, auctionID = 5, itemLink = SINGE } }
  FireEvent("ITEM_SEARCH_RESULTS_UPDATED", key(15267)); RunTimers()
  check("offre sans variante dans sa clé : reconnue à son lien", ns:AHPriceInfo(15267, SINGE) == 41000, ns:AHPriceInfo(15267, SINGE))
  ITEMS = { { itemKey = key(15267, 78), quantity = 1, buyoutAmount = 26000, auctionID = 3, itemLink = "x" } }
  FireEvent("ITEM_SEARCH_RESULTS_UPDATED", key(15267)); RunTimers()
  check("variante lue aujourd'hui, plus chère : son prix à elle", ns:AHPriceInfo(15267, SINGE) == 41000)
  time, ITEMS = real, keep
  ns:AHData().variants[15267] = "77:30000@" .. math.floor(time() / 3600)
end
ROWS = { { itemKey = key(200), minPrice = 70, totalQuantity = 5 }, { itemKey = key(200), minPrice = 60, totalQuantity = 5 } }
FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED"); RunTimers()
check("recherche faite dans la fenêtre du jeu : le plus bas est noté", ns:AHPrice(200) == 60)

-- Beaucoup d'objets d'un coup : 50 par demande
local many, found = {}, nil
for i = 1, 120 do many[i] = key(1000 + i) end
ns:AHLookKeys(many, function(f) found = f end)
for _ = 1, 5 do RunTimers() end
check("120 objets : trois demandes (50, 50, 20)", table.concat(SENT_KEYS, ",") == "50,50,20", table.concat(SENT_KEYS, ","))
check("chaque objet a son prix", found and found["1001:0:0"].p == 10010 and found["1120:0:0"].p == 11200)

-- Bonnes affaires
CHAT = {}
SELL[300], SELL[301], SELL[308] = 2000, 2000, 1500
d.hist[302] = (day - 3) .. ":100000," .. (day - 2) .. ":110000," .. (day - 1) .. ":90000"
d.hist[303] = (day - 1) .. ":100000"
d.hist[304] = (day - 3) .. ":1000," .. (day - 2) .. ":1000," .. (day - 1) .. ":1000"
ns.DisenchantOf = function(_, id) if id == 305 then return 50000, false elseif id == 306 then return 50000, true end end
ns.MyProfessionRanks = function() return { [333] = 300 } end
ROWS = {}
for id, price in pairs({ [300] = 1000, [301] = 1001, [308] = 1000, [302] = 60000, [303] = 10000, [304] = 700, [305] = 20000, [306] = 20000, [307] = 5 }) do ROWS[#ROWS + 1] = { itemKey = key(id), minPrice = price, totalQuantity = 1 } end
ROWS[#ROWS + 1] = { itemKey = key(302, 5), minPrice = 100, totalQuantity = 1 }
ns:ScanAH(); for _ = 1, 3 do RunTimers() end
local kinds = {}
for _, x in ipairs(ns:AHDeals()) do kinds[x.id] = x.kind end
check("10 pa sous le prix du marchand : affaire ; 9 pa 99 : non", kinds[300] == "vendor" and kinds[301] == nil)
check("5 pa de gain au marchand : ça ne vaut pas la peine", kinds[308] == nil)
check("40 % sous le prix habituel (3 jours connus) : affaire", kinds[302] == "market")
check("un seul jour connu : pas de conclusion", kinds[303] == nil)
check("gain de quelques cuivres : passé sous silence", kinds[304] == nil)
check("enchanteur : moins cher que ses composants ; prix d'un composant inconnu : non", kinds[305] == "dis" and kinds[306] == nil)
check("la variante n'est pas comparée au prix de l'objet de base", #ns:AHDeals() == 3)
check("rangées : marchand, désenchantement, prix habituel", ns:AHDeals()[1].kind == "vendor" and ns:AHDeals()[2].kind == "dis" and ns:AHDeals()[3].kind == "market")
check("rien n'est écrit dans la discussion", #CHAT == 0)

-- Tes enchères : le montant d'un lot, pour un seul ou pour tout ? Reconnu d'après ta propre mise en vente
KEYS = { { auctionID = 5, itemKey = key(400), status = 0, quantity = 20, buyoutAmount = 2000 } }
d.posts = { [400] = { { t = now, p = 100, n = 20 } } }
check("lot de 20 à 20 pa : 1 pa l'unité, retenu", ns:AHOwned()[1].p == 100 and ns.db.ahLotPrice == "lot")
ns.db.ahLotPrice, d.posts[400] = nil, { { t = now, p = 2000, n = 20 } }
check("même montant, vendu 20 pa pièce : c'est le prix d'un seul", ns:AHOwned()[1].p == 2000 and ns.db.ahLotPrice == "unit")

-- Guilde : seulement ce qui a changé, le plus important d'abord
SENT = {}
d.prices, d.reagents, d.t = { [500] = { p = 1000, n = 1 }, [501] = { p = 1000, n = 1 }, [502] = { p = 1000, n = 1 } }, {}, time()
d.variants = {}
d.guild = { [500] = { p = 1030, t = time() - 3600, by = "Thrallia-Hurlesang" }, [501] = { p = 3000, t = time() - 3600, by = "Thrallia-Hurlesang" } }
d.ahSharedT = nil
CLOCK = CLOCK + 5000
ns:ShareAHPrices(); for _ = 1, 5 do RunTimers() end
local body
for _, s in ipairs(SENT) do body = s[2]:match("^1~H~(.*)$") or body end
check("prix à 5 % près de celui de la guilde : pas renvoyé", body and select(2, body:gsub(",", "")) == 1, body)
-- Prix montré au ramassage : jamais celui d'une autre variante, ni celui d'un vendeur isolé
local HOUR = math.floor(time() / 3600)
d.prices, d.reagents, d.guild, d.hist = {}, {}, {}, {}
d.variants = { ["15268:1001"] = "1000@" .. HOUR, ["15268:1002"] = "6500@" .. HOUR }; d.variantsV = nil -- (sauvegarde d'avant : rangée à la première lecture)
check("variante inconnue : le prix de la moins chère, pas 65 pa", ns:AHValue(15268) == 1000)
d.prices = { [600] = { p = 90000, n = 1 }, [601] = { p = 90000, n = 1 }, [602] = { p = 90000, n = 8 } }
local day = math.floor(time() / 86400)
d.hist = { [601] = (day - 3) .. ":3000," .. (day - 2) .. ":3000," .. (day - 1) .. ":3000" }
check("une seule offre, jamais vue avant : aucun prix annoncé", ns:AHValue(600) == nil)
check("au-dessus de son prix habituel : le prix habituel", (ns:AHValue(601) or 0) < 30000)
check("plusieurs offres : le prix du moment", ns:AHValue(602) == 90000)

-- Variante la moins chère : refaite pour le seul objet dont un prix change, toujours égale à un calcul complet
do
  local seed = 7
  local function rnd(n) seed = (seed * 16807) % 2147483647 return seed % n + 1 end
  local V = {}
  for i = 1, 400 do V[(16000 + rnd(40)) .. ":" .. (1000 + rnd(30))] = (100 * rnd(90)) .. "@" .. (HOUR - rnd(4) + 1) end
  d.prices, d.reagents, d.guild, d.hist, d.variants = {}, {}, {}, {}, V; d.variantsV = nil; ns:AHData()
  check("une chaîne par objet, plus une clé par variante", d.variantsV == 2 and type(next(d.variants)) == "number")
  local function all() local out = {} for id = 16001, 16040 do out[#out + 1] = tostring((ns:AHPriceInfo(id))) end return table.concat(out, ",") end
  local function copy() local c = {} for k, v in pairs(d.variants) do c[k] = v end return c end
  local same = true
  for _ = 1, 25 do
    ROWS = {}
    for _ = 1, 6 do ROWS[#ROWS + 1] = { itemKey = key(16000 + rnd(40), 1000 + rnd(34)), minPrice = 100 * rnd(90), totalQuantity = 1 } end
    CLOCK = CLOCK + 10
    FireEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED"); RunTimers()
    local now1 = all()
    d.variants = copy() -- (autre table : tout est rangé à nouveau)
    same = same and now1 == all()
  end
  check("variantes : le prix suivi un par un est celui d'un calcul complet", same)
end

-- Fin d'une longue lecture : l'historique avance par paquets, la déconnexion le termine, la liste n'est pas gardée
do
  local frame, send = nil, C_AuctionHouse.SendBrowseQuery
  C_AuctionHouse.SendBrowseQuery = function()
    for f in pairs(EVENT_FRAMES) do if f._events.AUCTION_HOUSE_BROWSE_RESULTS_ADDED and f._scripts.OnUpdate then frame = f end end
    send()
  end
  ROWS = {}
  for i = 1, 1700 do ROWS[i] = { itemKey = key(20000 + i), minPrice = 100 + i, totalQuantity = 1 } end
  local function known() local n = 0 for i = 1, 1700 do if d.hist[20000 + i] then n = n + 1 end end return n end
  local after, queue = C_Timer.After, {}
  C_Timer.After = function(_, f) queue[#queue + 1] = f end
  local function image() local q = queue; queue = {} for _, f in ipairs(q) do f() end end
  d.hist = {}
  ns:ScanAH(); image()
  check("lecture finie, historique pas encore écrit d'un bloc", not ns:IsScanning() and known() == 0)
  local fine = 0; debugprofilestop = function() fine = fine + 1 return fine end -- (horloge fine du jeu : 2,5 ms par image)
  image(); check("image suivante : une petite tranche", known() > 0 and known() < 500, known())
  FireEvent("PLAYER_LOGOUT"); check("déconnexion : l'historique est terminé", known() == 1700, known())
  debugprofilestop = nil
  for _ = 1, 8 do image() end
  check("la liste des offres n'est plus tenue en mémoire", frame ~= nil and frame._scripts.OnEvent == nil)
  ns:ScanAH(); for _ = 1, 12 do image() end
  check("seconde lecture : tout est rangé", known() == 1700 and not ns:IsScanning())
  C_Timer.After, C_AuctionHouse.SendBrowseQuery = after, send
end
print(fails == 0 and "=== PRIX HV OK ===" or ("=== " .. fails .. " ÉCHECS ==="))
if fails > 0 then os.exit(1) end
