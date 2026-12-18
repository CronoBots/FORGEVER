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
  return id, id and (info.stackCount or 1) or 0
end

-- Lecture des sacs : { [id] = quantité }, place libre, place totale, et le rangement case par case, sac par sac
-- (comme la banque : pour voir les sacs de tes autres personnages, 12/12/2026)
local function readBags()
  local items, free, total, layout = {}, 0, 0, {}
  if not C_Container then return items, free, total, layout end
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
      local id, cnt = slotInfo(bag, s)
      if id then items[id] = (items[id] or 0) + cnt; L.slots[s] = id .. ":" .. cnt else free = free + 1 end
    end
  end
  return items, free, total, layout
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
  local items, free, total, layout = {}, 0, 0, {}
  if not C_Container then return items, free, total, layout end
  for i, t in ipairs(bankTabs()) do
    local n = C_Container.GetContainerNumSlots(t.bag) or 0
    if n > 0 then
      local name = ns.isStr(t.name) and t.name ~= "" and t.name or (i == 1 and "Banque" or ("Sac de banque " .. (i - 1)))
      local L = { name = name, icon = (ns.isNum(t.icon) and t.icon > 0 or ns.isStr(t.icon)) and t.icon or nil, size = n, slots = {} }
      for s = 1, n do
        local id, cnt = slotInfo(t.bag, s)
        if id then
          items[id] = (items[id] or 0) + cnt
          L.slots[s] = id .. ":" .. cnt
        else free = free + 1 end
      end
      total = total + n
      layout[#layout + 1] = L
    end
  end
  return items, free, total, layout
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
  r.bags, r.free, r.size, r.bagLayout = readBags()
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
  local items, free, size, layout = readBank()
  -- Banque pas encore lisible (onglets pas encore connus) : la copie gardée ne change pas
  if size == 0 then return end
  local r = self:MyInventory()
  r.bank, r.bankFree, r.bankSize, r.bankLayout = items, free, size, layout
  r.bankT = time()
  -- (page « Sacs et banque » ouverte : à jour)
  if ns.RefreshHubSoon then ns:RefreshHubSoon("bags") end
end

-- Tes ventes en cours à l'hôtel des ventes (pour les infobulles) : la liste du jeu, relue à chaque fois qu'il la donne ;
-- une vente compte jusqu'à sa fin prévue, ou jusqu'à ce que le jeu l'annonce vendue, expirée ou retirée
local BAND = { [0] = 1800, [1] = 7200, [2] = 43200, [3] = 172800 } -- (durée restante approximative : 30 min, 2 h, 12 h, 48 h)
function ns:NoteOwnedAuctions()
  local AH = C_AuctionHouse
  if not (self.db and AH and AH.GetNumOwnedAuctions) then return end
  local now, out = time(), {}
  local sold = Enum and Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1
  for i = 1, AH.GetNumOwnedAuctions() or 0 do
    local ok, a = pcall(AH.GetOwnedAuctionInfo, i)
    if ok and type(a) == "table" and a.itemKey and a.itemKey.itemID and a.status ~= sold then
      local left = ns.isNum(a.timeLeftSeconds) and a.timeLeftSeconds or BAND[a.timeLeft] or BAND[3]
      out[#out + 1] = { a.itemKey.itemID, a.quantity or 1, now + left, a.auctionID }
    end
  end
  local r = self:MyInventory()
  r.ah, r.ahT = out, now
end
-- Le jeu annonce une vente finie (vendue, expirée, retirée), où que tu sois
local GONE = { [1] = true, [4] = true, [5] = true }
function ns:AuctionGone(notification, auctionID)
  if not (self.db and GONE[notification] and auctionID) then return end
  local r = self:MyInventory()
  for i = #(r.ah or {}), 1, -1 do if r.ah[i][4] == auctionID then table.remove(r.ah, i) end end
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
    if c.bags > 0 then where[#where + 1] = c.bags .. " sacs" end
    if c.bank > 0 then where[#where + 1] = c.bank .. " banque" end
    if c.worn > 0 then where[#where + 1] = "porté" end
    if (c.ah or 0) > 0 then where[#where + 1] = c.ah .. " HV" end
    if (c.mail or 0) > 0 then where[#where + 1] = c.mail .. " courrier" end
    parts[#parts + 1] = name .. " |cff9d9d9d" .. table.concat(where, ", ") .. "|r"
  end
  if gb > 0 then parts[#parts + 1] = "|cff40c0ffBanque de guilde|r |cff9d9d9d" .. gb .. "|r" end
  if held and #parts == 1 and total == held and counts[1] and counts[1].who == charKey() then return end
  if head then head() end
  -- Une ligne par groupe de deux, pour rester compact
  for i = 1, #parts, 2 do
    local l, r = i == 1 and ("Possédé (" .. total .. ")") or " ", parts[i] .. (parts[i + 1] and ("  ·  " .. parts[i + 1]) or "")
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
          name = (ok and ns.isStr(name) and name) or (ns.ITEMS_NAME and ns.ITEMS_NAME[id]) or ""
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
  local curPending = false
  mail:SetScript("OnEvent", function(_, event)
    -- (boutons « Déposer », « Joindre », « Vendre » de la page « Sacs et banque »)
    if PLACES[event] then if ns.RefreshHubSoon then ns:RefreshHubSoon("bags") end return end
    if event == "MAIL_INBOX_UPDATE" then pcall(ns.ScanMail, ns)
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
    "AUCTION_CANCELED", "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION" }) do
    pcall(ah.RegisterEvent, ah, ev)
  end
  local function ask() if ahOpen and ns.AHAskOwned then pcall(ns.AHAskOwned, ns) end end
  ah:SetScript("OnEvent", function(_, event, a1, a2, a3)
    if event == "AUCTION_HOUSE_SHOW" then ahOpen = true
    elseif event == "AUCTION_HOUSE_CLOSED" then ahOpen = false; ahWait = ahWait + 1
    elseif event == "OWNED_AUCTIONS_UPDATED" then pcall(ns.NoteOwnedAuctions, ns)
    elseif event == "AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION" then pcall(ns.AuctionGone, ns, a1, a3)
    else
      ahWait = ahWait + 1
      local mine = ahWait
      C_Timer.After(5, function() if mine == ahWait then ask() end end)
    end
  end)
end
