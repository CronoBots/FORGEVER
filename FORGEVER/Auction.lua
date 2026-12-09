local ADDON, ns = ...

-- Hôtel des ventes : scan des objets équipables en vente, puis améliorations triées par gain et par prix.
-- Fonctionne avec l'interface moderne (C_AuctionHouse) et l'ancienne (QueryAuctionItems), selon le client.

local scanning = false
local ahFrame = CreateFrame("Frame")

local function realmKey()
  local fg = UnitFactionGroup and UnitFactionGroup("player") or "?"
  return (GetRealmName() or "?") .. "-" .. fg
end

function ns:AHData()
  self.db.ah = self.db.ah or {}
  local k = realmKey()
  self.db.ah[k] = self.db.ah[k] or { t = 0, prices = {}, links = {} }
  -- Copie de secours restée d'un scan interrompu (rechargement pendant le scan)
  if not scanning then self.db.ah[k]._prev = nil end
  return self.db.ah[k]
end

-- Prix avec les pièces du jeu (or, argent, cuivre), comme dans les fenêtres de Blizzard
local COIN = {
  g = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t",
  s = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
  c = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t",
}
-- Montant arrondi pour les infobulles : pièces d'or seules à partir de 100 po, or et argent à partir de 1 po
function ns.MoneyShort(copper)
  copper = math.floor(tonumber(copper) or 0)
  if copper >= 1000000 then return ns.MoneyText(math.floor(copper / 10000 + 0.5) * 10000) end
  if copper >= 10000 then return ns.MoneyText(math.floor(copper / 100 + 0.5) * 100) end
  return ns.MoneyText(copper)
end
function ns.MoneyText(copper)
  copper = math.floor(tonumber(copper) or 0)
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  local parts = {}
  if g > 0 then parts[#parts + 1] = (BreakUpLargeNumbers and BreakUpLargeNumbers(g) or tostring(g)) .. COIN.g end
  if s > 0 or (g > 0 and c > 0) then parts[#parts + 1] = s .. COIN.s end
  if c > 0 or #parts == 0 then parts[#parts + 1] = c .. COIN.c end
  return table.concat(parts, " ")
end

function ns:IsAHOpen()
  return (AuctionHouseFrame and AuctionHouseFrame:IsShown()) or (AuctionFrame and AuctionFrame:IsShown()) or false
end

local function setStatus(text)
  ns.ahStatus = text
  if ns.ahButton and ns.ahButton.label then ns.ahButton.label:SetText(text) end
  if ns.RefreshHub then ns:RefreshHub("ah") end
end

-- Historique : prix le plus bas de chaque jour, 14 jours au plus (« jour:prix,jour:prix »)
local HIST_DAYS = 14
local function recordHistory(data)
  data.hist = data.hist or {}
  local day = math.floor(time() / 86400)
  for id, p in pairs(data.prices) do
    local h, out, found = data.hist[id] or "", {}, false
    for d, v in h:gmatch("(%d+):(%d+)") do
      d, v = tonumber(d), tonumber(v)
      if d == day then v = math.min(v, math.floor(p.p)); found = true end
      if day - d < HIST_DAYS then out[#out + 1] = d .. ":" .. v end
    end
    if not found then out[#out + 1] = day .. ":" .. math.floor(p.p) end
    data.hist[id] = table.concat(out, ",")
  end
  -- Objets plus en vente : leurs jours de plus de 14 jours sont retirés aussi (sinon l'historique gardait
  -- pour toujours chaque objet vu une fois, et la sauvegarde grossissait de semaine en semaine)
  for id, h in pairs(data.hist) do
    if not data.prices[id] then
      local out = {}
      for d, v in tostring(h):gmatch("(%d+):(%d+)") do
        if day - tonumber(d) < HIST_DAYS then out[#out + 1] = d .. ":" .. v end
      end
      data.hist[id] = #out > 0 and table.concat(out, ",") or nil
    end
  end
end
ns._AHRecordHistory = recordHistory

-- Moyenne des jours précédents (sans aujourd'hui), nombre de jours, prix le plus bas vu
function ns:AHHistory(id)
  local data = self.db and self.db.ah and self.db.ah[realmKey()]
  local h = data and data.hist and data.hist[id]
  if not h then return nil end
  local today = math.floor(time() / 86400)
  local sum, n, low = 0, 0, nil
  for d, v in h:gmatch("(%d+):(%d+)") do
    d, v = tonumber(d), tonumber(v)
    if d ~= today then sum, n = sum + v, n + 1 end
    low = low and math.min(low, v) or v
  end
  if n == 0 then return nil, 0, low end
  return sum / n, n, low
end

-- Bonne affaire : au moins 20 % sous la moyenne d'au moins 3 jours
function ns:AHDeal(id, price)
  local avg, n = self:AHHistory(id)
  if not (avg and n >= 3 and price and price > 0) then return nil, avg end
  local pct = (avg - price) / avg * 100
  if pct >= 20 then return pct, avg end
  return nil, avg
end

local function finish(data, count)
  if not scanning then return end
  scanning = false
  -- Résultat partiel (autre recherche faite pendant le scan, catégorie filtrée…) : on fusionne avec
  -- le dernier scan complet au lieu de l'écraser (sinon « 0 amélioration en vente » après 500 offres)
  -- Fusion seulement avec un scan complet de moins d'un jour (son heure ne bouge pas lors d'une fusion)
  local prev, prevN, prevT = data._prev, data.n or 0, data.fullT or 0
  if prev and prevN > 0 and count < prevN * 0.5 and time() - prevT < 86400 then
    for id, p in pairs(prev) do if not data.prices[id] then data.prices[id] = p end end
    count = prevN
  else
    data.n, data.fullT = count, time()
  end
  data._prev = nil
  data.t = time()
  pcall(recordHistory, data)
  ahFrame:UnregisterAllEvents()
  ahFrame:SetScript("OnUpdate", nil)
  setStatus(string.format("Scan terminé : %d offres lues", count))
  ns:InvalidateCaches("bags")
  -- Prix lus envoyés à la guilde (GuildAH.lua)
  if ns.ShareAHPrices then pcall(ns.ShareAHPrices, ns) end
  local ups = ns:AHUpgrades()
  -- Scan en arrière-plan (à l'ouverture de l'HV) : une ligne ; scan demandé : le détail des meilleures offres.
  -- La fenêtre de l'addon n'est jamais ouverte d'office : mise à jour seulement si elle est déjà ouverte sur l'HV.
  local auto = ns._ahAutoScan
  ns._ahAutoScan = nil
  ns.Print(string.format("Hôtel des ventes : %d offres lues, %d amélioration(s) en vente%s", count, #ups,
    (auto and #ups > 0) and " (détail : onglet FORGEVER de l'HV ou /wfo hv)." or "."))
  if not auto then
    for i = 1, math.min(5, #ups) do
      local x = ups[i]
      ns.Print(string.format("  %s  |cff00ff00+%.1f (+%.0f %%)|r  %s", x.link or ns:ItemLinkOrName(x.id), x.gain, x.pct, ns.MoneyText(x.price)))
    end
  end
  if ns.RefreshHub then ns:RefreshHub("ah") end
end

---------------------------------------------------------------------------
-- Interface moderne
---------------------------------------------------------------------------
local function scanModern()
  local AH = C_AuctionHouse
  local data = ns:AHData()
  local prev = {}
  for id, p in pairs(data.prices) do prev[id] = p end
  data._prev = prev
  wipe(data.prices); wipe(data.links)
  local count = 0
  local function collect()
    local ok, results = pcall(AH.GetBrowseResults)
    if not ok or type(results) ~= "table" then return end
    for _, r in ipairs(results) do
      local id = r.itemKey and r.itemKey.itemID
      if id and r.minPrice and r.minPrice > 0 then
        -- Suffixe aléatoire (« … du singe ») : prix et stats propres à chaque variante, jamais rangés sous l'objet de base
        if (r.itemKey.itemSuffix or 0) == 0 then
          local p = data.prices[id]
          if not p or r.minPrice < p.p then data.prices[id] = { p = r.minPrice, n = r.totalQuantity or 1 } end
        end
        count = count + 1
      end
    end
  end
  ahFrame:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
  ahFrame:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
  ahFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")
  local idle = 0
  ahFrame:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_CLOSED" then finish(data, count) return end
    count = 0; wipe(data.prices); collect()
    idle = 0
    setStatus(string.format("Scan en cours… %d offres", count))
    if AH.HasFullBrowseResults and not AH.HasFullBrowseResults() and AH.RequestMoreBrowseResults then
      pcall(AH.RequestMoreBrowseResults)
    else
      finish(data, count)
    end
  end)
  -- Sécurité : fin du scan si le serveur ne répond plus
  ahFrame:SetScript("OnUpdate", function(_, elapsed)
    idle = idle + elapsed
    if idle > 15 then finish(data, count) end
  end)
  local filters = {}
  if Enum and Enum.AuctionHouseFilter then
    for _, name in ipairs({ "UsableOnly", "UncommonQuality", "RareQuality", "EpicQuality", "LegendaryQuality" }) do
      if Enum.AuctionHouseFilter[name] then filters[#filters + 1] = Enum.AuctionHouseFilter[name] end
    end
  end
  local classes = {}
  if Enum and Enum.ItemClass then
    classes = { { classID = Enum.ItemClass.Weapon }, { classID = Enum.ItemClass.Armor } }
  end
  local query = { searchString = "", sorts = {}, filters = filters, itemClassFilters = classes,
    maxLevel = UnitLevel("player") }
  local ok, err = pcall(AH.SendBrowseQuery, query)
  if not ok then
    scanning = false; data._prev = nil
    ahFrame:UnregisterAllEvents(); ahFrame:SetScript("OnUpdate", nil)
    setStatus("Scan impossible : " .. tostring(err))
  else
    setStatus("Scan en cours…")
  end
end

---------------------------------------------------------------------------
-- Ancienne interface (pages de 50 offres)
---------------------------------------------------------------------------
local function scanLegacy()
  local data = ns:AHData()
  local prev = {}
  for id, p in pairs(data.prices) do prev[id] = p end
  data._prev = prev
  wipe(data.prices); wipe(data.links)
  local page, count, waiting, total = 0, 0, false, nil
  local MAX_PAGES = 80
  local byVariant = {} -- « objet:suffixe » -> offre la moins chère gardée dans data.links
  local function query()
    waiting = true
    -- nom, niveau min, niveau max, page, utilisable seulement, qualité min (2 = verte)
    pcall(QueryAuctionItems, "", nil, UnitLevel("player"), page, true, 2, false, false, nil)
  end
  -- Ancien hôtel des ventes seulement (absent de Forever) : événement inconnu du client moderne, enregistrement protégé
  pcall(ahFrame.RegisterEvent, ahFrame, "AUCTION_ITEM_LIST_UPDATE")
  pcall(ahFrame.RegisterEvent, ahFrame, "AUCTION_HOUSE_CLOSED")
  ahFrame:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_CLOSED" then finish(data, count) return end
    if not waiting then return end
    waiting = false
    local okN, n, all = pcall(GetNumAuctionItems, "list")
    if not okN then n, all = 0, nil end
    total = all or n
    for i = 1, n or 0 do
      local _, _, _, qty, _, _, _, _, _, _, buyout, _, _, _, _, _, _, itemID = pcall(GetAuctionItemInfo, "list", i)
      local link = GetAuctionItemLink and GetAuctionItemLink("list", i)
      if itemID and buyout and buyout > 0 then
        local unit = buyout / math.max(1, qty or 1)
        local suffix = ns.isStr(link) and (tonumber(link:match("item:%d+:%-?%d*:%-?%d*:%-?%d*:%-?%d*:%-?%d*:(%-?%d*)") or "") or 0) or 0
        if suffix ~= 0 then
          -- Suffixe aléatoire : une ligne par variante (la moins chère), jamais rangée sous l'objet de base
          local key = itemID .. ":" .. suffix
          local x = byVariant[key]
          if x then
            if unit < x.p then x.p, x.l = unit, link end
          elseif #data.links < 400 then
            x = { l = link, p = unit }
            data.links[#data.links + 1] = x
            byVariant[key] = x
          end
        else
          local p = data.prices[itemID]
          if not p or unit < p.p then data.prices[itemID] = { p = unit, n = (p and p.n or 0) + (qty or 1) } end
        end
        count = count + 1
      end
    end
    page = page + 1
    setStatus(string.format("Scan en cours… page %d / %d", page, math.ceil((total or 0) / 50)))
    if (page * 50 >= (total or 0)) or page >= MAX_PAGES then finish(data, count) end
  end)
  local wait = 0
  ahFrame:SetScript("OnUpdate", function(_, elapsed)
    wait = wait + elapsed
    if not waiting and wait > 0.3 and (not CanSendAuctionQuery or CanSendAuctionQuery()) then
      wait = 0
      query()
    elseif waiting and wait > 10 then
      finish(data, count)
    end
  end)
  setStatus("Scan en cours…")
end

function ns:ScanAH()
  if scanning then return end
  if not self:IsAHOpen() then
    ns.Print("Ouvre l'hôtel des ventes (parle à un commissaire-priseur), puis relance le scan.")
    return
  end
  scanning = true
  if C_AuctionHouse and C_AuctionHouse.SendBrowseQuery then scanModern()
  elseif QueryAuctionItems then scanLegacy()
  else scanning = false; ns.Print("Ce client n'expose pas l'hôtel des ventes aux addons.") end
end

function ns:IsScanning() return scanning end

---------------------------------------------------------------------------
-- Améliorations en vente
---------------------------------------------------------------------------
function ns:AHUpgrades()
  local data = self:AHData()
  local out = {}
  local prices = data.prices
  if data.guild and next(data.guild) then
    prices = {}
    for id, p in pairs(data.prices) do prices[id] = p end
    local old = time() - 7 * 86400
    for id, e in pairs(data.guild) do
      if (e.t or 0) >= old and (e.t or 0) > (data.t or 0) and ns.isNum(e.p) then
        local own = data.prices[id]
        prices[id] = { p = e.p, n = own and e.p == own.p and own.n or nil, guild = e.by }
      end
    end
  end
  for id, p in pairs(prices) do
    local d = ns.DBItem(id)
    if d and self:CanWear(d) then
      local diff, pct, where = self:UpgradeGain("wfo:" .. id)
      if diff and diff > 0.05 then
        local deal, avg = self:AHDeal(id, p.p)
        out[#out + 1] = { id = id, d = d, price = p.p, count = p.n, gain = diff, pct = pct, where = where, deal = deal, avg = avg, guild = p.guild }
      end
    end
  end
  for _, x in ipairs(data.links) do
    local diff, pct, where = self:UpgradeGain(x.l)
    if diff and diff > 0.05 then
      out[#out + 1] = { id = ns.GetItemID(x.l), link = x.l, price = x.p, count = 1, gain = diff, pct = pct, where = where }
    end
  end
  table.sort(out, function(a, b) return a.gain > b.gain end)
  return out, data.t
end

-- Meilleur achat pour un budget total : un objet par emplacement (deux pour les doigts et les bijoux, une seule
-- arme), en prenant d'abord les plus gros gains qui tiennent dans ce qui reste du budget
local GROUP_OF = {}
for _, g in ipairs(ns.ITEM_GROUPS or {}) do
  for loc in pairs(g.locs) do
    local k = (g.key == "mh" or g.key == "oh") and "weapon" or g.key
    if not GROUP_OF[loc] or k ~= "weapon" then GROUP_OF[loc] = k end
  end
end
function ns:AHBudgetPlan(budget)
  local ups = self:AHUpgrades()
  local room = { finger = 2, trinket = 2 }
  local taken, used, gain, plan = {}, 0, 0, {}
  local seen = {}
  for _, x in ipairs(ups) do
    local loc = x.d and x.d.loc or (x.link and ns.GetEquipLoc(x.link))
    local g = loc and GROUP_OF[loc] or "?"
    if not seen[x.id] and (taken[g] or 0) < (room[g] or 1) and x.price and used + x.price <= budget then
      taken[g] = (taken[g] or 0) + 1
      seen[x.id] = true
      used, gain = used + x.price, gain + x.gain
      plan[#plan + 1] = x
    end
  end
  return plan, used, gain
end

-- Recherche d'un objet dans la fenêtre de l'hôtel des ventes de Blizzard, lancée par ton clic (composants d'un
-- enchantement…) : la liste s'affiche dans la fenêtre du jeu, l'achat reste à toi. Vrai si la recherche est partie.
function ns:SearchAH(id)
  id = tonumber(id)
  if not id then return false end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local okN, name = pcall(GetInfo or function() end, id)
  if not (okN and ns.isStr(name) and name ~= "") then
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    ns.Print("Nom de l'objet pas encore reçu du jeu : clique à nouveau dans un instant.")
    return false
  end
  if not self:IsAHOpen() then
    ns.Print("Ouvre l'hôtel des ventes, puis clique à nouveau sur « " .. name .. " » : il y sera cherché.")
    return false
  end
  -- Fenêtre moderne : onglet « Acheter », nom dans la barre de recherche, recherche lancée
  local f = AuctionHouseFrame
  if f and f:IsShown() and f.SearchBar then
    if f.SetDisplayMode and AuctionHouseFrameDisplayMode and AuctionHouseFrameDisplayMode.Buy then
      pcall(f.SetDisplayMode, f, AuctionHouseFrameDisplayMode.Buy)
    end
    local sb = f.SearchBar
    if sb.SetSearchText then pcall(sb.SetSearchText, sb, name)
    elseif sb.SearchBox and sb.SearchBox.SetText then sb.SearchBox:SetText(name) end
    if sb.StartSearch and pcall(sb.StartSearch, sb) then return true end
  end
  -- Ancienne fenêtre : onglet « Parcourir », nom, recherche
  if AuctionFrame and AuctionFrame:IsShown() and BrowseName and AuctionFrameBrowse_Search then
    if AuctionFrameTab1 and AuctionFrameTab_OnClick then pcall(AuctionFrameTab_OnClick, AuctionFrameTab1) end
    BrowseName:SetText(name)
    if pcall(AuctionFrameBrowse_Search) then return true end
  end
  ns.Print("Recherche impossible dans cette fenêtre de l'hôtel des ventes : cherche « " .. name .. " » à la main.")
  return false
end

-- Prix le plus bas vu à l'hôtel des ventes pour un objet (nil si jamais vu)
function ns:AHPrice(id)
  local data = self.db and self.db.ah and self.db.ah[realmKey()]
  local p = data and data.prices[id]
  local price, t
  if p then price, t = p.p, data.t or 0 end
  -- Composants cherchés un par un (« Prix des composants »), gardés 7 jours
  local r = not price and data and data.reagents and data.reagents[id]
  if r and time() - (r.t or 0) < 7 * 86400 then price, t = r.p, r.t or 0 end
  -- Prix lu par un membre de la guilde (GuildAH.lua), s'il est plus récent
  local g = data and data.guild and data.guild[id]
  if g and ns.isNum(g.p) and time() - (g.t or 0) < 7 * 86400 and (not price or (g.t or 0) > t) then price = g.p end
  if price then return price end
  -- Prix connus d'Auctionator s'il est installé
  if Auctionator and Auctionator.API and Auctionator.API.v1 and Auctionator.API.v1.GetAuctionPriceByItemID then
    local ok, v = pcall(Auctionator.API.v1.GetAuctionPriceByItemID, ADDON, id)
    if ok and type(v) == "number" and v > 0 then return v end
  end
end

---------------------------------------------------------------------------
-- Bouton sur la fenêtre de l'hôtel des ventes
---------------------------------------------------------------------------
function ns:AttachAHButton()
  if ns.PersoLoaded and not ns.PersoLoaded() then return end
  -- Onglet « FORGEVER » dans la fenêtre de l'hôtel des ventes (voir AHTab.lua)
  if self.AttachAHTab then pcall(self.AttachAHTab, self) end
end
