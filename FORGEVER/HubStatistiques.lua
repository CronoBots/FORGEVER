-- FORGEVER — page « Statistiques » (01/01/2027) : une seule page à la place des deux d'avant (Hauts faits, Héritage).
-- En haut, celles de ton accueil ; puis les plus parlantes, par sujet ; puis toutes celles du jeu, par catégorie, dans la
-- langue du jeu. Un clic met ou retire l'étoile : quatre au plus vont sur l'accueil. La recherche de l'en-tête filtre tout.
-- Lecture : Statistiques.lua.
local _, ns = ...
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local GOLD = { 1, 0.82, 0.2 }
local GAP, PAD_IN, LINE, SUBJ = 12, 14, 24, 28
local S = { zero = false } -- (les compteurs à zéro, montrés ou non : le temps de la session)
ns._StatsView = S -- (tests)
local function again() ns:ShowHub("stats") end
local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local r = { pcall(fn, ...) }
  if r[1] then return select(2, unpack(r)) end
end

---------------------------------------------------------------------------
-- Toutes les statistiques du jeu : { { title, rows = { { key, name, value, zero } }, zero = combien à zéro } … }
---------------------------------------------------------------------------
function ns._StatCategories()
  local out, set = {}, {}
  local cats = call(rawget(_G, "GetStatisticsCategoryList"))
  if type(cats) ~= "table" then return out end
  for _, id in ipairs(cats) do set[id] = true end
  for _, id in ipairs(cats) do
    local title, parent = call(rawget(_G, "GetCategoryInfo"), id)
    local top = parent and set[parent] and call(GetCategoryInfo, parent)
    local c = { id = id, title = (ns.isStr(top) and top ~= title) and (top .. " › " .. tostring(title)) or tostring(title or ""), rows = {}, zero = 0 }
    for i = 1, tonumber((call(rawget(_G, "GetCategoryNumAchievements"), id))) or 0 do
      local sid, name = call(rawget(_G, "GetAchievementInfo"), id, i)
      if ns.isNum(sid) and ns.isStr(name) and name ~= "" then
        local text = ns.StatText(sid)
        local zero = not text or text == "0"
        if zero then c.zero = c.zero + 1 end
        c.rows[#c.rows + 1] = { key = tostring(sid), name = name, value = text or "0", zero = zero }
      end
    end
    if #c.rows > 0 then out[#out + 1] = c end
  end
  return out
end

---------------------------------------------------------------------------
-- Construction
---------------------------------------------------------------------------
local function fs(parent, role, justify)
  local t = ns.UIText(parent, role); t:SetJustifyH(justify or "LEFT"); t:SetWordWrap(false)
  return t
end
local function star(key)
  local on, why = ns.LifeStar(key)
  if why == "full" then ns.Notice(FrEn("Quatre au plus sur l'accueil : retire d'abord une étoile.", "Four at most on the home page: remove a star first.")) return end
  if on ~= nil then again() end
end
-- Une statistique : son nom, sa valeur, son étoile. Toute la ligne se clique.
local function newLine(parent, big)
  local b = CreateFrame("Button", nil, parent)
  b.bg = b:CreateTexture(nil, "BACKGROUND", nil, 3); b.bg:SetTexture(WHITE); b.bg:SetAllPoints(); b.bg:Hide()
  b.star = b:CreateTexture(nil, "ARTWORK", nil, 1); b.star:SetTexture(MEDIA .. "mark_star"); b.star:SetSize(14, 14); b.star:SetPoint("RIGHT", -8, 0)
  b.value = fs(b, "body", "RIGHT"); b.value:SetPoint("RIGHT", b.star, "LEFT", -9, 0)
  if big then
    b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1); b.icon:SetSize(20, 20); b.icon:SetPoint("LEFT", 8, 0); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  end
  b.name = fs(b, "meta"); b.name:SetPoint("LEFT", big and 36 or 10, 0); b.name:SetPoint("RIGHT", b.value, "LEFT", -8, 0)
  b.hover, b.d = false, false
  function b:Look()
    local s, on = skin(), self.d and ns.LifeStarred(self.d.key)
    self.star:SetVertexColor(rgb(on and GOLD or self.hover and s.text or s.muted)); self.star:SetAlpha((on or self.hover) and 1 or 0.35)
    self.bg:SetShown(self.hover); self.bg:SetVertexColor(1, 1, 1, 0.07)
  end
  b:SetScript("OnEnter", function(self)
    self.hover = true; self:Look()
    local d = self.d
    if not d then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(d.name or d.label, 1, 0.82, 0, true); GameTooltip:AddLine(d.value, 1, 1, 1)
    ns.TrAdd(GameTooltip, ns.LifeStarred(d.key) and FrEn("Clic : la retirer de l'accueil", "Click: remove it from the home page") or FrEn("Clic : la montrer sur l'accueil", "Click: show it on the home page"), 0.7, 0.72, 0.78)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Look(); GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self) GameTooltip:Hide(); if self.d then star(self.d.key) end end)
  return b
end
local function newCard(parent)
  local c = CreateFrame("Frame", nil, parent)
  c.box = box(c, "BACKGROUND", 8)
  c.title = fs(c, "section"); c.title:SetPoint("TOPLEFT", PAD_IN, -11)
  c.note = fs(c, "meta", "RIGHT"); c.note:SetPoint("TOPRIGHT", -PAD_IN, -13); c.title:SetPoint("RIGHT", c.note, "LEFT", -8, 0)
  return c
end
local function build(v)
  local sf = CreateFrame("ScrollFrame", nil, v, "UIPanelScrollFrameTemplate"); v.sf = sf
  sf:SetPoint("TOPLEFT", 0, 0); sf:SetPoint("BOTTOMRIGHT", -14, 0)
  ns.Theme.scroll(sf)
  local c = CreateFrame("Frame", nil, sf); v.child = c
  c:SetSize(100, 100); sf:SetScrollChild(c)
  v.homeHead, v.homeSub = fs(c, "section"), fs(c, "meta")
  v.allHead, v.allSub = fs(c, "section"), fs(c, "meta")
  v.show = makeButton(c, FrEn("Les montrer sur l'accueil", "Show them on the home page"), 210, 28, function() ns:SetConfort("homeLife", true); again() end, "secondary")
  v.slots, v.groups, v.cards, v.lines = {}, {}, {}, {}
  for i = 1, ns.LIFE_MAX do
    local b = CreateFrame("Button", nil, c); v.slots[i] = b
    b.box = box(b, "BACKGROUND", 8)
    b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1); b.icon:SetSize(34, 34); b.icon:SetPoint("LEFT", 12, 0); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.star = b:CreateTexture(nil, "ARTWORK", nil, 1); b.star:SetTexture(MEDIA .. "mark_star"); b.star:SetSize(14, 14); b.star:SetPoint("TOPRIGHT", -10, -10)
    b.value = fs(b, "title"); b.value:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 12, 2); b.value:SetPoint("RIGHT", b.star, "LEFT", -6, 0)
    b.label = fs(b, "meta"); b.label:SetPoint("TOPLEFT", b.value, "BOTTOMLEFT", 0, -3); b.label:SetPoint("RIGHT", -10, 0)
    b.none = fs(b, "meta", "CENTER"); b.none:SetPoint("LEFT", 8, 0); b.none:SetPoint("RIGHT", -8, 0); b.none:SetText(FrEn("Clique sur une étoile pour l'ajouter", "Click a star to add one"))
    b.d = false
    b:SetScript("OnEnter", function(self)
      if not self.d then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(self.d.name or self.d.label, 1, 0.82, 0, true); GameTooltip:AddLine(self.d.value, 1, 1, 1)
      ns.TrAdd(GameTooltip, FrEn("Clic : la retirer de l'accueil", "Click: remove it from the home page"), 0.7, 0.72, 0.78); GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self) GameTooltip:Hide(); if self.d then star(self.d.key) end end)
  end
  for i, g in ipairs(ns.LIFE_GROUPES) do
    local k = newCard(c); v.groups[i] = k
    k.title:SetText(FrEn(g.name[1], g.name[2])); k.note:SetText("")
    k.lines = {}
    for j = 1, ns.LIFE_ROWS do
      local l = newLine(k, true); k.lines[j] = l
      l:SetHeight(SUBJ); l:SetPoint("TOPLEFT", 6, -(36 + (j - 1) * SUBJ)); l:SetPoint("RIGHT", -6, 0)
    end
  end
end
local function put(l, d)
  l.d, l.hover = d, false
  local s, t = skin(), ns._Tones()
  local off = d.zero or d.n == 0
  l.name:SetText(d.label or d.name); l.name:SetTextColor(rgb(off and s.muted or t.label))
  l.value:SetText(d.value); l.value:SetTextColor(rgb(off and s.muted or s.text))
  if l.icon and d.icon then l.icon:SetTexture(d.icon); l.icon:SetDesaturated(off and true or false) end
  l:Look(); l:Show()
end

PAGE_FUNCS.stats = function()
  clearToolbar()
  hub.pageTitle:SetText(FrEn("Statistiques", "Statistics"))
  hub.pageSub:SetText(FrEn("Ce que le jeu compte depuis la création de ton personnage.", "What the game has counted since your character was created."))
  hub.scroll:Hide(); ns._HideRows(); hub.free:SetText("")
  if ns._PlayedWant then ns._PlayedWant() end
  ns._ToolCheck(1, FrEn("Montrer celles à zéro", "Show those at zero"), S.zero, function() S.zero = not S.zero; again() end)
  ns._EXTRA_VIEWS = ns._EXTRA_VIEWS or {}
  local v = ns._EXTRA_VIEWS.stats
  if not v then
    v = CreateFrame("Frame", nil, hub.body); ns._EXTRA_VIEWS.stats = v
    v:SetPoint("TOPLEFT", 0, LIST_TOP); v:SetPoint("BOTTOMRIGHT", 0, 0)
    build(v)
  end
  v:Show()
  local s, t = skin(), ns._Tones()
  local W = v:GetWidth()
  W = (ns.isNum(W) and W > 300 and W or BODY_W) - 16
  local c = v.child
  c:SetWidth(W)
  local q = ns.isStr(hub.query) and hub.query ~= "" and ns.Fold(hub.query) or nil
  local y = 2
  -- Sur ton accueil
  local top = q == nil
  local on = ns:ConfortOn("homeLife")
  local shown = ns.LifeChosen()
  v.homeHead:SetShown(top); v.homeSub:SetShown(top); v.show:SetShown(top and not on)
  if top then
    v.homeHead:ClearAllPoints(); v.homeHead:SetPoint("TOPLEFT", c, "TOPLEFT", 2, -y); v.homeHead:SetText(FrEn("Sur ton accueil", "On your home page")); v.homeHead:SetTextColor(rgb(s.text))
    v.homeSub:ClearAllPoints(); v.homeSub:SetPoint("LEFT", v.homeHead, "RIGHT", 12, 0); v.homeSub:SetTextColor(rgb(t.label))
    v.homeSub:SetText(on and FrEn("Quatre au plus : clique sur les étoiles pour choisir.", "Four at most: click the stars to choose.") or FrEn("Elles ne sont pas montrées pour l'instant.", "They are not shown right now."))
    v.show:ClearAllPoints(); v.show:SetPoint("TOPRIGHT", c, "TOPRIGHT", 0, -y + 2)
    y = y + 30
  end
  local sw = (W - (ns.LIFE_MAX - 1) * GAP) / ns.LIFE_MAX
  for i, b in ipairs(v.slots) do
    local d = shown[i]
    b:SetShown(top); b.d = top and d or false
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", c, "TOPLEFT", (i - 1) * (sw + GAP), -y); b:SetSize(sw, 60)
    b.box:SetColors(d and t.card or t.well, d and { 0.62, 0.48, 0.2 } or s.border)
    b.icon:SetShown(d ~= nil); b.star:SetShown(d ~= nil); b.value:SetShown(d ~= nil); b.label:SetShown(d ~= nil); b.none:SetShown(d == nil)
    b.none:SetTextColor(rgb(s.muted)); b.star:SetVertexColor(rgb(GOLD))
    if d then b.icon:SetTexture(d.icon); b.icon:SetDesaturated(d.n == 0); b.value:SetText(d.value); b.value:SetTextColor(rgb(d.n == 0 and s.muted or s.text)); b.label:SetText(d.label); b.label:SetTextColor(rgb(t.label)) end
  end
  if top then y = y + 60 + GAP + 4 end
  -- Les plus parlantes
  local cols = W >= 1000 and 4 or 2
  local gw, gh = (W - (cols - 1) * GAP) / cols, 0
  for i, k in ipairs(v.groups) do
    k:SetShown(top)
    if top then
      local g = ns.LIFE_GROUPES[i]
      gh = 36 + ns.LIFE_ROWS * SUBJ + 8
      local data = ns.LifeGroup(g, S.zero)
      k:ClearAllPoints(); k:SetPoint("TOPLEFT", c, "TOPLEFT", ((i - 1) % cols) * (gw + GAP), -(y + math.floor((i - 1) / cols) * (gh + GAP))); k:SetSize(gw, gh)
      k.box:SetColors(t.well, s.border); k.title:SetTextColor(rgb(s.text))
      for j, l in ipairs(k.lines) do
        local d = data[j]
        if d then put(l, d) else l.d = false; l:Hide() end
      end
    end
  end
  if top then y = y + math.ceil(#v.groups / cols) * (gh + GAP) + 6 end
  -- Toutes celles du jeu
  local cats = ns._StatCategories()
  local used, nCards, found = 0, 0, 0
  v.allHead:ClearAllPoints(); v.allHead:SetPoint("TOPLEFT", c, "TOPLEFT", 2, -y); v.allHead:SetTextColor(rgb(s.text))
  v.allHead:SetText(FrEn("Toutes les statistiques du jeu", "All the game's statistics"))
  v.allSub:ClearAllPoints(); v.allSub:SetPoint("LEFT", v.allHead, "RIGHT", 12, 0); v.allSub:SetTextColor(rgb(t.label))
  y = y + 30
  local n = W >= 1000 and 3 or 2
  local cw = (W - (n - 1) * GAP) / n
  local heights = {}
  for i = 1, n do heights[i] = y end
  for _, cat in ipairs(cats) do
    local rows, hid = {}, 0
    for _, r in ipairs(cat.rows) do
      if q and not ns.Fold(r.name):find(q, 1, true) then -- (pas ce qu'on cherche)
      elseif r.zero and not S.zero and not q then hid = hid + 1
      else rows[#rows + 1] = r end
    end
    found = found + #rows
    if #rows > 0 then
      nCards = nCards + 1
      local k = v.cards[nCards]
      if not k then k = newCard(c); v.cards[nCards] = k end
      -- (la colonne la moins haute)
      local col = 1
      for i = 2, n do if heights[i] < heights[col] then col = i end end
      local h = 36 + #rows * LINE + 8
      k:ClearAllPoints(); k:SetPoint("TOPLEFT", c, "TOPLEFT", (col - 1) * (cw + GAP), -heights[col]); k:SetSize(cw, h)
      k.box:SetColors(t.well, s.border); k.title:SetText(cat.title); k.title:SetTextColor(rgb(s.text))
      k.note:SetText(hid > 0 and string.format(FrEn("%d à zéro", "%d at zero"), hid) or ""); k.note:SetTextColor(rgb(s.muted)); k:Show()
      for i, r in ipairs(rows) do
        used = used + 1
        local l = v.lines[used]
        if not l then l = newLine(c); v.lines[used] = l end
        l:ClearAllPoints(); l:SetPoint("TOPLEFT", c, "TOPLEFT", (col - 1) * (cw + GAP) + 6, -(heights[col] + 36 + (i - 1) * LINE)); l:SetSize(cw - 12, LINE)
        l:SetFrameLevel((k:GetFrameLevel() or 1) + 2)
        put(l, r)
      end
      heights[col] = heights[col] + h + GAP
    end
  end
  for i = nCards + 1, #v.cards do v.cards[i]:Hide() end
  for i = used + 1, #v.lines do v.lines[i].d = false; v.lines[i]:Hide() end
  v.allSub:SetText(#cats == 0 and FrEn("Le jeu ne les donne pas pour l'instant.", "The game does not give them right now.")
    or found == 0 and (q and FrEn("Rien à ce nom. Essaie un mot plus court.", "Nothing by that name. Try a shorter word.") or FrEn("Rien encore : elles se remplissent en jouant.", "Nothing yet: they fill up as you play."))
    or q and ns.N(found, FrEn("trouvée", "found"), FrEn("trouvées", "found")) or FrEn("Par sujet, avec les noms du jeu.", "By topic, with the game's own names."))
  local bottom = y
  for i = 1, n do bottom = math.max(bottom, heights[i]) end
  c:SetHeight(bottom + 4)
  if q ~= (v.q or nil) then v.sf:SetVerticalScroll(0) end
  v.q = q or false
end

-- Le jeu met ses compteurs à jour sans rien dire : la page ouverte est relue à l'arrivée d'un haut fait ou du temps de jeu
local watch = CreateFrame("Frame")
for _, e in ipairs({ "TIME_PLAYED_MSG", "ACHIEVEMENT_EARNED" }) do pcall(watch.RegisterEvent, watch, e) end
watch:SetScript("OnEvent", function() if ns.RefreshHubSoon then ns:RefreshHubSoon("stats") end end)
end)
