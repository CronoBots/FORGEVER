-- FORGEVER — Mon personnage : page « JcJ » (données : Pvp.lua)
-- En haut, la fiche : ton insigne dans son médaillon avec l'arc de progression (dessins du panneau « Honneur et rangs »
-- du jeu), l'échelle des 14 rangs, et à droite ce que débloque le rang choisi. Dessous, le détail.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module JcJ : la table partagée de FORGEVER, Data.lua)
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local FrEn = ns.FrEn
local GOLD, DONE = { 1, 0.82, 0.3 }, { 0.35, 1, 0.45 }
local CARD_H, SIDE_W, STEPS, ROWS = 292, 356, 14, 5
local MAIN_W = BODY_W - SIDE_W - 12
local FILL = "Interface\\PVPFrame\\pvpqueue-sidebar-honorbar-fill" -- (anneau rempli par le panneau du jeu)

local view = false        -- la fiche, créée à la première ouverture
local picked = false      -- rang choisi sur l'échelle (false : le prochain)
local shown = { pct = false, seen = 0 } -- dernière progression dessinée, pour l'animation de l'arc

local int = ns.NumOrDash -- (Commun.lua)
-- Écran de chargement de chaque champ de bataille, en fond de sa ligne (19/12/2026 : « un background du champ de bataille
-- comme pour les donjons ») : tables Map et LoadingScreens du client Forever ; îles des Sombrelances au format de Forever
local BG_ART = { [30] = 131861, [489] = 131883, [529] = 131820, [2996] = 131883, [2997] = 8423398 }
local BG_FMT = { [2997] = { 0, 1, 0.161, 0.841, 2.61 } }
ns.BGArt = function(map) return BG_ART[map], BG_FMT[map] end
local function left(sec)
  local d = math.floor(sec / 86400)
  if d > 1 then return d .. FrEn(" jours", " days") end
  if d == 1 then return FrEn("1 jour", "1 day") end
  return math.max(1, math.floor(sec / 3600)) .. " h"
end

---------------------------------------------------------------------------
-- Calculs
---------------------------------------------------------------------------
-- Progression : top = rang maximum ; pct = part du rang en cours ; cur / max = ses points ; todo = points restants
local function progress(p)
  local P, o = ns.PVP_RANK_POINTS, {}
  o.top = p.rank >= STEPS or (p.rankCur ~= nil and p.rankMax == 0)
  o.next = math.min(STEPS, p.rank + 1)
  if p.rankCur then o.cur, o.max = p.rankCur, p.rankMax
  elseif ns.isNum(p.rankPoints) and p.rank < STEPS then
    local base = p.rank > 0 and P[p.rank] or 0
    o.cur, o.max = math.max(0, p.rankPoints - base), P[o.next] - base
  end
  if o.top then o.pct = 100
  elseif o.cur and o.max > 0 then o.pct = math.min(100, o.cur / o.max * 100)
  elseif ns.isNum(p.progress) then o.pct = p.progress * 100 end
  if not o.top and o.cur then o.todo = math.max(0, o.max - o.cur) end
  return o
end
-- Points de rang encore à gagner pour atteindre le rang r
local function pointsTo(p, o, r)
  if r <= p.rank then return 0 end
  if r == o.next and o.todo then return o.todo end
  return ns.isNum(p.rankPoints) and math.max(0, ns:PvPRankTotal(r) - p.rankPoints) or nil
end
ns._PvpMath = { progress = progress, pointsTo = pointsTo }

---------------------------------------------------------------------------
-- Dessin
---------------------------------------------------------------------------
-- Médaillon du jeu : étoffe du camp, anneau, arc de progression, insigne et numéro du rang. k : échelle (1 = taille du jeu)
local function medallion(parent, k)
  local m = CreateFrame("Frame", nil, parent)
  m:SetSize(154 * k, 154 * k)
  local function art(layer, sub, w, h)
    local t = m:CreateTexture(nil, layer, nil, sub); t:SetSize(w * k, h * k); t:SetPoint("CENTER", 0, 0)
    return t
  end
  m.glow, m.cloth = art("BACKGROUND", 0, 275, 295), art("BACKGROUND", 1, 115, 115)
  m.ring, m.badge = art("BORDER", 0, 235, 209), art("ARTWORK", 0, 78, 78)
  local cd = CreateFrame("Cooldown", nil, m)
  cd:SetAllPoints(); cd:SetReverse(true); cd:SetHideCountdownNumbers(true)
  cd:SetDrawEdge(false); cd:SetDrawBling(false)
  cd:SetSwipeTexture(FILL, 1, 1, 1, 1); cd:SetRotation(math.pi)
  if cd.SetUseCircularEdge then cd:SetUseCircularEdge(false) end
  m.cd = cd
  -- Numéro du rang, dans son anneau doré, par-dessus l'arc
  local n = CreateFrame("Frame", nil, m)
  n:SetFrameLevel((cd:GetFrameLevel() or 1) + 2)
  n:SetSize(48 * k, 48 * k); n:SetPoint("CENTER", m, "BOTTOM", 0, 17 * k)
  n.ring = n:CreateTexture(nil, "ARTWORK"); n.ring:SetAllPoints()
  n.text = text(n, "GameFontNormalLarge", math.floor(16 * k), "bold"); n.text:SetPoint("CENTER", 0, 0); n.text:SetJustifyH("CENTER")
  m.num = n
  -- Arc : comme le jeu, un temps de recharge arrêté à la bonne part
  function m:Arc(pct)
    pct = math.max(0, math.min(1, pct))
    if self.cd.Pause then self.cd:Pause() end
    self.cd:SetCooldown(GetTime() - 100 * pct, 100)
  end
  -- À l'ouverture, l'arc se remplit jusqu'à ta progression
  function m:Fill(pct, animate)
    self.goal, self.t = pct, 0
    if not animate then self:SetScript("OnUpdate", nil); self:Arc(pct); return end
    self:Arc(0)
    self:SetScript("OnUpdate", function(f, dt)
      f.t = f.t + (ns.isNum(dt) and dt or 0)
      local x = math.min(1, f.t / 0.8)
      f:Arc(f.goal * (1 - (1 - x) ^ 3))
      if x >= 1 then f:SetScript("OnUpdate", nil) end
    end)
  end
  function m:Set(rank, horde)
    ns.PvPArt(self.glow, "Bar-BG-Glow")
    if not ns.PvPArt(self.cloth, "Bar-BG-" .. (horde and "Horde" or "Alliance")) then self.cloth:SetTexture(nil) end
    ns.PvPArt(self.ring, "Bar-BG")
    ns.PvPArt(self.num.ring, "RewardRing")
    ns.PvPBadge(self.badge, rank, horde)
    self.num.text:SetText(tostring(rank)); self.num.text:SetTextColor(rgb(GOLD))
  end
  return m
end

local function bar(parent, h)
  local b = CreateFrame("Frame", nil, parent)
  b:SetHeight(h)
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetTexture(WHITE); b.bg:SetAllPoints()
  b.fill = b:CreateTexture(nil, "ARTWORK"); b.fill:SetTexture(WHITE); b.fill:SetPoint("TOPLEFT"); b.fill:SetPoint("BOTTOMLEFT")
  function b:Set(pct, w, color)
    self:SetWidth(w)
    self.bg:SetVertexColor(1, 1, 1, 0.08)
    self.fill:SetShown(pct > 0)
    self.fill:SetWidth(math.max(2, math.min(1, pct / 100) * w)); self.fill:SetVertexColor(rgb(color))
  end
  return b
end

local draw
-- Une marche de l'échelle : l'insigne dans son anneau, le numéro dessous
local function step(parent, r)
  local b = CreateFrame("Button", nil, parent)
  b.r, b.hover, b.tip = r, false, false
  b:SetSize(50, 70)
  b.sel = box(b, "BACKGROUND", 6)
  b.ring = b:CreateTexture(nil, "BORDER"); b.ring:SetPoint("CENTER", b, "TOP", 0, -27)
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("CENTER", b.ring, "CENTER", 0, 0)
  b.num = text(b, "GameFontHighlightSmall", 11, "medium"); b.num:SetPoint("BOTTOM", 0, 4); b.num:SetJustifyH("CENTER")
  b:SetScript("OnEnter", function(self)
    self.hover = true; draw()
    tipNearCursor(self)
    for _, l in ipairs(self.tip or {}) do ns.TrAdd(GameTooltip, l[1], l[2], l[3], l[4], true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; draw(); GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self) picked = self.r; draw() end)
  return b
end

local function build()
  local v = CreateFrame("Frame", nil, hub.body)
  v:SetSize(BODY_W, CARD_H)
  v:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP)
  local m = CreateFrame("Frame", nil, v); m:SetSize(MAIN_W, CARD_H); m:SetPoint("TOPLEFT"); m.box = box(m, "BACKGROUND", 8)
  local s = CreateFrame("Frame", nil, v); s:SetSize(SIDE_W, CARD_H); s:SetPoint("TOPRIGHT"); s.box = box(s, "BACKGROUND", 8)
  v.main, v.side = m, s
  -- À gauche : le médaillon et ta progression
  v.med = medallion(m, 1.02); v.med:SetPoint("CENTER", m, "TOPLEFT", 126, -98)
  local X, TW = 250, MAIN_W - 250 - 18
  v.textW = TW
  v.over = text(m, "GameFontHighlightSmall", 12, "medium"); v.over:SetPoint("TOPLEFT", X, -16)
  v.title = text(m, "GameFontNormalHuge", 26, "bold"); v.title:SetPoint("TOPLEFT", X, -32); v.title:SetWidth(TW); v.title:SetWordWrap(false)
  v.points = text(m, "GameFontHighlight", 12); v.points:SetPoint("TOPLEFT", X, -70)
  v.todo = text(m, "GameFontHighlight", 12, "medium"); v.todo:SetPoint("TOPRIGHT", m, "TOPLEFT", X + TW, -70); v.todo:SetJustifyH("RIGHT")
  v.bar = bar(m, 8); v.bar:SetPoint("TOPLEFT", X, -90)
  v.week = text(m, "GameFontHighlightSmall", 11); v.week:SetPoint("TOPLEFT", X, -106); v.week:SetWidth(TW); v.week:SetWordWrap(false)
  v.stats = {}
  local cw = (TW - 20) / 3
  for i = 1, 3 do
    local c = CreateFrame("Frame", nil, m); c:SetSize(cw, 48); c:SetPoint("TOPLEFT", X + (i - 1) * (cw + 10), -132)
    c.box = box(c, "BACKGROUND", 6)
    c.value = text(c, "GameFontNormalLarge", 17, "bold"); c.value:SetPoint("TOPLEFT", 12, -7)
    c.label = text(c, "GameFontHighlightSmall", 11); c.label:SetPoint("BOTTOMLEFT", 12, 7); c.label:SetWidth(cw - 20); c.label:SetWordWrap(false)
    v.stats[i] = c
  end
  -- En bas : l'échelle des 14 rangs, reliés par un trait rempli jusqu'à toi
  v.sep = m:CreateTexture(nil, "ARTWORK"); v.sep:SetTexture(WHITE); v.sep:SetHeight(1); v.sep:SetPoint("TOPLEFT", 14, -204); v.sep:SetPoint("TOPRIGHT", -14, -204)
  local gap = (MAIN_W - 28) / STEPS
  v.gap = gap
  v.line = bar(m, 3); v.line:SetPoint("LEFT", m, "TOPLEFT", 14 + gap / 2, -240)
  v.steps = {}
  for r = 1, STEPS do
    local b = step(m, r); b:SetPoint("TOP", m, "TOPLEFT", 14 + (r - 0.5) * gap, -213)
    b:SetFrameLevel((v.line:GetFrameLevel() or 1) + 2)
    v.steps[r] = b
  end
  -- À droite : le rang choisi et ce qu'il débloque
  s.head = text(s, "GameFontHighlightSmall", 12, "medium"); s.head:SetPoint("TOPLEFT", 16, -14)
  s.need = text(s, "GameFontHighlightSmall", 12, "medium"); s.need:SetPoint("TOPRIGHT", -16, -14); s.need:SetJustifyH("RIGHT")
  s.ring = s:CreateTexture(nil, "BORDER"); s.ring:SetSize(84, 84); s.ring:SetPoint("TOPLEFT", 8, -30)
  s.icon = s:CreateTexture(nil, "ARTWORK"); s.icon:SetSize(48, 48); s.icon:SetPoint("CENTER", s.ring, "CENTER", 0, 0)
  s.title = text(s, "GameFontNormalLarge", 18, "bold"); s.title:SetPoint("TOPLEFT", 98, -50); s.title:SetWidth(SIDE_W - 112); s.title:SetWordWrap(false)
  s.sub = text(s, "GameFontHighlightSmall", 11); s.sub:SetPoint("TOPLEFT", 98, -74); s.sub:SetWidth(SIDE_W - 112); s.sub:SetWordWrap(false)
  s.line = s:CreateTexture(nil, "ARTWORK"); s.line:SetTexture(WHITE); s.line:SetHeight(1); s.line:SetPoint("TOPLEFT", 14, -114); s.line:SetPoint("TOPRIGHT", -14, -114)
  s.rows = {}
  for i = 1, ROWS do
    local r = CreateFrame("Frame", nil, s); r:SetSize(SIDE_W - 28, 32); r:SetPoint("TOPLEFT", 14, -120 - (i - 1) * 33)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(26, 26); r.icon:SetPoint("LEFT", 0, 0)
    r.gain = text(r, "GameFontHighlightSmall", 11, "medium"); r.gain:SetPoint("RIGHT", 0, 0); r.gain:SetJustifyH("RIGHT")
    r.text = text(r, "GameFontHighlight", 12); r.text:SetPoint("LEFT", 36, 0); r.text:SetMaxLines(2); pcall(r.text.SetSpacing, r.text, 2)
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
      if not self.id then return end
      tipNearCursor(self); GameTooltip:SetHyperlink("item:" .. self.id); GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnMouseUp", function(self)
      if self.rank then picked = self.rank; draw(); return end
      if self.id and IsModifiedClick and IsModifiedClick("CHATLINK") then linkInChat(ns:ItemLinkOrName(self.id)) end
    end)
    s.rows[i] = r
  end
  v:SetScript("OnUpdate", function() shown.seen = GetTime() end)
  return v
end

-- Récompenses du rang, tes meilleures pièces à ce rang, puis ce qui vient aux rangs suivants s'il reste de la place
local function rankRows(r, last)
  local out = {}
  for _, x in ipairs(ns:PvPRewards(r)) do if #out < 3 then out[#out + 1] = { icon = x.icon, text = x.text } end end
  for _, g in ipairs(ns:PvPGear()) do
    if g.rank == r and #out < ROWS then
      local name, q = itemName(g.d.id)
      out[#out + 1] = { icon = itemIcon(g.d.id), text = name, id = g.d.id, color = QCOLOR[q or 1], gain = string.format("+%.0f %%", g.pct) }
    end
  end
  for n = r + 1, math.min(STEPS, last) do
    if #out >= ROWS then break end
    local x = ns:PvPRewards(n)[1]
    if x then out[#out + 1] = { rank = n, text = x.text, gain = FrEn("rang ", "rank ") .. n } end
  end
  return out
end

local info = false
draw = function()
  local v, p = view, info
  if not (v and p) then return end
  local s, a, t = skin(), accent(), ns._Tones()
  local o = progress(p)
  local m, side = v.main, v.side
  m.box:SetColors(t.well, s.border); side.box:SetColors(t.well, s.border)
  -- Médaillon
  v.med:Set(p.rank, p.horde)
  -- Textes
  local over = { p.rank > 0 and FrEn("Rang ", "Rank ") .. p.rank or nil }
  if p.season and p.season > 0 then over[#over + 1] = FrEn("Saison ", "Season ") .. p.season end
  if p.seasonLeft and p.seasonLeft > 0 then over[#over + 1] = FrEn("fin dans ", "ends in ") .. left(p.seasonLeft) end
  v.over:SetText(table.concat(over, "  ·  ")); v.over:SetTextColor(rgb(s.muted))
  v.title:SetText(p.rank > 0 and (p.rankName or "") or "Pas encore de rang"); v.title:SetTextColor(rgb(s.text))
  v.points:SetText(o.top and "Rang maximum atteint" or (o.cur and (int(o.cur) .. " / " .. int(o.max) .. FrEn(" points de rang", " rank points")) or "Points de rang pas encore lus par le jeu"))
  v.points:SetTextColor(rgb(s.muted))
  v.todo:SetText(o.todo and (FrEn("encore ", "") .. int(o.todo) .. FrEn(" avant ", " to ") .. (ns.Tr(ns:PvPRankTitle(o.next, p.horde, true) or ""))) or ""); v.todo:SetTextColor(rgb(GOLD))
  v.bar:Set(o.pct or 0, v.textW, a)
  -- Plafond de la semaine : le jeu limite le rang atteignable
  local wk = ""
  if p.weekRank and p.weekRank > 0 and not o.top then
    local rest = p.weekPoints and p.rankPoints and math.max(0, p.weekPoints - p.rankPoints)
    if (rest and rest == 0) or (not rest and p.rank >= p.weekRank) then
      wk = FrEn("Plafond de la semaine atteint : la suite s'ouvre la semaine prochaine", "Weekly cap reached: the next ranks open next week")
    elseif rest then
      wk = FrEn("Cette semaine : encore ", "This week: ") .. int(rest) .. FrEn(" points possibles, jusqu'au rang ", " more points possible, up to rank ") .. p.weekRank
    end
  end
  v.week:SetText(wk); v.week:SetTextColor(rgb(s.muted))
  for i, x in ipairs({ { int(p.hk), "Victoires honorables" }, { int(p.wHK), "Cette semaine" }, { int(p.honor), "Honneur" } }) do
    local c = v.stats[i]
    c.box:SetColors(t.card, s.border); c.value:SetText(x[1]); c.value:SetTextColor(rgb(s.text)); c.label:SetText(x[2]); c.label:SetTextColor(rgb(s.muted))
  end
  -- Échelle
  v.sep:SetVertexColor(rgb(s.border))
  local span = v.gap * (STEPS - 1)
  local at = p.rank >= 1 and math.min(span, (p.rank - 1 + (o.top and 0 or (o.pct or 0) / 100)) * v.gap) or 0
  v.line:Set(at / span * 100, span, a)
  local last = (p.seasonMax and p.seasonMax > 0) and math.min(STEPS, p.seasonMax) or STEPS -- (dernier rang de la saison)
  local sel = picked or (o.top and p.rank or o.next)
  for r, b in ipairs(v.steps) do
    local got, mine, isNext = r <= p.rank, r == p.rank, r == o.next and not o.top
    local size = mine and 58 or 46
    b.ring:SetSize(size, size); b.icon:SetSize(size * 0.6, size * 0.6)
    local hasRing = ns.PvPArt(b.ring, "RewardRing"); b.ring:SetShown(hasRing)
    ns.PvPBadge(b.icon, r, p.horde)
    b.ring:SetDesaturated(not got and not isNext); b.icon:SetDesaturated(not got and not isNext)
    b.ring:SetAlpha((got or isNext) and 1 or 0.55); b.icon:SetAlpha(got and 1 or (isNext and 0.85 or 0.4))
    b.num:SetText(tostring(r)); b.num:SetTextColor(rgb(mine and GOLD or (got and s.text or (isNext and a or s.muted))))
    local on = r == sel
    b.sel:SetShown(on or b.hover or false)
    if on or b.hover then b.sel:SetColors(on and s.hover or t.card, on and a or s.border) end
    -- Infobulle : rang, points, récompenses
    local tip = { { FrEn("Rang ", "Rank ") .. r .. " · " .. ns.Tr(ns:PvPRankTitle(r, p.horde, true) or ""), 1, 0.82, 0.3 } }
    for _, x in ipairs(ns:PvPRewards(r)) do tip[#tip + 1] = { x.text, 1, 1, 1 } end
    local miss = pointsTo(p, o, r)
    if got then tip[#tip + 1] = { "Débloqué", DONE[1], DONE[2], DONE[3] }
    elseif miss then tip[#tip + 1] = { FrEn("Encore ", "") .. int(miss) .. FrEn(" points de rang", " rank points to go"), 0.75, 0.75, 0.75 } end
    if r > last then tip[#tip + 1] = { "Pas accessible cette saison", 1, 0.55, 0.3 }
    elseif not got and p.weekRank and p.weekRank > 0 and r > p.weekRank then tip[#tip + 1] = { "Pas encore accessible cette semaine", 1, 0.55, 0.3 } end
    b.tip = tip
  end
  -- Rang choisi
  local got = sel <= p.rank
  side.head:SetText(got and "Débloqué" or (sel == o.next and "Prochain rang" or FrEn("Rang ", "Rank ") .. sel)); side.head:SetTextColor(rgb(got and DONE or s.text))
  local miss = not got and sel ~= o.next and pointsTo(p, o, sel) -- (prochain rang : déjà écrit au-dessus de ta barre)
  side.need:SetText(miss and (FrEn("encore ", "") .. int(miss) .. FrEn(" points", " points to go")) or ""); side.need:SetTextColor(rgb(GOLD))
  side.ring:SetShown(ns.PvPArt(side.ring, "RewardRing")); ns.PvPBadge(side.icon, sel, p.horde)
  side.title:SetText(ns:PvPRankTitle(sel, p.horde, true) or ""); side.title:SetTextColor(rgb(s.text))
  side.sub:SetText(FrEn("Rang ", "Rank ") .. sel .. " · " .. int(ns:PvPRankTotal(sel)) .. FrEn(" points de rang au total", " rank points in total")); side.sub:SetTextColor(rgb(s.muted))
  side.line:SetVertexColor(rgb(s.border))
  local L = rankRows(sel, last)
  for i, r in ipairs(side.rows) do
    local x = L[i]
    r:SetShown(x and true or false); r.id, r.rank = x and x.id or false, x and x.rank or false
    if x then
      if x.rank then ns.PvPBadge(r.icon, x.rank, p.horde) else r.icon:SetTexture(x.icon); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
      r.icon:SetAlpha(x.rank and 0.6 or 1)
      r.gain:SetText(x.gain or ""); r.gain:SetTextColor(rgb(x.rank and s.muted or DONE))
      r.text:SetWidth(SIDE_W - 28 - 36 - (x.gain and 56 or 0)); r.text:SetText(x.text); r.text:SetTextColor(rgb(x.color or (x.rank and s.muted or s.text)))
    end
  end
end

function ns._PvpHide()
  if view then view:Hide() end
  if hub.page ~= "pvp" then picked = false end
end

-- Vues : lignes de la liste de gauche, sous « Mon JcJ » (23/12/2026, « retravaille complètement la partie JcJ ») : la page
-- ouvre sur l'essentiel (rang, où jouer, ce qu'il faut réunir) ; les chiffres détaillés ont chacun leur vue.
local SUB = false
local VIEWS = {
  { "bg", "Champs de bataille", "Ability_Warrior_BattleShout", "Lequel rapporte le plus, tes quêtes et ton historique." },
  { "games", "Mes parties", "INV_Misc_PocketWatch_02", "Tes moyennes, tes records, tes dernières parties et tes victoires honorables." },
}
local function openView(v) SUB = v; resetScroll(); ns:ShowHub("pvp") end
function ns._PvpLines()
  local out = {}
  for _, l in ipairs(VIEWS) do
    out[#out + 1] = { key = l[1], name = l[2], icon = "Interface\\Icons\\" .. l[3], solo = true, on = hub.page == "pvp" and SUB == l[1], click = function() openView(l[1]) end }
  end
  return out
end
function ns._PvpHome() openView(false) end
ns._PvpOpen = openView
HX.pageView.pvp = { function() return SUB end, function(v) SUB = v end }

PAGE_FUNCS.pvp = function()
  local p = ns:PvPInfo()
  info = p
  local V
  for _, l in ipairs(VIEWS) do if l[1] == SUB then V = l end end
  hub.pageTitle:SetText(V and "PvP · " .. ns.Tr(V[2]) or "PvP")
  hub.pageSub:SetText(V and V[4] or FrEn("Tu as : ", "You have: ") .. ns.PvPPurse())
  clearToolbar()
  if V then placeList(LIST_TOP)
  else
    if ns._FollowButton then ns._FollowButton(1, "rank", ns.Goals and ns.Goals.nextRank and ns.Goals.nextRank(), true, "pvp", ns.FrEn("Suivre le prochain rang", "Track the next rank")) end
    view = view or build()
    view:Show()
    ns._CallToArms(view)
    -- Au survol du bandeau : dit quand le champ de bataille est déduit de la rotation, pas annoncé par le jeu
    local band = ns._Calls and ns._Calls[view]
    if band and not rawget(band, "sureTip") then
      band.sureTip = true
      band:HookScript("OnEnter", function(self)
        local c = self.c
        if not c then return end
        GameTooltip:AddLine(c.sure and FrEn("Les suivants : d'après la rotation des tables du jeu.", "Next ones: from the rotation in the game's tables.")
          or FrEn("D'après la rotation des tables du jeu, pas encore confirmé par le jeu.", "From the rotation in the game's tables, not confirmed by the game yet."), 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
      end)
    end
    draw()
    local pct = (progress(p).pct or 0) / 100
    view.med:Fill(pct, shown.pct ~= pct or GetTime() - shown.seen > 0.5)
    shown.pct, shown.seen = pct, GetTime()
    placeList(LIST_TOP - CARD_H - 12)
  end

  local list = {}
  local bgs = ns.BGStats and ns:BGStats() or {}
  local noted = ns:ConfortOn("bgStats")
  local function hkRows()
  list[#list + 1] = { header = "Victoires honorables" }
  local head = #list
  local function hkRow(label, icon, hk, honor)
    if not (ns.isNum(hk) or ns.isNum(honor)) then return end
    list[#list + 1] = { title = label, quality = 1, icon = "Interface\\Icons\\" .. icon, noWish = true,
      sub = (ns.isNum(honor) and honor > 0) and ("honneur gagné : " .. int(honor)) or "", right = int(hk), right2 = "victoires" }
  end
  hkRow("Cette session", "Ability_Warrior_Rampage", p.sessHK, p.sessHonor)
  hkRow("Hier", "Ability_DualWield", p.yHK, p.yHonor)
  hkRow("Cette semaine", "INV_BannerPVP_01", p.wHK, p.wHonor)
  hkRow("Semaine dernière", ns.PVP_ICON, p.lwHK, p.lwHonor)
  hkRow("À vie", "INV_Misc_Bone_HumanSkull_01", p.hk)
  if #list == head then list[head] = nil end -- (aucun chiffre lu par le jeu : pas de titre seul)
  end
  local function optionRows()
  if not ns:ConfortOn("bgStats") then
    list[#list + 1] = { title = "Savoir lequel rapporte le plus", quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
      sub = "Clic : noter chaque partie (durée, victoire, honneur, points de rang). Aussi dans Réglages.",
      onClick = function() ns:SetConfort("bgStats", true); ns:RefreshHub("pvp") end }
  elseif #bgs == 0 then
    list[#list + 1] = { title = "Joue une partie : elle sera notée ici", quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
      sub = "Honneur et points de rang gagnés à l'heure, pour chaque champ de bataille." }
  end
  end
  local function capRow()
  -- Honneur près du plafond : au-delà, ce qui est gagné est perdu
  if ns.isNum(p.honor) and ns.isNum(p.honorMax) and p.honor >= p.honorMax * 0.9 then
    list[#list + 1] = { title = ns.Tr(p.honor >= p.honorMax and "Honneur au plafond" or "Honneur presque au plafond"), titleColor = { 1, 0.45, 0.45 }, quality = 1, noWish = true,
      icon = "Interface\\Icons\\INV_Misc_Coin_02", right = int(p.honor) .. " / " .. int(p.honorMax),
      sub = ns.Tr("Au-delà, il est perdu : dépense-le chez les intendants.") }
  end
  end
  local function playedRow()
  if not noted then return end
    local today, week = ns:BGDays()
    if week.n > 0 then
      list[#list + 1] = { title = "Tes parties", quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_PocketWatch_02",
        sub = string.format(ns.Tr("Aujourd'hui : %d (%d gagnées) · Cette semaine : %d (%d gagnées)"), today.n, today.w, week.n, week.w),
        right = int(week.honor) .. " " .. ns.Tr("honneur"), right2 = ns.Tr("cette semaine") }
    end
  end
  -- Quêtes JcJ de la semaine
  local function questRows()
    if not noted then return end
    list[#list + 1] = { header = "Quêtes PvP de la semaine" }
    local head = #list
    local q = ns.BGWeekly and ns:BGWeekly()
    if q then
      local state = q.done and "faite cette semaine" or q.ready and "prête à rendre" or q.taken and "en cours" or "pas encore prise"
      list[#list + 1] = { title = q.title or "Quête de la semaine", quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_Note_02",
        sub = (q.title and ns.Tr("Quête de la semaine") .. " · " or "") .. (q.bg and (q.bg .. " · ") or "") .. ns.Tr(state),
        right = q.honor and ("+" .. int(q.honor) .. " " .. ns.Tr("honneur")) or nil }
    end
    local foh = ns.FieldOfHonor and ns:FieldOfHonor()
    if foh then
      for _, x in ipairs(foh.list) do
        list[#list + 1] = { title = x.title, quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_Note_02",
          sub = ns.Tr("Gadgetzan, Wizzik Dustfizz") .. " · " .. ns.Tr(x.ready and "prête à rendre" or "en cours"), right = ns.Tr("points de rang") }
      end
      if #foh.list == 0 then
        list[#list + 1] = { title = ns.Tr("Quête du Champ d'honneur"), quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_Note_02",
          sub = ns.Tr("Niveau 60, une par semaine chez Wizzik Dustfizz à Gadgetzan : 500 à 750 points de rang. Une semaine manquée se rattrape.")
            .. (foh.done > 0 and (" · " .. string.format(ns.Tr(foh.done > 1 and "%d faites" or "%d faite"), foh.done)) or ""),
          tip = ns.Tr("Quête du Champ d'honneur"), tipLines = { FrEn("Points de rang : guides PvP Wowhead (16/12/2026) et Icy Veins, pas vérifiés en jeu.", "Rank points: Wowhead (2026-12-16) and Icy Veins PvP guides, not checked in game.") } }
      end
    end
    if #list == head then list[head] = nil end
  end
  -- Un champ de bataille par ligne, le plus rentable en haut : victoires, durée d'une partie, file, et ce qu'il
  -- rapporte à l'heure file comprise ; le détail (par partie, par heure) au survol
  local function mins(v) return math.max(1, math.floor(v + 0.5)) .. " min" end
  local function dec(v) return (string.format("%.1f", v):gsub("%.0$", ""):gsub("%.", ns.LANG == "en" and "." or ",")) end
  -- (durée d'une partie d'après le jeu ; rien tant qu'aucune n'a été mesurée)
  local function game(v) return v and (" · " .. string.format(ns.Tr("partie moyenne %s"), mins(v))) or "" end
  local function allRow()
  if #bgs > 1 then
    local n, w, dsum, dn, wsum, wn = 0, 0, 0, 0, 0, 0
    for _, x in ipairs(bgs) do
      n, w = n + x.n, w + x.w
      if x.dur then dsum, dn = dsum + x.dur * x.durN, dn + x.durN end
      if x.waitMin then wsum, wn = wsum + x.waitMin * x.n, wn + x.n end
    end
    list[#list + 1] = { title = ns.Tr("Tous les champs de bataille"), quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_PocketWatch_02",
      sub = string.format(ns.Tr(n > 1 and "%d parties · %.0f %% gagnées" or "%d partie · %.0f %% gagnées"), n, w / n * 100) .. game(dn > 0 and dsum / dn)
        .. (wn > 0 and (" · " .. ns.Tr("file") .. " " .. mins(wsum / wn)) or "") }
  end
  end
  -- only : seulement ce qui vaut cette semaine (la page d'accueil du JcJ)
  local function bgRows(only)
  for _, x in ipairs(bgs) do
    if not only or x.current ~= false then
    local best = (x.bestHonor and x.bestPts) and "le plus rentable" or x.bestHonor and "le plus d'honneur" or x.bestPts and "le plus de points de rang" or nil
    local hq, pq = x.honorHQ or x.honorH, x.ptsHQ or x.ptsH
    local pqGuess = not pq and x.ptsExpH
    pq = pq or x.ptsExpH
    local tip = { ns.Tr("Par partie") .. " :" }
    if x.honorGame then tip[#tip + 1] = "  " .. int(math.floor(x.honorGame + 0.5)) .. " " .. ns.Tr("honneur") end
    if x.ptsGame then tip[#tip + 1] = "  " .. int(math.floor(x.ptsGame + 0.5)) .. " " .. ns.Tr("points de rang") end
    if x.marksGame then tip[#tip + 1] = "  " .. (x.marksGuess and "~" or "") .. dec(x.marksGame) .. " " .. ns.Tr("marques") end
    if x.repGame then tip[#tip + 1] = "  " .. int(math.floor(x.repGame + 0.5)) .. " " .. ns.Tr("réputation") end
    if x.dur then tip[#tip + 1] = "  " .. ns.Tr("durée moyenne") .. " " .. mins(x.dur) end
    if x.waitMin then tip[#tip + 1] = "  " .. ns.Tr("file") .. " " .. mins(x.waitMin) end
    tip[#tip + 1] = ns.Tr("Par heure, file comprise") .. " :"
    if hq then tip[#tip + 1] = "  " .. int(math.floor(hq + 0.5)) .. " " .. ns.Tr("honneur") end
    if pq then tip[#tip + 1] = "  " .. (pqGuess and "~" or "") .. int(math.floor(pq + 0.5)) .. " " .. ns.Tr("points de rang") end
    if x.marksHQ then tip[#tip + 1] = "  " .. dec(x.marksHQ) .. " " .. ns.Tr("marques") end
    if not x.waitMin then tip[#tip + 1] = ns.Tr("Temps de file pas encore noté : compté sans file.") end
    tip[#tip + 1] = x.map == 30 and ns.Tr("La vallée d'Alterac ne rapporte aucun point de rang.")
      or (function()
        local g = ns.BGGamePoints()
        local win, loss = g[x.call and "wc" or "w"], g[x.call and "lc" or "l"]
        return string.format(FrEn("Points de rang attendus : %d par partie (%s par victoire, %s par défaite).", "Expected rank points: %d a game (%s a win, %s a loss)."),
          math.floor(x.ptsExp + 0.5), win and tostring(win) or "?", loss and tostring(loss) or "?")
      end)()
    if x.marksGuess then tip[#tip + 1] = ns.Tr("Marques pas encore lues : 3 par victoire, 1 par défaite.") end
    if x.weeklyHonor then tip[#tip + 1] = ns.Tr("Quête de la semaine comptée dans l'honneur.") end
    -- (d'où viennent ces règles, en dernier : seul le gain d'une victoire a été vu dans une partie notée)
    local rule = "|cff9d9d9d" .. (x.map == 30 and FrEn("Règle : guide PvP Wowhead du 16/12/2026, pas vérifiée en jeu.", "Rule: Wowhead PvP guide of 2026-12-16, not checked in game.")
      or FrEn("Points de rang : relevés sur les parties notées ; « ? » : pas encore vu.", "Rank points: read from recorded games; “?”: not seen yet.")) .. "|r"
    if x.call then tip[#tip + 1] = FrEn("Parties jouées pendant l'appel aux armes : plus d'honneur, de réputation et de points de rang.", "Games played during the call to arms: more honor, reputation and rank points.")
    elseif x.callWeek then tip[#tip + 1] = ns.Tr("Appel aux armes cette semaine : pas encore de partie notée pendant l'appel, chiffres des parties ordinaires.") end
    tip[#tip + 1] = rule
    local tag = x.call and ("  |cffffd100" .. ns.FrEn("pendant l'appel aux armes", "during the call to arms") .. "|r") or (x.callWeek and ("  |cff9a9a9a" .. ns.FrEn("parties ordinaires", "regular games") .. "|r")) or ""
    -- (page d'accueil, colonne étroite : une seule étiquette dans le titre, l'autre en tête de la deuxième ligne)
    local lead = ""
    if only and best and tag ~= "" then
      lead = "|cff40ff40" .. ns.Tr(best) .. "|r · "
      best = nil
    end
    list[#list + 1] = { title = x.name .. tag .. (best and ("  |cff40ff40" .. ns.Tr(best) .. "|r") or ""), quality = 1, noWish = true,
      titleColor = not x.current and { 0.6, 0.6, 0.6 } or nil,
      icon = "Interface\\Icons\\INV_BannerPVP_0" .. (p.horde and "1" or "2"), art = BG_ART[x.map], artFmt = BG_FMT[x.map],
      sub = lead .. string.format(ns.Tr("%.0f %% gagnées (%d/%d)"), x.winPct, x.w, x.known or x.n) .. (x.dur and " · " .. ns.BGLengthText(x.map, x.dur, x.call or false) or "")
        .. " · " .. ns.Tr("file") .. " " .. (x.waitMin and mins(x.waitMin) or "—")
        .. (not only and x.marksGame and x.marksGame > 0 and (" · " .. (x.marksGuess and "~" or "") .. dec(x.marksGame) .. " " .. (x.marksGame <= 1 and ns.FrEn("marque/partie", "mark/game") or ns.Tr("marques/partie"))) or ""), -- (« 1 marques/partie », capture du 29/12/2026)
      right = hq and (int(math.floor(hq + 0.5)) .. " " .. ns.Tr("honneur/h")) or "—",
      right2 = pq and ((pqGuess and "~" or "") .. int(math.floor(pq + 0.5)) .. " " .. ns.Tr("points/h")) or nil,
      tip = x.name, tipLines = tip }
    end
  end
  end
  local function alteracRows()
  -- Quêtes de la vallée d'Alterac : l'étape où tu en es de chaque suite, ce qui est fini regroupé (AlteracQuetes.lua)
  local av = ns.AlteracQuests and ns.AlteracQuests(p.horde and "H" or "A")
  if av and (#av.rows > 0 or #av.done > 0) then
    list[#list + 1] = { header = ns.Tr("Quêtes de la vallée d'Alterac") }
    local STATE = { log = "dans ton journal", ok = "à prendre", low = "niveau %d" }
    for _, r in ipairs(av.rows) do
      local parts = {}
      if r.step then parts[#parts + 1] = string.format(ns.Tr("étape %d sur %d"), r.step, r.steps) end
      if r.npc then parts[#parts + 1] = r.npc end
      local tip = {}
      if r.obj then tip[#tip + 1] = r.obj end
      list[#list + 1] = { title = r.name, quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_Note_02",
        titleColor = r.state == "low" and { 0.6, 0.6, 0.6 } or nil,
        sub = #parts > 0 and table.concat(parts, " · ") or (r.obj or ""),
        right = r.state == "low" and string.format(ns.Tr(STATE.low), r.req) or ns.Tr(STATE[r.state]),
        tip = r.name, tipLines = #tip > 0 and tip or nil }
    end
    if #av.done > 0 then
      list[#list + 1] = { title = string.format(ns.Tr(#av.done > 1 and "%d quêtes ou suites finies" or "%d quête ou suite finie"), #av.done),
        quality = 1, noWish = true, icon = "Interface\\RaidFrame\\ReadyCheck-Ready", titleColor = DONE,
        sub = table.concat(av.done, " · "), tip = ns.Tr("Quêtes de la vallée d'Alterac"), tipLines = av.done }
    end
  end
  end
  local function lifeRows()
  -- Depuis toujours, d'après le jeu (19/12/2026 : « historique d'avant ? et pareil pour les autres champs de bataille ? ») :
  -- ses statistiques comptent toutes tes parties, même avant l'addon et sans l'option des parties notées
  local BG_NAMES = { [529] = "Bassin d'Arathi", [489] = "Goulet des Chanteguerres", [30] = "Vallée d'Alterac", [2997] = "Îles des Sombrelances" }
  local lived = {}
  for _, map in ipairs(ns.BG_LIFE_MAPS or {}) do
    local L = ns.BGLifetime and ns.BGLifetime(map)
    if L then lived[#lived + 1] = { map = map, L = L } end
  end
  table.sort(lived, function(a, b) return a.L.n > b.L.n end)
  if #lived > 0 then
    list[#list + 1] = { header = ns.Tr("Depuis toujours") }
    for _, e in ipairs(lived) do
      local L = e.L
      list[#list + 1] = { title = ns.Tr(BG_NAMES[e.map]), quality = 1, noWish = true, icon = "Interface\\Icons\\INV_BannerPVP_0" .. (p.horde and "1" or "2"),
        art = BG_ART[e.map], artFmt = BG_FMT[e.map],
        sub = string.format(ns.Tr(L.n > 1 and "%d parties" or "%d partie"), L.n) .. " · " .. string.format(ns.Tr("%.0f %% gagnées"), L.w / L.n * 100)
          .. " · " .. int(L.hk) .. " " .. ns.Tr("victoires honorables") .. " · " .. int(L.kb) .. " " .. ns.Tr("coups fatals"),
        right = int(L.w) .. " / " .. int(L.n), right2 = ns.FrEn("victoires", "wins") }
    end
  end
  end
  local function numberRows()
  -- Tes chiffres de partie (tableau des scores, noté à la fin de chaque partie)
  local avg, rec, last
  if ns.BGMine then avg, rec, last = ns:BGMine() end
  if avg then
    list[#list + 1] = { header = ns.Tr("Tes chiffres de partie") }
    local function n1(v) return string.format("%.1f", v):gsub("%.0$", ""):gsub("%.", ns.LANG == "en" and "." or ",") end
    list[#list + 1] = { title = ns.Tr("Ta moyenne par partie"), quality = 1, noWish = true, icon = "Interface\\Icons\\Ability_DualWield",
      sub = string.format(ns.Tr("%s coups fatals · %s victoires honorables · %s morts"), n1(avg.kb), n1(avg.hk), n1(avg.deaths)),
      right = int(math.floor(avg.dmg + 0.5)), right2 = ns.Tr("dégâts") .. (avg.heal >= 1 and (" · " .. int(math.floor(avg.heal + 0.5)) .. " " .. ns.Tr("soins")) or "") }
    -- (court sur la ligne ; où et quand, au survol)
    local parts, tip = {}, {}
    local NAMES = { kb = "coups fatals", hk = "victoires honorables", dmg = "dégâts", heal = "soins" }
    for _, k in ipairs({ "kb", "hk", "dmg", "heal" }) do
      local b = rec[k]
      if b then
        parts[#parts + 1] = int(b.v) .. " " .. ns.Tr(NAMES[k])
        tip[#tip + 1] = int(b.v) .. " " .. ns.Tr(NAMES[k]) .. " : " .. (b.map or "?") .. (b.t and (" · " .. ns.Date("%d/%m", b.t)) or "")
      end
    end
    if #parts > 0 then
      list[#list + 1] = { title = ns.Tr("Tes records"), quality = 1, noWish = true, icon = "Interface\\Icons\\INV_BannerPVP_01",
        sub = table.concat(parts, " · "), tip = ns.Tr("Tes records"), tipLines = tip }
    end
    local titled = false
    for i = 1, math.min(10, #(last or {})) do
      local g = last[i]
      if not titled and (g.kb or g.dmg) then titled = true; list[#list + 1] = { header = ns.FrEn("Tes dernières parties", "Your latest games") } end
      if g.kb or g.dmg then
        local nm = (ns.db.bgStats[ns.charKey].maps[g.map] or {}).name or ns.Tr("Champ de bataille")
        list[#list + 1] = { title = nm, quality = 1, noWish = true, icon = "Interface\\Icons\\INV_BannerPVP_0" .. (p.horde and "1" or "2"), art = BG_ART[g.map], artFmt = BG_FMT[g.map],
          titleColor = g.won and { 0.4, 1, 0.4 } or g.won == false and { 1, 0.45, 0.45 } or nil,
          sub = (g.won and ns.Tr("gagnée") or g.won == false and ns.Tr("perdue") or ns.FrEn("quittée avant la fin", "left before the end")) .. " · " .. ns.Date("%d/%m %H:%M", g.t) .. " · "
            .. ns.N(g.kb or 0, ns.FrEn("coup fatal", "killing blow"), ns.FrEn("coups fatals", "killing blows")) .. " · " .. ns.N(g.deaths or 0, ns.FrEn("mort", "death"), ns.FrEn("morts", "deaths")),
          right = g.honor and ("+" .. int(g.honor) .. " " .. ns.FrEn("honneur", "honor")) or "", right2 = g.dmg and (int(g.dmg) .. " " .. ns.Tr("dégâts")) or nil }
      end
    end
  end
  end
  local function repRows()
  list[#list + 1] = { header = "Réputations des champs de bataille" }
  for _, r in ipairs(p.reps) do
    list[#list + 1] = { title = r.name, quality = 1, icon = "Interface\\Icons\\INV_BannerPVP_0" .. (p.horde and "1" or "2"), noWish = true,
      sub = (ns.FactionName and ns.FactionName(r.id)) or "", right = r.label or "inconnue" }
  end
  end
  local function gearRows()
  -- Tes pièces JcJ : la meilleure de chaque emplacement, dans l'ordre des rangs
  local gear, seen = {}, {}
  for _, g in ipairs(ns:PvPGear()) do
    local slot = g.d.loc
    if not seen[slot] or g.gain > gear[seen[slot]].gain then
      if seen[slot] then gear[seen[slot]] = g else gear[#gear + 1] = g; seen[slot] = #gear end
    end
  end
  table.sort(gear, function(x, y) if x.rank ~= y.rank then return x.rank < y.rank end return x.gain > y.gain end)
  if #gear > 0 then
    list[#list + 1] = { header = "Pièces PvP pour toi", count = #gear, col = 2 }
    for _, g in ipairs(gear) do
      local ok = g.rank <= p.rank
      -- (pièce portée plus tard : le niveau qu'il faut, à la place de « à ta portée »)
      local lvl, req = UnitLevel("player"), g.d.req
      local low = ns.isNum(lvl) and lvl > 0 and ns.isNum(req) and req > lvl
      list[#list + 1] = { id = g.d.id, col = 2, sub = FrEn("Rang ", "Rank ") .. g.rank .. (low and FrEn(" · niveau ", " · level ") .. req or ok and (ns.PvPCanBuy(g.d) and FrEn(" · à ta portée", " · within reach") or FrEn(" · rang atteint", " · rank reached")) or ""),
        right = string.format("+%.1f", g.gain), rightColor = { 0.12, 1, 0.2 }, right2 = string.format("+%.0f %%", g.pct) }
    end
  end
  end

  if SUB == "bg" then
    list[#list + 1] = { header = "Champs de bataille" }
    optionRows(); allRow(); bgRows(); questRows(); alteracRows(); lifeRows(); repRows()
  elseif SUB == "games" then
    list[#list + 1] = { header = "En bref" }
    optionRows(); playedRow(); allRow(); numberRows(); hkRows()
  else
    -- À gauche : où jouer cette semaine ; à droite : ce qu'il faut réunir, puis tes meilleures pièces
    capRow()
    list[#list + 1] = { header = "Champs de bataille" }
    optionRows(); bgRows(true); questRows()
    local other = ns:PlanForKey() and true or false
    local w = ns.PvPWantOf(ns:HubWishlist(), other)
    list[#list + 1] = { header = FrEn("À réunir", "To gather"), count = #w.list > 0 and #w.list or nil, col = 2 }
    local coins = ns._WantRows(w, other, 2)
    for _, r in ipairs(coins) do r.onClick = function() ns._ShopOpen("goal") end; list[#list + 1] = r end
    if #coins == 0 then
      list[#list + 1] = { key = "goal", quality = 1, noWish = true, col = 2, icon = "Interface\\Icons\\INV_Misc_Note_02",
        title = #w.list > 0 and FrEn("Rien à réunir", "Nothing left to gather") or FrEn("Choisis tes récompenses", "Pick your rewards"),
        sub = #w.list > 0 and FrEn("Tu as déjà tout ce que tu veux.", "You already have everything you want.") or FrEn("Honneur et marques à réunir s'additionneront ici.", "The honor and marks you need will add up here."),
        onClick = function() ns._ShopOpen("goal") end }
    end
    gearRows()
  end
  showRows(list, "Aucune donnée PvP : ouvre l'onglet PvP du personnage une fois.")
end

-- Page ouverte : la fiche suit tes points (au plus une fois par demi-seconde)
local wait = false
local ev = CreateFrame("Frame")
for _, e in ipairs({ "UPDATE_FACTION", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "PLAYER_PVP_KILLS_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function()
  if wait or not (hub and view and hub:IsShown() and hub.page == "pvp") then return end
  wait = true
  C_Timer.After(0.5, function()
    wait = false
    if not (hub:IsShown() and hub.page == "pvp") then return end
    info = ns:PvPInfo(); draw()
    local pct = (progress(info).pct or 0) / 100
    if pct ~= shown.pct then view.med:Fill(pct, false); shown.pct = pct end
  end)
end)
ns._Pvp = { view = function() return view end, pick = function(r) picked = r; draw() end }
end)
