-- Hôtel des ventes › Portefeuille (24/12/2026) : prix d'achat moyen, gain réel des reventes, ce qui reste à revendre
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|T.-|t", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local d = ns:AHData(true)
local now = time()
local DAY = 86400
d.buys, d.sold = {}, nil
local empty = ns:AHPortfolio(30)
check("sans achat : portefeuille vide", empty.n == 0 and empty.gain == 0 and #empty.rows == 0)

-- 601 : acheté 10 (1000 puis 2000 l'unité, moyenne 1500), 6 revendus pour 12000 → gain 3000, reste 4
-- 602 : acheté 5 à 1000, revendu 8 (dont 3 qu'il avait déjà) pour 4000 → 5 comptés, 2500 reçus, perte 2500
-- 603 : acheté 2 à 5000, rien de revendu ; prix du jour 8000
-- 604 : acheté il y a 40 jours : hors période
-- 605 : vendu AVANT l'achat : la vente ne compte pas
d.buys = {
  { t = now - 1 * DAY, id = 601, n = 5, p = 10000, w = "Drakotan-" },
  { t = now - 3 * DAY, id = 601, n = 5, p = 5000, w = "Drakotan-" },
  { t = now - 2 * DAY, id = 602, n = 5, p = 5000, w = "Autre-" },
  { t = now - 2 * DAY, id = 603, n = 2, p = 10000, w = "Drakotan-" },
  { t = now - 40 * DAY, id = 604, n = 1, p = 99999, w = "Drakotan-" },
  { t = now - 1 * DAY, id = 605, n = 1, p = 700, w = "Drakotan-" },
  { t = now, id = "x", n = 1, p = 1 }, { t = now, id = 606, n = 0, p = 1 },
}
d.sold = {
  { t = now - 2 * DAY, id = 601, n = 4, a = 8000, k = 1 }, { t = now - DAY / 2, id = 601, n = 2, a = 4000, k = 2 },
  { t = now - 1 * DAY, id = 602, n = 8, a = 4000, k = 3 },
  { t = now - 5 * DAY, id = 605, n = 1, a = 5000, k = 4 },
  { t = now - 1 * DAY, id = 999, n = 1, a = 5000, k = 5 },
}
d.t = now
d.prices[603] = { p = 8000, n = 3 }
d.prices[601] = nil; d.prices[602] = nil; d.prices[605] = nil
local p = ns:AHPortfolio(30)
local function row(id) for _, x in ipairs(p.rows) do if x.id == id then return x end end end
check("objets suivis : la période et les lignes abîmées écartées", p.n == 4 and row(604) == nil and row(999) == nil, p.n)
local a = row(601)
check("prix d'achat moyen sur tous les achats", a.bought == 10 and a.avg == 1500, a.avg)
check("gain réel : reçu moins le prix d'achat moyen", a.sold == 6 and a.back == 12000 and a.gain == 3000 and a.left == 4 and a.tied == 6000, a.gain)
local b = row(602)
check("vendu plus qu'acheté : seule la part achetée compte", b.sold == 5 and b.back == 2500 and b.gain == -2500 and b.left == 0, b.back)
local c = row(603)
local cut = 1 - ns.AHCutRate()
check("pas revendu : ce qu'il rapporterait aujourd'hui", c.sold == 0 and c.now == 8000 and math.abs(c.latent - (8000 * cut - 5000) * 2) < 0.01 and c.tied == 10000, tostring(c.latent) .. " " .. tostring(c.now))
check("vente d'avant l'achat : pas comptée", row(605).sold == 0 and row(605).latent == nil)
check("totaux", p.gain == 500 and p.paid == 30700 and p.back == 14500 and p.tied == 16700, p.gain .. " " .. p.paid .. " " .. p.back .. " " .. p.tied)
check("ordre : revendus (gain d'abord, perte ensuite), puis le reste par dépense", p.rows[1].id == 601 and p.rows[2].id == 602 and p.rows[3].id == 603 and p.rows[4].id == 605)
check("période plus courte", ns:AHPortfolio(1.5).n == 2)

-- Le relevé des ventes : noté une fois, corrigé par le courrier
d.sold = nil
check("vente illisible : rien de noté", ns:AHNoteSold(nil, 1, 100) == nil and ns:AHNoteSold(601, 0, 100) == nil and ns:AHNoteSold(601, 1, 0) == nil and d.sold == nil)
local k = ns:AHNoteSold(601, 3, 2850.4)
check("vente notée", k ~= nil and #d.sold == 1 and d.sold[1].id == 601 and d.sold[1].n == 3 and d.sold[1].a == 2850 and d.sold[1].w == ns.charKey)
ns:AHNoteSold(601, 3, 2900, k)
check("même vente annoncée deux fois : une seule ligne, montant à jour", #d.sold == 1 and d.sold[1].a == 2900)
check("montant exact du courrier", ns:AHFixSold(k, 3000) == true and d.sold[1].a == 3000 and ns:AHFixSold("inconnu", 5) == nil and ns:AHFixSold(k, nil) == nil)
local k2 = ns:AHNoteSold(602, 1, 100)
check("deux ventes : deux repères, la plus récente d'abord", k2 ~= k and #d.sold == 2 and d.sold[1].id == 602)
for i = 1, 320 do ns:AHNoteSold(700 + i, 1, 10) end
check("relevé borné à 300 ventes", #d.sold == 300)

-- Bags.lua : une vente annoncée entre dans le relevé, commission retirée, une seule fois
d.sold = nil
ns:NoteSale({ 601, 2, 0, 4242, 1000, "Objet test" })
check("vente annoncée par le jeu : au relevé, commission retirée", d.sold and #d.sold == 1 and d.sold[1].id == 601 and d.sold[1].n == 2 and d.sold[1].a == math.floor(2000 * cut + 0.5), d.sold and d.sold[1] and d.sold[1].a)
ns:NoteSale({ 601, 2, 0, 4242, 1000, "Objet test" })
check("annoncée une seconde fois : toujours une ligne", #d.sold == 1)
ns:NoteSale({ nil, 1, 0, 4243, nil, "Inconnu" })
check("vente sans objet ni prix : pas au relevé", #d.sold == 1)

local keepBuys = d.buys
-- (audit du 24/12/2026) acheter, revendre, racheter le même jour : la revente du milieu reste comptée
do
  local real = time
  local T0 = math.floor(now / DAY) * DAY + 3600 -- (même jour pour les trois moments)
  d.buys, d.sold = {}, nil
  time = function() return T0 end
  ns._AHNoteBuy({ id = 611, n = 1, p = 1000 })
  time = function() return T0 + 600 end
  ns:AHNoteSold(611, 1, 1900)
  time = function() return T0 + 1200 end
  ns._AHNoteBuy({ id = 611, n = 1, p = 1000 })
  time = function() return T0 + 1800 end
  local f = ns:AHPortfolio(30)
  local x = f.rows[1]
  check("deux achats du jour : une ligne, l'heure du premier gardée", #d.buys == 1 and d.buys[1].n == 2 and d.buys[1].t0 == T0 and d.buys[1].t == T0 + 1200, d.buys[1] and d.buys[1].t0)
  check("acheté, revendu, racheté : la revente compte", x and x.bought == 2 and x.sold == 1 and x.back == 1900 and x.gain == 900 and x.left == 1, x and (x.sold .. " " .. x.back))
  time = real
end
-- (audit du 24/12/2026) vente faite hors ligne : le courrier provisoire la met au relevé, une seule fois
do
  d.buys, d.sold = { { t = now - DAY, id = 612, n = 1, p = 10000, w = ns.charKey } }, nil
  local inv = ns:MyInventory()
  inv.sales = {}
  local name = "Objet douze"
  local old = C_Item.GetItemNameByID
  C_Item.GetItemNameByID = function(id) if id == 612 then return name end return old and old(id) end
  local BOX = { { "seller_temp_invoice", name, "Acheteur", 20000, 20000, 150, 1000, 60, 12, 0, 1 } }
  GetInboxNumItems = function() return #BOX end
  GetInboxHeaderInfo = function() return nil, nil, "HV", "s", 0 end
  GetInboxInvoiceInfo = function(i) return unpack(BOX[i], 1, 11) end
  ns:ScanSaleMail()
  check("vente hors ligne : au relevé, prix moins la commission", d.sold and #d.sold == 1 and d.sold[1].id == 612 and d.sold[1].n == 1 and d.sold[1].a == 19000, d.sold and d.sold[1] and d.sold[1].a)
  ns:ScanSaleMail(); ns:ScanSaleMail()
  check("boîte relue : toujours une seule vente", #d.sold == 1, #d.sold)
  local f = ns:AHPortfolio(30)
  check("le Portefeuille la compte", f.rows[1] and f.rows[1].sold == 1 and f.rows[1].gain == 9000 and f.rows[1].left == 0, f.rows[1] and f.rows[1].gain)
  BOX[1][2] = "Objet jamais vu"; inv.sales = {}
  ns:ScanSaleMail()
  check("courrier d'un objet inconnu : rien d'inventé", #d.sold == 1)
  C_Item.GetItemNameByID = old
  GetInboxNumItems = function() return 0 end
  inv.sales = {}
end
d.buys = keepBuys

-- La page
d.sold = {
  { t = now - 2 * DAY, id = 601, n = 4, a = 8000, k = 1 }, { t = now - DAY / 2, id = 601, n = 2, a = 4000, k = 2 },
  { t = now - 1 * DAY, id = 602, n = 8, a = 4000, k = 3 },
}
ns:ShowHub("ah")
local H = WFOHubFrame
H.ahWallet = true
ns:ShowHub("ah")
local function find(pat) for i = 1, #(H.list or {}) do local x = H.list[i]; if clean(x.header or x.sub or ""):find(pat, 1, true) then return x end end end
check("page : en-tête avec le gain réel", clean(FORGEVER_NS._HeroFrame.title._text):find("Gain réel", 1, true) ~= nil, clean(FORGEVER_NS._HeroFrame.title._text))
check("page : groupes « Revendus » et « Pas encore revendus »", find("Revendus") ~= nil and find("Pas encore revendus") ~= nil)
local r601
for i = 1, #H.list do if H.list[i].id == 601 then r601 = H.list[i] end end
check("page : la ligne dit acheté, revendu, reste et le gain", r601 and clean(r601.sub):find("Acheté 10", 1, true) and clean(r601.sub):find("revendu 6", 1, true) and clean(r601.sub):find("reste 4", 1, true)
  and clean(r601.right):sub(1, 1) == "+" and clean(r601.right2) == "gain réel", r601 and clean(r601.sub))
local shown = 0
for _, b2 in ipairs(H.toolButtons or {}) do if b2:IsShown() then shown = shown + 1 end end
check("page : quatre boutons au plus", shown <= 4, shown)
d.buys, d.sold = {}, nil
ns:ShowHub("ah")
check("page vide : un mot d'accueil", clean(FORGEVER_NS._HeroFrame.title._text):find("Aucun achat", 1, true) ~= nil)
H.ahWallet = false
ns:ShowHub("ah")
-- Vente partielle (31/12/2026, « peu de po pour un cuir de diablosaure ») : le nombre vendu monte, le montant suit —
-- 18 cuirs ne valent plus le prix d'un seul ; le relevé garde une seule ligne, mise à jour
do
  local r = ns:MyInventory()
  local function sale() for _, x in ipairs(r.sales or {}) do if x.id == 5151 then return x end end end
  local nSold = #(ns:AHData(true).sold or {})
  ns:NoteSale({ 602, 1, 0, 5151, 15000, "Cuir test", cut = 0.05 })
  local one = sale().amount
  ns:NoteSale({ 602, 18, 0, 5151, 15000, "Cuir test", cut = 0.05 })
  local x = sale()
  check("une pièce vendue : son prix moins la commission", one and one >= 14250 and one < 15000, one)
  check("18 vendues ensuite : 18 fois plus, plus le prix d'une seule", x.n == 18 and x.amount == one * 18, x.amount)
  check("relevé : une seule ligne pour cette vente, au bon nombre", #ns:AHData(true).sold == nSold + 1 and ns:AHData(true).sold[1].n == 18, #ns:AHData(true).sold)
  ns:NoteSale({ 602, 18, 0, 5151, nil, "Cuir test", cut = 0.05 })
  check("annonce sans prix : le montant ne bouge pas", sale().amount == one * 18)
end
-- Les courriers provisoires d'une pile partie en plusieurs fois (31/12/2026, seconde vérification) : chacun est payé une
-- fois, le reste est estimé, et ni une relecture ni un retour à l'hôtel des ventes ne comptent deux fois
do
  local r, D = ns:MyInventory(), ns:AHData(true)
  local BOX = {}
  local oN, oH, oI = GetInboxNumItems, GetInboxHeaderInfo, GetInboxInvoiceInfo
  GetInboxNumItems = function() return #BOX end
  GetInboxHeaderInfo = function() return nil, nil, "HV", "s", 0, 0, 29 end
  GetInboxInvoiceInfo = function(i) return unpack(BOX[i], 1, 11) end
  local P = 10000
  local function mail(n, p) p = p or P; return { "seller_temp_invoice", "Pile test", "Acheteur", p * n, p * n, 0, p * n * 0.05, 60, nil, nil, n } end
  local function reset() r.sales, r.salePaid, D.sold, BOX = {}, nil, {}, {} end
  local function list(id, n, p) ns:NoteSale({ 602, n, 0, id, p or P, "Pile test", cut = 0.05 }, time() + 3000) end -- (lue dans ta liste d'enchères)
  local function live(id, n, p) ns:NoteSale({ 602, n, 0, id, p or P, "Pile test", cut = 0.05 }) end -- (annonce en direct)
  local function sums()
    local n, money, sold, back = 0, 0, 0, 0
    for _, x in ipairs(r.sales) do n, money = n + (x.n or 1), money + (x.amount or 0) end
    for _, o in ipairs(D.sold) do sold, back = sold + o.n, back + o.a end
    return n, money, sold, back
  end
  local dep = ns:AHDepositFor(602)
  local function est(n) return math.floor((P * 0.95 + dep) * n + 0.5) end
  local function is(label, n, exact, guess)
    local a1, m, s1, b1 = sums()
    check(label .. " : " .. n .. " exemplaires, une seule fois chacun", a1 == n and s1 == n, a1 .. " / " .. s1)
    check(label .. " : argent en route et relevé justes", math.abs(m - (exact * P * 0.95 + (guess > 0 and est(guess) or 0))) <= 2 and math.abs(b1 - n * P * 0.95) <= 2, m .. " / " .. b1)
  end
  D.posts = D.posts or {}
  D.posts[602] = { { n = 20, p = P, t = time() } }
  reset(); list(1, 3); is("3 vendus", 3, 0, 3)
  BOX = { mail(3) }; ns:ScanSaleMail(); is("leur courrier est lu", 3, 3, 0)
  BOX = { mail(3), mail(5) }; ns:ScanSaleMail(); ns:ScanSaleMail()
  check("second courrier, boîte relue deux fois : 8 en route, exacts", (sums()) == 8 and select(2, sums()) == 8 * P * 0.95, (sums()))
  if #D.sold == 1 then ns:AHNoteSold(602, 5, 5 * P * 0.95) end -- (objet sans nom connu dans l'essai)
  list(1, 10); is("10 vendus en tout", 10, 8, 2)
  list(1, 10); is("… même liste relue", 10, 8, 2)
  ns:ScanSaleMail(); is("… boîte relue", 10, 8, 2)
  BOX = { mail(3), mail(5), mail(2) }; ns:ScanSaleMail(); is("dernier courrier : plus rien d'estimé", 10, 10, 0)
  list(1, 10); is("… et la liste n'ajoute rien", 10, 10, 0)
  reset(); list(2, 9); BOX = { mail(4) }; ns:ScanSaleMail(); is("9 vendus, un courrier de 4 : les 5 autres restent estimés", 9, 4, 5)
  reset(); list(3, 6); list(3, 2); is("nombre corrigé à la baisse", 2, 0, 2)
  -- Deux enchères du même objet : le courrier d'une vente faite hors ligne ne paie pas une vente annoncée après lui
  reset(); BOX = { mail(1) }; ns:ScanSaleMail(); r.sales[1].seen = time() - 600
  if #D.sold == 0 then r.sales[1].led = ns:AHNoteSold(602, 1, P * 0.95) end
  live(4, 1); is("vente hors ligne, puis une autre annoncée", 2, 1, 1)
  check("… la première garde son montant exact", r.sales[1].exact and r.sales[1].amount == P * 0.95 and r.sales[1].id == nil and #D.sold == 2)
  -- La même vente, connue par son courrier puis par ta liste : une seule fois
  reset(); BOX = { mail(1) }; ns:ScanSaleMail(); if #D.sold == 0 then r.sales[1].led = ns:AHNoteSold(602, 1, P * 0.95) end
  list(5, 1); is("courrier d'abord, liste ensuite : une seule vente", 1, 1, 0)
  -- Une enchère à un autre prix, plus cher que l'affiché : ce n'est pas elle
  reset(); BOX = { mail(1, 3 * P) }; ns:ScanSaleMail(); list(6, 1)
  check("courrier d'une enchère plus chère : pas confondu", (sums()) == 2, (sums()))
  reset(); live(7, 20); BOX = { mail(5) }; ns:ScanSaleMail()
  check("nombre d'une annonce (la pile entière) : le courrier fait foi", (sums()) == 5 and #r.sales == 1, (sums()))
  -- Une vente estimée, puis des courriers venus d'ailleurs qui la paient toute : la ligne estimée s'en va, son relevé aussi
  local function paidRow(n, bid) r.sales[#r.sales + 1] = { name = "Pile test", n = n, amount = bid * 0.95, bid = bid, exact = true, seen = time() + 1, eta = time() + 3000 } end
  reset(); list(8, 3); paidRow(3, 3 * P); list(8, 3)
  check("estimée puis payée : une seule ligne, l'exacte", #r.sales == 1 and r.sales[1].exact and r.sales[1].id == 8 and #D.sold == 0, #r.sales .. " / " .. #D.sold)
  reset(); list(9, 3); paidRow(3, 2.5 * P); list(9, 3)
  check("… même payée par une offre moins chère", #r.sales == 1 and r.sales[1].exact and #D.sold == 0, #r.sales .. " / " .. #D.sold)
  -- La pile part en deux fois, avec un passage à la boîte aux lettres puis à l'hôtel des ventes entre les deux : la
  -- liste ne montre alors que ce qui reste, et la seconde vente compte aussi (relecture du 31/12/2026)
  do
    local AH, keepAH = C_AuctionHouse, r.ah
    local oNum, oInfo = AH.GetNumOwnedAuctions, AH.GetOwnedAuctionInfo
    local OWN = {}
    AH.GetNumOwnedAuctions = function() return #OWN end
    AH.GetOwnedAuctionInfo = function(i) return OWN[i] end
    local function own(n, sold) return { itemKey = { itemID = 602 }, itemLink = "|Hitem:602|h[Pile test]|h", quantity = n, auctionID = 77, status = sold and 1 or 0, timeLeftSeconds = sold and 3000 or 80000 } end
    local function read(...) OWN = { ... }; ns:NoteOwnedAuctions(); for _, a in ipairs(r.ah) do a[5], a[6], a.cut = P, "Pile test", 0.05 end end
    local function hear() ns:HearSale(77); RunTimers() end
    reset(); r.ah = {}; read(own(20)); hear()
    BOX = { mail(10) }; ns:ScanSaleMail(); is("20 postés, 10 partis et leur courrier lu", 10, 10, 0)
    read(own(10)); hear(); is("… les 10 derniers se vendent", 20, 10, 10)
    list(77, 20); is("… liste relue, nombre depuis le début", 20, 10, 10)
    list(77, 10); is("… ou nombre du dernier lot seulement", 20, 10, 10)
    BOX = { mail(10), mail(10) }; ns:ScanSaleMail()
    check("… second courrier : 20 payés, plus rien d'estimé", (sums()) == 20 and select(2, sums()) == 20 * P * 0.95, (sums()))
    -- Le premier courrier parti de la boîte depuis des heures : la seconde vente est la seule en route
    reset(); r.ah = {}; read(own(20)); hear(); BOX = { mail(5) }; ns:ScanSaleMail()
    r.sales, BOX = {}, {}; read(own(15)); hear()
    check("premier courrier déjà passé : les 15 du reste sont en route", (sums()) == 15 and select(2, sums()) == est(15), (sums()))
    -- Pas encore de courrier : le nombre de la première annonce (la pile entière) est ramené à ce qui est vraiment parti
    reset(); r.ah = {}; read(own(20)); hear(); read(own(12)); hear(); is("deux annonces, aucun courrier : 20, pas 32", 20, 0, 20)
    AH.GetNumOwnedAuctions, AH.GetOwnedAuctionInfo, r.ah = oNum, oInfo, keepAH
  end
  GetInboxNumItems, GetInboxHeaderInfo, GetInboxInvoiceInfo = oN, oH, oI
  reset()
end
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("PORTEFEUILLE OK")
