-- FORGEVER — onglet « BiS » : le meilleur équipement de chaque classe et de chaque spé, en mannequin (30/12/2026, « il
-- faut réorganiser les BiS d'une autre manière, beaucoup plus pro et intuitive » ; choix : « Mannequin », « En haut,
-- icônes » ; à corriger : trop de texte, l'essentiel ne se voit pas, navigation confuse, pas assez beau).
-- 31/12/2026, « annule le modèle 3D, mais garde ces boutons en beaucoup plus professionnel, et les niveaux sous 60 dans
-- une liste de choix », puis une capture « j'aime beaucoup cette présentation » : en haut un bandeau — classe, spé, liste
-- (les listes de montée de niveau dans un menu), ce qui est déjà à toi et où aller d'abord ; dessous, trois colonnes :
-- les emplacements en cartes à gauche et à droite (armes sous l'armure), et au milieu l'emplacement ouvert — son meilleur
-- choix en grand, puis les autres, chacun avec sa provenance. Calcul : Bis.lua. (Du 24 au 30/12/2026 : un tableau et une
-- fiche à droite ; le 30 : des cases autour de l'emblème de la spé ; le 31 au matin : ton personnage en 3D, retiré.)
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module BiS : la table partagée de FORGEVER, Data.lua)

ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local GREEN, ORANGE = { 0.35, 1, 0.45 }, { 1, 0.5, 0 }
local I = "Interface\\Icons\\"
local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
-- class, key : la spé montrée ; list : la liste ; sel : l'objet choisi
local S = { class = nil, key = nil, list = nil, sel = nil, slot = nil }
ns._BisView = S

local function myClass() return ns:PlayerInfo().class end
local function myLevel() local l = UnitLevel and UnitLevel("player"); return ns.isNum(l) and l > 0 and l or 60 end
-- La liste de départ : celle de ton niveau (la montée en niveau avant 51, sinon avant raid)
local function startList()
  local lvl, best = myLevel(), "pre"
  if lvl > 50 then return "pre" end
  for _, l in ipairs(ns.BIS_LISTS) do if l[3] and l[3] >= lvl then best = l[1] end end
  return best
end
local function setSpec(key)
  local p = ns.PROFILES[key]
  if not (p and p.class) then return end
  S.class, S.key, S.sel, S.slot = p.class, key, nil, nil
end
local function mine()
  local key = ns:GetProfileKey()
  local p = ns.PROFILES[key]
  if not (p and p.class == myClass()) then key = (ns.CLASSES[myClass() or ""] or {}).default end
  return key or "WARRIOR_FURY"
end
local function ensure()
  if not (S.key and ns.PROFILES[S.key]) then setSpec(mine()) end
  local ok = false
  for _, l in ipairs(ns.BIS_LISTS) do if l[1] == S.list then ok = true end end
  if not ok then S.list = startList() end
end
local function open(key) setSpec(key); resetScroll(); hub.selKey = false; ns:ShowHub("bis") end
function ns._BisHome() open(mine()) end
-- Ouvre l'onglet sur une spé et une liste (recherche, commande)
function ns.ShowBis(key, list)
  if key and ns.PROFILES[key] then setSpec(key) end
  if list then S.list = list end
  resetScroll(); hub.selKey = false
  ns:ShowHub("bis")
end

-- La colonne de gauche : ta classe d'abord, puis les autres ; sous la classe ouverte, ses spés
local function specIcon(key, class)
  local p = ns.PROFILES[key]
  return ns.SpecIcon and ns.SpecIcon({ spec = p.name }, class) or classIcon(class)
end
-- Nom d'une spé dans le menu : entier s'il tient, sinon « Base (premier mot) », sinon ce qui la distingue (24/12/2026 :
-- « Démonologie (Marq… » s'affichait deux fois, impossible de les départager)
local NAV_MAX = 20
local function ulen(s) return select(2, s:gsub("[^\128-\191]", "")) end
function ns._BisNavNames(class)
  local keys, full, out, seen = ns.BisProfiles(class), {}, {}, {}
  for i, k in ipairs(keys) do full[i] = select(2, ns.BisNames(k)) or k end
  for i, name in ipairs(full) do
    local base, inner = name:match("^(.-)%s*%((.+)%)$")
    if ulen(name) <= NAV_MAX or not base then out[i] = name
    else
      -- (premier mot de la précision, sinon son dernier : « Démonologie (ombre) », « Démonologie (feu) »)
      for _, pat in ipairs({ "^[^%s,/]+", "[^%s,/']+$" }) do
        local short, same = base .. " (" .. (inner:match(pat) or inner) .. ")", 0
        for _, other in ipairs(full) do
          local b2, i2 = other:match("^(.-)%s*%((.+)%)$")
          if b2 and (b2 .. " (" .. (i2:match(pat) or i2) .. ")") == short then same = same + 1 end
        end
        if not out[i] and ulen(short) <= NAV_MAX and same == 1 then out[i] = short end
      end
      out[i] = out[i] or ns.CapFirst(inner)
    end
  end
  for i, k in ipairs(keys) do seen[k] = out[i] end
  return seen
end
-- La colonne de gauche ne porte plus les classes : elles sont en haut de la page (30/12/2026)
function ns._BisNavLines() return {} end

---------------------------------------------------------------------------
-- Le mannequin
---------------------------------------------------------------------------
-- Places autour de l'emblème, comme la fiche du personnage du jeu ; « finger2 » et « trinket2 » : la deuxième pièce de la
-- paire. Les armes et ce qui va avec (carquois, munitions) sont en bas.
local SIDE_L = { "head", "neck", "shoulder", "back", "chest", "wrist" }
local SIDE_R = { "hands", "waist", "legs", "feet", "finger", "finger2", "trinket", "trinket2" }
local SIDE_OF = {}
for i, k in ipairs(SIDE_L) do SIDE_OF[k] = { "L", i } end
for i, k in ipairs(SIDE_R) do SIDE_OF[k] = { "R", i } end
local ICON = 36
local V -- la vue : barres du haut, cases, centre, autres choix
-- Une seule sorte d'armes sur le mannequin : la ligne de l'autre sorte (moins bonne pour cette spé, ou « variante » d'une spé
-- au style imposé) n'est pas montrée
local function hiddenRow(row) return row.hand == "less" or row.alt and true or false end
ns._BisHiddenRow = hiddenRow

local function whyText(e, board)
  if e.fill then return FrEn("D'après les stats de la spé : la liste ne cite ici aucun objet encore en jeu", "From the spec's stats: the list names no item in game yet for this slot") end
  if board.from ~= "guides" or not e.of then return nil end
  if board.list == "pvp" then return nil end
  -- (un seul guide : « cité par 1 guide sur 1 » ne disait rien)
  if e.of <= 1 then return nil end
  if (e.first or 0) >= 2 then return string.format(FrEn("1er choix de %d guides sur %d", "First pick of %d guides out of %d"), e.first, e.of) end
  if e.first == 1 then return string.format(FrEn("1er choix d'un guide sur %d", "First pick of one guide out of %d"), e.of) end
  if (e.cited or 1) <= 1 then return string.format(FrEn("Cité par un guide sur %d", "Listed by one guide out of %d"), e.of) end
  return string.format(FrEn("Cité par %d guides sur %d", "Listed by %d guides out of %d"), e.cited, e.of)
end
-- D'où vient un objet, en une ligne : « Donjon · Scholomance », avec ce qu'il faut savoir avant (bientôt, simulé, rang JcJ)
local function fromText(e, own)
  if e.note then return (e.note()) end
  local kind, place = ns:SourceBrief(e.d)
  local t = ns.Tr(kind or "Autre") .. ((ns.isStr(place) and place ~= "") and " · " .. place or "")
  if e.sim then t = FrEn("set simulé", "simulated set") .. " · " .. t end
  if e.late then t = FrEn("au niveau 40", "at level 40") .. " · " .. t end
  if e.fill then t = FrEn("stats", "stats") .. " · " .. t end
  if e.soon then t = "|cffff8000" .. FrEn("bientôt", "soon") .. "|r · " .. t end
  local need = ns:PvPRankRequired(e.d)
  if need > 0 then
    local col = own and (need > ns:PvPRank() and "|cffffa64d" or "|cff40ff40")
    t = t .. " · " .. (col or "") .. FrEn("rang ", "rank ") .. need .. (col and "|r" or "")
  end
  return t
end
ns._BisFrom = fromText -- (tests)
local function entryName(e)
  local name, q = itemName(e.id)
  -- (carquois, munitions : hors de la base d'objets, leur nom vient de leurs données tant que le jeu ne l'a pas)
  if e.d.names and not (ns.isStr(name) and name ~= "") then name = FrEn(e.d.names[1], e.d.names[2]) end
  return name or "", q or e.d.q or 1
end

local draw -- (plus bas)
local function pick(e, slot, button, cell)
  rowOnClick(cell, button)
  if button == "RightButton" then ns:ShowHub("bis") return end
  -- (Ctrl, Alt, Maj + clic : cabine d'essayage du jeu, liens, partager — le choix allumé ne change pas)
  if (IsControlKeyDown and IsControlKeyDown()) or (IsAltKeyDown and IsAltKeyDown()) or (IsShiftKeyDown and IsShiftKeyDown()) then return end
  S.slot, S.sel = slot, e.id
  draw()
end
-- Une case d'objet : icône au bord de sa qualité, coche « à toi », étoile « en souhaits ». Sert au mannequin et aux autres choix.
local function makeItem(parent, nameSize, nameKind)
  local b = CreateFrame("Button", nil, parent)
  b.isHead, b.hover, b.why, b.from, b.entry, b.slot, b.on, b.side, b.dim, b.isz, b.slotName = false, false, false, false, false, false, false, "L", false, false, false
  b.card, b.num, b.track, b.fill, b.plus, b.tag, b.share, b.tagT, b.tagBg = false, false, false, false, false, false, false, false, false
  -- (la fiche de droite donne déjà la source, le prix, le coût et le classement : pas redits dans l'infobulle)
  b.tipHas = { source = true, best = true, craft = true, sell = true, bis = true }
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 4); b.bg:SetAllPoints(); b.bg:SetTexture(WHITE)
  b.ring = b:CreateTexture(nil, "ARTWORK", nil, 0); b.ring:SetTexture(WHITE)
  b.qb = b:CreateTexture(nil, "ARTWORK", nil, 1); b.qb:SetTexture(WHITE)
  b.icon = b:CreateTexture(nil, "ARTWORK", nil, 2); pcall(b.icon.SetTexCoord, b.icon, 0.08, 0.92, 0.08, 0.92)
  b.ring:SetPoint("TOPLEFT", b.qb, -2, 2); b.ring:SetPoint("BOTTOMRIGHT", b.qb, 2, -2)
  b.icon:SetPoint("TOPLEFT", b.qb, 2, -2); b.icon:SetPoint("BOTTOMRIGHT", b.qb, -2, 2)
  b.rank = text(b, "GameFontHighlightSmall", 10, "bold"); b.rank:SetPoint("BOTTOMRIGHT", b.qb, "BOTTOMRIGHT", -1, 1)
  pcall(b.rank.SetShadowOffset, b.rank, 1, -1); pcall(b.rank.SetShadowColor, b.rank, 0, 0, 0, 1)
  b.have = b:CreateTexture(nil, "OVERLAY", nil, 3); b.have:SetSize(15, 15); b.have:SetPoint("CENTER", b.qb, "TOPRIGHT", -1, -1); b.have:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  b.star = b:CreateTexture(nil, "OVERLAY", nil, 3); b.star:SetSize(13, 13); b.star:SetPoint("CENTER", b.qb, "TOPLEFT", 1, -1); b.star:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
  b.label = text(b, "GameFontHighlightSmall", 10); b.label:SetWordWrap(false)
  b.name = text(b, "GameFontHighlight", nameSize or 12, nameKind or "medium")
  b:SetScript("OnEnter", function(self)
    self.hover = true; self:Paint()
    if not (self.data and GameTooltip) then return end
    GameTooltip:SetOwner(self, self.side == "R" and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.data.id)
    if self.slotName then GameTooltip:AddLine(self.slotName, 0.6, 0.8, 1) end
    if self.why then GameTooltip:AddLine(self.why, 1, 0.82, 0) end
    if self.from then GameTooltip:AddLine(self.from, 0.75, 0.75, 0.8, true) end
    GameTooltip:AddLine(FrEn("Ctrl + clic : essayer · Maj + clic : lien · clic droit : liste de souhaits", "Ctrl-click: try on · Shift-click: link · right-click: wishlist"), 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); if GameTooltip then GameTooltip:Hide() end end)
  b:SetScript("OnClick", function(self, button) if self.entry then pick(self.entry, self.slot, button, self) end end)
  function b:Paint()
    local s, a = skin(), accent()
    if self.on then self.bg:SetVertexColor(a[1], a[2], a[3]); self.bg:SetAlpha(0.14)
    elseif self.hover then self.bg:SetVertexColor(rgb(s.hover)); self.bg:SetAlpha(0.6) else self.bg:SetAlpha(0) end
    self.ring:SetVertexColor(a[1], a[2], a[3], self.on and 1 or 0)
    -- (carte : un liseré autour d'un fond plein ; ouverte, le liseré prend la couleur du thème)
    local c = self.card
    if c then
      local p = PANEL_RGB
      self.bg:SetAlpha(0); self.ring:SetVertexColor(a[1], a[2], a[3], 0)
      if self.on then c.edge:SetVertexColor(a[1], a[2], a[3], 1); c.bg:SetVertexColor(p[1] * 0.8 + a[1] * 0.2, p[2] * 0.8 + a[2] * 0.2, p[3] * 0.8 + a[3] * 0.2, 1)
      elseif self.hover then c.edge:SetVertexColor(a[1], a[2], a[3], 0.6); c.bg:SetVertexColor(p[1] * 0.92 + a[1] * 0.08, p[2] * 0.92 + a[2] * 0.08, p[3] * 0.92 + a[3] * 0.08, 1)
      else c.edge:SetVertexColor(rgb(s.border, 0.9)); c.bg:SetVertexColor(p[1], p[2], p[3], 1) end
    end
  end
  -- e : l'objet ; side : « L » (icône à gauche), « R » (icône à droite), « P » (autre choix : icône à gauche, nom sur deux lignes)
  function b:Fill(e, slot, label, side, board, own, wish, on, dim)
    local s = skin()
    self.entry, self.slot, self.side, self.on = e, slot, side, on and true or false
    self.data = { id = e.id }
    self.why = whyText(e, board) or false
    self.from = fromText(e, own)
    local name, q = entryName(e)
    local qc = QCOLOR[q] or QCOLOR[1]
    self.icon:SetTexture(itemIcon(e.id))
    self.qb:SetVertexColor(qc[1], qc[2], qc[3], 0.9)
    self.qb:ClearAllPoints(); self.label:ClearAllPoints(); self.name:ClearAllPoints()
    local w, isz = self:GetWidth(), self.isz or (side == "P" and 28 or side == "D" and 44 or ICON)
    if not (ns.isNum(w) and w > 0) then w = 200 end
    self.qb:SetSize(isz, isz)
    local room = w - isz - 14
    if side == "D" then
      self.qb:SetPoint("CENTER")
      self.label:SetPoint("TOPLEFT", self.qb, "TOPRIGHT", 8, -2); self.name:SetPoint("TOPLEFT", self.label, "BOTTOMLEFT", 0, -2)
    elseif side == "R" then
      self.qb:SetPoint("RIGHT", -4, 0)
      self.label:SetPoint("TOPRIGHT", self.qb, "TOPLEFT", -8, -2); self.label:SetJustifyH("RIGHT")
      self.name:SetPoint("TOPRIGHT", self.label, "BOTTOMRIGHT", 0, -2); self.name:SetJustifyH("RIGHT")
    else
      self.qb:SetPoint("LEFT", 4, 0)
      self.label:SetPoint("TOPLEFT", self.qb, "TOPRIGHT", 8, -2); self.label:SetJustifyH("LEFT")
      self.name:SetPoint("TOPLEFT", self.label, "BOTTOMLEFT", 0, -2); self.name:SetJustifyH("LEFT")
    end
    self.label:SetWidth(room); self.name:SetWidth(room)
    self.name:SetWordWrap(side == "P"); if self.name.SetMaxLines then self.name:SetMaxLines(side == "P" and 2 or 1) end
    self.label:SetText(label or ""); self.label:SetTextColor(rgb(s.muted))
    self.name:SetText(name); self.name:SetTextColor(rgb(ns.QTEXT[q] or qc))
    -- (sur le personnage : l'icône seule, comme la fiche du jeu ; le nom est dans la liste de droite et au survol)
    self.label:SetShown(side ~= "D"); self.name:SetShown(side ~= "D")
    self.rank:SetText("")
    self.have:SetShown(own and ns.BisOwned(e.id) or false)
    self.star:SetShown(wish[e.id] and true or false)
    self.dim = dim and true or false
    self:SetAlpha(dim and 0.3 or 1)
    self.hover = false
    self:Paint(); self:Show()
  end
  return b
end

-- Un bouton des barres du haut : icône seule (classe), icône et nom (spé) ou nom seul (liste)
local function makeTab(parent, kind)
  local b = CreateFrame("Button", nil, parent)
  b.kind, b.on, b.hover, b.tip, b.mine = kind, false, false, false, false
  b.t, b.icon, b.dot, b.class, b.key, b.list, b.choices = false, false, false, false, false, false, false
  -- (un liseré d'un pixel autour d'un fond plein : un vrai bouton, pas un mot posé sur la page)
  b.edge = b:CreateTexture(nil, "BACKGROUND", nil, 2); b.edge:SetAllPoints(); b.edge:SetTexture(WHITE)
  b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 3); b.bg:SetPoint("TOPLEFT", 1, -1); b.bg:SetPoint("BOTTOMRIGHT", -1, 1); b.bg:SetTexture(WHITE)
  if kind ~= "list" then
    b.icon = b:CreateTexture(nil, "ARTWORK", nil, 2); pcall(b.icon.SetTexCoord, b.icon, 0.08, 0.92, 0.08, 0.92)
    b.dot = b:CreateTexture(nil, "OVERLAY", nil, 3); b.dot:SetSize(11, 11); b.dot:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1") -- (ta classe, ta spé)
  end
  if kind ~= "class" then b.t = text(b, "GameFontHighlight", 12, "medium"); b.t:SetWordWrap(false) end
  function b:Paint()
    local s, a, p = skin(), accent(), PANEL_RGB
    if self.on then
      self.edge:SetVertexColor(a[1], a[2], a[3], 1)
      self.bg:SetVertexColor(p[1] * 0.74 + a[1] * 0.26, p[2] * 0.74 + a[2] * 0.26, p[3] * 0.74 + a[3] * 0.26, 1)
    elseif self.hover then
      self.edge:SetVertexColor(a[1], a[2], a[3], 0.6)
      self.bg:SetVertexColor(p[1] * 0.9 + a[1] * 0.1, p[2] * 0.9 + a[2] * 0.1, p[3] * 0.9 + a[3] * 0.1, 1)
    else
      self.edge:SetVertexColor(rgb(s.border, 0.9))
      self.bg:SetVertexColor(p[1], p[2], p[3], 1)
    end
    if self.t then self.t:SetTextColor(rgb((self.on or self.hover) and s.text or s.muted)) end
    if self.icon then self.icon:SetAlpha((self.on or self.hover) and 1 or 0.75); if self.icon.SetDesaturated then pcall(self.icon.SetDesaturated, self.icon, not (self.on or self.hover or self.mine)) end end
    if self.dot then self.dot:SetShown(self.mine and true or false) end
  end
  b:SetScript("OnEnter", function(self)
    self.hover = true; self:Paint()
    if self.tip and GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine(self.tip, 1, 0.82, 0); GameTooltip:Show() end
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); if GameTooltip then GameTooltip:Hide() end end)
  return b
end

local function setList(k)
  if S.list == k then return end
  S.list = k; S.sel, S.slot = nil, nil; hub.selKey = false
  ns:ShowHub("bis")
end
local function build()
  local v = CreateFrame("Frame", nil, hub.body)
  v.classes, v.specs, v.lists, v.cells, v.picks, v.places, v.caps = {}, {}, {}, {}, {}, {}, {}
  v.sized, v.have, v.heads, v.found, v.painted = false, 0, 0, 0, false
  -- En haut : un bandeau — classe, spé, liste ; à sa droite, ce qui est déjà à toi et où aller d'abord
  local band = CreateFrame("Frame", nil, v); v.band = band
  band:SetPoint("TOPLEFT", 0, 0); band:SetPoint("TOPRIGHT", 0, 0); band:SetHeight(132)
  v.bandBox = ns.Theme.box(band, "BACKGROUND", 8)
  for i, fr in ipairs({ "CLASSE", "SPÉ", "LISTE" }) do
    local f = text(band, "GameFontHighlightSmall", 10, "bold"); f:SetJustifyH("LEFT"); f:SetWordWrap(false)
    f:SetText(FrEn(fr, i == 1 and "CLASS" or i == 2 and "SPEC" or "LIST"))
    v.caps[i] = f
  end
  for i, class in ipairs(CLASS_ORDER) do
    local b = makeTab(band, "class"); b.class = class
    b.icon:SetPoint("TOPLEFT", 3, -3); b.icon:SetPoint("BOTTOMRIGHT", -3, 3); b.dot:SetPoint("CENTER", b, "TOPRIGHT", -2, -2)
    b:SetScript("OnClick", function(self) if S.class ~= self.class then open((ns.CLASSES[self.class] or {}).default) end end)
    v.classes[i] = b
  end
  -- Les listes du niveau 60 en boutons ; celles de la montée de niveau dans un menu
  local levels = {}
  for _, l in ipairs(ns.BIS_LISTS) do
    if l[3] then levels[#levels + 1] = { l[1], ns.Tr(l[2]) }
    else
      local b = makeTab(band, "list"); b.list = l[1]
      b.t:SetPoint("CENTER", 0, 0); b.t:SetText(ns.Tr(l[2]))
      b:SetScript("OnClick", function(self) setList(self.list) end)
      v.lists[#v.lists + 1] = b
    end
  end
  local more = makeTab(band, "list"); v.more = more
  more.t:SetPoint("CENTER", 0, 0)
  more.choices = levels
  more.tip = FrEn("Les listes pour monter de niveau", "The lists for levelling")
  more.pick = setList -- (tests)
  more:SetScript("OnClick", function(self)
    if GameTooltip then GameTooltip:Hide() end
    openChoiceMenu(self, self.choices, setList, S.list)
  end)
  more:SetShown(#levels > 0)
  local c = CreateFrame("Frame", nil, band); v.center = c
  c.tip = false
  c.count = text(band, "GameFontHighlightLarge", 22, "bold"); c.count:SetJustifyH("LEFT")
  c.countSub = text(band, "GameFontHighlightSmall", 11); c.countSub:SetPoint("BOTTOMLEFT", c.count, "BOTTOMRIGHT", 8, 3); c.countSub:SetJustifyH("LEFT"); c.countSub:SetWordWrap(false)
  c.track = band:CreateTexture(nil, "ARTWORK", nil, 1); c.track:SetTexture(WHITE); c.track:SetHeight(4)
  c.fill = band:CreateTexture(nil, "ARTWORK", nil, 2); c.fill:SetTexture(WHITE); c.fill:SetHeight(4); c.fill:SetPoint("LEFT", c.track, "LEFT", 0, 0)
  c.head = text(band, "GameFontHighlightSmall", 10, "bold"); c.head:SetJustifyH("LEFT"); c.head:SetWordWrap(false)
  for i = 1, 3 do
    local b = CreateFrame("Button", nil, band)
    b.go, b.tip, b.hover, b.place = false, false, false, false
    b.edge = b:CreateTexture(nil, "BACKGROUND", nil, 2); b.edge:SetAllPoints(); b.edge:SetTexture(WHITE)
    b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 3); b.bg:SetPoint("TOPLEFT", 1, -1); b.bg:SetPoint("BOTTOMRIGHT", -1, 1); b.bg:SetTexture(WHITE)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(16, 16); b.icon:SetPoint("LEFT", 6, 0); pcall(b.icon.SetTexCoord, b.icon, 0.08, 0.92, 0.08, 0.92)
    b.n = text(b, "GameFontHighlightSmall", 11, "bold"); b.n:SetPoint("RIGHT", -7, 0); b.n:SetJustifyH("RIGHT")
    b.t = text(b, "GameFontHighlight", 11, "medium"); b.t:SetPoint("LEFT", b.icon, "RIGHT", 5, 0); b.t:SetPoint("RIGHT", b.n, "LEFT", -4, 0); b.t:SetJustifyH("LEFT"); b.t:SetWordWrap(false)
    function b:Paint()
      local s, a, p = skin(), accent(), PANEL_RGB
      local hot = self.hover and self.go
      self.edge:SetVertexColor(hot and a[1] or s.border[1], hot and a[2] or s.border[2], hot and a[3] or s.border[3], hot and 0.7 or 0.9)
      self.bg:SetVertexColor(p[1], p[2], p[3], 1)
    end
    b:SetScript("OnEnter", function(self)
      self.hover = true; self:Paint()
      if self.tip and GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine(self.tip, 1, 0.82, 0, true); GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); if GameTooltip then GameTooltip:Hide() end end)
    b:SetScript("OnClick", function(self) if self.go then self.go() end end)
    v.places[i] = b
  end
  -- Sous le bandeau : d'où vient le classement (la phrase entière au survol), le verdict des armes
  c.from = text(v, "GameFontHighlightSmall", 11); c.from:SetJustifyH("LEFT"); c.from:SetWordWrap(false)
  c.info = CreateFrame("Button", nil, v); c.info:SetAllPoints(c.from)
  c.info:SetScript("OnEnter", function(self)
    if not (c.tip and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT"); GameTooltip:AddLine(FrEn("D'où vient ce classement", "Where this ranking comes from"), 1, 0.82, 0)
    GameTooltip:AddLine(c.tip, 1, 1, 1, true); GameTooltip:Show()
  end)
  c.info:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  v.hands = text(v, "GameFontHighlightSmall", 11, "medium"); v.hands:SetJustifyH("RIGHT"); v.hands:SetWordWrap(false)
  -- Sous le bandeau : les titres des deux colonnes de cartes, et au milieu le panneau de l'emplacement ouvert
  v.heads2 = {}
  for i = 1, 3 do v.heads2[i] = text(v, "GameFontHighlightSmall", 10, "bold"); v.heads2[i]:SetJustifyH("LEFT"); v.heads2[i]:SetWordWrap(false) end
  local mid = CreateFrame("Frame", nil, v); v.mid = mid
  v.midBox = ns.Theme.box(mid, "BACKGROUND", 8)
  mid.title = text(mid, "GameFontHighlight", 13, "bold"); mid.title:SetPoint("TOPLEFT", 16, -14); mid.title:SetJustifyH("LEFT"); mid.title:SetWordWrap(false)
  mid.worn = text(mid, "GameFontHighlight", 12); mid.worn:SetPoint("TOPLEFT", 16, -34); mid.worn:SetPoint("RIGHT", -16, 0); mid.worn:SetJustifyH("LEFT"); mid.worn:SetWordWrap(false)
  mid.others = text(mid, "GameFontHighlightSmall", 10, "bold"); mid.others:SetJustifyH("LEFT"); mid.others:SetWordWrap(false)
  mid.rows = {}
  v.none = text(v, "GameFontHighlight", 13); v.none:SetJustifyH("CENTER")
  ns._EXTRA_VIEWS = ns._EXTRA_VIEWS or {}; ns._EXTRA_VIEWS.bis = v -- (cachée avec les autres quand la page change)
  -- (fenêtre agrandie ou rétrécie à la souris : tout se replace)
  v:SetScript("OnSizeChanged", function(self, nw, nh)
    local sig = math.floor((nw or 0) + 0.5) .. "x" .. math.floor((nh or 0) + 0.5)
    if self.sized == sig or not self:IsShown() or hub.page ~= "bis" then return end
    self.sized = sig
    draw()
  end)
  return v
end
-- Une carte : la case d'objet dans un cadre, un trait de couleur à gauche (vert : à toi ; or : en souhaits)
local function makeCard(parent, nameSize)
  local b = makeItem(parent, nameSize or 14, "bold")
  -- (l'état de la pièce en pastille à côté du nom de l'emplacement : « À TOI », « EN SOUHAITS »)
  b.tagBg = b:CreateTexture(nil, "ARTWORK", nil, 0); b.tagBg:SetTexture(WHITE)
  b.tagT = text(b, "GameFontHighlightSmall", 10, "bold"); b.tagT:SetWordWrap(false)
  b.tagBg:SetPoint("TOPLEFT", b.tagT, "TOPLEFT", -5, 2); b.tagBg:SetPoint("BOTTOMRIGHT", b.tagT, "BOTTOMRIGHT", 5, -2)
  local c = {}
  c.edge = b:CreateTexture(nil, "BACKGROUND", nil, 1); c.edge:SetAllPoints(); c.edge:SetTexture(WHITE)
  c.bg = b:CreateTexture(nil, "BACKGROUND", nil, 2); c.bg:SetPoint("TOPLEFT", 1, -1); c.bg:SetPoint("BOTTOMRIGHT", -1, 1); c.bg:SetTexture(WHITE)
  c.state = b:CreateTexture(nil, "ARTWORK", nil, 0); c.state:SetTexture(WHITE); c.state:SetWidth(3); c.state:SetPoint("TOPLEFT", 1, -1); c.state:SetPoint("BOTTOMLEFT", 1, 1)
  b.card = c
  return b
end
-- Un choix du panneau du milieu : son rang, l'objet, sa provenance, sa part des guides (ou des stats) en barre, et un
-- bouton pour la liste de souhaits
local function makePick(parent, hero)
  local b = hero and makeCard(parent, 16) or makeItem(parent, 14, "bold")
  b.num = text(b, "GameFontHighlight", hero and 18 or 14, "bold"); b.num:SetPoint("LEFT", 14, 0); b.num:SetWidth(40); b.num:SetJustifyH("LEFT")
  b.track = b:CreateTexture(nil, "ARTWORK", nil, 1); b.track:SetTexture(WHITE); b.track:SetHeight(3)
  b.fill = b:CreateTexture(nil, "ARTWORK", nil, 2); b.fill:SetTexture(WHITE); b.fill:SetHeight(3); b.fill:SetPoint("LEFT", b.track, "LEFT", 0, 0)
  local p = CreateFrame("Button", nil, b); b.plus = p
  p.on, p.hover = false, false
  p:SetSize(26, 26); p:SetPoint("RIGHT", -12, 0)
  p.edge = p:CreateTexture(nil, "BACKGROUND", nil, 1); p.edge:SetAllPoints(); p.edge:SetTexture(WHITE)
  p.bg = p:CreateTexture(nil, "BACKGROUND", nil, 2); p.bg:SetPoint("TOPLEFT", 1, -1); p.bg:SetPoint("BOTTOMRIGHT", -1, 1); p.bg:SetTexture(WHITE)
  p.t = text(p, "GameFontHighlight", 15, "bold"); p.t:SetPoint("CENTER", 0, 0)
  p.star = p:CreateTexture(nil, "ARTWORK"); p.star:SetSize(14, 14); p.star:SetPoint("CENTER"); p.star:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
  function p:Paint()
    local s, a, pr = skin(), accent(), PANEL_RGB
    self.edge:SetVertexColor(self.hover and a[1] or s.border[1], self.hover and a[2] or s.border[2], self.hover and a[3] or s.border[3], 0.9)
    self.bg:SetVertexColor(pr[1], pr[2], pr[3], 1)
    self.t:SetText(self.on and "" or "+"); self.t:SetTextColor(rgb(self.hover and s.text or s.muted)); self.star:SetShown(self.on)
  end
  p:SetScript("OnEnter", function(self)
    self.hover = true; self:Paint()
    if GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:AddLine(self.on and FrEn("Retirer de ta liste de souhaits", "Remove from your wishlist") or FrEn("Ajouter à ta liste de souhaits", "Add to your wishlist"), 1, 0.82, 0)
      GameTooltip:Show()
    end
  end)
  p:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); if GameTooltip then GameTooltip:Hide() end end)
  p:SetScript("OnClick", function()
    if not b.entry then return end
    ns:ToggleWish(b.entry.id, ns:PlanForKey())
    ns:ShowHub("bis")
  end)
  return b
end
-- Emplacement de la page → emplacement du personnage (ce que tu portes là)
local INV = { head = 1, neck = 2, shoulder = 3, back = 15, chest = 5, wrist = 9, hands = 10, waist = 6, legs = 7, feet = 8, finger = 11, finger2 = 12,
  trinket = 13, trinket2 = 14, ["2h"] = 16, mh = 16, ["1h"] = 16, oh = 17, ranged = 18 }
-- Part d'un choix, de 0 à 1 : celle des guides qui le citent ; sans guides, ses stats face à celles du premier
local function share(e, row, board)
  if e.fill then return nil end
  if board.from == "guides" and ns.isNum(e.of) and e.of > 1 then return math.min(1, (e.cited or 1) / e.of) end
  local s1 = row.items[1] and row.items[1].s
  if ns.isNum(e.s) and ns.isNum(s1) and s1 > 0 then return math.max(0, math.min(1, e.s / s1)) end
  return nil
end
ns._BisShare = share -- (tests)
ns._BisDoll = function() return V end -- (tests)

local function listName(k) for _, l in ipairs(ns.BIS_LISTS) do if l[1] == k then return ns.Tr(l[2]) end end return "" end
-- Les guides d'un classement, nommés seulement quand on les connaît tous : les cinq d'avant raid (BisConsensus.lua), ceux de
-- raid par spé (ns.BIS_RAID_SOURCES) ; « (WoWSims, Icy Veins) » ou ""
local GUIDES = { wowsims = "WoWSims", ["icy-veins-raid"] = "Icy Veins", ["wowhead-raid"] = "Wowhead", ["method-raid"] = "Method" }
local function guideNames(board, n)
  if board.list == "pre" then return n == 5 and " (WoWSims, Icy Veins, Wowhead, Method, Overgear)" or "" end
  local t = {}
  for _, k in ipairs(board.list == "raid" and ns.BIS_RAID_SOURCES and ns.BIS_RAID_SOURCES[board.key] or {}) do t[#t + 1] = GUIDES[k] end
  return #t == n and " (" .. table.concat(t, ", ") .. ")" or ""
end
-- D'où vient le classement : en quelques mots sous le titre, et la phrase entière pour le survol de l'emblème
local function origin(board)
  local short, long
  if board.level then
    short = string.format(FrEn("Niveaux %d à %d · d'après les stats de la spé", "Levels %d to %d · from the spec's stats"), board.level - 9, board.level)
    long = string.format(FrEn("Ce qui s'obtient du niveau %d au niveau %d, classé par les stats qui comptent pour cette spé.", "What you can get from level %d to %d, ranked by the stats that matter for this spec."), board.level - 9, board.level)
  elseif board.from == "guides" and board.list == "pvp" then
    local day = ns.ShortDate(ns.BIS_PVP_READ)
    short = FrEn("Liste JcJ · relevée le " .. day, "PvP list · read on " .. day)
    long = FrEn("La liste JcJ de ForeverDB, relevée le " .. day .. ", butin de raid compris.", "ForeverDB's PvP list, read on " .. day .. ", raid loot included.")
    if board.filled then long = long .. FrEn(" « stats » : d'après les stats JcJ, là où la liste ne cite aucun objet encore en jeu.", " “stats”: from PvP stats, where the list names no item in game yet.") end
  elseif board.from == "guides" then
    local n = board.sources or 1
    local who, day = guideNames(board, n), ns.ShortDate(ns.BIS_SOURCES_READ)
    short = n > 1 and FrEn(n .. " guides · relus le " .. day, n .. " guides · checked on " .. day) or FrEn("Un guide · relu le " .. day, "One guide · checked on " .. day)
    long = n > 1 and FrEn("Le classement de " .. n .. " guides" .. who .. ", relus le " .. day .. ".", "The ranking of " .. n .. " guides" .. who .. ", checked on " .. day .. ".")
      or FrEn("Le classement d'un guide" .. who .. ", relu le " .. day .. ".", "One guide's ranking" .. who .. ", checked on " .. day .. ".")
    if board.filled then long = long .. FrEn(" « stats » : d'après les stats, là où les guides ne citent aucun objet encore en jeu.", " “stats”: from stats, where the guides name no item in game yet.") end
  elseif board.from == "sim" then
    short = FrEn("Set simulé, puis les stats de la spé", "Simulated set, then the spec's stats")
    long = FrEn("Le set simulé pour cette spé, puis les stats qui comptent pour elle.", "The simulated set for this spec, then the stats that matter for it.")
  else
    short = FrEn("D'après les stats de la spé", "From the spec's stats")
    long = FrEn("Aucun guide pour cette spé et cette liste : classé par les stats qui comptent pour elle.", "No guide for this spec and list: ranked by the stats that matter for it.")
  end
  return short, long
end
local function handsText(board)
  local h = board.hands
  if not h then return "" end
  return h.best == "tie" and FrEn("Armes : deux mains ou une dans chaque main, c'est égal pour cette spé.", "Weapons: two-handed or one in each hand, it is even for this spec.")
    or h.best == "2h" and string.format(FrEn("Armes : à deux mains, c'est %d %% de mieux pour cette spé.", "Weapons: two-handed is %d%% better for this spec."), h.pct)
    or string.format(FrEn("Armes : une dans chaque main, c'est %d %% de mieux pour cette spé.", "Weapons: one in each hand is %d%% better for this spec."), h.pct)
end
ns._BisOrigin = origin -- (tests)

-- Les cases du mannequin d'un tableau : { { key, row, e, label, side, at } … } ; une paire (anneaux, bijoux) donne deux cases
local function dollSlots(board)
  local out, nb = {}, 0
  for _, row in ipairs(board.rows or {}) do
    if not hiddenRow(row) and row.items[1] then
      local at = SIDE_OF[row.slot]
      if at then
        out[#out + 1] = { key = row.slot, row = row, e = row.items[1], label = row.label, side = at[1], at = at[2] }
        if row.pair and row.items[2] then
          local a2 = SIDE_OF[row.slot .. "2"]
          out[#out + 1] = { key = row.slot .. "2", row = row, e = row.items[2], label = row.label, side = a2[1], at = a2[2] }
        end
      else
        nb = nb + 1
        out[#out + 1] = { key = row.slot, row = row, e = row.items[1], label = row.label, side = "B", at = nb }
      end
    end
  end
  return out, nb
end
ns._BisSlots = dollSlots -- (tests)

function draw()
  local v = V
  if not v then return end
  local s, a, t = skin(), accent(), ns._Tones()
  local board = ns.BisBoard(S.key, S.list)
  local own = board.class == myClass()
  local wish = ns.db and ns:HubWishlist() or {}
  -- (taille : celle de la vue ; pas encore connue à la toute première image : celle de la page)
  local w, h = v:GetWidth(), v:GetHeight()
  if not (ns.isNum(w) and w > 100) then w = BODY_W end
  if not (ns.isNum(h) and h > 100) then h = BODY_H + LIST_TOP end
  local home = mine()
  local slots, nb = dollSlots(board)
  local q = hub.query and ns.Fold(hub.query) or ""
  local function matchRow(row)
    if q == "" then return true end
    if ns.Fold(ns.Tr(row.label)):find(q, 1, true) then return true end
    for _, e in ipairs(row.items) do local n = ns.KeptItemName(e.id) or (itemName(e.id)); if ns.isStr(n) and ns.Fold(n):find(q, 1, true) then return true end end
    return false
  end
  local function matches(sl) return matchRow(sl.row) end
  -- (emplacement ouvert : celui d'avant s'il existe encore, sinon le premier ; recherche : un de ceux qu'elle trouve)
  local open1
  for _, sl in ipairs(slots) do if sl.key == S.slot then open1 = sl end end
  if not open1 or (q ~= "" and not matches(open1)) then
    local hit
    for _, sl in ipairs(slots) do if matches(sl) then hit = hit or sl end end
    open1 = hit or open1
  end
  open1 = open1 or slots[1]
  S.slot = open1 and open1.key or nil
  local sel
  if open1 then for _, e in ipairs(open1.row.items) do if e.id == S.sel then sel = e end end end
  sel = sel or (open1 and open1.e) or nil
  S.sel = sel and sel.id or nil

  local c = v.center
  local short, long = origin(board)
  c.tip = long
  local found = 0
  for _, sl in ipairs(slots) do if matches(sl) then found = found + 1 end end
  v.found = found -- (tests)

  -- Le bandeau : classe, spé, liste à gauche ; ce qui est à toi et où aller d'abord à droite
  local PAD, CAP = 12, 58
  local side = w >= 820 and 336 or 0 -- (fenêtre étroite : le résumé passe sous les boutons)
  local x0 = PAD + CAP
  local cw = math.max(260, w - x0 - PAD - (side > 0 and side + 20 or 0))
  local y = 10
  local function cap(i, rowH) v.caps[i]:ClearAllPoints(); v.caps[i]:SetPoint("LEFT", v.band, "TOPLEFT", PAD, -(y + rowH / 2)); v.caps[i]:SetTextColor(rgb(s.muted)) end
  cap(1, 38)
  for i, b in ipairs(v.classes) do
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", x0 + (i - 1) * 42, -y); b:SetSize(38, 38)
    b.icon:SetTexture(classIcon(b.class))
    b.on, b.mine, b.tip = S.class == b.class, b.class == myClass(), ns.BisClassName(b.class)
    b:Paint(); b:Show()
  end
  y = y + 38 + 8
  cap(2, 30)
  local keys, names = ns.BisProfiles(S.class), ns._BisNavNames(S.class)
  local x = 0
  for i, k in ipairs(keys) do
    local b = v.specs[i]
    if not b then
      b = makeTab(v.band, "spec"); v.specs[i] = b
      b.icon:SetPoint("LEFT", 6, 0); b.icon:SetSize(20, 20); b.t:SetPoint("LEFT", b.icon, "RIGHT", 7, 0); b.dot:SetPoint("CENTER", b, "TOPRIGHT", -2, -2)
      b:SetScript("OnClick", function(self) if S.key ~= self.key then open(self.key) end end)
    end
    b.key = k
    b.icon:SetTexture(specIcon(k, S.class)); b.t:SetText(names[k] or k)
    local full = select(2, ns.BisNames(k))
    b.tip = full ~= names[k] and full or false
    local tw = (b.t.GetUnboundedStringWidth or b.t.GetStringWidth)(b.t)
    local bw = math.floor(6 + 20 + 7 + (ns.isNum(tw) and tw > 0 and tw or 80) + 12)
    if x > 0 and x + bw > cw then x, y = 0, y + 34 end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", x0 + x, -y); b:SetSize(bw, 30)
    b.on, b.mine = S.key == k, k == home
    b:Paint(); b:Show()
    x = x + bw + 6
  end
  for i = #keys + 1, #v.specs do v.specs[i]:Hide() end
  y = y + 30 + 8
  cap(3, 28)
  x = 0
  local function putList(b)
    local tw = (b.t.GetUnboundedStringWidth or b.t.GetStringWidth)(b.t)
    local bw = math.floor((ns.isNum(tw) and tw > 0 and tw or 70) + 28)
    if x > 0 and x + bw > cw then x, y = 0, y + 32 end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", x0 + x, -y); b:SetSize(bw, 28)
    b:Paint(); b:Show()
    x = x + bw + 6
  end
  for _, b in ipairs(v.lists) do b.on = S.list == b.list; putList(b) end
  -- (montée de niveau : le menu porte le nom de la liste ouverte quand c'en est une)
  local more = v.more
  if #more.choices > 0 then
    local cur
    for _, ch in ipairs(more.choices) do if ch[1] == S.list then cur = ch[2] end end
    more.on = cur ~= nil
    more.t:SetText((cur or FrEn("Montée de niveau", "Levelling")) .. "  ▼")
    putList(more)
  end
  y = y + 28
  -- Ce qui est à toi, où aller d'abord
  local heads = ns.BisHeads(board)
  local have = 0
  if own then for _, e in ipairs(heads) do if ns.BisOwned(e.id) then have = have + 1 end end end
  v.have, v.heads = have, #heads -- (tests)
  local sx, sy -- (coin haut gauche du résumé, dans le bandeau)
  if side > 0 then sx, sy = w - PAD - side, 10 else sx, sy = x0, y + 10; y = y + 10 + 84 end
  local sw = side > 0 and side or math.min(336, cw)
  c.count:ClearAllPoints(); c.count:SetPoint("TOPLEFT", v.band, "TOPLEFT", sx, -sy)
  c.track:ClearAllPoints(); c.track:SetPoint("TOPLEFT", v.band, "TOPLEFT", sx, -(sy + 30)); c.track:SetWidth(sw)
  c.track:SetVertexColor(rgb(s.border, 0.9))
  if own and #heads > 0 then
    c.count:SetText(have .. " / " .. #heads); c.count:SetTextColor(rgb(have == #heads and GREEN or s.text))
    c.countSub:SetText(have == #heads and FrEn("tout est à toi", "all yours") or FrEn("premiers choix déjà à toi", "first picks already yours")); c.countSub:SetTextColor(rgb(s.muted))
    c.fill:SetWidth(math.max(1, sw * have / #heads)); c.fill:SetVertexColor(rgb(GREEN)); c.fill:SetShown(have > 0); c.track:Show()
  else
    c.count:SetText(tostring(#heads)); c.count:SetTextColor(rgb(s.text))
    c.countSub:SetText(#heads == 1 and FrEn("premier choix", "first pick") or FrEn("premiers choix", "first picks")); c.countSub:SetTextColor(rgb(s.muted))
    c.fill:Hide(); c.track:Hide()
  end
  local places = ns.BisPlaces(board)
  c.head:ClearAllPoints(); c.head:SetPoint("TOPLEFT", v.band, "TOPLEFT", sx, -(sy + 44))
  c.head:SetText(FrEn("OÙ ALLER D'ABORD", "WHERE TO GO FIRST")); c.head:SetTextColor(rgb(a)); c.head:SetShown(#places > 0)
  local pw3 = math.floor((sw - 12) / 3)
  for i, b in ipairs(v.places) do
    local pl = places[i]
    if pl then
      local pvp = pl.kind == "JcJ" and pl.rank > 0
      local shop = pl.kind == "JcJ" and ns._ShopOpen and ns.PageOn("pvpshop")
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", v.band, "TOPLEFT", sx + (i - 1) * (pw3 + 6), -(sy + 60)); b:SetSize(pw3, 26)
      b.icon:SetTexture(pl.kind == "Raid" and I .. "INV_Misc_Head_Dragon_01" or pl.kind == "Donjon" and I .. "INV_Misc_Key_10" or pl.kind == "Quête" and I .. "INV_Misc_Book_08" or pl.kind == "JcJ" and I .. "INV_BannerPVP_02" or I .. "INV_Misc_Bag_10")
      local name = pl.kind == pl.name and ns.Tr(pl.name) or pl.name
      b.t:SetText(name); b.t:SetTextColor(rgb(s.text))
      b.n:SetText(tostring(pl.n)); b.n:SetTextColor(rgb(a))
      b.go = pl.zid and ns.PageOn("instances") and function() hub.instSel, hub.instTab = pl.zid, "boss"; ns:ShowHub("instances") end or shop and function() ns._ShopOpen(false) end or false
      b.tip = name .. " : " .. ns.N(pl.n, FrEn("premier choix", "first pick"), FrEn("premiers choix", "first picks")) .. (pvp and " · " .. FrEn("jusqu'au rang ", "up to rank ") .. pl.rank or "")
        .. (pl.zid and b.go and "\n" .. ns.Tr("Clic : ouvrir ce donjon") or shop and "\n" .. FrEn("Clic : ouvrir les récompenses JcJ", "Click: open the PvP rewards") or "")
      b.place = pl -- (tests)
      b.hover = false
      b:Paint(); b:Show()
    else b.go, b.place = false, false; b:Hide() end
  end
  local bandH = math.max(y + 10, side > 0 and 106 or 0)
  v.band:SetHeight(bandH)
  -- (capture du 31/12/2026 : le bandeau et le panneau du milieu sortaient en blanc, jamais mis aux couleurs du thème)
  v.bandBox:SetColors(t.well, s.border); v.midBox:SetColors(t.well, s.border)
  v.painted = true
  y = bandH + 8
  -- Sous le bandeau : d'où vient le classement, le verdict des armes
  local hands = handsText(board)
  c.from:ClearAllPoints(); c.from:SetPoint("TOPLEFT", 12, -y); c.from:SetWidth(math.floor(w * 0.5))
  c.from:SetText(short); c.from:SetTextColor(rgb(s.muted))
  v.hands:ClearAllPoints(); v.hands:SetPoint("TOPRIGHT", -12, -y); v.hands:SetWidth(math.floor(w * 0.45))
  v.hands:SetText(hands); v.hands:SetTextColor(rgb(s.muted)); v.hands:SetShown(hands ~= "" and #slots > 0)
  y = y + 20

  -- Trois colonnes : les emplacements en cartes de chaque côté, l'emplacement ouvert au milieu
  local left, right = {}, {}
  for _, sl in ipairs(slots) do
    if sl.side == "L" then left[#left + 1] = sl elseif sl.side == "R" then right[#right + 1] = sl end
  end
  local nArmor = #left
  -- (les armes sous l'armure à gauche ; l'arme à distance, le carquois et les munitions à droite, sous les bijoux)
  for _, sl in ipairs(slots) do
    if sl.side == "B" then
      if sl.key == "ranged" or sl.key == "quiver" or sl.key == "ammo" then right[#right + 1] = sl else left[#left + 1] = sl end
    end
  end
  local hasWeapons = #left > nArmor
  local GAP = 14
  local cwd = math.floor(math.max(210, math.min(330, (w - 2 * GAP) * 0.3)))
  local mw = math.max(240, w - 2 * cwd - 2 * GAP)
  local top = y
  local avail = h - top
  local lines = math.max(#left + (hasWeapons and 0.6 or 0), #right, 1)
  local chh = math.max(34, math.min(60, math.floor(avail / lines)))
  local used = {}
  for k in pairs(v.cells) do used[k] = false end
  local function card(sl, x, yy)
    local b = v.cells[sl.key]
    if not b then b = makeCard(v); v.cells[sl.key] = b end
    used[sl.key] = true
    b.isz = chh - 4 - 12
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -yy); b:SetSize(cwd, chh - 4)
    local label = ns.Tr(sl.label)
    local tip = sl.row.hand == "tie" and FrEn("au choix", "either") or sl.row.extra and FrEn("selon ton arme", "to match your weapon") or false
    b:Fill(sl.e, sl.key, "", "L", board, own, wish, open1 == sl, not matches(sl))
    local owned = own and ns.BisOwned(sl.e.id)
    local tag = owned and FrEn("À TOI", "YOURS") or wish[sl.e.id] and FrEn("EN SOUHAITS", "ON WISHLIST") or tip and ns.UpperFR(tip) or false
    local tc = owned and GREEN or wish[sl.e.id] and { 1, 0.82, 0 } or s.muted
    b.tag = tag
    b.label:SetText(ns.UpperFR(label))
    b.qb:ClearAllPoints(); b.qb:SetPoint("LEFT", 12, 0)
    b.label:ClearAllPoints(); b.label:SetPoint("BOTTOMLEFT", b.qb, "RIGHT", 10, 3); b.label:SetWidth(0)
    b.name:ClearAllPoints(); b.name:SetPoint("TOPLEFT", b.qb, "RIGHT", 10, -1); b.name:SetWidth(cwd - b.isz - 12 - 10 - 8)
    local lw = (b.label.GetUnboundedStringWidth or b.label.GetStringWidth)(b.label)
    b.tagT:ClearAllPoints(); b.tagT:SetPoint("LEFT", b.label, "LEFT", (ns.isNum(lw) and lw > 0 and lw or 60) + 14, 0)
    b.tagT:SetText(tag or ""); b.tagT:SetTextColor(rgb(tc)); b.tagT:SetShown(tag and true or false)
    b.tagBg:SetVertexColor(tc[1], tc[2], tc[3], 0.16); b.tagBg:SetShown(tag and true or false)
    b.slotName = label .. (tip and " · " .. tip or "")
    b.card.state:SetVertexColor(owned and 0.35 or 1, owned and 1 or 0.82, owned and 0.45 or 0, (owned or wish[sl.e.id]) and 1 or 0)
    b.first = sl.e.id -- (tests : le premier choix de l'emplacement)
    b:Paint()
  end
  local yy = top
  for i, sl in ipairs(left) do
    if i == nArmor + 1 then
      v.heads2[1]:ClearAllPoints(); v.heads2[1]:SetPoint("LEFT", v, "TOPLEFT", 2, -(yy + chh * 0.3))
      yy = yy + math.floor(chh * 0.6)
    end
    card(sl, 0, yy); yy = yy + chh
  end
  v.heads2[1]:SetText(FrEn("ARMES", "WEAPONS")); v.heads2[1]:SetTextColor(rgb(s.muted)); v.heads2[1]:SetShown(hasWeapons)
  v.heads2[2]:Hide(); v.heads2[3]:Hide()
  yy = top
  for _, sl in ipairs(right) do card(sl, w - cwd, yy); yy = yy + chh end
  for k, b in pairs(v.cells) do if not used[k] then b.entry, b.data = false, nil; b:Hide(); v.cells[k] = nil end end

  -- Au milieu : l'emplacement ouvert — le meilleur choix en grand, puis les autres
  local mid = v.mid
  mid:ClearAllPoints(); mid:SetPoint("TOPLEFT", cwd + GAP, -top); mid:SetSize(mw, math.max(120, avail - 4))
  mid:SetShown(open1 ~= nil)
  for i = 1, #v.picks do v.picks[i] = nil end
  if open1 then
    local row = open1.row
    local tip = row.hand == "tie" and FrEn("au choix", "either") or row.extra and FrEn("selon ton arme", "to match your weapon") or false
    mid.title:SetText(ns.UpperFR(ns.Tr(row.label)) .. (tip and "  |cff9d9d9d· " .. tip .. "|r" or "")); mid.title:SetTextColor(rgb(a))
    -- (ta classe : ce que tu portes là, pour comparer d'un coup d'œil)
    local worn = ""
    local inv = own and INV[open1.key]
    if inv then
      local link = slotLink(inv)
      local id = link and ns.GetItemID(link)
      if id and id == open1.e.id then worn = "|cff59ff73" .. FrEn("Tu portes déjà le meilleur choix.", "You already wear the best pick.") .. "|r"
      elseif id then
        local name, q = itemName(id, link)
        local qc = QCOLOR[q or 1] or QCOLOR[1]
        worn = FrEn("Tu portes : ", "You wear: ") .. string.format("|cff%02x%02x%02x%s|r", math.floor(qc[1] * 255), math.floor(qc[2] * 255), math.floor(qc[3] * 255), name or "")
      else worn = FrEn("Tu ne portes rien ici.", "You wear nothing here.") end
    end
    mid.worn:SetText(worn); mid.worn:SetTextColor(rgb(s.muted)); mid.worn:SetShown(worn ~= "")
    local my = worn ~= "" and 58 or 38
    local n = #row.items
    local heroH = 84
    local restH = math.max(120, avail - 4) - my - heroH - 34
    local rr = n > 1 and math.max(38, math.min(64, math.floor(restH / (n - 1)))) or 0
    while n > 1 and (n - 1) * rr > restH do n = n - 1 end
    for k = 1, n do
      local e = row.items[k]
      local b = mid.rows[k]
      if not b then b = makePick(mid, k == 1); mid.rows[k] = b end
      local hh = k == 1 and heroH or rr - 4
      b.isz = k == 1 and 54 or math.min(40, hh - 10)
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", 14, -(k == 1 and my or my + heroH + 34 + (k - 2) * rr)); b:SetSize(mw - 28, hh)
      -- (anneaux, bijoux : les deux premières pièces se portent ensemble, chacune son emplacement)
      local key = (row.pair and k == 2 and SIDE_OF[row.slot .. "2"]) and row.slot .. "2" or row.slot
      b:Fill(e, key, "", "L", board, own, wish, sel == e, false)
      b.slotName = false
      b.qb:ClearAllPoints(); b.qb:SetPoint("LEFT", 58, 0)
      local tw = mw - 28 - 58 - b.isz - 12 - 48
      if b.tagT then b.tagT:Hide(); b.tagBg:Hide() end
      b.name:ClearAllPoints(); b.name:SetPoint("TOPLEFT", b.qb, "TOPRIGHT", 12, k == 1 and -4 or 0); b.name:SetWidth(tw)
      b.label:ClearAllPoints(); b.label:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -4); b.label:SetWidth(tw)
      b.label:SetText(b.from or ""); b.label:SetShown(hh >= 40)
      -- (rang : « BiS » pour le premier — et le deuxième d'une paire, qui se porte avec lui ; « = » : pas départagés)
      local tie = board.from == "guides" and not e.fill and row.items[k - 1] and not row.items[k - 1].fill and row.items[k - 1].rank == e.rank
      local best = k == 1 or (row.pair and k == 2)
      b.num:SetText(best and "BiS" or (tie and "=" or "#") .. k); b.num:SetTextColor(rgb(best and { 1, 0.82, 0.3 } or s.muted))
      local sh = share(e, row, board)
      b.share = sh or false
      local bw = math.min(150, tw)
      b.track:ClearAllPoints(); b.track:SetPoint("BOTTOMLEFT", b.qb, "BOTTOMRIGHT", 12, k == 1 and 4 or 0); b.track:SetWidth(bw); b.track:SetVertexColor(rgb(s.border, 0.9))
      b.track:SetShown(sh ~= nil and hh >= 52)
      b.fill:SetWidth(math.max(1, bw * (sh or 0))); b.fill:SetVertexColor(1, 0.82, 0.3, 1); b.fill:SetShown(sh ~= nil and hh >= 52)
      b.plus.on = wish[e.id] and true or false; b.plus.hover = false; b.plus:Paint()
      b.star:Hide() -- (l'étoile des souhaits est sur le bouton de droite)
      b:Paint()
      v.picks[#v.picks + 1] = b
    end
    for k = n + 1, #mid.rows do mid.rows[k].entry, mid.rows[k].data = false, nil; mid.rows[k]:Hide() end
    mid.others:ClearAllPoints(); mid.others:SetPoint("TOPLEFT", 16, -(my + heroH + 12))
    mid.others:SetText(FrEn("AUTRES CHOIX", "OTHER PICKS")); mid.others:SetTextColor(rgb(s.muted)); mid.others:SetShown(n > 1)
    -- (le panneau s'arrête sous son dernier choix : pas de grand vide dessous)
    mid:SetHeight(math.min(math.max(120, avail - 4), my + heroH + (n > 1 and 34 + (n - 1) * rr or 0) + 12))
  end
  v.none:ClearAllPoints(); v.none:SetWidth(w - 40)
  if #slots == 0 then v.none:SetPoint("TOP", v, "TOP", 0, -(y + 40)) else v.none:SetPoint("BOTTOM", v, "BOTTOM", 0, 4) end
  v.none:SetText(#slots == 0 and FrEn("Rien à montrer pour cette spé et cette liste.", "Nothing to show for this spec and this list.")
    or FrEn("Aucun objet ne correspond à ta recherche.", "No item matches your search."))
  v.none:SetTextColor(rgb(s.muted)); v.none:SetShown(#slots == 0 or (q ~= "" and found == 0))
  -- (pas de fiche à droite sur cette page : tout est au survol)
  hub.selKey = false
  return board, short
end

---------------------------------------------------------------------------
-- La page
---------------------------------------------------------------------------
PAGE_FUNCS.bis = function()
  clearToolbar()
  ensure()
  local board = ns.BisBoard(S.key, S.list)
  local cName, sName = ns.BisNames(S.key)
  hub.pageTitle:SetText(cName .. " · " .. sName)
  local own = board.class == myClass()
  local todo = {}
  if own then
    for _, e in ipairs(ns.BisHeads(board)) do
      -- (pièce portée au niveau 40 seulement : pas dans les souhaits d'un personnage plus bas)
      local tooEarly = e.late and (UnitLevel("player") or 60) < 40
      if not ns.BisOwned(e.id) and not e.soon and not tooEarly and not ns:HubWishlist()[e.id] then todo[#todo + 1] = e.id end
    end
    if #todo > 0 then
      toolButton(1, "Premiers choix en souhaits", 190, function()
        for _, id in ipairs(todo) do if not ns:HubWishlist()[id] then ns:ToggleWish(id, ns:PlanForKey()) end end
        ns.Notice(string.format(FrEn("%d objets ajoutés à ta liste de souhaits.", "%d items added to your wishlist."), #todo))
        ns:ShowHub("bis")
      end, nil, "ghost").tip = "Ajoute à ta liste de souhaits les premiers choix que tu n'as pas encore"
    end
  end
  hub.pageSub:SetText(FrEn("Le meilleur choix de chaque emplacement. Clique sur un emplacement pour voir les autres.", "The best pick for each slot. Click a slot to see the others."))
  -- La vue prend toute la page : le bandeau des choix en haut, les trois colonnes dessous
  hub.scroll:Hide()
  ns._HideRows()
  if hub.detail then hub.detail:Hide() end
  V = V or build()
  V:ClearAllPoints()
  V:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP)
  V:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", 0, 0)
  V:Show()
  -- (objet choisi à l'instant par un clic ailleurs dans la fenêtre : il ouvre son emplacement)
  local clicked = tonumber(tostring(hub.selKey or ""):match("^i(%d+)$"))
  if clicked and clicked ~= S.sel then
    for _, sl in ipairs((dollSlots(board))) do for _, e in ipairs(sl.row.items) do if e.id == clicked and (sl.e.id == clicked or not S.slot) then S.slot, S.sel = sl.key, clicked end end end
    for _, sl in ipairs((dollSlots(board))) do for _, e in ipairs(sl.row.items) do if e.id == clicked and S.sel ~= clicked then S.slot, S.sel = sl.key, clicked end end end
  end
  draw()
end
end)
