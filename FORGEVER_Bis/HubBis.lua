-- FORGEVER — onglet « BiS » : le meilleur équipement de chaque classe et de chaque spé, en tableau. Une ligne par
-- emplacement, les premiers choix côte à côte (choix du 24/12/2026 : « Tableau par emplacement », « Classes à gauche »,
-- les quatre listes). Les classes sont dans la colonne de gauche, les spés de la classe ouverte dessous. Calcul : Bis.lua.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module BiS : la table partagée de FORGEVER, Data.lua)

ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local GREEN, ORANGE = { 0.35, 1, 0.45 }, { 1, 0.5, 0 }
local I = "Interface\\Icons\\"
local LABEL_W, ROW_H2, MAX_COLS = 116, 46, 5 -- (116 : « Deux mains » était coupé, 28/12/2026)
local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
-- class, key : la spé montrée ; list : la liste ; sel : l'objet choisi
local S = { class = nil, key = nil, list = nil, sel = nil }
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
  S.class, S.key, S.sel = p.class, key, nil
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
function ns._BisNavLines()
  local out = {}
  if hub.page ~= "bis" then return out end
  ensure()
  local me, order, home = myClass(), {}, mine() -- (ta spé : c'est la ligne « Ma spé » qui s'allume)
  for _, c in ipairs(CLASS_ORDER) do if c == me then order[#order + 1] = c end end
  for _, c in ipairs(CLASS_ORDER) do if c ~= me then order[#order + 1] = c end end
  for i, class in ipairs(order) do
    out[#out + 1] = { key = class, name = ns.BisClassName(class), icon = classIcon(class), on = false, cut = i == 1 or (i == 2 and me ~= nil),
      click = function() if S.class ~= class then open((ns.CLASSES[class] or {}).default) end end }
    if class == S.class then
      local short = ns._BisNavNames(class)
      for _, k in ipairs(ns.BisProfiles(class)) do
        out[#out + 1] = { key = k, name = short[k], full = select(2, ns.BisNames(k)), icon = specIcon(k, class), on = S.key == k and k ~= home, child = true, click = function() open(k) end }
      end
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Une ligne du tableau : le nom de l'emplacement, puis ses premiers choix
---------------------------------------------------------------------------
ns._BisLabelW = LABEL_W -- (tests)
local function colsFor(w) return math.max(3, math.min(MAX_COLS, math.floor((w - LABEL_W) / 205))) end
local function paintCell(b)
  local s = skin()
  local sel = b.data and hub.selKey == "i" .. b.data.id
  if sel then b.bg:SetVertexColor(rgb(s.hover)); b.bg:SetAlpha(1) elseif b.hover then b.bg:SetVertexColor(rgb(s.hover)); b.bg:SetAlpha(0.55) else b.bg:SetAlpha(0) end
  b.bar:SetShown(sel and true or false)
  if sel then b.bar:SetVertexColor(rgb(accent())) end
end
local function repaintAll()
  for _, r in ipairs(hub.rows) do
    local c = r:IsShown() and rawget(r, "cardF")
    local x = c and rawget(c, "bisP")
    if x then for _, b in ipairs(x.cells) do if b:IsShown() then paintCell(b) end end end
  end
end
local function whyText(e, board)
  if e.fill then return FrEn("D'après les stats de la spé : la liste ne cite ici aucun objet encore en jeu", "From the spec's stats: the list names no item in game yet for this slot") end
  if board.from ~= "guides" or not e.of then return nil end
  if board.list == "pvp" then return nil end
  -- (un seul guide : son rang est déjà dans la case, « cité par 1 guides sur 1 » ne disait rien)
  if e.of <= 1 then return nil end
  if (e.first or 0) >= 2 then return string.format(FrEn("1er choix de %d guides sur %d", "First pick of %d guides out of %d"), e.first, e.of) end
  if e.first == 1 then return string.format(FrEn("1er choix d'un guide sur %d", "First pick of one guide out of %d"), e.of) end
  if (e.cited or 1) <= 1 then return string.format(FrEn("Cité par un guide sur %d", "Listed by one guide out of %d"), e.of) end
  return string.format(FrEn("Cité par %d guides sur %d", "Listed by %d guides out of %d"), e.cited, e.of)
end
-- Largeur d'un texte entier, même quand il est coupé à l'écran
local function wide(f)
  local w = (f.GetUnboundedStringWidth or f.GetStringWidth)(f)
  return ns.isNum(w) and w or 0
end
-- Provenance d'un objet, de la plus longue à la plus courte : « Donjon · Pic Rochenoire inférieur (LBRS) », « Donjon · LBRS »,
-- puis le lieu seul (25/12/2026 : la fin était coupée dans les cases étroites)
function ns._BisSubs(kind, place)
  local k = ns.Tr(kind or "Autre")
  if not (ns.isStr(place) and place ~= "") then return { k } end
  local short = place:match("%((%u[%u%d]+)%)%s*$")
  local out = { k .. " · " .. place }
  if short then out[2] = k .. " · " .. short end
  out[#out + 1] = short or place
  return out
end
local function makeCell(c, x)
  local b = CreateFrame("Button", nil, c)
  b.isHead, b.hover, b.why, b.from = false, false, false, false
  -- (le panneau de droite donne déjà la source, le prix, le coût et le classement : pas redits dans l'infobulle)
  b.tipHas = { source = true, best = true, craft = true, sell = true, bis = true }
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 4); b.bg:SetAllPoints(); b.bg:SetTexture(WHITE)
  b.bar = b:CreateTexture(nil, "ARTWORK", nil, 5); b.bar:SetTexture(WHITE); b.bar:SetPoint("TOPLEFT"); b.bar:SetPoint("BOTTOMLEFT"); b.bar:SetWidth(2)
  b.qb = b:CreateTexture(nil, "ARTWORK", nil, 1); b.qb:SetTexture(WHITE); b.qb:SetSize(34, 34); b.qb:SetPoint("LEFT", 8, 0)
  b.icon = b:CreateTexture(nil, "ARTWORK", nil, 2); b.icon:SetSize(30, 30); b.icon:SetPoint("CENTER", b.qb, "CENTER"); pcall(b.icon.SetTexCoord, b.icon, 0.08, 0.92, 0.08, 0.92)
  b.rank = text(b, "GameFontHighlightSmall", 10, "bold"); b.rank:SetPoint("BOTTOMRIGHT", b.qb, "BOTTOMRIGHT", -1, 1)
  pcall(b.rank.SetShadowOffset, b.rank, 1, -1); pcall(b.rank.SetShadowColor, b.rank, 0, 0, 0, 1)
  b.have = b:CreateTexture(nil, "OVERLAY", nil, 3); b.have:SetSize(14, 14); b.have:SetPoint("CENTER", b.qb, "TOPRIGHT", -1, -1); b.have:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  b.star = b:CreateTexture(nil, "OVERLAY", nil, 3); b.star:SetSize(13, 13); b.star:SetPoint("CENTER", b.qb, "TOPLEFT", 1, -1); b.star:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
  b.name = text(b, "GameFontHighlight", 12, "medium"); b.name:SetPoint("TOPLEFT", b.qb, "TOPRIGHT", 8, -2); b.name:SetPoint("RIGHT", -6, 0); b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
  b.sub = text(b, "GameFontHighlightSmall", 10); b.sub:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -3); b.sub:SetPoint("RIGHT", -6, 0); b.sub:SetJustifyH("LEFT"); b.sub:SetWordWrap(false)
  b:SetScript("OnEnter", function(self)
    self.hover = true; paintCell(self)
    if not (self.data and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.data.id)
    if self.why then GameTooltip:AddLine(self.why, 1, 0.82, 0) end
    if self.from then GameTooltip:AddLine(self.from, 0.75, 0.75, 0.8, true) end
    ns.TrAdd(GameTooltip, "Ctrl + clic : essayer · Maj + clic : lien · clic droit : liste de souhaits", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; paintCell(self); if GameTooltip then GameTooltip:Hide() end end)
  b:SetScript("OnClick", function(self, button)
    if not self.data then return end
    rowOnClick(self, button)
    if hub.selKey == "i" .. self.data.id then S.sel = self.data.id end
    if button == "RightButton" then ns:ShowHub("bis") else repaintAll() end
  end)
  c.extra[#c.extra + 1] = b
  x.cells[#x.cells + 1] = b
  return b
end
local function parts(c)
  local x = rawget(c, "bisP")
  if x then return x end
  x = { cells = {}, heads = {} }
  c.bisP = x
  x.line = c:CreateTexture(nil, "ARTWORK", nil, 1); x.line:SetTexture(WHITE); x.line:SetWidth(1); c.extra[#c.extra + 1] = x.line
  -- (28/12/2026, « optimise le style de la présentation des BiS et BiS 2, BiS 3 · autre style ») la colonne du 1er choix
  -- se détache : bande teintée et trait de couleur ; les choix suivants sont plus petits et plus discrets
  x.best = c:CreateTexture(nil, "BACKGROUND", nil, 2); x.best:SetTexture(WHITE); c.extra[#c.extra + 1] = x.best
  x.bestBar = c:CreateTexture(nil, "ARTWORK", nil, 2); x.bestBar:SetTexture(WHITE); x.bestBar:SetWidth(2); c.extra[#c.extra + 1] = x.bestBar
  x.under = c:CreateTexture(nil, "ARTWORK", nil, 2); x.under:SetTexture(WHITE); x.under:SetHeight(1); c.extra[#c.extra + 1] = x.under
  -- Anneaux et bijoux se portent par deux (27/12/2026, « les bis anneaux et bijoux doivent toujours aller par deux ») :
  -- un trait sous les deux premières cases et un « + » entre elles, la paire se lit d'un coup d'œil
  -- (dans un cadre à eux, au-dessus des cases : elles couvriraient le « + »)
  x.pairF = CreateFrame("Frame", nil, c); x.pairF:SetAllPoints(c); c.extra[#c.extra + 1] = x.pairF
  x.pairBar = x.pairF:CreateTexture(nil, "OVERLAY", nil, 4); x.pairBar:SetTexture(WHITE); x.pairBar:SetHeight(2)
  x.plus = text(x.pairF, "GameFontNormal", 15, "bold"); x.plus:SetText("+")
  for i = 1, MAX_COLS do
    local t = text(c, "GameFontHighlightSmall", 11, "medium"); t:SetJustifyH("LEFT"); t:SetWordWrap(false)
    c.extra[#c.extra + 1] = t; x.heads[i] = t
  end
  return x
end
local function clearText(c)
  for _, t in ipairs({ c.name, c.sub, c.foot, c.val }) do t:ClearAllPoints(); t:SetAlpha(1); t:SetText("") end
end
-- Les titres des colonnes
local function drawHead(c, _, d, w)
  local x, s = parts(c), skin()
  c.plate:SetVertexColor(rgb(ns._Tones().well)); c.plate:SetAlpha(0)
  clearText(c)
  local n = colsFor(w)
  local cw = math.floor((w - LABEL_W) / n)
  local a = accent()
  x.best:Hide(); x.bestBar:Hide()
  for i = 1, n do
    local t = x.heads[i]
    t:ClearAllPoints(); t:SetPoint("LEFT", c, "LEFT", LABEL_W + (i - 1) * cw + 8, 0); t:SetWidth(cw - 12)
    pcall(ns.Theme.font, t, "bold", i == 1 and 12 or 11)
    t:SetText(i == 1 and FrEn("MEILLEUR CHOIX", "BEST PICK") or string.format(FrEn("%dE CHOIX", "PICK %d"), i)); t:SetTextColor(rgb(i == 1 and a or s.muted)); t:Show()
  end
  -- (un filet sous le titre du meilleur choix, de la largeur de sa colonne)
  x.under:ClearAllPoints(); x.under:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", LABEL_W, 1); x.under:SetWidth(cw - 2); x.under:SetVertexColor(a[1], a[2], a[3], 0.8); x.under:Show()
end
local function drawSlot(c, _, d, w, h)
  local x, s = parts(c), skin()
  local row, board = d.row, d.board
  c.plate:SetAlpha(1); c.plate:SetVertexColor(rgb(ns._Tones().row))
  clearText(c)
  c.name:SetPoint("LEFT", 12, (row.pair or row.alt or row.extra or row.hand == "tie") and 7 or 0); c.name:SetJustifyH("LEFT"); c.name:SetWidth(LABEL_W - 16)
  ns.SetShownText(c.name, ns.Tr(row.label)); c.name:SetTextColor(rgb(s.text))
  if row.pair then
    c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -2); c.sub:SetJustifyH("LEFT"); c.sub:SetWidth(LABEL_W - 16)
    c.sub:SetText(FrEn("par deux", "as a pair")); c.sub:SetTextColor(rgb(s.muted))
  elseif row.alt then
    c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -2); c.sub:SetJustifyH("LEFT"); c.sub:SetWidth(LABEL_W - 16)
    c.sub:SetText(FrEn("variante", "variant")); c.sub:SetTextColor(rgb(s.muted))
  elseif row.extra then
    -- (carquois avec un arc ou une arbalète, giberne avec un fusil ; flèches ou balles de même)
    c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -2); c.sub:SetJustifyH("LEFT"); c.sub:SetWidth(LABEL_W - 16)
    c.sub:SetText(FrEn("selon ton arme", "to match your weapon")); c.sub:SetTextColor(rgb(s.muted))
  elseif row.hand == "tie" then
    -- Deux mains ou une arme dans chaque main, à égalité pour cette spé : les deux restent, « au choix ». Sinon seule la
    -- meilleure sorte d'armes est montrée (28/12/2026, « le bis n'est pas censé être une seule sorte d'équipement ? ») :
    -- l'autre n'a plus de ligne (PAGE_FUNCS.bis), la phrase du haut dit l'écart.
    c.sub:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -2); c.sub:SetJustifyH("LEFT"); c.sub:SetWidth(LABEL_W - 16)
    c.sub:SetText(FrEn("au choix", "either")); c.sub:SetTextColor(rgb(s.muted))
  end
  x.line:ClearAllPoints(); x.line:SetPoint("TOPLEFT", LABEL_W - 2, -6); x.line:SetPoint("BOTTOMLEFT", LABEL_W - 2, 6); x.line:SetVertexColor(rgb(s.border, 0.8)); x.line:Show()
  local n = colsFor(w)
  local cw = math.floor((w - LABEL_W) / n)
  local own = board.class == myClass()
  local wish = ns.db and ns:HubWishlist() or {}
  local paired = row.pair and row.items[2] ~= nil and n >= 2
  x.paired = paired and true or false
  do
    local a = accent()
    x.under:Hide()
    x.best:ClearAllPoints(); x.best:SetPoint("TOPLEFT", c, "TOPLEFT", LABEL_W, -1); x.best:SetSize(cw - 2, h - 2); x.best:SetVertexColor(a[1], a[2], a[3], 0.09); x.best:Show()
    x.bestBar:ClearAllPoints(); x.bestBar:SetPoint("TOPLEFT", c, "TOPLEFT", LABEL_W + 1, -4); x.bestBar:SetHeight(h - 8); x.bestBar:SetVertexColor(a[1], a[2], a[3], 0.9)
    x.bestBar:SetShown(not paired) -- (une paire a déjà son trait, le long des deux pièces)
  end
  x.pairF:SetShown(paired)
  if paired then
    local a = accent()
    pcall(x.pairF.SetFrameLevel, x.pairF, (c:GetFrameLevel() or 1) + 4)
    -- (28/12/2026, « le duo d'anneaux, de bijoux, tous les deux dans la colonne BIS vu qu'il y a 2 emplacements ») : les
    -- deux pièces l'une sous l'autre dans la colonne du 1er choix, un trait de la couleur d'accent le long des deux
    x.pairBar:ClearAllPoints(); x.pairBar:SetPoint("TOPLEFT", c, "TOPLEFT", LABEL_W + 1, -4); x.pairBar:SetSize(2, h - 8); x.pairBar:SetVertexColor(a[1], a[2], a[3], 0.9)
    x.plus:Hide()
  end
  local count = paired and n + 1 or n
  for i = 1, count do
    local e = row.items[i]
    local b = x.cells[i] or makeCell(c, x)
    -- Sa place : colonne, haut, hauteur. Paire : les deux premières dans la colonne 1, les suivantes au milieu des colonnes d'après
    local col, top, hh = i, 2, h - 4
    if paired then
      local half = math.floor((h - 4) / 2)
      if i <= 2 then col, top, hh = 1, 2 + (i - 1) * half, half - 1
      else col, hh = i - 1, math.min(h - 4, ROW_H2 - 4); top = math.floor((h - hh) / 2) end
    end
    b.col = col
    -- Meilleur choix : icône plus grande, nom en gras ; les suivants : plus petits, un peu estompés
    local top1 = col == 1
    local isz = top1 and (paired and 34 or 38) or 28
    b.qb:SetSize(isz, isz); b.icon:SetSize(isz - 4, isz - 4)
    b.qb:ClearAllPoints(); b.qb:SetPoint("LEFT", top1 and 10 or 8, 0)
    pcall(ns.Theme.font, b.name, top1 and "bold" or "medium", top1 and 13 or 12)
    b.icon:SetAlpha(top1 and 1 or 0.88); b.name:SetAlpha(top1 and 1 or 0.88)
    local left = (top1 and 10 or 8) + isz + 8
    if e then
      b.data = { id = e.id }
      b.why = whyText(e, board) or false
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", LABEL_W + (col - 1) * cw, -top); b:SetSize(cw - 2, hh)
      pcall(b.SetFrameLevel, b, (c:GetFrameLevel() or 1) + 2) -- (au-dessus de la ligne : c'est la case qui reçoit le clic)
      local name, q = itemName(e.id)
      -- (carquois, munitions : hors de la base d'objets, leur nom vient de leurs données tant que le jeu ne l'a pas)
      if e.d.names and not (ns.isStr(name) and name ~= "") then name = FrEn(e.d.names[1], e.d.names[2]) end
      q = q or e.d.q or 1
      local qc = QCOLOR[q] or QCOLOR[1]
      b.icon:SetTexture(itemIcon(e.id))
      b.qb:SetVertexColor(qc[1], qc[2], qc[3], 0.9)
      b.name:SetText(name); b.name:SetTextColor(rgb(ns.QTEXT[q] or qc))
      -- Nom trop long pour la case : sur deux lignes, la provenance en bas (25/12/2026 : « … en anneaux », « … lamellaire »,
      -- la fin qui distingue les pièces JcJ, était coupée)
      local room = cw - 2 - left - 6
      local two = wide(b.name) > room
      b.name:ClearAllPoints(); b.sub:ClearAllPoints()
      if two then
        b.name:SetPoint("TOPLEFT", b, "TOPLEFT", left, -2); b.name:SetWidth(room); b.name:SetWordWrap(true); b.name:SetMaxLines(2)
        b.sub:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", left, 1); b.sub:SetWidth(room)
        -- (capture du 29/12/2026 : un nom à peine trop long tenait pourtant sur une ligne, et laissait une ligne vide
        -- avant sa provenance)
        local nl = b.name.GetNumLines and b.name:GetNumLines()
        if ns.isNum(nl) and nl <= 1 then two = false end
      end
      if not two then
        b.name:ClearAllPoints(); b.sub:ClearAllPoints()
        b.name:SetPoint("TOPLEFT", b.qb, "TOPRIGHT", 8, -2); b.name:SetWidth(room); b.name:SetWordWrap(false); b.name:SetMaxLines(1)
        b.sub:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -3); b.sub:SetWidth(room)
      end
      local kind, place = "", ""
      if not e.note then kind, place = ns:SourceBrief(e.d) end
      local pre = ""
      if e.soon then pre = "|cffff8000" .. FrEn("bientôt", "soon") .. "|r · " .. pre end
      if e.fill then pre = FrEn("stats", "stats") .. " · " .. pre end
      if e.late then pre = FrEn("au niveau 40", "at level 40") .. " · " .. pre end
      local preShort = pre
      if e.sim then pre, preShort = FrEn("set simulé", "simulated set") .. " · " .. pre, FrEn("simulé", "sim") .. " · " .. pre end
      -- (trop long : la forme la plus longue qui tient ; la provenance entière est alors au survol)
      local subs = e.note and { e.note() } or ns._BisSubs(kind, place)
      -- Récompense JcJ : le rang qu'il faut (orange : pas encore le tien, 25/12/2026)
      local need = e.note and 0 or ns:PvPRankRequired(e.d)
      if need > 0 then
        local col = own and (need > ns:PvPRank() and "|cffffa64d" or "|cff40ff40")
        local ask = " · " .. (col or "") .. FrEn("rang ", "rank ") .. need .. (col and "|r" or "")
        for i2, t in ipairs(subs) do subs[i2] = t .. ask end
      end
      -- (capture du 29/12/2026 : « set simulé · Vallée de Stra… » ; le préfixe passe à « simulé » avant de couper le lieu)
      for _, pr in ipairs(pre ~= preShort and { pre, preShort } or { pre }) do
        for i2, sub in ipairs(subs) do
          b.sub:SetText(pr .. sub)
          b.from = i2 > 1 and subs[1] or false
          if wide(b.sub) <= room then break end
        end
        if wide(b.sub) <= room then break end
      end
      if wide(b.sub) > room then b.from = subs[1] end
      b.sub:SetTextColor(rgb(s.muted))
      -- (même rang que le voisin : les guides ne les départagent pas)
      local tie = board.from == "guides" and not e.fill and ((row.items[i - 1] and not row.items[i - 1].fill and row.items[i - 1].rank == e.rank) or (row.items[i + 1] and not row.items[i + 1].fill and row.items[i + 1].rank == e.rank))
      b.rank:SetText(tie and "=" or ""); b.rank:SetTextColor(1, 0.82, 0.3)
      b.have:SetShown(own and ns.BisOwned(e.id) or false)
      b.star:SetShown(wish[e.id] and true or false)
      b.hover = false
      paintCell(b); b:Show()
    else b.data = nil; b:Hide() end
  end
  for i = count + 1, #x.cells do x.cells[i].data = nil; x.cells[i]:Hide() end
end
-- Une seule sorte d'armes dans le tableau : la ligne de l'autre sorte (moins bonne pour cette spé, ou « variante » d'une spé
-- au style imposé) n'est pas montrée
local function hiddenRow(row) return row.hand == "less" or row.alt and true or false end
ns._BisHiddenRow = hiddenRow

---------------------------------------------------------------------------
-- La page
---------------------------------------------------------------------------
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
PAGE_FUNCS.bis = function()
  clearToolbar()
  ensure()
  local board = ns.BisBoard(S.key, S.list)
  local cName, sName = ns.BisNames(S.key)
  hub.pageTitle:SetText(cName .. " · " .. sName)
  local choices = {}
  for _, l in ipairs(ns.BIS_LISTS) do choices[#choices + 1] = { l[1], ns.Tr(l[2]) } end
  ns._ToolChoice(1, "Liste", choices, S.list, function(v) S.list = v; S.sel = nil; hub.selKey = false; resetScroll(); ns:ShowHub("bis") end)
  local own = board.class == myClass()
  local heads = ns.BisHeads(board)
  local have, todo = 0, {}
  if own then
    for _, e in ipairs(heads) do
      -- (pièce portée au niveau 40 seulement : pas dans les souhaits d'un personnage plus bas)
      local tooEarly = e.late and (UnitLevel("player") or 60) < 40
      if ns.BisOwned(e.id) then have = have + 1 elseif not e.soon and not tooEarly and not ns:HubWishlist()[e.id] then todo[#todo + 1] = e.id end
    end
    if #todo > 0 then
      toolButton(2, "Premiers choix en souhaits", 190, function()
        for _, id in ipairs(todo) do if not ns:HubWishlist()[id] then ns:ToggleWish(id, ns:PlanForKey()) end end
        ns.Notice(string.format(FrEn("%d objets ajoutés à ta liste de souhaits.", "%d items added to your wishlist."), #todo))
        ns:ShowHub("bis")
      end, nil, "ghost").tip = "Ajoute à ta liste de souhaits les premiers choix que tu n'as pas encore"
    end
  end
  -- D'où vient le classement, en une phrase
  local from
  if board.level then from = string.format(FrEn("Ce qui s'obtient du niveau %d au niveau %d, classé par les stats qui comptent pour cette spé.", "What you can get from level %d to %d, ranked by the stats that matter for this spec."), board.level - 9, board.level)
  elseif board.from == "guides" and board.list == "pvp" then
    local day = ns.ShortDate(ns.BIS_PVP_READ)
    from = FrEn("La liste JcJ de ForeverDB, relevée le " .. day .. ", butin de raid compris.", "ForeverDB's PvP list, read on " .. day .. ", raid loot included.")
    if board.filled then from = from .. FrEn(" « stats » : d'après les stats JcJ, là où la liste ne cite aucun objet encore en jeu.", " “stats”: from PvP stats, where the list names no item in game yet.") end
  elseif board.from == "guides" then
    local n = board.sources or 1
    local who, day = guideNames(board, n), ns.ShortDate(ns.BIS_SOURCES_READ)
    from = n > 1 and FrEn("Le classement de " .. n .. " guides" .. who .. ", relus le " .. day .. ".", "The ranking of " .. n .. " guides" .. who .. ", checked on " .. day .. ".")
      or FrEn("Le classement d'un guide" .. who .. ", relu le " .. day .. ".", "One guide's ranking" .. who .. ", checked on " .. day .. ".")
    if board.filled then from = from .. FrEn(" « stats » : d'après les stats, là où les guides ne citent aucun objet encore en jeu.", " “stats”: from stats, where the guides name no item in game yet.") end
  elseif board.from == "sim" then from = FrEn("Le set simulé pour cette spé, puis les stats qui comptent pour elle.", "The simulated set for this spec, then the stats that matter for it.")
  else from = FrEn("Aucun guide pour cette spé et cette liste : classé par les stats qui comptent pour elle.", "No guide for this spec and list: ranked by the stats that matter for it.") end
  if board.hands then
    local h = board.hands
    from = from .. " " .. (h.best == "tie" and FrEn("Armes : deux mains ou une dans chaque main, c'est égal pour cette spé.", "Weapons: two-handed or one in each hand, it is even for this spec.")
      or h.best == "2h" and string.format(FrEn("Armes : à deux mains, c'est %d %% de mieux pour cette spé.", "Weapons: two-handed is %d%% better for this spec."), h.pct)
      or string.format(FrEn("Armes : une dans chaque main, c'est %d %% de mieux pour cette spé.", "Weapons: one in each hand is %d%% better for this spec."), h.pct))
  end
  hub.pageSub:SetText(from)

  -- Recherche : les emplacements qui ont un objet de ce nom
  local q = hub.query and ns.Fold(hub.query) or ""
  local list, shown = {}, 0
  local first
  list[#list + 1] = { key = "bis:cols", title = "", cell = 1, cellH = 18, draw = drawHead, noWish = true, quality = 1 }
  for _, row in ipairs(board.rows) do
    local keep = q == ""
    if hiddenRow(row) then keep = false
    elseif not keep then
      for _, e in ipairs(row.items) do local n = ns.KeptItemName(e.id) or (itemName(e.id)); if ns.isStr(n) and ns.Fold(n):find(q, 1, true) then keep = true break end end
      if not keep then keep = ns.Fold(ns.Tr(row.label)):find(q, 1, true) and true or false end
    end
    if keep then
      shown = shown + 1
      first = first or (row.items[1] and row.items[1].id)
      -- (anneaux, bijoux : la paire l'une sous l'autre, la ligne est deux fois plus haute)
      list[#list + 1] = { key = "bis:" .. row.slot, title = row.label, row = row, board = board, cell = 1, cellH = (row.pair and row.items[2]) and 2 * ROW_H2 - 8 or ROW_H2,
        draw = drawSlot, noWish = true, quality = 1 }
    end
  end
  if shown == 0 then list = {} end

  local places, rows = ns.BisPlaces(board), {}
  local names = {}
  for i = 1, math.min(3, #places) do
    local pl = places[i]
    names[#names + 1] = (pl.kind == pl.name and ns.Tr(pl.name) or pl.name) .. " (" .. pl.n .. ")"
    -- (récompenses JcJ : le rang qu'il faut, et un clic pour les voir, si le module JcJ est là)
    local pvp = pl.kind == "JcJ" and pl.rank > 0
    local shop = pl.kind == "JcJ" and ns._ShopOpen and ns.PageOn("pvpshop")
    rows[i] = { icon = pl.kind == "Raid" and I .. "INV_Misc_Head_Dragon_01" or pl.kind == "Donjon" and I .. "INV_Misc_Key_10" or pl.kind == "Quête" and I .. "INV_Misc_Book_08" or pl.kind == "JcJ" and I .. "INV_BannerPVP_02" or I .. "INV_Misc_Bag_10",
      title = pl.kind == pl.name and ns.Tr(pl.name) or pl.name, sub = pl.kind ~= pl.name and ns.Tr(pl.kind) or pvp and FrEn("jusqu'au rang ", "up to rank ") .. pl.rank or "", right = ns.N(pl.n, FrEn("pièce", "piece"), FrEn("pièces", "pieces")),
      go = pl.zid and ns.PageOn("instances") and function() hub.instSel, hub.instTab = pl.zid, "boss"; ns:ShowHub("instances") end or shop and function() ns._ShopOpen(false) end or nil,
      tip = pl.zid and "Clic : ouvrir ce donjon" or shop and FrEn("Clic : ouvrir les récompenses JcJ", "Click: open the PvP rewards") or nil }
  end
  local stats = { { #heads, FrEn("premiers choix", "first picks"), nil, FrEn("premier choix", "first pick") } }
  if own then table.insert(stats, 1, { have, FrEn("déjà à toi", "already yours"), have > 0 and GREEN or nil, FrEn("déjà à toi", "already yours") }) end
  stats[#stats + 1] = { #places, FrEn("lieux où aller", "places to go"), nil, FrEn("lieu où aller", "place to go") }
  ns._Hero({ icon = classIcon(board.class), over = cName .. " · " .. sName, title = listName(S.list), pct = own and #heads > 0 and have / #heads * 100 or nil,
    line = #names > 0 and FrEn("Le plus de premiers choix : ", "Most first picks: ") .. table.concat(names, ", ") or "",
    stats = stats, head = FrEn("Où aller d'abord", "Where to go first"), rows = rows, none = FrEn("Rien à montrer pour cette liste.", "Nothing to show for this list.") })
  showRows(list, q ~= "" and FrEn("Aucun objet ne correspond.", "No item matches.") or FrEn("Rien à montrer pour cette spé et cette liste.", "Nothing to show for this spec and this list."))
  -- La fiche de droite : l'objet choisi s'il est dans le tableau, sinon le premier
  -- (objet choisi à l'instant par un clic : hub.selKey ; sinon celui d'avant)
  local sel, clicked = nil, tonumber(tostring(hub.selKey or ""):match("^i(%d+)$"))
  for _, row in ipairs(board.rows) do if not hiddenRow(row) then for _, e in ipairs(row.items) do if e.id == clicked then sel = e.id end end end end
  if not sel then for _, row in ipairs(board.rows) do if not hiddenRow(row) then for _, e in ipairs(row.items) do if e.id == S.sel then sel = e.id end end end end end
  sel = shown > 0 and (sel or first) or nil
  if sel then hub.selKey, hub.selData = "i" .. sel, { id = sel } else hub.selKey = false end
  S.sel = sel
  repaintAll()
end
end)
