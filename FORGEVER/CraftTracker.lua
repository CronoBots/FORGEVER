local ADDON, ns = ...

-- Suivi de la liste de courses à l'écran : petite fenêtre déplaçable avec les composants qui manquent encore, tenue à
-- jour quand tu en ramasses. Ouverte et fermée depuis la page « Liste de courses » ; rien d'autre ne l'affiche.
local W, ROW, TOP, PAD, MAX = 236, 20, 36, 10, 14
local T
local win

local function fs(parent, kind, size)
  local t = ns.TrFS(parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"))
  if T then T.font(t, kind, size) end
  t:SetJustifyH("LEFT"); t:SetWordWrap(false)
  return t
end
local function pos() ns.db.craftTrack = ns.db.craftTrack or {}; return ns.db.craftTrack end

local function row(i)
  local r = win.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, win)
  r:SetSize(W - 2 * PAD, ROW); r:SetPoint("TOPLEFT", PAD, -TOP - (i - 1) * ROW)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(16, 16); r.icon:SetPoint("LEFT", 0, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.num = fs(r, "medium", 11); r.num:SetPoint("RIGHT", 0, 0); r.num:SetJustifyH("RIGHT")
  r.name = fs(r, "regular", 11); r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0); r.name:SetPoint("RIGHT", r.num, "LEFT", -6, 0)
  r:SetScript("OnEnter", function(self)
    if not self.id then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetHyperlink("item:" .. self.id)
    if self.miss and ns.MerchantSlot and ns.MerchantSlot(self.id) then GameTooltip:AddLine(ns.FrEn("Clic : acheter les " .. self.miss .. " qui manquent au marchand", "Click: buy the " .. self.miss .. " missing from the merchant"), 0.75, 0.75, 0.75)
    elseif ns:IsAHOpen() then ns.TrAdd(GameTooltip, "Clic : le chercher à l'hôtel des ventes", 0.75, 0.75, 0.75) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self)
    if not self.id then return end
    if self.miss and ns.MerchantSlot and ns.MerchantSlot(self.id) then ns.MerchantBuy(self.id, self.miss) -- (marchand ouvert qui le vend)
    elseif ns:IsAHOpen() then ns:SearchAH(self.id) end
  end)
  r.id, r.miss = false, false
  win.rows[i] = r
  return r
end

local function create()
  T = ns.Theme
  local f = CreateFrame("Frame", "WFOCraftTracker", UIParent)
  f:SetSize(W, 80); f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true)
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    local d = pos(); d.p, d.rp, d.x, d.y = p, rp, x, y
  end)
  if T then T.shadow(f); f.frame = T.box(f, "BACKGROUND", 8) end
  f.title = fs(f, "bold", 12); f.title:SetPoint("TOPLEFT", PAD, -11); f.title:SetText("Liste de courses")
  -- Clic sur le titre : la page de la liste
  local open = CreateFrame("Button", nil, f); open:SetPoint("TOPLEFT", 4, -4); open:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -32, -TOP + 4)
  open:RegisterForDrag("LeftButton")
  open:SetScript("OnDragStart", function() f:StartMoving() end)
  open:SetScript("OnDragStop", function() f:GetScript("OnDragStop")(f) end)
  open:SetScript("OnClick", function() if ns.OpenCraftList then ns:OpenCraftList() end end)
  open:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); ns.TrAdd(GameTooltip, "Clic : ouvrir la liste · glisser : déplacer", 1, 1, 1); GameTooltip:Show() end)
  open:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local x = CreateFrame("Button", nil, f); x:SetSize(22, 22); x:SetPoint("TOPRIGHT", -6, -6)
  x.t = fs(x, "medium", 15); x.t:SetPoint("CENTER"); x.t:SetText("×")
  x:SetScript("OnClick", function() pos().on = false; f:Hide() end)
  f.foot = fs(f, "regular", 11)
  f.rows = {}
  f.ready = {}
  local p = pos()
  if p.p then f:SetPoint(p.p, UIParent, p.rp or p.p, p.x or 0, p.y or 0) else f:SetPoint("RIGHT", UIParent, "RIGHT", -240, -80) end
  f:Hide()
  return f
end

-- Recettes prêtes (fenêtre du métier ouverte, composants dans tes sacs) : « Fabriquer » une fois, « Tout » pour le nombre
-- de la liste. Un clic = un lancement, comme le bouton du jeu.
local function craftBtn(parent, w)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, 16)
  b.t = fs(b, "medium", 10); b.t:SetPoint("CENTER"); b.t:SetJustifyH("CENTER")
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetColorTexture(0.2, 0.45, 0.2, 0.6)
  b:SetScript("OnClick", function(self)
    if self.spell and not (InCombatLockdown and InCombatLockdown()) and C_TradeSkillUI and C_TradeSkillUI.CraftRecipe then
      pcall(C_TradeSkillUI.CraftRecipe, self.spell, self.n)
    end
  end)
  return b
end
local function readyRow(i)
  win.ready = win.ready or {}
  local r = win.ready[i]
  if r then return r end
  r = CreateFrame("Frame", nil, win); r:SetSize(W - 2 * PAD, ROW)
  r.all = craftBtn(r, 52); r.all:SetPoint("RIGHT", 0, 0)
  r.one = craftBtn(r, 62); r.one:SetPoint("RIGHT", r.all, "LEFT", -4, 0); r.one.t:SetText(ns.FrEn("Fabriquer", "Craft"))
  r.name = fs(r, "regular", 11); r.name:SetPoint("LEFT", 0, 0); r.name:SetPoint("RIGHT", r.one, "LEFT", -6, 0)
  win.ready[i] = r
  return r
end
local function applyScale()
  if win then win:SetScale(math.max(0.6, math.min(1.6, tonumber(ns:Confort("trackScale")) or 1))) end
end
ns.ApplyCraftTrackerScale = applyScale

function ns:CraftTrackerShown() return win and win:IsShown() and true or false end

function ns:UpdateCraftTracker()
  if not (self.db and self.db.craftTrack and self.db.craftTrack.on) then if win then win:Hide() end return end
  local list = self:CraftList()
  if #list == 0 then if win then win:Hide() end return end
  win = win or create()
  local s = T and T.skin() or { bg = { 0, 0, 0 }, border = { 0.3, 0.3, 0.3 }, text = { 1, 1, 1 }, muted = { 0.6, 0.6, 0.6 } }
  local a = T and T.accent() or { 1, 0.82, 0 }
  if win.frame then win.frame:SetColors(s.bg, s.border, 0.95) end
  win.title:SetTextColor(a[1], a[2], a[3])
  local tot = self:CraftListTotals(list)
  local n, shown = 0, 0
  for _, m in ipairs(tot.flat or tot.mats) do -- (un objet une fois, même s'il sert à plusieurs endroits de l'arbre)
    if m.miss > 0 then
      n = n + 1
      if n <= MAX then
        shown = n
        local r = row(n)
        local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local ok, name = pcall(GetInfo, m.id)
        if not (ok and ns.isStr(name)) and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, m.id) end
        local getIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
        local okI, ic = pcall(getIcon or function() end, m.id)
        r.id, r.miss = m.id, m.miss
        r.icon:SetTexture(okI and ic or "Interface\\Icons\\INV_Misc_QuestionMark")
        r.name:SetText(ok and ns.isStr(name) and name or (ns.ITEMS_NAME and ns.ITEMS_NAME[m.id]) or ("objet n° " .. m.id))
        r.name:SetTextColor(s.text[1], s.text[2], s.text[3])
        r.num:SetText((m.have + m.others) .. " / " .. m.need); r.num:SetTextColor(1, 0.42, 0.38)
        r:Show()
      end
    end
  end
  for i = shown + 1, #win.rows do win.rows[i]:Hide() end
  local foot = n == 0 and "Tous les composants sont réunis." or (n > MAX and ("+ " .. (n - MAX) .. " autres")) or ""
  win.foot:ClearAllPoints(); win.foot:SetPoint("TOPLEFT", PAD, -TOP - shown * ROW - 3)
  win.foot:SetText(foot)
  if n == 0 then win.foot:SetTextColor(0.3, 1, 0.4) else win.foot:SetTextColor(s.muted[1], s.muted[2], s.muted[3]) end
  local y = TOP + shown * ROW + (foot ~= "" and 22 or 8)
  -- Recettes de la liste prêtes à fabriquer
  local k = 0
  for _, x in ipairs(list) do
    local e = self:RecipeBySpell(x.s)
    local can = e and ns.TradeSkillOpenFor and ns.TradeSkillOpenFor(e.line) and math.min(x.n, self:RecipeCraftable(e, true)) or 0
    if can > 0 and k < 6 then
      k = k + 1
      local r = readyRow(k)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", PAD, -y - (k - 1) * ROW)
      r.name:SetText(self:RecipeTitle(e)); r.name:SetTextColor(0.3, 1, 0.4)
      r.one.spell, r.one.n = e.spell, 1
      r.all.spell, r.all.n = e.spell, can
      r.all.t:SetText(ns.FrEn("Tout", "All") .. " (" .. can .. ")")
      r:Show()
    end
  end
  for i = k + 1, #(win.ready or {}) do win.ready[i]:Hide() end
  applyScale()
  win:SetHeight(y + k * ROW + (k > 0 and 6 or 0))
  win:Show()
end

function ns:ToggleCraftTracker()
  local d = pos()
  d.on = not self:CraftTrackerShown()
  self:UpdateCraftTracker()
end

-- Sacs, banque ou noms d'objets changés : fenêtre refaite au plus une fois par demi-seconde, seulement si elle est ouverte
local pending = false
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("BAG_UPDATE_DELAYED")
f:RegisterEvent("GET_ITEM_INFO_RECEIVED")
for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE", "TRADE_SKILL_LIST_UPDATE" }) do pcall(f.RegisterEvent, f, e) end -- (boutons « Fabriquer »)
f:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    -- (encore ouverte à la dernière déconnexion : elle revient, une fois les sacs lus)
    C_Timer.After(4, function() ns:UpdateCraftTracker() end)
    return
  end
  if pending or not ns:CraftTrackerShown() then return end
  pending = true
  C_Timer.After(0.5, function() pending = false; if ns:CraftTrackerShown() then ns:UpdateCraftTracker() end end)
end)
