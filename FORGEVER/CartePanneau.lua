local ADDON, ns = ...

-- Panneau du bouton FORGEVER sur la carte du monde (27/12/2026, « moyen d'être plus professionnel que ça » : le menu
-- était une seule liste de 38 lignes). Un panneau à l'allure des infobulles du jeu, sur deux colonnes : un titre et une
-- icône par groupe de réglages, une case à cocher par option, l'explication au survol. Les options qui dépendent
-- d'une autre restent à leur place, pâles, tant que l'autre est éteinte : rien ne saute quand on coche.
--   * ns.MapPanel.model() : colonnes → groupes → lignes, sans rien dessiner (tests) ;
--   * ns.MapPanel.toggle(bouton) : ouvre ou ferme le panneau sous le bouton.
-- Les réglages sont ceux de la page « Carte et voyages » (ns.CONFORT_ROWS) : une nouvelle option y arrive toute seule.

local COL_W, ROW_H, HEAD_H, PAD, GAP, TOP, FOOT = 262, 20, 28, 12, 18, 38, 34
local GROUP_ICON = {
  ["Tes quêtes en cours"] = "Interface\\GossipFrame\\AvailableQuestIcon",
  ["Flèche vers ta destination"] = "Interface\\Icons\\Ability_Hunter_Pathfinding",
  ["Voyages"] = "Interface\\Icons\\Ability_Mount_Wyvern_01",
  ["Repères"] = "Interface\\Icons\\INV_Misc_Map_01",
  ["Exploration"] = "Interface\\Icons\\INV_Misc_Spyglass_03",
  ["Rares et coffres"] = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
}
local P = {}
ns.MapPanel = P
local F, anchorBtn

-- Option montrée dans le panneau : un interrupteur de la carte, sauf le bouton lui-même et ce qui ne se règle pas ici
local function listed(r)
  return r.key and not r.kind and r.key ~= "mapButton" and r.menu ~= false and not (r.hide and r.hide())
end
local function groupHeight(g) return HEAD_H + #g.rows * ROW_H end

function P.model()
  local groups = {}
  for _, g in ipairs(ns.CONFORT_ROWS or {}) do
    if g.cat == "carte" then
      local rows = {}
      for _, r in ipairs(g.rows) do
        if listed(r) then
          -- En retrait sous l'option dont elle dépend ; « live » : toutes celles au-dessus sont allumées
          local depth, live, p = 0, true, r.parent
          while p and depth < 4 do
            depth = depth + 1
            if not ns:ConfortOn(p) then live = false end
            p = (ns.ConfortRow(p) or {}).parent
          end
          rows[#rows + 1] = { key = r.key, label = r.label, desc = r.desc, depth = depth, live = live, on = ns:Confort(r.key) and true or false }
        end
      end
      if #rows > 0 then groups[#groups + 1] = { title = g.title, icon = GROUP_ICON[g.title] or "Interface\\Icons\\INV_Misc_Map_01", rows = rows } end
    end
  end
  -- Deux colonnes : le plus grand groupe à droite, les autres à gauche dans leur ordre ; puis les derniers de gauche
  -- passent à droite tant que le panneau y gagne en hauteur
  local big = 1
  for i, g in ipairs(groups) do if #g.rows > #groups[big].rows then big = i end end
  local left, right, h1, h2 = {}, {}, 0, 0
  for i, g in ipairs(groups) do
    if i == big and #groups > 1 then right[#right + 1] = g; h2 = h2 + groupHeight(g) else left[#left + 1] = g; h1 = h1 + groupHeight(g) end
  end
  while #left > 1 do
    local g = left[#left]
    local h = groupHeight(g)
    if math.max(h1 - h, h2 + h) >= math.max(h1, h2) then break end
    table.remove(left); table.insert(right, 2, g)
    h1, h2 = h1 - h, h2 + h
  end
  local cols = { left }
  if #right > 0 then cols[2] = right end
  return cols, math.max(h1, h2)
end

function P.shown() return F ~= nil and F:IsShown() end
function P.close() if F then F:Hide() end end

local function gameText(parent, size)
  local t = ns.GameText and ns.GameText(parent, nil, size)
  if not t then t = parent:CreateFontString(nil, "OVERLAY", "GameTooltipText"); t:SetJustifyH("LEFT"); t:SetWordWrap(false) end
  return t
end

local draw
local function newRow()
  local b = CreateFrame("Button", nil, F)
  b:SetSize(COL_W, ROW_H)
  b.hl = b:CreateTexture(nil, "BACKGROUND"); b.hl:SetAllPoints(); b.hl:SetTexture("Interface\\Buttons\\WHITE8X8"); b.hl:SetVertexColor(1, 1, 1, 0.07); b.hl:Hide()
  b.box = b:CreateTexture(nil, "ARTWORK"); b.box:SetSize(20, 20); b.box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
  b.check = b:CreateTexture(nil, "OVERLAY"); b.check:SetSize(20, 20); b.check:SetPoint("CENTER", b.box); b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
  b.label = gameText(b, 13); b.label:SetPoint("RIGHT", -4, 0)
  b:SetScript("OnEnter", function(self)
    local x = self.x
    if not x then return end
    if x.live then self.hl:Show() end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ns.Tr and ns.Tr(x.label) or x.label, 1, 1, 1)
    if ns.isStr(x.desc) and x.desc ~= "" then GameTooltip:AddLine(ns.Tr and ns.Tr(x.desc) or x.desc, 0.82, 0.82, 0.86, true) end
    if not x.live then
      local up = ns.ConfortRow(x.key) and ns.ConfortRow(ns.ConfortRow(x.key).parent or "")
      if up then GameTooltip:AddLine(ns.FrEn("Allume d'abord : ", "Turn on first: ") .. (ns.Tr and ns.Tr(up.label) or up.label), 1, 0.82, 0.3, true) end
    end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self)
    local x = self.x
    if not (x and x.live) then return end
    ns:SetConfort(x.key, not ns:Confort(x.key))
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
    draw() -- (reste ouvert : on règle souvent plusieurs repères d'affilée)
  end)
  F.rows[#F.rows + 1] = b
  return b
end
local function newHead()
  local h = CreateFrame("Frame", nil, F)
  h:SetSize(COL_W, HEAD_H)
  h.icon = h:CreateTexture(nil, "ARTWORK"); h.icon:SetSize(16, 16); h.icon:SetPoint("BOTTOMLEFT", 2, 6); h.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  h.title = gameText(h, 13); h.title:SetPoint("BOTTOMLEFT", 24, 7); h.title:SetTextColor(1, 0.82, 0)
  h.count = gameText(h, 11); h.count:SetPoint("BOTTOMRIGHT", -4, 7); h.count:SetJustifyH("RIGHT"); h.count:SetTextColor(0.6, 0.62, 0.68)
  h.line = h:CreateTexture(nil, "BORDER"); h.line:SetTexture("Interface\\Buttons\\WHITE8X8"); h.line:SetVertexColor(1, 0.82, 0, 0.22)
  h.line:SetHeight(1); h.line:SetPoint("BOTTOMLEFT", 0, 2); h.line:SetPoint("BOTTOMRIGHT", 0, 2)
  F.heads[#F.heads + 1] = h
  return h
end
local function link(label, run)
  local b = CreateFrame("Button", nil, F)
  b.t = gameText(b, 13); b.t:SetPoint("CENTER"); b.t:SetText(label); b.t:SetTextColor(1, 0.82, 0)
  b:SetSize(math.max(60, (ns.isNum(b.t:GetStringWidth()) and b.t:GetStringWidth() or 200) + 8), 22)
  b:SetScript("OnEnter", function(self) self.t:SetTextColor(1, 1, 1) end)
  b:SetScript("OnLeave", function(self) self.t:SetTextColor(1, 0.82, 0) end)
  b:SetScript("OnClick", run)
  return b
end

local function build()
  local parent = (WorldMapFrame and WorldMapFrame.ScrollContainer) or UIParent
  local ok, f = pcall(CreateFrame, "Frame", "FORGEVERMapPanel", parent, "TooltipBackdropTemplate")
  if not ok or not f then f = CreateFrame("Frame", "FORGEVERMapPanel", parent) end
  F = f
  F.rows, F.heads = {}, {}
  F:SetFrameStrata("DIALOG"); F:SetFrameLevel(520)
  if F.SetClampedToScreen then F:SetClampedToScreen(true) end
  F:EnableMouse(true) -- (un clic dans le panneau ne déplace pas la carte dessous)
  if F.EnableMouseWheel then F:EnableMouseWheel(true); F:SetScript("OnMouseWheel", function() end) end
  if ns.Theme and ns.Theme.hud then ns.Theme.hud(F) end
  F.logo = F:CreateTexture(nil, "ARTWORK"); F.logo:SetSize(20, 20); F.logo:SetPoint("TOPLEFT", PAD, -9)
  F.logo:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Media\\logo")
  F.title = gameText(F, 15); F.title:SetPoint("LEFT", F.logo, "RIGHT", 8, 0); F.title:SetTextColor(1, 0.82, 0)
  F.sub = gameText(F, 12); F.sub:SetPoint("LEFT", F.title, "RIGHT", 10, -1); F.sub:SetTextColor(0.6, 0.62, 0.68)
  F.rule = F:CreateTexture(nil, "BORDER"); F.rule:SetTexture("Interface\\Buttons\\WHITE8X8"); F.rule:SetVertexColor(1, 1, 1, 0.1)
  F.rule:SetHeight(1); F.rule:SetPoint("TOPLEFT", PAD, -TOP + 4); F.rule:SetPoint("TOPRIGHT", -PAD, -TOP + 4)
  F.x = CreateFrame("Button", nil, F); F.x:SetSize(22, 22); F.x:SetPoint("TOPRIGHT", -6, -7)
  F.x.t = gameText(F.x, 16); F.x.t:SetPoint("CENTER"); F.x.t:SetText("×"); F.x.t:SetTextColor(0.8, 0.8, 0.85)
  F.x:SetScript("OnEnter", function(self) self.t:SetTextColor(1, 1, 1) end)
  F.x:SetScript("OnLeave", function(self) self.t:SetTextColor(0.8, 0.8, 0.85) end)
  F.x:SetScript("OnClick", P.close)
  F.foot = F:CreateTexture(nil, "BORDER"); F.foot:SetTexture("Interface\\Buttons\\WHITE8X8"); F.foot:SetVertexColor(1, 1, 1, 0.1)
  F.foot:SetHeight(1); F.foot:SetPoint("BOTTOMLEFT", PAD, FOOT - 4); F.foot:SetPoint("BOTTOMRIGHT", -PAD, FOOT - 4)
  F.all = link("Tous les réglages de la carte…", function() P.close(); ns:ShowSettings("carte") end)
  F.all:SetPoint("BOTTOMRIGHT", -PAD, 6)
  F.fav = link("Recettes favorites à trouver…", function() P.close(); ns:ShowRecipeFavSources() end)
  F.fav:SetPoint("BOTTOMLEFT", PAD, 6)
  F:Hide()
end

draw = function()
  local cols, high = P.model()
  local nRow, nHead, total, lit = 0, 0, 0, 0
  for c, groups in ipairs(cols) do
    local x, y = PAD + (c - 1) * (COL_W + GAP), -TOP
    for _, g in ipairs(groups) do
      nHead = nHead + 1
      local h = F.heads[nHead] or newHead()
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", x, y)
      h.icon:SetTexture(g.icon); h.title:SetText(g.title)
      local on = 0
      for _, r in ipairs(g.rows) do if r.on and r.live then on = on + 1 end end
      h.count:SetText(on .. " / " .. #g.rows)
      total, lit = total + #g.rows, lit + on
      h:Show()
      y = y - HEAD_H
      for _, r in ipairs(g.rows) do
        nRow = nRow + 1
        local b = F.rows[nRow] or newRow()
        b.x = r
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, y)
        b.box:ClearAllPoints(); b.box:SetPoint("LEFT", 2 + r.depth * 16, 0)
        b.label:ClearAllPoints(); b.label:SetPoint("LEFT", b.box, "RIGHT", 4, 0); b.label:SetPoint("RIGHT", -4, 0)
        b.label:SetText(r.label)
        b.check:SetShown(r.on)
        local a = r.live and 1 or 0.4
        b.box:SetAlpha(a); b.check:SetAlpha(a)
        if b.check.SetDesaturated then b.check:SetDesaturated(not r.live) end
        if not r.live then b.label:SetTextColor(0.45, 0.46, 0.5)
        elseif r.on then b.label:SetTextColor(1, 1, 1) else b.label:SetTextColor(0.7, 0.71, 0.76) end
        b:Show()
        y = y - ROW_H
      end
    end
  end
  for i = nRow + 1, #F.rows do F.rows[i].x = false; F.rows[i]:Hide() end
  for i = nHead + 1, #F.heads do F.heads[i]:Hide() end
  F.title:SetText(ns.FrEn("Carte", "Map"))
  F.sub:SetText(string.format(ns.FrEn("%d options allumées sur %d", "%d of %d options on"), lit, total))
  F.fav:SetShown(ns:ConfortOn("lmRecipes") and ns.ShowRecipeFavSources ~= nil)
  F:SetSize(2 * PAD + #cols * COL_W + (#cols - 1) * GAP, TOP + high + FOOT + 4)
end
P.redraw = function() if P.shown() then draw() end end

function P.open(button)
  if not F then build() end
  anchorBtn = button or anchorBtn
  draw()
  F:ClearAllPoints()
  if anchorBtn then F:SetPoint("TOPLEFT", anchorBtn, "BOTTOMLEFT", 0, -4) else F:SetPoint("CENTER") end
  F:Show()
end
function P.toggle(button) if P.shown() then P.close() else P.open(button) end end
P._frame = function() return F end -- (tests)
