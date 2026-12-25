-- FORGEVER — Guilde : page « Classement JcJ » (données : ns:GuildPvP, Pvp.lua)
-- Le podium des trois premiers, en 3D dans le décor des champs de bataille du jeu ; la course de chacun vers le rang 14 ;
-- les trophées, qui changent de mains chaque semaine ; à droite, ta place et tout le classement.
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module JcJ : la table partagée de FORGEVER, Data.lua)
-- Classements › Classement JcJ, après la vitesse des donjons (page du bouton, toujours là)
if ns.AddGuildView then ns.AddGuildView("g:speed", { "g:pvp", "Classement JcJ", "Interface\\Icons\\INV_BannerPVP_01", desc = "Podium, course aux rangs et trophées de la semaine" }) end
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GUILD_TABS, Figure = ns._GuildTabs, ns._GuildFigure
if not (GUILD_TABS and Figure) then return end
local FrEn, openSheet = ns.FrEn, ns._GuildOpenSheet
local GOLD, GREEN, RED = { 1, 0.82, 0.3 }, { 0.35, 1, 0.45 }, { 1, 0.45, 0.4 }
local MEDAL = { { 1, 0.80, 0.28 }, { 0.80, 0.84, 0.90 }, { 0.84, 0.54, 0.30 } } -- or, argent, bronze
local STAGE_H, RACE_H, GAP, SIDE_W, STEPS = 262, 160, 12, 340, 14
local MAIN_W = BODY_W - SIDE_W - GAP
local PAGE_H, TROPHY_H, LIST_H, ROWS, ROW_H
local ME_H = 116
-- La liste prend toute la hauteur : autant de lignes entières que possible, étirées pour finir au bord
-- (fenêtre plus basse que celle de départ : la page garde sa forme, en plus petit)
local MIN_PAGE = 590
local FIG = 104 -- largeur d'un personnage du podium (voir placeCell, HubGuilde.lua)
local function measure()
  PAGE_H = math.max(MIN_PAGE, BODY_H + LIST_TOP - 2)
  -- Trophées : jamais plus hauts que leurs trois lignes ; la place en plus va au podium, dont les personnages grandissent
  -- (23/12/2026 : quatre grands cadres presque vides)
  local room = PAGE_H - RACE_H - 2 * GAP
  STAGE_H = math.max(262, math.min(400, room - 112))
  TROPHY_H = room - STAGE_H
  FIG = math.floor(104 * (1 + (STAGE_H - 262) / 262 * 0.75))
  LIST_H = PAGE_H - ME_H - GAP - 34 - 6
  ROWS = math.max(1, math.floor(LIST_H / 36.5))
  ROW_H = LIST_H / ROWS
end
measure()

local int, ordinal = ns.NumOrDash, ns.Ordinal -- (Commun.lua)
local function points(n) return int(n) .. FrEn(n > 1 and " points" or " point", n == 1 and " point" or " points") end
local function kills(n) return int(n) .. FrEn(n > 1 and " victoires" or " victoire", n == 1 and " kill" or " kills") end
local function horde() return UnitFactionGroup ~= nil and UnitFactionGroup("player") == "Horde" end
local atlas = ns.GameArt -- (dessin du jeu s'il existe dans ce client ; sinon rien : la page reste belle sans lui)
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local function rankText(x)
  if x.unsure then return "Rang pas encore reçu" end
  if x.rank < 1 then return FrEn("Sans rang", "No rank") end
  return FrEn("Rang ", "Rank ") .. x.rank .. " · " .. ns.Tr(ns:PvPRankTitle(x.rank, horde()) or "")
end

-- Infobulle d'un membre, la même partout sur la page
local function memberTip(owner, x)
  tipNearCursor(owner)
  local c = classColor(x.class)
  GameTooltip:AddLine(ns.ShortName(x.name), c[1], c[2], c[3])
  ns.TrAdd(GameTooltip, rankText(x), 1, 0.82, 0.3)
  if x.known then ns.TrAdd(GameTooltip, int(x.points) .. FrEn(" points de rang", " rank points"), 1, 1, 1)
  else ns.TrAdd(GameTooltip, "Ses points s'afficheront quand son addon sera à jour.", 0.62, 0.62, 0.66, true) end
  if x.gain or x.wHK then
    ns.TrAdd(GameTooltip, FrEn("Cette semaine : ", "This week: ") .. (x.gain and ("+" .. points(x.gain)) or "")
      .. ((x.gain and x.wHK) and " · " or "") .. (x.wHK and kills(x.wHK) or ""), 1, 1, 1)
  end
  ns.TrAdd(GameTooltip, FrEn("Victoires honorables : ", "Honorable kills: ") .. int(x.hk), 0.75, 0.75, 0.8)
  if not x.world then ns.TrAdd(GameTooltip, "Clic : sa fiche", 0.55, 0.55, 0.6) end -- (hors de la guilde : pas de fiche)
  GameTooltip:Show()
end
-- Un bouton qui représente un membre (b.x)
local function memberButton(b)
  b.x, b.hl = false, false
  b:SetScript("OnEnter", function(self)
    if self.hl then self.hl:SetColor(rgb(skin().hover)); self.hl:SetShown(true) end
    if self.x then memberTip(self, self.x) end
  end)
  b:SetScript("OnLeave", function(self) if self.hl then self.hl:SetShown(false) end; GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self) if self.x and not self.x.world then GameTooltip:Hide(); openSheet(self.x.name) end end)
  return b
end

---------------------------------------------------------------------------
-- Le podium
---------------------------------------------------------------------------
local STEP_W, STEP_H = 258, { 94, 79, 66 } -- marches
local MEDAL_ART = { "challenges-medal-gold", "challenges-medal-silver", "challenges-medal-bronze" }
local function buildStage(f)
  local s = CreateFrame("Frame", nil, f); s:SetSize(MAIN_W, STAGE_H); s:SetPoint("TOPLEFT")
  s.box = box(s, "BACKGROUND", 8)
  -- Décor : le fond du tableau de fin de bataille du jeu, coupé aux bords de la scène
  local clip = CreateFrame("Frame", nil, s); clip:SetPoint("TOPLEFT", 1, -1); clip:SetPoint("BOTTOMRIGHT", -1, 1)
  if clip.SetClipsChildren then pcall(clip.SetClipsChildren, clip, true) end
  s.clip = clip
  s.bg = clip:CreateTexture(nil, "BACKGROUND", nil, 2); s.bg:SetSize(MAIN_W, MAIN_W * 602 / 1022); s.bg:SetPoint("TOP", 0, 74)
  s.dark = fade(clip, "BACKGROUND", 3, "up"); s.dark:SetPoint("BOTTOMLEFT"); s.dark:SetPoint("BOTTOMRIGHT"); s.dark:SetHeight(STAGE_H * 0.7)
  s.dark:SetVertexColor(0, 0, 0, 0.75)
  s.top = fade(clip, "BACKGROUND", 3, "down"); s.top:SetPoint("TOPLEFT"); s.top:SetPoint("TOPRIGHT"); s.top:SetHeight(70)
  s.top:SetVertexColor(0, 0, 0, 0.55)
  s.glow = clip:CreateTexture(nil, "BACKGROUND", nil, 4); s.glow:SetTexture(MEDIA .. "glow"); s.glow:SetSize(430, 330)
  s.glow:SetPoint("CENTER", clip, "BOTTOM", 0, STEP_H[1] + 70); s.glow:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.30)
  -- (sans ce décor dans le client : le grand emblème du camp, en filigrane)
  s.camp = clip:CreateTexture(nil, "BACKGROUND", nil, 3); s.camp:SetSize(236, 236); s.camp:SetPoint("CENTER", clip, "TOP", 0, -92); s.camp:SetAlpha(0.22)
  s.crest = clip:CreateTexture(nil, "BACKGROUND", nil, 5); s.crest:SetSize(250, 72); s.crest:SetPoint("TOP", 0, -2)
  s.cells = {}
  for i = 1, 3 do
    local h, cx = STEP_H[i], MAIN_W / 2 + ({ 0, -1, 1 })[i] * (STEP_W + 8)
    local c = memberButton(CreateFrame("Button", nil, clip))
    c:SetFrameLevel((clip:GetFrameLevel() or 1) + 2)
    c:SetSize(STEP_W, h + FIG * 1.5); c:SetPoint("BOTTOM", clip, "BOTTOMLEFT", cx - 1, 0)
    -- Personnage, pieds sur la marche ; le socle passe devant le bas de sa scène
    c.shade = c:CreateTexture(nil, "ARTWORK", nil, 1); c.shade:SetSize(150, 46); c.shade:SetPoint("CENTER", c, "BOTTOM", 0, h + 3)
    c.ms = ns.NewModelScene(c, function() if c.x and not c.x.world then GameTooltip:Hide(); openSheet(c.x.name) end end) or false
    c.actor, c.dressKey, c.mode = false, false, false
    if c.ms then
      ns.NoSceneZoom(c.ms)
      c.ms:SetFrameLevel(c:GetFrameLevel() + 1)
      pcall(c.ms.HookScript, c.ms, "OnEnter", function() if c.x then memberTip(c, c.x) end end)
      pcall(c.ms.HookScript, c.ms, "OnLeave", function() GameTooltip:Hide() end)
      local k, mh = ns.WidenScene(c.ms, 2.4), FIG * 2.4
      c.ms.wide = k
      c.ms:SetSize(FIG * k, mh * k); c.ms:SetPoint("CENTER", c, "BOTTOM", 0, h + 2 + mh * 0.3)
      pcall(c.ms.SetHitRectInsets, c.ms, FIG * (k - 1) / 2, FIG * (k - 1) / 2, mh * (k - 1) / 2 + mh * 0.16, mh * (k - 1) / 2 + mh * 0.2)
    end
    c.face = c:CreateTexture(nil, "ARTWORK", nil, 2); c.face:SetSize(84, 84); c.face:SetPoint("BOTTOM", 0, h + 14)
    c.badge = c:CreateTexture(nil, "ARTWORK", nil, 3); c.badge:SetSize(28, 28); c.badge:SetPoint("BOTTOMRIGHT", c.face, "BOTTOMRIGHT", 6, -6)
    -- Marche
    local p = CreateFrame("Frame", nil, c); p:SetSize(STEP_W, h); p:SetPoint("BOTTOM"); p:SetFrameLevel(c:GetFrameLevel() + 4)
    p.bg = p:CreateTexture(nil, "BACKGROUND"); p.bg:SetAllPoints(); p.bg:SetTexture(WHITE); p.bg:SetVertexColor(0.07, 0.07, 0.085, 0.96)
    p.light = fade(p, "BORDER", 0, "down"); p.light:SetPoint("TOPLEFT"); p.light:SetPoint("TOPRIGHT"); p.light:SetHeight(h * 0.8)
    p.light:SetVertexColor(MEDAL[i][1], MEDAL[i][2], MEDAL[i][3], 0.22)
    p.edge = p:CreateTexture(nil, "ARTWORK"); p.edge:SetTexture(WHITE); p.edge:SetHeight(3); p.edge:SetPoint("TOPLEFT"); p.edge:SetPoint("TOPRIGHT")
    p.edge:SetVertexColor(MEDAL[i][1], MEDAL[i][2], MEDAL[i][3], 1)
    local ms, top = ({ 60, 54, 48 })[i], ({ 22, 15, 7 })[i]
    p.medal = p:CreateTexture(nil, "ARTWORK"); p.medal:SetSize(ms, ms); p.medal:SetPoint("CENTER", p, "LEFT", 36, -1)
    -- (sans la médaille du jeu : une pièce frappée du numéro)
    p.coin = p:CreateTexture(nil, "ARTWORK", nil, 1); p.coin:SetTexture(MEDIA .. "circle"); p.coin:SetSize(ms * 0.78, ms * 0.78); p.coin:SetPoint("CENTER", p.medal)
    p.coinIn = p:CreateTexture(nil, "ARTWORK", nil, 2); p.coinIn:SetTexture(MEDIA .. "circle"); p.coinIn:SetSize(ms * 0.78 - 5, ms * 0.78 - 5); p.coinIn:SetPoint("CENTER", p.medal)
    p.num = text(p, "GameFontNormalLarge", ({ 22, 20, 18 })[i], "bold"); p.num:SetPoint("CENTER", p.medal, "CENTER", 0, 0); p.num:SetJustifyH("CENTER")
    -- Le nom a toute la largeur ; l'insigne du rang est en dessous, à droite du titre et des points
    p.rank = p:CreateTexture(nil, "ARTWORK"); p.rank:SetSize(36, 36); p.rank:SetPoint("TOPRIGHT", -10, -top - 15)
    c.textW = STEP_W - 72 - 8
    p.name = text(p, "GameFontNormal", i == 1 and 15 or 14, "bold"); p.name:SetPoint("TOPLEFT", 72, -top)
    p.name:SetWidth(c.textW); p.name:SetWordWrap(false)
    p.title = text(p, "GameFontHighlightSmall", 11); p.title:SetPoint("TOPLEFT", p.name, "BOTTOMLEFT", 0, -3); p.title:SetWidth(c.textW - 42); p.title:SetWordWrap(false)
    p.pts = text(p, "GameFontHighlightSmall", 12, "medium"); p.pts:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -3); p.pts:SetWidth(c.textW - 42); p.pts:SetWordWrap(false)
    c.p = p
    s.cells[i] = c
  end
  return s
end
local function drawStage(s, list)
  local S, t, H = skin(), ns._Tones(), horde()
  s.box:SetColors(t.well, S.border)
  local side = H and "horde" or "alliance"
  local decor = atlas(s.bg, "scoreboard-background-warfronts-" .. side)
  s.camp:SetShown(not decor); if not decor then ns.PvPBadge(s.camp, 0, H) end
  atlas(s.crest, "scoreboard-" .. side .. "-header")
  for i, c in ipairs(s.cells) do
    local x, p = list[i], c.p
    -- (la première marche attend une vraie victoire)
    if x and x.points <= 0 and x.hk <= 0 then x = nil end
    c.x = x or false
    local medal = atlas(p.medal, MEDAL_ART[i])
    p.medal:SetDesaturated(not x); p.medal:SetAlpha(x and 1 or 0.35)
    p.num:SetText(medal and "" or tostring(i)); p.num:SetTextColor(rgb(x and MEDAL[i] or S.muted))
    p.coin:SetShown(not medal); p.coin:SetVertexColor(MEDAL[i][1], MEDAL[i][2], MEDAL[i][3], x and 1 or 0.35)
    p.coinIn:SetShown(not medal); p.coinIn:SetVertexColor(MEDAL[i][1] * 0.20, MEDAL[i][2] * 0.20, MEDAL[i][3] * 0.20, 1)
    p.rank:SetShown(x and true or false)
    atlas(c.shade, "scoreboard-charactermodels-shadow")
    if x then
      local cc = classColor(x.class)
      Figure.fit(p.name, ns.ShortName(x.name), c.textW); p.name:SetTextColor(cc[1], cc[2], cc[3])
      p.title:SetText(x.rank > 0 and (ns:PvPRankTitle(x.rank, H) or "") or x.unsure and "Rang pas encore reçu" or "Sans rang"); p.title:SetTextColor(0.86, 0.86, 0.9)
      p.pts:SetText(x.known and points(x.points) or kills(x.hk)); p.pts:SetTextColor(rgb(GOLD))
      ns.PvPBadge(p.rank, x.rank, H)
      local mode, unit, raceID = Figure.mode(x.name, x.rec)
      if mode ~= "portrait" and not (c.ms and Figure.dress(c, x.name, x.rec, mode, unit, raceID)) then mode = "portrait" end
      -- (modèle du jeu pas encore vérifié : le portrait reste devant en attendant, comme sur la page Aperçu)
      local face = mode == "portrait" or (mode == "figure" and not Figure.proven())
      c.mode = mode
      if c.ms then c.ms:SetShown(mode ~= "portrait"); c.ms:SetAlpha(face and 0 or 1) end
      if face then
        local a = Figure.face(x.rec)
        local shown = a and pcall(c.face.SetAtlas, c.face, a)
        if not shown then c.face:SetTexture(classIcon(x.class)); c.face:SetTexCoord(0, 1, 0, 1) end
        c.badge:SetTexture(classIcon(x.class)); c.badge:SetShown(shown and true or false)
      else c.badge:Hide() end
      c.face:SetShown(face)
    else
      c.shade:Hide()
      p.name:SetText("Place à prendre"); p.name:SetTextColor(rgb(S.muted)); p.title:SetText(""); p.pts:SetText("")
      c.mode, c.actor, c.dressKey = false, false, false
      if c.ms then c.ms:Hide() end
      c.face:Hide(); c.badge:Hide()
    end
  end
end

---------------------------------------------------------------------------
-- La course au rang 14 : le chemin monte, chaque rang est une étape
---------------------------------------------------------------------------
local PAD_X, RISE, BASE, DOTS, TOK, LIFT = 34, 34, 38, 4, 22, 30
local function pathX(v) return PAD_X + v / STEPS * (MAIN_W - 2 * PAD_X) end   -- v : rang, avec sa fraction (4,3)
local function pathY(v) return BASE + (v / STEPS) ^ 1.4 * RISE end
-- Où en est un membre sur le chemin : son rang et la part du suivant
local function progressOf(x)
  if x.rank >= STEPS then return STEPS end
  local base, next = ns:PvPRankTotal(x.rank), ns:PvPRankTotal(x.rank + 1)
  return x.rank + (next > base and math.max(0, math.min(0.98, (x.points - base) / (next - base))) or 0)
end
-- Étages de jetons qui tiennent au-dessus du chemin (à gauche, le titre prend le haut du cadre)
local function levelsAt(v)
  local top = pathX(v) < 400 and RACE_H - 30 or RACE_H - 4
  return math.max(1, math.floor((top - pathY(v) - LIFT - TOK / 2 - 12) / (TOK + 3)) + 1)
end
-- Jetons côte à côte sur plusieurs étages : le premier servi au plus près du chemin ; ceux qui ne tiennent pas sont comptés
-- sur le jeton du dernier étage (more)
local function stack(list)
  local rows, out = {}, {}
  for _, x in ipairs(list) do
    local px, placed, near = pathX(x.v), false, nil
    for l = 1, levelsAt(x.v) do
      local free = true
      rows[l] = rows[l] or {}
      for _, o in ipairs(rows[l]) do if math.abs(o.px - px) < TOK + 5 then free = false; near = o break end end
      if free then
        local o = { x = x, px = px, level = l, more = {} }
        rows[l][#rows[l] + 1] = o; out[#out + 1] = o; placed = true
        break
      end
    end
    if not placed and near then near.more[#near.more + 1] = x end
  end
  return out
end
local function token(r, i)
  if r.tokens[i] then return r.tokens[i] end
  local b = memberButton(CreateFrame("Button", nil, r))
  b:SetSize(TOK + 4, TOK + 4); b:SetFrameLevel((r:GetFrameLevel() or 1) + 4)
  b.glow = b:CreateTexture(nil, "BACKGROUND", nil, 0); b.glow:SetTexture(MEDIA .. "glow"); b.glow:SetSize(64, 64); b.glow:SetPoint("CENTER")
  b.ring = b:CreateTexture(nil, "BACKGROUND", nil, 1); b.ring:SetTexture(MEDIA .. "circle"); b.ring:SetAllPoints()
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(TOK, TOK); b.icon:SetPoint("CENTER"); pcall(b.icon.SetMask, b.icon, ROUND)
  b.more = text(b, "GameFontHighlightSmall", 10, "bold"); b.more:SetPoint("BOTTOM", b, "TOP", 0, 0); b.more:SetJustifyH("CENTER")
  b.goal, b.level, b.o = 0, 1, false
  b:SetScript("OnEnter", function(self)
    if not self.x then return end
    memberTip(self, self.x)
    for k, x in ipairs(self.o.more) do
      if k > 12 then break end
      if k == 1 then GameTooltip:AddLine(" "); ns.TrAdd(GameTooltip, "Au même endroit :", 1, 0.82, 0.3) end
      local c = classColor(x.class); GameTooltip:AddLine(ns.ShortName(x.name), c[1], c[2], c[3])
    end
    GameTooltip:Show()
  end)
  r.tokens[i] = b
  return b
end
local function buildRace(f)
  local r = CreateFrame("Frame", nil, f); r:SetSize(MAIN_W, RACE_H); r:SetPoint("TOPLEFT", 0, -STAGE_H - GAP)
  r.box = box(r, "BACKGROUND", 8)
  r.head = text(r, "GameFontNormal", 13, "bold"); r.head:SetPoint("TOPLEFT", 14, -11)
  r.cap = text(r, "GameFontHighlightSmall", 11); r.cap:SetPoint("LEFT", r.head, "RIGHT", 12, 0)
  r.dots, r.marks, r.tokens = {}, {}, {}
  for k = 1, STEPS * (DOTS + 1) do
    if k % (DOTS + 1) ~= 0 then
      local d = r:CreateTexture(nil, "BORDER"); d:SetTexture(MEDIA .. "circle"); d:SetSize(5, 5)
      d.v = k / (DOTS + 1); d:SetPoint("CENTER", r, "BOTTOMLEFT", pathX(d.v), pathY(d.v))
      r.dots[#r.dots + 1] = d
    end
  end
  r.start = r:CreateTexture(nil, "ARTWORK"); r.start:SetSize(26, 26); r.start:SetPoint("CENTER", r, "BOTTOMLEFT", pathX(0), pathY(0))
  for n = 1, STEPS do
    local m = CreateFrame("Frame", nil, r)
    local size = n == STEPS and 44 or 32
    m:SetSize(size, size); m:SetPoint("CENTER", r, "BOTTOMLEFT", pathX(n), pathY(n)); m:SetFrameLevel((r:GetFrameLevel() or 1) + 2)
    m.ring = m:CreateTexture(nil, "BORDER"); m.ring:SetSize(size * 1.15, size * 1.15); m.ring:SetPoint("CENTER")
    m.icon = m:CreateTexture(nil, "ARTWORK"); m.icon:SetSize(size * 0.72, size * 0.72); m.icon:SetPoint("CENTER")
    m.num = text(m, "GameFontHighlightSmall", 11, "medium"); m.num:SetPoint("TOP", m, "BOTTOM", 0, 1); m.num:SetJustifyH("CENTER")
    m.tip = {}
    m:EnableMouse(true)
    m:SetScript("OnEnter", function(self)
      tipNearCursor(self)
      for _, l in ipairs(self.tip) do ns.TrAdd(GameTooltip, l[1], l[2], l[3], l[4], true) end
      GameTooltip:Show()
    end)
    m:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.marks[n] = m
  end
  -- À l'ouverture, les jetons partent du départ et courent jusqu'à leur place
  r.t = 1
  function r:Place(k)
    for _, b in ipairs(self.tokens) do
      if b.x then
        local v = b.goal * k
        b:ClearAllPoints(); b:SetPoint("CENTER", self, "BOTTOMLEFT", pathX(v), pathY(v) + LIFT + (b.level - 1) * (TOK + 3))
      end
    end
  end
  function r:Run()
    self.t = 0; self:Place(0)
    self:SetScript("OnUpdate", function(s, dt)
      s.t = math.min(1, s.t + (ns.isNum(dt) and dt or 0) / 1.1)
      s:Place(1 - (1 - s.t) ^ 3)
      if s.t >= 1 then s:SetScript("OnUpdate", nil) end
    end)
  end
  return r
end
local function drawRace(r, list, run)
  local S, t, a, H = skin(), ns._Tones(), accent(), horde()
  r.box:SetColors(t.well, S.border)
  r.head:SetText("La course au rang 14"); r.head:SetTextColor(rgb(skin().text))
  local info = ns:PvPProgression()
  local cap = info and ns.isNum(info.currentWeekProgressiveMaxLevel) and info.currentWeekProgressiveMaxLevel or 0
  r.cap:SetText(cap > 0 and cap < STEPS and (FrEn("cette semaine, jusqu'au rang ", "this week, up to rank ") .. cap) or ""); r.cap:SetTextColor(rgb(S.muted))
  local lead, count = 0, {}
  for _, x in ipairs(list) do x.v = progressOf(x); lead = math.max(lead, x.v); count[x.rank] = (count[x.rank] or 0) + 1 end
  for _, d in ipairs(r.dots) do
    local on = d.v <= lead
    d:SetVertexColor(on and a[1] or 1, on and a[2] or 1, on and a[3] or 1, on and 0.9 or 0.14)
  end
  ns.PvPBadge(r.start, 0, H); r.start:SetAlpha(0.9)
  for n, m in ipairs(r.marks) do
    local on = n <= lead
    m.ring:SetShown(ns.PvPArt(m.ring, "RewardRing")); ns.PvPBadge(m.icon, n, H)
    m.ring:SetDesaturated(not on); m.icon:SetDesaturated(not on); m.ring:SetAlpha(on and 1 or 0.5); m.icon:SetAlpha(on and 1 or 0.4)
    m.num:SetText(tostring(n)); m.num:SetTextColor(rgb(on and S.text or S.muted))
    local c, reward = count[n] or 0, ns:PvPRewards(n)[1]
    m.tip = { { FrEn("Rang ", "Rank ") .. n .. " · " .. ns.Tr(ns:PvPRankTitle(n, H) or ""), 1, 0.82, 0.3 }, { reward and reward.text or "", 1, 1, 1 },
      { c > 0 and (c .. FrEn(c > 1 and " joueurs à ce rang" or " joueur à ce rang", c > 1 and " players at this rank" or " player at this rank"))
        or "Personne à ce rang pour l'instant", 0.75, 0.75, 0.8 } }
  end
  -- Jetons : toi d'abord (toujours sur le chemin), puis du premier au dernier ; sans rang ni victoire, pas encore partis
  local runners = {}
  for _, x in ipairs(list) do if x.me then runners[1] = x end end
  for _, x in ipairs(list) do if not x.me and (x.v > 0 or x.hk > 0) then runners[#runners + 1] = x end end
  local placed = stack(runners)
  for i, o in ipairs(placed) do
    local b, x = token(r, i), o.x
    local c = x.me and a or x.place <= 3 and MEDAL[x.place] or classColor(x.class)
    b.x, b.o, b.goal, b.level = x, o, x.v, o.level
    -- (toi : un jeton plus grand, dans une lueur)
    local size = x.me and TOK + 4 or TOK
    b:SetSize(size + (x.me and 6 or 4), size + (x.me and 6 or 4)); b.icon:SetSize(size, size)
    b.glow:SetShown(x.me); b.glow:SetVertexColor(a[1], a[2], a[3], 0.75)
    b.ring:SetVertexColor(c[1], c[2], c[3], 1); b.icon:SetTexture(classIcon(x.class))
    b.more:SetText(#o.more > 0 and ("+" .. #o.more) or ""); b.more:SetTextColor(rgb(S.text))
    b:Show()
  end
  for i = #placed + 1, #r.tokens do r.tokens[i].x = false; r.tokens[i]:Hide() end
  if run then r:Run() elseif r.t >= 1 then r:Place(1) end
end

---------------------------------------------------------------------------
-- Les trophées
---------------------------------------------------------------------------
local TROPHIES = {
  -- titre, règle (infobulle), icône, valeur, ce qu'il faut faire tant que personne ne l'a
  gain = { "Héros de la semaine", "Le plus de points de rang gagnés cette semaine.", false, function(v) return "+" .. points(v) end, "Gagne des points" },
  kills = { "Lame de la semaine", "Le plus de victoires honorables cette semaine.", "Ability_DualWield", kills, "Abats un ennemi" },
  climb = { "Plus belle remontée", "Le plus de places gagnées depuis le début de la semaine.", "Ability_Rogue_Sprint",
    function(v) return "+" .. v .. FrEn(v > 1 and " places" or " place", v == 1 and " spot" or " spots") end, "Dépasse un rival" },
  life = { "Vétéran", "Le plus de victoires honorables depuis toujours.", "Ability_Warrior_Rampage", kills, "Abats un ennemi" },
}
local function buildTrophies(f)
  f.trophies = {}
  local w = (MAIN_W - 3 * GAP) / 4
  for i = 1, 4 do
    local c = memberButton(CreateFrame("Button", nil, f))
    c:SetSize(w, TROPHY_H); c:SetPoint("TOPLEFT", (i - 1) * (w + GAP), -STAGE_H - RACE_H - 2 * GAP)
    c.box = box(c, "BACKGROUND", 8)
    c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(32, 32); c.icon:SetPoint("LEFT", 14, 0); pcall(c.icon.SetMask, c.icon, ROUND)
    c.ring = c:CreateTexture(nil, "BORDER"); c.ring:SetSize(56, 56); -- (fond noir : derrière l'icône)
    c.ring:SetPoint("CENTER", c.icon, "CENTER", 0, 0)
    -- Trois lignes, toujours : le nom est à la hauteur du centre de la médaille
    c.textW = w - 64 - 2
    c.name = text(c, "GameFontNormal", 13, "bold"); c.name:SetPoint("LEFT", 64, 0); c.name:SetWidth(c.textW); c.name:SetWordWrap(false)
    c.title = text(c, "GameFontHighlightSmall", 11); c.title:SetPoint("BOTTOMLEFT", c.name, "TOPLEFT", 0, 3); c.title:SetWidth(c.textW); c.title:SetWordWrap(false)
    c.value = text(c, "GameFontHighlightSmall", 12, "medium"); c.value:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3); c.value:SetWidth(c.textW); c.value:SetWordWrap(false)
    c.tipText = ""
    c:SetScript("OnEnter", function(self)
      self.box:SetColors(skin().hover, accent())
      if self.x then memberTip(self, self.x) else tipNearCursor(self) end
      ns.TrAdd(GameTooltip, self.tipText, 1, 0.82, 0.3, true); GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function(self) self.box:SetColors(ns._Tones().well, skin().border); GameTooltip:Hide() end)
    f.trophies[i] = c
  end
end
local function drawTrophies(f, list)
  local S, t = skin(), ns._Tones()
  for i, tr in ipairs(ns:PvPTrophies(list)) do
    local c, d = f.trophies[i], TROPHIES[tr.key]
    c.x = tr.who or false
    c.box:SetColors(t.well, S.border)
    c.icon:SetTexture("Interface\\Icons\\" .. (d[3] or ("INV_BannerPVP_0" .. (horde() and "1" or "2"))))
    c.icon:SetDesaturated(not tr.who); c.icon:SetAlpha(tr.who and 1 or 0.5)
    c.ring:SetShown(ns.PvPArt(c.ring, "RewardRing")); c.ring:SetDesaturated(not tr.who)
    Figure.fit(c.title, ns.Tr(d[1]), c.textW); c.title:SetTextColor(rgb(S.muted))
    c.tipText = d[2]
    if tr.who then
      local cc = classColor(tr.who.class)
      Figure.fit(c.name, ns.ShortName(tr.who.name), c.textW); c.name:SetTextColor(cc[1], cc[2], cc[3])
      c.value:SetText(d[4](tr.value)); c.value:SetTextColor(rgb(GOLD))
    else
      c.name:SetText("À décrocher"); c.name:SetTextColor(rgb(S.text))
      c.value:SetText(d[5]); c.value:SetTextColor(rgb(accent()))
    end
  end
end

---------------------------------------------------------------------------
-- À droite : ta place, tes deux voisins, puis tout le classement
---------------------------------------------------------------------------
local NAME_W = SIDE_W - 14 - 68 - 70
local drawList
local function buildSide(f)
  local m = CreateFrame("Frame", nil, f); m:SetSize(SIDE_W, ME_H); m:SetPoint("TOPRIGHT")
  m.box = box(m, "BACKGROUND", 8)
  m.ring = m:CreateTexture(nil, "BORDER"); m.ring:SetSize(82, 82); m.ring:SetPoint("LEFT", 8, 0)
  m.icon = m:CreateTexture(nil, "ARTWORK"); m.icon:SetSize(50, 50); m.icon:SetPoint("CENTER", m.ring, "CENTER")
  m.over = text(m, "GameFontHighlightSmall", 12, "medium"); m.over:SetPoint("TOPLEFT", 100, -13)
  m.up = text(m, "GameFontHighlightSmall", 12, "medium"); m.up:SetPoint("TOPRIGHT", -14, -13); m.up:SetJustifyH("RIGHT")
  m.place = text(m, "GameFontNormalHuge", 22, "bold"); m.place:SetPoint("TOPLEFT", 100, -29)
  m.of = text(m, "GameFontHighlight", 12); m.of:SetPoint("BOTTOMLEFT", m.place, "BOTTOMRIGHT", 6, 3)
  m.ahead = text(m, "GameFontHighlightSmall", 11); m.ahead:SetPoint("TOPLEFT", 100, -62); m.ahead:SetWidth(SIDE_W - 112); m.ahead:SetMaxLines(2); m.ahead:SetSpacing(2)
  m.behind = text(m, "GameFontHighlightSmall", 11); m.behind:SetPoint("TOPLEFT", m.ahead, "BOTTOMLEFT", 0, -4); m.behind:SetWidth(SIDE_W - 112); m.behind:SetWordWrap(false)
  f.me = m
  local l = CreateFrame("Frame", nil, f); l:SetSize(SIDE_W, 10)
  l:SetPoint("TOPRIGHT", 0, -ME_H - GAP); l:SetPoint("BOTTOMRIGHT", 0, 0)
  l.box = box(l, "BACKGROUND", 8)
  l.head = text(l, "GameFontNormal", 13, "bold"); l.head:SetPoint("TOPLEFT", 14, -11)
  l.week = text(l, "GameFontHighlightSmall", 11); l.week:SetPoint("TOPRIGHT", -14, -13); l.week:SetJustifyH("RIGHT")
  l.rows, l.off, l.data = {}, 0, {}
  l.thumb = l:CreateTexture(nil, "ARTWORK"); l.thumb:SetTexture(WHITE); l.thumb:SetWidth(3)
  l:EnableMouseWheel(true)
  l:SetScript("OnMouseWheel", function(self, d) self.off = self.off - d * 2; drawList(self) end)
  for i = 1, ROWS do
    local r = memberButton(CreateFrame("Button", nil, l))
    r:SetSize(SIDE_W - 14, ROW_H - 2); r:SetPoint("TOPLEFT", 6, -34 - (i - 1) * ROW_H)
    r.mine = roundRect(r, "BACKGROUND", 1, 6); r.mine:SetShown(false)
    r.hl = roundRect(r, "BACKGROUND", 2, 6); r.hl:SetShown(false)
    r.num = text(r, "GameFontNormal", 13, "bold"); r.num:SetPoint("LEFT", 2, 0); r.num:SetWidth(26); r.num:SetJustifyH("CENTER")
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(28, 28); r.icon:SetPoint("LEFT", 32, 0)
    r.gain = text(r, "GameFontHighlightSmall", 12, "medium"); r.gain:SetPoint("TOPRIGHT", -8, -5); r.gain:SetJustifyH("RIGHT")
    r.up = text(r, "GameFontHighlightSmall", 10, "medium"); r.up:SetPoint("BOTTOMRIGHT", -8, 5); r.up:SetJustifyH("RIGHT")
    r.name = text(r, "GameFontNormal", 13, "medium"); r.name:SetPoint("TOPLEFT", 68, -4); r.name:SetWidth(NAME_W); r.name:SetWordWrap(false)
    r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetPoint("BOTTOMLEFT", 68, 4); r.sub:SetWidth(SIDE_W - 14 - 68 - 50); r.sub:SetWordWrap(false)
    l.rows[i] = r
  end
  f.list = l
end
drawList = function(l)
  local S, a, H = skin(), accent(), horde()
  l.off = math.max(0, math.min(l.off, #l.data - ROWS))
  for i, r in ipairs(l.rows) do
    local x = l.data[l.off + i]
    r.x = x or false
    r:SetShown(x and true or false)
    if x then
      local c = classColor(x.class)
      r.mine:SetColor(a[1], a[2], a[3], 0.16); r.mine:SetShown(x.me)
      -- (ni rang ni victoire : pas encore dans la course, comme le dit la carte « Ta place »)
      local out = x.points <= 0 and x.hk <= 0
      r.num:SetText(out and "–" or tostring(x.place)); r.num:SetTextColor(rgb(not out and MEDAL[x.place] or S.muted))
      ns.PvPBadge(r.icon, x.rank, H); r.icon:SetAlpha(x.rank > 0 and 1 or 0.5)
      r.name:SetText(ns:PvPRankedName(x.name, x.rank, H)); r.name:SetTextColor(c[1], c[2], c[3])
      -- Grade et nom trop longs pour la ligne : le nom seul, et le grade en dessous à la place du numéro du rang
      local grade
      if x.rank > 0 and (r.name.GetUnboundedStringWidth or r.name.GetStringWidth)(r.name) > NAME_W then
        Figure.fit(r.name, ns.ShortName(x.name), NAME_W)
        grade = ns:PvPRankTitle(x.rank, H)
      end
      r.sub:SetText(x.unsure and kills(x.hk)
        or (grade and ns.Tr(grade) or x.rank > 0 and (FrEn("Rang ", "Rank ") .. x.rank) or FrEn("Sans rang", "No rank")) .. " · " .. (x.known and points(x.points) or kills(x.hk)))
      r.sub:SetTextColor(rgb(S.muted))
      r.gain:SetText((x.gain and x.gain > 0) and ("+" .. int(x.gain)) or ""); r.gain:SetTextColor(rgb(GREEN))
      r.up:SetText(x.up > 0 and ("▲ " .. x.up) or x.up < 0 and ("▼ " .. -x.up) or ""); r.up:SetTextColor(rgb(x.up > 0 and GREEN or RED))
    end
  end
  local n = #l.data
  l.thumb:SetShown(n > ROWS)
  if n > ROWS then
    local h = ROWS * ROW_H
    local th = math.max(24, h * ROWS / n)
    l.thumb:SetHeight(th); l.thumb:SetVertexColor(S.muted[1], S.muted[2], S.muted[3], 0.6)
    l.thumb:ClearAllPoints(); l.thumb:SetPoint("TOPRIGHT", -3, -34 - (h - th) * l.off / (n - ROWS))
  end
end
local function drawSide(f, list)
  local m, l, S, t, a, H = f.me, f.list, skin(), ns._Tones(), accent(), horde()
  m.box:SetColors(t.well, S.border); l.box:SetColors(t.well, S.border)
  local me
  for _, x in ipairs(list) do if x.me then me = x end end
  m.ring:SetShown(ns.PvPArt(m.ring, "RewardRing")); ns.PvPBadge(m.icon, me and me.rank or 0, H)
  m.over:SetText("Ta place"); m.over:SetTextColor(rgb(skin().muted))
  m.place:SetTextColor(rgb(S.text)); m.of:SetTextColor(rgb(S.muted)); m.ahead:SetTextColor(rgb(S.text)); m.behind:SetTextColor(rgb(S.muted))
  local up = me and me.up or 0
  m.up:SetText(up > 0 and ("▲ " .. up .. FrEn(" cette semaine", " this week")) or up < 0 and ("▼ " .. -up .. FrEn(" cette semaine", " this week")) or "")
  m.up:SetTextColor(rgb(up > 0 and GREEN or RED))
  if not me or (me.points <= 0 and me.hk <= 0) then
    m.place:SetText("Pas encore classé"); m.of:SetText("")
    m.ahead:SetText("Une première victoire honorable et tu entres dans la course."); m.behind:SetText("")
  else
    m.place:SetText(ordinal(me.place)); m.of:SetText(FrEn("sur ", "of ") .. #list)
    -- Ton prochain rival, et celui qui te suit : écart en points, sinon en victoires quand les points sont les mêmes
    local function gapTo(x, y)
      if x.known and y.known and x.points > y.points then return points(x.points - y.points) end
      if x.points == y.points and x.hk > y.hk then return kills(x.hk - y.hk) end
    end
    local hi, lo = list[me.place - 1], list[me.place + 1]
    local g = hi and gapTo(hi, me)
    m.ahead:SetText(not hi and (ns.RankAll and ns.RankAll() and "Tu mènes le classement !" or "Tu mènes la guilde !")
      or FrEn("À rattraper : ", "Next target: ") .. ns.ShortName(hi.name) .. (g and (FrEn(", encore ", ", ") .. g .. FrEn("", " to go")) or ""))
    -- (premier : la ligne du dessus est courte, celle-ci a la place de deux)
    m.behind:SetWordWrap(not hi); m.behind:SetMaxLines(hi and 1 or 2)
    g = lo and gapTo(me, lo)
    m.behind:SetText(lo and (FrEn("Derrière toi : ", "Behind you: ") .. ns.ShortName(lo.name) .. (g and (FrEn(", à ", ", by ") .. g) or "")) or "")
  end
  l.head:SetText("Classement"); l.head:SetTextColor(rgb(skin().text))
  local moved = false
  for _, x in ipairs(list) do if (x.gain or 0) > 0 or x.up ~= 0 then moved = true end end
  l.week:SetText(moved and "Cette semaine" or ""); l.week:SetTextColor(rgb(S.muted))
  l.data = list
  drawList(l)
end

---------------------------------------------------------------------------
-- La page
---------------------------------------------------------------------------
local function build()
  local f = CreateFrame("Frame", nil, hub.body)
  f:SetSize(BODY_W, PAGE_H); f:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP)
  f.seen = -1 -- (page réaffichée sans l'avoir quittée : la course ne repart pas)
  f.stage = buildStage(f)
  f.race = buildRace(f)
  buildTrophies(f)
  buildSide(f)
  f:SetScript("OnUpdate", function(self) self.seen = GetTime() end)
  return f
end
GUILD_TABS.pvp = function()
  local all = ns.RankAll and ns.RankAll()
  if all and not ns:ConfortOn("worldRank") then return {}, ns.WORLD_OFF end
  local list = ns:GuildPvP(all)
  if #list == 0 then return {}, "Personne dans le classement pour l'instant. Les membres qui ont l'addon y entrent tout seuls, dès leur connexion." end
  ns._HideRows()
  hub.free:SetText(""); hub.scroll:Hide()
  -- (hauteur de la fenêtre changée : la page est refaite à la sienne)
  local h0 = PAGE_H
  measure()
  if hub.gpvp and PAGE_H ~= h0 then hub.gpvp:Hide(); hub.gpvp = false end
  local f = hub.gpvp or build()
  hub.gpvp = f
  f:SetScale(math.min(1, (BODY_H + LIST_TOP - 2) / PAGE_H))
  f:Show()
  ns._CallToArms(f)
  local run = GetTime() - f.seen > 0.5
  if run then f.list.off = 0 end
  f.seen = GetTime()
  drawStage(f.stage, list)
  drawRace(f.race, list, run)
  drawTrophies(f, list)
  drawSide(f, list)
  return {}, "BOARD"
end
ns._GuildPvPMath = { stack = stack, progressOf = progressOf, ordinal = ordinal }
end)
