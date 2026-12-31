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
  x.amount, x.exact = 123456, true
  ns:NoteSale({ 602, 20, 0, 5151, 15000, "Cuir test", cut = 0.05 })
  check("montant exact lu dans le courrier : jamais recalculé", sale().amount == 123456)
  -- Le courrier a payé 5 exemplaires, puis 13 autres se vendent sous le même numéro : le montant suit de nouveau
  x.amount, x.exact, x.exactN, x.exactAmount, x.calcN = 70000, true, 5, 70000, 5
  ns:NoteSale({ 602, 18, 0, 5151, 15000, "Cuir test", cut = 0.05 })
  check("courrier ouvert entre deux ventes : le surplus s'ajoute au montant exact", sale().n == 18 and sale().amount == 70000 + one * 13, sale().amount)
  ns:NoteSale({ 602, 18, 0, 5151, 15000, "Cuir test", cut = 0.05 })
  check("… et la même annonce répétée ne l'ajoute pas deux fois", sale().amount == 70000 + one * 13, sale().amount)
end
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("PORTEFEUILLE OK")
