local ADDON, ns = ...

-- Hôtel des ventes : scan des objets équipables en vente, puis améliorations triées par gain et par prix.
-- Le scan ne part que sur ton clic, jamais à l'ouverture de l'hôtel des ventes.

local scanning = false
local ahFrame = CreateFrame("Frame")

local function realmKey()
  local fg = UnitFactionGroup and UnitFactionGroup("player") or "?"
  return (GetRealmName() or "?") .. "-" .. fg
end

-- Scan interrompu (rechargement, déconnexion, demande refusée) : les prix d'avant sont rendus, les nouveaux gardés
local function restorePrev(d)
  if not d._prev then return end
  for id, p in pairs(d._prev) do if d.prices[id] == nil then d.prices[id] = p end end
  d._prev = nil
end

function ns:AHData()
  self.db.ah = self.db.ah or {}
  local k = realmKey()
  local d = self.db.ah[k]
  if not d then d = { t = 0, prices = {} }; self.db.ah[k] = d end
  if not scanning then restorePrev(d) end
  return d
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

-- Le jeu limite le rythme des demandes à l'hôtel des ventes : faux s'il retarderait ou perdrait la prochaine
-- (vrai quand il ne sait pas le dire)
function ns.AHReady()
  local ready = C_AuctionHouse and C_AuctionHouse.IsThrottledMessageSystemReady
  if not ready then return true end
  local ok, v = pcall(ready)
  return not (ok and v == false)
end

-- « progress » : le scan avance, seul le texte suit ; la page (comparaisons, tris) est refaite toutes les 5 s au plus
local PAGE_EVERY, lastPage = 5, 0
local function setStatus(text, progress)
  ns.ahStatus = text
  local now = GetTime()
  if progress and now - lastPage < PAGE_EVERY then
    local h = WFOHubFrame
    -- (vue « Vendre » : son sous-titre dit autre chose, il attend la page)
    if h and h:IsShown() and h.page == "ah" and not h.ahVendor and h.pageSub then h.pageSub:SetText(text) end
    return
  end
  lastPage = now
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
  if count == 0 and prev and next(prev) then
    -- Aucune offre lue (hôtel des ventes refermé avant la réponse, serveur muet) : les prix d'avant, à leur date
    restorePrev(data)
  else
    if prev and prevN > 0 and count < prevN * 0.5 and time() - prevT < 86400 then
      restorePrev(data)
      count = prevN
    else
      data.n, data.fullT = count, time()
    end
    data._prev = nil
    data.t = time()
    pcall(recordHistory, data)
  end
  ahFrame:UnregisterAllEvents()
  ahFrame:SetScript("OnUpdate", nil)
  ns.ahStatus = string.format("Scan terminé : %d offres lues", count)
  ns:InvalidateCaches("bags")
  -- Prix lus envoyés à la guilde (GuildAH.lua)
  if count > 0 and ns.ShareAHPrices then pcall(ns.ShareAHPrices, ns) end
  local ups = ns:AHUpgrades()
  -- La fenêtre de l'addon n'est jamais ouverte d'office : mise à jour seulement si elle est déjà ouverte sur l'HV.
  ns.Print(string.format("Hôtel des ventes : %d offres lues, %d amélioration(s) en vente.", count, #ups))
  for i = 1, math.min(5, #ups) do
    local x = ups[i]
    ns.Print(string.format("  %s  |cff00ff00+%.1f (+%.0f %%)|r  %s", ns:ItemLinkOrName(x.id), x.gain, x.pct, ns.MoneyText(x.price)))
  end
  if ns.RefreshHub then ns:RefreshHub("ah") end
end

---------------------------------------------------------------------------
-- Scan (une demande, puis les lots suivants jusqu'au dernier)
---------------------------------------------------------------------------
local function scan()
  local AH = C_AuctionHouse
  local data = ns:AHData()
  local prev = {}
  for id, p in pairs(data.prices) do prev[id] = p end
  data._prev = prev
  wipe(data.prices)
  local count = 0
  local function add(results)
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
  local function collect()
    local ok, results = pcall(AH.GetBrowseResults)
    if not ok or type(results) ~= "table" then return end
    count = 0; wipe(data.prices)
    add(results)
  end
  ahFrame:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
  ahFrame:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
  ahFrame:RegisterEvent("AUCTION_HOUSE_CLOSED")
  local idle, more = 0, false
  -- Lot suivant : demandé tout de suite, ou dès que le jeu l'accepte (voir ns.AHReady)
  local function askMore()
    more = not ns.AHReady()
    if not more then idle = 0; pcall(AH.RequestMoreBrowseResults) end
  end
  ahFrame:SetScript("OnEvent", function(_, event, added)
    if event == "AUCTION_HOUSE_CLOSED" then finish(data, count) return end
    -- Lot suivant : ses seules lignes ; nouvelle recherche (ou lot reçu sans sa liste) : tout est relu
    if event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" and type(added) == "table" then add(added) else collect() end
    idle = 0
    if AH.HasFullBrowseResults and not AH.HasFullBrowseResults() and AH.RequestMoreBrowseResults then
      setStatus(string.format("Scan en cours… %d offres", count), true)
      askMore()
    else
      finish(data, count)
    end
  end)
  -- Sécurité : fin du scan si le serveur ne répond plus
  ahFrame:SetScript("OnUpdate", function(_, elapsed)
    idle = idle + elapsed
    if idle > 15 then finish(data, count) return end
    if more then askMore() end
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
    scanning = false; restorePrev(data)
    ahFrame:UnregisterAllEvents(); ahFrame:SetScript("OnUpdate", nil)
    setStatus("Scan impossible : " .. tostring(err))
  else
    setStatus("Scan en cours…")
  end
end

function ns:ScanAH()
  if scanning then return end
  -- Recherche des composants en cours : deux séries de demandes à la fois, le jeu en perdrait
  if self.IsReagentScanning and self:IsReagentScanning() then ns.Print("Attends la fin du scan en cours.") return end
  if not self:IsAHOpen() then
    ns.Print("Ouvre l'hôtel des ventes (parle à un commissaire-priseur), puis relance le scan.")
    return
  end
  if not (C_AuctionHouse and C_AuctionHouse.SendBrowseQuery) then
    ns.Print("Ce client n'expose pas l'hôtel des ventes aux addons.")
    return
  end
  scanning = true
  scan()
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
  table.sort(out, function(a, b) return a.gain > b.gain end)
  return out, data.t
end

-- Meilleur achat pour un budget total : un objet par emplacement (deux pour les doigts et les bijoux, une seule
-- arme), en prenant d'abord les plus gros gains qui tiennent dans ce qui reste du budget
-- (« ups » : liste de ns:AHUpgrades déjà calculée par l'appelant, triée par gain)
local GROUP_OF = {}
for _, g in ipairs(ns.ITEM_GROUPS or {}) do
  for loc in pairs(g.locs) do
    local k = (g.key == "mh" or g.key == "oh") and "weapon" or g.key
    if not GROUP_OF[loc] or k ~= "weapon" then GROUP_OF[loc] = k end
  end
end
function ns:AHBudgetPlan(budget, ups)
  ups = ups or self:AHUpgrades()
  local room = { finger = 2, trinket = 2 }
  local taken, used, gain, plan = {}, 0, 0, {}
  local seen = {}
  for _, x in ipairs(ups) do
    local g = x.d and GROUP_OF[x.d.loc or ""] or "?"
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

-- Prix d'un autre addon de l'hôtel des ventes (Auctionator, TradeSkillMaster), gardés 5 minutes : TSM recalcule
-- tout à chaque demande
local other = { t = 0, auctionator = {}, tsm = {} }
local READ = {
  auctionator = function(id)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    return api and api.GetAuctionPriceByItemID and api.GetAuctionPriceByItemID(ADDON, id)
  end,
  tsm = function(id)
    local api = rawget(_G, "TSM_API")
    if not (api and api.GetCustomPriceValue) then return nil end
    return api.GetCustomPriceValue("DBMinBuyout", "i:" .. id) or api.GetCustomPriceValue("DBMarket", "i:" .. id)
  end,
}
function ns.AHSourceLoaded(which)
  if which == "tsm" then return rawget(_G, "TSM_API") ~= nil end
  if Auctionator and Auctionator.API then return true end
  return false
end
local function otherPrice(which, id)
  if not ns.AHSourceLoaded(which) then return nil end
  local now = GetTime and GetTime() or 0
  if now - other.t > 300 or now < other.t then other.t, other.auctionator, other.tsm = now, {}, {} end
  local v = other[which][id]
  if v == nil then
    local ok, p = pcall(READ[which], id)
    v = ok and ns.isNum(p) and p > 0 and p or false
    other[which][id] = v
  end
  return v or nil
end

-- Prix le plus bas connu à l'hôtel des ventes pour un objet (nil si jamais vu). Source réglable dans Confort :
-- automatique = les tiens et ceux de la guilde, sinon Auctionator, sinon TSM.
function ns:AHPrice(id)
  local source = ns.Confort and ns:Confort("ahSource") or "auto"
  if source == "auctionator" or source == "tsm" then
    local v = otherPrice(source, id)
    if v then return v end
  end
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
  if price or source ~= "auto" then return price end
  return otherPrice("auctionator", id) or otherPrice("tsm", id)
end

---------------------------------------------------------------------------
-- Bouton sur la fenêtre de l'hôtel des ventes
---------------------------------------------------------------------------
function ns:AttachAHButton()
  if ns.PersoLoaded and not ns.PersoLoaded() then return end
  -- Onglet « FORGEVER » dans la fenêtre de l'hôtel des ventes (voir AHTab.lua)
  if self.AttachAHTab then pcall(self.AttachAHTab, self) end
end
