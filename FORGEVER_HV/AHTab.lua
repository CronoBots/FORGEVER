local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module HV : la table partagée de FORGEVER, Data.lua)
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()

-- Onglet « FORGEVER » dans la fenêtre de l'hôtel des ventes (demande du 11/12/2026 : tout ce qu'on attend d'un addon
-- d'hôtel des ventes, dans le style de FORGEVER) : Vendre, Acheter, Bonnes affaires, Mes enchères.
-- Moteur (prix, demandes au jeu, mise en vente, annulation) : Auction.lua. Écrit d'après la documentation et la fenêtre
-- de Blizzard. Un clic de ta part = une seule mise en vente, un seul achat ou une seule annulation ; tout achat demande
-- un second clic avec le prix exact. Rien ne part tout seul, et la lecture complète ne se lance que par son bouton.
-- Seuls des cadres de l'addon sont créés ; ceux de Blizzard ne sont pas modifiés (pas de contamination).

if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local M, MT = ns.MoneyShort, ns.MoneyText
local tab, panel

---------------------------------------------------------------------------
-- Dessiné comme l'hôtel des ventes du jeu (Réglages, allumé au départ) : les dessins de Blizzard_AuctionHouseUI (branche
-- forever : fonds « auctionhouse-background-* », lignes « auctionhouse-rowstripe-1 », survol et choix
-- « auctionhouse-ui-row-highlight / -select ») et ses modèles de cadres (PortraitFrameTemplate, InsetFrameTemplate,
-- PanelTopTabButtonTemplate, UIPanelButtonTemplate). Ce sont des cadres de l'addon faits sur ces modèles : rien de la
-- fenêtre du jeu n'est touché. Un modèle ou un dessin absent : le style de FORGEVER à sa place.
---------------------------------------------------------------------------
local function gameLook() return not (ns.Confort and ns:Confort("ahGameLook") == false) end
local NOBOX = { SetColors = function() end, SetShown = function() end, Show = function() end, Hide = function() end, IsShown = function() return false end }
local function mute(o) if o and type(o.box) == "table" and o.box ~= NOBOX then o.box:SetShown(false); o.box = NOBOX end end
local function tmpl(kind, parent, t) local ok, f = pcall(CreateFrame, kind, nil, parent, t) return ok and f or nil end
-- Fond d'une zone : cadre creusé du jeu, et son dessin par-dessus le marbre
local function inset(c, atlas)
  local f = tmpl("Frame", c, "InsetFrameTemplate")
  if not f then return false end
  f:SetAllPoints(c); f:SetFrameLevel(c:GetFrameLevel())
  if atlas then
    local t = f:CreateTexture(nil, "BACKGROUND", nil, -4)
    t:SetPoint("TOPLEFT", 3, -3); t:SetPoint("BOTTOMRIGHT", -3, 3)
    if not (ns.GameArt and ns.GameArt(t, atlas)) then t:Hide() end
    f.art = t
  end
  mute(c)
  c.inset = f
  return true
end
-- Boutons pleins et à contour : le bouton rouge du jeu, dessiné sous le nôtre (qui garde son texte, ses clics, ses bulles)
local baseButton = makeButton
local function makeButton(parent, label, w, h, onClick, style)
  local b = baseButton(parent, label, w, h, onClick, style)
  if gameLook() and (style == nil or style == "primary" or style == "secondary") then
    local r = tmpl("Button", parent, "UIPanelButtonTemplate")
    if r then
      r:SetAllPoints(b); r:EnableMouse(false); r:SetText("")
      b:SetFrameLevel(r:GetFrameLevel() + 1)
      mute(b)
      b.red = r
      b:HookScript("OnShow", function() r:Show() end); b:HookScript("OnHide", function() r:Hide() end)
      b:HookScript("OnEnter", function() if r.LockHighlight then r:LockHighlight() end end)
      b:HookScript("OnLeave", function() if r.UnlockHighlight then r:UnlockHighlight() end end)
      b:HookScript("OnMouseDown", function() if not b.disabled then r:SetButtonState("PUSHED") end end)
      b:HookScript("OnMouseUp", function() r:SetButtonState("NORMAL") end)
      local restyle = b.Restyle
      local function paint() if b.disabled then if r.Disable then r:Disable() end elseif r.Enable then r:Enable() end; b.text:SetTextColor(b.disabled and 0.5 or 1, b.disabled and 0.5 or 0.82, b.disabled and 0.5 or 0); b:SetAlpha(1) end
      function b:Restyle() restyle(self); paint() end
      local setUsable, setActive = b.SetUsable, b.SetActive
      function b:SetUsable(on) setUsable(self, on); paint() end
      function b:SetActive(on) setActive(self, on); paint() end
      paint()
    end
  end
  return b
end
-- La page : view (vue), sel (objet choisi), offers (ses offres), phase (false, « quote », « confirm », « wait »), msg
local S = { view = "sell", off = {}, f = {}, phase = false }

local PW, PH = 813, 551            -- le panneau couvre toute la fenêtre du jeu (800 × 538), portrait compris
local LX, LW, RX, TOP = 12, 340, 364, 78
local RW, BH = PW - RX - 12, PH - TOP - 12
local ROW, LIST_Y = 36, 36
local ROWS = math.floor((BH - LIST_Y - 22) / ROW)
local OFF_H, OFF_N = 21, 10        -- offres en cours
local function keep() return 1 - ns.AHCutRate() end -- ce qui reste après la commission de l'hôtel des ventes
local RED_RGB, GREEN_RGB, GOLD_RGB, DIM_RGB = { 1, 0.45, 0.4 }, { 0.35, 1, 0.45 }, { 1, 0.82, 0.25 }, { 0.6, 0.62, 0.68 }
local VIEWS = { { "sell", "Vendre", 70 }, { "buy", "Acheter", 72 }, { "deals", "Bonnes affaires", 134 }, { "mine", "Mes enchères", 102 }, { "got", "Mes achats", 88 } }
local DURATIONS = { "2 h", "8 h", "24 h" } -- AUCTION_DURATION_ONE / TWO / THREE du client Forever

local refresh, pick, askOffers, showPanel, lookSell, lookList, lookMine, runCheck

---------------------------------------------------------------------------
-- Petits outils
---------------------------------------------------------------------------
local function when(t)
  if not t or t == 0 then return "jamais" end
  local s = time() - t
  if s < 90 then return "à l'instant" elseif s < 3600 then return string.format("il y a %d min", math.floor(s / 60)) end
  if s < 86400 then return string.format("il y a %d h", math.floor(s / 3600)) end
  return ns.Date("le %d/%m à %H:%M", t)
end
local function leftText(s)
  if not (ns.isNum(s) and s > 0) then return "" end
  if s >= 3600 then return string.format("encore %d h", math.floor(s / 3600 + 0.5)) end
  return string.format("encore %d min", math.max(1, math.floor(s / 60)))
end
-- Nom d'objet, de joueur ou de liste : montré tel quel, jamais traduit mot à mot
local function plain(fs, t) if ns.SetShownText then ns.SetShownText(fs, t) else fs:SetText(t) end end
local function plural(n, one, many) return n .. " " .. (n > 1 and (many or one .. "s") or one) end
-- Une demande de texte (nom d'une liste, liste à importer)
local function ask(label, initial, go, max)
  ns.Ask({ text = label, edit = initial or "", max = max or 40, accept = ACCEPT or "OK", cancel = CANCEL or "Annuler",
    onAccept = function(t) go(t or "") end })
end
local function say(t, color) S.msg = t and { t, color or GOLD_RGB } or nil end
local function keyOf(id, lvl, suf) return { itemID = id, itemLevel = lvl or 0, itemSuffix = suf or 0, battlePetSpeciesID = 0 } end
-- Objet de l'HV prêt à afficher : nom (avec son suffixe), icône, qualité
local function describe(x)
  local i = x.key and ns.AHKeyInfo(x.key)
  if i then
    x.name, x.icon, x.quality, x.commodity, x.loading = i.itemName, i.iconFileID, i.quality, i.isCommodity and true or false, nil
  elseif x.name == nil or x.loading or not x.icon then
    local n, q = itemName(x.id, x.link)
    x.name, x.quality, x.icon, x.loading = n, q, itemIcon(x.id), true
  end
  if x.link then x.name = x.link:match("%[(.-)%]") or x.name end
  return x
end
local function colored(x) return qhex(x.quality) .. (x.name or "?") .. "|r" end
local function itemTip(owner, x, lines)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  local ok = false
  if x.link then ok = pcall(GameTooltip.SetHyperlink, GameTooltip, x.link)
  elseif x.key and GameTooltip.SetItemKey then ok = pcall(GameTooltip.SetItemKey, GameTooltip, x.key.itemID, x.key.itemLevel or 0, x.key.itemSuffix or 0) end
  if not ok and x.id then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. x.id) end
  for i, l in ipairs(lines or {}) do
    if i == 1 then GameTooltip:AddLine(" ") end
    ns.TrAdd(GameTooltip, l, 0.75, 0.78, 0.85, true)
  end
  GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Filtres d'une recherche : { class = type, qual = qualité, lo, hi = niveau requis, ilo, ihi = niveau d'objet,
-- plo, phi = prix à l'unité (cuivre), mine = utilisable, exact = nom exact, cheap = bonnes affaires }
---------------------------------------------------------------------------
local CLASSES = { { 2, ns.FrEn("Armes", "Weapons") }, { 4, "Armures" }, { 0, "Consommables" }, { 7, "Artisanat" }, { 9, "Recettes" }, { 1, "Sacs" }, { 15, "Divers" } }
local QUALITIES = { { 2, "Vert et mieux" }, { 3, "Bleu et mieux" }, { 4, "Violet" } }
local RANGES = { { "lo", "hi", 99 }, { "ilo", "ihi", 999 }, { "plo", "phi", 9999999999 } }
local function nameOf(list, v) for _, c in ipairs(list) do if c[1] == v then return c[2] end end end
-- Filtres remis au propre (copie, ou liste reçue d'un ami) : valeurs connues seulement, minimum avant maximum
local function cleanF(f)
  local c = {}
  f = type(f) == "table" and f or {}
  if nameOf(CLASSES, f.class) then c.class = f.class end
  if nameOf(QUALITIES, f.qual) then c.qual = f.qual end
  for _, r in ipairs(RANGES) do
    local a, b = tonumber(f[r[1]]), tonumber(f[r[2]])
    a, b = a and a > 0 and math.min(r[3], math.floor(a)) or nil, b and b > 0 and math.min(r[3], math.floor(b)) or nil
    if a and b and a > b then a, b = b, a end
    c[r[1]], c[r[2]] = a, b
  end
  for _, k in ipairs({ "mine", "exact", "cheap" }) do c[k] = f[k] and true or nil end
  return c
end
-- Nombre de filtres posés (une fourchette compte pour un)
local function countF(f)
  local n = 0
  for _, k in ipairs({ "class", "qual", "mine", "exact", "cheap" }) do if f[k] then n = n + 1 end end
  for _, r in ipairs(RANGES) do if f[r[1]] or f[r[2]] then n = n + 1 end end
  return n
end
-- En clair : « Armures · Bleu et mieux · niv. 50–60 · iLvl 60+ · max 5 po » (short : sans le type, déjà dans le titre)
local function sayF(f, short)
  local t = { not short and nameOf(CLASSES, f.class) or nil }
  t[#t + 1] = nameOf(QUALITIES, f.qual)
  local function levels(word, a, b)
    if a or b then t[#t + 1] = word .. (a and b and (a == b and a or a .. "–" .. b) or a and (a .. "+") or ("max " .. b)) end
  end
  levels("niv. ", f.lo, f.hi); levels("iLvl ", f.ilo, f.ihi)
  if f.plo or f.phi then t[#t + 1] = f.plo and f.phi and (M(f.plo) .. " – " .. M(f.phi)) or f.plo and ("dès " .. M(f.plo)) or ("max " .. M(f.phi)) end
  if f.mine then t[#t + 1] = "utilisable" end
  if f.exact then t[#t + 1] = "nom exact" end
  if f.cheap then t[#t + 1] = "bonnes affaires" end
  return table.concat(t, " · ")
end
-- Le jeu cherche par nom, type ou niveau requis ; le reste trie ce qu'il a trouvé
local function canSearch(q, f) return q ~= "" or f.class ~= nil or f.lo ~= nil or f.hi ~= nil end

---------------------------------------------------------------------------
-- Listes d'achats : WFO_DB.ahLists = { { name, items = { ligne, … } }, … }. Une ligne est un objet { id, lvl, suf, q,
-- max = prix maximum à l'unité }, ou une recherche gardée avec ses filtres { s = texte, f = filtres }.
---------------------------------------------------------------------------
local function lists()
  ns.db.ahLists = type(ns.db.ahLists) == "table" and ns.db.ahLists or {}
  return ns.db.ahLists
end
-- Liste de courses des métiers : ce qu'il manque encore
local function craftList()
  local l = { name = "Liste de courses", craft = true, items = {} }
  local ok, t = pcall(ns.CraftListTotals or function() end, ns)
  for _, m in ipairs(ok and t and (t.flat or t.mats) or {}) do if m.miss > 0 then l.items[#l.items + 1] = { id = m.id, q = m.miss } end end
  return l
end
-- Texte d'une liste : « 2589*20 » (objet), puis « <5000 » (son prix maximum) ; « ?lin%20fin;c7;P5000 » (recherche).
-- Une version plus ancienne lit les objets et passe ce qu'elle ne connaît pas.
local FCODE = { { "class", "c" }, { "qual", "q" }, { "lo", "n" }, { "hi", "N" }, { "ilo", "i" }, { "ihi", "I" }, { "plo", "p" }, { "phi", "P" },
  { "mine", "m" }, { "exact", "e" }, { "cheap", "d" } }
local function listText(l)
  local t = {}
  for _, e in ipairs(l.items) do
    if e.id then
      t[#t + 1] = e.id .. (((e.lvl or 0) ~= 0 or (e.suf or 0) ~= 0) and ("." .. (e.lvl or 0) .. "." .. (e.suf or 0)) or "") .. "*" .. (e.q or 1)
        .. (e.max and string.format(",<%.0f", e.max) or "")
    else
      local p = "?" .. (e.s or ""):gsub("[^%w\128-\255]", function(c) return string.format("%%%02x", c:byte()) end)
      for _, c in ipairs(FCODE) do
        local v = e.f and e.f[c[1]]
        if v then p = p .. ";" .. c[2] .. (v == true and "" or string.format("%.0f", v)) end
      end
      t[#t + 1] = p
    end
  end
  return "FORGEVER:" .. l.name:gsub(":", " ") .. ":" .. table.concat(t, ",")
end
-- (numéro d'objet reçu en texte : un entier possible, rien d'autre — le jeu lève une erreur sur un nombre démesuré)
local function goodId(v)
  v = tonumber(v)
  return v and v >= 1 and v <= 10000000 and v == math.floor(v) and v or nil
end
local function readList(s)
  local name, body = tostring(s or ""):match("^%s*FORGEVER:([^:]+):(.*)$")
  if not name then return nil end
  local l = { name = strtrim(name):sub(1, 40), items = {} }
  for part in body:gmatch("[^,%s]+") do
    local id, rest, q = part:match("^(%d+)([%d%.%-]*)%*(%d+)$")
    local max, e = part:match("^<(%d+)$"), l.items[#l.items]
    if max and e and e.id then e.max = cleanF({ phi = max }).phi end
    local s, codes = part:match("^%?([^;]*)(.*)$")
    id = goodId(id)
    if #l.items >= 200 then break end
    if id then
      local lvl, suf = rest:match("^%.(%d+)%.(%-?%d+)$")
      l.items[#l.items + 1] = { id = id, lvl = tonumber(lvl), suf = tonumber(suf), q = math.max(1, math.min(9999, tonumber(q) or 1)) }
    elseif s then
      s = s:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end):gsub("[%c|]", "")
      local f = {}
      for k, v in codes:gmatch(";(%a)(%d*)") do
        for _, c in ipairs(FCODE) do if c[2] == k then f[c[1]] = tonumber(v) or true end end
      end
      f = cleanF(f)
      if #s <= 80 and canSearch(s, f) then l.items[#l.items + 1] = { s = s, f = next(f) and f or nil } end
    end
  end
  return #l.items > 0 and l or nil
end
-- Liste écrite à la main ou copiée d'ailleurs (30/12/2026) : une ligne par objet, « 3 x Étoffe de lin », « Étoffe de lin x3 »,
-- « 3 Étoffe de lin », « Étoffe de lin (3) », le nom seul, ou un lien d'objet. Un nom que nos données connaissent
-- exactement devient un objet avec sa quantité ; les autres deviennent une recherche gardée, sous leur nom.
-- Rend la liste (sans nom), le nombre d'objets reconnus et le nombre de recherches ; nil si rien n'est lisible.
local function readPlain(text)
  text = tostring(text or ""):gsub("×", "x") -- (« × » tient sur deux octets : les motifs de Lua ne le lisent pas)
  -- (collé dans une case d'une seule ligne, les retours peuvent manquer : une nouvelle ligne avant chaque « 3 x »)
  text = text:gsub("|n", "\n"):gsub(";", "\n"):gsub("([^\n%d])%s+(%d+%s*[xX]%s)", "%1\n%2"):gsub(",%s*(%d+%s*[xX]?%s)", "\n%1")
  local l, by, found, asked = { items = {} }, {}, 0, 0
  for line in text:gmatch("[^\r\n]+") do
    if #l.items >= 200 then break end
    local id = goodId(line:match("|Hitem:(%d+)"))
    local name = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h%[(.-)%]|h", "%1"):gsub("|", "")
    name = name:gsub("^[%s%-%*•·]+", ""):gsub("%s+$", "")
    -- (note en fin de ligne de nos propres textes : « (manque 2) », « (complet) »)
    name = name:gsub("%s*%([^%d%)][^%)]*%)$", "")
    local q, rest = name:match("^(%d+)%s*[xX]%s+(.+)$")
    if not q then rest, q = name:match("^(.-)%s+[xX]%s*(%d+)$") end
    if not q then q, rest = name:match("^[xX]%s*(%d+)%s+(.+)$") end -- (« ×3 Étoffe de lin »)
    if not q then rest, q = name:match("^(.-)%s*%((%d+)%)$") end
    if not q then q, rest = name:match("^(%d+)%s+(%D.*)$") end
    name = strtrim(rest or name)
    q = math.max(1, math.min(9999, tonumber(q) or 1))
    if not id and #name >= 3 and ns.FindItem then
      local okF, got, _, rank = pcall(ns.FindItem, name)
      if okF and got and rank == 1 then id = got end
    end
    if id then
      if by[id] then by[id].q = math.min(9999, by[id].q + q)
      else by[id] = { id = id, q = q }; l.items[#l.items + 1] = by[id]; found = found + 1 end
    elseif #name >= 3 and #name <= 80 and not by[name:lower()] then
      by[name:lower()] = true
      l.items[#l.items + 1] = { s = name, f = { exact = true } }; asked = asked + 1
    end
  end
  if #l.items == 0 then return nil end
  return l, found, asked
end
ns._AHListText, ns._AHReadList, ns._AHReadPlain = listText, readList, readPlain -- (tests)
-- « 12 en vente », ou « seulement 2 sur 5 en vente » quand il n'y en a pas assez pour ta quantité
function ns._AHForSale(n, want)
  if ns.isNum(n) and ns.isNum(want) and n < want then return string.format(ns.FrEn("seulement %d sur %d en vente", "only %d of %d for sale"), n, want) end
  return tostring(n) .. " " .. ns.Tr("en vente")
end
local function freeName(base)
  local n, i = base, 2
  local function taken(x) for _, l in ipairs(lists()) do if l.name == x then return true end end end
  while taken(n) do n = base .. " " .. i; i = i + 1 end
  return n
end
local function newList(go)
  ask("Nom de la liste :", freeName("Ma liste"), function(t)
    if t == "" then return end
    local l = { name = freeName(t), items = {} }
    table.insert(lists(), l)
    go(l)
  end)
end
local function listAdd(l, x, q)
  for _, e in ipairs(l.items) do
    if e.id == x.id and (e.suf or 0) == (x.key.itemSuffix or 0) and (e.lvl or 0) == (x.key.itemLevel or 0) then e.q = q return e end
  end
  local lvl, suf = x.key.itemLevel or 0, x.key.itemSuffix or 0
  local e = { id = x.id, lvl = lvl ~= 0 and lvl or nil, suf = suf ~= 0 and suf or nil, q = q }
  l.items[#l.items + 1] = e
  return e
end
-- Objets affichés d'une liste : jamais enregistrés avec elle
local shown = setmetatable({}, { __mode = "k" })
local function entryItem(e)
  local x = shown[e]
  if not x then
    local key = keyOf(e.id, e.lvl, e.suf)
    x = { key = key, kt = ns.AHKeyText(key), id = e.id, entry = e, rk = e }
    shown[e] = x
  end
  return describe(x)
end

---------------------------------------------------------------------------
-- Cadres
---------------------------------------------------------------------------
local function tones() return ns._Tones() end
local function card(parent, x, y, w, h, atlas)
  local c = CreateFrame("Frame", nil, parent)
  c:SetPoint("TOPLEFT", x, -y); c:SetSize(w, h)
  c.box = box(c, "BACKGROUND", 8)
  if gameLook() then inset(c, atlas) end
  return c
end
-- Petit champ de nombre (quantité, pièces) ; changed(valeur) : frappe du joueur seulement
local function numberField(parent, w, changed)
  local e = CreateFrame("EditBox", nil, parent)
  e:SetSize(w, 24); e:SetAutoFocus(false); e:SetNumeric(true); e:SetMaxLetters(6)
  setFont(e, "medium", 13); e:SetJustifyH("RIGHT"); e:SetTextInsets(6, 7, 0, 0)
  e.box = box(e, "BACKGROUND", 6)
  e.focus, e.nextField = false, false
  function e:Look() self.box:SetColors(skin().panel, self.focus and accent() or skin().border); self:SetTextColor(rgb(skin().text)) end
  function e:Num() return tonumber(self:GetText()) or 0 end
  function e:Put(n) n = string.format("%d", math.floor(n or 0)); if self:GetText() ~= n then self:SetText(n) end end
  e:SetScript("OnEditFocusGained", function(self) self.focus = true; self:HighlightText(); self:Look() end)
  e:SetScript("OnEditFocusLost", function(self) self.focus = false; self:HighlightText(0, 0); self:Look() end)
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  e:SetScript("OnTabPressed", function(self) if self.nextField then self.nextField:SetFocus() end end)
  e:SetScript("OnTextChanged", function(self, user) if user then changed(self:Num()) end end)
  return e
end
-- Un prix en trois champs : or, argent, cuivre, posés par place(champ, x)
local function moneyFields(parent, goldW, changed, place)
  local m, at = {}, 104
  for _, c in ipairs({ { "gold", goldW, "UI-GoldIcon" }, { "silver", 44, "UI-SilverIcon" }, { "copper", 44, "UI-CopperIcon" } }) do
    local e = numberField(parent, c[2], changed)
    if c[1] ~= "gold" then e:SetMaxLetters(2) end
    place(e, at)
    local i = parent:CreateTexture(nil, "ARTWORK"); i:SetTexture("Interface\\MoneyFrame\\" .. c[3]); i:SetSize(14, 14); i:SetPoint("LEFT", e, "RIGHT", 4, 0)
    m[c[1]], m[c[1] .. "I"] = e, i
    at = at + c[2] + 28
  end
  return m
end
local function newRow(parent, i)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(LW - 20, ROW - 3); b:SetPoint("TOPLEFT", 8, -(LIST_Y + (i - 1) * ROW))
  b.box = box(b, "BACKGROUND", 6)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(25, 25); b.icon:SetPoint("LEFT", 5, 0); b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.right = text(b, "GameFontHighlight", 12, "medium"); b.right:SetPoint("TOPRIGHT", -7, -3); b.right:SetJustifyH("RIGHT")
  b.right2 = text(b, "GameFontHighlightSmall", 10); b.right2:SetPoint("BOTTOMRIGHT", -7, 3); b.right2:SetJustifyH("RIGHT")
  b.name = text(b, "GameFontHighlight", 12, "medium"); b.name:SetPoint("TOPLEFT", 36, -3); b.name:SetPoint("RIGHT", b.right, "LEFT", -6, 0); b.name:SetWordWrap(false)
  b.sub = text(b, "GameFontHighlightSmall", 10); b.sub:SetPoint("BOTTOMLEFT", 36, 3); b.sub:SetPoint("RIGHT", b.right2, "LEFT", -6, 0); b.sub:SetWordWrap(false)
  b.head = text(b, "GameFontHighlight", 12, "bold"); b.head:SetPoint("BOTTOMLEFT", 2, 5); b.head:SetWidth(LW - 26); b.head:SetWordWrap(false)
  b.e, b.hover = false, false
  function b:Look()
    local e = self.e
    if not e or e.head then self.box:SetShown(false) return end
    self.box:SetColors((e.on or self.hover) and skin().hover or tones().row2, e.on and accent() or nil)
  end
  -- Lignes du jeu : une sur deux rayée, survol et choix éclairés
  if gameLook() then
    local function tex(atlas, layer, add)
      local t = b:CreateTexture(nil, layer); t:SetAllPoints()
      if add then t:SetBlendMode("ADD") end
      local ok = ns.GameArt and ns.GameArt(t, atlas)
      t:Hide()
      return ok and t or nil
    end
    local stripe, hl, sel = tex("auctionhouse-rowstripe-1", "BACKGROUND"), tex("auctionhouse-ui-row-highlight", "BORDER", true), tex("auctionhouse-ui-row-select", "BORDER", true)
    if stripe and hl and sel then
      mute(b)
      function b:Look()
        local e = self.e
        local on = e and not e.head
        stripe:SetShown(on and i % 2 == 1); hl:SetShown(on and self.hover and not e.on); sel:SetShown(on and e.on or false)
      end
    end
  end
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnEnter", function(self)
    local e = self.e
    self.hover = true; self:Look()
    if e and e.x then itemTip(self, e.x, e.tip)
    elseif e and e.tip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      for _, l in ipairs(e.tip) do ns.TrAdd(GameTooltip, l, 0.85, 0.88, 0.92, true) end
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Look(); GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self, button)
    local e = self.e
    if not e or e.head then return end
    if IsShiftKeyDown() and e.x and e.x.link then ns.InsertLink(e.x.link) return end
    if button == "RightButton" then if e.alt then e.alt() end elseif e.go then e.go() end
  end)
  return b
end
-- Ligne d'un objet : go au clic gauche, alt au clic droit
local function row(x, sub, right, right2, color, go, alt, tip)
  return { x = x, icon = x.icon, name = colored(x), sub = sub, right = right, right2 = right2, color = color, go = go, alt = alt, tip = tip,
    on = S.sel ~= nil and x.rk ~= nil and S.sel.rk == x.rk }
end

---------------------------------------------------------------------------
-- Vue « Vendre » : tes sacs
---------------------------------------------------------------------------
local SORTS = { { "value", "Valeur" }, { "name", "Nom" }, { "quality", "Qualité" } }
local function hidden() ns.db.ahHidden = ns.db.ahHidden or {}; return ns.db.ahHidden end
local function bagItems()
  local out = ns:AHSellable()
  for _, x in ipairs(out) do
    local commodity = x.commodity
    x.rk = "bag:" .. x.kt
    describe(x)
    x.commodity = commodity -- (le jeu le dit pour cet objet précis)
    x.price, x.t = ns:AHPriceInfo(x.id, x.link, x.key.itemSuffix)
    x.vendor = x.sell and x.price and x.price * keep() <= x.sell or false
    x.value = math.max((x.price or 0) * keep(), x.sell or 0) * x.n
  end
  local how = ns.db.ahBagSort or "value"
  table.sort(out, function(a, b)
    if how == "quality" and (a.quality or 0) ~= (b.quality or 0) then return (a.quality or 0) > (b.quality or 0) end
    if how == "value" and a.value ~= b.value then return a.value > b.value end
    if a.name ~= b.name then return tostring(a.name) < tostring(b.name) end
    return a.kt < b.kt
  end)
  return out
end
local function sellRows()
  local items, out, hid = bagItems(), {}, hidden()
  local here, vendor, unknown, hide, sum = {}, {}, {}, {}, 0
  S.bag = {}
  for _, x in ipairs(items) do
    if hid[x.id] then hide[#hide + 1] = x
    elseif not x.price then unknown[#unknown + 1] = x
    elseif x.vendor then vendor[#vendor + 1] = x
    else here[#here + 1] = x; sum = sum + x.price * keep() * x.n end
  end
  local function group(title, l, masked)
    if #l == 0 then return end
    out[#out + 1] = { head = title }
    for _, x in ipairs(l) do
      if not masked then S.bag[#S.bag + 1] = x end
      local age = ns.AHAge(x.t)
      out[#out + 1] = row(x, "×" .. x.n .. (x.price and (" · " .. M(x.price) .. (age and (" · " .. age) or "")) or ""),
        x.price and M(x.vendor and x.sell * x.n or x.price * x.n) or "—", x.vendor and "au marchand" or x.price and "à l'HV" or "jamais vu", x.vendor and GOLD_RGB or nil,
        function() pick(x) end,
        function() hid[x.id] = not masked or nil; refresh() end,
        { masked and "Clic droit : proposer à nouveau" or "Clic droit : ne plus proposer" })
    end
  end
  group("À vendre ici · " .. M(math.floor(sum)), here)
  group("Le marchand en donne autant ou plus", vendor)
  group("Prix encore inconnu", unknown)
  if S.showHidden then group("Objets cachés", hide, true) end
  if #hide > 0 and not S.showHidden then S.foot = plural(#hide, "objet caché", "objets cachés") .. " · liste « Trier » pour les revoir"
  elseif #items > 0 then S.foot = "Clic droit : ne plus proposer un objet" end
  return out, "Rien à vendre dans tes sacs."
end

---------------------------------------------------------------------------
-- Vue « Acheter » : recherche, listes
---------------------------------------------------------------------------
local QKEY = { [0] = "PoorQuality", "CommonQuality", "UncommonQuality", "RareQuality", "EpicQuality", "LegendaryQuality", "ArtifactQuality" }
local function recent() ns.db.ahRecent = ns.db.ahRecent or {}; return ns.db.ahRecent end
local function remember(q)
  if not q or q == "" then return end
  local r = recent()
  for i = #r, 1, -1 do if r[i]:lower() == q:lower() then table.remove(r, i) end end
  table.insert(r, 1, q); r[13] = nil
end
local function queryFor(q, f)
  local query, F = ns.AHQuery(q), Enum.AuctionHouseFilter or {}
  if f.qual then
    query.filters = {}
    for i = f.qual, 6 do if F[QKEY[i]] then query.filters[#query.filters + 1] = F[QKEY[i]] end end
  end
  if f.mine and F.UsableOnly then query.filters[#query.filters + 1] = F.UsableOnly end
  if f.exact and q ~= "" and F.ExactMatch then query.filters[#query.filters + 1] = F.ExactMatch end
  if f.class then query.itemClassFilters = { { classID = f.class } } end
  if f.lo or f.hi then query.minLevel, query.maxLevel = f.lo or 0, f.hi or 0 end -- (0 : pas de limite, comme la fenêtre du jeu)
  return query
end
local function readRows(rows)
  local out = {}
  for _, r in ipairs(rows) do
    local k = r.itemKey
    if k and ns.isNum(r.minPrice) then
      out[#out + 1] = { rk = "buy:" .. ns.AHKeyText(k), key = k, id = k.itemID, p = r.minPrice, n = r.totalQuantity or 0 }
    end
  end
  return out
end
-- Niveau d'objet d'une ligne de l'HV : celui de l'offre, sinon celui de la base, sinon celui du jeu (nil : pas encore reçu)
local function ilvlOf(x)
  if x.ilvl then return x.ilvl end
  local l = x.key.itemLevel or 0
  if l == 0 then local d = ns.DBItem(x.id); l = d and d.ilvl or 0 end
  if l == 0 then
    local ok, _, _, _, n = pcall((C_Item and C_Item.GetItemInfo) or GetItemInfo, x.id)
    l = ok and ns.isNum(n) and n or 0
  end
  if l > 0 then x.ilvl = l end
  return x.ilvl
end
-- Bonne affaire : gain au marchand, ou baisse en % sur le prix habituel ; 10 pa par exemplaire au moins
local function bargain(x)
  local sell = ns:VendorSellPrice(x.id)
  local gain = sell and x.p > 0 and sell - x.p >= (ns.AH_DEAL_MIN or 1000) and sell - x.p or nil
  return gain, not gain and (x.key.itemSuffix or 0) == 0 and ns:AHDeal(x.id, x.p) or nil
end
-- Filtres que le jeu ne connaît pas : prix, niveau d'objet, bonnes affaires
local function passes(x, f)
  if f.plo and x.p < f.plo or f.phi and x.p > f.phi then return false end
  if f.ilo or f.ihi then
    local l = ilvlOf(x)
    if not l then S.needInfo = true end
    if not l or f.ilo and l < f.ilo or f.ihi and l > f.ihi then return false end
  end
  if f.cheap then local gain, deal = bargain(x); return (gain or deal) and true or false end
  return true
end
local function filtered(rows, f)
  local out = {}
  for _, x in ipairs(rows) do if passes(x, f) then out[#out + 1] = x end end
  return out
end
local function search(q)
  q = strtrim(q or "")
  S.line = nil
  if not canSearch(q, S.f) then S.token, S.q, S.results, S.list, S.searching = nil, "", nil, nil, false; refresh() return end
  S.q, S.list, S.searching, S.results, S.off.buy = q, nil, true, nil, 0
  local query, token = queryFor(q, S.f), {}
  S.token = token
  ns:AHBrowse(function() C_AuctionHouse.SendBrowseQuery(query) end, function(rows)
    if S.token ~= token then return end
    S.searching, S.results = false, readRows(rows)
    local only = filtered(S.results, S.f)
    -- Objet précis demandé (une amélioration, un souhait cliqué dans la fenêtre FORGEVER) : sa ligne est choisie
    local want = S.want
    S.want = nil
    if want and S.view == "buy" then
      for _, x in ipairs(S.results) do
        if x.id == want.id and (x.key.itemSuffix or 0) == (want.suf or 0) then x.again = want.n; pick(x) return end
      end
    end
    if #only == 1 and S.view == "buy" then pick(only[1]) else refresh() end
  end)
  refresh()
end
-- Offres lues : le prix le plus bas et le nombre en vente
local function seenIn(l)
  if #l == 0 then return nil end
  local n, own = 0, false
  for _, o in ipairs(l) do n = n + o.n; own = own or o.own end
  return { p = l[1].p, n = n, own = own }
end
-- Une liste ouverte : ses objets en une demande, puis une recherche par ligne « recherche », l'une après l'autre
local lineFound = setmetatable({}, { __mode = "k" }) -- ligne → ce qui est en vente (jamais enregistré avec la liste)
local function lookLines(l)
  if S.list ~= l then return end
  local e
  for _, o in ipairs(l.items) do if not o.id and not lineFound[o] then e = o break end end
  if not e or not ns:IsAHOpen() then S.searching = false; refresh() return end
  local f = e.f
  S.searching = true; refresh()
  ns:AHBrowse(function() C_AuctionHouse.SendBrowseQuery(queryFor(e.s or "", f or {})) end, function(rows)
    if e.f == f then lineFound[e] = readRows(rows) end -- (filtres changés entre-temps : cherchée à nouveau)
    lookLines(l)
  end)
end
-- Objets de la liste que la recherche groupée n'a pas rendus : leurs offres sont demandées une par une, comme quand tu les
-- choisis, avant d'écrire « pas en vente »
local ONE_MAX = 40
local ones -- { l = liste, keys = ce qui reste, key = demandé maintenant }
local function nextOne()
  local o = ones
  if not o then return end
  if S.list ~= o.l or not ns:IsAHOpen() then ones = nil return end
  o.key = table.remove(o.keys, 1)
  if not o.key then ones = nil; lookLines(o.l) return end
  local key, info = o.key, ns.AHKeyInfo(o.key)
  ns:AHAskOffers(key, not info or info.isCommodity, "one")
  C_Timer.After(6, function() if ones == o and o.key == key then nextOne() end end) -- (pas de réponse : la suivante)
end
local function oneSeen(id)
  local o = ones
  if not (o and o.key and o.key.itemID == id) then return end
  local l = ns:AHOffers(o.key, true)
  if #l == 0 then l = ns:AHOffers(o.key, false) end
  if S.found and S.list == o.l then S.found[ns.AHKeyText(o.key)] = seenIn(l) end
  nextOne()
end
lookList = function()
  local l = S.list
  ones = nil
  if not l or not ns:IsAHOpen() then return end
  local keys = {}
  for _, e in ipairs(l.items) do if e.id then keys[#keys + 1] = keyOf(e.id, e.lvl, e.suf) end end
  if #keys == 0 then S.found = {}; lookLines(l) return end
  S.searching = true; refresh()
  ns:AHLookKeys(keys, function(found)
    if S.list ~= l then return end
    S.found = found
    local left = {}
    for _, k in ipairs(keys) do if not found[ns.AHKeyText(k)] and #left < ONE_MAX then left[#left + 1] = k end end
    ones = { l = l, keys = left }
    nextOne(); refresh()
  end)
end
local function openList(l)
  S.token = nil
  S.list, S.line, S.results, S.found, S.searching, S.q, S.off.buy = l, nil, nil, nil, false, "", 0
  for _, e in ipairs(l.items) do lineFound[e] = nil end
  pick(nil); lookList()
end
-- Ligne « recherche » ajoutée ou changée : seulement ce qui manque est demandé
local function lookAgain(l, e)
  lineFound[e] = nil
  if S.found then lookLines(l) else lookList() end
end
local function removeEntry(l, e)
  for i, o in ipairs(l.items) do if o == e then table.remove(l.items, i) break end end
  if S.line == e then S.line = nil end
  pick(nil)
end
-- Garde la recherche du moment (texte et filtres) dans une liste ; déjà dedans : rien de plus
local function sameF(a, b)
  for _, c in ipairs(FCODE) do if (a or {})[c[1]] ~= (b or {})[c[1]] then return false end end
  return true
end
local function keepSearch(l)
  local f = cleanF(S.f)
  local e
  for _, o in ipairs(l.items) do if o.s == S.q and sameF(o.f, f) then e = o end end
  if not e then l.items[#l.items + 1] = { s = S.q, f = next(f) and f or nil } end
  say("Recherche ajoutée à « " .. l.name .. " ».", GREEN_RGB); refresh()
end
-- Les lignes d'une recherche, une fois filtrée
local function resultRows(out, rows, f, q)
  for _, x in ipairs(filtered(rows, f)) do
    describe(x)
    local gain, deal = bargain(x)
    out[#out + 1] = row(x, x.n .. " en vente" .. (gain and " · moins cher que le marchand" or ""), M(x.p),
      gain and ("+" .. M(gain) .. " au marchand") or deal and string.format("−%.0f %% que d'habitude", deal) or "l'unité", (gain or deal) and GREEN_RGB or nil,
      function() if q then remember(q) end pick(x) end)
  end
end
local function buyRows()
  local out = {}
  local l = S.list
  if l then
    if S.line then
      -- Une ligne « recherche » ouverte : ce qui est en vente avec ses filtres
      local e = S.line
      out[1] = { icon = "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up", own = true, name = l.name, sub = "Revenir à la liste", go = function() S.line, S.off.buy = nil, 0; pick(nil) end }
      if lineFound[e] then resultRows(out, lineFound[e], e.f or {}) end
      if #out == 1 then out[2] = { head = lineFound[e] and "Rien en vente avec ces filtres." or "Recherche en cours…" }
      else S.foot = plural(#out - 1, "objet trouvé", "objets trouvés") end
      return out
    end
    local total, miss, over, objects, known = 0, 0, 0, 0, S.found
    local asking = {} -- pas encore vérifiés un par un
    for _, k in ipairs(ones and ones.l == l and ones.keys or {}) do asking[ns.AHKeyText(k)] = true end
    if ones and ones.l == l and ones.key then asking[ns.AHKeyText(ones.key)] = true end
    for _, e in ipairs(l.items) do
      local remove = not l.craft and function() removeEntry(l, e) end or nil
      if e.id then
        local x = entryItem(e)
        local f = known and S.found[x.kt]
        local dear = f and e.max and f.p > e.max
        objects = objects + 1
        if dear then over = over + 1 elseif f then total = total + f.p * math.min(e.q or 1, ns.isNum(f.n) and f.n or 1e9) elseif known and not asking[x.kt] then miss = miss + 1 end
        -- (plusieurs à acheter : ce que la ligne coûte en tout, à côté du prix à l'unité)
        out[#out + 1] = row(x, "×" .. (e.q or 1) .. " à acheter" .. (f and (" · " .. ns._AHForSale(f.n, e.q or 1)) or "")
          .. (f and (e.q or 1) > 1 and not dear and (" · " .. ns.FrEn("en tout ", "total ") .. M(f.p * math.min(e.q or 1, ns.isNum(f.n) and f.n or 1e9))) or ""), f and M(f.p) or "—",
          dear and "trop cher" or e.max and ("max " .. M(e.max)) or f and "l'unité" or (known and not asking[x.kt] and "pas en vente" or ""),
          dear and RED_RGB or f and e.max and GREEN_RGB or known and not f and DIM_RGB or nil, function() pick(x) end,
          remove, not l.craft and { e.max and ("Ton prix maximum : " .. MT(e.max)) or "Pour fixer un prix maximum : choisis-le, puis « Prix max »", "Clic droit : retirer de la liste" } or nil)
      else
        local rows, low = lineFound[e] and filtered(lineFound[e], e.f or {}), nil
        for _, x in ipairs(rows or {}) do low = math.min(low or x.p, x.p) end
        local named = (e.s or "") ~= ""
        local what = sayF(e.f or {}, not named)
        if what == "" then what = named and "Sans filtre" or "Sans autre filtre" end
        out[#out + 1] = { icon = "Interface\\Icons\\INV_Misc_Spyglass_03", own = named, name = named and e.s or nameOf(CLASSES, (e.f or {}).class) or "Tous les objets",
          sub = what, right = low and M(low) or "—", right2 = rows and (#rows > 0 and plural(#rows, "trouvé") or "rien") or "",
          color = rows and (low and GREEN_RGB or DIM_RGB) or nil, alt = remove,
          go = function()
            S.line, S.off.buy = e, 0
            pick(nil)
            if not lineFound[e] and not S.searching then lookLines(l) end -- (hôtel des ventes fermé avant la réponse)
          end,
          tip = { what, "Clic : voir ce qui est en vente, et changer ses filtres", "Clic droit : retirer de la liste" } }
      end
    end
    if known and objects > 0 then
      S.foot = "Toute la liste : environ " .. M(total) .. (miss > 0 and (" · " .. plural(miss, "introuvable")) or "") .. (over > 0 and (" · " .. plural(over, "trop cher", "trop chers")) or "")
      -- Ton or en face du total : assez, ou combien il manque
      local okG, gold = pcall(GetMoney)
      if okG and ns.isNum(gold) and total > 0 then
        S.foot = S.foot .. " · " .. (gold >= total and ns.FrEn("tu as ", "you have ") .. M(gold)
          or "|cffff6060" .. ns.FrEn("il te manque ", "you are short ") .. M(total - gold) .. "|r")
      end
    end
    return out, l.craft and "Rien à acheter : ajoute des recettes à ta liste de courses, page Métiers."
      or "Liste vide. Cherche un objet, puis clique sur « Ajouter à une liste »."
  end
  if S.results then
    resultRows(out, S.results, S.f, S.q)
    if #out > 0 then S.foot = plural(#out, "objet trouvé", "objets trouvés") .. " · « Listes » : garder cette recherche" end
    return out, countF(S.f) > 0 and "Rien en vente avec ces filtres." or "Rien en vente sous ce nom."
  end
  if S.searching then return out, "Recherche en cours…" end
  -- Au départ : tes listes et tes dernières recherches
  out[#out + 1] = { head = "Tes listes" }
  local c = craftList()
  if #c.items > 0 then
    out[#out + 1] = { icon = "Interface\\Icons\\INV_Crate_01", name = c.name, sub = plural(#c.items, "composant") .. " pour tes recettes", go = function() openList(c) end }
  end
  for _, x in ipairs(lists()) do
    out[#out + 1] = { icon = "Interface\\Icons\\INV_Misc_Note_01", own = true, name = x.name, sub = plural(#x.items, "ligne"), go = function() openList(x) end }
  end
  out[#out + 1] = { icon = "Interface\\Icons\\INV_Misc_Note_02", name = "Nouvelle liste…", sub = "Ce que tu achètes souvent, cherché d'un seul clic", go = function() newList(openList) end }
  if #recent() > 0 then out[#out + 1] = { head = "Dernières recherches" } end
  for _, q in ipairs(recent()) do
    out[#out + 1] = { icon = "Interface\\Icons\\INV_Misc_Spyglass_03", own = true, name = q, sub = "Chercher à nouveau", go = function() remember(q); search(q) end }
  end
  return out
end

---------------------------------------------------------------------------
-- Vue « Bonnes affaires » : trouvées à la dernière lecture des prix (ns:AHFindDeals)
---------------------------------------------------------------------------
local DEAL = {
  vendor = { "Moins cher que le prix du marchand", " · marchand ", "Achète, puis revends à n'importe quel marchand : le gain est sûr." },
  dis = { "À désenchanter", " · composants ", "Ses composants se vendent plus cher que lui, en moyenne." },
  craft = { "À fabriquer pour revendre" },
  market = { "Sous le prix habituel", " · d'habitude ", "Bien en dessous de son prix des derniers jours : à garder pour toi, ou à remettre en vente." },
}
local function dealItem(d)
  local x = shown[d]
  if not x then
    local key = keyOf(d.id, d.lvl, d.suf)
    x = { key = key, kt = ns.AHKeyText(key), id = d.id, rk = d }
    if d.kind == "craft" then x.craft = d else x.deal = d end
    shown[d] = x
  end
  return describe(x)
end
-- Fabrications qui rapportent : juste après les affaires sûres du marchand
local function craftRows(out)
  local list = ns:CraftProfits()
  if #list == 0 then return end
  out[#out + 1] = { head = DEAL.craft[1] .. " (" .. #list .. ")" }
  S.craftRank = nil
  for i, d in ipairs(list) do
    if i > 60 then break end
    local x, mine, who = dealItem(d), false, nil
    for k in pairs(d.recipe.by) do if k == ns.charKey then mine = true else who = who or k end end
    local tip = { d.via and "Le marchand paie ce prix : le gain est sûr." or "Prix de vente, moins la commission, le dépôt et les composants.",
      not d.via and "Le jeu te rend le dépôt si l'objet se vend : il est compté ici par prudence." or nil }
    if d.unsure then tip[#tip + 1] = "Une seule offre, jamais vue avant : ce prix n'est pas sûr." end
    if d.old then tip[#tip + 1] = "Un des prix du calcul a plus de deux jours : relis les prix avant d'acheter." end
    if d.thin then tip[#tip + 1] = "Marge fragile : une petite baisse du prix de vente efface le bénéfice." end
    if d.n then tip[#tip + 1] = d.n == 0 and "Aucun en vente à la dernière lecture." or (plural(d.n, "exemplaire") .. " en vente à la dernière lecture.") end
    -- Sous le bénéfice : ce qui dit s'il est fiable (prix pas sûr, prix ancien, marge fragile), sinon ce qu'il rapporte
    -- par rapport à la mise, et la concurrence
    local note = d.unsure and "prix pas sûr" or d.old and "prix ancien" or d.thin and "marge fragile"
      or d.via and "gain sûr" or ((d.pct and ("+" .. d.pct .. " %") or "par objet") .. (d.n and d.n > 0 and (" · " .. d.n .. " en vente") or ""))
    local doubt = d.unsure or d.old or d.thin
    if (d.rank or 1) >= 2 and S.craftRank == 1 then out[#out + 1] = { head = "Moins sûres" } end
    S.craftRank = d.rank or 1
    out[#out + 1] = row(x, "Composants " .. M(d.p) .. (d.via and " · marchand " or " · HV ") .. M(d.v) .. (not mine and who and (" · par " .. ns.ShortName(who)) or ""),
      "+" .. M(d.g), note, doubt and GOLD_RGB or GREEN_RGB, function() pick(x) end, nil, tip)
  end
end
local function dealRows()
  local out, last, n = {}, nil, {}
  local list, t = ns:AHDeals()
  for _, d in ipairs(list) do n[d.kind] = (n[d.kind] or 0) + 1 end
  local crafted = false
  for _, d in ipairs(list) do
    if d.kind ~= "vendor" and not crafted then crafted = true; craftRows(out) end
    local k = DEAL[d.kind]
    if d.kind ~= last then last = d.kind; out[#out + 1] = { head = k[1] .. " (" .. n[d.kind] .. ")" } end
    local x = dealItem(d)
    out[#out + 1] = row(x, M(d.p) .. k[2] .. M(d.v), "+" .. M(d.g), "par objet", GREEN_RGB, function() pick(x) end,
      function() ns:AHDropDeal(d); if S.sel == x then pick(nil) else refresh() end end, { k[3], "Clic droit : retirer de la liste" })
  end
  if not crafted then craftRows(out) end
  S.sure = 0 -- ce que « Tout acheter » prendrait encore
  for _, d in ipairs(list) do if d.kind == "vendor" and not (S.run and S.run.skip[d]) then S.sure = S.sure + 1 end end
  if #list > 0 then S.foot = "Trouvées " .. when(t) .. " · les meilleures partent vite" end
  if ns:IsScanning() or ns:AHFindingDeals() then return out, "Lecture en cours…" end
  return out, t > 0 and "Aucune bonne affaire à la dernière lecture." or "Clique sur « Lire les prix » : les bonnes affaires s'affichent ici."
end

---------------------------------------------------------------------------
-- Vue « Mes enchères »
---------------------------------------------------------------------------
lookMine = function()
  local keys, seen = {}, {}
  for _, a in ipairs(S.owned or {}) do if not a.sold and not seen[a.kt] then seen[a.kt] = true; keys[#keys + 1] = a.key end end
  S.mineT = GetTime()
  if #keys == 0 then return end
  ns:AHLookKeys(keys, function(found) S.mineFound = found; refresh() end)
end
-- Prix d'un autre vendeur moins cher que toi (et que toutes tes enchères de cet objet)
local function beaten(a)
  local f = S.mineFound and S.mineFound[a.kt]
  if a.sold or not f or f.p >= a.p then return nil end
  for _, o in ipairs(S.owned) do if not o.sold and o.kt == a.kt and o.p <= f.p then return nil end end
  return f.p
end
local function mineRows()
  local out, bad, ok, sold, sum, won = {}, {}, {}, {}, 0, 0
  for _, a in ipairs(S.owned or {}) do
    a.x = a.x or { key = a.key, kt = a.kt, id = a.key.itemID, link = a.link, rk = "mine:" .. a.id, auction = a }
    describe(a.x)
    a.low = beaten(a)
    if a.sold then sold[#sold + 1] = a; won = won + a.p * a.n
    else
      sum = sum + a.p * a.n
      if a.low then bad[#bad + 1] = a else ok[#ok + 1] = a end
    end
  end
  S.beaten = bad
  local function group(title, l, right2, color)
    if #l == 0 then return end
    out[#out + 1] = { head = title .. " (" .. #l .. ")" }
    for _, a in ipairs(l) do
      local left = not a.sold and leftText(a.left) or ""
      out[#out + 1] = row(a.x, "×" .. a.n .. " · " .. M(a.p) .. (a.n > 1 and " l'unité" or "") .. (left ~= "" and (" · " .. left) or ""), M(a.p * a.n),
        a.low and ("ailleurs " .. M(a.low)) or right2, color, function() pick(a.x) end)
    end
  end
  group("Moins cher ailleurs", bad, "", RED_RGB)
  group("En vente", ok, S.mineFound and "la moins chère" or "", nil)
  group("Vendu, l'or arrive par courrier", sold, "vendu", GREEN_RGB)
  if S.owned and #S.owned > 0 then S.foot = "En vente : " .. M(sum) .. (won > 0 and (" · vendu : " .. M(won)) or "") end
  return out, S.owned and "Tu n'as rien en vente." or "Lecture de tes enchères…"
end

---------------------------------------------------------------------------
-- Vue « Mes achats » : notés au fil de l'eau (Auction.lua), choisis pour en racheter
---------------------------------------------------------------------------
local function gotRows()
  local out, last, today, week = {}, nil, 0, 0
  local day0 = date("*t")
  day0 = time({ year = day0.year, month = day0.month, day = day0.day, hour = 0 })
  for _, b in ipairs(ns:AHBuys()) do
    local g = b.t >= day0 and "Aujourd'hui" or b.t >= day0 - 86400 and "Hier" or b.t >= day0 - 6 * 86400 and "Ces 7 derniers jours" or "Plus ancien"
    if b.t >= day0 then today = today + b.p end
    if b.t >= day0 - 6 * 86400 then week = week + b.p end
    if g ~= last then last = g; out[#out + 1] = { head = g } end
    local x = shown[b]
    if not x then
      local key = keyOf(b.id, b.lvl, b.suf)
      x = { key = key, kt = ns.AHKeyText(key), id = b.id, link = b.link, rk = b }
      shown[b] = x
    end
    x.again = b.n
    describe(x)
    local now = ns:AHPriceInfo(b.id, b.link, b.suf)
    out[#out + 1] = row(x, "×" .. b.n .. (b.n > 1 and (" · " .. M(b.p / b.n) .. " l'unité") or "") .. " · " .. ns.Date(b.t >= day0 - 86400 and "%H:%M" or "%d/%m", b.t), M(b.p),
      now and ("HV " .. M(now)) or "", nil, function() pick(x) end, function() ns:AHDropBuy(b); if S.sel == x then pick(nil) else refresh() end end,
      { b.by and ("Vendeur : " .. b.by) or "Ses offres du moment s'affichent à droite, pour en racheter", "Clic droit : retirer de la liste" })
  end
  if #out > 0 then S.foot = "Dépensé : " .. M(today) .. " aujourd'hui · " .. M(week) .. " en 7 jours" end
  return out, "Rien pour l'instant : tes achats à l'hôtel des ventes se notent ici à partir de maintenant."
end
local ROWS_OF = { sell = sellRows, buy = buyRows, deals = dealRows, mine = mineRows, got = gotRows }

---------------------------------------------------------------------------
-- Objet choisi
---------------------------------------------------------------------------
local function offers() return S.sel and S.loaded and S.offers or {} end
-- Enchère de quelqu'un d'autre, la moins chère
local function firstOffer() for _, o in ipairs(offers()) do if not o.own then return o end end end
local function qty() return math.max(1, panel.form.qty:Num()) end
local function price()
  local f = panel.form
  return f.gold:Num() * 10000 + f.silver:Num() * 100 + f.copper:Num()
end
local function putPrice(p)
  p = math.floor(p or 0)
  local f = panel.form
  f.gold:Put(math.floor(p / 10000)); f.silver:Put(math.floor(p / 100) % 100); f.copper:Put(p % 100)
end
-- Coût de n objets vendus à l'unité, en commençant par les moins chers ; combien on en trouve ; prix du plus cher d'entre eux
local function costOf(n)
  local cost, left, top = 0, n, 0
  for _, o in ipairs(offers()) do
    local k = math.min(left, o.n - (o.mine or 0))
    if k > 0 then cost, left, top = cost + o.p * k, left - k, o.p end
    if left <= 0 then break end
  end
  return cost, n - left, top
end
-- Liste à toi (pas la liste de courses des métiers), et la ligne choisie dedans
local function myEntry() return S.view == "buy" and S.list and not S.list.craft and S.sel and S.sel.entry or nil end
-- Prix maximum que tu t'es fixé : celui de l'objet dans sa liste, sinon celui de la recherche
local function priceCap()
  if S.view ~= "buy" then return nil end
  local e = myEntry()
  if e then return e.max end
  local f = S.line and S.line.f or not S.list and S.f
  return f and f.phi or nil
end
askOffers = function()
  local x = S.sel
  if not x or not ns:IsAHOpen() then return end
  if x.commodity == nil then describe(x) end
  if x.commodity == nil then return end -- (repris à ITEM_KEY_ITEM_INFO_RECEIVED)
  ns:AHAskOffers(x.key, x.commodity)
end
local function dropQuote()
  if S.quote then S.quote = nil; pcall(C_AuctionHouse.CancelCommoditiesPurchase) end
  S.phase = false
end
pick = function(x, keep)
  dropQuote()
  if not keep then S.run = nil end -- (tu choisis toi-même autre chose : « Tout acheter » s'arrête)
  S.sel, S.offers, S.loaded, S.touched, S.offer, S.units, S.offOff = x, nil, false, false, nil, nil, 0
  S.pickT, S.late = GetTime(), false
  say(nil)
  if x then
    panel.form.qty:Put(S.view == "sell" and x.n or x.entry and x.entry.q or x.again or 1)
    if S.view == "sell" then putPrice(ns:AHPriceInfo(x.id, x.link, x.key.itemSuffix) or (x.sell or 0) * 1.5) end
    askOffers()
  end
  refresh()
end
-- Les offres arrivent : prix conseillé (vente), nombre à acheter (bonne affaire), offre choisie (équipement)
local function onOffers(id)
  local x = S.sel
  if not x or (id and id ~= x.id) then return end
  local all = ns:AHOffers(x.key, x.commodity)
  S.offers, S.loaded = all, true
  if S.view == "buy" and S.list and S.found and x.entry then S.found[x.kt] = seenIn(all) end -- (la ligne dit la même chose que la fiche)
  if S.view == "sell" then
    if S.touched then return end
    S.advice, S.why, S.skipped = ns:AHAdvice(all, qty())
    if not S.advice then
      S.advice = ns:AHHistory(x.id) or ns:AHPriceInfo(x.id, x.link, x.key.itemSuffix) or (x.sell or 0) * 1.5
      S.why = "none"
    end
    S.advice = ns.AHRound(S.advice)
    putPrice(S.advice)
    return
  end
  if x.deal then
    local n, cost, gain = ns:AHDealUnits(x.deal, all)
    S.units = { n = n, cost = cost, gain = gain }
    if n == 0 then
      ns:AHDropDeal(x.deal)
      if not S.msg and not S.run then say("Trop tard : l'offre est partie, ou elle n'a pas de prix d'achat immédiat.", RED_RGB) end
    elseif x.commodity and not S.touched then panel.form.qty:Put(n) end
  end
  if not x.commodity and S.view ~= "mine" then
    local keep
    for _, o in ipairs(all) do if S.offer and o.id == S.offer.id then keep = o end end
    -- L'offre à confirmer est partie : la suivante, plus chère peut-être, ne s'achète pas avec le même clic
    if not keep and S.offer and S.phase == "confirm" then S.phase = false; say("Les offres viennent de changer : regarde les nouveaux prix.", RED_RGB) end
    S.offer = keep or firstOffer()
  end
  runCheck()
end

---------------------------------------------------------------------------
-- Actions : chacune part d'un clic sur le grand bouton, et d'un seul
---------------------------------------------------------------------------
local function wait() S.phase, S.waitT = "wait", GetTime() end
-- Prix de vente prêt : offres lues, ou prix choisi par toi (le jeu ne répond pas : au bout de 4 s, à toi de juger)
local function sellReady() return S.loaded or S.touched or S.late end
-- Prix en rouge (moins que le marchand, ou bien moins que d'habitude) : une question avant de mettre en vente
-- (12/12/2026, la protection qu'Auctionator offrait)
local sellGuard -- (plus bas, avec les conseils de prix)
local function doSell(forced)
  local x = S.sel
  if not x then return end
  if ns.Restricted() then S.phase = false; say("Attends la fin du combat.", RED_RGB) return end
  local warn = forced ~= true and S.phase ~= "confirm" and sellGuard and sellGuard(x, price())
  if warn then
    ns.Ask({ text = warn .. "\n\n" .. ns.Tr("Le mettre en vente quand même ?"), accept = "Mettre en vente",
      onAccept = function() if S.sel == x then doSell(true) end end })
    return
  end
  local ok = ns:AHPost(x, qty(), ns.db.ahDuration or 3, price(), S.phase == "confirm")
  if ok == "confirm" then S.phase = "confirm"
  elseif ok then wait()
  else S.phase = false; say("Cet objet n'est plus dans tes sacs.", RED_RGB) end
end
local function bid(o)
  if ns.Restricted() then return end -- (achat fermé par le jeu pendant un combat : voir ns.Restricted)
  ns.AHNoteBid(o.id, o.p, o.key or S.sel.key, o.link, o.owner)
  C_AuctionHouse.PlaceBid(o.id, o.p)
end
local function doBuy()
  local x = S.sel
  if not x then return end
  if ns.Restricted() then S.phase = false; say("Attends la fin du combat.", RED_RGB) return end
  if x.commodity then
    if S.phase == "confirm" and S.quote then
      wait(); C_AuctionHouse.ConfirmCommoditiesPurchase(x.id, S.quote.n)
      return
    end
    local cost, got = costOf(qty())
    if got == 0 then return end
    S.quote = { n = got, expected = cost }
    S.phase, S.waitT = "quote", GetTime()
    C_AuctionHouse.StartCommoditiesPurchase(x.id, got, math.ceil(cost / got))
  elseif S.offer then
    if S.phase == "confirm" then wait(); bid(S.offer) else S.phase = "confirm" end
  end
end
-- « Tout acheter » : ce qui est moins cher que chez le marchand, à la suite, jamais au-dessus (le gain est sûr). Le jeu
-- demande un vrai clic pour chaque achat (PlaceBid, StartCommoditiesPurchase) : le même bouton se reclique, et l'addon
-- prépare la suite entre deux clics.
-- S.run : skip (affaires passées), bad (enchères achetées ou refusées), got / spent / gain (le compte), poor (or manquant)
local function nextDeal()
  for _, d in ipairs((ns:AHDeals())) do if d.kind == "vendor" and not S.run.skip[d] then return d end end
end
local function runNext()
  local r, x = S.run, S.sel
  if x and x.deal then r.skip[x.deal] = true end
  local d = nextDeal()
  if d then S.off.deals = 0; pick(dealItem(d), true) return end
  S.run = nil
  pick(nil)
  if r.got > 0 then
    say("Terminé : " .. plural(r.got, "objet acheté", "objets achetés") .. " pour " .. MT(r.spent) .. ", +" .. MT(r.gain) .. " en revendant tout au marchand."
      .. (r.poor and " Pas assez d'or pour le reste." or ""), GREEN_RGB)
  else say(r.poor and "Pas assez d'or." or "Trop tard : ces offres sont parties.", RED_RGB) end
end
-- Offres lues : ce que le prochain clic achètera ; plus rien à prendre ici : l'affaire suivante
runCheck = function()
  local r, x = S.run, S.sel
  if not (r and x and x.deal and S.loaded) or S.phase then return end
  local gold, n, cost, any = GetMoney and GetMoney() or 0, 0, 0, false
  for _, o in ipairs(offers()) do
    local free = o.n - (o.mine or 0)
    if o.p >= x.deal.v then break end
    if free > 0 then
      any = true
      if x.commodity then
        local k = math.min(free, math.floor((gold - cost) / o.p))
        n, cost = n + k, cost + k * o.p
        if k < free then r.poor = true break end
      elseif not r.bad[o.id] then
        if o.p <= gold then S.offer = o return end
        r.poor = true
        break
      end
    end
  end
  if n > 0 and not r.bad[x.deal] then panel.form.qty:Put(n); S.touched = true return end
  if not any then ns:AHDropDeal(x.deal) end
  runNext()
end
local function runClick()
  if S.phase == "wait" or S.phase == "quote" then return end
  if ns.Restricted() then say("Attends la fin du combat.", RED_RGB); refresh() return end
  if not S.run then
    dropQuote(); say(nil)
    S.run = { skip = {}, bad = {}, got = 0, spent = 0, gain = 0 }
    if S.sel and S.sel.deal and S.sel.deal.kind == "vendor" then runCheck() else S.sel = nil; runNext() end
  end
  local x = S.sel
  if S.run and x and x.deal and S.loaded then
    if not x.commodity then
      if S.offer and S.offer.p < x.deal.v then wait(); bid(S.offer) end
    elseif S.phase == "confirm" and S.quote and (S.quote.total or S.quote.expected) >= x.deal.v * S.quote.n then dropQuote(); runNext() -- (le prix a monté)
    else doBuy() end
  end
  refresh()
end
-- Un achat de la suite est passé, ou a été refusé
local function runBought()
  local r, x, n, cost = S.run, S.sel, 1, S.offer and S.offer.p or 0
  if x.commodity then
    n, cost = S.quote.n, S.quote.total or S.quote.expected
    if S.units and n >= S.units.n then ns:AHDropDeal(x.deal) end
  else
    r.bad[S.offer.id] = true
    for i, o in ipairs(S.offers) do if o.id == S.offer.id then table.remove(S.offers, i) break end end
    local k, c, g = ns:AHDealUnits(x.deal, S.offers)
    S.units = { n = k, cost = c, gain = g }
  end
  r.got, r.spent, r.gain = r.got + n, r.spent + cost, r.gain + n * x.deal.v - cost
  S.quote, S.phase, S.offer = nil, false, nil
  if x.commodity then runNext() else runCheck() end
  if S.run then say(plural(r.got, "objet acheté", "objets achetés") .. ", +" .. MT(r.gain) .. " en revendant au marchand. Clique encore pour continuer.", GREEN_RGB) end
  refresh()
end
local function runFailed()
  if not (S.run and S.sel and S.sel.deal) then return end
  S.run.bad[S.sel.commodity and S.sel.deal or S.offer and S.offer.id or 0] = true
  runCheck()
end
local function runLabel()
  if S.phase == "wait" then return "Achat en cours…" elseif S.phase == "quote" then return "Prix demandé…" end
  if not S.run then return "Tout acheter (" .. S.sure .. ")", true end
  if not S.loaded then return "Préparation…" end
  if S.phase == "confirm" and S.quote then return "Confirmer : " .. M(S.quote.total or S.quote.expected), true end
  return "Acheter le suivant (" .. S.sure .. ")", true
end
-- Enchère battue suivante (sans offre en cours : l'annuler ne coûte que le dépôt)
local function nextBeaten()
  for _, a in ipairs(S.beaten or {}) do if not a.bidder and not a.gone then return a end end
end
local function doCancel(a)
  if not a or S.phase == "wait" then return end
  local cost = ns:AHCancelCost(a)
  if (cost > 0 or a.bidder) and S.phase ~= "confirm" then
    S.phase = "confirm"
    say("Quelqu'un a déjà fait une offre" .. (cost > 0 and (" : l'annuler te coûte " .. MT(cost)) or "") .. ". Clique encore pour annuler.", RED_RGB)
    return
  end
  if ns.Restricted() then S.phase = false; say("Attends la fin du combat.", RED_RGB)
  elseif ns:AHCancel(a) then a.gone = true; S.cancelling = a; wait()
  else S.phase = false; say("Le jeu refuse d'annuler cette enchère.", RED_RGB) end
end

---------------------------------------------------------------------------
-- Affichage : colonne de gauche
---------------------------------------------------------------------------
-- Ce que règle le bouton « Filtres » : la recherche ("all"), la ligne ouverte d'une liste ("line"), ou le prix maximum de
-- l'objet choisi dans une liste ("item") ; rien d'autre à filtrer : pas de bouton
local function filterTarget()
  if S.view ~= "buy" then return nil end
  if not S.list then return "all", S end
  if S.line then return "line", S.line end
  local e = myEntry()
  if e then return "item", e end
end
local TITLES = { sell = "Dans tes sacs", buy = "", deals = "Trouvées pour toi", mine = "Tes enchères", got = "Tes achats" }
local function drawList()
  local L, s = panel.left, skin()
  S.foot = nil
  local rows, empty = ROWS_OF[S.view]()
  local off = math.max(0, math.min(S.off[S.view] or 0, #rows - ROWS))
  S.rows, S.off[S.view] = rows, off
  for i = 1, ROWS do
    local b, e = L.rows[i], rows[i + off]
    b.e = e or false
    b:SetShown(e and true or false)
    if e then
      local item = not e.head
      b.head:SetText(e.head or ""); b.head:SetTextColor(rgb(tones().label))
      b.icon:SetShown(item); b.icon:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      b.right:SetText(item and e.right or ""); b.right:SetTextColor(rgb(e.color or s.text))
      b.right2:SetText(item and e.right2 or ""); b.right2:SetTextColor(rgb(s.muted))
      if item and (e.x or e.own) then plain(b.name, e.name) else b.name:SetText(item and e.name or "") end
      b.name:SetTextColor(rgb(s.text))
      b.sub:SetText(item and e.sub or ""); b.sub:SetTextColor(rgb(s.muted))
      b:Look()
    end
  end
  L.empty:SetText(#rows == 0 and empty or ""); L.empty:SetTextColor(rgb(s.muted))
  L.foot:SetText(S.foot or ""); L.foot:SetTextColor(rgb(s.muted))
  -- Ascenseur
  if #rows > ROWS then
    local full = ROWS * ROW - 3
    local h = math.max(24, full * ROWS / #rows)
    L.bar:ClearAllPoints(); L.bar:SetPoint("TOPRIGHT", -4, -(LIST_Y + (full - h) * off / (#rows - ROWS)))
    L.bar:SetHeight(h); L.bar:SetVertexColor(rgb(s.border)); L.bar:Show()
  else L.bar:Hide() end
  -- Ligne du haut de la colonne
  local buy = S.view == "buy"
  L.title:SetText(TITLES[S.view]); L.title:SetTextColor(rgb(s.text))
  local kind, target = filterTarget()
  L.search:SetShown(buy); L.more:SetShown(buy); L.menu:SetShown(kind ~= nil or S.view == "sell")
  L.menu:ClearAllPoints()
  if buy then L.menu:SetPoint("RIGHT", L.more, "LEFT", -4, 0) else L.menu:SetPoint("TOPRIGHT", -8, -6) end
  if buy then
    L.search.Put(S.list and (S.list.craft and ns.Tr(S.list.name) or S.list.name) or S.q or "")
    local n = kind == "line" and countF(target.f or {}) or kind == "all" and countF(S.f) or 0
    L.menu:SetLabel((kind == "item" and "Prix max" or n > 0 and ("Filtres (" .. n .. ")") or "Filtres") .. " ▾"); L.more:Restyle()
  else L.menu:SetLabel("Trier ▾") end
  L.menu:Restyle()
  local run = S.view == "deals" and (S.run or (S.sure or 0) > 0) and not (ns:IsScanning() or ns:AHFindingDeals())
  L.all:SetShown(run and true or false)
  if run then local t, ok = runLabel(); L.all:SetLabel(t); L.all:SetUsable(ok and true or false) end
  -- Panneau des filtres : fermé dès que ce qu'il règle n'est plus à l'écran
  local B = panel.filters
  if B:IsShown() then if B.kind == kind and B.target == target then B:Look() else B:Hide() end end
end
local function openMenu(b)
  if S.view == "sell" then
    local e = { { header = "Trier" } }
    for _, s in ipairs(SORTS) do e[#e + 1] = { s[1], s[2], on = (ns.db.ahBagSort or "value") == s[1] } end
    e[#e + 1] = { header = "Afficher" }
    e[#e + 1] = { "hidden", "Objets cachés", on = S.showHidden }
    openChoiceMenu(b, e, function(k)
      if k == "hidden" then S.showHidden = not S.showHidden else ns.db.ahBagSort = k end
      refresh()
    end)
    return
  end
  local B = panel.filters
  local kind, target = filterTarget()
  if B:IsShown() or not kind then B:Hide() else B:Open(kind, target) end
end
local function openLists(b)
  local e = { { header = "Tes listes" } }
  local c = craftList()
  if #c.items > 0 then e[#e + 1] = { "craft", c.name, on = S.list and S.list.craft } end
  for i, l in ipairs(lists()) do e[#e + 1] = { i, l.name, on = S.list == l } end
  e[#e + 1] = { "new", "Nouvelle liste…" }
  e[#e + 1] = { "import", "Importer une liste…" }
  if S.list and not S.list.craft then
    e[#e + 1] = { header = S.list.name }
    e[#e + 1] = { "line", "Ajouter une recherche…" }
    e[#e + 1] = { "rename", "Renommer…" }; e[#e + 1] = { "copy", "Copier pour un ami…" }; e[#e + 1] = { "delete", "Supprimer…" }
  end
  if not S.list and S.results and canSearch(S.q, S.f) then
    e[#e + 1] = { column = true }
    e[#e + 1] = { header = "Garder cette recherche dans" }
    for i, l in ipairs(lists()) do e[#e + 1] = { "keep" .. i, l.name } end
    e[#e + 1] = { "keepnew", "Nouvelle liste…" }
  end
  openChoiceMenu(b, e, function(k)
    local l = S.list
    local keep = type(k) == "string" and k:match("^keep(.+)$")
    if keep == "new" then newList(keepSearch)
    elseif keep then keepSearch(lists()[tonumber(keep)])
    elseif k == "craft" then openList(c)
    elseif k == "line" then
      ask("Nom à chercher :", "", function(t)
        if t == "" or S.list ~= l then return end
        local o = { s = t }
        l.items[#l.items + 1] = o
        S.line, S.off.buy = o, 0
        pick(nil); lookAgain(l, o)
      end)
    elseif k == "new" then newList(openList)
    elseif k == "import" then
      ask("Colle ici une liste reçue, ou tes lignes « 3 x Étoffe de lin » :", "", function(t)
        local got = readList(t)
        if not got then
          local found, asked
          got, found, asked = readPlain(t)
          if not got then ns.Notice("Rien à lire dans ce texte : colle une liste reçue, ou des lignes comme « 3 x Étoffe de lin ».") return end
          got.name = ns.FrEn("Liste collée", "Pasted list")
          ns.Notice(string.format(ns.FrEn("Liste collée : %d reconnus", "Pasted list: %d recognised"), found)
            .. (asked > 0 and string.format(ns.FrEn(", %d à chercher par leur nom", ", %d to search by name"), asked) or "") .. ".")
        end
        got.name = freeName(got.name); table.insert(lists(), got); openList(got)
      end, 4000)
    elseif k == "rename" then ask("Nom de la liste :", l.name, function(t) if t ~= "" and t ~= l.name then l.name = freeName(t); refresh() end end)
    elseif k == "copy" then ns:ShowText(l.name, "Ctrl+C pour copier, puis envoie ce texte à ton ami : il l'importe dans « Acheter ».", listText(l))
    elseif k == "delete" then
      ns.Ask({ text = "Supprimer la liste « " .. l.name .. " » ?",
        onAccept = function()
          for i, x in ipairs(lists()) do if x == l then table.remove(lists(), i) break end end
          S.list, S.line = nil, nil; pick(nil)
        end })
    elseif lists()[k] then openList(lists()[k]) end
  end)
end

---------------------------------------------------------------------------
-- Affichage : l'objet choisi
---------------------------------------------------------------------------
local FORM_H = { sell = 206, buy = 138, deals = 138, mine = 112, got = 138 }
local HINT = { sell = "Choisis un objet de tes sacs.", buy = "Cherche un objet, puis choisis-le pour voir ses offres.",
  deals = "Choisis une affaire : ses offres sont relues avant d'acheter.", mine = "Choisis une de tes enchères.", got = "Choisis un objet pour en racheter." }
local function drawChart(x)
  local c = panel.chart
  local days = (x.key.itemSuffix or 0) == 0 and ns:AHDays(x.id) or {}
  local top, today, by = 1, math.floor(time() / 86400), {}
  for _, d in ipairs(days) do top = math.max(top, d[2]); by[d[1]] = d[2] end
  c.days = days
  c:SetShown(#days >= 2)
  for i = 1, 14 do
    local b, v = c.bars[i], by[today - 14 + i]
    b:SetShown(v and true or false)
    if v then
      b:SetHeight(math.max(2, 34 * v / top))
      if i == 14 then b:SetVertexColor(rgb(accent())) else b:SetVertexColor(rgb(skin().muted, 0.55)) end
    end
  end
end
-- Conseil sous le prix : d'abord ce qui te ferait perdre de l'or
local function sellNote(x, p)
  if p <= 0 then return "Indique un prix.", RED_RGB end
  if x.sell and p < x.sell then return "Le marchand en donne " .. M(x.sell) .. " : à ce prix, vends-le plutôt chez lui.", RED_RGB end
  if x.sell and p * keep() <= x.sell then return "Une fois la commission payée, le marchand (" .. M(x.sell) .. ") rapporte autant.", GOLD_RGB end
  local usual, days = ns:AHHistory(x.id)
  if usual and days >= 3 and p < usual * 0.5 then return "Bien en dessous de son prix habituel (" .. M(usual) .. ").", RED_RGB end
  local low = firstOffer()
  if low and p > low.p * 1.3 and not (S.why == "skip" and not S.touched) then return "Plus cher que les offres en cours (" .. M(low.p) .. ") : il risque d'attendre longtemps.", GOLD_RGB end
  if S.touched or not S.loaded then return nil end
  if S.why == "own" then return "Tu es déjà le moins cher : même prix." end
  if S.why == "skip" then return "Une petite offre bradée à " .. M(S.skipped) .. " est laissée de côté : elle partira vite." end
  if S.why == "low" then return "Au prix le plus bas. À prix égal, la dernière mise en vente part en premier : inutile de baisser." end
  return "Personne n'en vend en ce moment : c'est toi qui fixes le prix."
end
sellGuard = function(x, p)
  if not (ns.isNum(p) and p > 0) then return nil end
  local note, color = sellNote(x, p)
  return color == RED_RGB and note and ns.Tr(note) or nil
end
local UNITS = { vendor = "%d sous le prix du marchand (%s) : +%s en les lui revendant.", dis = "%d à bon prix, composants estimés à %s : environ +%s.",
  market = "%d sous le prix habituel (%s) : +%s s'ils se revendent à ce prix." }
-- Textes de la fiche : { total, note, couleur, bouton, cliquable, second bouton }
local FORM = {}
function FORM.sell(F, x, gold)
  local n, p, dur = qty(), price(), ns.db.ahDuration or 3
  F.all:SetLabel("Tout (" .. x.n .. ")")
  for i, b in ipairs(F.dur) do b:SetActive(dur == i) end
  local dep = ns:AHDeposit(x, math.min(n, x.n), dur)
  local note, color = sellNote(x, p)
  if n > x.n then note, color = "Tu n'en as que " .. x.n .. ".", RED_RGB elseif gold < dep then note, color = "Pas assez d'or pour le dépôt.", RED_RGB end
  local label = "Mettre en vente"
  if S.phase == "confirm" then
    label = "Confirmer la vente"
    note, color = tostring(rawget(_G, "CONFIRM_AUCTION_POSTING_TEXT") or "Le jeu demande de confirmer."):gsub("|n", " "), GOLD_RGB
  elseif S.phase == "wait" then label = S.multi and string.format("En cours… %d / %d", S.multi[1], S.multi[2]) or "En cours…"
  elseif not sellReady() then label = "Lecture des offres…" end
  return "Total " .. MT(p * n) .. " · tu recevras |cff40ff40" .. MT(math.floor(p * n * keep())) .. "|r · dépôt " .. MT(dep), note, color,
    label, sellReady() and n <= x.n and p > 0 and gold >= dep, "Passer"
end
function FORM.buy(F, x, gold)
  local total, cost, got, top, note, color
  if x.commodity then
    local n = qty()
    cost, got, top = costOf(n)
    F.all:SetLabel(S.units and S.units.n > 0 and ("Bon prix (" .. S.units.n .. ")") or "+10")
    total = not S.loaded and "Lecture des offres…" or got == 0 and "Aucune offre."
      or ("Total " .. MT(cost) .. (got > 1 and (" · " .. M(cost / got) .. " l'unité") or "") .. (got < n and (" · seulement " .. got .. " en vente") or ""))
  else
    local o = S.offer
    cost, got = o and o.p or 0, o and 1 or 0
    top = cost
    total = not S.loaded and "Lecture des offres…" or not o and "Aucune offre." or ("Offre choisie : " .. MT(o.p) .. (o.owner and (" · " .. o.owner) or ""))
  end
  if S.units and S.units.n > 0 then note, color = UNITS[x.deal.kind]:format(S.units.n, M(x.deal.v), M(S.units.gain)), GREEN_RGB end
  local usual, days = ns:AHHistory(x.id)
  if got > 0 and usual and days >= 3 and (x.key.itemSuffix or 0) == 0 and cost / got > usual * 2 then
    note, color = "Bien plus cher que d'habitude (" .. M(usual) .. ").", RED_RGB
  end
  local cap = priceCap()
  if cap and got > 0 and cost / got > cap then note, color = "Au-dessus de ton prix maximum (" .. M(cap) .. ").", RED_RGB
  elseif cap and got > 0 and top > cap then -- (la moyenne passe, pas les derniers exemplaires)
    note, color = ns.FrEn("Les derniers dépassent ton prix maximum (", "The last ones are above your maximum price (") .. M(cap) .. ").", RED_RGB
  end
  if got > 0 and gold < cost then note, color = "Pas assez d'or.", RED_RGB end
  local label, usable = "Acheter", got > 0 and gold >= cost
  if S.phase == "quote" then label = "Prix demandé…"
  elseif S.phase == "wait" then label = "Achat en cours…"
  elseif S.phase == "confirm" then
    local q = x.commodity and S.quote
    local t = q and q.total or cost
    label, usable = "Confirmer : " .. MT(t), gold >= t
    if q and t > q.expected * 1.02 then note, color = "Attention, le prix a monté : " .. MT(t) .. " au lieu de " .. MT(q.expected) .. ".", RED_RGB
    elseif color ~= RED_RGB then note, color = "Clique encore pour acheter.", GOLD_RGB end
  end
  return total, note, color, label, usable, myEntry() and "Retirer de la liste" or "Ajouter à une liste ▾"
end
-- Fabrication : le compte détaillé, et les composants dans la liste de courses
function FORM.craft(F, x)
  local d, n = x.craft, qty()
  F.all:SetLabel("+10")
  local cut = d.via and 0 or d.v * ns.AHCutRate()
  local warn = d.unsure and "Une seule offre, jamais vue avant : ce prix n'est pas sûr." or d.old and "Un des prix du calcul a plus de deux jours : relis les prix avant d'acheter."
    or d.thin and "Marge fragile : une petite baisse du prix de vente efface le bénéfice." or nil
  return "Vendu " .. M(d.v * n) .. " · composants " .. M(d.p * n) .. " · bénéfice |cff40ff40+" .. M(d.g * n) .. "|r" .. (d.pct and (" (+" .. d.pct .. " %)") or ""),
    warn or d.via and "Le marchand paie ce prix : le gain est sûr." or ("Commission (" .. M(cut * n) .. ") et dépôt (" .. M(d.dep * n) .. ") retirés. Le dépôt t'est rendu si l'objet se vend."),
    (d.unsure or d.old or d.thin) and GOLD_RGB or GREEN_RGB, "Acheter les composants", ns.RecipeSpellOfItem(x.id) ~= nil
end
FORM.got = FORM.buy
function FORM.deals(F, x, gold) return FORM[x.craft and "craft" or "buy"](F, x, gold) end
function FORM.mine(_, x)
  local a, note, color = x.auction, nil, nil
  local left = not a.sold and leftText(a.left) or ""
  if a.sold then note, color = "Vendu" .. (a.bidder and (" à " .. a.bidder) or "") .. " : l'or arrive dans ta boîte aux lettres.", GREEN_RGB
  elseif a.low then note, color = "Moins cher ailleurs : " .. M(a.low) .. ". Annule, puis remets en vente (le dépôt est perdu).", RED_RGB
  elseif S.mineFound then note, color = "C'est l'offre la moins chère.", GREEN_RGB end
  local n = 0
  for _, b in ipairs(S.beaten or {}) do if not b.bidder and not b.gone then n = n + 1 end end
  return "×" .. a.n .. " · " .. MT(a.p) .. (a.n > 1 and " l'unité" or "") .. (left ~= "" and (" · " .. left) or ""), note, color,
    S.phase == "wait" and "Annulation…" or S.phase == "confirm" and "Confirmer l'annulation" or "Annuler cette enchère", not a.sold and not a.gone,
    n > 0 and ("Annuler la suivante (" .. n .. ")") or nil
end
local function drawForm(x)
  local F, v, s = panel.form, S.view, skin()
  local sell, many = v == "sell", v == "sell" or (v ~= "mine" and (x.commodity == true or x.craft ~= nil))
  F:SetHeight(FORM_H[v]); F.box:SetColors(tones().well, s.border)
  F.qtyL:SetShown(many); F.qty:SetShown(many); F.all:SetShown(many)
  for _, w in ipairs({ F.priceL, F.gold, F.silver, F.copper, F.goldI, F.silverI, F.copperI, F.durL, F.dur[1], F.dur[2], F.dur[3] }) do w:SetShown(sell) end
  for _, l in ipairs({ F.qtyL, F.priceL, F.durL }) do l:SetTextColor(rgb(s.muted)) end
  for _, e in ipairs({ F.qty, F.gold, F.silver, F.copper }) do e:Look() end
  local y = sell and 108 or many and 42 or 12
  F.total:ClearAllPoints(); F.total:SetPoint("TOPLEFT", 12, -y); F.total:SetTextColor(rgb(s.text))
  F.note:ClearAllPoints(); F.note:SetPoint("TOPLEFT", 12, -(y + 19))
  local total, note, color, label, usable, second = FORM[v](F, x, GetMoney and GetMoney() or 0)
  if S.msg then note, color = S.msg[1], S.msg[2] end
  F.total:SetText(total or ""); F.note:SetText(note or ""); F.note:SetTextColor(rgb(color or s.muted))
  F.main:SetLabel(label); F.main:SetUsable(usable and S.phase ~= "wait" and S.phase ~= "quote")
  F.second:SetShown(second and true or false)
  if second then F.second:SetLabel(second); F.second:SetUsable(S.phase ~= "wait") end
  F.all:Restyle()
end
-- Graphique des prix (option « ahChart », 13/12/2026), à la place des offres : le prix le plus bas de chaque jour sur
-- 30 jours, puis aujourd'hui heure par heure ; le prix habituel en pointillé ; date et prix de chaque point au survol
local BIG_DAYS, BIG_LM, BIG_RM, BIG_TM, BIG_BM, BIG_DOT = 30, 64, 10, 10, 20, 6
local function bigPiece(list, i, make)
  local o = list[i]
  if not o then o = make(); list[i] = o end
  o:Show()
  return o
end
local function drawBig(c, x, h)
  c:SetHeight(h); c:Show()
  c.box:SetColors(tones().row, nil)
  local w = c:GetWidth()
  if not (w and w > 100) then w = RW - 24 end
  local today = math.floor(time() / 86400)
  local past, hours = {}, ns:AHHours(x.id)
  for _, d in ipairs(ns:AHDays(x.id)) do if d[1] < today and today - d[1] <= BIG_DAYS then past[#past + 1] = d end end
  local usual, days = ns:AHHistory(x.id)
  if not (usual and days >= 3) then usual = nil end
  for _, l in ipairs({ c.lines, c.dots, c.hits, c.dash }) do for _, o in ipairs(l) do o:Hide() end end
  local empty = #past + #hours == 0
  c.empty:SetShown(empty)
  for _, f in ipairs({ c.hi, c.lo, c.first, c.yday, c.today, c.sep, c.usual }) do f:SetShown(not empty) end
  if empty then return end
  -- Échelle : du prix le plus bas au plus haut (prix habituel compris), avec un peu de marge
  local lo, hi = math.huge, 0
  local function seen(p) lo, hi = math.min(lo, p), math.max(hi, p) end
  for _, d in ipairs(past) do seen(d[2]) end
  for _, d in ipairs(hours) do seen(d[2]) end
  if usual then seen(usual) end
  if hi - lo < 1 then lo, hi = lo * 0.8, hi * 1.2 + 1 else lo, hi = math.max(0, lo - (hi - lo) * 0.12), hi + (hi - lo) * 0.12 end
  local plotW, plotH = w - BIG_LM - BIG_RM, h - BIG_TM - BIG_BM
  local pastW = math.floor(plotW * 0.76)
  local dayX0, dayW = BIG_LM + pastW + 14, plotW - pastW - 14
  local function Y(p) return BIG_BM + (p - lo) / (hi - lo) * plotH end
  local function DX(d) return BIG_LM + (d - (today - BIG_DAYS)) / (BIG_DAYS - 1) * pastW end
  local function HX(hh) return dayX0 + (hh + 0.5) / 24 * dayW end
  -- Repères
  c.hi:ClearAllPoints(); c.hi:SetPoint("RIGHT", c, "BOTTOMLEFT", BIG_LM - 8, BIG_BM + plotH); c.hi:SetText(M(hi))
  c.lo:ClearAllPoints(); c.lo:SetPoint("RIGHT", c, "BOTTOMLEFT", BIG_LM - 8, BIG_BM); c.lo:SetText(M(lo))
  c.first:ClearAllPoints(); c.first:SetPoint("TOPLEFT", c, "BOTTOMLEFT", BIG_LM - 2, BIG_BM - 3)
  c.first:SetText(ns.Date("%d/%m", (today - BIG_DAYS) * 86400 + 43200))
  c.yday:ClearAllPoints(); c.yday:SetPoint("TOPRIGHT", c, "BOTTOMLEFT", BIG_LM + pastW + 2, BIG_BM - 3); c.yday:SetText("hier")
  c.today:ClearAllPoints(); c.today:SetPoint("TOP", c, "BOTTOMLEFT", dayX0 + dayW / 2, BIG_BM - 3); c.today:SetText("Aujourd'hui")
  c.sep:ClearAllPoints(); c.sep:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", dayX0 - 7, BIG_BM); c.sep:SetSize(1, plotH)
  c.sep:SetVertexColor(rgb(skin().muted, 0.35))
  for _, f in ipairs({ c.hi, c.lo, c.first, c.yday, c.today }) do f:SetTextColor(rgb(skin().muted)) end
  -- Prix habituel, en pointillé
  c.usual:SetShown(usual ~= nil)
  if usual then
    local y, k = Y(usual), 0
    for px = BIG_LM, BIG_LM + plotW - 4, 9 do
      k = k + 1
      local t = bigPiece(c.dash, k, function() local t = c:CreateTexture(nil, "BORDER"); t:SetTexture(WHITE); t:SetSize(5, 1) return t end)
      t:ClearAllPoints(); t:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", px, y); t:SetVertexColor(rgb(GOLD_RGB, 0.55))
    end
    c.usual:ClearAllPoints(); c.usual:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", BIG_LM + 2, y + 3)
    c.usual:SetText("d'habitude " .. M(usual)); c.usual:SetTextColor(rgb(GOLD_RGB))
  end
  -- Points, reliés dans chaque partie (les jours, puis aujourd'hui)
  local nl, nd = 0, 0
  local function series(list, X, step, tip)
    local prev
    for _, d in ipairs(list) do
      local px, py = X(d[1]), Y(d[2])
      if prev and c.CreateLine then
        nl = nl + 1
        local l = bigPiece(c.lines, nl, function() local l = c:CreateLine(nil, "ARTWORK"); l:SetThickness(2) return l end)
        l:SetColorTexture(rgb(accent(), 0.9))
        l:SetStartPoint("BOTTOMLEFT", c, prev[1], prev[2]); l:SetEndPoint("BOTTOMLEFT", c, px, py)
      end
      prev = { px, py }
      nd = nd + 1
      local dot = bigPiece(c.dots, nd, function() local t = c:CreateTexture(nil, "OVERLAY"); t:SetTexture(WHITE) return t end)
      dot:ClearAllPoints(); dot:SetPoint("CENTER", c, "BOTTOMLEFT", px, py); dot:SetSize(BIG_DOT, BIG_DOT); dot:SetVertexColor(rgb(accent()))
      local hit = bigPiece(c.hits, nd, function()
        local b = CreateFrame("Button", nil, c)
        b:SetScript("OnEnter", function(self)
          self.dot:SetSize(BIG_DOT + 4, BIG_DOT + 4)
          GameTooltip:SetOwner(self, "ANCHOR_TOP"); ns.TrAdd(GameTooltip, self.tip, 1, 0.82, 0)
          GameTooltip:AddLine(MT(self.p), 1, 1, 1); GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self) self.dot:SetSize(BIG_DOT, BIG_DOT); GameTooltip:Hide() end)
        return b
      end)
      hit.dot, hit.p, hit.tip = dot, d[2], tip(d[1])
      hit:ClearAllPoints(); hit:SetPoint("BOTTOM", c, "BOTTOMLEFT", px, BIG_BM); hit:SetSize(math.max(6, step), plotH)
    end
  end
  series(past, DX, pastW / (BIG_DAYS - 1), function(d) return ns.Date("%d/%m", d * 86400 + 43200) end)
  series(hours, HX, dayW / 24, function(hh) return "Aujourd'hui, " .. date("%H:%M", today * 86400 + hh * 3600) end)
end
local function drawOffers(x)
  local R, list, v = panel.offers, offers(), S.view
  local y = 66 + FORM_H[v] + 12
  R:ClearAllPoints(); R:SetPoint("TOPLEFT", 12, -y); R:SetPoint("TOPRIGHT", -12, -y)
  -- Graphique des prix à la place des offres (objet sans variante : les variantes n'ont pas d'historique)
  local chartOn = ns.Confort and ns:Confort("ahChart") == true and (x.key.itemSuffix or 0) == 0
  R.switch:SetShown(chartOn)
  -- (titre raccourci à côté du bouton : il ne passe pas dessous)
  R.title:SetWidth(chartOn and RW - 24 - 140 or RW - 24); R.title:SetWordWrap(false)
  if chartOn then R.switch:SetLabel(S.hist and "Offres en cours" or "Prix sur 30 jours") end
  if chartOn and S.hist then
    R.title:SetText("Prix le plus bas, jour par jour"); R.title:SetTextColor(rgb(tones().label))
    for i = 1, OFF_N do R.rows[i]:Hide() end
    drawBig(R.chart, x, math.max(90, BH - y - 30))
    return
  end
  R.chart:Hide()
  local n = math.min(OFF_N, math.floor((BH - y - 26) / OFF_H))
  R.title:SetText(not S.loaded and "Lecture des offres…" or #list == 0 and "Personne n'en vend en ce moment."
    or v == "sell" and "En vente en ce moment · clique pour prendre ce prix" or "En vente en ce moment")
  R.title:SetTextColor(rgb(tones().label))
  local off = math.max(0, math.min(S.offOff or 0, #list - n))
  S.offOff = off
  -- En surbrillance : ce que tu achèterais
  local want = (v == "buy" or v == "deals" or v == "got") and x.commodity and not x.craft and qty() or 0
  for i = 1, off do want = want - (list[i].n - (list[i].mine or 0)) end
  for i = 1, OFF_N do
    local b, o = R.rows[i], i <= n and list[i + off] or nil
    b.o = o or false
    b:SetShown(o and true or false)
    if o then
      b.price:SetText(MT(o.p)); b.price:SetTextColor(rgb(v ~= "sell" and x.sellP and o.p < x.sellP and GREEN_RGB or skin().text))
      b.qty:SetText("×" .. o.n); b.qty:SetTextColor(rgb(skin().muted))
      if o.own then b.who:SetText("|cffffd100toi|r") else plain(b.who, o.owner and (o.owner .. ((o.more or 0) > 0 and (" +" .. o.more) or "")) or "") end
      b.who:SetTextColor(rgb(skin().muted))
      b.on = (want > 0 and not o.own) or (S.offer ~= nil and not x.craft and S.offer.id == o.id) or (x.auction ~= nil and x.auction.id == o.id)
      want = want - (o.n - (o.mine or 0))
      b:Look()
    end
  end
end
local function drawRight()
  local x = S.sel
  local has = x and true or false
  panel.hint:SetText(has and "" or S.msg and S.msg[1] or HINT[S.view]); panel.hint:SetTextColor(rgb(not has and S.msg and S.msg[2] or skin().muted))
  for _, w in ipairs({ panel.icon, panel.iconHit, panel.name, panel.info, panel.form, panel.offers }) do w:SetShown(has) end
  if not has then panel.chart:Hide() return end
  local commodity = x.commodity
  describe(x)
  if S.view == "sell" then x.commodity = commodity end
  x.sellP = ns:VendorSellPrice(x.link or x.id) or ns:VendorSellPrice(x.id)
  panel.icon:SetTexture(x.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  plain(panel.name, colored(x))
  -- (le prix habituel d'abord : la fin de la ligne passe sous le petit graphique, 02/01/2027, « d'habit… »)
  local bits = {}
  local usual, days = ns:AHHistory(x.id)
  local p, t = ns:AHPriceInfo(x.id, x.link, x.key.itemSuffix)
  if usual and days >= 3 and (x.key.itemSuffix or 0) == 0 then bits[1] = "D'habitude " .. M(usual)
  elseif p then bits[1] = "HV " .. M(p) .. (ns.AHAge(t) and (" (" .. ns.AHAge(t) .. ")") or "") end
  if x.sellP then bits[#bits + 1] = "Marchand " .. M(x.sellP) elseif #bits == 0 then bits[1] = "Pas de prix chez le marchand" end
  -- Nombre en vente à la dernière lecture connue (la tienne ou celle d'un autre joueur), avec son jour
  if (x.key.itemSuffix or 0) == 0 and ns.AHCountInfo then
    local cn, ct = ns:AHCountInfo(x.id)
    if cn then bits[#bits + 1] = ns.FrEn(cn .. " en vente à la dernière lecture", cn .. " for sale at the last reading") .. (ns.AHAge(ct) and (" (" .. ns.AHAge(ct) .. ")") or "") end
  end
  panel.info:SetText(table.concat(bits, " · ")); panel.info:SetTextColor(rgb(skin().muted))
  drawChart(x); drawForm(x); drawOffers(x)
end
-- Ce que l'addon sait des prix
local priced = { at = -99 } -- nombre d'objets dont on a le prix, compté toutes les cinq secondes au plus
local function pricedCount(d)
  local now = GetTime()
  if priced.of ~= d.prices or priced.t ~= d.t or now < priced.at or now - priced.at > 5 then
    local n = 0
    for _ in pairs(ns._AHCol(d.prices)) do n = n + 1 end
    priced.of, priced.t, priced.at, priced.n = d.prices, d.t, now, n
  end
  return priced.n
end
local function statusText()
  if ns:IsScanning() then return ns.ahStatus or "Lecture en cours…" end
  if ns:AHFindingDeals() then return "Recherche des bonnes affaires…" end
  local d = ns:AHData()
  local n = pricedCount(d)
  local txt = (d.t or 0) > 0 and ("Prix lus " .. when(d.t) .. " · " .. (BreakUpLargeNumbers and BreakUpLargeNumbers(n) or n) .. " objets")
    or "Lis les prix une première fois : compte une à deux minutes."
  local count, at, who = 0, 0, nil
  if ns.AHGuildInfo then count, at, who = ns:AHGuildInfo() end
  if count > 0 and at > (d.t or 0) then txt = txt .. " · guilde : prix de " .. ns.ShortName(who or "?") .. " " .. when(at) end
  return txt
end
refresh = function()
  if not (panel and panel:IsShown()) then return end
  local s = skin()
  panel.bg:SetColors(tones().deep, s.border); panel.left.box:SetColors(tones().well, s.border); panel.right.box:SetColors(tones().card, s.border)
  panel.title:SetTextColor(rgb(s.text))
  drawList(); drawRight()
  local deals = ns:AHDeals()
  for i, v in ipairs(VIEWS) do
    panel.tabs[i]:SetLabel(v[1] == "deals" and #deals > 0 and not ns:IsScanning() and (v[2] .. " (" .. #deals .. ")") or v[2])
    panel.tabs[i]:SetActive(S.view == v[1])
  end
  panel.status:SetText(statusText()); panel.status:SetTextColor(rgb(s.muted))
  panel.money:SetText(GetMoney and MT(GetMoney()) or "")
  local busy = ns:IsScanning() or ns:AHFindingDeals()
  panel.scan:SetLabel(busy and "Lecture…" or "Lire les prix"); panel.scan:SetUsable(not busy)
  panel.close:Restyle()
end
ns._AHPanelState = S -- (tests)

---------------------------------------------------------------------------
-- Changement de vue, réponses du jeu
---------------------------------------------------------------------------
lookSell = function()
  -- Prix du moment pour tout le sac : une ou deux demandes (50 objets chacune), au plus toutes les 5 minutes
  if S.sellT and GetTime() - S.sellT < 300 then return end
  local keys, hid = {}, hidden()
  for _, x in ipairs(ns:AHSellable()) do if not hid[x.id] then keys[#keys + 1] = x.key end end
  if #keys == 0 then return end
  S.sellT = GetTime()
  ns:AHLookKeys(keys, function() refresh() end)
end
local function setView(v)
  dropQuote()
  S.view = v
  ns.db.ahView = v
  if v == "mine" then S.owned, S.mineFound, S.mineT = nil, nil, nil; ns:AHAskOwned()
  elseif v == "sell" and not ns:IsScanning() then lookSell() end
  pick(nil)
end
ns._AHSetView = setView -- (tests)
local soon = false
local function refreshSoon()
  if soon then return end
  soon = true
  C_Timer.After(0.1, function() soon = false; refresh() end)
end
function ns._AHSeen(kind, arg)
  if not (panel and panel:IsShown()) then return end
  if kind == "offers" then oneSeen(arg); onOffers(arg) end
  refreshSoon()
end
-- Après une vente : ce qu'il reste du même objet, sinon le suivant de la liste
local function sold()
  local old, at = S.sel, 1
  for i, x in ipairs(S.bag or {}) do if old and x.kt == old.kt then at = i end end
  S.phase, S.multi = false, nil
  sellRows()
  local again
  for _, x in ipairs(S.bag) do if old and x.kt == old.kt then again = x end end
  pick(again or S.bag[math.min(at, #S.bag)])
end
-- Achat refusé. Pendant « Tout acheter », l'affaire suivante est déjà choisie et ses offres demandées : la raison reste
-- affichée (sauf si le bilan vient de s'écrire), et rien n'est demandé deux fois.
local function refused(t)
  local x, run = S.sel, S.run
  runFailed()
  if t and (not run or S.run) then say(t, RED_RGB) end
  if S.sel == x then askOffers() end
  refresh()
end
local function failed(t) S.quote, S.phase = nil, false; refused(t) end
local function bought()
  if S.run and S.sel and S.sel.deal then return runBought() end
  S.quote, S.phase, S.loaded, S.touched = nil, false, false, false
  say("Acheté ! L'objet t'attend dans ta boîte aux lettres.", GREEN_RGB)
  askOffers(); refresh()
end
local EVENTS = {}
function EVENTS.AUCTION_HOUSE_AUCTION_CREATED()
  if S.phase ~= "wait" or S.view ~= "sell" then return end
  if S.multi and S.multi[1] < S.multi[2] then return end
  S.created = true -- (la suite quand les sacs sont à jour)
  C_Timer.After(0.6, function() if S.created then S.created = false; sold() end end)
end
function EVENTS.BAG_UPDATE_DELAYED()
  if S.created then S.created = false; sold() elseif S.view == "sell" then refreshSoon() end
end
function EVENTS.AUCTION_MULTISELL_START(total) S.multi = { 0, ns.isNum(total) and total or 1 }; refreshSoon() end
function EVENTS.AUCTION_MULTISELL_UPDATE(n, total)
  S.multi = { ns.isNum(n) and n or 0, ns.isNum(total) and total or 1 }
  S.waitT = GetTime()
  refreshSoon()
end
function EVENTS.AUCTION_MULTISELL_FAILURE() S.phase, S.multi = false, nil; say("La mise en vente s'est arrêtée en route.", RED_RGB); refreshSoon() end
function EVENTS.AUCTION_HOUSE_POST_WARNING()
  if S.view ~= "sell" or (S.phase ~= "wait" and S.phase ~= "confirm") then return end
  S.phase = "confirm"
  -- (ici, c'est le grand bouton qui confirme ; la question du jeu, faite pour sa propre page de vente, se ferme avec
  -- Échap : jamais fermée par l'addon, voir Core.lua après ns.AskClose)
  refresh()
end
function EVENTS.AUCTION_HOUSE_POST_ERROR()
  if not S.phase then return end
  S.phase = false
  say((tostring(rawget(_G, "AUCTION_POSTING_ERROR_TEXT") or "Le jeu a refusé la mise en vente."):gsub("|n", " ")), RED_RGB); refresh()
end
function EVENTS.AUCTION_HOUSE_SHOW_ERROR() -- (le jeu affiche lui-même la raison au milieu de l'écran)
  if not S.phase then return end
  dropQuote()
  if S.cancelling then S.cancelling.gone = nil; S.cancelling = nil end
  refused()
end
function EVENTS.COMMODITY_PRICE_UPDATED(_, total)
  if S.phase ~= "quote" or not S.quote then return end
  S.quote.total = ns.isNum(total) and total or S.quote.expected
  local ok, left = pcall(C_AuctionHouse.GetQuoteDurationRemaining)
  S.quoteEnd = GetTime() + (ok and ns.isNum(left) and left > 0 and left or 30)
  S.phase = "confirm"
  refresh()
end
function EVENTS.COMMODITY_PRICE_UNAVAILABLE() if S.quote then failed("Les offres viennent de changer : regarde les nouveaux prix.") end end
function EVENTS.COMMODITY_PURCHASE_SUCCEEDED() if S.phase == "wait" and S.quote then bought() end end
function EVENTS.COMMODITY_PURCHASE_FAILED() if S.quote then failed("Achat refusé : quelqu'un a été plus rapide, ou le prix a changé.") end end
function EVENTS.AUCTION_HOUSE_PURCHASE_COMPLETED(id) if S.phase == "wait" and S.offer and S.offer.id == id then bought() end end
function EVENTS.OWNED_AUCTIONS_UPDATED()
  if S.view ~= "mine" then return end
  local id = S.sel and S.sel.auction and S.sel.auction.id
  S.owned = ns:AHOwned()
  mineRows()
  if id then
    S.sel = nil
    for _, a in ipairs(S.owned) do if a.id == id then S.sel = a.x end end
  end
  if not S.mineT or GetTime() - S.mineT > 20 then lookMine() end
  refreshSoon()
end
function EVENTS.AUCTION_CANCELED()
  local a = S.cancelling
  if not a then return end
  S.cancelling, S.phase = nil, false
  for i, o in ipairs(S.owned or {}) do if o == a then table.remove(S.owned, i) break end end
  mineRows()
  local nx = nextBeaten()
  pick(nx and nx.x or nil)
  say("Enchère annulée : l'objet revient par courrier.", GREEN_RGB)
  refresh()
end
function EVENTS.ITEM_KEY_ITEM_INFO_RECEIVED(id)
  if S.sel and S.sel.id == id and S.sel.commodity == nil then askOffers() end
  refreshSoon()
end
function EVENTS.GET_ITEM_INFO_RECEIVED() if S.needInfo then S.needInfo = false; refreshSoon() end end
function EVENTS.PLAYER_MONEY() refreshSoon() end
function EVENTS.AUCTION_HOUSE_CLOSED()
  S.run = nil
  S.phase, S.multi, S.quote, S.sellT, S.mineT, S.cancelling, S.sel, S.offers, S.loaded, S.searching, S.created = false, nil, nil, nil, nil, nil, nil, nil, false, false, false
end

-- Onglet choisi ou non, avec les images du jeu : sans ça, son modèle les montre toutes les deux, l'une sur l'autre (carré
-- sombre au milieu de l'onglet, capture du 11/12/2026). Des images montrées ou cachées, rien d'écrit chez le jeu.
local function light(t, on)
  local f = on and PanelTemplates_SelectTab or not on and PanelTemplates_DeselectTab
  return type(t.LeftActive) == "table" and f and pcall(f, t) or false
end
local function lit(t) return type(t.LeftActive) == "table" and t.LeftActive:IsShown() and true or false end
-- Un seul onglet allumé à la fois : celui qui l'était s'éteint quand notre panneau s'ouvre (et se clique à nouveau), puis
-- se rallume quand il se ferme, sauf si un autre a été choisi entre-temps
local below, unlit = function() return {} end, nil -- below : les autres onglets sous la fenêtre (ns:AttachAHTab)
local replaceTab, tabHolder = function() end, nil    -- replaceTab : notre onglet remis à sa place (ns:AttachAHTab)
-- Notre panneau passe devant tout ce qui est posé sur la fenêtre de l'hôtel des ventes (25/12/2026, captures : chez un
-- joueur dont la fenêtre est redessinée, ses textes et ses listes se lisaient à travers notre panneau et prenaient les
-- clics). Rien n'est caché ni changé chez les autres : on regarde seulement à quelle hauteur ils sont, et on se met
-- au-dessus, dans la même couche. Les infobulles et les questions du jeu, ouvertes après, restent devant.
-- (jamais plus haut que « FULLSCREEN » : nos menus de choix et nos filtres, une couche au-dessus, restent devant)
local RANK = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6 }
local STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN" }
local function raisePanel()
  local parent = panel and panel.GetParent and panel:GetParent()
  if type(parent) ~= "table" then return end
  local best, lvl, seen = RANK.HIGH, 0, 0
  local function look(f, depth)
    local ok, kids = pcall(function() return { f:GetChildren() } end)
    for _, c in ipairs(ok and kids or {}) do
      seen = seen + 1
      if seen > 3000 then return end
      if type(c) == "table" and c ~= panel and c ~= tabHolder and not (c.IsForbidden and c:IsForbidden()) and c:IsShown() then
        local okS, s = pcall(c.GetFrameStrata, c)
        local okL, l = pcall(c.GetFrameLevel, c)
        local r = okS and RANK[s]
        if r and r >= best then
          if r > best then best, lvl = r, 0 end
          if okL and ns.isNum(l) and l > lvl then lvl = l end
        end
        if depth > 1 then look(c, depth - 1) end
      end
    end
  end
  look(parent, 6)
  pcall(panel.SetFrameStrata, panel, STRATA[best])
  local okN, now = pcall(panel.GetFrameLevel, panel)
  local want = math.min(lvl + 10, 9000)
  if not (okN and ns.isNum(now) and now >= want) then pcall(panel.SetFrameLevel, panel, want) end
  return STRATA[best], want
end
ns._AHRaisePanel = raisePanel -- (tests)
local function lightTabs(on)
  if not light(tab, on) then tab:SetAlpha(on and 1 or 0.85) end
  if on then
    for _, o in ipairs(below()) do if lit(o.b) and light(o.b, false) then unlit = o.b end end
    return
  end
  local old = unlit
  unlit = nil
  if not old then return end
  C_Timer.After(0, function()
    if panel:IsShown() then unlit = unlit or old return end
    for _, o in ipairs(below()) do if lit(o.b) then return end end
    light(old, true)
  end)
end

showPanel = function(on)
  if not panel then return end
  panel:SetShown(on)
  if tab then lightTabs(on) end
  -- (devant ce qu'un autre addon a posé sur la fenêtre ; les boutons du bas ont pu changer : notre onglet reprend sa place)
  if on then raisePanel(); C_Timer.After(0.3, function() if panel:IsShown() then raisePanel() end end) end
  C_Timer.After(0.1, replaceTab)
  -- (rappel de la liste de courses : caché tant que le panneau est ouvert, de retour quand il se range)
  if ns._AHShopHint then C_Timer.After(0, ns._AHShopHint) end
  if not on then S.run = nil; dropQuote(); ns._CloseChoiceMenu(); panel.filters:Hide() return end
  -- (cadre du jeu : le portrait du commissaire-priseur à qui tu parles)
  if panel.frame and panel.frame.SetPortraitToUnit and UnitExists and UnitExists("npc") then pcall(panel.frame.SetPortraitToUnit, panel.frame, "npc") end
  setView(ns.db.ahView or "sell")
  -- Police de l'addon pas encore lue par le jeu : textes reposés un peu après
  C_Timer.After(0.3, function() refreshFonts() end)
  C_Timer.After(1.5, function() refreshFonts(true) end)
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------
local function buildForm(p)
  local F = card(p, 12, 66, RW - 24, 200)
  local function label(t, y) local l = text(F, "GameFontHighlight", 12); l:SetPoint("TOPLEFT", 12, -y); l:SetText(t) return l end
  -- Un chiffre changé annule une confirmation en attente
  local function changed() S.touched = true; if S.phase ~= "wait" then dropQuote() end say(nil); refresh() end
  F.qtyL = label("Quantité", 16)
  F.qty = numberField(F, 70, function(n)
    local e = myEntry()
    if e and n >= 1 then e.q = n end
    local was = S.touched
    changed()
    if S.view == "sell" then S.touched = was end -- (la quantité ne fige pas le prix conseillé)
  end)
  F.qty:SetPoint("TOPLEFT", 104, -10)
  F.all = makeButton(F, "Tout", 110, 24, function()
    local x, e = S.sel, myEntry()
    if not x or S.phase == "wait" then return end
    dropQuote()
    F.qty:Put(S.view == "sell" and x.n or S.units and S.units.n > 0 and S.units.n or qty() + 10)
    if e then e.q = qty() end
    refresh()
  end)
  F.all:SetPoint("LEFT", F.qty, "RIGHT", 8, 0)
  F.priceL = label("Prix à l'unité", 48)
  for k, w in pairs(moneyFields(F, 70, changed, function(e, x) e:SetPoint("TOPLEFT", x, -42) end)) do F[k] = w end
  F.qty.nextField, F.gold.nextField, F.silver.nextField, F.copper.nextField = F.gold, F.silver, F.copper, F.qty
  F.durL = label("Durée", 80)
  F.dur = {}
  for i, d in ipairs(DURATIONS) do
    F.dur[i] = makeButton(F, d, 58, 24, function()
      ns.db.ahDuration = i
      if S.phase == "confirm" then S.phase = false end
      refresh()
    end, "seg")
    F.dur[i]:SetPoint("TOPLEFT", 104 + (i - 1) * 62, -74)
  end
  F.total = text(F, "GameFontHighlight", 12, "medium"); F.total:SetWidth(RW - 48); F.total:SetWordWrap(false)
  F.note = text(F, "GameFontHighlightSmall", 11); F.note:SetWidth(RW - 48); F.note:SetHeight(28); F.note:SetJustifyV("TOP")
  F.main = makeButton(F, "Mettre en vente", 200, 28, function(self)
    if self.disabled or S.phase == "wait" or S.phase == "quote" then return end
    -- Double-clic : le second clic ne compte pas, il validerait un achat sans que tu aies pu lire le prix
    if S.lastClick and GetTime() - S.lastClick < 0.5 then return end
    S.lastClick = GetTime()
    if S.phase ~= "confirm" then say(nil) end
    if S.view == "sell" then doSell() elseif S.view == "mine" then doCancel(S.sel and S.sel.auction)
    elseif S.sel and S.sel.craft then
      -- Les composants rejoignent la liste de courses des métiers, ouverte dans « Acheter » (ceux que tu as déjà en moins)
      ns:CraftListAdd(ns.RecipeSpellOfItem(S.sel.id, S.sel.craft.recipe), math.ceil(qty() / math.max(1, S.sel.craft.recipe.m or 1)))
      ns._AHSetView("buy"); openList(craftList())
      if #S.list.items == 0 then say("Tu as déjà tous les composants.", GREEN_RGB) end
    else doBuy() end
    refresh()
  end, "primary")
  F.main:SetPoint("BOTTOMLEFT", 12, 10)
  F.second = makeButton(F, "Passer", 172, 28, function(self)
    local x = S.sel
    if not x then return end
    if S.view == "sell" then
      for i, b in ipairs(S.bag or {}) do if b.kt == x.kt then pick(S.bag[i + 1] or S.bag[1]) return end end
    elseif S.view == "mine" then
      -- Un clic : une enchère annulée, la suivante parmi celles qui sont battues
      local a = nextBeaten()
      if a then
        if S.sel ~= a.x then S.sel, S.offers, S.loaded, S.phase = a.x, nil, false, false end
        doCancel(a)
      end
      refresh()
    elseif myEntry() then removeEntry(S.list, myEntry())
    else
      local e = { { header = "Ajouter à" } }
      for i, l in ipairs(lists()) do e[#e + 1] = { i, l.name } end
      e[#e + 1] = { "new", "Nouvelle liste…" }
      openChoiceMenu(self, e, function(k)
        local function add(l) listAdd(l, x, x.commodity and qty() or 1); say("Ajouté à « " .. l.name .. " ».", GREEN_RGB); refresh() end
        if k == "new" then newList(add) else add(lists()[k]) end
      end)
    end
  end)
  F.second:SetPoint("BOTTOMRIGHT", -12, 10)
  return F
end
local function buildOffers(p)
  local R = CreateFrame("Frame", nil, p)
  R:SetHeight(OFF_N * OFF_H + 24)
  R.title = text(R, "GameFontHighlight", 12, "bold"); R.title:SetPoint("TOPLEFT", 2, 0)
  R.rows = {}
  for i = 1, OFF_N do
    local b = CreateFrame("Button", nil, R)
    b:SetHeight(OFF_H - 2); b:SetPoint("TOPLEFT", 0, -(20 + (i - 1) * OFF_H)); b:SetPoint("TOPRIGHT", 0, -(20 + (i - 1) * OFF_H))
    b.box = box(b, "BACKGROUND", 4)
    b.price = text(b, "GameFontHighlight", 12, "medium"); b.price:SetPoint("LEFT", 8, 0); b.price:SetWidth(150); b.price:SetWordWrap(false)
    b.qty = text(b, "GameFontHighlight", 12); b.qty:SetPoint("LEFT", 166, 0); b.qty:SetWidth(70); b.qty:SetWordWrap(false)
    b.who = text(b, "GameFontHighlightSmall", 11); b.who:SetPoint("RIGHT", -8, 0); b.who:SetWidth(160); b.who:SetJustifyH("RIGHT"); b.who:SetWordWrap(false)
    b.o, b.on, b.hover = false, false, false
    function b:Look() self.box:SetColors((self.on or self.hover) and skin().hover or tones().row, self.on and accent() or nil) end
    b:SetScript("OnEnter", function(self) self.hover = true; self:Look(); if self.o and self.o.link then itemTip(self, { link = self.o.link }) end end)
    b:SetScript("OnLeave", function(self) self.hover = false; self:Look(); GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
      local o, x = self.o, S.sel
      if not (o and x) or S.phase == "wait" or S.view == "mine" then return end
      dropQuote(); say(nil)
      if S.view == "sell" then S.touched = true; putPrice(o.p)
      elseif not x.commodity then if not o.own then S.offer = o end
      else
        -- Tout, jusqu'à cette offre comprise
        local n = 0
        for _, l in ipairs(offers()) do n = n + l.n - (l.mine or 0); if l == o then break end end
        S.touched = true
        panel.form.qty:Put(math.max(1, n))
      end
      refresh()
    end)
    R.rows[i] = b
  end
  R:EnableMouseWheel(true)
  R:SetScript("OnMouseWheel", function(_, d) S.offOff = math.max(0, (S.offOff or 0) - d); refresh() end)
  -- Graphique des prix (option « ahChart ») : un bouton passe des offres au graphique, et revient
  R.switch = makeButton(R, "Prix sur 30 jours", 132, 20, function() S.hist = not S.hist; refresh() end)
  R.switch:SetPoint("TOPRIGHT", 0, 2); R.switch:Hide()
  local c = CreateFrame("Frame", nil, R)
  c:SetPoint("TOPLEFT", 0, -22); c:SetPoint("TOPRIGHT", 0, -22); c:SetHeight(120); c:Hide()
  c.box = box(c, "BACKGROUND", 6)
  c.lines, c.dots, c.hits, c.dash = {}, {}, {}, {}
  for _, k in ipairs({ "hi", "lo", "first", "yday", "today", "usual" }) do c[k] = text(c, "GameFontHighlightSmall", 10) end
  c.empty = text(c, "GameFontHighlight", 12); c.empty:SetPoint("CENTER"); c.empty:SetWidth(RW - 80); c.empty:SetJustifyH("CENTER")
  c.empty:SetText("Pas encore de prix pour cet objet : chaque lecture en ajoute un.")
  c.sep = c:CreateTexture(nil, "BORDER"); c.sep:SetTexture(WHITE)
  R.chart = c
  return R
end
-- Panneau des filtres, posé sur la liste de gauche : une demande au jeu quand tu valides, pas à chaque réglage
local function buildFilters(p)
  local B = card(p, LX, TOP + LIST_Y - 2, LW, 300, "auctionhouse-background-summarylist")
  B:SetFrameLevel((p.left:GetFrameLevel() or 1) + 20)
  B:EnableMouse(true); B:EnableMouseWheel(true); B:SetScript("OnMouseWheel", function() end); B:Hide()
  B.kind, B.target, B.f = false, false, {}
  B.title = text(B, "GameFontHighlight", 13, "bold"); B.title:SetPoint("TOPLEFT", 12, -12); B.title:SetWidth(LW - 24); B.title:SetWordWrap(false)
  B.labels, B.fields, B.money = {}, {}, {}
  -- Chaque réglage : { clé, éléments = { { cadre, x, décalage }, … } } ; x nil : déjà accroché à un autre élément
  local lines = {}
  local function line(key, label)
    local l = { key = key, w = {} }
    lines[#lines + 1] = l
    if label then
      local t = text(B, "GameFontHighlight", 12); t:SetText(label)
      B.labels[#B.labels + 1] = t
      l.w[1] = { t, 12, 5 }
    end
    return function(w, x) l.w[#l.w + 1] = { w, x, 0 } return w end
  end
  local function choice(key, label, list, none)
    local b
    b = makeButton(B, none, 224, 24, function(self)
      local e = { { "none", none, on = not B.f[key] } }
      for _, c in ipairs(list) do e[#e + 1] = { c[1], c[2], on = B.f[key] == c[1] } end
      openChoiceMenu(self, e, function(k) B.f[key] = k ~= "none" and k or nil; B:Look() end)
    end)
    line(key, label)(b, 104)
    return b
  end
  B.class = choice("class", "Type", CLASSES, "Tous")
  B.qual = choice("qual", "Qualité", QUALITIES, "Toutes")
  local order = {}
  local function field(e, key)
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus(); B:Apply() end)
    order[#order + 1] = e
    if key then B.fields[key] = e end
    return e
  end
  local function nothing() end
  for _, r in ipairs({ { "lo", "hi", "Niveau requis", 2 }, { "ilo", "ihi", "Niveau d'objet", 3 } }) do
    local put = line(r[1], r[3])
    local a, b = field(numberField(B, 56, nothing), r[1]), field(numberField(B, 56, nothing), r[2])
    a:SetMaxLetters(r[4]); b:SetMaxLetters(r[4])
    local dash = text(B, "GameFontHighlight", 12); dash:SetText("–"); dash:SetPoint("LEFT", a, "RIGHT", 8, 0)
    B.labels[#B.labels + 1] = dash
    put(a, 104); put(dash); put(b, 184)
  end
  for _, r in ipairs({ { "plo", "Prix minimum" }, { "phi", "Prix maximum" } }) do
    local put = line(r[1], r[2])
    local m = moneyFields(B, 62, nothing, put)
    for _, k in ipairs({ "gold", "silver", "copper" }) do field(m[k]); put(m[k .. "I"]) end
    B.money[r[1]] = m
  end
  B.flags = {}
  local put, x = line("flags"), 12
  for _, c in ipairs({ { "mine", "Utilisable par moi", 122 }, { "exact", "Nom exact", 78 }, { "cheap", "Bonnes affaires", 108 } }) do
    local b = makeButton(B, c[2], c[3], 24, function() B.f[c[1]] = not B.f[c[1]] or nil; B:Look() end, "seg")
    B.flags[c[1]] = put(b, x); x = x + c[3] + 4
  end
  B.main = makeButton(B, "Chercher", 200, 28, function() B:Apply() end, "primary"); B.main:SetPoint("BOTTOMRIGHT", -12, 10)
  B.clear = makeButton(B, "Effacer", 104, 28, function() B.f = {}; B:Fill(); B:Apply() end); B.clear:SetPoint("BOTTOMLEFT", 12, 10)
  function B:Fill()
    for k, e in pairs(self.fields) do e:SetText(self.f[k] and tostring(self.f[k]) or "") end
    for k, m in pairs(self.money) do
      local v = self.f[k]
      m.gold:SetText(v and v >= 10000 and string.format("%d", math.floor(v / 10000)) or "")
      m.silver:SetText(v and v % 10000 >= 100 and tostring(math.floor(v % 10000 / 100)) or "")
      m.copper:SetText(v and v % 100 > 0 and tostring(v % 100) or "")
    end
  end
  function B:Open(kind, target)
    self.kind, self.target = kind, target
    self.f = cleanF(kind == "item" and { phi = target.max } or target.f)
    self:Fill()
    local y = 38
    for _, l in ipairs(lines) do
      local on = kind ~= "item" or l.key == "phi"
      for _, w in ipairs(l.w) do
        w[1]:SetShown(on)
        if on and w[2] then w[1]:ClearAllPoints(); w[1]:SetPoint("TOPLEFT", w[2], -(y + w[3])) end
      end
      if on then y = y + 31 end
    end
    local first, prev
    for _, e in ipairs(order) do
      if e:IsShown() then
        if prev then prev.nextField = e else first = e end
        prev = e
      end
    end
    prev.nextField = first
    self:SetHeight(y + 48)
    self.title:SetText(kind == "item" and "Prix maximum pour cet objet" or kind == "line" and "Filtres de cette ligne" or "Filtres de la recherche")
    self.main:SetLabel(kind == "item" and "Garder ce prix" or "Chercher")
    self:Show(); self:Look()
  end
  function B:Look()
    local s = skin()
    self.box:SetColors(tones().deep, accent())
    self.title:SetTextColor(rgb(s.text))
    for _, t in ipairs(self.labels) do t:SetTextColor(rgb(s.muted)) end
    for _, e in ipairs(order) do e:Look() end
    self.class:SetLabel((nameOf(CLASSES, self.f.class) or "Tous") .. " ▾"); self.class:Restyle()
    self.qual:SetLabel((nameOf(QUALITIES, self.f.qual) or "Toutes") .. " ▾"); self.qual:Restyle()
    for k, b in pairs(self.flags) do b:SetActive(self.f[k]) end
    self.main:Restyle(); self.clear:Restyle()
  end
  function B:Apply()
    local f, kind, t = self.f, self.kind, self.target
    for _, e in ipairs(order) do e:ClearFocus() end
    for k, e in pairs(self.fields) do f[k] = e:Num() end
    for k, m in pairs(self.money) do f[k] = m.gold:Num() * 10000 + m.silver:Num() * 100 + m.copper:Num() end
    f = cleanF(f)
    if kind == "line" and not canSearch(t.s or "", f) then say("Choisis un type ou un niveau requis : cette ligne n'a pas de nom.", RED_RGB); refresh() return end
    self:Hide(); ns._CloseChoiceMenu(); say(nil)
    if kind == "item" then t.max = f.phi; refresh()
    elseif kind == "line" then
      t.f = next(f) and f or nil
      S.off.buy = 0
      pick(nil); lookAgain(S.list, t)
    else
      S.f = f
      local q = strtrim(panel.left.search:GetText() or "")
      pick(nil); search(q)
      if countF(f) > 0 and not canSearch(q, f) then say("Filtres gardés. Écris un nom, ou choisis un type ou un niveau requis.", GOLD_RGB); refresh() end
    end
  end
  return B
end
-- Le cadre du jeu autour du panneau : titre, portrait du commissaire-priseur, bouton de fermeture ; les vues en onglets
-- du haut ; l'état et ton or sous le titre
local function gameFrame(p)
  local f = tmpl("Frame", p, "PortraitFrameTemplate")
  if not f then return end
  f:SetAllPoints(p); f:SetFrameLevel(p:GetFrameLevel())
  if type(p.bg) == "table" and p.bg.SetShown then p.bg:SetShown(false); p.bg = NOBOX end
  p.frame = f
  if f.SetTitle then f:SetTitle(ns.Tr("Hôtel des ventes")) end
  local face = UnitExists and UnitExists("npc")
  if f.SetPortraitToUnit and face then f:SetPortraitToUnit("npc") elseif f.SetPortraitToAsset then f:SetPortraitToAsset("Interface\\Icons\\INV_Misc_Coin_01") end
  p.portraitUnit = face
  if type(f.CloseButton) == "table" then
    f.CloseButton:SetScript("OnClick", function() if C_AuctionHouse and C_AuctionHouse.CloseAuctionHouse then C_AuctionHouse.CloseAuctionHouse() end end)
    p.close:Hide()
  end
  p.logo:Hide(); p.title:Hide()
  p.scan:ClearAllPoints(); p.scan:SetPoint("TOPRIGHT", -12, -28); p.scan:SetHeight(22)
  p.money:ClearAllPoints(); p.money:SetPoint("RIGHT", p.scan, "LEFT", -10, 0)
  p.status:ClearAllPoints(); p.status:SetPoint("TOPLEFT", 66, -32); p.status:SetWidth(440)
  -- Onglets du haut, posés sur les zones
  local x = LX + 52
  for i, v in ipairs(VIEWS) do
    local t = tmpl("Button", p, "PanelTopTabButtonTemplate")
    if not t then break end
    local old = p.tabs[i]
    t:SetText(ns.Tr(v[2]))
    if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, t, 12) end
    t:SetPoint("BOTTOMLEFT", p, "TOPLEFT", x, -TOP + 1)
    -- (chaque onglet suit le précédent : sa largeur change avec le nombre de bonnes affaires)
    if i > 1 then t:ClearAllPoints(); t:SetPoint("LEFT", p.tabs[i - 1], "RIGHT", 2, 0) end
    t:SetScript("OnClick", function() if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end; setView(v[1]) end)
    function t:SetActive(on)
      if on and PanelTemplates_SelectTab then pcall(PanelTemplates_SelectTab, self) elseif PanelTemplates_DeselectTab then pcall(PanelTemplates_DeselectTab, self) end
    end
    function t:SetLabel(l)
      if l == self.label then return end
      self.label = l
      self:SetText(ns.Tr(l))
      if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, self, 12) end
    end
    t.label = v[2]
    old:Hide()
    p.tabs[i] = t
  end
end
local function build(parent)
  local p = CreateFrame("Frame", "WFOAuctionPanel", parent)
  p:SetSize(PW, PH); p:SetPoint("TOPLEFT", parent, "TOPLEFT", -8, 9)
  p:SetFrameStrata("HIGH"); p:EnableMouse(true); p:Hide()
  p.bg = box(p, "BACKGROUND", 12)
  -- La fenêtre du jeu se déplace aussi par ce panneau (Réglages : fenêtres déplaçables)
  p:RegisterForDrag("LeftButton")
  for _, ev in ipairs({ "OnDragStart", "OnDragStop" }) do
    p:SetScript(ev, function() local f = parent.GetScript and parent:GetScript(ev); if type(f) == "function" then f(parent, "LeftButton") end end)
  end
  p.logo = p:CreateTexture(nil, "ARTWORK"); p.logo:SetTexture(MEDIA .. "logo_big"); p.logo:SetSize(44, 44); p.logo:SetPoint("TOPLEFT", 12, -8)
  p.title = text(p, "GameFontNormalLarge", 16, "bold"); p.title:SetPoint("TOPLEFT", 64, -17); p.title:SetText("Hôtel des ventes")
  p.tabs = {}
  local at = 202
  for i, v in ipairs(VIEWS) do
    p.tabs[i] = makeButton(p, v[2], v[3], 28, function() setView(v[1]) end, "seg")
    p.tabs[i]:SetPoint("TOPLEFT", at, -12); at = at + v[3] + 2
  end
  -- Fermer : on demande au jeu de finir l'échange avec le commissaire-priseur, et c'est lui qui range sa fenêtre. Fermée
  -- depuis l'addon (HideUIPanel), sa fermeture (sacs refermés, fenêtres de confirmation) passait au nom de FORGEVER.
  p.close = makeButton(p, "×", 26, 26, function()
    if C_AuctionHouse and C_AuctionHouse.CloseAuctionHouse then C_AuctionHouse.CloseAuctionHouse() end
  end, "ghost")
  p.close:SetPoint("TOPRIGHT", -10, -13)
  p.scan = makeButton(p, "Lire les prix", 90, 28, function() ns:ScanAH(); refresh() end, "primary"); p.scan:SetPoint("RIGHT", p.close, "LEFT", -6, 0)
  p.scan.tip = "Lit tout l'hôtel des ventes : prix à jour partout dans l'addon, et bonnes affaires du moment. Compte une à deux minutes, fenêtre ouverte."
  p.status = text(p, "GameFontHighlightSmall", 11); p.status:SetPoint("TOPLEFT", 64, -54); p.status:SetWidth(560); p.status:SetWordWrap(false)
  p.money = text(p, "GameFontHighlight", 12, "medium"); p.money:SetPoint("TOPRIGHT", -16, -53); p.money:SetJustifyH("RIGHT")
  -- Gauche
  local L = card(p, LX, TOP, LW, BH, "auctionhouse-background-index")
  p.left = L
  L.title = text(L, "GameFontHighlight", 13, "bold"); L.title:SetPoint("TOPLEFT", 12, -11)
  L.menu = makeButton(L, "Trier ▾", 92, 24, openMenu)
  L.more = makeButton(L, "Listes ▾", 74, 24, openLists); L.more:SetPoint("TOPRIGHT", -8, -6)
  L.all = makeButton(L, "Tout acheter", 178, 24, function(self)
    if self.disabled or S.lastClick and GetTime() - S.lastClick < 0.3 then return end -- (double-clic)
    S.lastClick = GetTime()
    runClick()
  end, "primary"); L.all:SetPoint("TOPRIGHT", -8, -6)
  L.all.tip = "Achète à la suite tout ce qui est moins cher que chez le marchand, jamais au-dessus. Le jeu demande un clic par achat : clique encore, la suite se prépare toute seule."
  local typed = 0
  L.search = ns._SearchField(L, 150, "Chercher un objet", function() return panel:IsShown() and S.view == "buy" end, function(q)
    q = strtrim(q)
    typed = typed + 1
    local mine = typed
    if q == "" then S.token, S.q, S.list, S.line, S.results, S.searching = nil, "", nil, nil, nil, false; pick(nil) return end
    -- (une demande au jeu quand la frappe s'arrête, pas à chaque lettre)
    if #q >= 3 then C_Timer.After(0.35, function() if typed == mine and q ~= S.q and S.view == "buy" then S.sel = nil; search(q) end end) end
  end)
  L.search:SetPoint("TOPLEFT", 8, -4)
  L.rows = {}
  for i = 1, ROWS do L.rows[i] = newRow(L, i) end
  L.bar = L:CreateTexture(nil, "ARTWORK"); L.bar:SetTexture(WHITE); L.bar:SetWidth(3)
  L.empty = text(L, "GameFontHighlight", 12); L.empty:SetPoint("TOPLEFT", 16, -(LIST_Y + 14)); L.empty:SetWidth(LW - 32)
  L.foot = text(L, "GameFontHighlightSmall", 11); L.foot:SetPoint("BOTTOMLEFT", 12, 7); L.foot:SetWidth(LW - 24); L.foot:SetWordWrap(false)
  L:EnableMouseWheel(true)
  L:SetScript("OnMouseWheel", function(_, d) S.off[S.view] = math.max(0, (S.off[S.view] or 0) - d * 2); refresh() end)
  -- Droite
  local R = card(p, RX, TOP, RW, BH, "auctionhouse-background-sell-right")
  p.right = R
  p.hint = text(R, "GameFontHighlight", 13); p.hint:SetPoint("CENTER", 0, 20); p.hint:SetWidth(RW - 80); p.hint:SetJustifyH("CENTER")
  p.icon = R:CreateTexture(nil, "ARTWORK"); p.icon:SetSize(40, 40); p.icon:SetPoint("TOPLEFT", 14, -13); p.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  p.iconHit = CreateFrame("Button", nil, R); p.iconHit:SetSize(280, 44); p.iconHit:SetPoint("TOPLEFT", 12, -11)
  p.iconHit:SetScript("OnEnter", function(self)
    local x, lines = S.sel, {}
    if not x then return end
    for i, l in ipairs(ns:AHPosts(x.id)) do
      if i == 1 then lines[1] = "Tes dernières mises en vente" end
      lines[#lines + 1] = ns.Date("%d/%m", l.t) .. " : " .. MT(l.p) .. " ×" .. l.n
    end
    itemTip(self, x, lines)
  end)
  p.iconHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
  p.name = text(R, "GameFontNormalLarge", 15, "bold"); p.name:SetPoint("TOPLEFT", 64, -14); p.name:SetWidth(RW - 64 - 124); p.name:SetWordWrap(false)
  p.info = text(R, "GameFontHighlightSmall", 11); p.info:SetPoint("TOPLEFT", 64, -37); p.info:SetWidth(RW - 64 - 124); p.info:SetWordWrap(false)
  -- Prix des 14 derniers jours
  local c = CreateFrame("Frame", nil, R)
  c:SetSize(14 * 7, 36); c:SetPoint("TOPRIGHT", -14, -14); c:EnableMouse(true)
  c.bars, c.days = {}, {}
  for i = 1, 14 do
    local b = c:CreateTexture(nil, "ARTWORK"); b:SetTexture(WHITE); b:SetWidth(5); b:SetPoint("BOTTOMLEFT", (i - 1) * 7, 0)
    c.bars[i] = b
  end
  c:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT"); ns.TrAdd(GameTooltip, "Prix le plus bas, jour par jour", 1, 0.82, 0)
    for i = #self.days, 1, -1 do
      GameTooltip:AddDoubleLine(ns.Date("%d/%m", self.days[i][1] * 86400 + 43200), MT(self.days[i][2]), 0.8, 0.8, 0.85, 1, 1, 1)
    end
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  c:SetScript("OnMouseUp", function() if ns.Confort and ns:Confort("ahChart") == true then S.hist = true; refresh() end end)
  p.chart = c
  p.form, p.offers, p.filters = buildForm(R), buildOffers(R), buildFilters(p)
  if gameLook() then gameFrame(p) end
  return p
end
-- Réponses du jeu, et garde-fou : une réponse perdue ne bloque pas la page ; un prix confirmé a une durée
local function listen()
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "AUCTION_HOUSE_AUCTION_CREATED", "BAG_UPDATE_DELAYED", "AUCTION_MULTISELL_START", "AUCTION_MULTISELL_UPDATE", "AUCTION_MULTISELL_FAILURE",
    "AUCTION_HOUSE_POST_WARNING", "AUCTION_HOUSE_POST_ERROR", "AUCTION_HOUSE_SHOW_ERROR", "COMMODITY_PRICE_UPDATED", "COMMODITY_PRICE_UNAVAILABLE",
    "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED", "AUCTION_HOUSE_PURCHASE_COMPLETED", "OWNED_AUCTIONS_UPDATED", "AUCTION_CANCELED",
    "ITEM_KEY_ITEM_INFO_RECEIVED", "GET_ITEM_INFO_RECEIVED", "PLAYER_MONEY", "AUCTION_HOUSE_CLOSED" }) do f:RegisterEvent(e) end
  f:SetScript("OnEvent", function(_, e, ...)
    if EVENTS[e] and (e == "AUCTION_HOUSE_CLOSED" or panel:IsShown()) then EVENTS[e](...) end
  end)
  local was = false
  C_Timer.NewTicker(1, function()
    if not panel:IsShown() then return end
    local now, busy = GetTime(), ns:IsScanning() or ns:AHFindingDeals()
    if (S.phase == "wait" or S.phase == "quote") and now - (S.waitT or 0) > 10 then
      if S.cancelling then S.cancelling.gone = nil; S.cancelling = nil end
      S.multi = nil
      dropQuote(); say("Le jeu n'a pas répondu : réessaie.", RED_RGB); refresh()
    elseif S.phase == "confirm" and S.quote and now > (S.quoteEnd or now) then
      dropQuote(); say("Ce prix n'est plus garanti : demande-le à nouveau.", RED_RGB); refresh()
    elseif S.run and S.sel and not S.loaded and now - (S.pickT or 0) > 8 then runNext(); refresh() -- (pas de réponse pour celle-là)
    elseif S.view == "sell" and S.sel and not sellReady() and now - (S.pickT or 0) > 4 then S.late = true; refresh()
    elseif busy then panel.status:SetText(statusText())
    elseif was then refresh() end
    was = busy
  end)
end

-- Réglage « Onglet dans l'hôtel des ventes » : onglet et panneau cachés (ou remontrés) sans recharger
function ns:UpdateAHTab()
  local on = not (self.opts and self.opts.ahTab == false) and not (ns.Yielded and ns.Yielded("ahTab"))
  if not tab then
    if on and (AuctionHouseFrame or AuctionFrame) then self:AttachAHTab() end
    return
  end
  tab:SetShown(on)
  if not on and panel:IsShown() then showPanel(false) end
end

-- « Ouvrir directement l'onglet FORGEVER » (Réglages) : à chaque ouverture de l'hôtel des ventes
local function autoOpen()
  if not (tab:IsShown() and ns:ConfortOn("ahOpen")) then return end
  C_Timer.After(0, function() if ns:IsAHOpen() and not panel:IsShown() then showPanel(true) end end)
end

-- Chercher un objet par son nom dans notre onglet, vue « Acheter » (les boutons « Chercher à l'HV » de l'addon) : vrai si
-- la recherche est partie. Rien n'est demandé à la fenêtre de Blizzard (voir ns:SearchAH, Auction.lua).
-- want = { id, suf, n, keep } (n : combien en acheter ; keep : ta vue habituelle reste retenue) : la ligne de cet objet (et de cette variante « … de l'aigle ») est choisie dès la réponse ; l'achat
-- reste à ton clic sur « Acheter », puis sur « Confirmer ».
-- Ta liste de courses ouverte dans « Acheter » (depuis la page Équipement : enchantements à poser)
function ns.AHShowCraftList()
  if not ns:IsAHOpen() then return false end
  if not panel then ns:AttachAHTab() end
  if not (panel and panel.left) then return false end
  if not panel:IsShown() then showPanel(true) end
  -- (la vue où tu travailles d'habitude reste retenue : les courses ne font qu'un passage par « Acheter »)
  local keep = ns.db.ahView
  if S.view ~= "buy" then setView("buy") end
  ns.db.ahView = keep
  S.sel = nil
  openList(craftList())
  return true
end
function ns.AHTabFind(q, want)
  q = strtrim(q or "")
  if q == "" or not ns:IsAHOpen() then return false end
  if not panel then ns:AttachAHTab() end
  if not (panel and panel.left and panel.left.search) then return false end
  if not panel:IsShown() then showPanel(true) end
  local view = ns.db.ahView
  if S.view ~= "buy" then setView("buy") end
  if type(want) == "table" and want.keep then ns.db.ahView = view end
  panel.left.search:SetText(q)
  S.sel = nil
  S.list, S.line = nil, nil
  S.want = type(want) == "table" and ns.isNum(want.id) and { id = want.id, suf = ns.isNum(want.suf) and want.suf or 0, n = ns.isNum(want.n) and want.n or nil } or nil
  search(q)
  return true
end

function ns:AttachAHTab()
  if self:UsageMode() == "guild" then return end
  if self.opts and self.opts.ahTab == false then return end
  if ns.Yielded and ns.Yielded("ahTab") then return end -- (Cohabitation.lua)
  local parent = AuctionHouseFrame or AuctionFrame
  if not parent then return end
  if tab then return autoOpen() end
  -- Le modèle d'onglet du jeu s'inscrit tout seul dans la liste « Tabs » de son parent : posé dans un cadre à nous, notre
  -- onglet n'entre pas dans la liste de Blizzard (et aucun autre addon ne s'accroche au nôtre)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(1, 1); holder:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 0, 0)
  holder.tabPadding, holder.minTabWidth = 20, 70 -- (largeurs des onglets de l'hôtel des ventes)
  tabHolder = holder
  -- Modèle d'onglet générique (jamais celui des onglets de l'HV, qui piloterait l'affichage de Blizzard)
  local t
  for _, tpl in ipairs({ "PanelTabButtonTemplate", "CharacterFrameTabButtonTemplate" }) do
    local okT, f = pcall(CreateFrame, "Button", "WFOAuctionTab", holder, tpl)
    if okT and f then t = f; break end
  end
  if not t then t = ns.TrFS(CreateFrame("Button", "WFOAuctionTab", holder, "UIPanelButtonTemplate")); t:SetSize(110, 24) end
  t:SetText("FORGEVER")
  if t.GetFontString and t:GetFontString() and PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, t, 20, nil, 70) end
  -- D'autres onglets peuvent s'ajouter sous la fenêtre, parfois après le nôtre et parfois rangés dans un cadre à part :
  -- la place est recalculée à chaque ouverture, à droite du dernier bouton accroché sous le bord bas, où qu'il soit
  -- rangé. (Capture du 11/12/2026 : seuls les boutons posés sur la fenêtre étaient vus, notre onglet se retrouvait
  -- exactement sous un autre.) L'onglet est accroché à la fenêtre seule : jamais en cercle avec un autre bouton.
  local function away() if panel and panel:IsShown() then showPanel(false) end end
  local hooked = setmetatable({}, { __mode = "k" })
  below = function()
    local pb, pl, out = parent:GetBottom(), parent:GetLeft(), {}
    local function look(f, depth)
      local ok, kids = pcall(function() return { f:GetChildren() } end)
      for _, c in ipairs(ok and kids or {}) do
        -- (cadre réservé au jeu : on ne le lit pas)
        if type(c) == "table" and c ~= holder and c ~= panel and not (c.IsForbidden and c:IsForbidden()) and c:IsShown() then
          local r, top, h = c:GetRight(), c:GetTop(), c:GetHeight()
          -- (un bouton, ou un cadre qui prend les clics : certains addons font leurs onglets avec de simples cadres)
          local okM, mouse = pcall(function() return c:IsObjectType("Button") or (c.IsMouseEnabled and c:IsMouseEnabled() == true) end)
          if okM and mouse and ns.isNum(r) and ns.isNum(top) and ns.isNum(h) and h >= 16 and h <= 48
            and top <= pb + 12 and top >= pb - 40 and top - h < pb - 8 then out[#out + 1] = { b = c, r = r, top = top } end
          if depth > 1 then look(c, depth - 1) end
        end
      end
    end
    if ns.isNum(pb) and ns.isNum(pl) then look(parent, 3) end
    return out, pb, pl
  end
  local moved = setmetatable({}, { __mode = "k" })
  local place
  place = function()
    local list, pb, pl = below()
    local right, up, low
    for _, o in ipairs(list) do
      if not right or o.r > right then right, up = o.r, o.top end
      local bottom = o.top - (o.b:GetHeight() or 0)
      if not low or bottom < low then low = bottom end
      -- Un autre onglet cliqué : notre panneau se range
      if not hooked[o.b] and type(o.b.LeftActive) == "table" then hooked[o.b] = true; pcall(o.b.HookScript, o.b, "OnClick", away) end
      -- Un bouton du bas cliqué : la rangée a pu changer (boutons montrés ou cachés), notre onglet reprend sa place
      if not moved[o.b] and o.b.HookScript then moved[o.b] = true; pcall(o.b.HookScript, o.b, "OnClick", function() C_Timer.After(0.1, place) end) end
    end
    t:ClearAllPoints()
    -- Plus de place à droite du dernier bouton (rangée déjà pleine chez un joueur dont la fenêtre est redessinée) : notre
    -- onglet passe dessous, à gauche, plutôt que sur un autre bouton ou hors de la fenêtre
    local okR, pr = pcall(function() return parent:GetRight() end)
    local okW, w = pcall(function() return t:GetWidth() end)
    if right and okR and ns.isNum(pr) and okW and ns.isNum(w) and w > 0 and right + 3 + w > pr and low then
      t:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 20, low - pb - 2)
    else
      t:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", right and right - pl + 3 or 20, right and up - pb or 2)
    end
    -- (au-dessus des autres onglets : il ne peut plus être caché par l'un d'eux)
    t:SetFrameLevel((parent:GetFrameLevel() or 1) + 30)
  end
  -- (un autre addon peut poser ses boutons bien après l'ouverture : la place est revue plusieurs fois)
  local function again() place(); C_Timer.After(0.5, place); C_Timer.After(2, place); C_Timer.After(5, place) end
  replaceTab = function() if parent:IsShown() then place() end end
  parent:HookScript("OnShow", again); again()
  -- Rappel de la liste de courses (25/12/2026, « intuitive dans l'HV, sans forcer l'onglet à l'ouverture ») : le nombre de
  -- composants qui manquent sur l'onglet, et un bouton du jeu sous la fenêtre. Rien ne s'ouvre tout seul ; le premier
  -- clic sur l'onglet de la visite ouvre la liste, les suivants la dernière vue comme d'habitude.
  local hint, hintN, hintFirst = nil, 0, true
  local function shopNeeds()
    if not ns:ConfortOn("ahShopHint") then return 0, 0 end
    local n, cost = 0, 0
    for _, e in ipairs(craftList().items) do
      n = n + 1
      local okP, unit = pcall(ns.AHPrice, ns, e.id)
      if okP and ns.isNum(unit) then cost = cost + unit * (e.q or 1) end
    end
    return n, cost
  end
  local function shopHint()
    local n, cost = shopNeeds()
    hintN = n
    local label = n > 0 and ("FORGEVER · " .. n) or "FORGEVER"
    if t:GetText() ~= label then
      t:SetText(label)
      if t.GetFontString and t:GetFontString() and PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, t, 20, nil, 70) end
    end
    if n > 0 and not hint then
      hint = ns.TrFS(CreateFrame("Button", "WFOAuctionShopHint", holder, "UIPanelButtonTemplate"))
      hint:SetHeight(22)
      hint:SetScript("OnClick", function() hintFirst = false; ns.AHShowCraftList(); shopHint() end)
      hint:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(ns.FrEn("Ta liste de courses", "Your shopping list"), 1, 0.82, 0)
        ns.TrAdd(GameTooltip, ns.FrEn("Ce qu'il te manque pour tes recettes et tes enchantements, avec les prix.", "What you still need for your recipes and enchants, with prices."), 1, 1, 1)
        ns.TrAdd(GameTooltip, ns.FrEn("Clic : l'ouvrir dans l'onglet FORGEVER. L'achat reste à ton clic.", "Click: open it in the FORGEVER tab. Buying stays your click."), 0.5, 0.5, 0.5)
        GameTooltip:Show()
      end)
      hint:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    if not hint then return end
    -- (caché quand il n'y a rien à acheter, et quand notre panneau est déjà ouvert : la liste y est)
    if n == 0 or panel:IsShown() then hint:Hide() return end
    hint:SetText(string.format(ns.FrEn("Mes courses : %d à acheter", "My shopping list: %d to buy"), n) .. (cost > 0 and (" · ≈ " .. M(cost)) or ""))
    local okW, w = pcall(function() return hint:GetFontString():GetStringWidth() end)
    hint:SetWidth((okW and ns.isNum(w) and w > 0 and w or 180) + 28)
    -- (à droite de notre onglet, où qu'il soit : le coin droit de la fenêtre peut être pris par un autre addon)
    hint:ClearAllPoints(); hint:SetPoint("LEFT", t, "RIGHT", 6, 0)
    hint:SetFrameLevel((parent:GetFrameLevel() or 1) + 30)
    hint:Show()
  end
  ns._AHShopHint = function() if tab and panel then shopHint() end return hintN, hint end -- (tests, et après un changement de la liste)
  parent:HookScript("OnShow", function() hintFirst = true; shopHint(); C_Timer.After(1, shopHint) end)
  -- Un achat arrive dans les sacs, la liste change : le rappel suit (hôtel des ventes ouvert seulement)
  local hintEvents, hintSoon = CreateFrame("Frame"), false
  pcall(hintEvents.RegisterEvent, hintEvents, "BAG_UPDATE_DELAYED")
  hintEvents:SetScript("OnEvent", function()
    if hintSoon or not ns:IsAHOpen() then return end
    hintSoon = true
    C_Timer.After(0.5, function() hintSoon = false; if ns:IsAHOpen() then shopHint() end end)
  end)
  t:SetScript("OnClick", function()
    local open = not panel:IsShown()
    if open and hintFirst and hintN > 0 then hintFirst = false; ns.AHShowCraftList()
    else showPanel(open) end
    shopHint()
  end)
  tab, panel = t, build(parent)
  C_Timer.After(0, shopHint)
  ns.ConfortWhen("ahShopHint", function() if tab and panel then shopHint() end end)
  lightTabs(false)
  listen()
  -- Un onglet de Blizzard choisi : le panneau se range
  if hooksecurefunc and AuctionHouseFrame and AuctionHouseFrame.SetDisplayMode then hooksecurefunc(AuctionHouseFrame, "SetDisplayMode", away) end
  if hooksecurefunc and AuctionFrameTab_OnClick then hooksecurefunc("AuctionFrameTab_OnClick", away) end
  autoOpen()
end
end)
