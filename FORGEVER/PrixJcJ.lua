local ADDON, ns = ...

-- Prix JcJ des pièces d'équipement (honneur, marques, sceaux), lus chez le vendeur JcJ quand tu l'ouvres, puis montrés
-- dans l'infobulle avec sa source (score dans les infobulles, ou « D'où vient l'objet »). Gardés pour tous tes personnages.
local function costs()
  ns.db.pvpCosts = type(ns.db.pvpCosts) == "table" and ns.db.pvpCosts or {}
  return ns.db.pvpCosts
end
local function read()
  if not (ns.db and GetMerchantNumItems and GetMerchantItemCostInfo and GetMerchantItemCostItem and GetMerchantItemLink) then return end
  local t
  for i = 1, GetMerchantNumItems() or 0 do
    local link = GetMerchantItemLink(i)
    local id = ns.isStr(link) and tonumber(link:match("item:(%d+)") or "")
    local d = id and ns.DBItem and ns.DBItem(id)
    local n = id and (GetMerchantItemCostInfo(i) or 0) or 0
    if d and (d.src or ""):sub(1, 1) == "p" and ns.isNum(n) and n > 0 then
      local parts = {}
      for j = 1, n do
        local ok, _, value, clink, cname = pcall(GetMerchantItemCostItem, i, j)
        if ok and ns.isNum(value) and value > 0 then
          local name = ns.isStr(cname) and cname or (ns.isStr(clink) and clink:match("%[(.-)%]")) or nil
          if name then parts[#parts + 1] = value .. " " .. name end
        end
      end
      if #parts > 0 then t = t or costs(); t[id] = table.concat(parts, " + ") end
    end
  end
end
local f = CreateFrame("Frame")
for _, e in ipairs({ "MERCHANT_SHOW", "MERCHANT_UPDATE" }) do pcall(f.RegisterEvent, f, e) end
f:SetScript("OnEvent", function() pcall(read) end)

table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head)
  if not (ns.db and type(ns.db.pvpCosts) == "table") or not (ns:ConfortOn("bossDrops") or ns:Opt("tooltip") ~= false) then return end
  local c = id and ns.db.pvpCosts[id]
  if not c then return end
  head()
  tip:AddDoubleLine(ns.Tr("Prix JcJ"), c, 1, 0.82, 0, 1, 1, 1)
end)
