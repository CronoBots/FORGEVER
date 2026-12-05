local ADDON, ns = ...

-- Fenêtre principale : navigation à gauche, pages à droite, listes d'objets avec icône, infobulle et actions.
-- Clic gauche : détail · Maj + clic : lien dans le chat · clic droit : liste de souhaits.

local W, H, NAV_W, ROW_H = 860, 580, 176, 38
local hub
local PAGES = {
  { "home", "Accueil", "Interface\\Icons\\INV_Misc_Book_09" },
  { "gear", "Équipement", "Interface\\Icons\\INV_Chest_Plate06" },
  { "upgrades", "Améliorations", "Interface\\Icons\\Spell_ChargePositive" },
  { "ah", "Hôtel des ventes", "Interface\\Icons\\INV_Misc_Coin_02" },
  { "wish", "Liste de souhaits", "Interface\\Icons\\INV_Misc_Note_01" },
  { "progress", "Progression", "Interface\\Icons\\INV_Misc_PocketWatch_01" },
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
  if d.id then GameTooltip:AddLine("Clic droit : liste de souhaits · Maj + clic : lien dans le chat", 0.5, 0.5, 0.5) end
  GameTooltip:Show()
end
local function rowOnLeave(self)
  if self.SetBackdropBorderColor then self:SetBackdropBorderColor(unpack(skin().border)) end
  GameTooltip:Hide()
end
local function rowOnClick(self, button)
  local d = self.data
  if not d then return end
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
  local c = QCOLOR[q or 1] or QCOLOR[1]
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
  hub.pageSub:SetText("Apparence de la fenêtre. Les autres options (infobulles, sacs, quêtes, alertes…) sont dans Options.")
  clearToolbar()
  toolButton(1, "Thème sombre", 110, function() ns.db.skin = "dark"; ns:RebuildHub() end, (ns.db.skin or "dark") == "dark")
  toolButton(2, "Thème doré", 100, function() ns.db.skin = "gold"; ns:RebuildHub() end, ns.db.skin == "gold")
  toolButton(3, "Couleur de classe", 130, function() ns.db.accent = ns.db.accent == "class" and nil or "class"; ns:RebuildHub() end, ns.db.accent == "class")
  toolButton(4, "Taille −", 70, function() ns.db.hubScale = math.max(0.7, (ns.db.hubScale or 1) - 0.1); hub:SetScale(ns.db.hubScale) end)
  toolButton(5, "Taille +", 70, function() ns.db.hubScale = math.min(1.5, (ns.db.hubScale or 1) + 0.1); hub:SetScale(ns.db.hubScale) end)
  toolButton(6, "Options…", 80, function() ns:OpenOptions() end)
  showText(table.concat({
    "|cffffd100Raccourcis|r",
    "• Bouton de la minimap : clic gauche = cette fenêtre · Maj + clic = améliorations dans le chat · Ctrl + clic = guide · clic droit = options",
    "• Dans les listes : clic droit = liste de souhaits · Maj + clic = lien dans le chat · survol = infobulle de l'objet",
    "• Fiche du personnage : Alt + clic droit sur un emplacement = verrouiller / libérer",
    "• /wfo aide : toutes les commandes",
    " ",
    "|cffffd100Sources des données|r",
    "• Objets, ensembles, enchantements : fichiers du jeu WoW Forever (via WoWSims Forever)",
    "• Poids des stats : " .. (ns.WEIGHTS_SOURCE or ""),
  }, "\n"))
end

---------------------------------------------------------------------------
-- Ouverture
---------------------------------------------------------------------------
function ns:ShowHub(page)
  if not hub then hub = build() end
  hub.page = page or hub.page or "home"
  for _, c in ipairs(hub.cards) do c:Hide() end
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
