-- FORGEVER — Métiers › Vue d'ensemble (21/12/2026, « je veux vraiment la même chose ») : tes métiers et leur compétence, tous
-- les métiers et leurs recettes, le campement et la faveur, puis le maître le plus proche de chaque métier. Un clic sur un
-- métier ouvre ses recettes ; sur un maître, pose un repère vers lui. Rien n'est calculé ici : Professions.lua, HubMetiers.lua.
local _, ns = ...
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local COLS, GAP, CARD_H, HEAD_H, NEAR_H = 4, 10, 52, 36, 28
local CARD_W = math.floor((BODY_W - 12 - (COLS - 1) * GAP) / COLS)
local view

-- Recettes de chaque métier, et celles que tu connais (gardées une minute : douze métiers à compter)
local counts = { at = -100 }
local function countOf(line)
  local t = GetTime and GetTime() or 0
  if t - counts.at > 60 or counts.key ~= ns.charKey then counts = { at = t, key = ns.charKey } end
  if not counts[line] then
    local ok, d = pcall(ns._CraftBookRows, line, "all", "cat", "", false, {})
    counts[line] = ok and type(d) == "table" and { total = d.total or 0, known = d.known or 0 } or { total = 0, known = 0 }
  end
  return counts[line].total, counts[line].known
end
ns._CraftCountOf = countOf -- (tests)

local function card(i)
  local c = view.cards[i]
  if c then return c end
  c = CreateFrame("Button", nil, view.page); view.cards[i] = c
  c:SetSize(CARD_W, CARD_H)
  c.box = box(c, "BACKGROUND", 7)
  c.edge = c:CreateTexture(nil, "ARTWORK", nil, 0); c.edge:SetTexture(WHITE); c.edge:SetSize(36, 36); c.edge:SetPoint("LEFT", 8, 0)
  c.icon = c:CreateTexture(nil, "ARTWORK", nil, 1); c.icon:SetSize(34, 34); c.icon:SetPoint("CENTER", c.edge, "CENTER"); c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  c.name = text(c, "GameFontNormal", 14, "medium"); c.name:SetPoint("TOPLEFT", c.edge, "TOPRIGHT", 11, -1); c.name:SetPoint("RIGHT", -8, 0); c.name:SetJustifyH("LEFT"); c.name:SetWordWrap(false)
  c.sub = text(c, "GameFontHighlightSmall", 12); c.sub:SetPoint("BOTTOMLEFT", c.edge, "BOTTOMRIGHT", 11, 2); c.sub:SetPoint("RIGHT", -8, 0); c.sub:SetJustifyH("LEFT"); c.sub:SetWordWrap(false)
  -- (compétence : une jauge fine au bas de la carte)
  c.fill = c:CreateTexture(nil, "ARTWORK", nil, 2); c.fill:SetTexture(WHITE); c.fill:SetHeight(2); c.fill:SetPoint("BOTTOMLEFT", 6, 1)
  c.go = false
  function c:Paint(on) self.box:SetColors(on and skin().hover or ns._Tones().well, on and accent() or skin().border) end
  c:SetScript("OnEnter", function(self) self:Paint(true) end)
  c:SetScript("OnLeave", function(self) self:Paint(false) end)
  c:SetScript("OnClick", function(self) if self.go then self.go() end end)
  return c
end
local function near(i)
  local r = view.near[i]
  if r then return r end
  r = CreateFrame("Button", nil, view.page); view.near[i] = r
  r:SetHeight(NEAR_H)
  r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(); r.hl:SetTexture(WHITE); r.hl:SetVertexColor(1, 1, 1, 0.06)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 8, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.name = text(r, "GameFontNormal", 12, "medium"); r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.name:SetWidth(98); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
  r.map = r:CreateTexture(nil, "ARTWORK"); r.map:SetSize(18, 18); r.map:SetPoint("RIGHT", -8, 0); r.map:SetTexture("Interface\\Icons\\INV_Misc_Map_01"); r.map:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.who = text(r, "GameFontHighlightSmall", 12); r.who:SetPoint("LEFT", r.name, "RIGHT", 6, 0); r.who:SetPoint("RIGHT", r.map, "LEFT", -8, 0); r.who:SetJustifyH("LEFT"); r.who:SetWordWrap(false)
  r.t = false
  r:SetScript("OnClick", function(self) if self.t then ns:TrainerWaypoint(self.t) end end)
  r:SetScript("OnEnter", function(self)
    if not self.t then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    ns.TrAdd(GameTooltip, self.t.name, 1, 0.82, 0)
    ns.TrAdd(GameTooltip, ns:TrainerPlace(self.t) .. (self.dist and (" · " .. ns.DistanceText(self.dist)) or ""), 1, 1, 1)
    ns.TrAdd(GameTooltip, "Clic : placer un repère", 0.6, 0.6, 0.6); GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return r
end
local function head(i, label, y)
  local h = view.heads[i]
  if not h then
    h = { text = text(view.page, "GameFontNormal", 15, "bold"), line = view.page:CreateTexture(nil, "ARTWORK") }
    h.line:SetTexture(WHITE); h.line:SetHeight(2); view.heads[i] = h
  end
  h.text:ClearAllPoints(); h.text:SetPoint("TOPLEFT", 2, -y - 9); h.text:SetText(label); h.text:SetTextColor(rgb(skin().text)); h.text:Show()
  h.line:ClearAllPoints(); h.line:SetPoint("LEFT", h.text, "RIGHT", 14, 0); h.line:SetPoint("RIGHT", view.page, "RIGHT", 0, 0)
  local a = accent()
  h.line:SetVertexColor(a[1], a[2], a[3], 0.3)
  if CreateColor then pcall(h.line.SetGradient, h.line, "HORIZONTAL", CreateColor(a[1], a[2], a[3], 0.45), CreateColor(a[1], a[2], a[3], 0)) end
  h.line:Show()
  return y + HEAD_H
end
local function scroll(y)
  local vh = BODY_H + LIST_TOP
  view.off = math.max(0, math.min(y, view.total - vh))
  view.page:ClearAllPoints(); view.page:SetPoint("TOPLEFT", 0, view.off); view.page:SetSize(BODY_W - 12, math.max(1, view.total))
  view.bar:SetLong(vh - 8); view.bar:Set(view.off, vh, view.total)
end
local function build()
  local v = CreateFrame("Frame", nil, hub.body)
  v:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP + 6); v:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", 0, 0)
  v.off, v.total, v.cards, v.near, v.heads = 0, 1, {}, {}, {}
  local clip = CreateFrame("Frame", nil, v); clip:SetAllPoints()
  if clip.SetClipsChildren then pcall(clip.SetClipsChildren, clip, true) end
  v.page = CreateFrame("Frame", nil, clip)
  v.nearF = CreateFrame("Frame", nil, v.page); v.nearBox = box(v.nearF, "BACKGROUND", 7)
  v.bar = ns._HubSlimBar(v, 100, function(y) scroll(y) end); v.bar:SetPoint("TOPRIGHT", 4, -4)
  v:EnableMouseWheel(true); v:SetScript("OnMouseWheel", function(_, d) scroll(view.off - d * 60) end)
  ns._EXTRA_VIEWS = ns._EXTRA_VIEWS or {}
  ns._EXTRA_VIEWS.craftHome = v -- (cachée avec les autres quand la page change)
  ns._CraftHomeView = v -- (tests)
  return v
end

function ns._CraftHome()
  view = view or build()
  hub.pageTitle:SetText("Métiers"); hub.pageSub:SetText("Clique sur un métier pour voir ses recettes : où les apprendre, leurs composants et qui les connaît dans ta guilde.")
  hub.scroll:Hide(); ns._HideRows()
  view:Show()
  local s, a = skin(), accent()
  local n, y = 0, 0
  -- Une série de cartes, quatre par rangée
  local function cards(list)
    for i, d in ipairs(list) do
      n = n + 1
      local c = card(n)
      local col, line = (i - 1) % COLS, math.floor((i - 1) / COLS)
      c:ClearAllPoints(); c:SetPoint("TOPLEFT", col * (CARD_W + GAP), -(y + line * (CARD_H + GAP)))
      c.icon:SetTexture(d.icon); c.edge:SetVertexColor(rgb(s.border))
      c.name:SetText(d.name); c.name:SetTextColor(rgb(a))
      c.sub:SetText(d.sub); c.sub:SetTextColor(rgb(s.text))
      c.fill:SetShown(d.part ~= nil)
      if d.part then ns.Motion.Width(c.fill, math.max(1, (CARD_W - 12) * math.min(1, d.part))); c.fill:SetVertexColor(rgb(a, 0.8)) end
      c.go = d.go
      c:Paint(false); c:Show()
    end
    y = y + math.ceil(#list / COLS) * (CARD_H + GAP)
  end
  local function known(k) return k == 0 and "" or "|cff9d9d9d · " .. ns.FrEn(k .. (k > 1 and " connues" or " connue"), k .. " known") .. "|r" end
  local mine, ranks = {}, {}
  for _, p in ipairs(ns:MyProfessions()) do
    ranks[p.skillLine] = p
    local total, k = countOf(p.skillLine)
    mine[#mine + 1] = { name = ns.RecipeLineLabel(p.skillLine), icon = ns.RecipeLineIcon(p.skillLine), part = p.max > 0 and p.rank / p.max or 0,
      sub = p.rank .. "/" .. p.max .. (total > 0 and ("|cff9d9d9d · " .. ns.FrEn(ns.N(k, "recette", "recettes") .. " sur " .. total, k .. " of " .. total .. " recipes") .. "|r") or ""), go = function() ns._CraftOpen(p.skillLine) end }
  end
  local h = 1
  if #mine > 0 then y = head(h, "Tes métiers", y); h = h + 1; cards(mine) end
  y = head(h, #mine > 0 and "Les autres métiers" or "Tous les métiers", y); h = h + 1
  local all = {}
  for _, l in ipairs(ns.RECIPE_LINES) do
    local total, k = countOf(l[1])
    if not ranks[l[1]] then all[#all + 1] = { name = ns.RecipeLineLabel(l[1]), icon = l[3],
      sub = total > 0 and (ns.FrEn(total .. (total > 1 and " recettes" or " recette"), total .. (total > 1 and " recipes" or " recipe")) .. known(k))
        or ns.Tr("Métier de récolte"), go = function() ns._CraftOpen(l[1]) end } end
  end
  cards(all)
  local more = {}
  if ns.PageOn("camp") then more[1] = { name = "Bonus de campement", icon = "Interface\\Icons\\Spell_Fire_Fire", sub = "Les objets de chaque métier", go = function() ns:ShowHub("camp") end } end
  if ns.PageOn("favor") then
    local f = ns:FavorCount()
    more[#more + 1] = { name = "Faveur des marchands", icon = "Interface\\Icons\\INV_Misc_Coin_17", sub = ns.FrEn("Tu en as ", "You have ") .. ns.BigNum(f), go = function() ns:ShowHub("favor") end }
  end
  if #more > 0 then y = head(h, "Autres", y); h = h + 1; cards(more) end
  -- Maîtres les plus proches, sur trois colonnes
  local list = ns:NearestTrainers()
  view.nearF:SetShown(#list > 0)
  if #list > 0 then
    y = head(h, "Maîtres les plus proches", y); h = h + 1
    local w, lines = math.floor((BODY_W - 12) / 3), math.ceil(#list / 3)
    view.nearF:ClearAllPoints(); view.nearF:SetPoint("TOPLEFT", 0, -y); view.nearF:SetSize(BODY_W - 12, lines * NEAR_H + 10)
    view.nearBox:SetColors(ns._Tones().well, s.border)
    for i, x in ipairs(list) do
      local r = near(i)
      r:SetFrameLevel((view.nearF:GetFrameLevel() or 1) + 2)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", ((i - 1) % 3) * w + 2, -(y + 5 + math.floor((i - 1) / 3) * NEAR_H)); r:SetWidth(w - 4)
      local icon, label = nil, ns.Tr(x.prof)
      for _, l in ipairs(ns.RECIPE_LINES) do if l[2] == x.prof then icon, label = l[3], ns.RecipeLineLabel(l[1]) end end
      r.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_Map_01")
      r.name:SetText(label); r.name:SetTextColor(rgb(x.mine and a or s.text))
      local zone = (x.t.zone and ns.ZoneName and ns.ZoneName(x.t.zone)) or ns.MapNameOrNil(x.t.map)
      r.who:SetText(x.t.name .. (ns.isStr(zone) and (", " .. zone) or "")); r.who:SetTextColor(rgb(s.muted))
      r.t, r.dist = x.t, x.dist or false
      r:Show()
    end
    y = y + lines * NEAR_H + 12
  end
  for i = n + 1, #view.cards do view.cards[i]:Hide() end
  for i = #list + 1, #view.near do view.near[i]:Hide() end
  for i = h, #view.heads do view.heads[i].text:Hide(); view.heads[i].line:Hide() end
  view.total = y
  scroll(view.off)
end
end)
