local _, ns = ...

-- FORGEVER — Tes objectifs à l'écran, sous les quêtes du jeu (31/12/2026, moteur : Buts.lua).
-- Un bloc « Objectifs » posé juste sous la liste de quêtes du jeu, dans son style : un titre et son trait, puis chaque
-- objectif avec son icône ronde, son nom et ses étapes « - texte : 2/5 ». L'étape en cours est blanche, celles déjà
-- faites sont grises et cochées.
--   · clic : la flèche et le chemin mènent à l'étape en cours (objectif atteint : il est rangé) ;
--   · clic droit : sa fiche dans la fenêtre FORGEVER ;
--   · Maj + clic, ou la petite croix à droite de son nom : ne plus le suivre.
-- On ne touche pas à la liste du jeu : notre cadre est à part, placé d'après la place qu'elle occupe à l'écran (relue
-- deux fois par seconde, seulement quand il y a un objectif). Sans liste du jeu à l'écran, il prend sa place.

local G = ns.Goals
if not G then return end

local DOT = "Interface\\AddOns\\FORGEVER\\Media\\circle"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12:12:0:0|t "
local GAP, HEAD_H, ICON, LEFT, PAD = 10, 26, 20, 30, 6 -- sous la liste du jeu ; titre ; icône ; retrait du texte ; entre objectifs
local W_MIN, W_MAX = 220, 300
local WHERE = { 0.55, 0.72, 0.95 }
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
-- (vraiment à l'écran : un cadre « montré » dont un parent est caché ne compte pas)
local function seen(f)
  if type(f) ~= "table" then return false end
  local v = ask(f.IsVisible, f)
  if v == nil then v = ask(f.IsShown, f) end
  return v and true or false
end
local function take(f)
  if type(f) ~= "table" or not seen(f) then return end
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
local last = {} -- (le dernier coin où la liste du jeu était vraiment à l'écran)
local firstH = 70 -- (hauteur du premier objectif, au dernier dessin)
-- Le bas à ne pas franchir, dans les unités du bloc : au-dessus des boutons du bas de l'écran (sacs, menu) qui sont sur
-- sa largeur
local function floorOf(left, width, k)
  local low1 = 40
  local half = (num(meth(UIParent, "GetHeight")) or 768) / 2
  for _, name in ipairs({ "BagsBar", "MicroMenuContainer", "MicroButtonAndBagsBar" }) do
    local f = _G[name]
    if type(f) == "table" and seen(f) then
      local s = (num(meth(f, "GetEffectiveScale")) or 1) / (num(meth(UIParent, "GetEffectiveScale")) or 1)
      local l, r, t = num(meth(f, "GetLeft")), num(meth(f, "GetRight")), num(meth(f, "GetTop"))
      if l and r and t and r > l and t * s < half and l * s < (left + width) * k and r * s > left * k then low1 = math.max(low1, t * s / k + 8) end
    end
  end
  return low1
end
local function spot()
  local T = _G.ObjectiveTrackerFrame
  local ui = num(meth(UIParent, "GetEffectiveScale")) or 1
  local left, top, width, scale, strata, how
  -- (liste du jeu rangée à une taille minuscule, ou rendue transparente, par une autre interface : comme absente)
  local tiny = type(T) == "table" and (num(meth(T, "GetEffectiveScale")) or ui) / ui
  local clear = type(T) == "table" and num(meth(T, "GetEffectiveAlpha"))
  if type(T) == "table" and tiny >= 0.05 and not (clear and clear < 0.05) then
    left, top, width = num(meth(T, "GetLeft")), num(meth(T, "GetTop")), num(meth(T, "GetWidth"))
    scale = (num(meth(T, "GetEffectiveScale")) or ui) / ui
    strata = meth(T, "GetFrameStrata")
    how = "vide"
    if seen(T) then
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
      if left and top then
        last.left, last.top, last.width, last.scale = left, top, width, scale
        local w = math.max(W_MIN, math.min(W_MAX, width or 240))
        local start = low and low <= top and low - GAP or top
        -- Liste du jeu pleine jusqu'en bas : pas la place d'un objectif entier dessous, le bloc se met à sa gauche
        if start - floorOf(left, w, scale) < HEAD_H + 4 + firstH + 16 and left - w - 24 >= 0 then left, how = left - w - 24, "à gauche"
        else top = start end
      end
    end
  end
  if not (left and top) and last.left then left, top, width, scale, how = last.left, last.top, last.width, last.scale, "dernier coin" end
  if not (left and top) then
    -- Pas de liste du jeu : sous la minicarte, contre le bord droit
    local M = _G.MinimapCluster
    local right, bottom = num(meth(M, "GetRight")), num(meth(M, "GetBottom"))
    local k = (num(meth(M, "GetEffectiveScale")) or ui) / ui -- (la minicarte a sa propre taille)
    right, bottom = right and right * k, bottom and bottom * k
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
    if ns.isStr(cur.tip) and cur.tip ~= "" then GameTooltip:AddLine(cur.tip, 0.75, 0.75, 0.75, true) end
    GameTooltip:AddLine(" ")
  end
  if g.done then
    GameTooltip:AddLine(L("Objectif atteint", "Goal reached"), 0.3, 1, 0.4)
  end
  if self.hints then self.hints(g) -- (le journal des quêtes a ses propres clics)
  elseif g.done then GameTooltip:AddLine(L("Clic : le ranger", "Click: put it away"), 0.6, 0.6, 0.6)
  else
    local s = ns:IsAHOpen() and G.toBuy(g)
    if s then GameTooltip:AddLine(string.format(L("Clic : chercher « %s » dans l'hôtel des ventes", "Click: search for “%s” in the auction house"), (G.itemName(s.item))), 0.6, 0.6, 0.6, true)
    elseif o.at then GameTooltip:AddLine(string.format(L("Clic : m'y emmener (%s)", "Click: take me there (%s)"), o.at.label or o.title or ""), 0.6, 0.6, 0.6, true) end
    GameTooltip:AddLine(L("Clic droit : sa page, étape par étape", "Right-click: its page, step by step"), 0.6, 0.6, 0.6)
    GameTooltip:AddLine(L("Croix, ou Maj + clic : ne plus suivre", "Cross, or Shift-click: stop tracking"), 0.6, 0.6, 0.6)
  end
  GameTooltip:Show()
end
local redraw
local function plainTitle(g) return tostring(G.steps(g).title or "") end
local function stop(g) if g.done then G.drop(g) else G.trackSay(g, false) end end
local function click(self, button)
  local g = self.goal
  if not g then return end
  GameTooltip:Hide()
  if g.done then stop(g) return end
  if button == "RightButton" then if G.sheet and ns:ConfortOn("goalsSheet") then G.sheet(g) else G.open(g) end return end
  if IsShiftKeyDown and IsShiftKeyDown() then stop(g) return end
  G.go(g)
end
-- (pool, parent : le bloc à l'écran, ou la rubrique du journal des quêtes — ButsJournal.lua)
local function block(i, pool, parent)
  pool = pool or blocks
  local b = pool[i]
  if b then return b end
  b = { lines = {}, place = false }
  b.btn = CreateFrame("Button", nil, parent or win)
  b.btn.hints = false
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
  -- La croix : discrète au repos, franche quand la souris est sur l'objectif
  b.x = CreateFrame("Button", nil, b.btn)
  b.x.over, b.btn.over = false, false
  b.x:SetSize(18, 18); b.x:SetPoint("TOPRIGHT", b.btn, "TOPRIGHT", 0, 0)
  b.x.icon = b.x:CreateTexture(nil, "ARTWORK"); b.x.icon:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up"); b.x.icon:SetSize(12, 12); b.x.icon:SetPoint("CENTER")
  b.x:SetScript("OnClick", function() local g = b.btn.goal; GameTooltip:Hide(); if g then stop(g) end end)
  b.x:SetScript("OnEnter", function(self)
    local g = b.btn.goal
    if not g then return end
    self.over = true; b.btn.over = true; b.btn.paint()
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(g.done and L("Retirer", "Remove") or L("Ne plus suivre", "Stop tracking"), 1, 0.82, 0)
    GameTooltip:AddLine(plainTitle(g), 1, 1, 1, true)
    if G.keeps() and not g.done then GameTooltip:AddLine(L("Il reste dans ton journal de quêtes.", "It stays in your quest log."), 0.6, 0.6, 0.6, true)
    elseif g.kind == "prof" and not g.done then GameTooltip:AddLine(L("Ton plan de métier s'arrête aussi.", "Your profession plan stops too."), 0.6, 0.6, 0.6, true) end
    GameTooltip:Show()
  end)
  b.x:SetScript("OnLeave", function(self) self.over = false; b.btn.over = false; if b.btn.paint then b.btn.paint() end; GameTooltip:Hide() end)
  pool[i] = b
  return b
end
local function line(b, i)
  local l = b.lines[i]
  if l then return l end
  l = b.btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  font(l, "ObjectiveTrackerLineFont", "GameFontHighlight")
  l:SetJustifyH("LEFT"); if l.SetWordWrap then l:SetWordWrap(true) end
  if l.SetIndentedWordWrap then l:SetIndentedWordWrap(true) end -- (la suite d'une ligne trop longue, en retrait sous son texte)
  b.lines[i] = l
  return l
end
local function stepText(s)
  -- (à l'écran « · 33 % » suffit et tient sur une ligne ; l'infobulle dit « 33 % de chance »)
  local t = s.short or s.text or ""
  if s.need and not s.done then t = t .. L(" : ", ": ") .. (s.cur or 0) .. "/" .. s.need .. (s.count and (" " .. s.count) or "") end
  return (s.done and CHECK or "- ") .. t
end

function G.name() return "FORGEVER" end -- (01/01/2027, demande du joueur : « icône et juste indiqué FORGEVER »)
G.LOGO = "Interface\\AddOns\\FORGEVER\\Media\\logo"
-- Dessine un objectif à partir de y (négatif, depuis le haut du cadre) ; rend sa hauteur
local function drawGoal(b, g, y, width, parent, x)
  local o = G.steps(g)
  local lead = G.guided() == g
  b.btn.goal = g
  b.icon:SetTexture(o.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  -- La zone, le donjon ou le raid, juste au-dessus du titre
  local place = ns:ConfortOn("goalsPlace") and G.place(g) or nil
  if place and not b.place then b.place = b.btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.place:SetJustifyH("LEFT"); b.place:SetTextColor(WHERE[1], WHERE[2], WHERE[3]) end
  local top = 3
  if b.place then
    b.place:SetShown(place ~= nil)
    if place then
      b.place:ClearAllPoints(); b.place:SetPoint("TOPLEFT", b.btn, "TOPLEFT", LEFT, -top); b.place:SetWidth(width - LEFT - 20); b.place:SetText(place)
      top = top + textHeight(b.place, 11) + 1
    end
  end
  b.title:ClearAllPoints(); b.title:SetPoint("TOPLEFT", b.btn, "TOPLEFT", LEFT, -top); b.title:SetWidth(width - LEFT - 20)
  b.title:SetText((g.done and CHECK or "") .. (o.title or ""))
  b.btn.paint = function()
    local c = g.done and GOOD or ((b.btn.over or lead) and TITLE_ON or TITLE)
    b.title:SetTextColor(c[1], c[2], c[3])
    b.x.icon:SetAlpha(b.x.over and 1 or b.btn.over and 0.85 or 0.35)
    if lead then b.ring:SetVertexColor(1, 0.82, 0, 1) else b.ring:SetVertexColor(0.55, 0.45, 0.1, b.btn.over and 1 or 0.85) end
  end
  b.btn.paint()
  local h = top + textHeight(b.title, 13) + 2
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
    -- Où aller, sous l'étape en cours ; et ce qui est resté à la banque, toujours dit
    if (o.now == i or s.bank) and not s.done and s.where and not (place and s.where == o.placeName) and (s.bank or ns:ConfortOn("goalsWhere")) then
      n = n + 1
      local w = line(b, n)
      w:ClearAllPoints(); w:SetPoint("TOPLEFT", b.btn, "TOPLEFT", LEFT + 9, -h); w:SetWidth(width - LEFT - 13)
      w:SetText(s.where); w:SetTextColor(WHERE[1], WHERE[2], WHERE[3]); w:Show()
      w.step = false
      h = h + textHeight(w, 12) + 2
    end
  end
  for i = n + 1, #b.lines do b.lines[i]:Hide() end
  h = math.max(h, ICON + 6)
  b.btn:ClearAllPoints(); b.btn:SetPoint("TOPLEFT", parent or win, "TOPLEFT", x or 0, y); b.btn:SetSize(width, h)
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
  head.logo = head:CreateTexture(nil, "OVERLAY"); head.logo:SetTexture(G.LOGO); head.logo:SetSize(20, 20); head.logo:SetPoint("LEFT", 2, 1)
  head.text:SetPoint("LEFT", head.logo, "RIGHT", 7, 0); head.text:SetJustifyH("LEFT")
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
    GameTooltip:AddLine(L("Ce que tu as choisi de suivre, étape par étape. Sur chaque page, le bouton « Suivre comme une quête » ajoute : pièce, donjon, raid, accès, monture, rare, métier, réputation…", "What you chose to track, step by step. On every page, the “Track as a quest” button adds: gear, dungeon, raid, access, mount, rare, profession, reputation…"), 1, 1, 1, true)
    GameTooltip:AddLine(folded() and L("Clic : déplier", "Click: unfold") or L("Clic : replier", "Click: fold"), 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  head:SetScript("OnLeave", function() GameTooltip:Hide() end)
  more = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  more:SetJustifyH("LEFT")
  -- La liste du jeu grandit ou rétrécit (quête prise, objectif coché) : notre place est relue deux fois par seconde
  local wait, walk = 0, 0
  win:SetScript("OnUpdate", function(_, e)
    wait, walk = wait + (e or 0), walk + (e or 0)
    if wait < 0.5 then return end
    wait = 0
    if walk >= 5 then walk = 0; pcall(G.moved) end -- (tu as marché : une autre étape est peut-être plus près)
    local ok, err = pcall(G.screenPlace)
    if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
  end)
end

-- Place et taille ; redessine si la largeur ou la hauteur libre ont changé
local at = {}
function G.screenPlace(force)
  if not (win and win:IsShown()) then return end
  local left, top, width, scale, strata, how = spot()
  local room = top - floorOf(left, width, scale)
  if not force and at.left == left and at.top == top and at.width == width and at.scale == scale and at.room == room then return end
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

-- La proposition de la zone où tu es (FORGEVER_Heritage/Suivi.lua) : une ligne comme un objectif, éteinte, avec sa croix
local ask1
local function drawOffer(o, y, width)
  if not ask1 then
    local b = CreateFrame("Button", nil, win)
    ask1 = b
    b.ring = b:CreateTexture(nil, "ARTWORK"); b.ring:SetTexture(DOT); b.ring:SetSize(ICON + 4, ICON + 4); b.ring:SetPoint("TOPLEFT", 2, 0); b.ring:SetVertexColor(WHERE[1] * 0.7, WHERE[2] * 0.7, WHERE[3] * 0.7, 0.85)
    b.icon = b:CreateTexture(nil, "OVERLAY"); b.icon:SetSize(ICON, ICON); b.icon:SetPoint("CENTER", b.ring, "CENTER"); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if b.CreateMaskTexture and b.icon.AddMaskTexture then
      pcall(function()
        local m = b:CreateMaskTexture()
        m:SetTexture(DOT, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); m:SetAllPoints(b.icon); b.icon:AddMaskTexture(m)
      end)
    end
    b.title = b:CreateFontString(nil, "OVERLAY", "GameFontNormal"); font(b.title, "ObjectiveTrackerLineFont", "GameFontNormal"); b.title:SetJustifyH("LEFT")
    b.title:SetPoint("TOPLEFT", LEFT, -3)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); font(b.text, "ObjectiveTrackerLineFont", "GameFontHighlight"); b.text:SetJustifyH("LEFT")
    b.text:SetTextColor(WHERE[1], WHERE[2], WHERE[3])
    b.x = CreateFrame("Button", nil, b); b.x:SetSize(18, 18); b.x:SetPoint("TOPRIGHT")
    b.x.icon = b.x:CreateTexture(nil, "ARTWORK"); b.x.icon:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up"); b.x.icon:SetSize(12, 12); b.x.icon:SetPoint("CENTER"); b.x.icon:SetAlpha(0.6)
    b:SetScript("OnClick", function(self) GameTooltip:Hide(); self.offer.yes() end)
    b:SetScript("OnEnter", function(self)
      self.title:SetTextColor(TITLE_ON[1], TITLE_ON[2], TITLE_ON[3])
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:SetText(self.offer.title, 1, 0.82, 0)
      GameTooltip:AddLine(L("À découvrir :", "To discover:"), 0.8, 0.8, 0.85)
      for i, n in ipairs(self.offer.left) do if i <= 10 then GameTooltip:AddLine("- " .. n, 1, 1, 1) end end
      if #self.offer.left > 10 then GameTooltip:AddLine(string.format(L("et %d de plus", "and %d more"), #self.offer.left - 10), 0.6, 0.6, 0.6) end
      GameTooltip:AddLine(L("Clic : suivre ces lieux, la flèche passe de l'un à l'autre", "Click: track these places, the arrow goes from one to the next"), 0.6, 0.6, 0.6, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self.title:SetTextColor(TITLE[1], TITLE[2], TITLE[3]); GameTooltip:Hide() end)
    b.x:SetScript("OnClick", function() GameTooltip:Hide(); b.offer.no() end)
    b.x:SetScript("OnEnter", function(self)
      self.icon:SetAlpha(1)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:SetText(L("Non merci", "No thanks"), 1, 0.82, 0)
      GameTooltip:AddLine(L("Plus proposé pour cette zone. Le bouton « Explorer » de la carte reste là.", "Not offered again for this zone. The “Explore” button on the map stays."), 1, 1, 1, true)
      GameTooltip:Show()
    end)
    b.x:SetScript("OnLeave", function(self) self.icon:SetAlpha(0.6); GameTooltip:Hide() end)
  end
  local b = ask1
  b.offer = o
  b.icon:SetTexture(o.icon or "Interface\\Icons\\INV_Misc_Spyglass_03")
  b.title:SetWidth(width - LEFT - 20); b.title:SetText(o.title); b.title:SetTextColor(TITLE[1], TITLE[2], TITLE[3])
  local h = 3 + textHeight(b.title, 13) + 2
  b.text:ClearAllPoints(); b.text:SetPoint("TOPLEFT", LEFT, -h); b.text:SetWidth(width - LEFT - 4); b.text:SetText(o.text)
  h = math.max(h + textHeight(b.text, 12) + 2, ICON + 6)
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", win, "TOPLEFT", 0, y); b:SetSize(width, h); b:Show()
  return h
end

function redraw()
  local list = {}
  for _, g in ipairs(G.on() and G.list() or {}) do if G.visible(g) and not G.isOff(g) then list[#list + 1] = g end end
  local o = G.on() and not folded() and G.offer and G.offer() or nil
  if #list == 0 and not o then
    if win then win:Hide() end
    if ask1 then ask1:Hide() end
    shownGoals = 0
    return
  end
  if not win then make() end
  win:Show()
  G.screenPlace(true)
  local width, room = at.width or 240, at.room or 600
  if o then room = room - 56 end -- (la place de la proposition, sous les objectifs)
  head.text:SetText(G.name())
  head.fold:SetText(folded() and "+" or "–")
  local y, n = -(HEAD_H + 4), 0
  if not folded() then
    for i, g in ipairs(list) do
      -- (plus de place à l'écran : le reste est compté sur une ligne)
      local h = drawGoal(block(n + 1), g, y, width)
      if n > 0 and -y + h + (i < #list and 16 + PAD or 0) > room then break end
      n = n + 1
      if n == 1 then firstH = h end
      y = y - h - PAD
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
  if o then
    local h = drawOffer(o, y, width)
    if n == 0 then firstH = h end
    y = y - h - PAD
  elseif ask1 then ask1:Hide() end
  win:SetHeight(-y)
  shownGoals = n
end
local function safe()
  local ok, err = pcall(redraw)
  if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
end
G.onChange(safe)
G.redraw = safe
ns.ConfortEvent("goals", "PLAYER_ENTERING_WORLD", safe)
ns.ConfortWhen({ "goals", "goalsWhere", "goalsPlace", "goalsLog", "goalsBank" }, safe) -- (journal coupé : ce qu'on n'y suit plus revient à l'écran)

ns._GoalsScreen = { -- (tests)
  redraw = safe, spot = spot, win = function() return win end, head = function() return head end, more = function() return more end,
  block = block, drawGoal = drawGoal,
  offer = function() return ask1 end,
  blocks = blocks, shown = function() return win and win:IsShown() and shownGoals or 0 end, click = click, tip = tip,
}
