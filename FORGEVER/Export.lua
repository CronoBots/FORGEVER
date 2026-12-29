local ADDON, ns = ...

-- Fenêtre de texte à copier (poids au format Pawn, liens vers les bases de données…)
-- Liens vers les bases de données (le jeu ne peut pas ouvrir de navigateur : on les donne à copier)
local exportFrame
function ns:ShowItemLinks(id)
  id = tonumber(id)
  if not id then return end
  self:ShowText("Liens de l'objet " .. id, "Ctrl+C pour copier, puis colle dans ton navigateur",
    "https://www.wowhead.com/forever/fr/item=" .. id .. "\nhttps://worldofwarcraft.judgehype.com/objet/" .. id .. "/")
end

function ns:ShowText(title, hintText, str)
  if not exportFrame then
    local f = CreateFrame("Frame", "WFOExportFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(460, 220)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, "WFOExportFrame")
    local t = ns.TrFS(f.TitleText or f:CreateFontString(nil, "OVERLAY", "GameFontHighlight"))
    if not f.TitleText then t:SetPoint("TOP", 0, -5) end
    f.title = t
    if ns.Theme and ns.Theme.window then ns.Theme.window(f, t) end -- (style Battle.net)

    local hint = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
    hint:SetPoint("TOPLEFT", 16, -32)
    hint:SetWidth(420); hint:SetJustifyH("LEFT")
    f.hint = hint

    local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 16, -56)
    sf:SetPoint("BOTTOMRIGHT", -34, 16)
    if ns.Theme and ns.Theme.scroll then
      ns.Theme.scroll(sf)
      local well = CreateFrame("Frame", nil, f); well:SetPoint("TOPLEFT", sf, -8, 8); well:SetPoint("BOTTOMRIGHT", sf, 24, -8)
      ns.Theme.panel(well, ns._Tones().well)
      sf:SetFrameLevel((well:GetFrameLevel() or 1) + 2)
    end
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetMultiLine(true)
    eb:SetFontObject(ChatFontNormal)
    eb:SetWidth(400)
    eb:SetAutoFocus(false)
    eb:SetScript("OnEscapePressed", function() f:Hide() end)
    sf:SetScrollChild(eb)
    f.eb = eb
    exportFrame = f
  end
  exportFrame.title:SetText(title)
  exportFrame.hint:SetText(hintText)
  exportFrame:Show()
  exportFrame.eb:SetText(str)
  exportFrame.eb:SetFocus()
  exportFrame.eb:HighlightText()
end

-- Marchand ouvert : prix à l'unité de chaque objet vendu contre de l'or seulement (lu par VendorPrice, Crafting.lua).
-- La clé de sauvegarde garde son ancien nom « syncVendor », et la valeur son format « prix~~ ».
function ns:ScanMerchant()
  local db = self.db or WFO_DB
  if not (db and GetMerchantNumItems) then return end
  db.syncVendor = db.syncVendor or {}
  -- Stock des marchands : true = en quantité limitée chez celui-ci ; "u" = un marchand en a sans limite (il l'emporte)
  db.vendorLimited = type(db.vendorLimited) == "table" and db.vendorLimited or {}
  local n = 0
  for i = 1, GetMerchantNumItems() or 0 do
    local link = GetMerchantItemLink and GetMerchantItemLink(i)
    local id = ns.isStr(link) and tonumber(link:match("item:(%d+)"))
    if id then
      -- Forever : C_MerchantFrame.GetItemInfo (documentée, table) ; l'ancienne fonction globale en secours
      local price, lot, avail
      if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local okI, info = pcall(C_MerchantFrame.GetItemInfo, i)
        if okI and type(info) == "table" then price, lot, avail = info.price, info.stackCount, info.numAvailable end
      elseif GetMerchantItemInfo then
        local okI, _, _, p, q, a = pcall(GetMerchantItemInfo, i)
        if okI then price, lot, avail = p, q, a end
      end
      avail = tonumber(avail)
      if avail and avail < 0 then db.vendorLimited[id] = "u"
      elseif avail and db.vendorLimited[id] ~= "u" then db.vendorLimited[id] = true end
      -- Le prix affiché est celui du lot (5 fioles, 200 flèches…). Objet payé aussi en monnaies (honneur, marques…) :
      -- pas noté, et un prix en or déjà connu ailleurs reste
      price, lot = tonumber(price) or 0, math.max(1, tonumber(lot) or 1)
      local costs = GetMerchantItemCostInfo and GetMerchantItemCostInfo(i) or 0
      if price > 0 and costs == 0 then
        db.syncVendor[id] = math.max(1, math.floor(price / lot + 0.5)) .. "~~"
        n = n + 1
      end
    end
  end
  return n
end
