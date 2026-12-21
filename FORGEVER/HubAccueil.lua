-- FORGEVER — Mon personnage : l'accueil (21/12/2026, choix « Ton héros ») : ton personnage en 3D et sa progression à
-- gauche ; à droite, ce qu'il y a à faire et les plus gros gains ; en bas, une carte par sujet, seulement ceux des
-- modules activés. Un clic mène partout à l'endroit où agir.
local _, ns = ...
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local GAP = 14 -- entre deux cartes
local PADC = 16 -- marge intérieure d'une carte
local HERO_W, FOOT_H = 372, 78
local LINE = 48 -- hauteur d'une ligne
local ICON = "Interface\\Icons\\"
local WARN, BAD, GOOD = { 1, 0.62, 0.3 }, { 1, 0.42, 0.38 }, { 0.36, 0.9, 0.48 }

---------------------------------------------------------------------------
-- Ce qu'il y a à faire, le plus urgent d'abord
---------------------------------------------------------------------------
local function todoRows()
  local out = {}
  local function add(d) d.quality, d.col = 1, 2; d.icon = ICON .. d.icon; out[#out + 1] = d end
  local free, worst = 0, 1
  if C_Container and C_Container.GetContainerNumFreeSlots then
    for bag = 0, (NUM_BAG_SLOTS or 4) do
      local ok, n = pcall(C_Container.GetContainerNumFreeSlots, bag)
      if ok and ns.isNum(n) then free = free + n end
    end
  end
  if GetInventoryItemDurability then
    for slot = 1, 18 do
      local ok, cur, max = pcall(GetInventoryItemDurability, slot)
      if ok and ns.isNum(cur) and ns.isNum(max) and max > 0 then worst = math.min(worst, cur / max) end
    end
  end
  if worst < 0.25 then
    add({ key = "todo:repair", title = "Équipement abîmé", icon = "Trade_BlackSmithing", sub = "Répare avant ton prochain donjon.",
      right = string.format("%.0f %%", worst * 100), rightColor = BAD, onClick = ns.PageOn("gear") and function() ns:ShowHub("gear") end or nil })
  end
  if C_Container and free <= 4 then
    add({ key = "todo:bags", title = "Sacs presque pleins", icon = "INV_Misc_Bag_08", sub = "Passe chez un marchand pour faire de la place.",
      right = ns.N(free, "place libre", "places libres"), rightColor = WARN, onClick = ns.PageOn("bags") and function() ns:ShowHub("bags") end or nil })
  end
  local missing = ns.PageOn("gear") and ns:MissingEnchants() or {}
  if #missing > 0 then
    local names = {}
    for i = 1, math.min(3, #missing) do names[i] = ns.Tr(slotLabel(missing[i])) end
    add({ key = "todo:ench", title = ns.N(#missing, "pièce à enchanter", "pièces à enchanter"), icon = "Trade_Engraving",
      sub = table.concat(names, ", ") .. (#missing > 3 and "…" or ""), right = "Voir", rightColor = "accent", onClick = function() ns:ShowHub("gear") end })
  end
  local learn = tonumber((hub.pageCounts or {}).trainer) or 0
  if learn > 0 and ns.PageOn("trainer") then
    add({ key = "todo:learn", title = ns.N(learn, "sort à apprendre", "sorts à apprendre"), icon = "INV_Misc_Book_11",
      sub = "Chez ton maître de classe", right = "Voir", rightColor = "accent", onClick = function() ns:ShowHub("trainer") end })
  end
  return out
end
ns._HomeTodo = todoRows -- (tests)

-- Objets à aller chercher : partout, ou là où tu es
local function gainRows(here)
  local out, src = {}, nil
  if here then
    local ok, list = pcall(ns.ZoneUpgrades, ns, 6)
    src = ok and type(list) == "table" and list or {}
  else
    -- Le meilleur de chaque emplacement, une fois par objet (sinon la liste n'était que des arcs)
    src = {}
    local seen = {}
    for slot, up in pairs(bestBySlot()) do
      if ns.SLOT_NAMES[slot] and not ns:IsLocked(slot) and up.d and not seen[up.d.id] then seen[up.d.id] = true; src[#src + 1] = up end
    end
    table.sort(src, function(p, q) if p.pct ~= q.pct then return p.pct > q.pct end return p.d.id < q.d.id end)
  end
  for i, x in ipairs(src) do
    if i > 7 then break end
    local id = x.d.id
    out[i] = { col = 2, id = id, sub = ns:SourceText(x.d), right = string.format("+%.0f %%", x.pct or 0), rightColor = GOOD,
      onClick = function() ns:ShowHub("upgrades"); hub.selKey = "i" .. id; ns:ShowHub("upgrades") end }
  end
  return out, #src
end

---------------------------------------------------------------------------
-- Les cartes du bas : { titre, valeur, icône, page, couleur }. Un sujet dont le module est coupé n'en a pas.
---------------------------------------------------------------------------
local function footCards()
  local out = {}
  local function add(page, title, value, icon, color)
    if value and ns.PageOn(page) and #out < 4 then out[#out + 1] = { page = page, title = title, value = value, icon = ICON .. icon, color = color } end
  end
  local function try(fn) local ok, a, b = pcall(fn); if ok then return a, b end end
  if (UnitLevel("player") or 0) >= 60 then
    add("saves", "Raids de la semaine", try(function()
      local raids, done = ns:OpenRaids(), 0
      for _, r in ipairs(raids) do if ns:SaveOf(ns.charKey, r) then done = done + 1 end end
      if #raids > 0 then return done == #raids and "Tous faits" or ns.N(#raids - done, "raid à faire", "raids à faire") end
    end), "INV_Misc_Head_Dragon_01")
  end
  local rows, ready = nil, 0
  try(function() rows, ready = ns:CooldownRows(nil, true) end)
  local mine, soon = 0, nil
  for _, r in ipairs(rows or {}) do
    if r._at == 0 then mine = mine + 1 elseif r._at and (not soon or r._at < soon) then soon = r._at end
  end
  if mine > 0 then add("profs", "Métiers", ns.N(mine, "recharge prête", "recharges prêtes"), "Trade_Alchemy", GOOD)
  elseif soon then add("profs", "Métiers", ns.FrEn("prêt dans ", "ready in ") .. ns.CooldownShortWait(soon), "Trade_Alchemy")
  else add("profs", "Métiers", "Tes recettes", "Trade_BlackSmithing") end
  if not ns.PageOn("saves") or (UnitLevel("player") or 0) < 60 then add("instances", "Donjons", "Boss, butin et quêtes", "INV_Misc_Key_10") end
  add("pvp", "JcJ", try(function()
    local r = ns:PvPRank()
    if r > 0 then return ns.FrEn("Rang ", "Rank ") .. r end
    return "Pas encore de rang"
  end), "INV_BannerPVP_02")
  local info = ns._GuildNavInfo and ns.GuildKey() and try(ns._GuildNavInfo) or nil
  if info then
    local ev = info["g:events"]
    add("g:overview", "Guilde", (ev and ev ~= "Rien de prévu") and (ns.Tr("Sortie") .. " " .. ev) or info["g:overview"], "INV_Shirt_GuildTabard_01")
  end
  return out
end
ns._HomeCards = footCards -- (tests)

---------------------------------------------------------------------------
-- Construction (une fois)
---------------------------------------------------------------------------
local function card(v, title)
  local c = CreateFrame("Frame", nil, v)
  c.box = box(c, "BACKGROUND", 8)
  if title then
    c.title = ns.UIText(c, "section"); c.title:SetPoint("TOPLEFT", PADC, -14); c.title:SetText(title)
    c.note = ns.UIText(c, "meta"); c.note:SetPoint("TOPRIGHT", -PADC, -15); c.note:SetJustifyH("RIGHT")
    c.empty = ns.UIText(c, "body"); c.empty:SetPoint("TOPLEFT", PADC, -44); c.empty:SetPoint("RIGHT", -PADC, 0); c.empty:Hide()
  end
  c.rows = {}
  return c
end

local function build(v)
  -- Le héros : décor de sa race, personnage, nom en haut, progression en bas
  local h = card(v); v.hero = h
  h:SetPoint("TOPLEFT"); h:SetPoint("BOTTOM", v, "BOTTOM", 0, FOOT_H + GAP); h:SetWidth(HERO_W)
  local H = math.max(300, BODY_H - FOOT_H - GAP)
  h.bg = raceBackdrop(h, H)
  if h.bg.fit then pcall(h.bg.fit, HERO_W) end
  local lvl = (h.bg:GetFrameLevel() or 1)
  local m = CreateFrame("DressUpModel", nil, h); h.model = m
  ns.Fade3D(m)
  m:SetPoint("TOPLEFT", 6, -58); m:SetPoint("BOTTOMRIGHT", -6, 150); m:SetFrameLevel(lvl + 4)
  m.facing = 0
  m:EnableMouse(true)
  m:SetScript("OnMouseDown", function(self) self.dragX, self.downX = GetCursorPosition(), (GetCursorPosition()) end)
  m:SetScript("OnMouseUp", function(self)
    local x = GetCursorPosition()
    local still = self.downX and math.abs(x - self.downX) < 4
    self.dragX, self.downX = nil, nil
    if still and ns.PageOn("gear") then ns:ShowHub("gear") end
  end)
  m:SetScript("OnHide", function(self) self.dragX, self.downX = nil, nil end)
  m:SetScript("OnUpdate", function(self)
    if not self.dragX then return end
    local x = GetCursorPosition()
    self.facing = self.facing + (x - self.dragX) * 0.012; self.dragX = x
    pcall(self.SetFacing, self, self.facing)
  end)
  local top = CreateFrame("Frame", nil, h); top:SetAllPoints(); top:SetFrameLevel(lvl + 6); h.top = top
  h.name = ns.UIText(top, "title"); h.name:SetPoint("TOPLEFT", PADC + 2, -16); h.name:SetPoint("RIGHT", -PADC, 0); h.name:SetWordWrap(false)
  h.sub = ns.UIText(top, "meta"); h.sub:SetPoint("TOPLEFT", h.name, "BOTTOMLEFT", 0, -4); h.sub:SetPoint("RIGHT", -PADC, 0); h.sub:SetWordWrap(false)
  -- Bas du cadre : la part du meilleur équipement, sa jauge, les derniers jours, et le geste utile
  h.act = makeButton(top, "", HERO_W - 2 * PADC, 34, nil, "secondary"); h.act:SetPoint("BOTTOMLEFT", PADC, PADC)
  h.track = top:CreateTexture(nil, "ARTWORK", nil, 0); h.track:SetTexture(WHITE); h.track:SetHeight(4)
  h.track:SetPoint("BOTTOMLEFT", PADC, 64); h.track:SetPoint("BOTTOMRIGHT", -PADC, 64)
  h.fill = top:CreateTexture(nil, "ARTWORK", nil, 1); h.fill:SetTexture(WHITE); h.fill:SetHeight(4); h.fill:SetPoint("LEFT", h.track, "LEFT")
  h.pct = ns.UIText(top, "display"); h.pct:SetPoint("BOTTOMLEFT", h.track, "TOPLEFT", 0, 22)
  h.pctSub = ns.UIText(top, "meta"); h.pctSub:SetPoint("BOTTOMLEFT", h.track, "TOPLEFT", 0, 7); h.pctSub:SetWordWrap(false)
  -- Une barre par jour (14 au plus), le détail au survol
  h.days = {}
  for i = 1, 14 do
    local d = CreateFrame("Frame", nil, top); d:SetSize(8, 38); d:SetPoint("BOTTOMRIGHT", h.track, "TOPRIGHT", -(14 - i) * 9, 8)
    d.bar = d:CreateTexture(nil, "ARTWORK"); d.bar:SetTexture(WHITE); d.bar:SetPoint("BOTTOMLEFT", 1, 0); d.bar:SetPoint("BOTTOMRIGHT", -1, 0)
    d:EnableMouse(true)
    d:SetScript("OnEnter", function(self)
      local e = self.e
      if not e then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      local _, mo, day = tostring(e.d):match("^(%d+)-(%d+)-(%d+)$")
      GameTooltip:SetText(day and (day .. "/" .. mo) or tostring(e.d), 1, 0.82, 0)
      ns.TrAdd(GameTooltip, string.format("%d %% du meilleur équipement", e.pct or 0), 1, 1, 1)
      ns.TrAdd(GameTooltip, string.format("Niveau %s · iLvl %.1f", e.lvl or "?", e.ilvl or 0), 0.7, 0.72, 0.78)
      GameTooltip:Show()
    end)
    d:SetScript("OnLeave", function() GameTooltip:Hide() end)
    h.days[i] = d
  end

  v.todo = card(v, "À faire")
  v.gain = card(v, "Tes plus gros gains")
  -- Partout, ou dans la zone où tu es (seulement s'il y a quelque chose à y prendre)
  v.gain.where = {}
  for i, l in ipairs({ "Partout", "Ici" }) do
    local b = makeButton(v.gain, l, 74, 24, function() hub.homeHere = i == 2; ns:ShowHub("home") end, "seg")
    b:SetPoint("TOPRIGHT", -PADC - (2 - i) * 78, -10); v.gain.where[i] = b
  end
  v.gain.where[2].tip = "Ce que tu peux trouver dans la zone où tu es."
  v.gain.all = makeButton(v.gain, "Toutes les améliorations", 180, 26, function() ns:ShowHub("upgrades") end, "ghost")
  v.gain.all:SetPoint("BOTTOMRIGHT", -PADC + 8, 8)

  v.foot = {}
  for i = 1, 4 do
    local b = CreateFrame("Button", nil, v); b:SetHeight(FOOT_H)
    b.box = box(b, "BACKGROUND", 8)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(38, 38); b.icon:SetPoint("LEFT", PADC, 0); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.title = ns.UIText(b, "meta"); b.title:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 12, -1); b.title:SetPoint("RIGHT", -10, 0); b.title:SetWordWrap(false)
    b.value = ns.UIText(b, "section"); b.value:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 12, 1); b.value:SetPoint("RIGHT", -10, 0); b.value:SetWordWrap(false)
    function b:Paint() self.box:SetColors(self.hover and skin().hover or ns._Tones().well, self.hover and accent() or skin().border) end
    b:SetScript("OnEnter", function(self) self.hover = true; self:Paint() end)
    b:SetScript("OnLeave", function(self) self.hover = false; self:Paint() end)
    b:SetScript("OnClick", function(self) if self.page then ns:ShowHub(self.page) end end)
    v.foot[i] = b
  end
end

-- Lignes d'une carte (les mêmes que celles des listes) ; rend combien tiennent
local function fill(c, list, h, foot) -- (foot : place gardée sous la dernière ligne)
  local n = math.max(0, math.min(#list, math.floor((h - 44 - (foot or 10)) / LINE)))
  for i = 1, math.max(n, #c.rows) do
    local r = c.rows[i]
    if i <= n then
      if not r then
        r = makeRow(c); c.rows[i] = r
        r:SetHeight(LINE - 2); r:SetPoint("TOPLEFT", 8, -42 - (i - 1) * LINE); r:SetPoint("RIGHT", -8, 0)
      end
      r.at = i
      fillRow(r, list[i])
    elseif r then r:Hide() end
  end
  return n
end

-- Noms d'objets arrivés du serveur : les lignes affichées reprennent les leurs (ns:RefreshHubItems)
function ns._HomeRefill()
  local v = hub.homeView
  if not (v and v:IsShown()) then return end
  for _, r in ipairs(v.gain.rows) do if r:IsShown() and r.data then fillRow(r, r.data) end end
end

---------------------------------------------------------------------------
-- La page
---------------------------------------------------------------------------
PAGE_FUNCS.home = function()
  clearToolbar()
  hub.pageTitle:SetText("Tableau de bord"); hub.pageSub:SetText("")
  hub.scroll:Hide(); ns._HideRows()
  local v = hub.homeView
  if not v then
    v = CreateFrame("Frame", nil, hub.body); hub.homeView = v
    v:SetPoint("TOPLEFT", 0, 0); v:SetPoint("BOTTOMRIGHT", 0, 0)
    build(v)
  end
  v:Show()
  local s, a, t = skin(), accent(), ns._Tones()
  local H = v:GetHeight()
  if not (ns.isNum(H) and H > 300) then H = BODY_H end
  if v.hero.bg.setH then v.hero.bg.setH(math.max(300, H - FOOT_H - GAP)) end
  local cards = footCards()
  local top = H - FOOT_H - GAP

  -- Le héros
  local h, p, st = v.hero, ns:Progress(), ns:SpecState()
  h.box:SetColors(t.well, s.border)
  ns.SetShownText(h.name, ns:PlayerFullName() or ""); h.name:SetTextColor(rgb(s.text))
  local _, class = UnitClass("player")
  h.sub:SetText(string.format("%s %s, niveau %d", className(class), st.short, UnitLevel("player") or 0)); h.sub:SetTextColor(rgb(t.label))
  h.pct:SetText(string.format("%.0f %%", p.pct or 0)); h.pct:SetTextColor(rgb(s.text))
  h.pctSub:SetText(string.format("du meilleur équipement, iLvl %.1f", p.ilvl or 0)); h.pctSub:SetTextColor(rgb(t.label))
  h.track:SetVertexColor(1, 1, 1, 0.14)
  h.fill:SetVertexColor(rgb(a)); h.fill:SetWidth(math.max(2, math.min(1, (p.pct or 0) / 100) * (HERO_W - 2 * PADC)))
  local hist = ns.db.history and ns.db.history[ns.charKey] or {}
  local n = math.min(#h.days, #hist)
  for i, d in ipairs(h.days) do
    local e = n >= 2 and hist[#hist - (#h.days - i)] or nil
    d.e = e
    d:SetShown(e ~= nil)
    if e then d.bar:SetHeight(math.max(2, 36 * math.min(1, (e.pct or 0) / 100))); d.bar:SetVertexColor(rgb(i == #h.days and a or t.label, i == #h.days and 1 or 0.45)) end
  end
  local bags = ns:ComputeBestSet()
  if #bags.changes > 0 then
    h.act.style = "primary"
    h.act:SetLabel(#bags.changes > 1 and (#bags.changes .. " pièces de tes sacs à équiper") or "1 pièce de tes sacs à équiper")
    h.act.tip = "Équipe les pièces de tes sacs qui t'améliorent."
    h.act:SetScript("OnClick", function() ns:EquipBest() end)
  else
    h.act.style, h.act.tip = "secondary", false
    h.act:SetLabel("Voir mon équipement")
    h.act:SetScript("OnClick", function() ns:ShowHub("gear") end)
  end
  h.act:SetShown(#bags.changes > 0 or ns.PageOn("gear"))
  h.act:Restyle()
  pcall(h.model.SetUnit, h.model, "player")
  if h.model.RefreshCamera then pcall(h.model.RefreshCamera, h.model) end
  pcall(h.model.SetFacing, h.model, h.model.facing or 0)

  -- À faire : à la hauteur de ce qu'il y a (quatre lignes au plus), les gains prennent le reste
  local x = HERO_W + GAP
  local todo = todoRows()
  local nT = math.min(4, #todo)
  -- (« Améliorations » éteint : pas de gains, « À faire » prend toute la hauteur)
  local up = ns.PageOn("upgrades")
  local hT = not up and top or nT > 0 and (44 + nT * LINE + 8) or 82
  local c = v.todo
  c:ClearAllPoints(); c:SetPoint("TOPLEFT", x, 0); c:SetPoint("RIGHT"); c:SetHeight(hT)
  c.box:SetColors(t.well, s.border); c.title:SetTextColor(rgb(s.text)); c.note:SetText("")
  fill(c, todo, hT, 6)
  c.empty:SetShown(nT == 0); c.empty:SetText("Rien d'urgent : ton équipement, tes sacs et tes sorts sont à jour."); c.empty:SetTextColor(rgb(t.label))

  -- Tes plus gros gains
  local here = up and gainRows(true) or {}
  local useHere = hub.homeHere and #here > 0
  local gains = useHere and here or up and gainRows(false) or {}
  c = v.gain; c:SetShown(up)
  local hG = top - hT - GAP
  c:ClearAllPoints(); c:SetPoint("TOPLEFT", x, -hT - GAP); c:SetPoint("RIGHT"); c:SetHeight(hG)
  c.box:SetColors(t.well, s.border); c.title:SetTextColor(rgb(s.text)); c.note:SetText("")
  for i, b in ipairs(c.where) do b:SetShown(#here > 0); b:SetActive((i == 2) == (useHere and true or false)) end
  fill(c, gains, hG, 40)
  c.empty:SetShown(#gains == 0); c.empty:SetText("Tu portes déjà le meilleur équipement disponible en jeu. Bravo !"); c.empty:SetTextColor(rgb(t.label))
  c.all:SetShown(#gains > 0); c.all:Restyle()

  -- Les cartes du bas, à parts égales
  local k = #cards
  local w = k > 0 and (BODY_W - (k - 1) * GAP) / k or 0
  for i, b in ipairs(v.foot) do
    local d = cards[i]
    b:SetShown(d ~= nil)
    if d then
      b.page, b.hover = d.page, false
      b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", (i - 1) * (w + GAP), 0); b:SetWidth(w)
      b.icon:SetTexture(d.icon)
      b.title:SetText(d.title); b.title:SetTextColor(rgb(t.label))
      b.value:SetText(d.value); b.value:SetTextColor(rgb(d.color or s.text))
      b:Paint()
    end
  end
end
end)
