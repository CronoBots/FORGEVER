local _, ns = ...

-- Barre de bijoux : tes deux bijoux portés, un clic pour les utiliser, même en combat ; au survol, ceux de tes sacs, un
-- clic pour en changer. Le jeu interdit de changer de bijou en combat : le choix attend alors la fin du combat.
-- Les deux boutons portés sont sécurisés et réglés une fois pour toutes (« utilise l'emplacement 13 », « 14 »).

ns.ConfortDefine("combat", "Barres d'action", {
  { key = "trinketBar", label = "Barre de bijoux", desc = "Tes deux bijoux à l'écran : clic pour utiliser, survol pour en changer. Coupée au départ ; elle n'apparaît que si tu en as un autre dans tes sacs.", def = false },
  { key = "trinketSize", parent = "trinketBar", label = "Sa taille", desc = "Glisse un bijou pour la déplacer, hors combat.", kind = "choice", options = ns.CONFORT_SIZES, def = 100 },
}, 30)

local SLOTS, SIZE, GAP, PER_ROW = { 13, 14 }, 36, 4, 4
local EMPTY = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket"
local num = function(v) return ns.isNum(v) and v or nil end
local str = function(v) return ns.isStr(v) and v ~= "" and v or nil end
local function calm() return not (InCombatLockdown and InCombatLockdown()) end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c = pcall(f, ...)
  if ok then return a, b, c end
end

local bar, fly
local slots = {} -- [13], [14] : boutons sécurisés
local waiting = {} -- [emplacement] = lien choisi pendant le combat

-- Bijoux des sacs que tu peux porter : { id, link, icon, bag, slot, lvl, quality }, les meilleurs d'abord
local function bagTrinkets()
  local out, _, class = {}, UnitClass("player")
  local level = num(UnitLevel("player")) or 60
  ns.ConfortEachBagSlot(function(i, bag, slot)
    local link, id = str(i.hyperlink), num(i.itemID)
    if not (link and id) then return end
    if select(4, C_Item.GetItemInfoInstant(id)) ~= "INVTYPE_TRINKET" then return end
    local d = ns.DBItem(id)
    if d and not ns.ClassCanWear(d, class, level) then return end
    local _, _, _, lvl, req = C_Item.GetItemInfo(link)
    if num(req) and req > level then return end
    out[#out + 1] = { id = id, link = link, icon = i.iconFileID, bag = bag, slot = slot, quality = num(i.quality) or 1, lvl = num(lvl) or d and d.ilvl or 0 }
  end)
  table.sort(out, function(a, b)
    if a.quality ~= b.quality then return a.quality > b.quality end
    if a.lvl ~= b.lvl then return a.lvl > b.lvl end
    return a.id < b.id
  end)
  return out
end
ns._BagTrinkets = bagTrinkets -- (tests)

local function spin(b, start, duration, enable)
  if num(start) and num(duration) and b.cd.SetCooldown then
    b.cd:SetCooldown(start, duration)
    b.icon:SetDesaturated(duration > 0 and num(enable) == 0)
  end
end
-- L'allure d'un bouton de tes barres d'action
local function dress(b, size)
  b:SetSize(size, size)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 2, -2); b.icon:SetPoint("BOTTOMRIGHT", -2, 2); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.frame = b:CreateTexture(nil, "OVERLAY"); b.frame:SetPoint("TOPLEFT", 0, 0); b.frame:SetPoint("BOTTOMRIGHT", 1, -1); b.frame:SetAtlas("UI-HUD-ActionBar-IconFrame")
  b.hover = b:CreateTexture(nil, "HIGHLIGHT"); b.hover:SetAllPoints(b.frame); b.hover:SetAtlas("UI-HUD-ActionBar-IconFrame-Mouseover")
  b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate"); b.cd:SetAllPoints(b.icon)
end

---------------------------------------------------------------------------
-- Changer de bijou
---------------------------------------------------------------------------
local draw
local function wear(x, slot)
  if not calm() then
    waiting[slot] = x.link
    local other = slot == 13 and 14 or 13
    if waiting[other] == x.link then waiting[other] = nil end
    ns.Notice(ns.FrEn("Bijou mis à la fin du combat.", "Trinket will be equipped when combat ends."))
    return draw()
  end
  pcall(C_Item.EquipItemByName, x.link, slot)
end
ns.ConfortEvent("trinketBar", "PLAYER_REGEN_ENABLED", function()
  for _, slot in ipairs(SLOTS) do
    local link = waiting[slot]
    if link then waiting[slot] = nil; pcall(C_Item.EquipItemByName, link, slot) end
  end
end)

---------------------------------------------------------------------------
-- Ceux de tes sacs, au survol. Cette fenêtre n'est pas sécurisée : accrochée à la barre, elle s'ouvre aussi en combat.
---------------------------------------------------------------------------
local function over(f) return f and f:IsShown() and f.IsMouseOver and f:IsMouseOver(6, -6, -6, 6) end
local function closeFly() if fly then fly:Hide() end end
local function flyButton(i)
  local b = CreateFrame("Button", nil, fly)
  b.x = false
  dress(b, SIZE)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function(self, btn) if self.x then wear(self.x, btn == "RightButton" and 14 or 13); closeFly() end end)
  b:SetScript("OnEnter", function(self)
    if not self.x then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if not (GameTooltip.SetBagItem and pcall(GameTooltip.SetBagItem, GameTooltip, self.x.bag, self.x.slot)) then pcall(GameTooltip.SetHyperlink, GameTooltip, self.x.link) end
    ns.TrAdd(GameTooltip, "Clic : à gauche. Clic droit : à droite.", 0.7, 0.72, 0.78)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  fly.b[i] = b
  return b
end
local function openFly()
  local list = bagTrinkets()
  if #list == 0 then return closeFly() end
  if not fly then
    fly = CreateFrame("Frame", "FORGEVERBijouxSacs", UIParent, "TooltipBackdropTemplate")
    if ns.Theme and ns.Theme.panel then ns.Theme.panel(fly) end -- (style Battle.net)
    fly:SetFrameStrata("HIGH"); fly:SetClampedToScreen(true); fly:EnableMouse(true)
    fly.b, fly.t = {}, 0
    fly:SetScript("OnUpdate", function(self, e)
      self.t = self.t + (num(e) or 0)
      if self.t < 0.2 then return end
      self.t = 0
      if not (over(self) or over(slots[13]) or over(slots[14])) then closeFly() end
    end)
  end
  for i = 1, math.max(#list, #fly.b) do
    local x, b = list[i], fly.b[i]
    if x then
      b = b or flyButton(i)
      b.x = x; b.icon:SetTexture(x.icon); b:Show()
      b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", 8 + ((i - 1) % PER_ROW) * (SIZE + GAP), 8 + math.floor((i - 1) / PER_ROW) * (SIZE + GAP))
      spin(b, ask(C_Container.GetContainerItemCooldown, x.bag, x.slot))
    elseif b then b.x = false; b:Hide() end
  end
  local cols, rows = math.min(#list, PER_ROW), math.ceil(#list / PER_ROW)
  fly:SetSize(16 + cols * (SIZE + GAP) - GAP, 16 + rows * (SIZE + GAP) - GAP)
  fly:SetScale(bar:GetScale() or 1)
  local top = num(bar:GetTop())
  fly:ClearAllPoints()
  if top and top > (num(UIParent:GetHeight()) or 768) - 160 then fly:SetPoint("TOP", bar, "BOTTOM", 0, -2) else fly:SetPoint("BOTTOM", bar, "TOP", 0, 2) end
  fly.t = 0; fly:Show()
end

---------------------------------------------------------------------------
-- La barre
---------------------------------------------------------------------------
local function place()
  local p = ns.db.confortPos and ns.db.confortPos.bijoux
  bar:ClearAllPoints()
  if type(p) == "table" and p[1] then bar:SetPoint(p[1], UIParent, p[2] or p[1], p[3] or 0, p[4] or 0) else bar:SetPoint("CENTER", UIParent, "CENTER", -280, -190) end
end
local function dropBar()
  if not (bar and bar.moving) then return end
  bar.moving = false; bar:StopMovingOrSizing()
  local p, _, rp, x, y = bar:GetPoint()
  ns.db.confortPos = ns.db.confortPos or {}
  ns.db.confortPos.bijoux = { p, rp, x, y }
end
ns.ConfortEvent("trinketBar", "PLAYER_REGEN_DISABLED", dropBar) -- (en combat, le jeu ne laisse plus la lâcher)
local function build()
  bar = CreateFrame("Frame", "FORGEVERBijoux", UIParent)
  bar:SetSize(SIZE * 2 + GAP, SIZE); bar:SetFrameStrata("MEDIUM"); bar:SetClampedToScreen(true); bar:SetMovable(true); bar:Hide()
  bar.moving = false
  for i, slot in ipairs(SLOTS) do
    local b = CreateFrame("Button", "FORGEVERBijou" .. i, bar, "SecureActionButtonTemplate")
    dress(b, SIZE); b:SetPoint("LEFT", (i - 1) * (SIZE + GAP), 0)
    b:RegisterForClicks("LeftButtonUp"); b:SetAttribute("useOnKeyDown", false) -- (au relâchement : glisser n'utilise rien)
    b:SetAttribute("type1", "item"); b:SetAttribute("item", tostring(slot))
    b.next = b:CreateTexture(nil, "OVERLAY", nil, 2); b.next:SetSize(18, 18); b.next:SetPoint("TOPRIGHT", 4, 4); b.next:SetTexCoord(0.07, 0.93, 0.07, 0.93); b.next:Hide()
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function() if calm() then closeFly(); GameTooltip:Hide(); bar:StartMoving(); bar.moving = true end end)
    b:SetScript("OnDragStop", function() dropBar() end)
    b:SetScript("OnEnter", function(self)
      if bar.moving then return end
      openFly()
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
      if GetInventoryItemLink("player", slot) then pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", slot) end
      ns.TrAdd(GameTooltip, "Clic : utiliser. Glisser : déplacer.", 0.7, 0.72, 0.78)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    slots[slot] = b
  end
  place()
end
function draw()
  if not bar then return end
  for _, slot in ipairs(SLOTS) do
    local b = slots[slot]
    local worn = ask(GetInventoryItemTexture, "player", slot)
    b.icon:SetTexture(worn or EMPTY)
    if calm() then b:SetAttribute("type1", worn and "item" or nil) end -- (emplacement vide : rien à utiliser)
    spin(b, ask(GetInventoryItemCooldown, "player", slot))
    local link = waiting[slot]
    b.next:SetTexture(link and ask(C_Item.GetItemIconByID, link) or nil); b.next:SetShown(link and true or false)
  end
  if fly and fly:IsShown() then openFly() end
end
-- Montrée, cachée et mise à l'échelle hors combat seulement (ses boutons sont sécurisés)
local function show()
  local on = ns:ConfortOn("trinketBar") and #bagTrinkets() > 0
  if on and not bar then build() end
  if not bar then return end
  if on then bar:SetScale((num(ns:Confort("trinketSize")) or 100) / 100) else closeFly() end
  bar:SetShown(on); draw()
end
local soon = false
local function refresh()
  draw()
  if soon then return end
  soon = true
  C_Timer.After(0.3, function() soon = false; ns.ConfortCalm("trinketBar", show) end)
end
ns.ConfortEvent("trinketBar", { "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP" }, refresh)
ns.ConfortEvent("trinketBar", "BAG_UPDATE_COOLDOWN", function() draw() end)
ns.ConfortWhen({ "trinketBar", "trinketSize" }, function(on)
  _G["BINDING_NAME_CLICK FORGEVERBijou1:LeftButton"] = ns.FrEn("Utiliser le bijou de gauche", "Use the left trinket")
  _G["BINDING_NAME_CLICK FORGEVERBijou2:LeftButton"] = ns.FrEn("Utiliser le bijou de droite", "Use the right trinket")
  if not on then waiting = {} end
  refresh()
end)
ns._Trinkets = { slots = slots, bar = function() return bar end, fly = function() return fly end, open = openFly, waiting = function() return waiting end } -- (tests)
