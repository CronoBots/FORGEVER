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
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, "WFOExportFrame")
    local t = f.TitleText or ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontHighlight"))
    if not f.TitleText then t:SetPoint("TOP", 0, -5) end
    f.title = t

    local hint = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
    hint:SetPoint("TOPLEFT", 16, -32)
    hint:SetWidth(420); hint:SetJustifyH("LEFT")
    f.hint = hint

    local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", 16, -56)
    sf:SetPoint("BOTTOMRIGHT", -34, 16)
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

-- Marchand ouvert : coût de chaque objet équipable (or, et monnaies : honneur, marques, sceaux…) et grade JcJ requis
-- (ligne « rang » de la bulle d'aide, rouge si pas encore atteint). Client français seulement (textes de la bulle).
-- Lu par l'addon (prix des marchands, Crafting.lua) ; la clé de sauvegarde garde son ancien nom « syncVendor ».
function ns:ScanMerchant()
  if not (GetLocale and GetLocale() == "frFR") or not GetMerchantNumItems then return end
  local db = self.db or WFO_DB
  if not db then return end
  db.syncVendor = db.syncVendor or {}
  local n = 0
  for i = 1, GetMerchantNumItems() or 0 do
    local link = GetMerchantItemLink and GetMerchantItemLink(i)
    local id = ns.isStr(link) and tonumber(link:match("item:(%d+)"))
    local equip = id and select(9, (C_Item and C_Item.GetItemInfo or GetItemInfo)(id))
    if id and ns.isStr(equip) and equip ~= "" then
      -- Forever : C_MerchantFrame.GetItemInfo (documentée, table) ; l'ancienne fonction globale en secours
      local price
      if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local okI, info = pcall(C_MerchantFrame.GetItemInfo, i)
        price = okI and type(info) == "table" and info.price or nil
      elseif GetMerchantItemInfo then
        local okI, _, _, p = pcall(GetMerchantItemInfo, i)
        price = okI and p or nil
      end
      local costs = {}
      for j = 1, (GetMerchantItemCostInfo and GetMerchantItemCostInfo(i)) or 0 do
        local _, value, clink, cname = GetMerchantItemCostItem(i, j)
        local name = cname or (ns.isStr(clink) and clink:match("%[(.-)%]")) or "?"
        costs[#costs + 1] = tostring(value or 0) .. ":" .. tostring(name):gsub("[%^~:/\"\\]", "")
      end
      local rank = ""
      if C_TooltipInfo and C_TooltipInfo.GetMerchantItem then
        local ok, info = pcall(C_TooltipInfo.GetMerchantItem, i)
        for _, l in ipairs(ok and info and info.lines or {}) do
          local t = l.leftText
          if ns.isStr(t) and t:lower():find("rang") and not t:find("^%+") then rank = t:gsub("[%^~\"\\]", ""); break end
        end
      end
      db.syncVendor[id] = tostring(tonumber(price) or 0) .. "~" .. table.concat(costs, "/") .. "~" .. rank
      n = n + 1
    end
  end
  return n
end
