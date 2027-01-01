local _, ns = ...

-- FORGEVER — Tes objectifs dans le journal des quêtes (01/01/2027, demande du joueur : « les ajouter dans quêtes sous
-- "Objectifs FORGEVER" »). Une rubrique de plus sous les quêtes du journal (carte et journal, touche L), dans son style :
-- l'en-tête brun qui se replie, puis chaque objectif et ses étapes. Mêmes clics que le bloc à l'écran (ButsEcran.lua).
--
-- Rien du jeu n'est touché : notre cadre est accroché sous le contenu du journal, sans place dans sa mise en page (pas
-- de layoutIndex : son calcul l'ignore), et aucun script du jeu n'est lancé ni remplacé. On suit seulement sa relecture
-- (hooksecurefunc). Le défilement compte tout seul ce qui dépasse sous le contenu.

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
  for _, s in ipairs(o.steps) do if ns.Fold(s.text or ""):find(q, 1, true) then return true end end
  return false
end

local draw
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

function draw()
  local f = log()
  if not f then return end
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
      local b = S.block(i, pool, sec)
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
  local ok, err = pcall(draw)
  if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
end
-- Le journal ouvert (ou relu par le jeu) : redessiné. Fermé : rien, il le sera à l'ouverture.
local function soon() local f = log(); if f and f.IsVisible and f:IsVisible() then safe() end end

local function start()
  if not hooked and log() and type(QuestLogQuests_Update) == "function" then
    hooked = true
    hooksecurefunc("QuestLogQuests_Update", safe)
  end
  safe()
end
G.onChange(soon)
ns.ConfortWhen({ "goals", "goalsLog" }, start)

ns._GoalsLog = { -- (tests)
  draw = safe, sec = function() return sec end, head = function() return head end, pool = pool,
  shown = function() return sec and sec:IsShown() and shown or 0 end,
}
