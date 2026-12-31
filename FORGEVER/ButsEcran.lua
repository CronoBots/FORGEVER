local _, ns = ...

-- FORGEVER — Tes objectifs à l'écran, sous les quêtes du jeu (31/12/2026, moteur : Buts.lua).
-- Un bloc « Objectifs » posé juste sous la liste de quêtes du jeu, dans son style : un titre et son trait, puis chaque
-- objectif avec son icône ronde, son nom et ses étapes « - texte : 2/5 ». L'étape en cours est blanche, celles déjà
-- faites sont grises et cochées.
--   · clic : la flèche et le chemin mènent à l'étape en cours (objectif atteint : il est rangé) ;
--   · clic droit : sa fiche dans la fenêtre FORGEVER ;
--   · Maj + clic : ne plus le suivre.
-- On ne touche pas à la liste du jeu : notre cadre est à part, placé d'après la place qu'elle occupe à l'écran (relue
-- deux fois par seconde, seulement quand il y a un objectif). Sans liste du jeu à l'écran, il prend sa place.

local G = ns.Goals
if not G then return end

local DOT = "Interface\\AddOns\\FORGEVER\\Media\\circle"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12:0:0|t "
local GAP, HEAD_H, ICON, LEFT, PAD = 10, 26, 20, 30, 6 -- sous la liste du jeu ; titre ; icône ; retrait du texte ; entre objectifs
local W_MIN, W_MAX = 220, 300
local TITLE, TITLE_ON, STEP, STEP_NOW, STEP_DONE, GOOD = { 0.75, 0.61, 0 }, { 1, 0.82, 0 }, { 0.8, 0.8, 0.8 }, { 1, 1, 1 }, { 0.6, 0.6, 0.6 }, { 0.3, 1, 0.4 }

local function L(fr, en) return ns.FrEn(fr, en) end
local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(f, ...)
  if ok then return a, b, c, d end
end
local function meth(o, name, ...) return type(o) == "table" and ask(o[name], o, ...) or nil end
local function folded() return ns.db and ns.db.goalsFolded and true or false end

---------------------------------------------------------------------------
-- La place : sous ce que la liste de quêtes du jeu montre vraiment
---------------------------------------------------------------------------
-- Rend gauche, haut (où commence notre bloc), largeur, échelle et strate, dans les unités de la liste du jeu
local low -- (le plus bas de ce qui est affiché, pendant une lecture)
local function take(f)
  if type(f) ~= "table" or not (meth(f, "IsVisible") or meth(f, "IsShown")) then return end
  local b = num(meth(f, "GetBottom"))
  if b and (not low or b < low) then low = b end
end
local function takeSmall(full, ...)
  -- (les enfants affichés, sauf un fond aussi haut que le cadre)
  for i = 1, select("#", ...) do
    local c = select(i, ...)
    local h = num(meth(c, "GetHeight"))
    if h and (full <= 0 or h < full * 0.9) then take(c) end
  end
end
local function spot()
  local T = _G.ObjectiveTrackerFrame
  local ui = num(meth(UIParent, "GetEffectiveScale")) or 1
  local left, top, width, scale, strata, how
  if type(T) == "table" then
    left, top, width = num(meth(T, "GetLeft")), num(meth(T, "GetTop")), num(meth(T, "GetWidth"))
    scale = (num(meth(T, "GetEffectiveScale")) or ui) / ui
    strata = meth(T, "GetFrameStrata")
    how = "vide"
    if meth(T, "IsVisible") or meth(T, "IsShown") then
      -- Le plus bas de ce qui est affiché : l'en-tête, puis chaque partie (quêtes, hauts faits…)
      low = nil
      take(T.Header)
      if type(T.modules) == "table" then
        for _, m in pairs(T.modules) do take(m) end
        how = "parties"
      elseif T.GetChildren then
        -- (pas de liste des parties : ses enfants)
        takeSmall(num(meth(T, "GetHeight")) or 0, T:GetChildren())
        how = "enfants"
      end
      if low and top and low <= top then top = low - GAP end
    end
  end
  if not (left and top) then
    -- Pas de liste du jeu : sous la minicarte, contre le bord droit
    local M = _G.MinimapCluster
    local right, bottom = num(meth(M, "GetRight")), num(meth(M, "GetBottom"))
    local sw, sh = num(meth(UIParent, "GetWidth")) or 1024, num(meth(UIParent, "GetHeight")) or 768
    width = 240
    left, top = (right or sw - 20) - width, (bottom or sh - 240) - GAP
    scale, how = 1, "minicarte"
  end
  width = math.max(W_MIN, math.min(W_MAX, width or 240))
  return left, top, width, scale or 1, strata, how
end

---------------------------------------------------------------------------
-- Le cadre
---------------------------------------------------------------------------
local win, head, more
local blocks = {} -- un par objectif affiché : { btn, icon, ring, title, lines = { fontstring… } }
local shownGoals = 0

local function font(fs, name, fallback)
  local f = _G[name] or _G[fallback]
  if f and fs.SetFontObject then pcall(fs.SetFontObject, fs, f) end
end
local function textHeight(fs, min)
  local h = num(meth(fs, "GetStringHeight"))
  return math.max(min or 12, h and h > 0 and h < 400 and h or (min or 12))
end
local function tip(self)
  local g = self.goal
  if not g then return end
  local o = G.steps(g)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  local okLink = o.item and GameTooltip.SetHyperlink and pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. o.item)
  if not okLink then GameTooltip:SetText(o.title or "", 1, 0.82, 0) end
  GameTooltip:AddLine(" ")
  -- L'étape du moment, comme l'objectif en cours d'une quête
  local cur = not g.done and o.now and o.steps[o.now]
  if cur and ns.isStr(cur.text) then
    GameTooltip:AddLine(L("À faire maintenant", "To do now"), 1, 0.82, 0)
    GameTooltip:AddLine(cur.text .. (cur.need and (L(" : ", ": ") .. (cur.cur or 0) .. "/" .. cur.need) or ""), 1, 1, 1, true)
    GameTooltip:AddLine(" ")
  end
  if g.done then
    GameTooltip:AddLine(L("Objectif atteint", "Goal reached"), 0.3, 1, 0.4)
    GameTooltip:AddLine(L("Clic : le ranger", "Click: put it away"), 0.6, 0.6, 0.6)
  else
    if o.at then GameTooltip:AddLine(string.format(L("Clic : m'y emmener (%s)", "Click: take me there (%s)"), o.at.label or o.title or ""), 0.6, 0.6, 0.6, true) end
    GameTooltip:AddLine(L("Clic droit : ouvrir sa fiche", "Right-click: open its page"), 0.6, 0.6, 0.6)
    GameTooltip:AddLine(L("Maj + clic : ne plus suivre", "Shift-click: stop tracking"), 0.6, 0.6, 0.6)
  end
  GameTooltip:Show()
end
local redraw
local function click(self, button)
  local g = self.goal
  if not g then return end
  GameTooltip:Hide()
  if g.done then if G.unfollow then G.unfollow(g) else G.remove(g.kind, g.id) end return end
  if button == "RightButton" then G.open(g) return end
  if IsShiftKeyDown and IsShiftKeyDown() then
    local name = G.steps(g).title or ""
    if G.unfollow then G.unfollow(g) else G.remove(g.kind, g.id) end
    ns.Notice(string.format(L("%s : tu ne le suis plus.", "%s: no longer tracked."), name))
    return
  end
  G.go(g)
end
local function block(i)
  local b = blocks[i]
  if b then return b end
  b = { lines = {} }
  b.btn = CreateFrame("Button", nil, win)
  if b.btn.RegisterForClicks then b.btn:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
  b.btn:SetScript("OnClick", click)
  b.btn:SetScript("OnEnter", function(self) self.over = true; if self.paint then self.paint() end; tip(self) end)
  b.btn:SetScript("OnLeave", function(self) self.over = false; if self.paint then self.paint() end; GameTooltip:Hide() end)
  -- L'icône ronde et son anneau (doré vif : l'objectif que la flèche suit)
  b.ring = b.btn:CreateTexture(nil, "ARTWORK"); b.ring:SetTexture(DOT); b.ring:SetSize(ICON + 4, ICON + 4); b.ring:SetPoint("TOPLEFT", 2, 0)
  b.icon = b.btn:CreateTexture(nil, "OVERLAY"); b.icon:SetSize(ICON, ICON); b.icon:SetPoint("CENTER", b.ring, "CENTER")
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  if b.btn.CreateMaskTexture and b.icon.AddMaskTexture then
    pcall(function()
      local m = b.btn:CreateMaskTexture()
      m:SetTexture(DOT, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
      m:SetAllPoints(b.icon)
      b.icon:AddMaskTexture(m)
    end)
  end
  b.title = b.btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  font(b.title, "ObjectiveTrackerLineFont", "GameFontNormal")
  b.title:SetJustifyH("LEFT"); if b.title.SetWordWrap then b.title:SetWordWrap(true) end
  blocks[i] = b
  return b
end
local function line(b, i)
  local l = b.lines[i]
  if l then return l end
  l = b.btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  font(l, "ObjectiveTrackerLineFont", "GameFontHighlight")
  l:SetJustifyH("LEFT"); if l.SetWordWrap then l:SetWordWrap(true) end
  b.lines[i] = l
  return l
end
local function stepText(s)
  local t = s.text or ""
  if s.need and not s.done then t = t .. L(" : ", ": ") .. (s.cur or 0) .. "/" .. s.need .. (s.count and (" " .. s.count) or "") end
  return (s.done and CHECK or "- ") .. t
end

-- Dessine un objectif à partir de y (négatif, depuis le haut du cadre) ; rend sa hauteur
local function drawGoal(b, g, y, width)
  local o = G.steps(g)
  local lead = G.guided() == g
  b.btn.goal = g
  b.icon:SetTexture(o.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  b.title:ClearAllPoints(); b.title:SetPoint("TOPLEFT", b.btn, "TOPLEFT", LEFT, -3); b.title:SetWidth(width - LEFT - 4)
  b.title:SetText((g.done and CHECK or "") .. (o.title or ""))
  b.btn.paint = function()
    local c = g.done and GOOD or ((b.btn.over or lead) and TITLE_ON or TITLE)
    b.title:SetTextColor(c[1], c[2], c[3])
    if lead then b.ring:SetVertexColor(1, 0.82, 0, 1) else b.ring:SetVertexColor(0.55, 0.45, 0.1, b.btn.over and 1 or 0.85) end
  end
  b.btn.paint()
  local h = 3 + textHeight(b.title, 13) + 2
  local n = 0
  for i, s in ipairs(o.steps) do
    n = n + 1
    local l = line(b, n)
    l:ClearAllPoints(); l:SetPoint("TOPLEFT", b.btn, "TOPLEFT", LEFT, -h); l:SetWidth(width - LEFT - 4)
    l:SetText(stepText(s))
    local c = s.done and STEP_DONE or (o.now == i and STEP_NOW or STEP)
    l:SetTextColor(c[1], c[2], c[3])
    l:Show()
    l.step = s -- (tests)
    h = h + textHeight(l, 12) + 2
  end
  for i = n + 1, #b.lines do b.lines[i]:Hide() end
  h = math.max(h, ICON + 6)
  b.btn:ClearAllPoints(); b.btn:SetPoint("TOPLEFT", win, "TOPLEFT", 0, y); b.btn:SetSize(width, h)
  b.btn:Show()
  return h
end

local function make()
  win = CreateFrame("Frame", "FORGEVERObjectifs", UIParent)
  win:SetSize(240, HEAD_H)
  if win.SetClampedToScreen then win:SetClampedToScreen(false) end
  -- L'en-tête, comme celui des quêtes : le mot, son trait, et le bouton pour replier
  head = CreateFrame("Button", nil, win)
  head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT"); head:SetHeight(HEAD_H)
  head.bg = head:CreateTexture(nil, "BACKGROUND")
  head.bg:SetPoint("TOPLEFT", -8, 4); head.bg:SetPoint("BOTTOMRIGHT", 8, -6)
  head.art = ns.GameArt and ns.GameArt(head.bg, "ui-questtracker-secondary-objective-header") or false
  head.rule = head:CreateTexture(nil, "ARTWORK")
  head.rule:SetPoint("BOTTOMLEFT", 2, 2); head.rule:SetPoint("BOTTOMRIGHT", -2, 2); head.rule:SetHeight(1)
  head.rule:SetColorTexture(1, 0.82, 0, 0.45)
  head.rule:SetShown(not head.art) -- (le dessin du jeu a déjà son trait)
  head.text = head:CreateFontString(nil, "OVERLAY", "GameFontNormalMed2")
  font(head.text, "ObjectiveTrackerHeaderFont", "GameFontNormalMed2")
  head.text:SetPoint("LEFT", 6, 1); head.text:SetJustifyH("LEFT")
  head.text:SetTextColor(1, 0.82, 0)
  head.fold = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  head.fold:SetPoint("RIGHT", -6, 1); head.fold:SetTextColor(1, 0.82, 0)
  head:SetScript("OnClick", function()
    if not ns.db then return end
    ns.db.goalsFolded = not folded() or nil
    redraw()
  end)
  head:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(L("Tes objectifs", "Your goals"), 1, 0.82, 0)
    GameTooltip:AddLine(L("Ce que tu veux obtenir ou monter, étape par étape : pièces de ta liste de souhaits, enchantements, métier et réputation suivis.", "What you want to get or raise, step by step: wish list pieces, enchants, the profession and reputation you follow."), 1, 1, 1, true)
    GameTooltip:AddLine(folded() and L("Clic : déplier", "Click: unfold") or L("Clic : replier", "Click: fold"), 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  head:SetScript("OnLeave", function() GameTooltip:Hide() end)
  more = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  more:SetJustifyH("LEFT")
  -- La liste du jeu grandit ou rétrécit (quête prise, objectif coché) : notre place est relue deux fois par seconde
  local wait = 0
  win:SetScript("OnUpdate", function(_, e)
    wait = wait + (e or 0)
    if wait < 0.5 then return end
    wait = 0
    local ok, err = pcall(G.screenPlace)
    if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
  end)
end

-- Place et taille ; redessine si la largeur ou la hauteur libre ont changé
local at = {}
function G.screenPlace(force)
  if not (win and win:IsShown()) then return end
  local left, top, width, scale, strata, how = spot()
  local room = top - 40 -- (jusqu'à 40 pixels du bas de l'écran)
  if not force and at.left == left and at.top == top and at.width == width and at.scale == scale then return end
  local redo = at.width ~= width or math.abs((at.room or -1) - room) > 1
  at.left, at.top, at.width, at.scale, at.room = left, top, width, scale, room
  if win.SetScale and scale > 0 then pcall(win.SetScale, win, scale) end
  if strata and win.SetFrameStrata then pcall(win.SetFrameStrata, win, strata) end
  win:ClearAllPoints()
  win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
  win:SetWidth(width)
  -- (ce que la liste du jeu a répondu, gardé pour vérifier sa place : lu par moi, jamais montré)
  if ns.db then ns.db.goalProbe = { t = time and time() or 0, left = left, top = top, width = width, scale = scale, how = how } end
  if redo and not force then redraw() end
end

function redraw()
  local list = G.on() and G.list() or {}
  if #list == 0 then
    if win then win:Hide() end
    shownGoals = 0
    return
  end
  if not win then make() end
  win:Show()
  G.screenPlace(true)
  local width, room = at.width or 240, at.room or 600
  head.text:SetText(L("Objectifs", "Goals"))
  head.fold:SetText(folded() and "+" or "–")
  local y, n = -(HEAD_H + 4), 0
  if not folded() then
    for i, g in ipairs(list) do
      -- (plus de place à l'écran : le reste est compté sur une ligne)
      if n > 0 and -y + 60 > room then break end
      n = n + 1
      y = y - drawGoal(block(n), g, y, width) - PAD
    end
  end
  for i = n + 1, #blocks do blocks[i].btn:Hide(); blocks[i].btn.goal = nil end
  local left = folded() and 0 or (#list - n)
  if left > 0 then
    more:ClearAllPoints(); more:SetPoint("TOPLEFT", win, "TOPLEFT", LEFT, y)
    more:SetText(string.format(left > 1 and L("+ %d autres objectifs", "+ %d more goals") or L("+ %d autre objectif", "+ %d more goal"), left))
    more:Show()
    y = y - 16
  else more:Hide() end
  if folded() then
    more:ClearAllPoints(); more:SetPoint("TOPLEFT", win, "TOPLEFT", 6, y)
    more:SetText(string.format(#list > 1 and L("%d objectifs suivis", "%d goals tracked") or L("%d objectif suivi", "%d goal tracked"), #list))
    more:Show()
    y = y - 16
  end
  win:SetHeight(-y)
  shownGoals = n
end
local function safe()
  local ok, err = pcall(redraw)
  if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
end
G.onChange(safe)
ns.ConfortEvent("goals", "PLAYER_ENTERING_WORLD", safe)
ns.ConfortWhen("goals", safe)

ns._GoalsScreen = { -- (tests)
  redraw = safe, spot = spot, win = function() return win end, head = function() return head end, more = function() return more end,
  blocks = blocks, shown = function() return win and win:IsShown() and shownGoals or 0 end, click = click, tip = tip,
}
