local _, ns = ...

-- Barre de bijoux : tes deux bijoux portés, un clic pour les utiliser, même en combat ; au survol, ceux de tes sacs, un
-- clic pour en changer. Le jeu interdit de changer de bijou en combat : le choix attend alors la fin du combat.
-- Les deux boutons portés sont sécurisés et réglés une fois pour toutes (« utilise l'emplacement 13 », « 14 »).
-- Rotation (24/12/2026, idée de l'addon « Forever Trinket Menu », licence MIT, voir NOTICE.md ; code écrit pour FORGEVER) :
-- une liste de priorité par personnage (Maj-clic sur un bijou). Hors combat seulement, un emplacement qui porte un bijou
-- de la liste reçoit le premier bijou de la liste qui est prêt. Un bijou hors de la liste n'est jamais touché ; un bijou
-- qui vient de servir reste 30 secondes (son effet) ; un bijou que tu mets toi-même reste jusqu'à ce qu'il ait servi.

ns.ConfortDefine("combat", "Barres d'action", {
  { key = "trinketBar", label = "Barre de bijoux", desc = "Tes deux bijoux à l'écran : clic pour utiliser, survol pour en changer. Coupée au départ ; elle n'apparaît que si tu en as un autre dans tes sacs.", def = false },
  { key = "trinketQueue", parent = "trinketBar", label = "Rotation des bijoux", desc = "Hors combat, quand un bijou de ta liste est en recharge, la barre met à sa place le suivant qui est prêt. Maj-clic sur un bijou pour le mettre dans la liste ou l'en retirer ; un bijou hors de la liste n'est jamais changé.", def = false },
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
local hold = {} -- [emplacement] = bijou mis par toi : la rotation le laisse jusqu'à ce qu'il ait servi
local rotateSoon, toggleQueue, rankOf, queueOn
local bagSeen -- les bijoux des sacs lus pour la rotation, tant que sacs et équipement n'ont pas changé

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
  if ns.CooldownNumbers then ns.CooldownNumbers(b.cd) end
  -- (son rang dans la rotation)
  b.rank = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall"); b.rank:SetPoint("BOTTOMLEFT", 3, 3); b.rank:SetTextColor(1, 0.82, 0)
end
local function badge(b, id)
  local r = id and queueOn() and rankOf(id)
  b.rank:SetText(r and tostring(r) or "")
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
  hold[slot] = x.id
  pcall(C_Item.EquipItemByName, x.link, slot)
end
ns.ConfortEvent("trinketBar", "PLAYER_REGEN_ENABLED", function()
  for _, slot in ipairs(SLOTS) do
    local link = waiting[slot]
    if link then
      waiting[slot] = nil
      hold[slot] = num(tonumber(tostring(link):match("item:(%d+)")))
      pcall(C_Item.EquipItemByName, link, slot)
    end
  end
  rotateSoon()
end)

---------------------------------------------------------------------------
-- Rotation
---------------------------------------------------------------------------
local KEEP = 30 -- secondes : un bijou changé met 30 s à servir, et un bijou qui vient de servir garde son effet ce temps-là
local function queue()
  local c = ns.ConfortChar()
  if type(c.trinketQueue) ~= "table" then c.trinketQueue = {} end
  return c.trinketQueue
end
function queueOn() return ns:ConfortOn("trinketBar") and ns:ConfortOn("trinketQueue") end
function rankOf(id)
  for i, v in ipairs(queue()) do if v == id then return i end end
end
function toggleQueue(id)
  if not (num(id) and queueOn()) then return end
  local q, r = queue(), rankOf(id)
  if r then table.remove(q, r) else q[#q + 1] = id end
  draw(); rotateSoon()
  return not r
end
-- État d'une recharge : « ready » (prêt, ou prêt dans moins de 30 s), « fresh » (vient de servir : on n'y touche pas),
-- « wait » (en recharge pour plus longtemps)
local function state(start, duration, enable)
  start, duration = num(start), num(duration)
  if not (start and duration) then return "fresh" end -- (le jeu ne dit rien : on ne change rien)
  if num(enable) == 0 then return "fresh" end -- (son effet est en cours : la recharge n'a pas commencé)
  if duration <= KEEP or start <= 0 then return "ready" end
  local now = GetTime()
  if now - start < KEEP then return "fresh" end
  return start + duration - now <= KEEP and "ready" or "wait"
end
ns._TrinketState = state -- (tests)
local function wornID(slot) return num(ask(GetInventoryItemID, "player", slot)) end
local function busy()
  if not calm() then return true end
  if ask(UnitIsDeadOrGhost, "player") == true then return true end
  if ask(UnitCastingInfo, "player") ~= nil or ask(UnitChannelInfo, "player") ~= nil then return true end
  return ask(CursorHasItem) == true
end
-- Un changement au plus par passage ; le suivant vient avec l'événement d'équipement
local function rotate()
  if not queueOn() or #queue() == 0 or busy() then return end
  if waiting[13] or waiting[14] then return end
  -- Les emplacements dans la rotation : ceux qui portent un bijou de la liste, pas mis par toi, et qui ne vient pas de servir
  local free, taken = {}, {}
  for _, slot in ipairs(SLOTS) do
    local id = wornID(slot)
    local st = state(ask(GetInventoryItemCooldown, "player", slot))
    if hold[slot] and (hold[slot] ~= id or st ~= "ready") then hold[slot] = nil end -- (parti, ou il a servi)
    if id and rankOf(id) and not hold[slot] and st ~= "fresh" then free[#free + 1] = { slot = slot, id = id, ready = st == "ready" }
    elseif id then taken[id] = true end
  end
  if #free == 0 then return end
  -- Les bijoux prêts de la liste, par rang : ceux de ces emplacements et ceux des sacs (sacs relus seulement s'ils ont changé)
  local bags = {}
  bagSeen = bagSeen or bagTrinkets()
  for _, x in ipairs(bagSeen) do
    if not bags[x.id] and state(ask(C_Container.GetContainerItemCooldown, x.bag, x.slot)) == "ready" then bags[x.id] = x end
  end
  local want = {}
  for _, id in ipairs(queue()) do
    if #want >= #free then break end
    if not taken[id] then
      local here
      for _, f in ipairs(free) do if f.id == id and f.ready then here = true end end
      if here or bags[id] then want[#want + 1] = id end
    end
  end
  local keep = {}
  for _, id in ipairs(want) do for _, f in ipairs(free) do if f.id == id then keep[id] = true end end end
  for _, f in ipairs(free) do
    if not keep[f.id] then
      for _, id in ipairs(want) do
        if not keep[id] and bags[id] then
          bagSeen = nil
          pcall(C_Item.EquipItemByName, bags[id].link, f.slot)
          return id, f.slot
        end
      end
    end
  end
end
ns._TrinketRotate = rotate -- (tests)
local rotating, rotTick = false, nil
function rotateSoon()
  if rotating or not queueOn() then return end
  rotating = true
  C_Timer.After(0.5, function() rotating = false; rotate() end)
end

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
  b:SetScript("OnClick", function(self, btn)
    if not self.x then return end
    if queueOn() and IsShiftKeyDown and IsShiftKeyDown() then toggleQueue(self.x.id) return end
    wear(self.x, btn == "RightButton" and 14 or 13); closeFly()
  end)
  b:SetScript("OnEnter", function(self)
    if not self.x then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if not (GameTooltip.SetBagItem and pcall(GameTooltip.SetBagItem, GameTooltip, self.x.bag, self.x.slot)) then pcall(GameTooltip.SetHyperlink, GameTooltip, self.x.link) end
    ns.TrAdd(GameTooltip, "Clic : à gauche. Clic droit : à droite.", 0.7, 0.72, 0.78)
    if queueOn() then GameTooltip:AddLine(rankOf(self.x.id) and ns.FrEn("Maj-clic : retirer de la rotation.", "Shift-click: remove from the rotation.") or ns.FrEn("Maj-clic : mettre dans la rotation.", "Shift-click: add to the rotation."), 1, 0.82, 0) end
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
      b.x = x; b.icon:SetTexture(x.icon); badge(b, x.id); b:Show()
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
    -- (Maj-clic : la rotation, sans utiliser le bijou ; ce réglage-là se fait hors combat, dans draw)
    b:HookScript("OnClick", function() if queueOn() and IsShiftKeyDown and IsShiftKeyDown() then toggleQueue(wornID(slot)) end end)
    b:SetScript("OnEnter", function(self)
      if bar.moving then return end
      openFly()
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
      if GetInventoryItemLink("player", slot) then pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", slot) end
      ns.TrAdd(GameTooltip, "Clic : utiliser. Glisser : déplacer.", 0.7, 0.72, 0.78)
      local id = wornID(slot)
      if queueOn() and id then GameTooltip:AddLine(rankOf(id) and ns.FrEn("Maj-clic : retirer de la rotation.", "Shift-click: remove from the rotation.") or ns.FrEn("Maj-clic : mettre dans la rotation.", "Shift-click: add to the rotation."), 1, 0.82, 0) end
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
    if calm() then
      b:SetAttribute("type1", worn and "item" or nil) -- (emplacement vide : rien à utiliser)
      b:SetAttribute("shift-type1", queueOn() and "none" or nil) -- (rotation allumée : Maj-clic n'utilise pas le bijou)
    end
    badge(b, wornID(slot))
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
  bagSeen = nil
  draw()
  if soon then return end
  soon = true
  C_Timer.After(0.3, function() soon = false; ns.ConfortCalm("trinketBar", show) end)
end
ns.ConfortEvent("trinketBar", { "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP" }, refresh)
ns.ConfortEvent("trinketBar", "BAG_UPDATE_COOLDOWN", function() draw(); rotateSoon() end)
ns.ConfortEvent("trinketQueue", { "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD", "UNIT_SPELLCAST_STOP", "PLAYER_ALIVE", "PLAYER_UNGHOST" }, function(event, unit)
  if event == "UNIT_SPELLCAST_STOP" and unit ~= "player" then return end
  if event ~= "UNIT_SPELLCAST_STOP" then bagSeen = nil end
  rotateSoon()
end)
-- Une recharge qui finit ne prévient pas : un coup d'œil toutes les cinq secondes, tant que la rotation est allumée
ns.ConfortWhen({ "trinketBar", "trinketQueue" }, function()
  local on = queueOn()
  if on and not rotTick then rotTick = C_Timer.NewTicker(5, function() if #queue() > 0 then rotate() end end)
  elseif not on and rotTick then rotTick:Cancel(); rotTick = nil; hold = {} end
  if bar then refresh() end
end)
ns.ConfortWhen({ "trinketBar", "trinketSize" }, function(on)
  _G["BINDING_NAME_CLICK FORGEVERBijou1:LeftButton"] = ns.FrEn("Utiliser le bijou de gauche", "Use the left trinket")
  _G["BINDING_NAME_CLICK FORGEVERBijou2:LeftButton"] = ns.FrEn("Utiliser le bijou de droite", "Use the right trinket")
  if not on then waiting = {} end
  refresh()
end)
ns._Trinkets = { queue = queue, toggle = function(id) return toggleQueue(id) end, hold = function() return hold end, slots = slots, bar = function() return bar end, fly = function() return fly end, open = openFly, waiting = function() return waiting end } -- (tests)
