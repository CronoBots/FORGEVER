local ADDON, ns = ...

-- Fenêtre principale : navigation à gauche, pages à droite, listes d'objets avec icône, infobulle et actions.
-- Clic gauche : détail · Maj + clic : lien dans le chat · clic droit : liste de souhaits.

local W, H, NAV_W, ROW_H = 860, 580, 176, 38
local hub
local PAGES = {
  { "home", "Accueil", "Interface\\Icons\\INV_Misc_Book_09" },
  { "gear", "Équipement", "Interface\\Icons\\INV_Chest_Plate06" },
  { "upgrades", "Améliorations", "Interface\\Icons\\Spell_ChargePositive" },
  { "lookup", "Recherche", "Interface\\Icons\\INV_Misc_Spyglass_02" },
  { "ah", "Hôtel des ventes", "Interface\\Icons\\INV_Misc_Coin_02" },
  { "wish", "Liste de souhaits", "Interface\\Icons\\INV_Misc_Note_01" },
  { "progress", "Progression", "Interface\\Icons\\INV_Misc_PocketWatch_01" },
  { "guild", "Guilde", "Interface\\Icons\\INV_Shirt_GuildTabard_01" },
  { "chars", "Personnages", "Interface\\Icons\\Achievement_Character_Orc_Male" },
  { "settings", "Réglages", "Interface\\Icons\\INV_Misc_Gear_01" },
}
local CATEGORIES = {
  { "all", "Tout" }, { "bags", "Sacs" }, { "dungeon", "Donjons" }, { "raid", "Raids" }, { "quest", "Quêtes" },
  { "rep", "Réputation" }, { "craft", "Métiers" }, { "vendor", "Vendeurs" }, { "pvp", "JcJ" }, { "ah", "HV" },
}
local QCOLOR = { [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 }, [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 } }

---------------------------------------------------------------------------
-- Thèmes
---------------------------------------------------------------------------
local SKINS = {
  dark = { bg = { 0.05, 0.06, 0.08, 0.97 }, panel = { 0.09, 0.1, 0.13, 1 }, row = { 0.12, 0.13, 0.17, 1 },
    border = { 0.22, 0.24, 0.3, 1 }, text = { 0.9, 0.9, 0.92 }, muted = { 0.6, 0.63, 0.7 } },
  night = { bg = { 0.07, 0.086, 0.14, 0.97 }, panel = { 0.1, 0.12, 0.19, 1 }, row = { 0.13, 0.16, 0.24, 1 },
    border = { 0.24, 0.3, 0.45, 1 }, text = { 0.9, 0.92, 0.98 }, muted = { 0.6, 0.66, 0.8 } },
  emerald = { bg = { 0.04, 0.08, 0.06, 0.97 }, panel = { 0.07, 0.12, 0.09, 1 }, row = { 0.09, 0.16, 0.12, 1 },
    border = { 0.2, 0.38, 0.28, 1 }, text = { 0.9, 0.97, 0.92 }, muted = { 0.6, 0.75, 0.66 } },
  gold = { bg = { 0.07, 0.05, 0.03, 0.97 }, panel = { 0.12, 0.09, 0.05, 1 }, row = { 0.16, 0.12, 0.07, 1 },
    border = { 0.55, 0.43, 0.18, 1 }, text = { 1, 0.93, 0.78 }, muted = { 0.75, 0.66, 0.5 } },
}
local function skin() return SKINS[(ns.db and ns.db.skin) or "dark"] or SKINS.dark end
local function accent()
  if ns.db and ns.db.accent == "class" then
    local _, class = UnitClass("player")
    local c = (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
    if c then return { c.r, c.g, c.b } end
  end
  if ns.db and ns.db.skin == "gold" then return { 1, 0.82, 0 } end
  if ns.db and ns.db.skin == "night" then return { 1, 0.85, 0.4 } end
  if ns.db and ns.db.skin == "emerald" then return { 0.3, 1, 0.55 } end
  return { 0.2, 0.8, 1 }
end

local BACKDROP = { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 }
local function paint(f, bg, border)
  if not f.SetBackdrop then return end
  f:SetBackdrop(BACKDROP)
  f:SetBackdropColor(unpack(bg))
  f:SetBackdropBorderColor(unpack(border or skin().border))
end

local function frame(parent, bg)
  local f = CreateFrame("Frame", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  paint(f, bg or skin().panel)
  return f
end

local function text(parent, font, size)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
  if size and fs.GetFont then
    local path, _, flags = fs:GetFont()
    if path then fs:SetFont(path, size, flags) end
  end
  fs:SetJustifyH("LEFT")
  return fs
end

-- Bouton plat (thème)
local function flatButton(parent, label, w, h, onClick)
  local b = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  b:SetSize(w, h or 24)
  paint(b, skin().row)
  b.text = text(b, "GameFontHighlightSmall")
  b.text:SetPoint("CENTER")
  b.text:SetText(label)
  b:SetScript("OnEnter", function(self) if self.SetBackdropBorderColor then self:SetBackdropBorderColor(unpack(accent())) end end)
  b:SetScript("OnLeave", function(self) if self.SetBackdropBorderColor and not self.active then self:SetBackdropBorderColor(unpack(skin().border)) end end)
  b:SetScript("OnClick", onClick)
  function b:SetActive(on)
    self.active = on
    if self.SetBackdropBorderColor then self:SetBackdropBorderColor(unpack(on and accent() or skin().border)) end
    self.text:SetTextColor(unpack(on and accent() or skin().text))
  end
  return b
end

---------------------------------------------------------------------------
-- Objets : icône, nom, couleur
---------------------------------------------------------------------------
local function itemIcon(id, link)
  local f = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  if f and id then local ok, ic = pcall(f, id); if ok and ic then return ic end end
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function itemName(id, link)
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if GetInfo then
    local ok, name, l, q = pcall(GetInfo, link or id)
    if ok and ns.isStr(name) then return name, q, l end
  end
  if C_Item and C_Item.RequestLoadItemDataByID and id then pcall(C_Item.RequestLoadItemDataByID, id) end
  local d = id and ns.DBItem(id)
  return "Objet " .. (id or "?"), d and d.q or 2, nil
end

---------------------------------------------------------------------------
-- Liste de souhaits
---------------------------------------------------------------------------
function ns:Wishlist()
  self.db.wish = self.db.wish or {}
  local w = self.db.wish[self.charKey]
  if not w then w = {}; self.db.wish[self.charKey] = w end
  return w
end
function ns:ToggleWish(id)
  if not id then return end
  local w = self:Wishlist()
  w[id] = not w[id] or nil
  local name = itemName(id)
  ns.Print(name .. (w[id] and " ajouté à ta liste de souhaits." or " retiré de ta liste de souhaits."))
  self:RefreshHub()
end

---------------------------------------------------------------------------
-- Lignes (réutilisées)
---------------------------------------------------------------------------
local function rowOnEnter(self)
  if self.SetBackdropBorderColor then self:SetBackdropBorderColor(unpack(accent())) end
  local d = self.data
  if not d then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  if d.link then GameTooltip:SetHyperlink(d.link)
  elseif d.id then GameTooltip:SetHyperlink("item:" .. d.id)
  elseif d.tip then GameTooltip:AddLine(d.tip, 1, 1, 1, true) end
  if d.extraTip then GameTooltip:AddLine(d.extraTip, 0.6, 0.8, 1, true) end
  for _, l in ipairs(d.tipLines or {}) do GameTooltip:AddLine(l, 1, 1, 1, true) end
  if d.id and not d.noWish then GameTooltip:AddLine("Clic droit : liste de souhaits · Maj + clic : lien dans le chat", 0.5, 0.5, 0.5) end
  GameTooltip:Show()
end
local function rowOnLeave(self)
  if self.SetBackdropBorderColor then self:SetBackdropBorderColor(unpack(skin().border)) end
  GameTooltip:Hide()
end
local function rowOnClick(self, button)
  local d = self.data
  if not d then return end
  if button == "RightButton" and d.onRightClick then d.onRightClick() return end
  if button == "RightButton" and d.id then ns:ToggleWish(d.id) return end
  if IsShiftKeyDown and IsShiftKeyDown() and (d.link or d.id) then
    local _, _, link = itemName(d.id, d.link)
    link = d.link or link
    if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
    return
  end
  if d.onClick then d.onClick() end
end

local function makeRow(parent)
  local r = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  r:SetHeight(ROW_H - 2)
  paint(r, skin().row)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(30, 30)
  r.icon:SetPoint("LEFT", 4, 0)
  r.name = text(r, "GameFontNormal")
  r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, -1)
  r.name:SetPoint("RIGHT", r, "RIGHT", -170, 0)
  r.name:SetWordWrap(false)
  r.sub = text(r, "GameFontHighlightSmall")
  r.sub:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, 1)
  r.sub:SetPoint("RIGHT", r, "RIGHT", -170, 0)
  r.sub:SetWordWrap(false)
  r.right = text(r, "GameFontHighlight")
  r.right:SetPoint("TOPRIGHT", -8, -4)
  r.right:SetJustifyH("RIGHT")
  r.right2 = text(r, "GameFontHighlightSmall")
  r.right2:SetPoint("BOTTOMRIGHT", -8, 4)
  r.right2:SetJustifyH("RIGHT")
  r.bar = r:CreateTexture(nil, "BORDER")
  r.bar:SetTexture("Interface\\Buttons\\WHITE8x8")
  r.bar:SetPoint("BOTTOMLEFT", 1, 1)
  r.bar:SetHeight(2)
  r.star = text(r, "GameFontNormal")
  r.star:SetPoint("TOPLEFT", r.icon, "TOPLEFT", -2, 2)
  r:SetScript("OnEnter", rowOnEnter)
  r:SetScript("OnLeave", rowOnLeave)
  r:SetScript("OnClick", rowOnClick)
  return r
end

-- data : { id, link, icon, title, quality, sub, right, rightColor, right2, pct, onClick, tip }
local function fillRow(r, d)
  r.data = d
  local name, q
  if d.title then name, q = d.title, d.quality or 1
  else name, q = itemName(d.id, d.link) end
  r.icon:SetTexture(d.icon or itemIcon(d.id, d.link))
  r.name:SetText(name or "")
  local c = d.titleColor or QCOLOR[q or 1] or QCOLOR[1]
  r.name:SetTextColor(c[1], c[2], c[3])
  r.sub:SetText(d.sub or "")
  r.sub:SetTextColor(unpack(skin().muted))
  r.right:SetText(d.right or "")
  if d.rightColor then r.right:SetTextColor(unpack(d.rightColor)) else r.right:SetTextColor(unpack(skin().text)) end
  r.right2:SetText(d.right2 or "")
  r.right2:SetTextColor(unpack(skin().muted))
  local w = r:GetWidth() > 0 and r:GetWidth() or (W - NAV_W - 50)
  if d.pct and d.pct > 0 then
    r.bar:SetWidth(math.max(2, math.min(1, d.pct / 100) * (w - 2)))
    r.bar:SetVertexColor(0.12, 1, 0.2, 0.7)
    r.bar:Show()
  else
    r.bar:Hide()
  end
  local wished = d.id and ns:Wishlist()[d.id]
  r.star:SetText(wished and "|cffffd100*|r" or "")
  r:Show()
end

---------------------------------------------------------------------------
-- Construction de la fenêtre
---------------------------------------------------------------------------
local function build()
  local s = skin()
  local f = CreateFrame("Frame", "WFOHubFrame", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(W, H)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    ns.db.hubPos = { p, rp, x, y }
  end)
  f:Hide()
  tinsert(UISpecialFrames, "WFOHubFrame")
  paint(f, s.bg)

  -- Barre de titre
  local top = frame(f, s.panel)
  top:SetPoint("TOPLEFT", 1, -1); top:SetPoint("TOPRIGHT", -1, -1); top:SetHeight(40)
  f.logo = top:CreateTexture(nil, "ARTWORK")
  f.logo:SetSize(26, 26); f.logo:SetPoint("LEFT", 10, 0)
  f.logo:SetTexture("Interface\\Icons\\INV_Misc_Gear_01")
  f.title = text(top, "GameFontNormalLarge")
  f.title:SetPoint("LEFT", f.logo, "RIGHT", 8, 6)
  f.title:SetText("WOW FOREVER OPTIMIZER")
  f.subtitle = text(top, "GameFontHighlightSmall")
  f.subtitle:SetPoint("LEFT", f.logo, "RIGHT", 8, -8)
  local close = CreateFrame("Button", nil, top, "UIPanelCloseButton")
  close:SetPoint("RIGHT", -4, 0)
  close:SetScript("OnClick", function() f:Hide() end)
  f.accentLine = top:CreateTexture(nil, "OVERLAY")
  f.accentLine:SetTexture("Interface\\Buttons\\WHITE8x8")
  f.accentLine:SetPoint("BOTTOMLEFT"); f.accentLine:SetPoint("BOTTOMRIGHT"); f.accentLine:SetHeight(2)

  -- Navigation
  local nav = frame(f, s.panel)
  nav:SetPoint("TOPLEFT", 1, -42); nav:SetPoint("BOTTOMLEFT", 1, 1); nav:SetWidth(NAV_W)
  f.navButtons = {}
  local y = -10
  for _, p in ipairs(PAGES) do
    local b = CreateFrame("Button", nil, nav, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetSize(NAV_W - 16, 32)
    b:SetPoint("TOPLEFT", 8, y)
    paint(b, s.row)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(22, 22); b.icon:SetPoint("LEFT", 6, 0); b.icon:SetTexture(p[3])
    b.label = text(b, "GameFontHighlight")
    b.label:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
    b.label:SetText(p[2])
    b:SetScript("OnClick", function() ns:ShowHub(p[1]) end)
    b:SetScript("OnEnter", function(self) if self.SetBackdropBorderColor then self:SetBackdropBorderColor(unpack(accent())) end end)
    b:SetScript("OnLeave", function(self) if self.SetBackdropBorderColor and f.page ~= p[1] then self:SetBackdropBorderColor(unpack(skin().border)) end end)
    f.navButtons[p[1]] = b
    y = y - 36
  end
  f.version = text(nav, "GameFontDisableSmall")
  f.version:SetPoint("BOTTOMLEFT", 10, 10)
  f.version:SetText("v" .. ((C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or ""))

  -- Contenu
  local body = CreateFrame("Frame", nil, f)
  body:SetPoint("TOPLEFT", NAV_W + 12, -52); body:SetPoint("BOTTOMRIGHT", -12, 12)
  f.body = body
  f.pageTitle = text(body, "GameFontNormalLarge")
  f.pageTitle:SetPoint("TOPLEFT", 0, 0)
  f.pageSub = text(body, "GameFontHighlightSmall")
  f.pageSub:SetPoint("TOPLEFT", 0, -22)
  f.pageSub:SetPoint("RIGHT", body, "RIGHT", 0, 0)

  -- Barre d'outils (boutons de page, filtres, recherche)
  f.toolbar = CreateFrame("Frame", nil, body)
  f.toolbar:SetPoint("TOPLEFT", 0, -44); f.toolbar:SetPoint("TOPRIGHT", 0, -44); f.toolbar:SetHeight(26)
  f.toolButtons = {}

  -- Cartes de résumé (accueil)
  f.cards = {}
  for i = 1, 4 do
    local c = frame(body, s.panel)
    c:SetSize((W - NAV_W - 24 - 30) / 4, 62)
    c.value = text(c, "GameFontNormalHuge")
    c.value:SetPoint("TOPLEFT", 10, -8)
    c.label = text(c, "GameFontHighlightSmall")
    c.label:SetPoint("BOTTOMLEFT", 10, 8)
    c:Hide()
    f.cards[i] = c
  end

  -- Liste défilante
  local sf = CreateFrame("ScrollFrame", "WFOHubScroll", body, "UIPanelScrollFrameTemplate")
  sf:SetPoint("TOPLEFT", 0, -76); sf:SetPoint("BOTTOMRIGHT", -24, 0)
  local content = CreateFrame("Frame", nil, sf)
  content:SetSize(W - NAV_W - 60, 10)
  sf:SetScrollChild(content)
  f.scroll, f.content, f.rows = sf, content, {}
  -- Texte libre (progression, aide)
  f.free = text(content, "GameFontHighlight")
  f.free:SetPoint("TOPLEFT", 4, -4)
  f.free:SetWidth(W - NAV_W - 70)
  f.free:SetJustifyV("TOP")
  if f.free.SetSpacing then f.free:SetSpacing(3) end

  if ns.db.hubPos then
    local p = ns.db.hubPos
    f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  f:SetScale(ns.db.hubScale or 1)
  return f
end

local function applySkin()
  local s, a = skin(), accent()
  paint(hub, s.bg)
  hub.accentLine:SetVertexColor(a[1], a[2], a[3], 1)
  hub.title:SetTextColor(a[1], a[2], a[3])
  for k, b in pairs(hub.navButtons) do
    paint(b, k == hub.page and s.panel or s.row, k == hub.page and a or s.border)
    b.label:SetTextColor(unpack(k == hub.page and a or s.text))
  end
end

---------------------------------------------------------------------------
-- Remplissage des pages
---------------------------------------------------------------------------
local function clearToolbar()
  for _, b in ipairs(hub.toolButtons) do b:Hide() end
end
local function toolButton(i, label, w, onClick, active)
  local b = hub.toolButtons[i]
  if not b then b = flatButton(hub.toolbar, label, w, 24, onClick); hub.toolButtons[i] = b end
  b:SetWidth(w)
  b.text:SetText(label)
  b:SetScript("OnClick", onClick)
  b:ClearAllPoints()
  if i == 1 then b:SetPoint("LEFT", 0, 0) else b:SetPoint("LEFT", hub.toolButtons[i - 1], "RIGHT", 4, 0) end
  b:SetActive(active and true or false)
  b:Show()
  return b
end

local function showRows(list, emptyText)
  local content = hub.content
  for _, r in ipairs(hub.rows) do r:Hide() end
  hub.free:SetText("")
  local width = hub.scroll:GetWidth() > 0 and hub.scroll:GetWidth() or (W - NAV_W - 60)
  content:SetWidth(width)
  for i, d in ipairs(list) do
    local r = hub.rows[i]
    if not r then r = makeRow(content); hub.rows[i] = r end
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    r:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    fillRow(r, d)
  end
  if #list == 0 and emptyText then hub.free:SetText(emptyText) end
  content:SetHeight(math.max(10, #list * ROW_H))
end

local function showText(str)
  for _, r in ipairs(hub.rows) do r:Hide() end
  hub.free:SetText(str)
  hub.content:SetHeight(hub.free:GetStringHeight() + 20)
end

local function gainRight(x)
  return string.format("+%.1f", x.gain), { 0.12, 1, 0.2 }, string.format("+%.0f %%", x.pct)
end

local function categoryOf(d)
  local t, z = ns.ParseSource(d.src)
  if t == "d" then
    local kind = ns.INSTANCES and ns.INSTANCES[tonumber(z) or 0]
    return kind == 2 and "raid" or (kind == 1 and "dungeon" or "world")
  end
  return ({ q = "quest", r = "rep", c = "craft", v = "vendor", p = "pvp" })[t] or "other"
end

local PAGE_FUNCS = {}

PAGE_FUNCS.home = function()
  local p = ns:Progress()
  local profile = ns:GetProfile()
  hub.pageTitle:SetText("Accueil")
  hub.pageSub:SetText(profile.name .. " · niveau " .. (UnitLevel("player") or "?") .. " · " .. (ns.ITEMS_COUNT or 0) .. " objets du jeu analysés")
  clearToolbar()
  toolButton(1, "Équiper le meilleur (sacs)", 170, function() ns:EquipBest() end)
  toolButton(2, "Rapport détaillé", 120, function() ns:ShowReport() end)
  toolButton(3, "Exporter vers le site", 140, function() ns:ShowExport() end)
  toolButton(4, "Guide", 70, function() ns:ShowGuide() end)
  local bags = ns:ComputeBestSet()
  local values = {
    { string.format("%.0f %%", p.pct), "Avancement (meilleur possible en jeu)" },
    { string.format("%.1f", p.ilvl), "iLvl moyen" },
    { tostring(#ns:MissingEnchants()), "Emplacements sans enchantement" },
    { tostring(#bags.changes), "Améliorations dans tes sacs" },
  }
  for i, c in ipairs(hub.cards) do
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", hub.body, "TOPLEFT", (i - 1) * (c:GetWidth() + 10), -76)
    c.value:SetText(values[i][1]); c.value:SetTextColor(unpack(accent()))
    c.label:SetText(values[i][2]); c.label:SetTextColor(unpack(skin().muted))
    paint(c, skin().panel)
    c:Show()
  end
  hub.scroll:ClearAllPoints()
  hub.scroll:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, -148); hub.scroll:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", -24, 0)
  local list = {}
  -- Rappels : sacs presque pleins, équipement abîmé
  local free = 0
  if C_Container and C_Container.GetContainerNumFreeSlots then
    for bag = 0, (NUM_BAG_SLOTS or 4) do local ok, n = pcall(C_Container.GetContainerNumFreeSlots, bag); if ok and ns.isNum(n) then free = free + n end end
  end
  local worst = 1
  if GetInventoryItemDurability then
    for slot = 1, 18 do
      local ok, cur, max = pcall(GetInventoryItemDurability, slot)
      if ok and ns.isNum(cur) and ns.isNum(max) and max > 0 then worst = math.min(worst, cur / max) end
    end
  end
  if C_Container and free <= 4 then
    list[#list + 1] = { title = "Sacs presque pleins (" .. free .. " place(s) libre(s))", quality = 1, icon = "Interface\\Icons\\INV_Misc_Bag_08",
      sub = "Passe chez un marchand. Objets inutiles à vendre : voir le rapport détaillé.", rightColor = { 1, 0.5, 0.2 }, right = "!" }
  end
  if worst < 0.25 then
    list[#list + 1] = { title = string.format("Équipement abîmé (%.0f %%)", worst * 100), quality = 1, icon = "Interface\\Icons\\Trade_BlackSmithing",
      sub = "Répare avant ton prochain donjon.", right = "!", rightColor = { 1, 0.3, 0.3 } }
  end
  -- Pendant que tu es ici : améliorations qui s'obtiennent dans la zone actuelle
  local okz, here, zone = pcall(ns.ZoneUpgrades, ns, 3)
  if okz then
    for _, x in ipairs(here) do
      local r, rc, r2 = gainRight(x)
      list[#list + 1] = { id = x.d.id, sub = "|cffffd100Pendant que tu es ici (" .. zone .. ")|r · " .. ns:SourceText(x.d), right = r, rightColor = rc, right2 = r2, pct = x.pct }
    end
  end
  for _, c in ipairs(bags.changes) do
    list[#list + 1] = { link = c.link, id = ns.GetItemID(c.link), sub = "Dans tes sacs · remplace " .. (ns.SLOT_NAMES[c.target] or ""),
      right = string.format("+%.1f", c.newScore - c.oldScore), rightColor = { 0.12, 1, 0.2 }, right2 = c.bound and "à équiper" or "lié quand équipé" }
  end
  for i, x in ipairs(ns:AllUpgrades()) do
    if i > 12 then break end
    local r, rc, r2 = gainRight(x)
    list[#list + 1] = { id = x.d.id, sub = ns:SourceText(x.d), right = r, rightColor = rc, right2 = r2, pct = x.pct }
  end
  showRows(list, "Tu portes déjà le meilleur équipement disponible en jeu. Bravo !")
end

PAGE_FUNCS.gear = function()
  hub.pageTitle:SetText("Équipement")
  hub.pageSub:SetText("Ton équipement emplacement par emplacement : enchantement et meilleure amélioration disponible. Alt + clic droit sur la fiche du personnage pour verrouiller.")
  clearToolbar()
  toolButton(1, "Enregistrer le set", 130, function() ns:SaveEquipmentSet() end)
  toolButton(2, "Équiper le meilleur", 140, function() ns:EquipBest() end)
  local bestBySlot = {}
  for _, r in ipairs(ns:BestInGame(1)) do
    for _, sl in ipairs(r.group.slots) do bestBySlot[sl] = r.list[1] end
  end
  local advice = {}
  for _, a in ipairs(ns:EnchantAdvice()) do advice[a.slot] = a end
  local e = ns:Equipped()
  local list = {}
  for _, slot in ipairs({ 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }) do
    local link = e.links[slot]
    local a = advice[slot]
    local ench = ""
    if a then
      if a.status == "missing" then ench = "|cffff4040Sans enchantement|r → " .. ns:EnchantName(a.best)
      elseif a.status == "better" then ench = (ns:EnchantName(a.cur)) .. " → |cffffd100" .. ns:EnchantName(a.best) .. "|r"
      elseif a.status == "proc" or a.status == "ok" then ench = "|cff00ff00" .. (a.cur and ns:EnchantName(a.cur) or "Enchanté") .. "|r"
      end
    end
    local best = bestBySlot[slot]
    local lock = ns:IsLocked(slot) and " |cffaaaaaa(verrouillé)|r" or ""
    list[#list + 1] = {
      link = link, id = link and ns.GetItemID(link),
      title = not link and ((ns.SLOT_NAMES[slot] or "") .. " — vide") or nil, quality = 0,
      icon = not link and "Interface\\PaperDoll\\UI-Backpack-EmptySlot" or nil,
      sub = (ns.SLOT_NAMES[slot] or "") .. lock .. (ench ~= "" and (" · " .. ench) or ""),
      right = best and string.format("+%.0f %%", best.pct) or "|cff00ff00meilleur|r",
      rightColor = best and { 0.12, 1, 0.2 } or nil,
      right2 = best and itemName(best.d.id) or (link and ("iLvl " .. (ns.GetItemLevel(link) or "?")) or ""),
      extraTip = best and ("Meilleure amélioration : " .. itemName(best.d.id) .. " — " .. ns:SourceText(best.d)) or nil,
      onClick = function() hub.filterSlot = slot; ns:ShowHub("upgrades") end,
    }
  end
  showRows(list)
end

PAGE_FUNCS.upgrades = function()
  hub.category = hub.category or "all"
  local slotFilter = hub.filterSlot
  hub.pageTitle:SetText("Améliorations")
  hub.pageSub:SetText((slotFilter and ("Emplacement : " .. (ns.SLOT_NAMES[slotFilter] or "") .. " · ") or "") ..
    "Toutes les améliorations disponibles pour ta classe, ta faction et ton niveau, de la plus forte à la plus faible.")
  clearToolbar()
  for i, c in ipairs(CATEGORIES) do
    toolButton(i, c[2], c[1] == "all" and 44 or (#c[2] * 7 + 16), function() hub.category = c[1]; ns:ShowHub("upgrades") end, hub.category == c[1])
  end
  if slotFilter then
    toolButton(#CATEGORIES + 1, "× emplacement", 96, function() hub.filterSlot = nil; ns:ShowHub("upgrades") end)
  end
  local list = {}
  local wantSlots
  if slotFilter then
    for _, g in ipairs(ns.ITEM_GROUPS) do
      for _, sl in ipairs(g.slots) do if sl == slotFilter then wantSlots = g.locs end end
    end
  end
  local cat = hub.category
  if cat == "bags" then
    for _, c in ipairs(ns:ComputeBestSet().changes) do
      if not slotFilter or c.target == slotFilter then
        list[#list + 1] = { link = c.link, id = ns.GetItemID(c.link), sub = "Dans tes sacs · " .. (ns.SLOT_NAMES[c.target] or ""),
          right = string.format("+%.1f", c.newScore - c.oldScore), rightColor = { 0.12, 1, 0.2 } }
      end
    end
  elseif cat == "ah" then
    for _, x in ipairs(ns:AHUpgrades()) do
      local d = x.d or (x.id and ns.DBItem(x.id))
      if not wantSlots or (d and wantSlots[d.loc]) then
        list[#list + 1] = { id = x.id, link = x.link, sub = "Hôtel des ventes · " .. ns.MoneyText(x.price),
          right = string.format("+%.1f", x.gain), rightColor = { 0.12, 1, 0.2 }, right2 = string.format("+%.0f %%", x.pct), pct = x.pct }
      end
    end
  else
    for _, x in ipairs(ns:AllUpgrades()) do
      if (cat == "all" or categoryOf(x.d) == cat) and (not wantSlots or wantSlots[x.d.loc]) then
        local price = ns:AHPrice(x.d.id)
        local r, rc, r2 = gainRight(x)
        list[#list + 1] = { id = x.d.id, sub = ns:SourceText(x.d) .. (price and (" · HV " .. ns.MoneyText(price)) or ""),
          right = r, rightColor = rc, right2 = r2, pct = x.pct }
        if #list >= 150 then break end
      end
    end
  end
  showRows(list, "Aucune amélioration dans cette catégorie.")
end

PAGE_FUNCS.ah = function()
  local ups, t = ns:AHUpgrades()
  hub.pageTitle:SetText("Hôtel des ventes")
  hub.pageSub:SetText(ns:IsAHOpen() and "Hôtel des ventes ouvert : lance le scan pour lire les objets équipables en vente."
    or ((t and t > 0) and ("Dernier scan : " .. date("%d/%m à %H:%M", t) .. ". Ouvre l'hôtel des ventes pour le mettre à jour.")
    or "Ouvre l'hôtel des ventes (commissaire-priseur), puis lance le scan."))
  clearToolbar()
  local b = toolButton(1, ns:IsScanning() and "Scan en cours…" or "Scanner l'hôtel des ventes", 190, function() ns:ScanAH() end, ns:IsAHOpen())
  if b.SetEnabled then b:SetEnabled(ns:IsAHOpen() and not ns:IsScanning()) end
  if ns.ahStatus then toolButton(2, ns.ahStatus, 220, function() end) end
  local list = {}
  for _, x in ipairs(ups) do
    local wish = ns:Wishlist()[x.id]
    list[#list + 1] = { id = x.id, link = x.link, sub = (wish and "|cffffd100Liste de souhaits|r · " or "") .. ns.MoneyText(x.price) .. ((x.count or 1) > 1 and (" · " .. x.count .. " en vente") or "") .. " · vs " .. (x.where or ""),
      right = string.format("+%.1f", x.gain), rightColor = { 0.12, 1, 0.2 }, right2 = string.format("+%.0f %%", x.pct), pct = x.pct }
  end
  showRows(list, (t and t > 0) and "Aucune amélioration en vente au dernier scan." or "Pas encore de scan.")
end

PAGE_FUNCS.wish = function()
  hub.pageTitle:SetText("Liste de souhaits")
  hub.pageSub:SetText("Clic droit sur n'importe quel objet de la fenêtre pour l'ajouter ou le retirer. Alerte quand tu le ramasses ou quand il est en vente.")
  clearToolbar()
  local list = {}
  for id in pairs(ns:Wishlist()) do
    local d = ns.DBItem(id)
    local diff, pct = ns:UpgradeGain("wfo:" .. id)
    local price = ns:AHPrice(id)
    list[#list + 1] = { id = id, sub = (d and ns:SourceText(d) or "") .. (price and (" · HV " .. ns.MoneyText(price)) or ""),
      right = diff and string.format("%+.1f", diff) or "", rightColor = diff and diff > 0 and { 0.12, 1, 0.2 } or { 1, 0.3, 0.3 },
      right2 = pct and string.format("%+.0f %%", pct) or "", pct = pct, _g = diff or -1e9 }
  end
  table.sort(list, function(a, b) return a._g > b._g end)
  showRows(list, "Ta liste de souhaits est vide.")
end

PAGE_FUNCS.progress = function()
  hub.pageTitle:SetText("Progression")
  hub.pageSub:SetText("Score porté comparé au meilleur possible en jeu, prochains objectifs et historique jour après jour.")
  clearToolbar()
  local ok, str = pcall(ns.GuideText, ns, "progress")
  showText(ok and str or tostring(str))
end

PAGE_FUNCS.chars = function()
  hub.pageTitle:SetText("Personnages")
  hub.pageSub:SetText("Tous tes personnages qui ont lancé l'addon (mis à jour à chaque connexion).")
  clearToolbar()
  local list = {}
  for key, c in pairs(ns.db.chars or {}) do
    local col = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c.class]
    list[#list + 1] = { title = key, quality = 1, icon = "Interface\\Icons\\INV_Misc_Head_Human_01",
      sub = string.format("Niveau %s · %s · dernière connexion %s", c.level or "?", c.spec or "?", c.t and date("%d/%m", c.t) or "?"),
      right = string.format("%.0f %%", c.pct or 0), right2 = string.format("iLvl %.1f", c.ilvl or 0), pct = c.pct,
      rightColor = col and { col.r, col.g, col.b } or nil, _k = c.ilvl or 0 }
  end
  table.sort(list, function(a, b) return a._k > b._k end)
  showRows(list)
end

PAGE_FUNCS.settings = function()
  hub.pageTitle:SetText("Réglages")
  hub.pageSub:SetText("Clic sur une ligne pour activer / désactiver. Cherche une option avec la zone de recherche.")
  clearToolbar()
  local skins = { { "dark", "Sombre" }, { "night", "Nuit" }, { "emerald", "Émeraude" }, { "gold", "Doré" } }
  for i, sk in ipairs(skins) do
    toolButton(i, sk[2], #sk[2] * 7 + 18, function() ns.db.skin = sk[1]; ns:RebuildHub() end, (ns.db.skin or "dark") == sk[1])
  end
  toolButton(5, "Classe", 54, function() ns.db.accent = ns.db.accent == "class" and nil or "class"; ns:RebuildHub() end, ns.db.accent == "class")
  toolButton(6, "−", 24, function() ns.db.hubScale = math.max(0.7, (ns.db.hubScale or 1) - 0.1); hub:SetScale(ns.db.hubScale) end)
  toolButton(7, "+", 24, function() ns.db.hubScale = math.min(1.5, (ns.db.hubScale or 1) + 0.1); hub:SetScale(ns.db.hubScale) end)
  local e = hub.searchBox
  if not e then
    e = CreateFrame("EditBox", nil, hub.toolbar, "InputBoxTemplate")
    e:SetSize(150, 22); e:SetAutoFocus(false)
    e:SetScript("OnTextChanged", function(self, user) if user then hub.query = self:GetText(); ns:ShowHub(hub.page); self:SetFocus() end end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    hub.searchBox = e
  end
  e:ClearAllPoints(); e:SetPoint("RIGHT", hub.toolbar, "RIGHT", -4, 0)
  if e:GetText() ~= (hub.query or "") then e:SetText(hub.query or "") end
  e:Show()
  local q = (hub.query or ""):lower()
  local list = {}
  for _, def in ipairs(ns.OPTION_LABELS or {}) do
    if q == "" or def[2]:lower():find(q, 1, true) then
      local on = ns.opts[def[1]]
      list[#list + 1] = { title = def[2], quality = 1, icon = on and "Interface\\RaidFrame\\ReadyCheck-Ready" or "Interface\\RaidFrame\\ReadyCheck-NotReady",
        right = on and "|cff00ff00Activé|r" or "|cff999999Désactivé|r",
        onClick = function() ns.opts[def[1]] = not ns.opts[def[1]]; if ns.OptionsChanged then ns.OptionsChanged() end; ns:ShowHub("settings") end }
    end
  end
  local help = {
    { "Bouton de la minimap", "Clic : cette fenêtre · Maj + clic : améliorations dans le chat · Ctrl + clic : guide · clic droit : options" },
    { "Dans les listes", "Clic droit : liste de souhaits · Maj + clic : lien dans le chat · survol : infobulle de l'objet" },
    { "Fiche du personnage", "Alt + clic droit sur un emplacement : verrouiller / libérer" },
    { "Commandes", "/wfo aide : toutes les commandes" },
    { "Sources des données", "Objets, ensembles, enchantements : fichiers du jeu WoW Forever (via WoWSims Forever) · poids : " .. (ns.WEIGHTS_SOURCE or "") },
  }
  for _, h in ipairs(help) do
    if q == "" or (h[1] .. h[2]):lower():find(q, 1, true) then
      list[#list + 1] = { title = h[1], quality = 1, icon = "Interface\\Icons\\INV_Misc_QuestionMark", sub = h[2] }
    end
  end
  showRows(list, "Aucun réglage ne correspond.")
end

---------------------------------------------------------------------------
-- Recherche : tous les objets du jeu, d'où ils viennent et ce qu'ils te rapportent
---------------------------------------------------------------------------
PAGE_FUNCS.lookup = function()
  hub.pageTitle:SetText("Recherche")
  hub.pageSub:SetText("Cherche n'importe quel objet équipable du jeu (nom anglais, ou français s'il est déjà en cache) : où l'obtenir et ce qu'il te rapporte.")
  clearToolbar()
  hub.lookMine = hub.lookMine == nil and true or hub.lookMine
  toolButton(1, "Seulement pour moi", 140, function() hub.lookMine = not hub.lookMine; ns:ShowHub("lookup") end, hub.lookMine)
  local e = hub.searchBox
  if not e then
    e = CreateFrame("EditBox", nil, hub.toolbar, "InputBoxTemplate")
    e:SetSize(220, 22); e:SetAutoFocus(false)
    e:SetScript("OnTextChanged", function(self, user) if user then hub.query = self:GetText(); ns:ShowHub(hub.page); self:SetFocus() end end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    hub.searchBox = e
  end
  e:ClearAllPoints(); e:SetPoint("RIGHT", hub.toolbar, "RIGHT", -4, 0)
  if e:GetText() ~= (hub.query or "") then e:SetText(hub.query or "") end
  e:Show()
  local q = (hub.query or ""):lower()
  if #q < 3 then showRows({}, "Tape au moins 3 lettres (ex. « crown », « dague », « Valthalak »).") return end
  local list = {}
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  for id, en in pairs(ns.ITEMS_NAME or {}) do
    local hit = en:lower():find(q, 1, true)
    if not hit and GetInfo then
      local ok, fr = pcall(GetInfo, id)
      hit = ok and ns.isStr(fr) and fr:lower():find(q, 1, true)
    end
    if hit then
      local d = ns.DBItem(id)
      if d and (not hub.lookMine or ns:CanWear(d)) then
        local diff, pct = ns:UpgradeGain("wfo:" .. id)
        local slots = ns.LOC_SLOTS[d.loc]
        list[#list + 1] = { id = id,
          sub = (slots and ns.SLOT_NAMES[slots[1]] or "") .. " · niv. " .. (d.req or 1) .. " · " .. ns:SourceText(d) .. (ns:IsOpen(d) and "" or " · |cffff8000bientôt|r"),
          right = diff and string.format("%+.1f", diff) or "", rightColor = diff and (diff > 0 and { 0.12, 1, 0.2 } or { 1, 0.35, 0.35 }) or nil,
          right2 = pct and string.format("%+.0f %%", pct) or (ns:CanWear(d) and "" or "pas pour toi"), pct = pct, _g = diff or -1e9 }
        if #list >= 120 then break end
      end
    end
  end
  table.sort(list, function(a, b) return a._g > b._g end)
  showRows(list, "Aucun objet ne correspond à « " .. q .. " ».")
end

---------------------------------------------------------------------------
-- Guilde
---------------------------------------------------------------------------
local GTABS = { { "members", "Membres" }, { "avail", "Disponibilités" }, { "events", "Sorties" }, { "crafts", "Métiers" },
  { "att", "Accès" }, { "me", "Ma fiche" }, { "export", "Export" } }
local STATUS = { Y = "|cff00ff00Présent|r", M = "|cffffd100Peut-être|r", N = "|cffff4040Absent|r" }
local NEXT_STATUS = { Y = "M", M = "N", N = "Y" }

local function classColor(class)
  local c = (C_ClassColor and C_ClassColor.GetClassColor and class and C_ClassColor.GetClassColor(class)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class or ""])
  return c and { c.r, c.g, c.b } or { 1, 1, 1 }
end
local function classIcon(class)
  if not class or class == "" then return "Interface\\Icons\\INV_Misc_QuestionMark" end
  return "Interface\\Icons\\ClassIcon_" .. class:sub(1, 1) .. class:sub(2):lower()
end
local function className(class)
  return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class or ""]) or class or "?"
end

-- Grille des disponibilités (7 jours × 3 créneaux) : nombre de joueurs et rôles ; clic = ta disponibilité
local function buildGrid()
  local g = CreateFrame("Frame", nil, hub.body)
  g:SetPoint("TOPLEFT", 0, -76); g:SetPoint("RIGHT", hub.body, "RIGHT", 0, 0); g:SetHeight(168)
  g.cells, g.heads = {}, {}
  local colW = (W - NAV_W - 24 - 90) / 7
  for dIdx, day in ipairs(ns.DAYS) do
    local h = text(g, "GameFontNormal"); h:SetPoint("TOPLEFT", 90 + (dIdx - 1) * colW, 0); h:SetWidth(colW); h:SetJustifyH("CENTER"); h:SetText(day)
  end
  for sIdx, slot in ipairs(ns.SLOTS) do
    local l = text(g, "GameFontHighlightSmall"); l:SetPoint("TOPLEFT", 0, -22 - (sIdx - 1) * 48)
    l:SetText(slot .. "\n|cff999999" .. ns.SLOT_HOURS[sIdx] .. "|r")
    for dIdx = 1, 7 do
      local i = (dIdx - 1) * 3 + sIdx
      local c = flatButton(g, "", colW - 4, 44, function() ns:ToggleAvail(i) end)
      c:SetPoint("TOPLEFT", 90 + (dIdx - 1) * colW + 2, -18 - (sIdx - 1) * 48)
      c.sub = text(c, "GameFontHighlightSmall"); c.sub:SetPoint("BOTTOM", 0, 4)
      c.text:ClearAllPoints(); c.text:SetPoint("TOP", 0, -5)
      c:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(ns.DAYS[dIdx] .. " · " .. slot .. " (" .. ns.SLOT_HOURS[sIdx] .. ")")
        GameTooltip:AddLine(self.names or "Personne", 1, 1, 1, true)
        GameTooltip:AddLine("Clic : ajouter / retirer ta disponibilité", 0.5, 0.5, 0.5)
        GameTooltip:Show()
      end)
      c:SetScript("OnLeave", function() GameTooltip:Hide() end)
      g.cells[i] = c
    end
  end
  return g
end

local function showGrid()
  if not hub.grid then hub.grid = buildGrid() end
  local res = ns:GuildAvailability()
  local rec = ns:MyChars()[ns.GuildFullName(UnitName("player"))]
  local mine = rec and rec.avail or ""
  local max = 1
  for i = 1, 21 do max = math.max(max, res[i].n) end
  local a = accent()
  for i = 1, 21 do
    local r, c = res[i], hub.grid.cells[i]
    local k = r.n / max
    paint(c, { 0.1 + 0.05 * k, 0.12 + 0.45 * k, 0.12 + 0.15 * k, 1 }, mine:sub(i, i) == "1" and a or skin().border)
    c.text:SetText(r.n > 0 and tostring(r.n) or "–")
    c.sub:SetText(r.n > 0 and string.format("|cff6fa8ff%dT|r |cff66ff66%dH|r |cffff7766%dD|r", r.T, r.H, r.D) or "")
    c.names = #r.names > 0 and table.concat(r.names, ", ") or nil
  end
  hub.grid:Show()
end

local function searchBox()
  if not hub.searchBox then
    local e = CreateFrame("EditBox", nil, hub.toolbar, "InputBoxTemplate")
    e:SetSize(200, 22); e:SetAutoFocus(false)
    e:SetScript("OnTextChanged", function(self, user) if user then hub.query = self:GetText(); ns:ShowHub(hub.page); self:SetFocus() end end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    hub.searchBox = e
  end
  return hub.searchBox
end

local function editPopup(key, label, onAccept)
  StaticPopupDialogs[key] = {
    text = label, button1 = ACCEPT or "OK", button2 = CANCEL or "Annuler", hasEditBox = true, editBoxWidth = 260,
    OnAccept = function(self) local eb = self.editBox or self.EditBox; onAccept(eb and eb:GetText() or "") end,
    EditBoxOnEnterPressed = function(self) local p = self:GetParent(); onAccept(self:GetText()); p:Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
  }
  StaticPopup_Show(key)
end

local GUILD_TABS = {}

GUILD_TABS.members = function()
  local list = {}
  local roster = ns:GuildRoster()
  local seen = {}
  for _, p in ipairs(ns:GuildPlayers()) do
    local r = p.rec
    local alts = {}
    for _, n in ipairs(p.chars) do
      local m = ns:GuildDB().members[n]
      alts[#alts + 1] = ns.ShortName(n) .. " (" .. className(m.class) .. " " .. (m.level or "?") .. ")"
      seen[n] = true
    end
    seen[p.main] = true
    local online = roster[p.main] and roster[p.main].online
    for _, n in ipairs(p.chars) do if roster[n] and roster[n].online then online = n end end
    local profs = {}
    for _, pr in ipairs(r.profs or {}) do if pr.n ~= "Cuisine" and pr.n ~= "Secourisme" and pr.n ~= "Pêche" then profs[#profs + 1] = pr.n .. " " .. pr.r end end
    list[#list + 1] = {
      title = ns.ShortName(p.main), titleColor = classColor(r.class), icon = classIcon(r.class),
      sub = string.format("Niv %s · %s · %s%s%s", r.level or "?", r.spec or className(r.class), ns.ROLES[r.role or "D"] or "",
        #profs > 0 and (" · " .. table.concat(profs, ", ")) or "", #alts > 0 and (" · rerolls : " .. table.concat(alts, ", ")) or ""),
      right = string.format("iLvl %.1f", r.ilvl or 0), right2 = online and ("|cff00ff00en ligne" .. (online ~= true and (" (" .. ns.ShortName(online) .. ")") or "") .. "|r") or (roster[p.main] and roster[p.main].rank or ""),
      pct = r.pct,
      tipLines = { "Rôle : " .. (ns.ROLES[r.role or "D"] or ""), "Avancement de l'équipement : " .. string.format("%.0f %%", r.pct or 0),
        r.note and r.note ~= "" and ("Note : " .. r.note) or nil, "Version de l'addon : " .. (r.ver or "?") },
    }
  end
  local without = {}
  for name, r in pairs(roster) do
    if not seen[name] then
      without[#without + 1] = { title = ns.ShortName(name), titleColor = classColor(r.class), icon = classIcon(r.class),
        sub = "Niv " .. (r.level or "?") .. " · " .. (r.rank or "") .. " · |cff888888n'a pas encore l'addon|r",
        right = r.online and "|cff00ff00en ligne|r" or "", _l = r.level or 0 }
    end
  end
  table.sort(without, function(a, b) return a._l > b._l end)
  for _, x in ipairs(without) do list[#list + 1] = x end
  return list, "Aucun membre trouvé. Les membres apparaissent quand ils lancent le jeu avec l'addon."
end

GUILD_TABS.avail = function()
  showGrid()
  hub.scroll:ClearAllPoints()
  hub.scroll:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, -252); hub.scroll:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", -24, 0)
  local res = ns:GuildAvailability()
  local best = {}
  for i = 1, 21 do best[#best + 1] = { i = i, r = res[i] } end
  table.sort(best, function(a, b) return a.r.n > b.r.n end)
  local list = {}
  for k = 1, 3 do
    local b = best[k]
    if b and b.r.n > 0 then
      local day, slot = math.floor((b.i - 1) / 3) + 1, (b.i - 1) % 3 + 1
      list[#list + 1] = { title = "Meilleur créneau n°" .. k .. " : " .. ns.DAYS[day] .. " " .. ns.SLOTS[slot]:lower() .. " (" .. ns.SLOT_HOURS[slot] .. ")",
        quality = 1, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
        sub = string.format("%d joueurs : %d tank(s), %d soigneur(s), %d DPS", b.r.n, b.r.T, b.r.H, b.r.D),
        right = tostring(b.r.n), tipLines = { table.concat(b.r.names, ", ") } }
    end
  end
  return list, "Personne n'a encore indiqué ses disponibilités : clique sur les cases de la grille pour indiquer les tiennes."
end

GUILD_TABS.events = function()
  local d = ns:GuildDB()
  local list = {}
  local now = time()
  local myName = ns.GuildFullName(UnitName("player"))
  local evs = {}
  for _, e in pairs(d.events) do if not e.cancel and (e.date or 0) > now - 6 * 3600 then evs[#evs + 1] = e end end
  table.sort(evs, function(a, b) return a.date < b.date end)
  for _, e in ipairs(evs) do
    local c = { Y = 0, M = 0, N = 0 }
    local roles = { T = 0, H = 0, D = 0 }
    local names = { Y = {}, M = {}, N = {} }
    for who, s in pairs(e.signups or {}) do
      c[s.st] = (c[s.st] or 0) + 1
      if s.st == "Y" then roles[s.role or "D"] = (roles[s.role or "D"] or 0) + 1 end
      if names[s.st] then names[s.st][#names[s.st] + 1] = ns.ShortName(s.char or who) .. " (" .. (s.role or "D") .. ")" end
    end
    local mine = e.signups and e.signups[myName]
    local canCancel = ns:IsOfficer() or e.by == myName
    list[#list + 1] = {
      title = e.raid .. " — " .. date("%a %d/%m à %H:%M", e.date), quality = 4, icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
      sub = string.format("par %s%s · |cff00ff00%d présents|r (%dT %dH %dD) · %d peut-être · %d absents", ns.ShortName(e.by),
        (e.note and e.note ~= "") and (" · " .. e.note) or "", c.Y, roles.T, roles.H, roles.D, c.M, c.N),
      right = mine and STATUS[mine.st] or "|cff999999Pas inscrit|r", right2 = "clic : changer",
      onClick = function() ns:GuildSignup(e.id, mine and NEXT_STATUS[mine.st] or "Y") end,
      onRightClick = canCancel and function() ns:GuildCancelEvent(e.id) end or nil,
      tipLines = { "Présents : " .. (table.concat(names.Y, ", ") ~= "" and table.concat(names.Y, ", ") or "—"),
        "Peut-être : " .. (table.concat(names.M, ", ") ~= "" and table.concat(names.M, ", ") or "—"),
        "Absents : " .. (table.concat(names.N, ", ") ~= "" and table.concat(names.N, ", ") or "—"),
        canCancel and "|cffff8080Clic droit : annuler la sortie|r" or nil },
    }
  end
  return list, "Aucune sortie prévue." .. (ns:IsOfficer() and " Crée-en une avec le bouton « Nouvelle sortie »." or " Les officiers peuvent en créer.")
end

GUILD_TABS.crafts = function()
  local e = searchBox()
  e:ClearAllPoints(); e:SetPoint("RIGHT", hub.toolbar, "RIGHT", -4, 0)
  if e:GetText() ~= (hub.query or "") then e:SetText(hub.query or "") end
  e:Show()
  local q = hub.query or ""
  local list = {}
  if q == "" then
    local byProf = {}
    for name, m in pairs(ns:GuildDB().members) do
      for _, p in ipairs(m.profs or {}) do
        byProf[p.n] = byProf[p.n] or {}
        table.insert(byProf[p.n], { name = name, r = p.r, n = m.recipes and m.recipes[p.n] })
      end
    end
    for prof, ws in pairs(byProf) do
      table.sort(ws, function(a, b) return a.r > b.r end)
      local t = {}
      for _, w in ipairs(ws) do t[#t + 1] = ns.ShortName(w.name) .. " " .. w.r end
      list[#list + 1] = { title = prof, quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_01", sub = table.concat(t, ", "),
        right = tostring(#ws), right2 = "meilleur : " .. ws[1].r, onClick = function() hub.query = prof; ns:ShowHub("guild") end }
    end
    table.sort(list, function(a, b) return a.title < b.title end)
    return list, "Aucun métier partagé pour l'instant : chacun doit ouvrir ses fenêtres de métier une fois avec l'addon."
  end
  for i, c in ipairs(ns:GuildCrafters(q)) do
    if i > 200 then break end
    local who = {}
    for _, n in ipairs(c.who) do who[#who + 1] = ns.ShortName(n) end
    list[#list + 1] = { id = c.kind == "i" and c.id or nil, noWish = true, title = c.kind ~= "i" and c.name or nil, quality = 1,
      icon = c.kind ~= "i" and ((C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(c.id)) or "Interface\\Icons\\Trade_Engraving") or nil,
      sub = c.prof .. " · " .. table.concat(who, ", "), right = tostring(#c.who) }
  end
  return list, "Personne dans la guilde ne connaît une recette qui correspond à « " .. q .. " »."
end

GUILD_TABS.att = function()
  local d = ns:GuildDB()
  local players = ns:GuildPlayers()
  local list = {}
  local myRec = ns:UpdateMyRecord()
  for _, a in ipairs(ns.ATTUNEMENTS) do
    local done, missing = {}, {}
    for name, m in pairs(d.members) do
      if (m.level or 0) >= 55 then
        if m.att and m.att[a.key] then done[#done + 1] = ns.ShortName(name) else missing[#missing + 1] = ns.ShortName(name) end
      end
    end
    local mine = ns.AttOf(myRec, a.key)
    list[#list + 1] = { title = a.name, quality = 1, icon = mine and "Interface\\RaidFrame\\ReadyCheck-Ready" or "Interface\\RaidFrame\\ReadyCheck-NotReady",
      sub = "Toi : " .. (mine and "|cff00ff00fait|r" or "|cffff4040à faire|r") .. ((myRec.attManual[a.key] ~= nil) and " (coché à la main)" or "") ..
        " · " .. #done .. " personnage(s) niv. 55+ l'ont",
      right = #done .. " / " .. (#done + #missing), onClick = function() ns:ToggleAttManual(a.key) end,
      tipLines = { "|cff00ff00Ont :|r " .. (#done > 0 and table.concat(done, ", ") or "—"), "|cffff4040Manque :|r " .. (#missing > 0 and table.concat(missing, ", ") or "—"),
        "Clic : corriger ton statut à la main (la détection automatique lit tes quêtes et tes objets)." } }
  end
  return list
end

GUILD_TABS.me = function()
  local rec = ns:UpdateMyRecord()
  local g = ns.GuildKey()
  local main = ns.db.mains and ns.db.mains[g]
  local list = {}
  for name, r in pairs(ns:MyChars()) do
    if r.guild == g then
      list[#list + 1] = { title = ns.ShortName(name) .. (name == main and "  |cffffd100(principal)|r" or "  |cff999999(reroll)|r"), titleColor = classColor(r.class),
        icon = classIcon(r.class), sub = string.format("Niv %s · %s · %s · métiers : %d", r.level or "?", r.spec or "", ns.ROLES[r.role or "D"] or "", #(r.profs or {})),
        right = string.format("iLvl %.1f", r.ilvl or 0), right2 = r.t and ("vu le " .. date("%d/%m", r.t)) or "" }
    end
  end
  list[#list + 1] = { title = "Note pour la guilde", quality = 1, icon = "Interface\\Icons\\INV_Misc_Note_02", sub = rec.note and rec.note ~= "" and rec.note or "Aucune (clic pour écrire)",
    onClick = function() editPopup("WFO_GUILD_NOTE", "Ta note pour la guilde (60 caractères) :", function(t) ns:SetMyNote(t); ns:ShowHub("guild") end) end }
  list[#list + 1] = { title = "Rang minimum des officiers", quality = 1, icon = "Interface\\Icons\\INV_Misc_Key_03",
    sub = "Rangs 0 à " .. (ns:GuildDB().officerRank or 1) .. " peuvent créer et annuler les sorties (0 = maître de guilde). Clic pour changer.",
    right = tostring(ns:GuildDB().officerRank or 1), onClick = function() local d = ns:GuildDB(); d.officerRank = ((d.officerRank or 1) + 1) % 4; ns:ShowHub("guild") end }
  return list
end

GUILD_TABS.export = function()
  return nil
end

PAGE_FUNCS.guild = function()
  hub.gtab = hub.gtab or "members"
  local g = ns.GuildKey()
  hub.pageTitle:SetText("Guilde" .. (g and (" · " .. (GetGuildInfo("player") or "")) or ""))
  clearToolbar()
  if not g then
    hub.pageSub:SetText("")
    showText("Tu n'es pas dans une guilde.\n\nL'espace guilde partage automatiquement, entre les membres qui ont l'addon : personnages et rerolls, classes, spés, rôles, iLvl, métiers et recettes, accès (clés, harmonisations), disponibilités et inscriptions aux sorties.")
    return
  end
  local x = 0
  for i, t in ipairs(GTABS) do
    local b = toolButton(i, t[2], #t[2] * 6 + 18, function() hub.gtab = t[1]; hub.query = nil; ns:ShowHub("guild") end, hub.gtab == t[1])
    x = i
  end
  local tab = hub.gtab
  if tab == "events" and ns:IsOfficer() then
    toolButton(x + 1, "+ Nouvelle sortie", 120, function()
      editPopup("WFO_GUILD_EVENT", "Nouvelle sortie : raid, jour, heure, note\nEx. : MC samedi 21h Sur Discord · BWL 19/12 20h30", function(t) ns:GuildCreateEvent(t) end)
    end)
  elseif tab == "me" then
    local rec = ns:UpdateMyRecord()
    toolButton(x + 1, "Tank", 46, function() ns:SetMyRole("T") end, rec.role == "T")
    toolButton(x + 2, "Soin", 46, function() ns:SetMyRole("H") end, rec.role == "H")
    toolButton(x + 3, "DPS", 42, function() ns:SetMyRole("D") end, rec.role == "D")
  end
  if tab == "me" then
    hub.pageSub:SetText("Ta fiche partagée avec la guilde. « Principal » : clic sur le bouton ci-dessous depuis ton personnage principal.")
    toolButton(x + 4, "Principal", 70, function() ns:SetMain(); ns:ShowHub("guild") end)
  else
    hub.pageSub:SetText(({ members = "Joueurs (principal + rerolls), triés par iLvl. Les membres sans l'addon sont en bas.",
      avail = "Clique sur les cases pour indiquer quand tu es disponible. Les chiffres : joueurs disponibles et rôles.",
      events = "Clic sur une sortie : Présent → Peut-être → Absent. Les officiers créent les sorties.",
      crafts = "Tape un objet ou un métier pour savoir qui peut le fabriquer.",
      att = "Clés et harmonisations des personnages niv. 55+. Clic : corriger ton statut.",
      export = "Copie ce texte (Ctrl+C) pour un tableur ou le site compagnon." })[tab] or "")
  end
  if tab == "export" then
    ns:ShowText("Export de la guilde", "Ctrl+C pour copier", ns:GuildExport())
    hub.gtab, tab = "members", "members"
  end
  local list, empty = GUILD_TABS[tab]()
  showRows(list or {}, empty)
end

---------------------------------------------------------------------------
-- Ouverture
---------------------------------------------------------------------------
function ns:ShowHub(page)
  if not hub then hub = build() end
  if page and page ~= hub.page then hub.query = nil end
  hub.page = page or hub.page or "home"
  for _, c in ipairs(hub.cards) do c:Hide() end
  if hub.grid then hub.grid:Hide() end
  if hub.searchBox then hub.searchBox:Hide() end
  hub.scroll:ClearAllPoints()
  hub.scroll:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, -76); hub.scroll:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", -24, 0)
  local profile = self:GetProfile()
  hub.subtitle:SetText(profile.name .. "  ·  " .. (UnitName("player") or ""))
  hub.subtitle:SetTextColor(unpack(skin().muted))
  applySkin()
  if not hub:IsShown() then hub:Show() end
  local ok, err = pcall(PAGE_FUNCS[hub.page])
  if not ok then showText("|cffff4040Erreur :|r " .. tostring(err)) end
end

function ns:ToggleHub()
  if hub and hub:IsShown() then hub:Hide() else self:ShowHub() end
end

function ns:IsHubShown() return hub and hub:IsShown() end

-- Mise à jour de la page affichée (seulement si la fenêtre est ouverte ; « only » = cette page seulement)
function ns:RefreshHub(only)
  if not (hub and hub:IsShown()) then return end
  if only and hub.page ~= only then return end
  self:ShowHub(hub.page)
end

-- Changement de thème : la fenêtre est reconstruite
function ns:RebuildHub()
  local page = hub and hub.page
  if hub then hub:Hide(); hub = nil end
  self:ShowHub(page)
end
