local ADDON, ns = ...

-- Sacs et banque : inventaire de tous tes personnages (sacs, banque, or), quantités dans les infobulles, place libre ;
-- la banque de chaque personnage gardée case par case, avec ses dépôts et retraits. Tout reste sur ton ordinateur
-- (WFO_DB) : rien de cela n'est jamais envoyé aux autres joueurs.

local function charKey() return ns.charKey or ((UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "?")) end

-- Sacs du personnage : sac à dos et sacs 1 à 4, plus la sacoche de composants si le jeu en a une (sac 5)
local function bagList()
  local list = {}
  for b = 0, (NUM_BAG_SLOTS or 4) do list[#list + 1] = b end
  local reagent = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
  if reagent and reagent > (NUM_BAG_SLOTS or 4) then list[#list + 1] = reagent end
  return list
end

local function slotInfo(bag, s)
  local info = C_Container.GetContainerItemInfo(bag, s)
  local id = info and (info.itemID or (ns.isStr(info.hyperlink) and tonumber(info.hyperlink:match("item:(%d+)"))))
  return id, id and (info.stackCount or 1) or 0, id and info.isBound == true
end
-- (exemplaires liés, à part : invendables à l'hôtel des ventes, ils valent leur prix au marchand ; Persos.lua)
local function noteBound(tied, id, cnt) tied[id] = (tied[id] or 0) + cnt end

-- Lecture des sacs : { [id] = quantité }, place libre, place totale, et le rangement case par case, sac par sac
-- (comme la banque : pour voir les sacs de tes autres personnages, 12/12/2026)
local function readBags()
  local items, free, total, layout, tied = {}, 0, 0, {}, {}
  if not C_Container then return items, free, total, layout, tied end
  for i, bag in ipairs(bagList()) do
    local n = C_Container.GetContainerNumSlots(bag) or 0
    total = total + n
    local L = n > 0 and { size = n, slots = {} } or nil
    if L then
      local ok, name = pcall(C_Container.GetBagName or function() end, bag)
      L.name = (ok and ns.isStr(name) and name ~= "") and name or (bag == 0 and "Sac à dos" or ("Sac " .. (i - 1)))
      layout[#layout + 1] = L
    end
    for s = 1, n do
      local id, cnt, lied = slotInfo(bag, s)
      if id then items[id] = (items[id] or 0) + cnt; L.slots[s] = id .. ":" .. cnt; if lied then noteBound(tied, id, cnt) end else free = free + 1 end
    end
  end
  return items, free, total, layout, tied
end

-- Banque du personnage sur Forever : des onglets (sacs 6 à 14 : Enum.BagIndex.CharacterBankTab_1…9), que donne
-- C_Bank.FetchPurchasedBankTabData (fenêtre de la banque de Forever, Blizzard_UIPanels_Game/Camelot/BankFrame.lua).
-- Le sac -1 est le trousseau de clés, pas la banque (BagIndexConstantsDocumentation, branche forever).
local function bankTabs()
  local tabs = {}
  local BT = (Enum and Enum.BankType and Enum.BankType.Character) or 0
  if C_Bank and C_Bank.FetchPurchasedBankTabData then
    local ok, data = pcall(C_Bank.FetchPurchasedBankTabData, BT)
    if ok and type(data) == "table" then
      for _, d in ipairs(data) do
        if type(d) == "table" and ns.isNum(d.ID) then tabs[#tabs + 1] = { bag = d.ID, name = d.name, icon = d.icon } end
      end
    end
  end
  if #tabs == 0 and C_Container then
    local first = (Enum and Enum.BagIndex and Enum.BagIndex.CharacterBankTab_1) or 6
    for i = 0, 8 do
      local ok, n = pcall(C_Container.GetContainerNumSlots, first + i)
      if ok and ns.isNum(n) and n > 0 then tabs[#tabs + 1] = { bag = first + i } end
    end
  end
  return tabs
end
ns.BankTabs = bankTabs -- (aussi pour « Dans ta banque », Extras.lua)

-- Lecture de la banque (ouverte) : { [id] = quantité }, place libre, place totale, et le rangement case par case,
-- onglet par onglet ({ name, icon, size, slots = { [case] = "id:quantité" } }, comme la banque de guilde)
local function readBank()
  local items, free, total, layout, tied = {}, 0, 0, {}, {}
  if not C_Container then return items, free, total, layout, tied end
  for i, t in ipairs(bankTabs()) do
    local n = C_Container.GetContainerNumSlots(t.bag) or 0
    if n > 0 then
      local name = ns.isStr(t.name) and t.name ~= "" and t.name or (i == 1 and "Banque" or ("Sac de banque " .. (i - 1)))
      local L = { name = name, icon = (ns.isNum(t.icon) and t.icon > 0 or ns.isStr(t.icon)) and t.icon or nil, size = n, slots = {} }
      for s = 1, n do
        local id, cnt, lied = slotInfo(t.bag, s)
        if id then
          if lied then noteBound(tied, id, cnt) end
          items[id] = (items[id] or 0) + cnt
          L.slots[s] = id .. ":" .. cnt
        else free = free + 1 end
      end
      total = total + n
      layout[#layout + 1] = L
    end
  end
  return items, free, total, layout, tied
end

function ns:Inventories()
  self.db.inv = self.db.inv or {}
  -- (historique des dépôts et retraits de la banque personnelle retiré le 09/12/2026 : effacé de la sauvegarde)
  if not self._bankLogPurged then
    self._bankLogPurged = true
    for _, r in pairs(self.db.inv) do if type(r) == "table" then r.bankLog = nil end end
  end
  return self.db.inv
end

function ns:MyInventory()
  local inv = self:Inventories()
  local k = charKey()
  inv[k] = inv[k] or { bags = {}, bank = {} }
  local r = inv[k]
  local _, class = UnitClass("player")
  r.class, r.level = class, UnitLevel("player")
  r.faction = UnitFactionGroup and UnitFactionGroup("player")
  return r
end

function ns:ScanInventory()
  if not self.db then return end
  local r = self:MyInventory()
  r.bags, r.free, r.size, r.bagLayout, r.boundBags = readBags()
  -- Équipement porté : compté aussi (« porté »)
  local worn = {}
  for slot = 1, 19 do
    local id = GetInventoryItemID and GetInventoryItemID("player", slot)
    if id then worn[id] = (worn[id] or 0) + 1 end
  end
  r.worn = worn
  r.money = GetMoney and GetMoney() or r.money
  r.t = time()
end

function ns:ScanBankInventory()
  if not self.db then return end
  local items, free, size, layout, tied = readBank()
  -- Banque pas encore lisible (onglets pas encore connus) : la copie gardée ne change pas
  if size == 0 then return end
  local r = self:MyInventory()
  r.bank, r.bankFree, r.bankSize, r.bankLayout, r.boundBank = items, free, size, layout, tied
  r.bankT = time()
  -- (page « Sacs et banque » ouverte : à jour)
  if ns.RefreshHubSoon then ns:RefreshHubSoon("bags") end
end

-- Tes ventes en cours à l'hôtel des ventes (pour les infobulles) : la liste du jeu, relue à chaque fois qu'il la donne ;
-- une vente compte jusqu'à sa fin prévue, ou jusqu'à ce que le jeu l'annonce vendue, expirée ou retirée
local function auctionName(link, id)
  local n = ns.isStr(link) and link:match("%[(.-)%]")
  if n then return n end
  local ok, v = pcall(function() return C_Item.GetItemNameByID(id) end)
  return ok and ns.isStr(v) and v or nil
end
local BAND = { [0] = 1800, [1] = 7200, [2] = 43200, [3] = 172800 } -- (durée restante approximative : 30 min, 2 h, 12 h, 48 h)
-- Mise en vente confirmée par le jeu (Auction.lua) : gardée tout de suite, avec son prix à l'unité
local HOURS = { 2, 8, 24 }
function ns:NotePosted(auctionID, p)
  if not self.db then return end
  local r = self:MyInventory()
  r.ah = r.ah or {}
  auctionID = ns.isNum(auctionID) and auctionID or nil
  for _, a in ipairs(r.ah) do if auctionID and a[4] == auctionID then a[5] = a[5] or p.p; a.cut = ns.AHCutRate(); return end end
  r.ah[#r.ah + 1] = { p.id, p.n, time() + (HOURS[p.dur] or 24) * 3600, auctionID, p.p, auctionName(nil, p.id),
    cut = ns.AHCutRate() } -- (commission de cet hôtel des ventes : 15 % s'il est neutre)
end
function ns:NoteOwnedAuctions()
  local AH = C_AuctionHouse
  if not (self.db and AH and AH.GetNumOwnedAuctions) then return end
  local now, out = time(), {}
  local sold = Enum and Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1
  local unit, cuts = {}, {} -- (prix à l'unité de chaque vente, dit par Auction.lua ; commission de son hôtel des ventes)
  local okO, owned = pcall(function() return ns.AHOwned and ns:AHOwned() or {} end)
  for _, a in ipairs(self:MyInventory().ah or {}) do if a[4] then unit[a[4]], cuts[a[4]] = a[5], a.cut end end -- (prix de ta mise en vente)
  for _, x in ipairs(okO and owned or {}) do if x.id and (x.p or 0) > 0 then unit[x.id] = x.p end end
  for i = 1, AH.GetNumOwnedAuctions() or 0 do
    local ok, a = pcall(AH.GetOwnedAuctionInfo, i)
    if ok and type(a) == "table" and a.itemKey and a.itemKey.itemID and a.status ~= sold then
      local left = ns.isNum(a.timeLeftSeconds) and a.timeLeftSeconds or BAND[a.timeLeft] or BAND[3]
      out[#out + 1] = { a.itemKey.itemID, a.quantity or 1, now + left, a.auctionID, unit[a.auctionID], auctionName(a.itemLink, a.itemKey.itemID),
        cut = cuts[a.auctionID] or ns.AHCutRate() }
    elseif ok and type(a) == "table" and a.itemKey and a.itemKey.itemID and a.auctionID and ns.isNum(a.timeLeftSeconds) and a.timeLeftSeconds <= 7200 then
      -- Vendue, argent pas encore envoyé : le temps restant de la liste est celui de la livraison
      ns:NoteSale({ a.itemKey.itemID, a.quantity or 1, 0, a.auctionID, unit[a.auctionID], auctionName(a.itemLink, a.itemKey.itemID), cut = cuts[a.auctionID] },
        now + a.timeLeftSeconds)
    end
  end
  local r = self:MyInventory()
  -- Pile vendue en plusieurs fois : la liste ne montre que ce qui reste. Ce qui était déjà vendu à ce moment-là est
  -- retenu (rec.before) : la vente du reste s'y ajoutera, au lieu d'être prise pour des exemplaires déjà payés.
  for _, a in ipairs(out) do
    local rec = a[4] and type(r.salePaid) == "table" and r.salePaid[a[4]]
    if rec then
      local est = 0
      for _, s in ipairs(r.sales or {}) do
        -- (nombre d'une simple annonce : la pile entière, dont ce qui reste n'est pas vendu)
        if s.id == a[4] and not s.exact then est = s.listed and (s.n or 1) or math.max(1, (s.n or 1) - a[2]) end
      end
      a.rest, rec.before = true, (rec.n or 0) + est
    end
  end
  r.ah, r.ahT = out, now
end
-- Argent des ventes en route (23/12/2026 : « indiquer que du courrier est en cours, pas encore reçu, et le montant ») :
-- le jeu annonce la vente tout de suite et envoie l'argent plus tard. r.sales = { { id, name, n, amount, eta, exact }, ... }
-- Montant : prix moins la commission plus le dépôt rendu (calcul du courrier du jeu), exact dès que la boîte est ouverte.
local function endsWith(text, name) return ns.isStr(text) and ns.isStr(name) and name ~= "" and text:sub(-#name) == name end
local SALE_DELAY = 3600 -- (une heure ; remplacé par le délai que le jeu écrit dans le courrier provisoire)
local function salesChanged()
  if ns._BagSales then pcall(ns._BagSales) end
end
-- Vente annoncée par son nom seulement : le prix de ta dernière mise en vente de cet objet
local function lastPost(text)
  local d = ns.AHData and ns:AHData(true)
  local best, len
  for id, l in pairs(d and d.posts or {}) do
    local n = l[1] and auctionName(nil, id)
    -- (objets postés un par un : une vente annoncée est celle d'un seul exemplaire)
    if n and endsWith(text, n) and (not len or #n > len) then best, len = { id = id, n = l[1].each and 1 or l[1].n, p = l[1].p, name = n }, #n end
  end
  return best
end
-- L'objet d'un courrier de vente, d'après son nom : une de tes mises en vente, sinon un de tes achats (le Portefeuille ne
-- suit que ce que tu as acheté)
local function soldItem(name)
  local p = lastPost(name)
  if p then return p.id, p.n end
  local d = ns.AHData and ns:AHData(true)
  local best, len
  for _, b in ipairs(d and d.buys or {}) do
    local n = ns.isNum(b.id) and auctionName(nil, b.id)
    if n and endsWith(name, n) and (not len or #n > len) then best, len = b.id, #n end
  end
  return best
end
function ns:NoteSale(a, eta)
  if not a[5] and a[6] then
    local ok, p = pcall(lastPost, a[6])
    if ok and p then a[1], a[2], a[5], a[6] = a[1] or p.id, a[1] and a[2] or p.n, p.p, p.name end
  end
  local r = self:MyInventory()
  r.sales = r.sales or {}
  local now, x = time(), nil
  if eta and eta <= now then return end
  -- Une ligne est soit exacte (un courrier lu : plus jamais retouchée ici), soit estimée (ce qui est vendu et dont aucun
  -- courrier n'a encore parlé). r.salePaid[enchère] = { n = exemplaires déjà payés par un courrier, t = première annonce }
  local paid, total = 0, a[2]
  if a[4] then
    r.salePaid = type(r.salePaid) == "table" and r.salePaid or {}
    for id, o in pairs(r.salePaid) do if now - (o.t or 0) > 2 * 86400 then r.salePaid[id] = nil end end
    local rec = r.salePaid[a[4]]
    -- (un courrier lu avant l'annonce en direct d'une vente ne peut pas la payer : c'est celui d'une autre enchère)
    local since = rec and rec.t or eta and 0 or now - 5
    if not rec then
      rec = { t = now, n = 0 }
      for _, s in ipairs(r.sales) do if s.exact and s.id == a[4] then rec.n = rec.n + (s.n or 1) end end
      r.salePaid[a[4]] = rec
    end
    -- (le reste d'une pile déjà vendue en partie ; dans la liste, un nombre plus petit que l'ancien ne compte que lui)
    local before = rec.before or 0
    if before > 0 and total and (not eta and a.rest) then total, rec.more = before + total, true
    elseif rec.more and eta and total <= before then total = before + total end
    -- Courriers lus sans savoir de quelle enchère ils venaient : au prix affiché d'abord, puis moins cher (une offre)
    for pass = 1, 2 do
      for _, s in ipairs(r.sales) do
        local n = s.n or 1
        if s.exact and not s.id and (s.seen or 0) >= since and endsWith(s.name, a[6]) and rec.n + n <= total then
          local full = ns.isNum(a[5]) and ns.isNum(s.bid) and a[5] * n
          local same = not full or math.abs(s.bid - full) <= n
          if same or pass == 2 and s.bid < full then s.id = a[4]; rec.n = rec.n + n end
        end
      end
    end
    paid = rec.n
  end
  for _, s in ipairs(r.sales) do if a[4] and s.id == a[4] and not s.exact then x = s end end
  -- (déjà connue par la discussion, sans son numéro)
  if not x and a[4] and a[6] then
    for _, s in ipairs(r.sales) do if not s.id and not s.exact and s.eta > now and endsWith(s.name, a[6]) then x = s; x.id = a[4]; break end end
  end
  local left = total - paid
  if left <= 0 then
    -- (tout est déjà payé par des courriers : rien à estimer)
    if x then
      if x.led and self.AHDropSold then pcall(self.AHDropSold, self, x.led) end
      for i = #r.sales, 1, -1 do if r.sales[i] == x then table.remove(r.sales, i) end end
    end
    salesChanged()
    return
  end
  if not x then x = { id = a[4], eta = now + (self.db.saleDelay or SALE_DELAY) }; r.sales[#r.sales + 1] = x end
  x.name, x.n, x.eta, x.item = a[6] or x.name, left, eta or x.eta, ns.isNum(a[1]) and a[1] or x.item
  x.listed = eta and true or x.listed -- (nombre lu dans ta liste d'enchères : sûr, alors qu'une annonce ne le dit pas)
  local cut = a.cut or ns.AHCutRate and ns.AHCutRate() or 0.05 -- (celle de l'hôtel des ventes où l'objet a été posté)
  -- (31/12/2026, « cela me semble peu de po pour un cuir de diablosaure » : 18 cuirs affichés pour 1 po 43, le prix
  -- d'un seul. Le montant était calculé à la première annonce et gardé, alors que le nombre vendu continuait de
  -- monter : il suit maintenant le nombre.)
  local p = ns.isNum(a[5]) and a[5] > 0 and a[5] or x.p
  x.p = p
  local moved = x.calcN ~= left
  if p then
    x.net = p * (1 - cut)
    if not x.amount or moved then
      local okD, dep = pcall(self.AHDepositFor, self, a[1])
      dep = okD and ns.isNum(dep) and dep or 0
      x.amount = math.floor((x.net + dep) * left + 0.5)
    end
    -- Portefeuille (24/12/2026) : la vente entre dans le relevé de ce que tu as vendu, une seule fois ; sa ligne suit
    -- aussi le nombre vendu
    if ns.isNum(a[1]) and self.AHNoteSold and (not x.led or moved) then
      local okL, k = pcall(self.AHNoteSold, self, a[1], left, x.net * left, x.led)
      if okL and k then x.led = k end
    end
    x.calcN = left
  end
  salesChanged()
end
-- Une même vente arrive deux fois (annonce du jeu avec son numéro, message de la discussion avec son nom), dans un ordre
-- inconnu : les deux sont réunies une seconde plus tard, et comptées une fois
local heard, hearing = { ids = {}, names = {} }, false
local function saleName(text)
  local pre = ns.isStr(ERR_AUCTION_SOLD_S) and ERR_AUCTION_SOLD_S:match("^(.-)%s*[|%%]")
  if not (ns.isStr(text) and pre and pre ~= "" and text:sub(1, #pre) == pre) then return nil end
  return strtrim((text:sub(#pre + 1):gsub("|2", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("[%[%]]", ""):gsub("%.%s*$", "")))
end
ns._SaleName = saleName -- (tests)
local function flushSales()
  local ids, names = heard.ids, heard.names
  heard, hearing = { ids = {}, names = {} }, false
  local r = ns:MyInventory()
  r.ah = r.ah or {}
  local function take(test)
    local best
    for i, a in ipairs(r.ah) do if test(a) and (not best or (a[5] or 0) * a[2] < (r.ah[best][5] or 0) * r.ah[best][2]) then best = i end end
    return best and table.remove(r.ah, best)
  end
  local ends = endsWith
  local seen = {}
  for _, h in ipairs(ids) do
    local a = h.a
    local text = h.text and (saleName(h.text) or h.text) or a and a[6] or ""
    seen[#seen + 1] = text
    ns:NoteSale(a or { nil, 1, 0, h.id, nil, text ~= "" and text or nil })
  end
  for _, text in ipairs(names) do
    local dup
    for i, t in ipairs(seen) do if t == text or ends(text, t) or ends(t, text) then dup = i; break end end
    if dup then table.remove(seen, dup)
    else
      -- (« de Serre cruelle », « d'Huile… » : le nom est à la fin ; plusieurs lots pareils : le moins cher, vendu en premier)
      local a = take(function(x) return ends(text, x[6]) end)
      ns:NoteSale(a or { nil, 1, 0, nil, nil, text })
    end
  end
end
function ns:HearSale(auctionID, text)
  if not self.db then return end
  if auctionID then
    -- (retirée tout de suite de tes ventes en cours)
    local ah, a = self:MyInventory().ah or {}, nil
    for i = #ah, 1, -1 do if ah[i][4] == auctionID then a = table.remove(ah, i) end end
    heard.ids[#heard.ids + 1] = { id = auctionID, text = ns.isStr(text) and text or nil, a = a }
  else
    local name = saleName(text)
    if not name then return end
    heard.names[#heard.names + 1] = name
  end
  if not hearing then hearing = true; C_Timer.After(1, function() pcall(flushSales) end) end
end
-- Boîte aux lettres ouverte : les courriers provisoires donnent le montant exact et l'heure ; l'or déjà là est à prendre
function ns:ScanSaleMail()
  if not (self.db and GetInboxNumItems) then return end
  local ok, n = pcall(GetInboxNumItems)
  if not (ok and ns.isNum(n)) then return end
  local r, now, here, used = self:MyInventory(), time(), 0, {}
  r.sales = r.sales or {}
  local finals = {} -- courriers définitifs de vente dans la boîte, par signature
  for i = 1, n do
    local okH, _, _, _, _, money, _, daysLeft = pcall(GetInboxHeaderInfo, i)
    if okH and ns.isNum(money) then here = here + money end
    local okI, kind, name, buyer, bid, _, dep, cut, delay, h, m, count = pcall(GetInboxInvoiceInfo, i)
    if okI and kind == "seller" and ns.isNum(bid) and ns.isStr(name) then
      local sig = table.concat({ name, tostring(buyer or ""), bid, ns.isNum(cut) and cut or 0, ns.isNum(count) and count or 0 }, "|")
      local f = finals[sig] or { n = 0, name = name, net = bid - (ns.isNum(cut) and cut or 0), count = ns.isNum(count) and count > 0 and count or nil }
      finals[sig] = f
      f.n = f.n + 1
      -- (un courrier de l'hôtel des ventes reste 30 jours : son âge donne le jour de la vente)
      local age = okH and ns.isNum(daysLeft) and daysLeft >= 0 and daysLeft <= 30 and (30 - daysLeft) * 86400 or 0
      f.ages = f.ages or {}
      f.ages[#f.ages + 1] = age
    end
    if okI and kind == "seller_temp_invoice" and ns.isNum(bid) then
      local amount = bid + (ns.isNum(dep) and dep or 0) - (ns.isNum(cut) and cut or 0)
      if ns.isNum(delay) and delay >= 1 and delay <= 1440 then self.db.saleDelay = delay * 60 end
      local many = ns.isNum(count) and count > 0 and count or nil
      local x
      local function mine(s) return not used[s] and s.eta > now - 300 and (not s.name or endsWith(s.name, name)) end
      -- 1. Ce courrier, déjà lu à une ouverture précédente ; 2. sinon une vente annoncée dont le courrier manquait
      for _, s in ipairs(r.sales) do
        if s.exact and mine(s) and s.amount == amount and (not x or many and s.n == many and x.n ~= many) then x = s end
      end
      if not x then
        for _, s in ipairs(r.sales) do
          if not s.exact and mine(s) and (not x or math.abs((s.amount or 0) - amount) < math.abs((x.amount or 0) - amount)) then x = s end
        end
        local rec = x and x.id and type(r.salePaid) == "table" and r.salePaid[x.id]
        if x and many and x.listed and (x.n or 0) > many then
          -- (pile partie en plusieurs fois : ce courrier ne paie que « count » exemplaires, le reste attend le sien)
          local rest = x
          rest.amount = rest.amount and math.floor(rest.amount * (rest.n - many) / rest.n + 0.5)
          rest.n = rest.n - many
          rest.calcN = rest.calcN and rest.n
          if rest.led and rest.net and self.AHFixSold then pcall(self.AHFixSold, self, rest.led, rest.net * rest.n, rest.n) end
          x = { id = rest.id, eta = rest.eta, item = rest.item }
          r.sales[#r.sales + 1] = x
        end
        if not x then x = { eta = now + (self.db.saleDelay or SALE_DELAY) }; r.sales[#r.sales + 1] = x end
        x.seen, x.n = now, many or x.n
        if rec then rec.n = (rec.n or 0) + (x.n or 1) end
      end
      used[x], x.name, x.amount, x.exact, x.bid = true, ns.isStr(name) and name or x.name, amount, true, bid
      if x.led and self.AHFixSold then pcall(self.AHFixSold, self, x.led, bid - (ns.isNum(cut) and cut or 0), count)
      elseif not x.led and self.AHNoteSold then
        -- Vente faite hors ligne, ou annoncée sans prix : le courrier la donne. L'objet se retrouve par son nom parmi
        -- tes mises en vente ; la vente reste dans la liste tant que le courrier est là : notée une seule fois.
        local okP, id, posted = pcall(soldItem, name)
        if x.item then okP, id = true, x.item end -- (reste d'une vente dont l'objet est déjà connu)
        if okP and ns.isNum(id) then
          local qty = ns.isNum(count) and count > 0 and count or x.n or posted or 1
          local okL, k = pcall(self.AHNoteSold, self, id, qty, bid - (ns.isNum(cut) and cut or 0))
          x.led = okL and k or x.led
        end
      end
      -- (heure du serveur, à la minute : l'écart avec l'heure du jeu, sur douze heures au plus)
      if ns.isNum(h) and ns.isNum(m) and GetGameTime then
        local okT, gh, gm = pcall(GetGameTime)
        if okT and ns.isNum(gh) and ns.isNum(gm) then
          local left = ((h * 60 + m) - (gh * 60 + gm)) % 1440
          x.eta = left <= 720 and now + left * 60 or now
        end
      end
    end
  end
  for i = #r.sales, 1, -1 do if r.sales[i].eta <= now and not used[r.sales[i]] then table.remove(r.sales, i) end end
  -- Courriers définitifs (vente faite hors ligne, lue plus d'une heure après : le cas le plus courant) : chacun entre
  -- une fois dans le relevé des ventes. Une vente déjà notée à l'annonce ou par son courrier provisoire est reconnue
  -- (même objet, même personnage, pas encore confirmée) : son montant est corrigé, rien n'est compté deux fois.
  -- r.invSeen : combien de courriers de chaque signature étaient déjà là à la dernière lecture.
  local before = type(r.invSeen) == "table" and r.invSeen or {}
  local seenNow, d = {}, self.AHData and self:AHData(true)
  for sig, f in pairs(finals) do
    seenNow[sig] = f.n
    table.sort(f.ages)
    for j = 1, f.n - (tonumber(before[sig]) or 0) do
      local okP, id, posted = pcall(soldItem, f.name)
      if okP and ns.isNum(id) and d and self.AHNoteSold then
        local qty = f.count or posted or 1
        local when = now - (f.ages[j] or 0)
        local match
        for _, o in ipairs(d.sold or {}) do
          if o.id == id and not o.f and (o.w == nil or o.w == ns.charKey) and (o.t or 0) >= when - 3 * 86400 and (o.t or 0) <= when + 2 * 86400
            and (not match or math.abs((o.a or 0) - f.net) < math.abs((match.a or 0) - f.net)) then match = o end
        end
        if match then match.a, match.n, match.f = f.net, f.count or match.n, true
        else
          local okL, k = pcall(self.AHNoteSold, self, id, qty, f.net, nil, when)
          if okL and k then for _, o in ipairs(d.sold or {}) do if o.k == k then o.f = true break end end end
        end
      end
    end
  end
  r.invSeen = next(seenNow) and seenNow or nil
  r.mailGold = here > 0 and here or nil
  salesChanged()
end
-- Ce qui est en route et ce qui t'attend : { list (la plus proche d'abord), coming, here, unknown } ; rien : nil
function ns:SalesPending(key)
  if not self.db then return nil end
  -- (key : un autre de tes personnages, d'après ce qu'il attendait à sa dernière connexion)
  local other = key and key ~= self.charKey
  local r, now = other and (self.db.inv or {})[key] or not other and self:MyInventory(), time()
  if type(r) ~= "table" then return nil end
  local o = { list = {}, coming = 0, here = r.mailGold or 0, unknown = 0 }
  for _, s in ipairs(r.sales or {}) do
    if s.eta > now then
      o.list[#o.list + 1] = s
      if s.amount then o.coming = o.coming + s.amount else o.unknown = o.unknown + 1 end
    else o.here = o.here + (s.amount or 0); if not s.amount then o.late = true end end
  end
  table.sort(o.list, function(a, b) return a.eta < b.eta end)
  return (#o.list > 0 or o.here > 0 or o.late) and o or nil
end
function ns.SalesTip(tt, o)
  o = o or ns:SalesPending()
  if not o then return end
  local top = o.here > 0 or o.late
  if o.here > 0 then tt:AddDoubleLine(ns.Tr("À prendre à la boîte aux lettres"), ns.MoneyText(o.here), 1, 0.82, 0, 1, 1, 1)
  elseif o.late then ns.TrAdd(tt, "À prendre à la boîte aux lettres", 1, 0.82, 0) end
  if #o.list == 0 then return top and true or nil end
  -- (29/12/2026, « espace, retour, etc. ? ») une ligne vide entre deux blocs
  if top then tt:AddLine(" ") end
  ns.TrAdd(tt, "Ventes en route", 1, 0.82, 0)
  for i, s in ipairs(o.list) do
    if i > 12 then ns.TrAdd(tt, "…", 0.7, 0.7, 0.7); break end
    -- (29/12/2026, « le montant toujours à droite et les minutes avant ») le montant au bord droit, aligné sur le total
    tt:AddDoubleLine((s.name or "?") .. ((s.n or 1) > 1 and " ×" .. s.n or "") .. "  |cff9d9d9d" .. math.max(1, math.ceil((s.eta - time()) / 60)) .. " min|r",
      s.amount and ns.MoneyText(s.amount) or ns.Tr("montant inconnu"), 1, 1, 1, 1, 1, 1)
  end
  -- (29/12/2026, « j'aimerais que la somme et les ventes soient affichées ») la somme, dès qu'il y a plusieurs ventes
  if #o.list > 1 and o.coming > 0 then tt:AddDoubleLine(ns.Tr("Total"), ns.MoneyText(o.coming), 1, 0.82, 0, 1, 1, 1) end
  return true
end

-- Les objets qui attendent à la boîte (29/12/2026, « possible également de savoir ce qu'il y a d'autre comme objet ?
-- les marques des champs de bataille qui m'attendent dans la boîte ? »). Loin de la boîte, le jeu ne donne que le nom
-- des trois derniers expéditeurs : un maître de guerre n'envoie que les marques de son champ de bataille (leur nombre
-- reste inconnu) ; le reste est ce qui était encore dans la boîte à ta dernière visite (ScanMail). Rend vrai s'il a écrit.
local BATTLE = { { "arathi", 20559 }, { "chanteguerre", 20558 }, { "warsong", 20558 }, { "alterac", 20560 }, { "sombrelance", 274895 }, { "darkspear", 274895 } }
-- Leur nombre (29/12/2026, « pas le nombre de marques pour chaque ? ») : le jeu ne le dit pas loin de la boîte, alors il
-- est compté à la fin de chaque partie. Une partie donne 3 marques au vainqueur, 1 au perdant ; celles qui n'arrivent pas
-- dans les sacs (sacs pleins, maximum atteint) partent au courrier. Compté pour ce personnage (r.mailWait), remis à zéro
-- à l'ouverture de la boîte, où le vrai contenu est relu (ScanMail).
local MARK_OF = { [489] = 20558, [2996] = 20558, [529] = 20559, [30] = 20560, [2997] = 274895 } -- (numéro d'instance)
local IS_MARK = { [20558] = true, [20559] = true, [20560] = true, [274895] = true }
local match -- { id = marque, base = dans les sacs en entrant, done }
local function markCount(id)
  local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
  local ok, n = pcall(fn or function() end, id)
  return ok and ns.isNum(n) and n or 0
end
local function matchClose()
  local m = match
  if not (m and m.won ~= nil and not m.done and ns.db) then return end
  m.done = true
  local lost = (m.won and 3 or 1) - math.max(0, markCount(m.id) - m.base)
  if lost <= 0 then return end
  local ok, r = pcall(ns.MyInventory, ns)
  if not (ok and type(r) == "table") then return end
  r.mailWait = type(r.mailWait) == "table" and r.mailWait or {}
  r.mailWait[m.id] = (r.mailWait[m.id] or 0) + lost
end
ns._MatchClose = matchClose
do
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PVP_MATCH_COMPLETE", "UPDATE_BATTLEFIELD_STATUS" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, event)
    local ok, _, kind, _, _, _, _, _, inst = pcall(GetInstanceInfo or function() end)
    local id = ok and kind == "pvp" and MARK_OF[inst] or nil
    if event == "PLAYER_ENTERING_WORLD" then
      matchClose() -- (sorti avant le délai : compté maintenant)
      match = id and { id = id, base = markCount(id) } or nil
      return
    end
    local m = match
    if not (m and id == m.id) or m.won ~= nil then return end
    local okW, w = pcall(GetBattlefieldWinner or function() end)
    if not (okW and (w == 0 or w == 1)) then return end
    local okF, fac = pcall(UnitFactionGroup, "player")
    m.won = okF and ((w == 0 and fac == "Horde") or (w == 1 and fac == "Alliance")) or false
    -- (les marques arrivent dans les sacs à la fin de la partie : on leur laisse quelques secondes)
    if C_Timer and C_Timer.After then C_Timer.After(5, matchClose) end
  end)
end
function ns.BattleMailMark(sender)
  if type(sender) ~= "string" then return nil end
  local s = sender:lower()
  if not (s:find("tre de guerre", 1, true) or s:find("battlemaster", 1, true)) then return nil end
  for _, b in ipairs(BATTLE) do if s:find(b[1], 1, true) then return b[2] end end
end
-- Marques de champ de bataille qui t'attendent au courrier : { [objet] = nombre } — celles restées dans la boîte à ta
-- dernière visite plus celles comptées en fin de partie. (31/12/2026 : le bas du sac les compte avec celles du sac)
function ns.MailMarks()
  local out = {}
  if not ns.db then return out end
  local okR, r = pcall(ns.MyInventory, ns)
  r = okR and type(r) == "table" and r or {}
  local inBox, wait = type(r.mail) == "table" and r.mail or {}, type(r.mailWait) == "table" and r.mailWait or {}
  for id in pairs(IS_MARK) do
    local n = (ns.isNum(inBox[id]) and inBox[id] or 0) + (ns.isNum(wait[id]) and wait[id] or 0)
    if n > 0 then out[id] = n end
  end
  return out
end
function ns.MailItemsTip(tt, gap)
  if not ns.db then return false end
  -- (gap : quelque chose est déjà écrit au-dessus ; une ligne vide avant chaque bloc)
  local function head(text) if gap then tt:AddLine(" ") end ns.TrAdd(tt, text, 1, 0.82, 0); gap = true end
  local function name(id)
    local ok, n = pcall(ns.ItemLinkOrName, ns, id)
    return ok and type(n) == "string" and n or ("#" .. tostring(id))
  end
  local wrote = false
  local okR, r = pcall(ns.MyInventory, ns)
  r = okR and type(r) == "table" and r or {}
  local inBox = type(r.mail) == "table" and r.mail or {}
  -- Marques : celles restées dans la boîte, celles comptées en fin de partie, et celles qu'annonce un expéditeur
  local marks = ns.MailMarks()
  local senders = { pcall(GetLatestThreeSenders or function() end) }
  if senders[1] then
    for i = 2, 4 do
      local id = ns.BattleMailMark(senders[i])
      if id and not marks[id] then marks[id] = 0 end
    end
  end
  local ml = {}
  for id, n in pairs(marks) do ml[#ml + 1] = { id, n, name(id) } end
  table.sort(ml, function(a, b) if a[3] ~= b[3] then return a[3] < b[3] end return a[1] < b[1] end)
  for _, x in ipairs(ml) do
    if not wrote then head("Marques à prendre"); wrote = true end
    -- (nombre inconnu : partie jouée avant ce décompte, ou sur un autre ordinateur)
    if x[2] > 0 then tt:AddDoubleLine(x[3], "×" .. x[2], 1, 1, 1, 1, 1, 1)
    else tt:AddDoubleLine(x[3], "|cff9d9d9d" .. ns.Tr("envoyées par le maître de guerre") .. "|r", 1, 1, 1, 1, 1, 1) end
  end
  local list = {}
  for id, n in pairs(inBox) do
    if ns.isNum(id) and ns.isNum(n) and n > 0 and not marks[id] then list[#list + 1] = { id, n, name(id) } end
  end
  if #list > 0 then
    table.sort(list, function(a, b) if a[3] ~= b[3] then return a[3] < b[3] end return a[1] < b[1] end)
    head("Dans la boîte à ta dernière visite")
    for i, x in ipairs(list) do
      if i > 8 then ns.TrAdd(tt, string.format(ns.Tr("… et %d de plus"), #list - 8), 0.7, 0.7, 0.7); break end
      ns.TrAdd(tt, x[3] .. (x[2] > 1 and " ×" .. x[2] or ""), 1, 1, 1)
    end
    wrote = true
  end
  return wrote
end

-- Le jeu annonce une vente finie (vendue, expirée, retirée), où que tu sois
local GONE = { [1] = true, [4] = true, [5] = true }
local SOLD = 4
function ns:AuctionGone(notification, auctionID, text)
  if not (self.db and GONE[notification] and auctionID) then return end
  if notification == SOLD then return self:HearSale(auctionID, text) end -- (l'argent arrive plus tard)
  local r = self:MyInventory()
  for i = #(r.ah or {}), 1, -1 do if r.ah[i][4] == auctionID then table.remove(r.ah, i) end end
end
-- Enchère dépassée (30/12/2026) : un mot à l'écran avec l'objet, quand un autre joueur passe devant ta mise.
-- Ce que le jeu envoie (interface de Forever, Blizzard_ChatFrameUtil et documentation de l'hôtel des ventes) :
-- AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION (3 = enchère dépassée, le nom de l'objet, le numéro de l'enchère s'il est
-- connu), et la phrase ERR_AUCTION_OUTBID_S dans la discussion. Les deux arrivent pour la même enchère, dans un ordre
-- inconnu : réunies une seconde plus tard, dites une fois. Tes mises (lien et montant) sont retenues quand le jeu en
-- donne la liste (BIDS_UPDATED), pour montrer le bon objet ; sans elle, le nom envoyé par le jeu suffit.
-- Réglage « Enchère dépassée » (ahOutbid), coupé au départ. Rien n'est écrit dans la discussion, rien n'est enchéri.
local OUTBID, BID_PLACED, BID_KEEP = 3, 0, 49 * 3600 -- (une enchère dure 48 h au plus)
local function plainName(s)
  return strtrim((s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("|%d", ""):gsub("[%[%]]", "")))
end
-- Nom de l'objet dans la phrase du jeu (« Votre enchère sur %s a été dépassée. ») ; nil si ce n'est pas elle
local function outbidName(text)
  local fmt = ERR_AUCTION_OUTBID_S
  if not (ns.isStr(text) and ns.isStr(fmt)) then return nil end
  local a, b = fmt:find("%s", 1, true)
  if not a then return nil end
  local pre, post = fmt:sub(1, a - 1):gsub("|%d%s*$", ""), fmt:sub(b + 1)
  if #text <= #pre + #post or text:sub(1, #pre) ~= pre or (post ~= "" and text:sub(-#post) ~= post) then return nil end
  local name = plainName(text:sub(#pre + 1, #text - #post))
  return name ~= "" and name or nil
end
ns._OutbidName = outbidName -- (tests)
function ns:NoteMyBids()
  if not (self.db and C_AuctionHouse and C_AuctionHouse.GetBids) then return end
  local ok, list = pcall(C_AuctionHouse.GetBids)
  if not ok or type(list) ~= "table" then return end
  local r, now = self:MyInventory(), time()
  r.bids = type(r.bids) == "table" and r.bids or {}
  for id, b in pairs(r.bids) do if type(b) ~= "table" or (b[3] or 0) + BID_KEEP < now then r.bids[id] = nil end end
  for _, b in ipairs(list) do
    if type(b) == "table" and ns.isNum(b.auctionID) then
      local old = r.bids[b.auctionID]
      r.bids[b.auctionID] = { ns.isStr(b.itemLink) and b.itemLink or (old and old[1]) or false,
        ns.isNum(b.bidAmount) and b.bidAmount or (old and old[2]) or false, now,
        type(b.itemKey) == "table" and ns.isNum(b.itemKey.itemID) and b.itemKey.itemID or (old and old[4]) or false }
    end
  end
end
local outHeard, outHearing = { ids = {}, names = {} }, false
local function sayOutbid(name, bid)
  ns._lastOutbid = { name = name, bid = bid } -- (tests)
  if not (ns.ConfortOn and ns:ConfortOn("ahOutbid")) then return end
  local link, amount, id = bid and bid[1], bid and bid[2], bid and bid[4]
  local shown = ns.isStr(link) and link or name or ""
  if shown == "" then shown = ns.FrEn("un objet", "an item") end
  local icon = ""
  if ns.isNum(id) and C_Item and C_Item.GetItemIconByID then
    local ok, tex = pcall(C_Item.GetItemIconByID, id)
    if ok and tex then icon = "|T" .. tostring(tex) .. ":0|t " end
  end
  local msg = string.format(ns.FrEn("Enchère dépassée : %s", "Outbid: %s"), icon .. shown)
  if ns.isNum(amount) and amount > 0 and ns.MoneyText then
    msg = msg .. string.format(ns.FrEn(" (ta mise : %s)", " (your bid: %s)"), ns.MoneyText(amount))
  end
  ns.Notice(msg)
end
local function flushOutbids()
  local ids, names = outHeard.ids, outHeard.names
  outHeard, outHearing = { ids = {}, names = {} }, false
  local bids = ns.db and ns:MyInventory().bids
  for _, h in ipairs(ids) do
    local bid = h.id and type(bids) == "table" and bids[h.id] or nil
    if h.id and type(bids) == "table" then bids[h.id] = nil end -- (dépassée : ce n'est plus ta mise)
    sayOutbid(h.name, bid)
  end
  -- (phrases de la discussion en plus des annonces : des enchères que l'annonce n'a pas données)
  for i = #ids + 1, #names do sayOutbid(names[i], nil) end
end
function ns:HearOutbid(auctionID, text, fromChat)
  if not self.db then return end
  if fromChat then
    local name = outbidName(text)
    if not name then return end
    outHeard.names[#outHeard.names + 1] = name
  else
    outHeard.ids[#outHeard.ids + 1] = { id = ns.isNum(auctionID) and auctionID or nil,
      name = ns.isStr(text) and (outbidName(text) or plainName(text)) or nil }
  end
  if not outHearing then outHearing = true; C_Timer.After(1, function() pcall(flushOutbids) end) end
end
local function auctioned(r, id, now)
  local n = 0
  for _, a in ipairs(r.ah or {}) do if a[1] == id and (a[3] or 0) > now then n = n + (a[2] or 1) end end
  return n
end

-- Où est cet objet ? { { who, bags, bank, worn, ah }, ... } (personnages du même royaume et de la même faction)
function ns:ItemCounts(id)
  local out = {}
  if not (self.db and id) then return out end
  local myFaction = UnitFactionGroup and UnitFactionGroup("player")
  if self.ConfortOn and self:ConfortOn("itemCountsAllFactions") then myFaction = nil end
  local now = time()
  for who, r in pairs(self:Inventories()) do
    if not r.faction or not myFaction or r.faction == myFaction then
      local b, k, w = (r.bags or {})[id] or 0, (r.bank or {})[id] or 0, (r.worn or {})[id] or 0
      local a, m = auctioned(r, id, now), (r.mail or {})[id] or 0
      if b + k + w + a + m > 0 then out[#out + 1] = { who = who, bags = b, bank = k, worn = w, ah = a, mail = m, class = r.class } end
    end
  end
  if self.ConfortOn and self:ConfortOn("itemCountsByName") then
    table.sort(out, function(a, b) return a.who < b.who end)
  else
    table.sort(out, function(a, b) return (a.bags + a.bank + a.worn + a.ah + a.mail) > (b.bags + b.bank + b.worn + b.ah + b.mail) end)
  end
  return out
end

-- Infobulle : quantité sur chaque personnage (+ banque de guilde). held : nombre d'exemplaires de la pile survolée, s'ils
-- sont à toi ; quand tu n'en as pas d'autre, il n'y a rien à dire.
function ns:AddCountLines(tooltip, id, head, held)
  if not (self.db and self:Opt("itemCounts") and id) then return end
  if self.ConfortOn and self:ConfortOn("itemCountsShift") and not (IsShiftKeyDown and IsShiftKeyDown()) then return end
  local counts = self:ItemCounts(id)
  local gb = self.GuildBankCount and self:GuildBankCount(id) or 0
  if #counts == 0 and gb == 0 then return end
  local parts, total = {}, gb
  for _, c in ipairs(counts) do
    local n = c.bags + c.bank + c.worn + (c.ah or 0) + (c.mail or 0)
    total = total + n
    local cc = c.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
    local name = ns.ShortName and ns.ShortName(c.who) or c.who
    if cc then name = string.format("|cff%02x%02x%02x%s|r", math.floor(cc.r * 255 + 0.5), math.floor(cc.g * 255 + 0.5), math.floor(cc.b * 255 + 0.5), name) end
    local where = {}
    -- (31/12/2026 : le lieu puis le nombre, comme « Banque de guilde 5 » — « 1 sacs » se lisait mal)
    if c.bags > 0 then where[#where + 1] = ns.FrEn("sacs", "bags") .. " " .. c.bags end
    if c.bank > 0 then where[#where + 1] = ns.FrEn("banque", "bank") .. " " .. c.bank end
    if c.worn > 0 then where[#where + 1] = ns.FrEn("porté", "worn") end
    if (c.ah or 0) > 0 then where[#where + 1] = ns.FrEn("HV", "AH") .. " " .. c.ah end
    if (c.mail or 0) > 0 then where[#where + 1] = ns.FrEn("courrier", "mail") .. " " .. c.mail end
    parts[#parts + 1] = name .. " |cff9d9d9d" .. table.concat(where, ", ") .. "|r"
  end
  if gb > 0 then parts[#parts + 1] = "|cff40c0ffBanque de guilde|r |cff9d9d9d" .. gb .. "|r" end
  if held and #parts == 1 and total == held and counts[1] and counts[1].who == charKey() then return end
  if head then head() end
  -- Une ligne par groupe de deux, pour rester compact
  for i = 1, #parts, 2 do
    -- (le nom en doré comme « Marchand » et « Sert en », le total en gris)
    local l, r = i == 1 and ("|cffffd100" .. ns.FrEn("Possédé", "Owned") .. "|r |cff9a9a9a(" .. total .. ")|r") or " ", parts[i] .. (parts[i + 1] and ("  ·  " .. parts[i + 1]) or "")
    if tooltip.AddDoubleLine then ns.TrAdd2(tooltip, l, r, 1, 1, 1, 1, 1, 1) else ns.TrAdd(tooltip, l .. "  " .. r) end
  end
end

-- Recherche dans tous les inventaires (nom de l'objet, sans accents)
function ns:SearchInventories(query)
  local q = ns.Fold(query or "")
  local res = {}
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local seen = {}
  for _, r in pairs(self:Inventories()) do
    for _, t in ipairs({ r.bags or {}, r.bank or {}, r.worn or {}, r.mail or {} }) do
      for id in pairs(t) do
        if not seen[id] then
          seen[id] = true
          local ok, name = pcall(GetInfo, id)
          name = (ok and ns.isStr(name) and name) or (ns.KeptItemName and ns.KeptItemName(id)) or (ns.ITEMS_NAME and ns.ITEMS_NAME[id]) or ""
          if ns.ItemMatches(id, name, q) then res[#res + 1] = { id = id, name = name } end
        end
      end
    end
  end
  table.sort(res, function(a, b) return a.name < b.name end)
  return res
end

---------------------------------------------------------------------------
-- Courrier (12/12/2026, ce que Syndicator comptait) : ce qui attend dans ta boîte aux lettres, relu à chaque ouverture,
-- et ce que tu envoies à un de tes personnages, compté chez lui dès l'envoi (jusqu'à ce qu'il ouvre sa boîte).
---------------------------------------------------------------------------
local function call(fn, ...) if type(fn) ~= "function" then return nil end local ok, a, b, c, d = pcall(fn, ...); if ok then return a, b, c, d end end
function ns:ScanMail()
  if not (self.db and GetInboxNumItems) then return end
  local n = call(GetInboxNumItems)
  if not ns.isNum(n) then return end
  local items = {}
  for i = 1, n do
    for j = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
      local _, id, _, count = call(GetInboxItem, i, j)
      if ns.isNum(id) and id > 0 then items[id] = (items[id] or 0) + (ns.isNum(count) and count or 1) end
    end
  end
  local r = self:MyInventory()
  r.mail, r.mailT = items, time()
  r.mailWait = nil -- (marques comptées en fin de partie : la boîte ouverte dit maintenant le vrai nombre)
end

-- Pièces jointes du courrier en préparation, gardées jusqu'à l'envoi
local sending, sendTo = {}, nil
function ns:NoteMailAttachments()
  wipe(sending)
  for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
    local _, id, _, count = call(GetSendMailItem, i)
    if ns.isNum(id) and id > 0 then sending[#sending + 1] = { id, ns.isNum(count) and count or 1 } end
  end
end
-- Destinataire tapé (« Nom » ou « Nom-Royaume ») → un de tes personnages, ou rien
function ns:OwnCharacter(name)
  if not (self.db and ns.isStr(name) and name ~= "") then return nil end
  local want = ns.Fold(strtrim(name)):match("^([^%-%s]+)")
  if not want then return nil end
  for who in pairs(self:Inventories()) do
    if ns.Fold(who):match("^([^%-%s]+)") == want and who ~= charKey() then return who end
  end
  return nil
end
function ns:MailSent()
  local who = sendTo and self:OwnCharacter(sendTo)
  sendTo = nil
  if not who then return end
  local r = self:Inventories()[who]
  r.mail = r.mail or {}
  for _, x in ipairs(sending) do r.mail[x[1]] = (r.mail[x[1]] or 0) + x[2] end
  wipe(sending)
end
function ns._MailRecipient(name) sendTo = name end -- (tests)

---------------------------------------------------------------------------
-- Monnaies de chaque personnage (insignes, honneur…), pour l'infobulle d'une monnaie : combien en a chacun
---------------------------------------------------------------------------
function ns:ScanCurrencies()
  local C = C_CurrencyInfo
  if not (self.db and C and C.GetCurrencyListSize and C.GetCurrencyListInfo) then return end
  local n = call(C.GetCurrencyListSize)
  if not ns.isNum(n) then return end
  local cur = {}
  for i = 1, math.min(n, 300) do
    local info = call(C.GetCurrencyListInfo, i)
    if type(info) == "table" and not info.isHeader and ns.isNum(info.quantity) and info.quantity > 0 then
      local id = info.currencyID
      if not ns.isNum(id) and C.GetCurrencyListLink then id = tonumber((call(C.GetCurrencyListLink, i) or ""):match("currency:(%d+)")) end
      if ns.isNum(id) then cur[id] = info.quantity end
    end
  end
  self:MyInventory().cur = cur
end
function ns:AddCurrencyLines(tooltip, id)
  if not (self.db and self:Opt("itemCounts") and ns.isNum(id)) then return end
  if self.ConfortOn and self:ConfortOn("itemCountsShift") and not (IsShiftKeyDown and IsShiftKeyDown()) then return end
  local me, parts, total, others = charKey(), {}, 0, 0
  local list = {}
  for who, r in pairs(self:Inventories()) do
    local q = type(r.cur) == "table" and r.cur[id]
    if ns.isNum(q) and q > 0 then list[#list + 1] = { who = who, q = q, class = r.class }; if who ~= me then others = others + 1 end end
  end
  if others == 0 then return end
  table.sort(list, function(a, b) return a.q > b.q end)
  for _, c in ipairs(list) do
    total = total + c.q
    local cc = c.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
    local name = ns.ShortName and ns.ShortName(c.who) or c.who
    if cc then name = string.format("|cff%02x%02x%02x%s|r", math.floor(cc.r * 255 + 0.5), math.floor(cc.g * 255 + 0.5), math.floor(cc.b * 255 + 0.5), name) end
    parts[#parts + 1] = name .. " |cff9d9d9d" .. c.q .. "|r"
  end
  for i = 1, #parts, 2 do
    local l, r = i == 1 and ("Tes personnages (" .. total .. ")") or " ", parts[i] .. (parts[i + 1] and ("  ·  " .. parts[i + 1]) or "")
    if tooltip.AddDoubleLine then ns.TrAdd2(tooltip, l, r, 1, 1, 1, 1, 1, 1) else ns.TrAdd(tooltip, l .. "  " .. r) end
  end
end

---------------------------------------------------------------------------
-- Les objets cherchés, déplacés d'un clic (12/12/2026, ce que Baganator faisait) : à la banque, des sacs vers la banque
-- ou l'inverse ; au courrier (onglet Envoyer), joints à la lettre ; chez un marchand, vendus après une question.
-- Comme un clic droit du joueur sur chaque objet, quelques-uns à la fois, jamais en combat ; rien d'un ensemble ni de ce
-- que tu as marqué « à garder » n'est vendu.
---------------------------------------------------------------------------
local function shown(name) local f = _G[name]; return f and f.IsShown and f:IsShown() and true or false end
function ns.TransferPlace()
  if shown("BankFrame") then return "bank" end
  if shown("SendMailFrame") and shown("MailFrame") then return "mail" end
  if shown("MerchantFrame") then return "merchant" end
  return nil
end
local function linkName(link) return ns.isStr(link) and link:match("%[(.-)%]") or nil end
-- Cases qui correspondent à la recherche : { sac, case, objet, quantité, prix de vente }
function ns:MatchingSlots(from, q)
  local out = {}
  if not (C_Container and q and q ~= "") then return out end
  local bags = {}
  if from == "bank" then for _, t in ipairs(bankTabs()) do bags[#bags + 1] = t.bag end else bags = bagList() end
  local sets = (from == "sell" and self.EquipmentSetItemIDs) and self:EquipmentSetItemIDs() or {}
  for _, bag in ipairs(bags) do
    for s = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
      local ok, i = pcall(C_Container.GetContainerItemInfo, bag, s)
      local id = ok and type(i) == "table" and i.itemID
      if id and not i.isLocked and ns.ItemMatches(id, linkName(i.hyperlink), q) then
        local keep = from == "sell" and (i.hasNoValue == true or sets[id] or (ns.ConfortIsKept and ns.ConfortIsKept(id)))
        if not keep then
          local price = 0
          if from == "sell" then
            local ok2, _, _, _, _, _, _, _, _, _, _, p = pcall((C_Item and C_Item.GetItemInfo) or GetItemInfo, id)
            price = (ok2 and ns.isNum(p) and p or 0) * (i.stackCount or 1)
          end
          out[#out + 1] = { bag, s, id, i.stackCount or 1, price }
        end
      end
    end
  end
  return out
end
local moving = false
function ns:MoveSlots(list, place, done)
  if moving or #list == 0 or (InCombatLockdown and InCombatLockdown()) then return false end
  moving = true
  local i, moved = 1, 0
  local step
  step = function()
    local ok = pcall(function()
      for _ = 1, 6 do
        local x = list[i]
        if not x or ns.TransferPlace() ~= place or (InCombatLockdown and InCombatLockdown()) then i = #list + 1; break end
        i = i + 1
        local info = C_Container.GetContainerItemInfo(x[1], x[2])
        if info and info.itemID == x[3] and not info.isLocked then C_Container.UseContainerItem(x[1], x[2]); moved = moved + 1 end
      end
    end)
    if ok and i <= #list then C_Timer.After(0.3, step)
    else moving = false; if done then C_Timer.After(0.5, function() pcall(done, moved) end) end end
  end
  step()
  return true
end
function ns:MoveMatching(from, q)
  local place = ns.TransferPlace()
  if not place then return end
  local list = self:MatchingSlots(place == "merchant" and "sell" or from, q)
  if place == "mail" then
    local free = 0
    for k = 1, (ATTACHMENTS_MAX_SEND or 12) do local _, id = call(GetSendMailItem, k); if not id then free = free + 1 end end
    for k = #list, free + 1, -1 do list[k] = nil end
  end
  if #list == 0 then ns.Notice("Aucun objet à déplacer pour cette recherche.") return end
  local function refresh() if ns.RefreshHubSoon then ns:RefreshHubSoon("bags") end end
  if place == "merchant" then
    local total = 0
    for _, x in ipairs(list) do total = total + x[5] end
    ns.Ask({ text = ns.FrEn("Vendre " .. ns.N(#list, "objet", "objets") .. " pour " .. ns.MoneyText(total) .. " ?",
        "Sell " .. #list .. (#list > 1 and " items" or " item") .. " for " .. ns.MoneyText(total) .. "?")
        .. "\n\n" .. ns.Tr("Tes ensembles et ce que tu gardes ne sont jamais vendus."),
      onAccept = function() self:MoveSlots(list, "merchant", refresh) end })
    return
  end
  self:MoveSlots(list, place, refresh)
end

-- Oublier un de tes personnages (supprimé, renommé…) : il disparaît des listes et des infobulles ; il revient s'il se
-- reconnecte
function ns.ForgetCharacter(who)
  if not (ns.db and ns.isStr(who) and who ~= charKey()) then return end
  local n = ns.ShortName and ns.ShortName(who) or who
  ns.Ask({ text = ns.FrEn("Oublier " .. n .. " ?", "Forget " .. n .. "?") .. "\n\n"
      .. ns.Tr("Ses sacs, sa banque, son courrier et son or ne seront plus montrés. Ils reviendront s'il se connecte de nouveau."),
    onAccept = function()
      ns:Inventories()[who] = nil
      if ns.RefreshHubSoon then ns:RefreshHubSoon("bags") end
    end })
end

function ns:InitBags()
  local f = CreateFrame("Frame")
  local pending, combatDirty = false, false
  -- En combat (munitions, nourriture : les sacs changent sans cesse) : une seule lecture, à la fin du combat
  local function later()
    if pending then return end
    pending = true
    C_Timer.After(1, function()
      pending = false
      if InCombatLockdown and InCombatLockdown() then combatDirty = true; return end
      pcall(ns.ScanInventory, ns)
    end)
  end
  -- La banque n'est lisible qu'ouverte : on ne la relit pas après sa fermeture (elle paraîtrait vide)
  local bankOpen, bankPending = false, false
  local function readBankIfOpen() if bankOpen then pcall(ns.ScanBankInventory, ns) end end
  -- Rangement en rafale : une seule lecture pour tous les changements d'un même instant
  local function bankLater()
    if bankPending then return end
    bankPending = true
    C_Timer.After(0.3, function() bankPending = false; readBankIfOpen() end)
  end
  for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "PLAYER_EQUIPMENT_CHANGED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
    "PLAYERBANKSLOTS_CHANGED", "BANK_TABS_CHANGED", "PLAYER_REGEN_ENABLED" }) do pcall(f.RegisterEvent, f, ev) end
  f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then if combatDirty then combatDirty = false; later() end return end
    if event == "BANKFRAME_OPENED" then bankOpen = true
    elseif event == "BANKFRAME_CLOSED" then bankOpen = false end
    if bankOpen and (event == "BANKFRAME_OPENED" or event:find("^PLAYERBANK") or event == "BANK_TABS_CHANGED" or event == "BAG_UPDATE_DELAYED") then
      -- (une seconde lecture : les onglets arrivent parfois un instant après l'ouverture)
      bankLater()
      if event == "BANKFRAME_OPENED" then C_Timer.After(1.5, readBankIfOpen) end
    end
    -- Or seul : pas besoin de relire tous les sacs
    if event == "PLAYER_MONEY" then
      if ns.db and GetMoney then local r = ns:MyInventory(); r.money, r.t = GetMoney() or r.money, time() end
      return
    end
    later()
  end)
  C_Timer.After(3, function() pcall(ns.ScanInventory, ns); pcall(ns.ScanCurrencies, ns) end)
  -- Courrier et monnaies
  local mail = CreateFrame("Frame")
  local PLACES = { MAIL_SHOW = true, MAIL_CLOSED = true, MERCHANT_SHOW = true, MERCHANT_CLOSED = true, BANKFRAME_CLOSED = true }
  for _, ev in ipairs({ "MAIL_INBOX_UPDATE", "MAIL_SEND_INFO_UPDATE", "MAIL_SEND_SUCCESS", "MAIL_FAILED", "CURRENCY_DISPLAY_UPDATE",
    "MAIL_SHOW", "MAIL_CLOSED", "MERCHANT_SHOW", "MERCHANT_CLOSED", "BANKFRAME_CLOSED" }) do
    pcall(mail.RegisterEvent, mail, ev)
  end
  local curPending, boxOpen = false, false
  mail:SetScript("OnEvent", function(_, event)
    if event == "MAIL_SHOW" then boxOpen = true elseif event == "MAIL_CLOSED" then boxOpen = false end
    -- (boutons « Déposer », « Joindre », « Vendre » de la page « Sacs et banque »)
    if PLACES[event] then if ns.RefreshHubSoon then ns:RefreshHubSoon("bags") end return end
    if event == "MAIL_INBOX_UPDATE" then pcall(ns.ScanMail, ns); if boxOpen then pcall(ns.ScanSaleMail, ns) end
    elseif event == "MAIL_SEND_INFO_UPDATE" then pcall(ns.NoteMailAttachments, ns)
    elseif event == "MAIL_SEND_SUCCESS" then pcall(ns.MailSent, ns)
    elseif event == "MAIL_FAILED" then sendTo = nil
    elseif not curPending then
      curPending = true
      C_Timer.After(2, function() curPending = false; pcall(ns.ScanCurrencies, ns) end)
    end
  end)
  -- (après l'appel du jeu, sans rien changer à l'envoi : seulement le nom du destinataire)
  if hooksecurefunc and SendMail then pcall(hooksecurefunc, "SendMail", function(name) sendTo = name end) end
  local TDP = TooltipDataProcessor
  if TDP and TDP.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Currency then
    TDP.AddTooltipPostCall(Enum.TooltipDataType.Currency, function(tip, data)
      if type(data) == "table" and ns.isNum(data.id) then pcall(ns.AddCurrencyLines, ns, tip, data.id) end
    end)
  end
  -- Ventes en cours : notées chaque fois que le jeu donne la liste (onglet « Enchères » du jeu, « Mes ventes » de
  -- FORGEVER), et redemandées 5 s après ta dernière mise en vente ou annulation. Rien n'est demandé à l'ouverture de
  -- l'hôtel des ventes : on ne demande rien au jeu avant ton premier clic.
  local ah, ahOpen, ahWait = CreateFrame("Frame"), false, 0
  for _, ev in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "OWNED_AUCTIONS_UPDATED", "AUCTION_HOUSE_AUCTION_CREATED",
    "AUCTION_CANCELED", "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION", "CHAT_MSG_SYSTEM", "BIDS_UPDATED", "BID_ADDED" }) do
    pcall(ah.RegisterEvent, ah, ev)
  end
  local function ask() if ahOpen and ns.AHAskOwned then pcall(ns.AHAskOwned, ns) end end
  ah:SetScript("OnEvent", function(_, event, a1, a2, a3)
    if event == "AUCTION_HOUSE_SHOW" then ahOpen = true
    elseif event == "AUCTION_HOUSE_CLOSED" then ahOpen = false; ahWait = ahWait + 1
    elseif event == "OWNED_AUCTIONS_UPDATED" then pcall(ns.NoteOwnedAuctions, ns)
    elseif event == "BIDS_UPDATED" or event == "BID_ADDED" then pcall(ns.NoteMyBids, ns)
    elseif event == "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION" then
      if a1 == OUTBID then pcall(ns.HearOutbid, ns, a3, a2) else pcall(ns.AuctionGone, ns, a1, a3, a2) end
    elseif event == "CHAT_MSG_SYSTEM" then pcall(ns.HearSale, ns, nil, a1); pcall(ns.HearOutbid, ns, nil, a1, true)
    else
      ahWait = ahWait + 1
      local mine = ahWait
      C_Timer.After(5, function() if mine == ahWait then ask() end end)
    end
  end)
end
