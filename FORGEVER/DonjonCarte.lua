-- FORGEVER — Donjons › fiche d'un donjon › « Carte » (22/12/2026, « ajoute-la ») : le plan du donjon fait des images de la
-- mini-carte du jeu, ses boss à leur place. Clic sur un boss : sa page de butin. Molette : zoom, glisser : déplacer.
-- Pas de position du joueur : le jeu ne la donne plus aux addons dans les instances (choix de Blizzard, on n'y touche pas).
-- Plans et places des boss : DonjonCartesData.lua.
local _, ns = ...
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end

local IMG = "Interface\\AddOns\\FORGEVER\\Media\\Cartes\\"
local CELL = 1600 / 3 -- côté d'un carré de terrain
local ZOOM_MAX, FOOT = 6, 22
-- Quart de tour : coins de l'image (haut gauche, bas gauche, haut droite, bas droite)
local TURNS = { [0] = { 0, 0, 0, 1, 1, 0, 1, 1 }, { 1, 0, 0, 0, 1, 1, 0, 1 }, { 1, 1, 1, 0, 0, 1, 0, 0 }, { 0, 1, 1, 1, 0, 0, 1, 0 } }

-- Plan d'un donjon, lu une fois : { b, e, boss = { { npc, x, y } }, tiles = { { image, x, y, l, h, angle, étage } }, … } ; nil sans plan
local read = {}
function ns.DungeonPlan(zid)
  local c = zid and (ns.DONJON_CARTES or {})[zid]
  local d = c and (ns.DONJON_PLANS or {})[c.p]
  if not d then return nil end
  if read[zid] then return read[zid] end
  local p = { b = c.b, e = c.e, boss = {}, tiles = {}, ground = {}, art = {}, mask = d.m, sol = d.sol }
  for npc, x, y in c.boss:gmatch("(%d+):([%d.]+):([%d.]+)") do p.boss[#p.boss + 1] = { tonumber(npc), tonumber(x), tonumber(y) } end
  for img, x, y, w, h, a, s in (d.t or ""):gmatch("([^, ]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),(%-?%d+)") do
    x, y = tonumber(x), tonumber(y)
    if not c.only or (x >= c.b[1] and x <= c.b[3] and y >= c.b[2] and y <= c.b[4]) then
      p.tiles[#p.tiles + 1] = { tonumber(img) or (IMG .. img), x, y, tonumber(w), tonumber(h), tonumber(a), tonumber(s) }
    end
  end
  for cell, id in (d.s or ""):gmatch("(%d+):(%d+)") do
    cell = tonumber(cell)
    p.ground[#p.ground + 1] = { tonumber(id), (cell % 64 + 0.5) * CELL, (math.floor(cell / 64) + 0.5) * CELL, CELL, CELL }
  end
  for img, x1, y1, x2, y2 in (d.a or ""):gmatch("([^, ]+),([^,]+),([^,]+),([^,]+),([^, ]+)") do
    x1, y1, x2, y2 = tonumber(x1), tonumber(y1), tonumber(x2), tonumber(y2)
    p.art[#p.art + 1] = { IMG .. img, (x1 + x2) / 2, (y1 + y2) / 2, x2 - x1, y2 - y1 }
  end
  read[zid] = p
  return p
end

local function smooth(t) -- (pas de liseré entre deux salles pendant le zoom)
  if t.SetSnapToPixelGrid then pcall(t.SetSnapToPixelGrid, t, false) end
  if t.SetTexelSnappingBias then pcall(t.SetTexelSnappingBias, t, 0) end
end

local place -- (défini plus bas)

-- Réglages du plan, gardés pour tout le compte : noms écrits (sinon au survol), numéros d'ordre, « pour moi » (les boss
-- sans amélioration pour toi sont estompés)
local OPTS = { { "names", "Noms", "Names", "Le nom de chaque boss sous son portrait. Éteint : seulement au survol." },
  { "order", "Ordre", "Order", "Le numéro de chaque boss, dans l'ordre de la liste des boss." },
  { "mine", "Pour moi", "For me", "Met en avant les boss qui ont une amélioration pour toi : les autres sont estompés." },
  -- (30/12/2026, donjon étape par étape : seulement pour les donjons dont le trajet est relevé, DonjonTrajet.lua)
  { "route", "Trajet", "Route", "Le donjon étape par étape : boss et passages dans l'ordre, l'étape en cours mise en avant. Elle avance quand un boss tombe." } }
local function opt(k)
  local o = ns.db and ns.db.instMap or nil
  if k == "mine" then return (o and o[k]) == true end
  return not (o and o[k] == false)
end
ns._InstMapOpt = opt

local function build(v)
  local m = CreateFrame("Frame", nil, v)
  m:SetPoint("TOPLEFT", 0, 0); m:SetPoint("BOTTOMRIGHT", 0, 0)
  local vp = CreateFrame("Frame", nil, m); m.vp = vp
  vp:SetPoint("TOPLEFT", 0, 0); vp:SetPoint("BOTTOMRIGHT", 0, FOOT)
  if vp.SetClipsChildren then vp:SetClipsChildren(true) end
  local bg = vp:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.015, 0.018, 0.03, 0.92)
  -- Le plan : dessiné une fois en mètres du jeu, agrandi et déplacé d'un bloc
  local cv = CreateFrame("Frame", nil, vp); m.cv = cv; cv:SetSize(2, 2); cv:SetPoint("CENTER")
  local top = CreateFrame("Frame", nil, vp); m.top = top; top:SetAllPoints(); top:SetFrameLevel((cv:GetFrameLevel() or 1) + 5)
  m.tex, m.pins, m.zoom, m.ox, m.oy = {}, {}, 1, 0, 0
  m.mini, m.center, m.fnpc = false, false, false
  m.far = {}
  m.hint = text(m, "GameFontHighlightSmall", 12); m.hint:SetPoint("BOTTOMLEFT", 4, 3); m.hint:SetPoint("RIGHT", m, "RIGHT", -110, 0); m.hint:SetJustifyH("LEFT")
  pcall(m.hint.SetWordWrap, m.hint, false)
  -- (les noms des boss sans place connue, au survol de la ligne)
  m.hintTip = CreateFrame("Frame", nil, m); m.hintTip:SetAllPoints(m.hint); m.hintTip:EnableMouse(true)
  m.hintTip:SetScript("OnEnter", function(self)
    if not m.far or #m.far == 0 then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
    GameTooltip:AddLine(ns.FrEn("Place non connue", "Place unknown"), 1, 0.86, 0.45)
    for _, name in ipairs(m.far) do GameTooltip:AddLine(name, 0.9, 0.9, 0.9) end
    GameTooltip:Show()
  end)
  m.hintTip:SetScript("OnLeave", function() GameTooltip:Hide() end)
  m.fit = CreateFrame("Button", nil, m); m.fit:SetSize(100, 20); m.fit:SetPoint("BOTTOMRIGHT", -4, 0)
  m.fit.label = text(m.fit, "GameFontHighlightSmall", 12, "medium"); m.fit.label:SetPoint("RIGHT"); m.fit.label:SetText("Tout le plan")
  m.fit:SetScript("OnClick", function() m.zoom, m.ox, m.oy = 1, 0, 0; place(m) end)
  -- Réglages du plan, en haut à gauche
  m.again = false
  m.chips = {}
  for i, o in ipairs(OPTS) do
    local c = makeButton(top, ns.FrEn(o[2], o[3]), 76, 22, function()
      ns.db.instMap = ns.db.instMap or {}
      ns.db.instMap[o[1]] = not opt(o[1])
      if m.again then m.again() end
    end)
    c:SetPoint("TOPLEFT", top, "TOPLEFT", 8 + (i - 1) * 82, -8)
    c.tip, c.key = o[4], o[1]
    m.chips[i] = c
  end
  -- Le boss survolé en 3D, en haut à droite (coupé avec l'interrupteur « 3D » de la page du boss)
  m.stage = ns.BossStage(top, false)
  m.stage:SetSize(150, 170); m.stage:SetPoint("TOPRIGHT", top, "TOPRIGHT", -8, -8)
  if m.stage.SetFrameLevel then m.stage:SetFrameLevel((top:GetFrameLevel() or 1) + 30) end
  m.stage.bg = m.stage:CreateTexture(nil, "BACKGROUND"); m.stage.bg:SetAllPoints(); m.stage.bg:SetColorTexture(0.02, 0.03, 0.06, 0.92)
  ns._InstParts.edge(m.stage, skin().border)
  m.stage:Hide()
  -- Le trajet : l'étape en cours en bas du plan, entre « Étape d'avant » et « Étape suivante » ; un trait la relie à
  -- l'étape d'avant
  m.route, m.curAt, m.move, m.to = false, false, false, false
  if top.CreateLine then
    m.line = top:CreateLine(nil, "BACKGROUND")
    pcall(m.line.SetThickness, m.line, 3); pcall(m.line.SetColorTexture, m.line, 1, 0.82, 0.2, 0.75)
    m.line:Hide()
  else m.line = false end
  local bar = CreateFrame("Frame", nil, top); m.bar = bar
  bar:SetHeight(50); bar:SetPoint("BOTTOMLEFT", top, "BOTTOMLEFT", 40, 10); bar:SetPoint("BOTTOMRIGHT", top, "BOTTOMRIGHT", -40, 10)
  if bar.SetFrameLevel then bar:SetFrameLevel((top:GetFrameLevel() or 1) + 25) end
  bar.bg = bar:CreateTexture(nil, "BACKGROUND"); bar.bg:SetAllPoints(); bar.bg:SetColorTexture(0.02, 0.03, 0.06, 0.94)
  ns._InstParts.edge(bar, skin().border)
  bar:EnableMouse(true) -- (un clic sur la barre ne déplace pas le plan)
  local function step(by) return function() if m.route and m.again then m.move = by; m.again() end end end
  bar.prev = makeButton(bar, ns.FrEn("Étape d'avant", "Previous step"), 124, 26, step(-1)); bar.prev:SetPoint("LEFT", bar, "LEFT", 10, 0)
  bar.next = makeButton(bar, ns.FrEn("Étape suivante", "Next step"), 124, 26, step(1)); bar.next:SetPoint("RIGHT", bar, "RIGHT", -10, 0)
  bar.title = text(bar, "GameFontHighlight", 13, "bold"); bar.title:SetPoint("TOPLEFT", bar.prev, "TOPRIGHT", 12, 6); bar.title:SetPoint("RIGHT", bar.next, "LEFT", -12, 0)
  bar.title:SetJustifyH("CENTER"); pcall(bar.title.SetWordWrap, bar.title, false)
  bar.detail = text(bar, "GameFontHighlightSmall", 12); bar.detail:SetPoint("TOPLEFT", bar.title, "BOTTOMLEFT", 0, -3); bar.detail:SetPoint("RIGHT", bar.next, "LEFT", -12, 0)
  bar.detail:SetJustifyH("CENTER"); pcall(bar.detail.SetWordWrap, bar.detail, true); pcall(bar.detail.SetMaxLines, bar.detail, 2)
  bar:Hide()
  vp:EnableMouse(true); vp:EnableMouseWheel(true)
  -- Molette : le point sous la souris reste sous la souris
  vp:SetScript("OnMouseWheel", function(self, delta)
    local old = m.zoom
    m.center = false
    m.zoom = math.max(1, math.min(ZOOM_MAX, old * (delta > 0 and 1.25 or 0.8)))
    if m.zoom == old then return end
    local x, y = 0, 0
    if GetCursorPosition then
      local cx, cy = GetCursorPosition()
      local sc = self:GetEffectiveScale() or 1
      local mx, my = self:GetCenter()
      if ns.isNum(cx) and ns.isNum(mx) and ns.isNum(my) then x, y = cx / sc - mx, cy / sc - my end
    end
    local r = m.zoom / old
    m.ox, m.oy = x - (x - m.ox) * r, y - (y - m.oy) * r
    place(m)
  end)
  local function drag(self)
    local cx, cy = GetCursorPosition()
    local sc = self:GetEffectiveScale() or 1
    m.ox, m.oy = m.dx + (cx - m.cx) / sc, m.dy + (cy - m.cy) / sc
    place(m)
  end
  local function stop(self) self:SetScript("OnUpdate", nil) end
  vp:SetScript("OnMouseDown", function(self, button)
    if button ~= "LeftButton" or not GetCursorPosition then return end
    m.cx, m.cy = GetCursorPosition()
    m.dx, m.dy = m.ox, m.oy
    m.center = false
    self:SetScript("OnUpdate", drag)
  end)
  vp:SetScript("OnMouseUp", stop); vp:SetScript("OnHide", stop)
  m:SetScript("OnSizeChanged", function() if m.plan and m:IsShown() then place(m) end end)
  ns._InstParts.edge(vp, skin().border)
  return m
end

local function pin(m, i)
  local p = m.pins[i]
  if p then return p end
  p = CreateFrame("Button", nil, m.top); m.pins[i] = p; p:SetSize(36, 36)
  p.ring = p:CreateTexture(nil, "BORDER"); p.ring:SetAllPoints(); p.ring:SetTexture(MEDIA .. "circle")
  p.face = p:CreateTexture(nil, "ARTWORK"); p.face:SetPoint("TOPLEFT", 2, -2); p.face:SetPoint("BOTTOMRIGHT", -2, 2)
  pcall(p.face.SetMask, p.face, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
  p.dead = p:CreateTexture(nil, "OVERLAY"); p.dead:SetSize(24, 24); p.dead:SetPoint("CENTER"); p.dead:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
  p.numBg = p:CreateTexture(nil, "OVERLAY", nil, 1); p.numBg:SetSize(17, 17); p.numBg:SetPoint("CENTER", p, "TOPLEFT", 3, -3); p.numBg:SetTexture(MEDIA .. "circle")
  pcall(p.numBg.SetVertexColor, p.numBg, 0.03, 0.04, 0.08, 1)
  p.num = text(p, "GameFontHighlightSmall", 10, "bold"); p.num:SetPoint("CENTER", p.numBg, "CENTER", 0, 0)
  pcall(p.num.SetDrawLayer, p.num, "OVERLAY", 2)
  p.info, p.rare, p.best, p.rank = false, false, false, 0
  p.step, p.stepAt, p.current = false, false, false -- (passage du trajet ; rang dans le trajet ; étape en cours)
  p.glow = p:CreateTexture(nil, "BACKGROUND"); p.glow:SetSize(56, 56); p.glow:SetPoint("CENTER"); p.glow:SetTexture(MEDIA .. "circle")
  pcall(p.glow.SetVertexColor, p.glow, 1, 0.82, 0.2, 0.55); p.glow:Hide()
  p.name = text(p, "GameFontHighlightSmall", 12, "bold"); p.name:SetPoint("TOP", p, "BOTTOM", 0, -2)
  pcall(p.name.SetShadowColor, p.name, 0, 0, 0, 1); pcall(p.name.SetShadowOffset, p.name, 1, -1)
  p:SetScript("OnEnter", function(self)
    pcall(self.ring.SetVertexColor, self.ring, rgb(accent())); self.name:Show()
    if self.SetFrameLevel then self:SetFrameLevel((m.top:GetFrameLevel() or 1) + 20) end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(self.title, 1, 0.86, 0.45)
    if self.npc then
      if self.info then GameTooltip:AddLine(self.info, 0.85, 0.88, 0.92) end
      if self.rare then ns.TrAdd(GameTooltip, "Boss rare", 0.75, 0.8, 1) end
      if self.killed then ns.TrAdd(GameTooltip, "Vaincu dans cette course", 0.45, 0.95, 0.5) end
      if self.ups > 0 then ns.TrAdd(GameTooltip, ns.N(self.ups, "amélioration pour toi", "améliorations pour toi"), 0.4, 0.95, 0.5) end
      -- Ses meilleures pièces pour toi (trois au plus)
      for _, x in ipairs(self.best or {}) do
        local name = ns.ITEMS_NAME and ns.ITEMS_NAME[x.d.id]
        local okN, n2 = pcall(C_Item and C_Item.GetItemNameByID or GetItemInfo, x.d.id)
        if okN and type(n2) == "string" and n2 ~= "" then name = n2 end
        if name then GameTooltip:AddDoubleLine("  " .. name, string.format("+%.0f %%", x.pct or 0), 1, 1, 1, 0.35, 1, 0.45) end
      end
      ns.TrAdd(GameTooltip, "Clic : tout son butin", 0.6, 0.6, 0.6)
      if not m.mini then m.stage:SetBoss(self.npc) end
    elseif self.step then
      local kind = ns.DUNGEON_STEP_KINDS[self.step.kind]
      if kind then GameTooltip:AddLine(ns.FrEn(kind[1], kind[2]), 0.75, 0.8, 1) end
      if self.info then GameTooltip:AddLine(self.info, 0.9, 0.9, 0.9, true) end
      GameTooltip:AddLine(ns.FrEn("Clic : en faire l'étape en cours", "Click: make it the current step"), 0.6, 0.6, 0.6)
    end
    if self.stepAt and m.route then
      GameTooltip:AddLine(string.format(ns.FrEn("Étape %d sur %d", "Step %d of %d"), self.stepAt, #m.route), 1, 0.82, 0.2)
    end
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function(self)
    if self.current then pcall(self.ring.SetVertexColor, self.ring, 1, 0.82, 0.2, 1) else pcall(self.ring.SetVertexColor, self.ring, rgb(skin().border)) end
    self.name:SetShown(self.named or false)
    if self.SetFrameLevel then self:SetFrameLevel((m.top:GetFrameLevel() or 1) + 1) end
    m.stage:Hide()
    GameTooltip:Hide()
  end)
  p:SetScript("OnClick", function(self)
    if self.step and self.stepAt and m.again then GameTooltip:Hide(); m.to = self.stepAt; m.again(); return end
    if not self.npc then return end
    GameTooltip:Hide(); ns._OpenInstance(m.zid, "boss", self.npc)
  end)
  return p
end

-- Pose le plan et les boss selon le zoom et le déplacement. Deux boss au même endroit sont écartés, et un nom n'est écrit
-- que s'il n'en couvre pas un autre (il apparaît au survol)
place = function(m)
  local b = m.plan.b
  local W, H = m.vp:GetWidth(), m.vp:GetHeight()
  if not (ns.isNum(W) and ns.isNum(H) and W > 50 and H > 50) then W, H = BODY_W, 420 end
  local base = math.min((W - 30) / (b[3] - b[1]), (H - 60) / (b[4] - b[2]))
  local k = base * m.zoom
  -- (petit plan de la page d'un boss : ce boss au milieu, tant que le joueur n'a ni zoomé ni déplacé)
  if m.center then m.ox, m.oy = -(m.center[1] - (b[1] + b[3]) / 2) * k, -((b[2] + b[4]) / 2 - m.center[2]) * k end
  -- Le plan ne quitte jamais l'écran
  local lx, ly = (b[3] - b[1]) * k / 2, (b[4] - b[2]) * k / 2
  m.ox, m.oy = math.max(-lx, math.min(lx, m.ox)), math.max(-ly, math.min(ly, m.oy))
  if m.zoom == 1 then m.ox, m.oy = 0, 0 end
  m.k = k
  m.cv:SetScale(k); m.cv:ClearAllPoints(); m.cv:SetPoint("CENTER", m.vp, "CENTER", m.ox / k, m.oy / k)
  local cx, cy = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
  local list = {}
  for _, p in ipairs(m.pins) do if p:IsShown() then list[#list + 1] = p; p.sx, p.sy = (p.mx - cx) * k + m.ox, (cy - p.my) * k + m.oy end end
  for _ = 1, 12 do
    local moved = false
    for i = 1, #list do for j = i + 1, #list do
      local p, q = list[i], list[j]
      local dx, dy = q.sx - p.sx, q.sy - p.sy
      local d = math.sqrt(dx * dx + dy * dy)
      if d < 37 then
        if d < 1 then dx, dy, d = 1, 0, 1 end
        local push = (38 - d) / 2
        p.sx, p.sy, q.sx, q.sy = p.sx - dx / d * push, p.sy - dy / d * push, q.sx + dx / d * push, q.sy + dy / d * push
        moved = true
      end
    end end
    if not moved then break end
  end
  local boxes = {}
  for _, p in ipairs(list) do boxes[#boxes + 1] = { p.sx - 18, p.sy - 18, p.sx + 18, p.sy + 18 } end
  for i, p in ipairs(list) do
    p:ClearAllPoints(); p:SetPoint("CENTER", m.vp, "CENTER", p.sx, p.sy)
    local w = p.name:GetStringWidth()
    w = (ns.isNum(w) and w or 80) / 2 + 2
    local box, free = { p.sx - w, p.sy - 34, p.sx + w, p.sy - 20 }, true
    for j, o in ipairs(boxes) do
      if j ~= i and box[1] < o[3] and box[3] > o[1] and box[2] < o[4] and box[4] > o[2] then free = false break end
    end
    if free then boxes[#boxes + 1] = box end
    p.named = free and (m.names ~= false or not p.npc or p.focus == true); p.name:SetShown(p.named)
  end
  -- Le trait du trajet : de l'étape d'avant à l'étape en cours, quand les deux ont leur place sur le plan
  if m.line then
    local from, to
    for _, p in ipairs(list) do
      if m.curAt and p.stepAt == m.curAt then to = p elseif m.curAt and p.stepAt == m.curAt - 1 then from = p end
    end
    if from and to then
      m.line:SetStartPoint("CENTER", m.vp, from.sx, from.sy); m.line:SetEndPoint("CENTER", m.vp, to.sx, to.sy); m.line:Show()
    else m.line:Hide() end
  end
end

local function drawPlan(m, plan)
  local b, n = plan.b, 0
  local cx, cy = (b[1] + b[3]) / 2, (b[2] + b[4]) / 2
  -- Terrain et images en plus : vus à travers le masque du plan
  local mask = rawget(m, "mask")
  if plan.mask then
    if not mask and m.cv.CreateMaskTexture then mask = m.cv:CreateMaskTexture(); m.mask = mask end
    if mask then
      local r = plan.mask
      mask:SetTexture(IMG .. r[1], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
      mask:ClearAllPoints(); mask:SetSize(r[4] - r[2], r[5] - r[3]); mask:SetPoint("CENTER", m.cv, "CENTER", (r[2] + r[4]) / 2 - cx, cy - (r[3] + r[5]) / 2)
    end
  end
  local function put(x, layer, sub, dim, masked)
    n = n + 1
    local t = m.tex[n]
    if not t then t = m.cv:CreateTexture(nil, layer); smooth(t); m.tex[n] = { t = t }; else t = t.t end
    local rec = m.tex[n]
    if rec.masked and mask and t.RemoveMaskTexture then t:RemoveMaskTexture(mask) end
    rec.masked = masked and mask and t.AddMaskTexture and true or false
    t:SetDrawLayer(layer, math.max(-8, math.min(7, sub)))
    if t.SetRotation then t:SetRotation(0) end
    t:SetTexture(x[1]); t:SetTexCoord(0, 1, 0, 1); t:SetVertexColor(dim, dim, dim, 1)
    local w, h, a = x[4], x[5], x[6] or 0
    local q = a / (math.pi / 2)
    local near = math.floor(q + 0.5)
    if math.abs(q - near) < 0.006 then
      local c = TURNS[near % 4]
      if near % 4 ~= 0 then t:SetTexCoord(c[1], c[2], c[3], c[4], c[5], c[6], c[7], c[8]) end
      if near % 2 == 1 then w, h = h, w end
    elseif t.SetRotation then t:SetRotation(a) end
    t:ClearAllPoints(); t:SetSize(w + 0.4, h + 0.4); t:SetPoint("CENTER", m.cv, "CENTER", x[2] - cx, cy - x[3])
    if rec.masked then t:AddMaskTexture(mask) end
    t:Show()
  end
  local dim = #plan.tiles > 0 and not plan.sol and 0.6 or 1
  if plan.sol and not plan.mask then
    -- Donjon fait de terrain, sans masque (plans tirés des fichiers du jeu) : ses carrés entiers, le cadre choisit la vue
    for _, x in ipairs(plan.ground) do put(x, "BACKGROUND", 0, 1, false) end
  elseif mask and plan.mask then -- (sans masque, le terrain couvrirait tout d'un carré)
    for _, x in ipairs(plan.ground) do put(x, "BACKGROUND", 0, dim, true) end
    for _, x in ipairs(plan.art) do put(x, "BACKGROUND", 1, 1, true) end
  end
  for _, x in ipairs(plan.tiles) do put(x, "ARTWORK", x[7], 1) end
  for i = n + 1, #m.tex do m.tex[i].t:Hide() end
end

-- Remplit un plan : le grand (onglet « Carte ») ou le petit de la page d'un boss (focus : ce boss, mis en avant et centré)
local function fill(m, zid, bosses, focus)
  local plan = ns.DungeonPlan(zid)
  local mini = m.mini
  if m.zid ~= zid then m.zid, m.plan, m.zoom, m.ox, m.oy, m.fnpc = zid, plan, 1, 0, 0, false; drawPlan(m, plan) end
  local at = {}
  for _, x in ipairs(plan.boss) do at[x[1]] = x end
  m.names = not mini and opt("names")
  local order, mine = mini or opt("order"), not mini and opt("mine")
  local hasRoute = not mini and ns.DungeonHasRoute(zid)
  for _, c in ipairs(m.chips) do c:SetShown(not mini and (c.key ~= "route" or hasRoute)); c:SetActive(opt(c.key)) end
  m.stage:Hide()
  -- Le trajet : rang de chaque boss dans le trajet, et l'étape en cours (elle suit les boss tombés, et les boutons)
  local route = hasRoute and opt("route") and ns.DungeonRoute(zid, bosses) or false
  local stepOf, curAt = {}, false
  if route then
    curAt = ns.RouteStep(zid, route, ns._DungeonKilled, m.move or nil, m.to or nil)
    for i, r in ipairs(route) do if r.boss then stepOf[r.boss] = i end end
  end
  m.route, m.curAt, m.move, m.to = route, curAt, false, false
  if mini and m.fnpc ~= focus then
    m.fnpc = focus
    local x = at[focus]
    m.zoom, m.center = x and 2 or 1, x and { x[2], x[3] } or false
  end
  local n, far, rank = 0, {}, 0
  for _, g in ipairs(bosses) do
    if g.npc > 0 then
      rank = rank + 1
      local x = at[g.npc]
      if x then
        n = n + 1
        local p = pin(m, n)
        p.npc, p.title, p.mx, p.my, p.ups = g.npc, g.name, x[2], x[3], 0
        local best = {}
        for _, it in ipairs(g.items) do if it.wear and it.gain > 0.05 then p.ups = p.ups + 1; best[#best + 1] = it end end
        table.sort(best, function(a, c) if a.gain ~= c.gain then return a.gain > c.gain end return a.d.id < c.d.id end)
        for i = 4, #best do best[i] = nil end
        p.best, p.rank, p.rare = best, rank, ns.IsRareBoss(g.npc) and true or false
        p.info = ns.BossInfoLine and ns.BossInfoLine(g.npc) or false
        p.step, p.stepAt = false, stepOf[g.npc] or false
        p.current = p.stepAt ~= false and p.stepAt == curAt
        p.glow:SetShown(p.current)
        p.num:SetText(p.stepAt or rank); p.num:SetTextColor(rgb(accent())); p.num:SetShown(order); p.numBg:SetShown(order)
        p.focus = mini and g.npc == focus
        p:SetAlpha(((mine and p.ups == 0) or (mini and not p.focus)) and (mini and 0.55 or 0.35) or 1)
        p.killed = ns._DungeonKilled and ns._DungeonKilled(g.npc) or false
        ns.SetBossPortrait(p.face, g.npc)
        p.dead:SetShown(p.killed)
        if p.current then pcall(p.ring.SetVertexColor, p.ring, 1, 0.82, 0.2, 1) else pcall(p.ring.SetVertexColor, p.ring, rgb(skin().border)) end
        p.name:SetText(g.name)
        if p.ups > 0 then p.name:SetTextColor(0.45, 0.95, 0.5) else p.name:SetTextColor(1, 1, 1) end
        p:Show()
      else far[#far + 1] = g.name end
    end
  end
  -- Les passages du trajet : porte, objet à ramasser, clé… à leur place, avec leur rang
  for i, r in ipairs(route or {}) do
    local s = r.step
    if s then
      n = n + 1
      local p = pin(m, n)
      p.npc, p.title, p.mx, p.my, p.ups, p.killed = false, ns.FrEn(s.fr, s.en), s.x, s.y, 0, false
      p.best, p.rare, p.rank, p.focus = false, false, 0, false
      p.info, p.step, p.stepAt, p.current = ns.FrEn(s.dfr, s.den), s, i, i == curAt
      p.glow:SetShown(p.current)
      local kind = ns.DUNGEON_STEP_KINDS[s.kind]
      local icon = s.item and C_Item and C_Item.GetItemIconByID and select(2, pcall(C_Item.GetItemIconByID, s.item)) or nil
      if not (ns.isNum(icon) or ns.isStr(icon)) then icon = kind and kind[3] or "Interface\\Icons\\INV_Misc_Key_03" end
      p.face:SetTexture(icon)
      p.num:SetText(i); p.num:SetTextColor(rgb(accent())); p.num:SetShown(order); p.numBg:SetShown(order)
      p:SetAlpha(i < curAt and 0.5 or 1) -- (passage déjà derrière toi : estompé)
      p.dead:Hide()
      if p.current then pcall(p.ring.SetVertexColor, p.ring, 1, 0.82, 0.2, 1) else pcall(p.ring.SetVertexColor, p.ring, rgb(skin().border)) end
      p.name:SetText(p.title); p.name:SetTextColor(1, 0.86, 0.45); p:Show()
    end
  end
  -- La barre de l'étape en cours
  if route then
    local bar, r = m.bar, route[curAt]
    local title, detail = ns.FrEn("Fin du trajet", "End of the route"), ns.FrEn("Toutes les étapes sont derrière toi.", "Every step is behind you.")
    if r and r.step then title, detail = ns.FrEn(r.step.fr, r.step.en), ns.FrEn(r.step.dfr, r.step.den)
    elseif r then
      local d = ns.BOSS_DESC and ns.BOSS_DESC[r.boss]
      title = r.name or "?"
      detail = d and ns.FrEn(d[1], d[2]) or (ns.IsRareBoss(r.boss) and ns.FrEn("Rare : il n'est pas toujours là.", "Rare. Does not always spawn.")) or ns.FrEn("Boss", "Boss")
      if ns._DungeonKilled and ns._DungeonKilled(r.boss) then detail = ns.FrEn("Vaincu dans cette course.", "Defeated in this run.") end
    end
    bar.title:SetText((r and string.format(ns.FrEn("Étape %d / %d", "Step %d / %d"), curAt, #route) .. " · " or "") .. title)
    bar.title:SetTextColor(1, 0.86, 0.45); bar.detail:SetText(detail); bar.detail:SetTextColor(0.9, 0.9, 0.9)
    bar.prev:SetAlpha(curAt > 1 and 1 or 0.4); bar.next:SetAlpha(curAt <= #route and 1 or 0.4)
    bar:Show()
  else m.bar:Hide() end
  if plan.e then
    n = n + 1
    local p = pin(m, n)
    p.npc, p.title, p.mx, p.my, p.ups, p.killed = false, ns.FrEn("Entrée", "Entrance"), plan.e[1], plan.e[2], 0, false
    p.best, p.info, p.rare, p.rank, p.focus = false, false, false, 0, false
    p.step, p.stepAt, p.current = false, false, false; p.glow:Hide()
    p.num:Hide(); p.numBg:Hide(); p:SetAlpha(mini and 0.55 or 1)
    if not (p.face.SetAtlas and pcall(p.face.SetAtlas, p.face, ns.IsRaidInstance(zid) and "Raid" or "Dungeon")) then p.face:SetTexture("Interface\\Icons\\INV_Misc_Key_03") end
    p.dead:Hide(); pcall(p.ring.SetVertexColor, p.ring, rgb(skin().border))
    p.name:SetText(p.title); p.name:SetTextColor(rgb(skin().muted)); p:Show()
  end
  for i = n + 1, #m.pins do m.pins[i]:Hide() end
  m.hint:SetTextColor(rgb(skin().muted)); m.fit.label:SetTextColor(rgb(accent()))
  m.far = far
  m.hint:SetText(ns.FrEn("Clic sur un boss : son butin · molette : zoom · glisser : déplacer", "Click a boss: its loot · wheel: zoom · drag: move")
    .. (#far > 0 and (" · " .. (#far > 2 and ns.FrEn(#far .. " boss sans place connue", #far .. " bosses with no known place")
      or ns.FrEn("place non connue : ", "place unknown: ") .. table.concat(far, ", "))) or "")) -- (une seule ligne : au-delà de deux noms, ils passent au survol)
  m.hint:SetShown(not mini); m.hintTip:SetShown(not mini); m.fit:SetShown(not mini)
  m:Show()
  place(m)
  -- (le boss mis en avant passe devant les autres)
  for _, p in ipairs(m.pins) do if p:IsShown() and p.SetFrameLevel then p:SetFrameLevel((m.top:GetFrameLevel() or 1) + (p.focus and 10 or 1)) end end
end

function ns._DrawInstMap(v, zid, bosses)
  ns._InstParts.clear(v)
  if v.banner then v.banner:Hide() end -- (le bandeau du boss choisi restait sous le plan)
  local m = v.carte or build(v)
  v.carte = m
  m.again = function() ns._DrawInstMap(v, zid, bosses) end
  fill(m, zid, bosses)
  v:Show()
end
-- Petit plan de la page d'un boss (28/12/2026, « il y a moyen de mieux faire ») : où il est dans le donjon. Dessiné dans
-- « holder » ; false si le donjon n'a pas de plan ou si la place de ce boss n'est pas connue.
function ns._InstMiniMap(holder, zid, bosses, npc)
  local plan = ns.DungeonPlan(zid)
  local known = false
  for _, x in ipairs(plan and plan.boss or {}) do if x[1] == npc then known = true end end
  if not known then return false end
  local m = rawget(holder, "carte")
  if not m then m = build(holder); m.mini = true; rawset(holder, "carte", m) end
  fill(m, zid, bosses, npc)
  return true
end
-- Boss vaincu pendant que la carte est ouverte : sa croix tout de suite
function ns._InstMapKill(npc)
  local m = hub and hub.instView and hub.instView.carte
  if not (m and m:IsVisible()) then return end
  for _, p in ipairs(m.pins) do if p:IsShown() and p.npc == npc then p.killed = true; p.dead:Show() end end
  -- (le trajet avance : l'étape qui suit ce boss devient l'étape en cours)
  if m.route and m.again then m.again() end
end
end)
