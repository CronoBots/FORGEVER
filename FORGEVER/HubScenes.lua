-- FORGEVER — « Chaque page a sa scène » (21/12/2026) : les lignes d'une liste posées en cartes côte à côte.
-- Une ligne porte « cell » (nombre de cartes par rangée) et « cellH » (hauteur) ; la liste (Hub.lua) la place, et ce
-- fichier la dessine : une carte d'objet, ou le portrait d'un membre de la guilde (« who »). Clics, infobulles,
-- recherche et défilement restent ceux de la liste.
local _, ns = ...
ns.DeferModule("any", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local GAP = 10
ns._CELL_GAP = GAP
local DRESS_ALT = { Gnome = "Dwarf", Troll = "Orc", Goblin = "Orc", Worgen = "Human", Skyborne = "NightElf" }
-- Décor de la race : la cabine d'essayage du jeu (sa plus grande image, 256 × 255), rognée à la forme de la carte
local function raceArt(tex, race, w, h)
  local function load(n) return tex:SetTexture("Interface\\DressUpFrame\\DressUpBackground-" .. n .. "1") ~= false end
  if not load(race) and not load(DRESS_ALT[race] or "Human") then return false end
  local k = math.min(1, h / w)
  pcall(tex.SetTexCoord, tex, 0, 1, 0.5 - k / 2, 0.5 + k / 2)
  return true
end

local function build(r)
  local c = CreateFrame("Frame", nil, r)
  c:SetAllPoints(r)
  c.plate = c:CreateTexture(nil, "BACKGROUND", nil, 0); c.plate:SetAllPoints(); c.plate:SetTexture(WHITE)
  c.art = c:CreateTexture(nil, "BACKGROUND", nil, 1); c.art:SetPoint("TOPLEFT", 1, -1); c.art:SetPoint("BOTTOMRIGHT", -1, 1)
  c.tint = c:CreateTexture(nil, "BACKGROUND", nil, 2); c.tint:SetAllPoints(c.art); c.tint:SetTexture(WHITE)
  c.fade = c:CreateTexture(nil, "BACKGROUND", nil, 3); c.fade:SetPoint("BOTTOMLEFT", 1, 1); c.fade:SetPoint("BOTTOMRIGHT", -1, 1); c.fade:SetTexture(WHITE)
  c.edge, c.edges, c.extra = false, {}, {}
  for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = c:CreateTexture(nil, "OVERLAY", nil, 6); t:SetTexture(WHITE); t:SetPoint(p[1]); t:SetPoint(p[2])
    if i <= 2 then t:SetHeight(1) else t:SetWidth(1) end
    c.edges[i] = t
  end
  -- Objet : icône, nom sur toute la largeur, provenance, gain en bas à droite
  c.ib = c:CreateTexture(nil, "ARTWORK", nil, 1); c.ib:SetTexture(WHITE); c.ib:SetSize(42, 42); c.ib:SetPoint("TOPLEFT", 10, -10)
  c.ic = c:CreateTexture(nil, "ARTWORK", nil, 2); c.ic:SetSize(38, 38); c.ic:SetPoint("CENTER", c.ib, "CENTER"); c.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  c.star = c:CreateTexture(nil, "OVERLAY", nil, 3); c.star:SetTexture(MEDIA .. "circle"); c.star:SetSize(9, 9); c.star:SetPoint("TOPLEFT", c.ib, "TOPLEFT", -3, 3)
  -- Membre : portrait rond cerclé de la couleur de sa classe
  c.ring = c:CreateTexture(nil, "ARTWORK", nil, 1); c.ring:SetTexture(MEDIA .. "circle"); c.ring:SetSize(82, 82); c.ring:SetPoint("TOP", 0, -20)
  c.face = c:CreateTexture(nil, "ARTWORK", nil, 2); c.face:SetSize(76, 76); c.face:SetPoint("CENTER", c.ring, "CENTER")
  pcall(c.face.SetMask, c.face, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
  c.badgeBg = c:CreateTexture(nil, "ARTWORK", nil, 3); c.badgeBg:SetTexture(MEDIA .. "circle"); c.badgeBg:SetSize(28, 28); c.badgeBg:SetPoint("CENTER", c.ring, "BOTTOMRIGHT", -10, 12)
  c.badge = c:CreateTexture(nil, "ARTWORK", nil, 4); c.badge:SetSize(24, 24); c.badge:SetPoint("CENTER", c.badgeBg, "CENTER")
  pcall(c.badge.SetMask, c.badge, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
  c.dot = c:CreateTexture(nil, "OVERLAY", nil, 2); c.dot:SetTexture("Interface\\COMMON\\Indicator-Green"); c.dot:SetSize(16, 16); c.dot:SetPoint("TOPLEFT", 7, -7)
  c.mark = c:CreateTexture(nil, "OVERLAY", nil, 2); c.mark:SetSize(14, 14)
  c.mark2 = c:CreateTexture(nil, "OVERLAY", nil, 2); c.mark2:SetSize(14, 14)
  c.name = text(c, "GameFontNormal", 14, "bold"); c.name:SetWordWrap(false)
  c.sub = text(c, "GameFontHighlightSmall", 11); c.sub:SetWordWrap(false)
  c.foot = text(c, "GameFontHighlightSmall", 11, "medium"); c.foot:SetWordWrap(false)
  c.val = text(c, "GameFontHighlight", 14, "bold")
  for _, t in ipairs({ c.name, c.sub, c.foot, c.val }) do pcall(t.SetShadowOffset, t, 1, -1); pcall(t.SetShadowColor, t, 0, 0, 0, 1) end
  return c
end

-- Contour : la carte choisie ou survolée prend la couleur du thème
local function paint(r, sel)
  local c = rawget(r, "cardF")
  if not c then return end
  local col = (sel or r.hover) and accent() or (c.edge or skin().border)
  for _, t in ipairs(c.edges) do t:SetVertexColor(col[1], col[2], col[3], (sel or r.hover) and 1 or 0.7) end
end
ns._PaintCard = paint

local BASE = { "icon", "iconBorder", "name", "sub", "right", "right2", "sep", "bar", "star", "mark", "mark2", "dot", "dotRing", "sel", "artBg", "switch" }
local ITEM, WHO = { "ib", "ic" }, { "ring", "face" }
local function drawItem(c, r, d, w)
  for _, k in ipairs(WHO) do c[k]:Hide() end
  for _, k in ipairs(ITEM) do c[k]:Show() end
  c.badge:Hide(); c.badgeBg:Hide(); c.dot:Hide(); c.mark:Hide(); c.mark2:Hide(); c.art:Hide(); c.fade:Hide(); c.tint:Hide()
  local s = skin()
  c.plate:SetVertexColor(rgb(ns._Tones().row))
  c.ic:SetTexture(d.icon or itemIcon(d.id, d.link))
  local br, bg, bb = r.iconBorder:GetVertexColor()
  if ns.isNum(br) and ns.isNum(bg) and ns.isNum(bb) then c.ib:SetVertexColor(br, bg, bb, 1) end
  c.star:SetShown(r.star:IsShown()); c.star:SetVertexColor(rgb(accent()))
  c.edge = false
  for _, t in ipairs({ c.name, c.sub, c.foot, c.val }) do t:ClearAllPoints() end
  c.name:SetJustifyH("LEFT"); c.sub:SetJustifyH("LEFT"); c.foot:SetJustifyH("LEFT"); c.val:SetJustifyH("RIGHT")
  c.name:SetPoint("TOPLEFT", c.ib, "TOPRIGHT", 10, -1); c.name:SetWidth(w - 72)
  c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -4); c.sub:SetWidth(w - 72)
  c.val:SetPoint("BOTTOMRIGHT", -12, 9)
  c.foot:SetPoint("BOTTOMLEFT", 62, 10); c.foot:SetWidth(w - 150)
  ns.SetShownText(c.name, r.name:GetText() or ""); c.name:SetTextColor(r.name:GetTextColor())
  ns.SetShownText(c.sub, r.sub:GetText() or ""); c.sub:SetTextColor(rgb(s.muted))
  ns.SetShownText(c.val, r.right:GetText() or ""); c.val:SetTextColor(r.right:GetTextColor())
  ns.SetShownText(c.foot, r.right2:GetText() or ""); c.foot:SetTextColor(rgb(s.muted))
end
local function drawWho(c, r, d, w, h)
  local m, s = d.who, skin()
  for _, k in ipairs(ITEM) do c[k]:Hide() end
  for _, k in ipairs(WHO) do c[k]:Show() end
  c.star:Hide()
  local col = d.titleColor or { 1, 1, 1 }
  c.plate:SetVertexColor(col[1] * 0.16, col[2] * 0.16, col[3] * 0.16, 1)
  -- Décor de sa race, teinté par la couleur de sa classe ; hors ligne : éteint
  local art = ns.isStr(m.race) and raceArt(c.art, m.race, w, h)
  c.art:SetShown(art and true or false); c.art:SetAlpha(d.offline and 0.3 or 0.85)
  pcall(c.art.SetDesaturated, c.art, d.offline and true or false)
  c.tint:SetVertexColor(col[1], col[2], col[3], d.offline and 0.04 or 0.10); c.tint:Show()
  c.fade:SetHeight(math.floor(h * 0.62)); c.fade:Show()
  if not (CreateColor and pcall(c.fade.SetGradient, c.fade, "VERTICAL", CreateColor(0.03, 0.04, 0.09, 0.98), CreateColor(0.03, 0.04, 0.09, 0))) then c.fade:SetVertexColor(0.03, 0.04, 0.09, 0.7) end
  local on = d.offline and 0.45 or 1
  c.ring:SetVertexColor(col[1], col[2], col[3], on)
  local atlas = ns.isStr(m.race) and GetRaceAtlas and select(2, pcall(GetRaceAtlas, m.race:lower(), m.sex == 3 and "female" or "male"))
  local okA = ns.isStr(atlas) and pcall(c.face.SetAtlas, c.face, atlas)
  if not okA then c.face:SetTexture(d.icon); pcall(c.face.SetTexCoord, c.face, 0.08, 0.92, 0.08, 0.92) end
  c.face:SetAlpha(d.offline and 0.6 or 1); pcall(c.face.SetDesaturated, c.face, d.offline and true or false)
  -- (portrait de race : l'icône de sa spé en médaillon ; sinon elle est déjà le portrait)
  c.badge:SetShown(okA and true or false); c.badgeBg:SetShown(okA and true or false)
  if okA then
    c.badge:SetTexture(d.icon); pcall(c.badge.SetTexCoord, c.badge, 0.08, 0.92, 0.08, 0.92); c.badge:SetAlpha(on)
    c.badgeBg:SetVertexColor(0.04, 0.05, 0.1, 1)
  end
  c.dot:SetShown(d.online and true or false)
  local x = d.online and 25 or 9
  for _, p in ipairs({ { c.mark, d.mark }, { c.mark2, d.mark2 } }) do
    p[1]:SetShown(p[2] and true or false)
    if p[2] then p[1]:SetTexture(p[2]); p[1]:ClearAllPoints(); p[1]:SetPoint("TOPLEFT", x, -8); x = x + 18 end
  end
  c.edge = { col[1] * 0.45, col[2] * 0.45, col[3] * 0.45 }
  for _, t in ipairs({ c.name, c.sub, c.foot, c.val }) do t:ClearAllPoints() end
  for _, t in ipairs({ c.name, c.sub, c.foot }) do t:SetJustifyH("CENTER"); t:SetWidth(w - 16) end
  c.name:SetPoint("BOTTOM", 0, 48); c.sub:SetPoint("BOTTOM", 0, 30); c.foot:SetPoint("BOTTOM", 0, 13)
  c.val:SetPoint("TOPRIGHT", -9, -8); c.val:SetJustifyH("RIGHT")
  ns.SetShownText(c.name, d.title or ""); c.name:SetTextColor(col[1], col[2], col[3], d.offline and 0.75 or 1)
  c.sub:SetText(m.line or ""); c.sub:SetTextColor(rgb(s.text)); c.sub:SetAlpha(d.offline and 0.65 or 1)
  ns.SetShownText(c.foot, m.foot or ""); c.foot:SetTextColor(rgb(s.muted))
  c.val:SetText(m.ilvl or ""); c.val:SetTextColor(rgb(accent()))
end

-- Dessine la ligne en carte, ou remet une ligne ordinaire (les lignes servent à toutes les pages)
function ns._Card(r, d)
  local c = rawget(r, "cardF")
  if c then for _, t in ipairs(c.extra) do t:Hide() end end -- (dessins propres à une page : d.draw)
  if not d.cell then
    if c and c:IsShown() then
      c:Hide(); c.edge = false
      r.iconHit:ClearAllPoints(); r.iconHit:SetAllPoints(r.iconBorder)
      r.iconHit:SetFrameLevel((r:GetFrameLevel() or 1) + 1)
    end
    return
  end
  if not c then c = build(r); r.cardF = c end
  local w, h = r:GetWidth(), r:GetHeight()
  w = (ns.isNum(w) and w > 0) and w or 250
  h = (ns.isNum(h) and h > 0) and h or (d.cellH or 80)
  if d.draw then
    for _, k in ipairs({ "ib", "ic", "star", "ring", "face", "badge", "badgeBg", "dot", "mark", "mark2", "art", "fade", "tint" }) do c[k]:Hide() end
    c.edge = false
    d.draw(c, r, d, w, h)
  elseif d.who then drawWho(c, r, d, w, h) else drawItem(c, r, d, w) end
  for _, k in ipairs(BASE) do local x = r[k]; if type(x) == "table" and x.Hide then x:Hide() end end
  r.bg:SetShown(false)
  c:SetFrameLevel((r:GetFrameLevel() or 1) + 1)
  if d.who or d.draw then r.iconHit:Hide() else
    r.iconHit:ClearAllPoints(); r.iconHit:SetAllPoints(c.ib); r.iconHit:SetFrameLevel((r:GetFrameLevel() or 1) + 3)
  end
  c:Show()
end

-- Toute une liste d'objets en cartes, n par rangée
function ns._AsCards(list, n, h)
  for _, d in ipairs(list) do if not d.header and (d.id or d.link) then d.cell, d.cellH = n or 3, h or 78 end end
  return list
end
end)
