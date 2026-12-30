-- FORGEVER — onglet « BiS » : le meilleur équipement de chaque classe et de chaque spé, en mannequin (30/12/2026, « il
-- faut réorganiser les BiS d'une autre manière, beaucoup plus pro et intuitive » ; choix : « Mannequin », « En haut,
-- icônes » ; à corriger : trop de texte, l'essentiel ne se voit pas, navigation confuse, pas assez beau).
-- 31/12/2026, « ça ne va pas du tout », « il faut que ce soit exactement comme la présentation du personnage », choix
-- « Mannequin 3D rempli » : à gauche, le même cadre que la page Équipement — décor de la race, ton personnage en 3D qui
-- porte les premiers choix, les pièces en deux colonnes et les armes en bas ; dessous, ce qui est déjà à toi et où aller
-- d'abord. À droite : les classes, les spés, les listes, puis tous les choix de chaque emplacement, visibles d'un coup.
-- Un clic sur un choix : ton personnage l'essaie. Calcul : Bis.lua. (Du 24 au 30/12/2026 : un tableau par emplacement,
-- classes dans la colonne de gauche ; le 30 : des cases autour de l'emblème de la spé.)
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
  -- (Ctrl, Alt, Maj + clic : cabine d'essayage du jeu, liens, partager — le personnage de la page ne change pas)
  if (IsControlKeyDown and IsControlKeyDown()) or (IsAltKeyDown and IsAltKeyDown()) or (IsShiftKeyDown and IsShiftKeyDown()) then return end
  S.slot, S.sel = slot, e.id
  draw()
end
-- Une case d'objet : icône au bord de sa qualité, coche « à toi », étoile « en souhaits ». Sert au mannequin et aux autres choix.
local function makeItem(parent)
  local b = CreateFrame("Button", nil, parent)
  b.isHead, b.hover, b.why, b.from, b.entry, b.slot, b.on, b.side, b.dim, b.isz, b.slotName = false, false, false, false, false, false, false, "L", false, false, false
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
  b.name = text(b, "GameFontHighlight", 12, "medium")
  b:SetScript("OnEnter", function(self)
    self.hover = true; self:Paint()
    if not (self.data and GameTooltip) then return end
    GameTooltip:SetOwner(self, self.side == "R" and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
    pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.data.id)
    if self.slotName then GameTooltip:AddLine(self.slotName, 0.6, 0.8, 1) end
    if self.why then GameTooltip:AddLine(self.why, 1, 0.82, 0) end
    if self.from then GameTooltip:AddLine(self.from, 0.75, 0.75, 0.8, true) end
    GameTooltip:AddLine(FrEn("Clic : ton personnage l'essaie · Maj + clic : lien · clic droit : liste de souhaits", "Click: your character tries it on · Shift-click: link · right-click: wishlist"), 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); if GameTooltip then GameTooltip:Hide() end end)
  b:SetScript("OnClick", function(self, button) if self.entry then pick(self.entry, self.slot, button, self) end end)
  function b:Paint()
    local s, a = skin(), accent()
    if self.on then self.bg:SetVertexColor(a[1], a[2], a[3]); self.bg:SetAlpha(0.14)
    elseif self.hover then self.bg:SetVertexColor(rgb(s.hover)); self.bg:SetAlpha(0.6) else self.bg:SetAlpha(0) end
    self.ring:SetVertexColor(a[1], a[2], a[3], self.on and 1 or 0)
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
    local w, isz = self:GetWidth(), side == "P" and (self.isz or 28) or side == "D" and 44 or ICON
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
  b.t, b.icon, b.dot, b.class, b.key, b.list = false, false, false, false, false, false
  b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 3); b.bg:SetAllPoints(); b.bg:SetTexture(WHITE)
  b.bar = b:CreateTexture(nil, "ARTWORK", nil, 3); b.bar:SetTexture(WHITE); b.bar:SetHeight(2); b.bar:SetPoint("BOTTOMLEFT", 2, 0); b.bar:SetPoint("BOTTOMRIGHT", -2, 0)
  if kind ~= "list" then
    b.icon = b:CreateTexture(nil, "ARTWORK", nil, 2); pcall(b.icon.SetTexCoord, b.icon, 0.08, 0.92, 0.08, 0.92)
    b.dot = b:CreateTexture(nil, "OVERLAY", nil, 3); b.dot:SetSize(10, 10); b.dot:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1") -- (ta classe, ta spé)
  end
  if kind ~= "class" then b.t = text(b, "GameFontHighlight", 12, "medium"); b.t:SetWordWrap(false) end
  function b:Paint()
    local s, a = skin(), accent()
    if self.on then self.bg:SetVertexColor(a[1], a[2], a[3]); self.bg:SetAlpha(0.16)
    elseif self.hover then self.bg:SetVertexColor(rgb(s.hover)); self.bg:SetAlpha(0.6) else self.bg:SetAlpha(0) end
    self.bar:SetVertexColor(a[1], a[2], a[3], self.on and 1 or 0)
    if self.t then self.t:SetTextColor(rgb(self.on and s.text or s.muted)) end
    if self.icon then self.icon:SetAlpha((self.on or self.hover) and 1 or 0.7); if self.icon.SetDesaturated then pcall(self.icon.SetDesaturated, self.icon, not (self.on or self.hover or self.mine)) end end
    if self.dot then self.dot:SetShown(self.mine and true or false) end
  end
  b:SetScript("OnEnter", function(self)
    self.hover = true; self:Paint()
    if self.tip and GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine(self.tip, 1, 0.82, 0); GameTooltip:Show() end
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Paint(); if GameTooltip then GameTooltip:Hide() end end)
  return b
end

local AW = 500 -- (largeur du cadre du personnage : celle de la page Équipement)
local function build()
  local v = CreateFrame("Frame", nil, hub.body)
  v.classes, v.specs, v.lists, v.cells, v.picks, v.places, v.rows = {}, {}, {}, {}, {}, {}, {}
  v.sized, v.worn, v.have, v.heads, v.found = false, false, 0, 0, 0
  -- À gauche : le cadre de la page Équipement — décor de la race, personnage en 3D, pièces autour
  local box = CreateFrame("Frame", nil, v); v.box = box
  box:SetPoint("TOPLEFT", 0, 0); box:SetSize(AW, 500)
  v.panel = box:CreateTexture(nil, "BACKGROUND", nil, -4); v.panel:SetAllPoints(); v.panel:SetTexture(WHITE)
  v.panel:SetVertexColor(PANEL_RGB[1], PANEL_RGB[2], PANEL_RGB[3], 0.97)
  v.edges = {}
  for k, pt in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 }, { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
    local t = box:CreateTexture(nil, "BORDER"); t:SetTexture(WHITE); t:SetPoint(pt[1]); t:SetPoint(pt[2])
    if pt[3] then t:SetWidth(pt[3]) else t:SetHeight(pt[4]) end
    v.edges[k] = t
  end
  v.bg = raceBackdrop(box, 500)
  local lvl = ns.isNum(v.bg:GetFrameLevel()) and v.bg:GetFrameLevel() or 1
  local top = CreateFrame("Frame", nil, box); top:SetAllPoints(); top:SetFrameLevel(lvl + 4)
  -- En tête, à la place du portrait et du nom : l'emblème de la spé, son nom, sa classe et la liste
  local c = CreateFrame("Frame", nil, v)
  c.tip = false
  c.emblem = top:CreateTexture(nil, "ARTWORK", nil, 1); c.emblem:SetSize(56, 56); c.emblem:SetPoint("TOPLEFT", 90, -10)
  pcall(c.emblem.SetTexCoord, c.emblem, 0.08, 0.92, 0.08, 0.92)
  c.ring = top:CreateTexture(nil, "ARTWORK", nil, 0); c.ring:SetTexture(MEDIA .. "circle"); c.ring:SetSize(60, 60); c.ring:SetPoint("CENTER", c.emblem, "CENTER")
  c.title = text(top, "GameFontNormal", 17, "bold"); c.title:SetPoint("TOPLEFT", c.emblem, "TOPRIGHT", 12, -1); c.title:SetWidth(250); c.title:SetJustifyH("LEFT"); c.title:SetWordWrap(false)
  c.sub = text(top, "GameFontNormal", 13, "medium"); c.sub:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -3); c.sub:SetWidth(250); c.sub:SetJustifyH("LEFT"); c.sub:SetWordWrap(false)
  c.from = text(top, "GameFontHighlightSmall", 11); c.from:SetPoint("TOPLEFT", c.sub, "BOTTOMLEFT", 0, -3); c.from:SetWidth(250); c.from:SetJustifyH("LEFT"); c.from:SetWordWrap(false)
  for _, t in ipairs({ c.title, c.sub, c.from }) do pcall(t.SetShadowOffset, t, 1, -1); pcall(t.SetShadowColor, t, 0, 0, 0, 1) end
  -- (d'où vient le classement : la phrase entière au survol de l'en-tête)
  c.info = CreateFrame("Button", nil, top); c.info:SetPoint("TOPLEFT", c.emblem, "TOPLEFT", -4, 4); c.info:SetSize(330, 64)
  c.info:SetScript("OnEnter", function(self)
    if not (c.tip and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT"); GameTooltip:AddLine(FrEn("D'où vient ce classement", "Where this ranking comes from"), 1, 0.82, 0)
    GameTooltip:AddLine(c.tip, 1, 1, 1, true); GameTooltip:Show()
  end)
  c.info:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  -- Le personnage : le tien, habillé des premiers choix ; glisser pour le tourner
  local m = CreateFrame("DressUpModel", nil, box)
  ns.Fade3D(m)
  m:SetPoint("TOP", box, "TOP", 0, -64); m:SetPoint("BOTTOM", box, "BOTTOM", 0, 64); m:SetWidth(ns._ARMORY_MODEL_W or 342)
  m:SetFrameLevel(lvl + 4)
  m:EnableMouse(true)
  m.facing, m.dragX = 0, false
  m:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
  m:SetScript("OnMouseUp", function(self) self.dragX = false end)
  m:SetScript("OnHide", function(self) self.dragX = false; v.worn = false end)
  m:SetScript("OnUpdate", function(self)
    if not self.dragX then return end
    local x = GetCursorPosition()
    self.facing = self.facing + (x - self.dragX) * 0.012
    self.dragX = x
    pcall(self.SetFacing, self, self.facing)
  end)
  v.model = m
  v.over = CreateFrame("Frame", nil, box); v.over:SetAllPoints(box); v.over:SetFrameLevel(lvl + 9)
  -- Sous le cadre : ce qui est déjà à toi, et où aller d'abord
  local st = CreateFrame("Frame", nil, v); v.under = st
  st:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -8); st:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 0, -8); st:SetHeight(52)
  v.underBox = ns.Theme.box(st, "BACKGROUND", 8)
  c.count = text(st, "GameFontHighlightLarge", 20, "bold"); c.count:SetPoint("TOPLEFT", 14, -7); c.count:SetJustifyH("LEFT")
  c.countSub = text(st, "GameFontHighlightSmall", 10); c.countSub:SetPoint("LEFT", c.count, "RIGHT", 6, -2); c.countSub:SetWidth(84); c.countSub:SetJustifyH("LEFT")
  c.track = st:CreateTexture(nil, "ARTWORK", nil, 1); c.track:SetTexture(WHITE); c.track:SetHeight(4); c.track:SetPoint("BOTTOMLEFT", 14, 9); c.track:SetWidth(130)
  c.fill = st:CreateTexture(nil, "ARTWORK", nil, 2); c.fill:SetTexture(WHITE); c.fill:SetHeight(4); c.fill:SetPoint("LEFT", c.track, "LEFT", 0, 0)
  c.head = text(st, "GameFontHighlightSmall", 10, "bold"); c.head:SetPoint("TOPLEFT", 168, -7); c.head:SetJustifyH("LEFT"); c.head:SetWordWrap(false)
  for i = 1, 3 do
    local b = CreateFrame("Button", nil, st)
    b.go, b.tip, b.hover, b.place = false, false, false, false
    b:SetSize(106, 24); b:SetPoint("BOTTOMLEFT", 164 + (i - 1) * 110, 5)
    b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 3); b.bg:SetAllPoints(); b.bg:SetTexture(WHITE)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(16, 16); b.icon:SetPoint("LEFT", 5, 0); pcall(b.icon.SetTexCoord, b.icon, 0.08, 0.92, 0.08, 0.92)
    b.n = text(b, "GameFontHighlightSmall", 11, "bold"); b.n:SetPoint("RIGHT", -6, 0); b.n:SetJustifyH("RIGHT")
    b.t = text(b, "GameFontHighlight", 11, "medium"); b.t:SetPoint("LEFT", b.icon, "RIGHT", 5, 0); b.t:SetPoint("RIGHT", b.n, "LEFT", -4, 0); b.t:SetJustifyH("LEFT"); b.t:SetWordWrap(false)
    b:SetScript("OnEnter", function(self)
      self.hover = true; self.bg:SetAlpha(self.go and 0.6 or 0.25)
      if self.tip and GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(self.tip, 1, 0.82, 0, true); GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function(self) self.hover = false; self.bg:SetAlpha(0.25); if GameTooltip then GameTooltip:Hide() end end)
    b:SetScript("OnClick", function(self) if self.go then self.go() end end)
    v.places[i] = b
  end
  v.center = c
  v.hands = text(v, "GameFontHighlightSmall", 11, "medium"); v.hands:SetPoint("TOP", st, "BOTTOM", 0, -7); v.hands:SetWidth(AW); v.hands:SetJustifyH("CENTER"); v.hands:SetWordWrap(false)
  -- À droite : les classes, les spés, les listes, puis tous les choix de chaque emplacement
  v.line = v:CreateTexture(nil, "ARTWORK"); v.line:SetTexture(WHITE); v.line:SetHeight(1)
  for i, class in ipairs(CLASS_ORDER) do
    local b = makeTab(v, "class"); b.class = class
    b.icon:SetPoint("CENTER"); b.icon:SetSize(28, 28); b.dot:SetPoint("CENTER", b, "TOPRIGHT", -4, -4)
    b:SetScript("OnClick", function(self) if S.class ~= self.class then open((ns.CLASSES[self.class] or {}).default) end end)
    v.classes[i] = b
  end
  for _, l in ipairs(ns.BIS_LISTS) do
    local b = makeTab(v, "list"); b.list = l[1]
    b.t:SetPoint("CENTER", 0, 1); b.t:SetText(ns.Tr(l[2]))
    b:SetScript("OnClick", function(self) if S.list ~= self.list then S.list = self.list; S.sel, S.slot = nil, nil; hub.selKey = false; ns:ShowHub("bis") end end)
    v.lists[#v.lists + 1] = b
  end
  v.cols = {}
  for i = 1, 4 do v.cols[i] = text(v, "GameFontHighlightSmall", 10, "bold"); v.cols[i]:SetJustifyH("LEFT"); v.cols[i]:SetWordWrap(false) end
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
-- Une ligne de la liste de droite : le nom de l'emplacement, puis ses choix côte à côte
local function makeRow(v)
  local r = CreateFrame("Frame", nil, v)
  r.picks, r.row, r.open = {}, false, false
  r.bg = r:CreateTexture(nil, "BACKGROUND", nil, 2); r.bg:SetAllPoints(); r.bg:SetTexture(WHITE)
  r.label = text(r, "GameFontHighlight", 12, "medium"); r.label:SetPoint("LEFT", 8, 0); r.label:SetWidth(84); r.label:SetJustifyH("LEFT"); r.label:SetWordWrap(false)
  return r
end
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

-- Le personnage porte les premiers choix ; l'objet choisi dans la liste prend la place du premier de son emplacement
local function dress(v, slots, sel)
  local ids = {}
  for _, sl in ipairs(slots) do
    local e = sl.e
    if sel and sl.key == S.slot then e = sel end
    if not e.d.names then ids[#ids + 1] = e.id end -- (carquois et munitions : rien à porter)
  end
  local key = S.key .. "|" .. S.list .. "|" .. table.concat(ids, ",")
  if v.worn == key then return end
  v.worn = v.model:IsVisible() and key or false
  local m = v.model
  pcall(m.SetUnit, m, "player")
  if m.RefreshCamera then pcall(m.RefreshCamera, m) end
  pcall(m.SetFacing, m, m.facing or 0)
  pcall(m.Undress, m)
  for _, id in ipairs(ids) do pcall(m.TryOn, m, "item:" .. id) end
  v.wornIds = ids -- (tests)
end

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

  -- À gauche : le cadre du personnage
  local boxH = math.max(300, math.min(740, h - 22 - 68))
  v.box:SetHeight(boxH)
  if v.bg.setH then pcall(v.bg.setH, boxH) end
  for _, e in ipairs(v.edges) do e:SetVertexColor(rgb(s.border)) end
  local c = v.center
  local cName, sName = ns.BisNames(S.key)
  local short, long = origin(board)
  c.tip = long
  c.emblem:SetTexture(specIcon(S.key, S.class)); c.ring:SetVertexColor(rgb(a))
  c.title:SetText(sName); c.title:SetTextColor(rgb(a))
  c.sub:SetText(cName .. " · " .. listName(S.list)); c.sub:SetTextColor(rgb(s.text))
  c.from:SetText(short); c.from:SetTextColor(rgb(s.muted))
  local step = math.max(46, (boxH - 14 - 44 - 14) / 7)
  local used, found = {}, 0
  for _, sl in ipairs(slots) do if matches(sl) then found = found + 1 end end
  v.found = found -- (tests)
  for _, sl in ipairs(slots) do
    local b = v.cells[sl.key]
    if not b then b = makeItem(v.over); v.cells[sl.key] = b end
    used[sl.key] = true
    b:ClearAllPoints(); b:SetSize(48, 48)
    if sl.side == "L" then b:SetPoint("TOPLEFT", v.box, "TOPLEFT", 10, -12 - (sl.at - 1) * step)
    elseif sl.side == "R" then b:SetPoint("TOPRIGHT", v.box, "TOPRIGHT", -10, -12 - (sl.at - 1) * step)
    else b:SetPoint("BOTTOM", v.box, "BOTTOM", (sl.at - (nb + 1) / 2) * 56, 12) end
    local label = ns.Tr(sl.label)
    if sl.row.hand == "tie" then label = label .. " · " .. FrEn("au choix", "either") elseif sl.row.extra then label = label .. " · " .. FrEn("selon ton arme", "to match your weapon") end
    -- (emplacement ouvert et autre choix essayé : la case montre ce que porte le personnage)
    local e = (open1 == sl and sel) or sl.e
    b:Fill(e, sl.key, label, "D", board, own, wish, open1 == sl, not matches(sl))
    b.slotName = label
    b.first = sl.e.id -- (tests : le premier choix de l'emplacement)
  end
  for k, b in pairs(v.cells) do if not used[k] then b.entry, b.data = false, nil; b:Hide() end end
  -- Sous le cadre : ce qui est à toi, où aller d'abord, le verdict des armes
  local heads = ns.BisHeads(board)
  local have = 0
  if own then for _, e in ipairs(heads) do if ns.BisOwned(e.id) then have = have + 1 end end end
  v.have, v.heads = have, #heads -- (tests)
  c.track:SetVertexColor(rgb(s.border, 0.9))
  if own and #heads > 0 then
    c.count:SetText(have .. " / " .. #heads); c.count:SetTextColor(rgb(have == #heads and GREEN or s.text))
    c.countSub:SetText(have == #heads and FrEn("tout est à toi", "all yours") or FrEn("premiers choix déjà à toi", "first picks already yours")); c.countSub:SetTextColor(rgb(s.muted))
    c.fill:SetWidth(math.max(1, 130 * have / #heads)); c.fill:SetVertexColor(rgb(GREEN)); c.fill:SetShown(have > 0); c.track:Show()
  else
    c.count:SetText(tostring(#heads)); c.count:SetTextColor(rgb(s.text))
    c.countSub:SetText(#heads == 1 and FrEn("premier choix", "first pick") or FrEn("premiers choix", "first picks")); c.countSub:SetTextColor(rgb(s.muted))
    c.fill:Hide(); c.track:Hide()
  end
  local places = ns.BisPlaces(board)
  c.head:SetText(FrEn("OÙ ALLER D'ABORD", "WHERE TO GO FIRST")); c.head:SetTextColor(rgb(a)); c.head:SetShown(#places > 0)
  for i, b in ipairs(v.places) do
    local pl = places[i]
    if pl then
      local pvp = pl.kind == "JcJ" and pl.rank > 0
      local shop = pl.kind == "JcJ" and ns._ShopOpen and ns.PageOn("pvpshop")
      b.bg:SetVertexColor(rgb(t.row)); b.bg:SetAlpha(0.25)
      b.icon:SetTexture(pl.kind == "Raid" and I .. "INV_Misc_Head_Dragon_01" or pl.kind == "Donjon" and I .. "INV_Misc_Key_10" or pl.kind == "Quête" and I .. "INV_Misc_Book_08" or pl.kind == "JcJ" and I .. "INV_BannerPVP_02" or I .. "INV_Misc_Bag_10")
      local name = pl.kind == pl.name and ns.Tr(pl.name) or pl.name
      b.t:SetText(name); b.t:SetTextColor(rgb(s.text))
      b.n:SetText(tostring(pl.n)); b.n:SetTextColor(rgb(a))
      b.go = pl.zid and ns.PageOn("instances") and function() hub.instSel, hub.instTab = pl.zid, "boss"; ns:ShowHub("instances") end or shop and function() ns._ShopOpen(false) end or false
      b.tip = name .. " : " .. ns.N(pl.n, FrEn("premier choix", "first pick"), FrEn("premiers choix", "first picks")) .. (pvp and " · " .. FrEn("jusqu'au rang ", "up to rank ") .. pl.rank or "")
        .. (pl.zid and b.go and "\n" .. ns.Tr("Clic : ouvrir ce donjon") or shop and "\n" .. FrEn("Clic : ouvrir les récompenses JcJ", "Click: open the PvP rewards") or "")
      b.place = pl -- (tests)
      b:Show()
    else b.go, b.place = false, false; b:Hide() end
  end
  local hands = handsText(board)
  v.hands:SetText(hands); v.hands:SetTextColor(rgb(s.muted)); v.hands:SetShown(hands ~= "" and #slots > 0)
  v.box:SetShown(#slots > 0); v.under:SetShown(#slots > 0)
  if #slots > 0 then dress(v, slots, sel ~= (open1 and open1.e) and sel or nil) end

  -- À droite : classes, spés, listes
  local x0 = AW + 16
  local rw = math.max(300, w - x0)
  local y = 0
  for i, b in ipairs(v.classes) do
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", x0 + (i - 1) * 40, -y); b:SetSize(36, 36)
    b.icon:SetTexture(classIcon(b.class))
    b.on, b.mine, b.tip = S.class == b.class, b.class == myClass(), ns.BisClassName(b.class)
    b:Paint(); b:Show()
  end
  y = y + 40
  local keys, names = ns.BisProfiles(S.class), ns._BisNavNames(S.class)
  local x = 0
  for i, k in ipairs(keys) do
    local b = v.specs[i]
    if not b then
      b = makeTab(v, "spec"); v.specs[i] = b
      b.icon:SetPoint("LEFT", 6, 0); b.icon:SetSize(18, 18); b.t:SetPoint("LEFT", b.icon, "RIGHT", 6, 1); b.dot:SetPoint("CENTER", b.icon, "TOPRIGHT", 0, 0)
      b:SetScript("OnClick", function(self) if S.key ~= self.key then open(self.key) end end)
    end
    b.key = k
    b.icon:SetTexture(specIcon(k, S.class)); b.t:SetText(names[k] or k)
    local full = select(2, ns.BisNames(k))
    b.tip = full ~= names[k] and full or false
    local tw = (b.t.GetUnboundedStringWidth or b.t.GetStringWidth)(b.t)
    local bw = 18 + 6 + 6 + (ns.isNum(tw) and tw > 0 and tw or 80) + 10
    if x > 0 and x + bw > rw then x, y = 0, y + 28 end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", x0 + x, -y); b:SetSize(bw, 26)
    b.on, b.mine = S.key == k, k == home
    b:Paint(); b:Show()
    x = x + bw + 4
  end
  for i = #keys + 1, #v.specs do v.specs[i]:Hide() end
  y = y + 30
  x = 0
  for _, b in ipairs(v.lists) do
    local tw = (b.t.GetUnboundedStringWidth or b.t.GetStringWidth)(b.t)
    local bw = (ns.isNum(tw) and tw > 0 and tw or 70) + 20
    if x > 0 and x + bw > rw then x, y = 0, y + 26 end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", x0 + x, -y); b:SetSize(bw, 24)
    b.on = S.list == b.list
    b:Paint(); b:Show()
    x = x + bw + 2
  end
  y = y + 26
  v.line:ClearAllPoints(); v.line:SetPoint("TOPLEFT", x0, -y); v.line:SetPoint("TOPRIGHT", 0, -y); v.line:SetVertexColor(rgb(s.border, 0.8))
  y = y + 6

  -- Tous les choix de chaque emplacement, côte à côte : le meilleur d'abord
  local rows = {}
  for _, row in ipairs(board.rows or {}) do if not hiddenRow(row) and row.items[1] then rows[#rows + 1] = row end end
  local ncol = math.max(2, math.min(4, math.floor((rw - 92) / 132)))
  local pw = math.floor((rw - 92) / ncol)
  for i = 1, 4 do
    local f = v.cols[i]
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", x0 + 92 + (i - 1) * pw + 6, -y)
    f:SetText(i == 1 and FrEn("MEILLEUR CHOIX", "BEST PICK") or string.format(FrEn("%dE CHOIX", "PICK %d"), i))
    f:SetTextColor(rgb(i == 1 and a or s.muted)); f:SetShown(i <= ncol and #rows > 0)
  end
  y = y + 16
  local rh = math.max(24, math.min(44, math.floor((h - y) / math.max(1, #rows))))
  for i = 1, #v.picks do v.picks[i] = nil end
  for i, row in ipairs(rows) do
    local r = v.rows[i]
    if not r then r = makeRow(v); v.rows[i] = r end
    r.row = row
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", x0, -(y + (i - 1) * rh)); r:SetSize(rw, rh - 2)
    local isOpen = open1 ~= nil and open1.row == row
    r.open = isOpen
    r.bg:SetVertexColor(rgb(isOpen and a or t.row)); r.bg:SetAlpha(isOpen and 0.12 or (i % 2 == 0 and 0.18 or 0.32))
    local label = ns.Tr(row.label)
    r.label:SetText(label); r.label:SetTextColor(rgb(isOpen and s.text or s.muted))
    local n = math.min(ncol, #row.items)
    for k = 1, n do
      local e = row.items[k]
      local b = r.picks[k]
      if not b then b = makeItem(r); r.picks[k] = b end
      b.isz = math.max(18, rh - 8)
      b:ClearAllPoints(); b:SetPoint("LEFT", 92 + (k - 1) * pw, 0); b:SetSize(pw - 4, rh - 2)
      -- (anneaux, bijoux : la deuxième pièce de la paire a sa case sur le personnage)
      local key = (row.pair and k == 2 and SIDE_OF[row.slot .. "2"]) and row.slot .. "2" or row.slot
      b:Fill(e, key, "", "P", board, own, wish, isOpen and sel == e, false)
      b.slotName = false
      b.label:SetText(""); b.name:ClearAllPoints(); b.name:SetPoint("LEFT", b.qb, "RIGHT", 6, 0); b.name:SetWidth(pw - 4 - b.isz - 14)
      b.name:SetWordWrap(rh >= 38); if b.name.SetMaxLines then b.name:SetMaxLines(rh >= 38 and 2 or 1) end
      -- (anneaux et bijoux : les deux premières pièces se portent ensemble ; même rang que le voisin : pas départagés)
      local tie = board.from == "guides" and not e.fill and ((row.items[k - 1] and not row.items[k - 1].fill and row.items[k - 1].rank == e.rank) or (row.items[k + 1] and not row.items[k + 1].fill and row.items[k + 1].rank == e.rank))
      b.rank:SetText((row.pair and k <= 2 and row.items[2]) and "" or tie and "=" or ""); b.rank:SetTextColor(1, 0.82, 0.3)
      if isOpen then v.picks[#v.picks + 1] = b end
    end
    for k = n + 1, #r.picks do r.picks[k].entry, r.picks[k].data = false, nil; r.picks[k]:Hide() end
    r:SetAlpha(matchRow(row) and 1 or 0.3)
    r:Show()
  end
  for i = #rows + 1, #v.rows do v.rows[i].row = false; v.rows[i]:Hide() end
  v.none:ClearAllPoints(); v.none:SetPoint("TOP", v, "TOP", 0, -140); v.none:SetWidth(w - 40)
  v.none:SetText(#slots == 0 and FrEn("Rien à montrer pour cette spé et cette liste.", "Nothing to show for this spec and this list.")
    or FrEn("Aucun objet ne correspond à ta recherche.", "No item matches your search."))
  v.none:SetTextColor(rgb(s.muted)); v.none:SetShown(#slots == 0 or (q ~= "" and found == 0))
  if #slots > 0 and q ~= "" and found == 0 then v.none:ClearAllPoints(); v.none:SetPoint("BOTTOMLEFT", v, "BOTTOMLEFT", x0, 4); v.none:SetWidth(rw) end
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
  hub.pageSub:SetText(FrEn("Ton personnage porte les meilleurs choix. Clique sur un autre choix pour qu'il l'essaie.", "Your character wears the best picks. Click another pick to try it on."))
  -- La vue prend toute la page : le personnage à gauche, tous les choix à droite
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
