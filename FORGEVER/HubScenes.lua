-- FORGEVER — « Chaque page a sa scène » (21/12/2026) : les lignes d'une liste posées en cartes côte à côte.
-- Une ligne porte « cell » (nombre de cartes par rangée) et « cellH » (hauteur) ; la liste (Hub.lua) la place, et ce
-- fichier la dessine : le portrait d'un membre de la guilde (« who »), ou le dessin de la page (« draw »). Clics, infobulles,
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
local function drawWho(c, r, d, w, h)
  local m, s = d.who, skin()
  for _, k in ipairs(ITEM) do c[k]:Hide() end
  for _, k in ipairs(WHO) do c[k]:Show() end
  c.star:Hide()
  c.ring:ClearAllPoints(); c.ring:SetSize(82, 82); c.ring:SetPoint("TOP", 0, -20); c.face:SetSize(76, 76) -- (« Mes personnages » les change)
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
    c.name:SetWordWrap(false) -- (une page peut l'écrire sur deux lignes)
    d.draw(c, r, d, w, h)
  else c.name:SetWordWrap(false); drawWho(c, r, d, w, h) end
  for _, k in ipairs(BASE) do local x = r[k]; if type(x) == "table" and x.Hide then x:Hide() end end
  r.bg:SetShown(false)
  c:SetFrameLevel((r:GetFrameLevel() or 1) + 1)
  r.iconHit:Hide()
  c:Show()
end

---------------------------------------------------------------------------
-- « Mes personnages » (23/12/2026) : une carte par personnage (portrait et décor de sa race, trois repères, et en bas la
-- prochaine chose à faire), puis des tuiles pour sa fiche. d.ch : { race, sex, name, sub, foot, big, small, facts = { {
-- nom, valeur, couleur } }, part, task = { icon, title, right, color } }
---------------------------------------------------------------------------
local function charParts(c)
  if rawget(c, "charP") then return c.charP end
  local x = { facts = {}, all = {} }
  -- (créées cachées : une tuile ne s'en sert pas toutes, et une texture neuve est visible — le bandeau du bas, blanc,
  -- couvrait la moitié des tuiles de « Mes personnages », captures du 31/12/2026 ; la carte du personnage les montre elle-même)
  local function keep(t) c.extra[#c.extra + 1] = t; x.all[#x.all + 1] = t; t:Hide(); return t end
  x.strip = keep(c:CreateTexture(nil, "BACKGROUND", nil, 5)); x.strip:SetTexture(WHITE); x.strip:SetPoint("BOTTOMLEFT", 1, 1); x.strip:SetPoint("BOTTOMRIGHT", -1, 1); x.strip:SetHeight(32)
  x.track = keep(c:CreateTexture(nil, "ARTWORK", nil, 1)); x.track:SetTexture(WHITE); x.track:SetHeight(3); x.track:SetPoint("BOTTOMLEFT", 1, 33); x.track:SetPoint("BOTTOMRIGHT", -1, 33)
  x.fill = keep(c:CreateTexture(nil, "ARTWORK", nil, 2)); x.fill:SetTexture(WHITE); x.fill:SetHeight(3); x.fill:SetPoint("BOTTOMLEFT", 1, 33)
  x.icon = keep(c:CreateTexture(nil, "ARTWORK", nil, 3)); x.icon:SetSize(20, 20); x.icon:SetPoint("BOTTOMLEFT", 14, 7); x.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local function line(size, weight) local t = keep(text(c, "GameFontHighlightSmall", size, weight)); t:SetWordWrap(false); t:SetJustifyH("LEFT"); pcall(t.SetShadowOffset, t, 1, -1); pcall(t.SetShadowColor, t, 0, 0, 0, 1); return t end
  x.right = line(12, "medium"); x.right:SetJustifyH("RIGHT"); x.right:SetPoint("BOTTOMRIGHT", -14, 11)
  x.task = line(12, "medium"); x.task:SetPoint("BOTTOMLEFT", 42, 11); x.task:SetPoint("RIGHT", x.right, "LEFT", -10, 0)
  x.small = line(11); x.small:SetJustifyH("RIGHT"); x.small:SetPoint("TOPRIGHT", -14, -34)
  for i = 1, 3 do x.facts[i] = { label = line(11), value = line(13, "medium") } end
  c.charP = x
  return x
end
local function drawChar(c, r, d, w, h)
  local m, s, x = d.ch, skin(), charParts(c)
  local col = d.titleColor or { 1, 1, 1 }
  for _, t in ipairs(x.all) do t:Show() end -- (les siennes seulement : la carte a pu servir à une autre page)
  c.plate:SetVertexColor(col[1] * 0.10, col[2] * 0.10, col[3] * 0.10, 1)
  local art = ns.isStr(m.race) and raceArt(c.art, m.race, w, h)
  c.art:SetShown(art and true or false); c.art:SetAlpha(0.55); pcall(c.art.SetDesaturated, c.art, false)
  -- (décor assombri : tout le texte reste lisible dessus)
  c.tint:SetVertexColor(0.03, 0.04, 0.09, 0.62); c.tint:Show()
  c.ring:ClearAllPoints(); c.ring:SetSize(66, 66); c.ring:SetPoint("TOPLEFT", 14, -12); c.ring:SetVertexColor(col[1], col[2], col[3], 1); c.ring:Show()
  c.face:SetSize(60, 60); c.face:SetAlpha(1); pcall(c.face.SetDesaturated, c.face, false); c.face:Show()
  local atlas = ns.isStr(m.race) and GetRaceAtlas and select(2, pcall(GetRaceAtlas, m.race:lower(), m.sex == 3 and "female" or "male"))
  local okA = ns.isStr(atlas) and pcall(c.face.SetAtlas, c.face, atlas)
  if not okA then c.face:SetTexture(d.icon); pcall(c.face.SetTexCoord, c.face, 0.08, 0.92, 0.08, 0.92) end
  c.badge:SetShown(okA and true or false); c.badgeBg:SetShown(okA and true or false)
  if okA then c.badge:SetTexture(d.icon); pcall(c.badge.SetTexCoord, c.badge, 0.08, 0.92, 0.08, 0.92); c.badge:SetAlpha(1); c.badgeBg:SetVertexColor(0.04, 0.05, 0.1, 1) end
  c.edge = { col[1] * 0.45, col[2] * 0.45, col[3] * 0.45 }
  for _, t in ipairs({ c.name, c.sub, c.foot, c.val }) do t:ClearAllPoints(); t:SetAlpha(1) end
  c.val:SetPoint("TOPRIGHT", -14, -13); c.val:SetJustifyH("RIGHT")
  for i, t in ipairs({ c.name, c.sub, c.foot }) do t:SetJustifyH("LEFT"); t:SetPoint("TOPLEFT", 96, -14 - (i == 1 and 0 or 5 + (i - 1) * 16)); t:SetWidth(w - 96 - 110) end
  ns.SetShownText(c.name, d.title or ""); c.name:SetTextColor(col[1], col[2], col[3], 1)
  ns.SetShownText(c.sub, m.sub or ""); c.sub:SetTextColor(rgb(s.text))
  ns.SetShownText(c.foot, m.foot or ""); c.foot:SetTextColor(rgb(m.footColor or s.muted))
  c.val:SetText(m.big or ""); c.val:SetTextColor(rgb(s.text))
  ns.SetShownText(x.small, m.small or ""); x.small:SetTextColor(rgb(s.muted))
  local fw = (w - 28) / 3
  for i, f in ipairs(x.facts) do
    local e = m.facts[i]
    for k, t in pairs(f) do t:ClearAllPoints(); t:SetPoint("TOPLEFT", 14 + (i - 1) * fw, k == "label" and -90 or -106); t:SetWidth(fw - 10) end
    ns.SetShownText(f.label, e and e[1] or ""); f.label:SetTextColor(rgb(s.muted))
    ns.SetShownText(f.value, e and e[2] or ""); f.value:SetTextColor(rgb(e and e[3] or s.text))
  end
  x.strip:SetVertexColor(0.02, 0.03, 0.07, 0.78)
  for _, t in ipairs({ x.track, x.fill }) do t:ClearAllPoints(); t:SetPoint("BOTTOMLEFT", 1, 33) end
  x.track:SetPoint("BOTTOMRIGHT", -1, 33)
  x.track:SetShown(m.part ~= nil); x.fill:SetShown((m.part or 0) > 0)
  x.track:SetVertexColor(1, 1, 1, 0.08); x.fill:SetVertexColor(rgb(accent()))
  if m.part then x.fill:SetWidth(math.max(2, (w - 2) * math.min(1, m.part))) end
  local k = m.task
  x.icon:SetShown(k ~= nil)
  if k then x.icon:SetTexture(k.icon) end
  ns.SetShownText(x.task, k and k.title or ""); x.task:SetTextColor(rgb(s.text))
  ns.SetShownText(x.right, k and k.right or ""); x.right:SetTextColor(rgb(k and k.color or s.text))
end
ns._DrawChar = drawChar
-- Tuile de sa fiche : image, nom, une ligne, une valeur à droite (d.tileRight, d.tileColor), une barre (d.part)
local function drawTile(c, r, d, w)
  local s = skin()
  local x = charParts(c)
  c.plate:SetVertexColor(rgb(ns._Tones().row))
  local q = d.edgeColor or s.border
  c.ib:ClearAllPoints(); c.ib:SetSize(36, 36); c.ib:SetPoint("LEFT", 8, 0); c.ib:SetVertexColor(q[1], q[2], q[3], 1); c.ib:Show()
  c.ic:SetSize(32, 32); c.ic:SetTexture(d.icon); c.ic:Show()
  for _, t in ipairs({ c.name, c.sub, c.foot, c.val }) do t:ClearAllPoints(); t:SetAlpha(1) end
  c.foot:SetText("")
  c.val:SetPoint("RIGHT", -10, 0); c.val:SetJustifyH("RIGHT")
  ns.SetShownText(c.val, d.tileRight or ""); c.val:SetTextColor(rgb(d.tileColor or s.text))
  local vw = c.val:GetStringWidth(); vw = (d.tileRight or "") ~= "" and (ns.isNum(vw) and vw or 60) + 8 or 0
  for _, t in ipairs({ c.name, c.sub }) do t:SetJustifyH("LEFT"); t:SetWidth(math.max(40, w - 52 - 10 - vw)) end
  c.name:SetPoint("TOPLEFT", 52, -9); c.sub:SetPoint("TOPLEFT", 52, -28)
  ns.SetShownText(c.name, d.title or ""); c.name:SetTextColor(rgb(d.titleColor or s.text))
  ns.SetShownText(c.sub, d.sub or ""); c.sub:SetTextColor(rgb(d.subColor or s.muted))
  if d.part then
    for _, t in ipairs({ x.track, x.fill }) do t:ClearAllPoints(); t:SetPoint("BOTTOMLEFT", 1, 1) end
    x.track:SetPoint("BOTTOMRIGHT", -1, 1)
    x.track:SetVertexColor(1, 1, 1, 0.08); x.track:Show(); x.fill:SetVertexColor(rgb(accent())); x.fill:SetShown(d.part > 0)
    x.fill:SetWidth(math.max(2, (w - 2) * math.min(1, d.part)))
  end
end
ns._DrawTile = drawTile

---------------------------------------------------------------------------
-- La fiche en tête d'une page (23/12/2026, « je veux cette qualité pour tous les onglets, menus et sous-menus », après
-- l'onglet JcJ) : à gauche où tu en es (dessin, titre, barre, trois chiffres), à droite quoi faire maintenant.
-- À droite d'une liste qui a déjà son panneau de détail (souhaits, hôtel des ventes…), la fiche prend la largeur de la liste,
-- sans sa partie droite. x.left : la place d'une colonne à gauche (métiers). Rend true si la partie droite est montrée.
-- x = { icon, over, title, pct, line, todo, stats = { { valeur, nom, couleur } }, head, rows = { { icon, title, sub, right, color, id, go } }, none }
---------------------------------------------------------------------------
local HERO_H, SIDE_W, HERO_ROWS = 152, 356, 3
ns.HERO_H = HERO_H
-- Lignes « quoi faire maintenant » d'un panneau s (fiche des pages, affiche des donjons) : rh, la hauteur d'une ligne
local function sideRows(s, n, w, rh)
  for i = #s.rows + 1, n do
    local r = CreateFrame("Button", nil, s); r:SetSize(w, rh); r:SetPoint("TOPLEFT", 6, -30 - (i - 1) * (rh + 2))
    r.x = false
    r.box = box(r, "BACKGROUND", 6)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(28, 28); r.icon:SetPoint("LEFT", 8, 0)
    r.right = text(r, "GameFontHighlightSmall", 12, "medium"); r.right:SetPoint("TOPRIGHT", -8, -5); r.right:SetJustifyH("RIGHT") -- (à la hauteur du titre : la ligne du dessous a toute la largeur)
    r.title = text(r, "GameFontHighlight", 13, "medium"); r.title:SetPoint("TOPLEFT", 44, -4); r.title:SetPoint("RIGHT", r.right, "LEFT", -8, 0); r.title:SetJustifyH("LEFT"); r.title:SetWordWrap(false)
    r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetPoint("TOPLEFT", 44, -20); r.sub:SetPoint("RIGHT", -8, 0); r.sub:SetJustifyH("LEFT"); r.sub:SetWordWrap(false)
    r:SetScript("OnEnter", function(self)
      local x = self.x
      if not x then return end
      if x.go then self.box:SetColors(skin().hover, accent()) end
      tipNearCursor(self)
      if x.id then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. x.id)
      else GameTooltip:SetText(ns.Tr(x.title or ""), 1, 0.82, 0); if (x.sub or "") ~= "" then GameTooltip:AddLine(ns.Tr(x.sub), 1, 1, 1, true) end end
      if x.tip then ns.TrAdd(GameTooltip, x.tip, 0.6, 0.6, 0.6, true) end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function(self) self.box:SetColors(ns._Tones().card, skin().border); GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self) if self.x and self.x.go then self.x.go() end end)
    s.rows[i] = r
  end
end
local function fillSide(side, x)
  local s, a, t = skin(), accent(), ns._Tones()
  side.head:SetText(x.head or ns.FrEn("À faire maintenant", "To do now")); side.head:SetTextColor(rgb(s.text))
  local rows = x.rows or {}
  side.none:SetShown(#rows == 0); side.none:SetText(x.none or ""); side.none:SetTextColor(rgb(s.muted))
  for i, r in ipairs(side.rows) do
    local e = rows[i]
    r.x = e or false; r:SetShown(e and true or false)
    if e then
      r.box:SetColors(t.card, s.border)
      r.icon:SetTexture(e.icon or (e.id and itemIcon(e.id)) or "Interface\\Icons\\INV_Misc_Note_02"); pcall(r.icon.SetTexCoord, r.icon, 0.08, 0.92, 0.08, 0.92)
      r.title:SetText(e.title or ""); r.title:SetTextColor(rgb(s.text))
      r.sub:SetText(e.sub or ""); r.sub:SetTextColor(rgb(s.muted))
      r.right:SetText(HX.dec(e.right) or ""); r.right:SetTextColor(rgb(e.color or a))
    end
  end
end
-- Panneau « quoi faire » seul, à la hauteur voulue (page Donjons et raids) : crée ou redessine p
function ns._SidePanel(p, parent, w, h, x)
  local rh = 42
  if not p then
    p = CreateFrame("Frame", nil, parent); p.box = box(p, "BACKGROUND", 8); p.rows = {}
    p.head = text(p, "GameFontHighlightSmall", 12, "medium"); p.head:SetPoint("TOPLEFT", 14, -11)
    p.none = text(p, "GameFontHighlight", 12); p.none:SetPoint("TOPLEFT", 14, -40); p.none:SetJustifyH("LEFT")
  end
  p:SetSize(w, h); p.none:SetWidth(w - 28); p.box:SetColors(ns._Tones().well, skin().border)
  local n = math.max(1, math.min(#(x.rows or {}), math.floor((h - 36) / (rh + 2))))
  sideRows(p, n, w - 12, rh)
  for _, r in ipairs(p.rows) do r:SetWidth(w - 12) end
  while #(x.rows or {}) > n do table.remove(x.rows) end
  fillSide(p, x); p:Show()
  return p
end
local hero
local function buildHero()
  local v = CreateFrame("Frame", nil, hub.body)
  v:SetHeight(HERO_H)
  local m, s = CreateFrame("Frame", nil, v), CreateFrame("Frame", nil, v)
  v.main, v.side = m, s
  s:SetPoint("TOPRIGHT"); s:SetSize(SIDE_W, HERO_H); s.box = box(s, "BACKGROUND", 8)
  m:SetPoint("TOPLEFT"); m:SetPoint("BOTTOMRIGHT", s, "BOTTOMLEFT", -12, 0); m.box = box(m, "BACKGROUND", 8)
  v.ring = m:CreateTexture(nil, "ARTWORK", nil, 1); v.ring:SetTexture(MEDIA .. "circle"); v.ring:SetSize(70, 70); v.ring:SetPoint("TOPLEFT", 18, -14)
  v.icon = m:CreateTexture(nil, "ARTWORK", nil, 2); v.icon:SetSize(64, 64); v.icon:SetPoint("CENTER", v.ring, "CENTER")
  pcall(v.icon.SetMask, v.icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
  local X = 106
  v.over = text(m, "GameFontHighlightSmall", 12, "medium"); v.over:SetPoint("TOPLEFT", X, -13); v.over:SetPoint("RIGHT", -16, 0); v.over:SetJustifyH("LEFT"); v.over:SetWordWrap(false)
  v.title = text(m, "GameFontNormalHuge", 22, "bold"); v.title:SetPoint("TOPLEFT", X, -30); v.title:SetPoint("RIGHT", -16, 0); v.title:SetJustifyH("LEFT"); v.title:SetWordWrap(false)
  v.todo = text(m, "GameFontHighlightSmall", 12, "medium"); v.todo:SetPoint("TOPRIGHT", -16, -61); v.todo:SetJustifyH("RIGHT")
  v.line = text(m, "GameFontHighlightSmall", 12); v.line:SetPoint("TOPLEFT", X, -61); v.line:SetPoint("RIGHT", v.todo, "LEFT", -10, 0); v.line:SetJustifyH("LEFT"); v.line:SetWordWrap(false)
  v.track = m:CreateTexture(nil, "BACKGROUND", nil, 5); v.track:SetTexture(WHITE); v.track:SetHeight(6); v.track:SetPoint("TOPLEFT", X, -81); v.track:SetPoint("RIGHT", -16, 0)
  v.fill = m:CreateTexture(nil, "ARTWORK"); v.fill:SetTexture(WHITE); v.fill:SetHeight(6); v.fill:SetPoint("TOPLEFT", X, -81)
  v.stats = {}
  for i = 1, 3 do
    local c = CreateFrame("Frame", nil, m); c:SetHeight(44); c.box = box(c, "BACKGROUND", 6)
    c.value = text(c, "GameFontNormalLarge", 16, "bold"); c.value:SetPoint("LEFT", 12, 0)
    c.label = text(c, "GameFontHighlightSmall", 11); c.label:SetPoint("LEFT", c.value, "RIGHT", 8, -1); c.label:SetPoint("RIGHT", -8, -1); c.label:SetJustifyH("LEFT"); c.label:SetMaxLines(2)
    v.stats[i] = c
  end
  s.head = text(s, "GameFontHighlightSmall", 12, "medium"); s.head:SetPoint("TOPLEFT", 14, -11)
  s.none = text(s, "GameFontHighlight", 12); s.none:SetPoint("TOPLEFT", 14, -40); s.none:SetWidth(SIDE_W - 28); s.none:SetJustifyH("LEFT")
  s.rows = {}
  sideRows(s, HERO_ROWS, SIDE_W - 12, 37)
  ns._EXTRA_VIEWS = ns._EXTRA_VIEWS or {}
  ns._EXTRA_VIEWS.hero = v -- (cachée avec les autres quand la page change)
  ns._HeroFrame = v -- (tests)
  return v
end
function ns._Hero(x)
  hero = hero or buildHero()
  local v, s, a, t = hero, skin(), accent(), ns._Tones()
  local left, cut = x.left or 0, hub.detailShown and DETAIL_W + DETAIL_GAP + 4 or 0
  local two, sw = cut == 0, left > 0 and 300 or SIDE_W
  v:ClearAllPoints(); v:SetPoint("TOPLEFT", hub.body, "TOPLEFT", left, LIST_TOP); v:SetPoint("RIGHT", hub.body, "RIGHT", -cut, 0)
  v.side:SetShown(two); v.side:SetWidth(sw); v.side.none:SetWidth(sw - 28)
  for _, r in ipairs(v.side.rows) do r:SetWidth(sw - 12) end
  v.main:ClearAllPoints(); v.main:SetPoint("TOPLEFT")
  if two then v.main:SetPoint("BOTTOMRIGHT", v.side, "BOTTOMLEFT", -12, 0) else v.main:SetPoint("BOTTOMRIGHT") end
  v.main.box:SetColors(t.well, s.border); v.side.box:SetColors(t.well, s.border)
  v.ring:SetVertexColor(a[1], a[2], a[3], 0.9)
  v.icon:SetTexture(x.icon); pcall(v.icon.SetTexCoord, v.icon, 0.08, 0.92, 0.08, 0.92)
  v.over:SetText(x.over or ""); v.over:SetTextColor(rgb(s.muted))
  v.title:SetText(x.title or ""); v.title:SetTextColor(rgb(s.text))
  v.line:SetText(x.line or ""); v.line:SetTextColor(rgb(s.muted))
  v.todo:SetText(x.todo or ""); v.todo:SetTextColor(1, 0.82, 0.3)
  local w = BODY_W - left - cut - (two and sw + 12 or 0)
  v.track:SetShown(x.pct and true or false); v.fill:SetShown(x.pct and x.pct > 0 and true or false)
  v.track:SetVertexColor(1, 1, 1, 0.08); v.fill:SetVertexColor(rgb(a))
  if x.pct then ns.Motion.Width(v.fill, math.max(2, math.min(1, x.pct / 100) * (w - 106 - 16))) end
  local n = math.max(1, math.min(3, #(x.stats or {})))
  local cw = (w - 28 - (n - 1) * 8) / n
  for i, c in ipairs(v.stats) do
    local st = x.stats and x.stats[i]
    c:SetShown(st and true or false)
    if st then
      c:SetWidth(cw); c:ClearAllPoints(); c:SetPoint("BOTTOMLEFT", 14 + (i - 1) * (cw + 8), 12)
      c.box:SetColors(t.card, s.border)
      c.value:SetText(tostring(st[1])); c.value:SetTextColor(rgb(st[3] or s.text)); c.label:SetText(st[4] and (st[1] == 1 or st[1] == 0 and ns.LANG ~= "en") and st[4] or st[2]); c.label:SetTextColor(rgb(s.muted))
    end
  end
  fillSide(v.side, x)
  v:Show()
  placeList(LIST_TOP - HERO_H - 12, left)
  return two
end
-- Les premières lignes d'une liste, pour la partie droite : pick(d) dit lesquelles
function ns._HeroRows(list, pick)
  local out = {}
  for _, d in ipairs(list or {}) do
    if #out >= HERO_ROWS then break end
    if not d.header and pick(d) then
      out[#out + 1] = { icon = d.icon or d.id and itemIcon(d.id) or nil, title = d.title or d.id and itemName(d.id) or "", sub = d.sub, right = d.right, color = d.rightColor, id = d.id, go = d.onClick }
    end
  end
  return out
end
end)
