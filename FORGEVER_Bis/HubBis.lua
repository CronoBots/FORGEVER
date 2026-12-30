-- FORGEVER — onglet « BiS » : le meilleur équipement de chaque classe et de chaque spé, en mannequin (30/12/2026, « il
-- faut réorganiser les BiS d'une autre manière, beaucoup plus pro et intuitive » ; choix : « Mannequin », « En haut,
-- icônes » ; à corriger : trop de texte, l'essentiel ne se voit pas, navigation confuse, pas assez beau).
-- En haut : les neuf classes en icônes, les spés de la classe ouverte, les listes en onglets. Au milieu : les emplacements
-- autour de l'emblème de la spé, comme la fiche du personnage du jeu, avec le premier choix dans chaque case ; au centre,
-- ce qui est déjà à toi et où aller d'abord. En bas : les autres choix de l'emplacement ouvert. À droite : la fiche de
-- l'objet choisi. Calcul : Bis.lua. (Du 24 au 30/12/2026 : un tableau par emplacement, classes dans la colonne de gauche.)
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
local ICON, PICKS = 36, 6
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
  -- (Ctrl, Alt, Maj + clic : essayer, liens, partager — l'objet montré à droite ne change pas)
  if (IsControlKeyDown and IsControlKeyDown()) or (IsAltKeyDown and IsAltKeyDown()) or (IsShiftKeyDown and IsShiftKeyDown()) then return end
  S.slot, S.sel = slot, e.id
  draw()
end
-- Une case d'objet : icône au bord de sa qualité, coche « à toi », étoile « en souhaits ». Sert au mannequin et aux autres choix.
local function makeItem(parent)
  local b = CreateFrame("Button", nil, parent)
  b.isHead, b.hover, b.why, b.from, b.entry, b.slot, b.on, b.side, b.dim = false, false, false, false, false, false, false, "L", false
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
    if self.why then GameTooltip:AddLine(self.why, 1, 0.82, 0) end
    if self.from then GameTooltip:AddLine(self.from, 0.75, 0.75, 0.8, true) end
    ns.TrAdd(GameTooltip, "Ctrl + clic : essayer · Maj + clic : lien · clic droit : liste de souhaits", 0.6, 0.6, 0.6, true)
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
    local w, isz = self:GetWidth(), side == "P" and 32 or ICON
    if not (ns.isNum(w) and w > 0) then w = 200 end
    self.qb:SetSize(isz, isz)
    local room = w - isz - 14
    if side == "R" then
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

local function build()
  local v = CreateFrame("Frame", nil, hub.body)
  v.classes, v.specs, v.lists, v.cells, v.picks, v.places = {}, {}, {}, {}, {}, {}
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
  -- Le centre : l'emblème de la spé, ce qui est déjà à toi, où aller d'abord
  local c = CreateFrame("Frame", nil, v)
  c.tip = false
  c.emblem = c:CreateTexture(nil, "ARTWORK", nil, 1)
  c.halo = c:CreateTexture(nil, "BACKGROUND", nil, 1); c.halo:SetTexture("Interface\\Cooldown\\star4"); c.halo:SetBlendMode("ADD")
  c.title = text(c, "GameFontNormalLarge", 16, "bold"); c.title:SetJustifyH("CENTER"); c.title:SetWordWrap(false)
  c.sub = text(c, "GameFontHighlight", 12, "medium"); c.sub:SetJustifyH("CENTER"); c.sub:SetWordWrap(false)
  c.count = text(c, "GameFontHighlightLarge", 22, "bold"); c.count:SetJustifyH("CENTER")
  c.countSub = text(c, "GameFontHighlightSmall", 11); c.countSub:SetJustifyH("CENTER"); c.countSub:SetWordWrap(false)
  c.track = c:CreateTexture(nil, "ARTWORK", nil, 1); c.track:SetTexture(WHITE); c.track:SetHeight(4)
  c.fill = c:CreateTexture(nil, "ARTWORK", nil, 2); c.fill:SetTexture(WHITE); c.fill:SetHeight(4)
  c.head = text(c, "GameFontHighlightSmall", 10, "bold"); c.head:SetJustifyH("CENTER"); c.head:SetWordWrap(false)
  for i = 1, 3 do
    local b = CreateFrame("Button", nil, c)
    b.go, b.tip, b.hover = false, false, false
    b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 3); b.bg:SetAllPoints(); b.bg:SetTexture(WHITE)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(18, 18); b.icon:SetPoint("LEFT", 6, 0); pcall(b.icon.SetTexCoord, b.icon, 0.08, 0.92, 0.08, 0.92)
    b.n = text(b, "GameFontHighlightSmall", 11, "bold"); b.n:SetPoint("RIGHT", -8, 0); b.n:SetJustifyH("RIGHT")
    b.t = text(b, "GameFontHighlight", 12, "medium"); b.t:SetPoint("LEFT", b.icon, "RIGHT", 8, 0); b.t:SetPoint("RIGHT", b.n, "LEFT", -6, 0); b.t:SetJustifyH("LEFT"); b.t:SetWordWrap(false)
    b:SetScript("OnEnter", function(self)
      self.hover = true; self.bg:SetAlpha(self.go and 0.6 or 0.25)
      if self.tip and GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(self.tip, 1, 0.82, 0, true); GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function(self) self.hover = false; self.bg:SetAlpha(0.25); if GameTooltip then GameTooltip:Hide() end end)
    b:SetScript("OnClick", function(self) if self.go then self.go() end end)
    v.places[i] = b
  end
  -- (d'où vient le classement : dit au survol de l'emblème, plus en toutes lettres sous le titre)
  c.info = CreateFrame("Button", nil, c)
  c.info:SetScript("OnEnter", function(self)
    if not (c.tip and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(FrEn("D'où vient ce classement", "Where this ranking comes from"), 1, 0.82, 0)
    GameTooltip:AddLine(c.tip, 1, 1, 1, true); GameTooltip:Show()
  end)
  c.info:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  v.center = c
  v.hands = text(v, "GameFontHighlightSmall", 11); v.hands:SetJustifyH("CENTER"); v.hands:SetWordWrap(false)
  -- En bas : les autres choix de l'emplacement ouvert
  local p = CreateFrame("Frame", nil, v)
  p.plate = p:CreateTexture(nil, "BACKGROUND", nil, 1); p.plate:SetAllPoints(); p.plate:SetTexture(WHITE)
  p.title = text(p, "GameFontHighlightSmall", 11, "bold"); p.title:SetPoint("TOPLEFT", 10, -7); p.title:SetJustifyH("LEFT"); p.title:SetWordWrap(false)
  v.strip = p
  v.none = text(v, "GameFontHighlight", 13); v.none:SetJustifyH("CENTER")
  ns._EXTRA_VIEWS = ns._EXTRA_VIEWS or {}; ns._EXTRA_VIEWS.bis = v -- (cachée avec les autres quand la page change)
  -- (fenêtre agrandie ou rétrécie à la souris : tout se replace)
  v.sized = false
  v:SetScript("OnSizeChanged", function(self, nw, nh)
    local sig = math.floor((nw or 0) + 0.5) .. "x" .. math.floor((nh or 0) + 0.5)
    if self.sized == sig or not self:IsShown() or hub.page ~= "bis" then return end
    self.sized = sig
    draw()
  end)
  return v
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

function draw()
  local v = V
  if not v then return end
  local s, a, t = skin(), accent(), ns._Tones()
  local board = ns.BisBoard(S.key, S.list)
  local own = board.class == myClass()
  local wish = ns.db and ns:HubWishlist() or {}
  -- (taille : celle de la vue ; pas encore connue à la toute première image : celle de la page, moins la fiche de droite)
  local w, h = v:GetWidth(), v:GetHeight()
  if not (ns.isNum(w) and w > 100) then
    local bw = hub.body:GetWidth()
    w = ns.isNum(bw) and bw > 400 and bw - (hub.detailShown and DETAIL_W + DETAIL_GAP + 4 or 0) or 600
  end
  if not (ns.isNum(h) and h > 100) then
    local bh = hub.body:GetHeight()
    h = ns.isNum(bh) and bh > 300 and bh + LIST_TOP or 600
  end
  local home = mine()

  -- Barre des classes
  local y = 0
  for i, b in ipairs(v.classes) do
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", (i - 1) * 40, -y); b:SetSize(36, 36)
    b.icon:SetTexture(classIcon(b.class))
    b.on, b.mine, b.tip = S.class == b.class, b.class == myClass(), ns.BisClassName(b.class)
    b:Paint(); b:Show()
  end
  y = y + 40
  -- Les spés de la classe ouverte (à la ligne si elles ne tiennent pas)
  local keys, short = ns.BisProfiles(S.class), ns._BisNavNames(S.class)
  local x = 0
  for i, k in ipairs(keys) do
    local b = v.specs[i]
    if not b then
      b = makeTab(v, "spec"); v.specs[i] = b
      b.icon:SetPoint("LEFT", 6, 0); b.icon:SetSize(18, 18); b.t:SetPoint("LEFT", b.icon, "RIGHT", 6, 1); b.dot:SetPoint("CENTER", b.icon, "TOPRIGHT", 0, 0)
      b:SetScript("OnClick", function(self) if S.key ~= self.key then open(self.key) end end)
    end
    b.key = k
    b.icon:SetTexture(specIcon(k, S.class)); b.t:SetText(short[k] or k)
    local full = select(2, ns.BisNames(k))
    b.tip = full ~= short[k] and full or false
    local tw = (b.t.GetUnboundedStringWidth or b.t.GetStringWidth)(b.t)
    local bw = 18 + 6 + 6 + (ns.isNum(tw) and tw > 0 and tw or 80) + 10
    if x > 0 and x + bw > w then x, y = 0, y + 28 end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -y); b:SetSize(bw, 26)
    b.on, b.mine = S.key == k, k == home
    b:Paint(); b:Show()
    x = x + bw + 4
  end
  for i = #keys + 1, #v.specs do v.specs[i]:Hide() end
  y = y + 30
  -- Les listes
  x = 0
  for _, b in ipairs(v.lists) do
    local tw = (b.t.GetUnboundedStringWidth or b.t.GetStringWidth)(b.t)
    local bw = (ns.isNum(tw) and tw > 0 and tw or 70) + 20
    if x > 0 and x + bw > w then x, y = 0, y + 26 end
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -y); b:SetSize(bw, 24)
    b.on = S.list == b.list
    b:Paint(); b:Show()
    x = x + bw + 2
  end
  y = y + 26
  v.line:ClearAllPoints(); v.line:SetPoint("TOPLEFT", 0, -y); v.line:SetPoint("TOPRIGHT", 0, -y); v.line:SetVertexColor(rgb(s.border, 0.8))
  y = y + 8

  -- Le mannequin
  local slots, nb = dollSlots(board)
  local q = hub.query and ns.Fold(hub.query) or ""
  local function matches(sl)
    if q == "" then return true end
    if ns.Fold(ns.Tr(sl.label)):find(q, 1, true) then return true end
    for _, e in ipairs(sl.row.items) do local n = ns.KeptItemName(e.id) or (itemName(e.id)); if ns.isStr(n) and ns.Fold(n):find(q, 1, true) then return true end end
    return false
  end
  local stripH = 74
  local hands = handsText(board)
  local bottomH = nb > 0 and 48 or 0
  local rowsH = h - y - stripH - bottomH - (hands ~= "" and 18 or 0) - 14
  local ch = math.max(34, math.min(46, math.floor(rowsH / #SIDE_R)))
  local colW = math.max(170, math.min(230, math.floor(w * 0.34)))
  -- (emplacement ouvert : celui d'avant s'il existe encore, sinon le premier)
  local open1
  for _, sl in ipairs(slots) do if sl.key == S.slot then open1 = sl end end
  -- (recherche : l'emplacement ouvert est un de ceux qu'elle trouve)
  if not open1 or (q ~= "" and not matches(open1)) then
    local hit
    for _, sl in ipairs(slots) do if matches(sl) then hit = hit or sl end end
    open1 = hit or open1
  end
  open1 = open1 or slots[1]
  S.slot = open1 and open1.key or nil
  local used, found = {}, 0
  for _, sl in ipairs(slots) do if matches(sl) then found = found + 1 end end
  v.found = found -- (tests)
  for _, sl in ipairs(slots) do
    local b = v.cells[sl.key]
    if not b then b = makeItem(v); v.cells[sl.key] = b end
    used[sl.key] = true
    b:ClearAllPoints()
    if sl.side == "L" then b:SetPoint("TOPLEFT", 0, -(y + (sl.at - 1) * ch)); b:SetSize(colW, ch - 4)
    elseif sl.side == "R" then b:SetPoint("TOPRIGHT", 0, -(y + (sl.at - 1) * ch)); b:SetSize(colW, ch - 4)
    else
      local bw = math.floor(w / math.max(3, nb))
      b:SetPoint("TOPLEFT", math.floor((w - bw * nb) / 2) + (sl.at - 1) * bw, -(y + #SIDE_R * ch + (hands ~= "" and 18 or 0) + 4)); b:SetSize(bw - 4, 44)
    end
    local label = ns.Tr(sl.label)
    if sl.row.hand == "tie" then label = label .. " · " .. FrEn("au choix", "either") elseif sl.row.extra then label = label .. " · " .. FrEn("selon ton arme", "to match your weapon") end
    b:Fill(sl.e, sl.key, label, sl.side == "R" and "R" or "L", board, own, wish, open1 == sl, not matches(sl))
  end
  for k, b in pairs(v.cells) do if not used[k] then b.entry, b.data = false, nil; b:Hide() end end
  v.hands:ClearAllPoints(); v.hands:SetPoint("TOP", 0, -(y + #SIDE_R * ch + 2)); v.hands:SetWidth(w - 20)
  v.hands:SetText(hands); v.hands:SetTextColor(rgb(s.muted)); v.hands:SetShown(hands ~= "" and #slots > 0)

  -- Le centre
  local c = v.center
  local cName, sName = ns.BisNames(S.key)
  local cw = w - 2 * colW - 16
  c:ClearAllPoints(); c:SetPoint("TOP", 0, -y); c:SetSize(cw, #SIDE_R * ch)
  local esz = math.max(40, math.min(84, cw - 60, #SIDE_R * ch - 235))
  c.emblem:ClearAllPoints(); c.emblem:SetPoint("TOP", 0, -10); c.emblem:SetSize(esz, esz); c.emblem:SetTexture(specIcon(S.key, S.class))
  pcall(c.emblem.SetTexCoord, c.emblem, 0.08, 0.92, 0.08, 0.92)
  c.halo:ClearAllPoints(); c.halo:SetPoint("CENTER", c.emblem, "CENTER"); c.halo:SetSize(esz * 2.4, esz * 2.4); c.halo:SetVertexColor(a[1], a[2], a[3], 0.35)
  c.info:ClearAllPoints(); c.info:SetPoint("TOPLEFT", c.emblem, -6, 6); c.info:SetPoint("BOTTOMRIGHT", c.emblem, 6, -6)
  c.title:ClearAllPoints(); c.title:SetPoint("TOP", c.emblem, "BOTTOM", 0, -10); c.title:SetWidth(cw); c.title:SetText(sName); c.title:SetTextColor(rgb(s.text))
  c.sub:ClearAllPoints(); c.sub:SetPoint("TOP", c.title, "BOTTOM", 0, -3); c.sub:SetWidth(cw); c.sub:SetText(cName .. " · " .. listName(S.list)); c.sub:SetTextColor(rgb(s.muted))
  local short, long = origin(board)
  c.tip = long
  local heads = ns.BisHeads(board)
  local have = 0
  if own then for _, e in ipairs(heads) do if ns.BisOwned(e.id) then have = have + 1 end end end
  v.have, v.heads = have, #heads -- (tests)
  c.count:ClearAllPoints(); c.count:SetPoint("TOP", c.sub, "BOTTOM", 0, -14); c.count:SetWidth(cw)
  c.countSub:ClearAllPoints(); c.countSub:SetPoint("TOP", c.count, "BOTTOM", 0, -2); c.countSub:SetWidth(cw)
  local bw = math.min(cw - 30, 150)
  c.track:ClearAllPoints(); c.track:SetPoint("TOP", c.countSub, "BOTTOM", 0, -6); c.track:SetWidth(bw); c.track:SetVertexColor(rgb(s.border, 0.9))
  c.fill:ClearAllPoints(); c.fill:SetPoint("LEFT", c.track, "LEFT", 0, 0)
  if own and #heads > 0 then
    c.count:SetText(have .. " / " .. #heads); c.count:SetTextColor(rgb(have == #heads and GREEN or s.text))
    c.countSub:SetText(have == #heads and FrEn("Tout est à toi", "All yours") or FrEn("premiers choix déjà à toi", "first picks already yours")); c.countSub:SetTextColor(rgb(s.muted))
    c.fill:SetWidth(math.max(1, bw * have / #heads)); c.fill:SetVertexColor(rgb(GREEN)); c.fill:SetShown(have > 0); c.track:Show()
  else
    c.count:SetText(tostring(#heads)); c.count:SetTextColor(rgb(s.text))
    c.countSub:SetText(#heads == 1 and FrEn("premier choix", "first pick") or FrEn("premiers choix", "first picks")); c.countSub:SetTextColor(rgb(s.muted))
    c.fill:Hide(); c.track:Hide()
  end
  -- Où aller d'abord : les trois lieux qui donnent le plus de premiers choix
  local places = ns.BisPlaces(board)
  c.head:ClearAllPoints(); c.head:SetPoint("TOP", c.track, "BOTTOM", 0, -16); c.head:SetWidth(cw)
  c.head:SetText(FrEn("OÙ ALLER D'ABORD", "WHERE TO GO FIRST")); c.head:SetTextColor(rgb(a)); c.head:SetShown(#places > 0)
  for i, b in ipairs(v.places) do
    local pl = places[i]
    if pl then
      local pvp = pl.kind == "JcJ" and pl.rank > 0
      local shop = pl.kind == "JcJ" and ns._ShopOpen and ns.PageOn("pvpshop")
      b:ClearAllPoints(); b:SetPoint("TOP", c.head, "BOTTOM", 0, -6 - (i - 1) * 26); b:SetSize(math.min(cw - 8, 230), 24)
      b.bg:SetVertexColor(rgb(t.row)); b.bg:SetAlpha(0.25)
      b.icon:SetTexture(pl.kind == "Raid" and I .. "INV_Misc_Head_Dragon_01" or pl.kind == "Donjon" and I .. "INV_Misc_Key_10" or pl.kind == "Quête" and I .. "INV_Misc_Book_08" or pl.kind == "JcJ" and I .. "INV_BannerPVP_02" or I .. "INV_Misc_Bag_10")
      b.t:SetText(pl.kind == pl.name and ns.Tr(pl.name) or pl.name); b.t:SetTextColor(rgb(s.text))
      b.n:SetText(tostring(pl.n)); b.n:SetTextColor(rgb(a))
      b.go = pl.zid and ns.PageOn("instances") and function() hub.instSel, hub.instTab = pl.zid, "boss"; ns:ShowHub("instances") end or shop and function() ns._ShopOpen(false) end or false
      b.tip = ns.N(pl.n, FrEn("premier choix", "first pick"), FrEn("premiers choix", "first picks")) .. (pvp and " · " .. FrEn("jusqu'au rang ", "up to rank ") .. pl.rank or "")
        .. (pl.zid and b.go and "\n" .. ns.Tr("Clic : ouvrir ce donjon") or shop and "\n" .. FrEn("Clic : ouvrir les récompenses JcJ", "Click: open the PvP rewards") or "")
      b.place = pl -- (tests)
      b:Show()
    else b.go, b.place = false, false; b:Hide() end
  end
  c:SetShown(#slots > 0)

  -- Les autres choix de l'emplacement ouvert
  local p = v.strip
  p:ClearAllPoints(); p:SetPoint("BOTTOMLEFT", 0, 0); p:SetPoint("BOTTOMRIGHT", 0, 0); p:SetHeight(stripH)
  p.plate:SetVertexColor(rgb(t.row)); p.plate:SetAlpha(0.55)
  local sel
  if open1 then
    local row = open1.row
    local n = math.min(PICKS, #row.items)
    p.title:SetText(ns.Tr(row.label) .. "  ·  " .. (n > 1 and string.format(FrEn("%d choix, du meilleur au moins bon", "%d picks, best first"), n) or FrEn("un seul choix", "one pick only")))
    -- (recherche qui ne trouve rien : dit ici, les cases restent pour s'y retrouver)
    if q ~= "" and found == 0 then p.title:SetText(FrEn("Aucun objet ne correspond à ta recherche.", "No item matches your search.")) end
    p.title:SetTextColor(rgb(a))
    -- (objet montré à droite : celui d'avant s'il est dans cette ligne, sinon la pièce de la case ouverte)
    for i = 1, n do if row.items[i].id == S.sel then sel = row.items[i] end end
    sel = sel or open1.e
    local pw = math.floor((w - 12) / math.max(n, 3))
    for i = 1, n do
      local e = row.items[i]
      local b = v.picks[i]
      if not b then b = makeItem(p); v.picks[i] = b end
      b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", 6 + (i - 1) * pw, 5); b:SetSize(pw - 4, 44)
      b:Fill(e, open1.key, "", "P", board, own, wish, e == sel, false)
      b.label:SetText(""); b.name:ClearAllPoints(); b.name:SetPoint("LEFT", b.qb, "RIGHT", 8, 0)
      -- (même rang que le voisin : les guides ne les départagent pas)
      local tie = board.from == "guides" and not e.fill and ((row.items[i - 1] and not row.items[i - 1].fill and row.items[i - 1].rank == e.rank) or (row.items[i + 1] and not row.items[i + 1].fill and row.items[i + 1].rank == e.rank))
      b.rank:SetText(tie and "=" or tostring(i)); b.rank:SetTextColor(1, 0.82, 0.3)
    end
    for i = n + 1, #v.picks do v.picks[i].entry, v.picks[i].data = false, nil; v.picks[i]:Hide() end
  else
    for _, b in ipairs(v.picks) do b.entry, b.data = false, nil; b:Hide() end
  end
  p:SetShown(open1 ~= nil)
  v.none:ClearAllPoints(); v.none:SetPoint("TOP", 0, -(y + 60)); v.none:SetWidth(w - 40)
  v.none:SetText(FrEn("Rien à montrer pour cette spé et cette liste.", "Nothing to show for this spec and this list.")); v.none:SetTextColor(rgb(s.muted)); v.none:SetShown(#slots == 0)
  S.sel = sel and sel.id or nil
  if sel then hub.selKey, hub.selData = "i" .. sel.id, { id = sel.id } else hub.selKey = false end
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
  hub.pageSub:SetText((ns._BisOrigin(board)))
  -- La vue prend la place de la liste, à gauche de la fiche de l'objet
  hub.scroll:Hide()
  ns._HideRows()
  V = V or build()
  V:ClearAllPoints()
  V:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP)
  V:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", hub.detailShown and -(DETAIL_W + DETAIL_GAP + 4) or 0, 0)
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
