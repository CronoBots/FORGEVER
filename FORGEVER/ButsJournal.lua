local _, ns = ...

-- FORGEVER — Tes objectifs dans le journal des quêtes (01/01/2027, demande du joueur : « les ajouter dans quêtes sous
-- "Objectifs FORGEVER" »). Une rubrique de plus sous les quêtes du journal (carte et journal, touche L), dans son style :
-- l'en-tête brun qui se replie, puis chaque objectif et ses étapes.
-- Les mêmes gestes que sur une vraie quête : un clic ouvre sa page à la place de la liste (explication, étapes, récompense ;
-- ButsFiche.lua), la case ou Maj + clic la suit ou non, le clic droit donne ses choix.
--
-- Rien du jeu n'est touché : notre cadre est accroché sous le contenu du journal, sans place dans sa mise en page (pas
-- de layoutIndex : son calcul l'ignore), et aucun script du jeu n'est lancé ni remplacé. On suit seulement sa relecture
-- (hooksecurefunc). Le défilement compte tout seul ce qui dépasse sous le contenu. Notre page se pose sur la place exacte de
-- celle du jeu et s'efface dès que le jeu rouvre sa liste ou la page d'une quête.

local G, S = ns.Goals, ns._GoalsScreen
if not (G and S) then return end

local HEAD_X, HEAD_W, HEAD_H, GAP = 9, 289, 22, 8 -- (les mesures d'un en-tête du journal)
local sec, head
local pool, shown = {}, 0
local hooked = false

local function num(v) return ns.isNum(v) and v or nil end
local function folded() return ns.db and ns.db.goalsLogFolded and true or false end
local function log() local f = _G.QuestScrollFrame; return type(f) == "table" and type(f.Contents) == "table" and f or nil end
local function visible(f) return type(f) == "table" and f.IsShown and f:IsShown() and true or false end

-- Ce qui est tapé dans la recherche du journal : le nom ou une étape de l'objectif doit le contenir
local function asked(f)
  local box = f.SearchBox
  local t = type(box) == "table" and box.GetText and box:GetText()
  return ns.isStr(t) and ns.Fold(t):gsub("^%s+", ""):gsub("%s+$", "") or ""
end
local function matches(g, q)
  if q == "" then return true end
  local o = G.steps(g)
  if ns.Fold(o.title or ""):find(q, 1, true) then return true end
  if ns:ConfortOn("goalsPlace") and ns.Fold(G.place(g) or ""):find(q, 1, true) then return true end
  for _, s in ipairs(o.steps) do if ns.Fold(s.text or ""):find(q, 1, true) then return true end end
  return false
end

---------------------------------------------------------------------------
-- La page d'un objectif, dans le journal
---------------------------------------------------------------------------
local draw, sheet
local hookedPage = false
local function click() if PlaySound then pcall(PlaySound, SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or 856) end end
local function details() local Q = _G.QuestMapFrame; local D = type(Q) == "table" and Q.DetailsFrame; return type(D) == "table" and D.GetParent and D or nil end
local function makeSheet(f, D)
  sheet = CreateFrame("Frame", nil, D:GetParent())
  sheet:Hide()
  sheet:SetSize(308, 502)
  sheet:SetPoint("TOPLEFT", D, "TOPLEFT"); sheet:SetPoint("BOTTOMRIGHT", D, "BOTTOMRIGHT")
  sheet:EnableMouse(true)
  G.page.fill(sheet, { w = 307, x = 0, top = 0, bottom = 23, band = 46, buttons = { -3, -2, 105, 103, 105 } })
  -- Le bandeau du haut et son bouton « Retour », le cadre du journal
  local band = CreateFrame("Frame", nil, sheet); band:SetSize(307, 52); band:SetPoint("TOPLEFT")
  band:SetFrameLevel((num(sheet:GetFrameLevel()) or 1) + 5)
  band.bg = band:CreateTexture(nil, "BORDER"); band.bg:SetAllPoints()
  if not ns.GameArt(band.bg, "questlog-reward-top-frame") then band.bg:SetColorTexture(0.17, 0.1, 0.04, 1); band.bg:Show() end
  sheet.back = CreateFrame("Button", nil, band, "UIPanelButtonTemplate"); sheet.back:SetSize(90, 22); sheet.back:SetPoint("LEFT", 11, 4)
  sheet.back:SetText(ns.isStr(_G.BACK) and _G.BACK or ns.FrEn("Retour", "Back"))
  sheet.back:SetScript("OnClick", function() click(); sheet:Hide() end)
  local ok, edge = pcall(CreateFrame, "Frame", nil, sheet, "QuestLogBorderFrameTemplate")
  if ok and edge then
    edge:ClearAllPoints(); edge:SetPoint("TOPLEFT", -3, 4); edge:SetPoint("BOTTOMRIGHT", 3, 17)
    edge:SetFrameLevel((num(sheet:GetFrameLevel()) or 1) + 20)
  end
  sheet.closed = function()
    G.reading = nil
    if sheet:IsShown() then sheet:Hide() end -- (carte fermée ou autre onglet : au retour, la liste)
    if not D:IsShown() and not f:IsShown() then f:Show() end
    if G.mapRefresh then pcall(G.mapRefresh) end
    draw(true)
  end
  if not hookedPage then
    hookedPage = true
    local function away() if sheet:IsShown() then sheet:Hide() end end
    f:HookScript("OnShow", away); D:HookScript("OnShow", away)
  end
end
-- Rend true si la page s'est ouverte dans le journal ; sinon elle s'ouvre dans sa fenêtre
local function openSheet(g)
  local f, D = log(), details()
  local locked = f and InCombatLockdown and InCombatLockdown() and f.IsProtected and f:IsProtected()
  if not (f and D) or locked then if G.sheet then G.sheet(g) end return false end
  if not sheet then makeSheet(f, D) end
  f:Hide()
  G.reading = g
  G.page.open(sheet, g)
  if G.mapRefresh then pcall(G.mapRefresh) end
  return true
end

-- Le menu du clic droit, celui du jeu : les choix d'une quête
local function menu(b, g)
  local M = _G.MenuUtil
  if type(M) ~= "table" or not M.CreateContextMenu then openSheet(g) return end
  local L = ns.FrEn
  M.CreateContextMenu(b, function(_, root)
    root:CreateTitle(tostring(G.steps(g).title or ""))
    if g.done then root:CreateButton(L("Retirer", "Remove"), function() G.drop(g) end) return end
    root:CreateButton(G.isOff(g) and L("Suivre", "Track") or L("Ne plus suivre", "Stop tracking"), function() G.trackSay(g, G.isOff(g)) end)
    if G.steps(g).at then root:CreateButton(L("M'y emmener", "Take me there"), function() G.go(g) end) end
    root:CreateButton(L("Voir sa fiche", "Open its page"), function() G.open(g) end)
    root:CreateButton(L("Abandonner", "Abandon"), function() G.drop(g) end)
  end)
end
local function onClick(self, button)
  local g = self.goal
  if not g then return end
  GameTooltip:Hide(); click()
  if IsShiftKeyDown and IsShiftKeyDown() then if not g.done then G.trackSay(g, G.isOff(g)) end
  elseif button == "RightButton" then menu(self, g)
  else openSheet(g) end
end
local function hints(g)
  GameTooltip:AddLine(ns.FrEn("Clic : sa page (explication, étapes, récompense)", "Click: its page (story, steps, reward)"), 0.6, 0.6, 0.6, true)
  if not g.done then GameTooltip:AddLine(G.isOff(g) and ns.FrEn("Case, ou Maj + clic : le suivre à l'écran", "Box, or Shift-click: track it on screen") or ns.FrEn("Case, ou Maj + clic : ne plus le suivre", "Box, or Shift-click: stop tracking it"), 0.6, 0.6, 0.6, true) end
  GameTooltip:AddLine(ns.FrEn("Clic droit : ses choix", "Right-click: its options"), 0.6, 0.6, 0.6)
end
-- Un objectif de la liste, avec la case « suivi » des quêtes à la place de la croix du bloc à l'écran
local function dress(b)
  if b.check then return b end
  b.x:Hide()
  b.btn:SetScript("OnClick", onClick); b.btn.hints = hints
  local c = CreateFrame("Button", nil, b.btn)
  c:SetSize(14, 14); c:SetPoint("TOPRIGHT", -3, -3)
  if c.SetHitRectInsets then c:SetHitRectInsets(-8, -4, -6, -8) end
  c.box = c:CreateTexture(nil, "BACKGROUND"); c.box:SetPoint("CENTER"); c.box:SetSize(14, 14)
  if not ns.GameArt(c.box, "questlog-icon-ticksquare") then c.box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up"); c.box:SetSize(20, 20); c.box:Show() end
  c.mark = c:CreateTexture(nil, "ARTWORK"); c.mark:SetPoint("CENTER", 1, 1); c.mark:SetSize(17, 14)
  if not ns.GameArt(c.mark, "questlog-icon-checkmark-yellow") then c.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check"); c.mark:SetSize(20, 20) end
  c:SetScript("OnClick", function() local g = b.btn.goal; if g and not g.done then GameTooltip:Hide(); click(); G.trackSay(g, G.isOff(g)) end end)
  c:SetScript("OnEnter", function() local s = b.btn:GetScript("OnEnter"); if s then s(b.btn) end end)
  c:SetScript("OnLeave", function() local s = b.btn:GetScript("OnLeave"); if s then s(b.btn) end end)
  b.check = c
  return b
end

local function make(f)
  sec = CreateFrame("Frame", nil, f.Contents)
  sec:SetSize(HEAD_W + HEAD_X, HEAD_H)
  head = CreateFrame("Button", nil, sec)
  head:SetPoint("TOPLEFT", HEAD_X, 0); head:SetSize(HEAD_W, HEAD_H)
  head.bg = head:CreateTexture(nil, "BACKGROUND"); head.bg:SetAllPoints()
  if not (ns.GameArt and ns.GameArt(head.bg, "common-button-list-collapseExpand")) then
    head.bg:SetColorTexture(0.2, 0.11, 0.05, 0.9); head.bg:Show()
  end
  head.text = head:CreateFontString(nil, "OVERLAY", _G.Game15Font_Shadow and "Game15Font_Shadow" or "GameFontNormal")
  head.logo = head:CreateTexture(nil, "OVERLAY"); head.logo:SetTexture(G.LOGO); head.logo:SetSize(17, 17); head.logo:SetPoint("LEFT", 6, 0)
  head.text:SetPoint("LEFT", head.logo, "RIGHT", 6, 0); head.text:SetJustifyH("LEFT")
  head.icon = head:CreateTexture(nil, "OVERLAY"); head.icon:SetSize(16, 16); head.icon:SetPoint("RIGHT", -6, 0)
  head.sign = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); head.sign:SetPoint("RIGHT", -8, 0)
  head.paint = function(over) -- (gris au repos, blanc sous la souris, comme les en-têtes du journal)
    if over then head.text:SetTextColor(1, 1, 1) else head.text:SetTextColor(0.5, 0.5, 0.5) end
  end
  head.paint(false)
  head:SetScript("OnClick", function()
    if not ns.db then return end
    ns.db.goalsLogFolded = not folded() or nil
    draw()
  end)
  head:SetScript("OnEnter", function(self)
    head.paint(true)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(G.name(), 1, 0.82, 0)
    GameTooltip:AddLine(folded() and ns.FrEn("Clic : déplier", "Click: unfold") or ns.FrEn("Clic : replier", "Click: fold"), 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  head:SetScript("OnLeave", function() head.paint(false); GameTooltip:Hide() end)
end

function draw(listOnly)
  local f = log()
  if not f then return end
  if sheet and sheet:IsShown() and not listOnly then G.page.draw(sheet) end
  local list = {}
  if G.on() and ns:ConfortOn("goalsLog") then
    local q = asked(f)
    for _, g in ipairs(G.list()) do if G.visible(g) and matches(g, q) then list[#list + 1] = g end end
  end
  shown = 0
  if #list == 0 then if sec then sec:Hide() end return end
  if not sec then make(f) end
  -- Sous la dernière quête ; journal vide ou recherche sans résultat : sous la phrase que le jeu écrit alors
  sec:ClearAllPoints()
  if visible(f.EmptyText) then sec:SetPoint("TOPLEFT", f.Contents, "TOPLEFT", 0, -((num(f:GetHeight()) or 454) / 2 - 20))
  elseif visible(f.NoSearchResultsText) then sec:SetPoint("TOPLEFT", f.Contents, "TOPLEFT", 0, -64)
  else sec:SetPoint("TOPLEFT", f.Contents, "BOTTOMLEFT", 0, -GAP) end
  head.text:SetText(G.name())
  local sign = folded() and "common-button-list-plus" or "common-button-list-minus"
  local art = ns.GameArt and ns.GameArt(head.icon, sign)
  -- (à sa vraie taille : le « moins » du jeu est un trait fin ; étiré en carré, il devenait un pavé jaune)
  local ok, info = pcall(function() return C_Texture.GetAtlasInfo(sign) end)
  local w, h = ok and type(info) == "table" and num(info.width), ok and type(info) == "table" and num(info.height)
  if art and w and h and w > 0 and h > 0 then
    local k = math.min(1, 16 / math.max(w, h))
    head.icon:SetSize(w * k, h * k)
    head.icon:ClearAllPoints(); head.icon:SetPoint("CENTER", head, "RIGHT", -14, 0)
  elseif art then head.icon:Hide(); art = nil end
  head.sign:SetText(art and "" or (folded() and "+" or "–"))
  local y = -(HEAD_H + 6)
  if not folded() then
    for i, g in ipairs(list) do
      local b = dress(S.block(i, pool, sec))
      b.check:SetShown(not g.done); b.check.mark:SetShown(not G.isOff(g))
      y = y - S.drawGoal(b, g, y, HEAD_W, sec, HEAD_X) - 6
      shown = i
    end
  end
  for i = shown + 1, #pool do pool[i].btn:Hide(); pool[i].btn.goal = nil end
  sec:SetHeight(-y + 6)
  sec:Show()
  -- (ce que le journal a répondu, gardé pour vérifier le défilement : lu par moi, jamais montré)
  if ns.db then ns.db.goalLogProbe = { t = time and time() or 0, own = -y + 6, log = num(f.Contents:GetHeight()), view = num(f:GetHeight()),
    range = f.GetVerticalScrollRange and num(f:GetVerticalScrollRange()) } end
end
local function safe()
  if sheet and sheet:IsShown() and not (G.on() and ns:ConfortOn("goalsLog")) then sheet:Hide() end
  local ok, err = pcall(draw)
  if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
end
-- Le journal ouvert (ou relu par le jeu) : redessiné. Fermé : rien, il le sera à l'ouverture.
local function soon() local f = log(); if f and f.IsVisible and f:IsVisible() or sheet and sheet:IsShown() then safe() end end

local function start()
  if not hooked and log() and type(QuestLogQuests_Update) == "function" then
    hooked = true
    hooksecurefunc("QuestLogQuests_Update", safe)
  end
  safe()
  if G.mapRefresh then pcall(G.mapRefresh) end
end
G.onChange(soon)
ns.ConfortWhen({ "goals", "goalsLog" }, start)

ns._GoalsLog = { -- (tests)
  draw = safe, sec = function() return sec end, head = function() return head end, pool = pool,
  open = openSheet, sheet = function() return sheet end, click = onClick,
  shown = function() return sec and sec:IsShown() and shown or 0 end,
}
