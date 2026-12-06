local ADDON, ns = ...

-- Sacs et banque : inventaire de tous tes personnages (sacs, banque, or), quantités dans les infobulles,
-- tri des sacs et de la banque, place libre.

local function charKey() return ns.charKey or ((UnitName("player") or "?") .. "-" .. (GetRealmName and GetRealmName() or "?")) end

local function bagList(bank)
  local list = {}
  if bank then
    list[1] = BANK_CONTAINER or -1
    local first = (NUM_BAG_SLOTS or 4) + 1
    for b = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do list[#list + 1] = b end
  else
    for b = 0, (NUM_BAG_SLOTS or 4) do list[#list + 1] = b end
  end
  return list
end

-- Lecture d'un ensemble de sacs : { [id] = quantité }, place libre, place totale
local function readBags(bank)
  local items, free, total = {}, 0, 0
  if not C_Container then return items, free, total end
  for _, bag in ipairs(bagList(bank)) do
    local n = C_Container.GetContainerNumSlots(bag) or 0
    total = total + n
    for s = 1, n do
      local info = C_Container.GetContainerItemInfo(bag, s)
      local id = info and (info.itemID or (ns.isStr(info.hyperlink) and tonumber(info.hyperlink:match("item:(%d+)"))))
      if id then
        items[id] = (items[id] or 0) + (info.stackCount or 1)
      else
        free = free + 1
      end
    end
  end
  return items, free, total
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
  r.bags, r.free, r.size = readBags(false)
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
  local r = self:MyInventory()
  r.bank, r.bankFree, r.bankSize = readBags(true)
  r.bankT = time()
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
    if tooltip.AddDoubleLine then tooltip:AddDoubleLine(l, r, 1, 1, 1, 1, 1, 1) else tooltip:AddLine(l .. "  " .. r) end
  end
end

-- Tri : fonctions du jeu quand elles existent
function ns:SortBags()
  if InCombatLockdown and InCombatLockdown() then ns.Print("Pas pendant un combat."); return end
  local fn = (C_Container and C_Container.SortBags) or SortBags
  if fn then pcall(fn); ns.Print("Sacs triés.") else ns.Print("Le tri des sacs n'existe pas dans ce client.") end
end

function ns:SortBank()
  local fn = (C_Container and C_Container.SortBankBags) or SortBankBags
  if not (BankFrame and BankFrame:IsShown()) then ns.Print("Ouvre ta banque pour la trier."); return end
  if fn then pcall(fn); ns.Print("Banque triée.") else ns.Print("Le tri de la banque n'existe pas dans ce client.") end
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
    "PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED" }) do pcall(f.RegisterEvent, f, ev) end
  f:SetScript("OnEvent", function(_, event)
    if event == "BANKFRAME_OPENED" then bankOpen = true
    elseif event == "BANKFRAME_CLOSED" then bankOpen = false end
    if bankOpen and (event == "BANKFRAME_OPENED" or event:find("^PLAYERBANK") or event == "BAG_UPDATE_DELAYED") then
      C_Timer.After(0.3, function() if bankOpen then pcall(ns.ScanBankInventory, ns) end end)
    end
    later()
  end)
  C_Timer.After(3, function() pcall(ns.ScanInventory, ns) end)
end
