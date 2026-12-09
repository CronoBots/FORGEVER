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

-- Lecture des sacs : { [id] = quantité }, place libre, place totale
local function readBags()
  local items, free, total = {}, 0, 0
  if not C_Container then return items, free, total end
  for _, bag in ipairs(bagList()) do
    local n = C_Container.GetContainerNumSlots(bag) or 0
    total = total + n
    for s = 1, n do
      local id, cnt = slotInfo(bag, s)
      if id then items[id] = (items[id] or 0) + cnt else free = free + 1 end
    end
  end
  return items, free, total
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
  r.bags, r.free, r.size = readBags()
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

-- Dépôts et retraits : différence avec la lecture précédente (la banque ne change que quand elle est ouverte, et
-- elle est relue à chaque changement). Les 500 derniers sont gardés.
local LOG_MAX = 500
local function noteChanges(r, old, new)
  local now, log = time(), r.bankLog or {}
  local ids = {}
  for id in pairs(old) do ids[#ids + 1] = id end
  for id in pairs(new) do if old[id] == nil then ids[#ids + 1] = id end end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local d = (new[id] or 0) - (old[id] or 0)
    if d ~= 0 then log[#log + 1] = { t = now, kind = d > 0 and "deposit" or "withdraw", item = id, qty = math.abs(d) } end
  end
  while #log > LOG_MAX do table.remove(log, 1) end
  r.bankLog = log
end

function ns:ScanBankInventory()
  if not self.db then return end
  local items, free, size, layout = readBank()
  -- Banque pas encore lisible (onglets pas encore connus) : la copie gardée ne change pas
  if size == 0 then return end
  local r = self:MyInventory()
  -- Journal à partir de la 2e lecture case par case (l'ancienne lecture comptait aussi le trousseau de clés) ; une
  -- lecture toute vide juste après une banque pleine est un contenu pas encore arrivé : pas noté
  if r.bankLayout and (next(items) ~= nil or next(r.bank or {}) == nil) then noteChanges(r, r.bank or {}, items) end
  r.bank, r.bankFree, r.bankSize, r.bankLayout = items, free, size, layout
  r.bankT = time()
  -- (page « Sacs et banque » ouverte : à jour)
  if ns.RefreshHubSoon then ns:RefreshHubSoon("bags") end
end

-- Où est cet objet ? { { who, bags, bank, worn }, ... } (personnages du même royaume et de la même faction)
function ns:ItemCounts(id)
  local out = {}
  if not (self.db and id) then return out end
  local myFaction = UnitFactionGroup and UnitFactionGroup("player")
  for who, r in pairs(self:Inventories()) do
    if not r.faction or not myFaction or r.faction == myFaction then
      local b, k, w = (r.bags or {})[id] or 0, (r.bank or {})[id] or 0, (r.worn or {})[id] or 0
      if b + k + w > 0 then out[#out + 1] = { who = who, bags = b, bank = k, worn = w, class = r.class } end
    end
  end
  table.sort(out, function(a, b) return (a.bags + a.bank + a.worn) > (b.bags + b.bank + b.worn) end)
  return out
end

-- Infobulle : quantité sur chaque personnage (+ banque de guilde)
function ns:AddCountLines(tooltip, id, head)
  if not (self.db and self:Opt("itemCounts") and id) then return end
  -- Syndicator / Baganator affichent déjà le détail par personnage : on ne garde que la banque de guilde
  local other = C_AddOns and C_AddOns.IsAddOnLoaded and (C_AddOns.IsAddOnLoaded("Syndicator") or C_AddOns.IsAddOnLoaded("Altoholic"))
  local counts = other and {} or self:ItemCounts(id)
  local gb = self.GuildBankCount and self:GuildBankCount(id) or 0
  if #counts == 0 and gb == 0 then return end
  local parts, total = {}, gb
  for _, c in ipairs(counts) do
    local n = c.bags + c.bank + c.worn
    total = total + n
    local cc = c.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
    local name = ns.ShortName and ns.ShortName(c.who) or c.who
    if cc then name = string.format("|cff%02x%02x%02x%s|r", cc.r * 255, cc.g * 255, cc.b * 255, name) end
    local where = {}
    if c.bags > 0 then where[#where + 1] = c.bags .. " sacs" end
    if c.bank > 0 then where[#where + 1] = c.bank .. " banque" end
    if c.worn > 0 then where[#where + 1] = "porté" end
    parts[#parts + 1] = name .. " |cff9d9d9d" .. table.concat(where, ", ") .. "|r"
  end
  if gb > 0 then parts[#parts + 1] = "|cff40c0ffBanque de guilde|r |cff9d9d9d" .. gb .. "|r" end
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
    for _, t in ipairs({ r.bags or {}, r.bank or {} }) do
      for id in pairs(t) do
        if not seen[id] then
          seen[id] = true
          local ok, name = pcall(GetInfo, id)
          name = (ok and ns.isStr(name) and name) or (ns.ITEMS_NAME and ns.ITEMS_NAME[id]) or ""
          if q == "" or ns.Fold(name):find(q, 1, true) then res[#res + 1] = { id = id, name = name } end
        end
      end
    end
  end
  table.sort(res, function(a, b) return a.name < b.name end)
  return res
end

function ns:InitBags()
  local f = CreateFrame("Frame")
  local pending = false
  local function later()
    if pending then return end
    pending = true
    C_Timer.After(1, function() pending = false; pcall(ns.ScanInventory, ns) end)
  end
  -- La banque n'est lisible qu'ouverte : on ne la relit pas après sa fermeture (elle paraîtrait vide)
  local bankOpen = false
  for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_MONEY", "PLAYER_EQUIPMENT_CHANGED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
    "PLAYERBANKSLOTS_CHANGED", "BANK_TABS_CHANGED" }) do pcall(f.RegisterEvent, f, ev) end
  f:SetScript("OnEvent", function(_, event)
    if event == "BANKFRAME_OPENED" then bankOpen = true
    elseif event == "BANKFRAME_CLOSED" then bankOpen = false end
    if bankOpen and (event == "BANKFRAME_OPENED" or event:find("^PLAYERBANK") or event == "BANK_TABS_CHANGED" or event == "BAG_UPDATE_DELAYED") then
      -- (une seconde lecture : les onglets arrivent parfois un instant après l'ouverture)
      C_Timer.After(0.3, function() if bankOpen then pcall(ns.ScanBankInventory, ns) end end)
      if event == "BANKFRAME_OPENED" then C_Timer.After(1.5, function() if bankOpen then pcall(ns.ScanBankInventory, ns) end end) end
    end
    later()
  end)
  C_Timer.After(3, function() pcall(ns.ScanInventory, ns) end)
end
