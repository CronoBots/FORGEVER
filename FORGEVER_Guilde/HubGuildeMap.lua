local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Guilde : la table partagée de FORGEVER, Data.lua)
-- Guilde, onglet « Carte » : une seule carte, le monde, avec les membres en ligne. Positions : GuildMap.lua.
-- Fond : les tuiles de la carte du jeu (C_Map.GetMapArtLayers et GetMapArtLayerTextures), posées comme le fait
-- MapCanvasDetailLayerMixin:RefreshDetailTiles dans l'interface de Forever (rangée par rangée, de gauche à droite).
-- Sur le monde, chaque continent est redessiné avec sa propre carte (zones et frontières) : sa partie terrestre
-- (réunion des rectangles de ses zones), posée à la place que lui donne le jeu sur le monde (C_Map.GetMapRectOnMap,
-- le calcul qui place aussi les points des membres), bords fondus dans la carte du monde.
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GUILD_TABS = ns._GuildTabs
if not GUILD_TABS then return end

local DOT, LABELS_MAX = 9, 24
-- Continents posés sur le monde : marge autour des zones (part du continent), largeur du fondu (part de la plus
-- petite dimension du continent découpé), tranches du fondu en hauteur
local PAD, FEATHER, SLICES = 0.01, 0.08, 6
-- Nom du continent peint sur la carte du monde, en partie hors de ses zones : le continent redessiné le couvre
-- aussi, sinon on lit deux fois son nom (Royaumes de l'Est : nom du monde à l'ouest de la côte, décalé de celui de
-- la carte du continent ; constaté en jeu le 09/12/2026). En part de la carte du monde : gauche, droite, haut, bas.
local EXTEND = { [1415] = { 0.09, 0, 0, 0 } }
-- Liste des membres en ligne à droite de la carte : largeur, écart, hauteur d'une ligne, lignes visibles
local SIDE_W, SIDE_GAP, SIDE_ROW, SIDE_N = 236, 18, 34, 15

-- Fiche d'un membre (comme depuis les autres onglets) : « ← Retour » ramène à la carte
local openSheet = ns._GuildOpenSheet
local function tabShown()
  return hub and hub:IsShown() and hub.page == "guild" and hub.gtab == "map" and hub.gmap and hub.gmap:IsShown() and hub.gMapID
end

local function buildMap()
  local f = CreateFrame("Frame", nil, hub.body)
  f.view = CreateFrame("Frame", nil, f)
  pcall(f.view.SetClipsChildren, f.view, true)
  f.back = f.view:CreateTexture(nil, "BACKGROUND", nil, -8); f.back:SetAllPoints(); f.back:SetColorTexture(0, 0, 0, 0.6)
  f.tiles, f.pieces, f.dots = {}, {}, {}
  f.pins = CreateFrame("Frame", nil, f.view); f.pins:SetAllPoints()
  f.pins:SetFrameLevel((f.view:GetFrameLevel() or 0) + 5)
  f.empty = text(f.pins, "GameFontHighlight", 13); f.empty:SetPoint("CENTER"); f.empty:SetTextColor(0.85, 0.85, 0.9)
  f.tileKey, f.vw, f.vh = false, 0, 0
  -- À droite : qui est en ligne et dans quelle zone. Survol : son point est entouré sur la carte ; clic : sa fiche
  f.halo = f.pins:CreateTexture(nil, "BACKGROUND"); f.halo:SetTexture(MEDIA .. "circle"); f.halo:SetSize(30, 30); f.halo:Hide()
  local l = CreateFrame("Frame", nil, f); l:SetSize(SIDE_W, 10)
  l:SetPoint("TOPRIGHT", 0, 0); l:SetPoint("BOTTOMRIGHT", 0, 0)
  l.head = text(l, "GameFontNormal", 13, "bold"); l.head:SetPoint("TOPLEFT", 12, -10)
  l.count = text(l, "GameFontHighlightSmall", 11, "medium"); l.count:SetPoint("TOPRIGHT", -12, -12)
  l.rows, l.off, l.data, l.dots = {}, 0, {}, {}
  l:EnableMouseWheel(true)
  l:SetScript("OnMouseWheel", function(self, d) self.off = self.off - d * 2; ns._GuildMapList(f) end)
  f.list = l
  return f
end

-- Une ligne de la liste : emblème de classe, nom, zone
local function listRow(f, i)
  local l = f.list
  local r = CreateFrame("Button", nil, l)
  r:SetHeight(SIDE_ROW - 2); r:SetPoint("TOPLEFT", 6, -34 - (i - 1) * SIDE_ROW); r:SetPoint("RIGHT", -6, 0)
  r.hl = roundRect(r, "BACKGROUND", 2, 6); r.hl:SetShown(false)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(22, 22); r.icon:SetPoint("LEFT", 6, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.name = text(r, "GameFontHighlight", 12, "medium"); r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 2); r.name:SetPoint("RIGHT", -6, 0); r.name:SetWordWrap(false)
  r.zone = text(r, "GameFontHighlightSmall", 11); r.zone:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, -2); r.zone:SetPoint("RIGHT", -6, 0); r.zone:SetWordWrap(false)
  r.m = false
  r:SetScript("OnEnter", function(self)
    self.hl:SetColor(rgb(skin().hover)); self.hl:SetShown(true)
    local d = self.m and l.dots[self.m.name]
    if d then
      f.halo:ClearAllPoints(); f.halo:SetPoint("CENTER", d, "CENTER")
      local a = accent(); f.halo:SetVertexColor(a[1], a[2], a[3], 0.75); f.halo:Show()
    end
  end)
  r:SetScript("OnLeave", function(self) self.hl:SetShown(false); f.halo:Hide() end)
  r:SetScript("OnClick", function(self) if self.m then openSheet(self.m.name) end end)
  l.rows[i] = r
  return r
end
-- Liste des connectés, toi d'abord ; ceux que la carte ne sait pas placer sont à la fin, estompés
ns._GuildMapList = function(f)
  local l, s = f.list, skin()
  ns._Well(l, 0, 0, 0, 0) -- (sur la colonne foncée de la page)
  l.head:SetText("En ligne"); l.head:SetTextColor(rgb(skin().text))
  l.count:SetText(tostring(#l.data)); l.count:SetTextColor(rgb(s.muted))
  l.off = math.max(0, math.min(l.off, #l.data - SIDE_N))
  for i = 1, SIDE_N do
    local m, r = l.data[l.off + i], l.rows[i]
    if m then
      r = r or listRow(f, i)
      r.m = m
      r.icon:SetTexture(classIcon(m.class))
      r.name:SetText(ns.ShortName(m.name)); r.name:SetTextColor(ns.GuildMapClassRGB(m.class))
      r.zone:SetText(ns.isStr(m.zone) and m.zone ~= "" and m.zone or "Zone inconnue"); r.zone:SetTextColor(rgb(s.muted))
      r:SetAlpha(m.x and 1 or 0.6)
      r:Show()
    elseif r then r.m = false; r:Hide() end
  end
end

-- Dessin d'une carte du jeu : taille de la couche, des tuiles, et les tuiles
local function artOf(mapID)
  local okL, layers = pcall(C_Map.GetMapArtLayers, mapID)
  local L = okL and type(layers) == "table" and type(layers[1]) == "table" and layers[1] or {}
  local function n(v, d) return ns.isNum(v) and v > 0 and v or d end
  local okT, tex = pcall(C_Map.GetMapArtLayerTextures, mapID, 1)
  return { lw = n(L.layerWidth, 1002), lh = n(L.layerHeight, 668), tw = n(L.tileWidth, 256), th = n(L.tileHeight, 256),
    tex = okT and type(tex) == "table" and tex or {} }
end

-- Rectangle d'une carte sur une autre (gauche, droite, haut, bas)
local function rectOn(map, target)
  if not (C_Map and C_Map.GetMapRectOnMap) then return nil end
  local ok, l, r, t, b = pcall(C_Map.GetMapRectOnMap, map, target)
  if ok and ns.isNum(l) and ns.isNum(r) and ns.isNum(t) and ns.isNum(b) and r > l and b > t then return l, r, t, b end
end

-- Partie terrestre d'un continent, sur sa propre carte : réunion des rectangles de ses zones, plus une marge
local lands = {}
local function landOf(cont)
  if lands[cont] ~= nil then return lands[cont] end
  local idx = ns:GuildMapIndex()
  local u0, u1, v0, v1
  for _, z in pairs(idx.zones) do
    if z.cont == cont and z.map ~= cont then
      local l, r, t, b = rectOn(z.map, cont)
      -- (une zone posée loin hors du continent ne l'agrandit pas)
      if l and l > -0.1 and r < 1.1 and t > -0.1 and b < 1.1 then
        u0, u1 = math.min(u0 or l, l), math.max(u1 or r, r)
        v0, v1 = math.min(v0 or t, t), math.max(v1 or b, b)
      end
    end
  end
  local res = false
  if u0 and u1 - u0 > 0.05 and v1 - v0 > 0.05 then
    res = { math.max(0, u0 - PAD), math.min(1, u1 + PAD), math.max(0, v0 - PAD), math.min(1, v1 + PAD) }
  end
  if idx.ok then lands[cont] = res end
  return res
end

-- Transparence d'un morceau, de gauche (a1) à droite (a2)
local function setAlpha(t, a1, a2)
  if math.abs(a1 - a2) < 0.005 then t:SetVertexColor(1, 1, 1, a1); return end
  if not (CreateColor and pcall(t.SetGradient, t, "HORIZONTAL", CreateColor(1, 1, 1, a1), CreateColor(1, 1, 1, a2))) then
    t:SetVertexColor(1, 1, 1, (a1 + a2) / 2)
  end
end

-- Coupes triées, sans doublon
local function cuts(list)
  table.sort(list)
  local out = {}
  for _, v in ipairs(list) do if not out[1] or v - out[#out] > 0.01 then out[#out + 1] = v end end
  return out
end

-- Un continent détaillé sur le monde. Découpé en morceaux : un par tuile du jeu, et la bande du bord en plus
-- (en largeur : dégradé exact ; en hauteur : par tranches). n : morceaux déjà posés ; rend le nouveau total.
local function drawContinent(f, cont, world, n)
  local l, r, t, b = rectOn(cont, world)
  local land = l and landOf(cont)
  if not land then return n end
  local A = artOf(cont)
  if not next(A.tex) then return n end
  local sx, sy = (r - l) * f.vw / A.lw, (b - t) * f.vh / A.lh
  local ox, oy = l * f.vw, t * f.vh
  local e = EXTEND[cont] or { 0, 0, 0, 0 }
  local u0, u1 = math.max(0, land[1] - e[1] / (r - l)), math.min(1, land[2] + e[2] / (r - l))
  local v0, v1 = math.max(0, land[3] - e[3] / (b - t)), math.min(1, land[4] + e[4] / (b - t))
  local X0, X1, Y0, Y1 = u0 * A.lw, u1 * A.lw, v0 * A.lh, v1 * A.lh
  local F = math.max(1, FEATHER * math.min(X1 - X0, Y1 - Y0))
  local function ramp(v, lo, hi)
    local d = math.min(v - lo, hi - v) / F
    return d <= 0 and 0 or (d >= 1 and 1 or d)
  end
  local xs, ys = { X0, X0 + F, X1 - F, X1 }, { Y0, Y1 }
  for i = 1, SLICES do ys[#ys + 1] = Y0 + F * i / SLICES; ys[#ys + 1] = Y1 - F * i / SLICES end
  for k = 1, math.ceil(A.lw / A.tw) do local x = k * A.tw; if x > X0 and x < X1 then xs[#xs + 1] = x end end
  for k = 1, math.ceil(A.lh / A.th) do local y = k * A.th; if y > Y0 and y < Y1 then ys[#ys + 1] = y end end
  xs, ys = cuts(xs), cuts(ys)
  local cols = math.ceil(A.lw / A.tw)
  for j = 1, #ys - 1 do
    local y0, y1 = ys[j], ys[j + 1]
    local yc = (y0 + y1) / 2
    local bv, row = ramp(yc, Y0, Y1), math.floor(yc / A.th)
    for i = 1, #xs - 1 do
      local x0, x1 = xs[i], xs[i + 1]
      local aL, aR = ramp(x0, X0, X1) * bv, ramp(x1, X0, X1) * bv
      local col = math.floor((x0 + x1) / 2 / A.tw)
      local file = A.tex[row * cols + col + 1]
      if file and aL + aR > 0.002 then
        n = n + 1
        local p = f.pieces[n]
        if not p then p = f.view:CreateTexture(nil, "BACKGROUND", nil, -6); f.pieces[n] = p end
        p:SetTexture(file, nil, nil, "TRILINEAR")
        local tx, ty = col * A.tw, row * A.th
        p:SetTexCoord((x0 - tx) / A.tw, (x1 - tx) / A.tw, (y0 - ty) / A.th, (y1 - ty) / A.th)
        p:ClearAllPoints(); p:SetSize((x1 - x0) * sx, (y1 - y0) * sy)
        p:SetPoint("TOPLEFT", f.view, "TOPLEFT", ox + x0 * sx, -(oy + y0 * sy))
        setAlpha(p, aL, aR)
        p:Show()
      end
    end
  end
  return n
end

-- Fond de la carte, à la plus grande taille qui tient dans la page, à gauche de la liste ; sur le monde, les continents
-- détaillés par-dessus
local function drawTiles(f, mapID)
  local W = f:GetWidth(); if not (ns.isNum(W) and W > 100) then W = BODY_W - 2 end
  W = W - SIDE_W - SIDE_GAP
  local H = f:GetHeight(); if not (ns.isNum(H) and H > 100) then H = 540 end
  local A = artOf(mapID)
  local s = math.min(W / A.lw, H / A.lh)
  local vw, vh = math.floor(A.lw * s), math.floor(A.lh * s)
  f.view:ClearAllPoints(); f.view:SetSize(vw, vh); f.view:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  -- (la liste prend la place qui reste)
  f.list:SetWidth(math.max(SIDE_W, W + SIDE_W - vw))
  f.vw, f.vh = vw, vh
  local idx = ns:GuildMapIndex()
  local key = mapID .. ":" .. vw .. "x" .. vh .. ":" .. tostring(idx.ok)
  if f.tileKey == key then return end
  f.tileKey = key
  local cols, rows = math.ceil(A.lw / A.tw), math.ceil(A.lh / A.th)
  for row = 1, rows do
    for col = 1, cols do
      local i = (row - 1) * cols + col
      local t = f.tiles[i]
      if not t then t = f.view:CreateTexture(nil, "BACKGROUND", nil, -7); f.tiles[i] = t end
      t:ClearAllPoints(); t:SetSize(A.tw * s, A.th * s)
      t:SetPoint("TOPLEFT", f.view, "TOPLEFT", (col - 1) * A.tw * s, -(row - 1) * A.th * s)
      if A.tex[i] then t:SetTexture(A.tex[i], nil, nil, "TRILINEAR"); t:Show() else t:Hide() end
    end
  end
  for i = cols * rows + 1, #f.tiles do f.tiles[i]:Hide() end
  local n = 0
  if mapID == idx.world then
    for _, c in ipairs(idx.conts) do n = drawContinent(f, c.id, mapID, n) end
  end
  for i = n + 1, #f.pieces do f.pieces[i]:Hide() end
end

-- Points des membres sur la carte ; plusieurs au même endroit (entrée d'un donjon, centre d'une zone) : en rosace
local function drawDots(f, mapID)
  local on, off = ns:GuildMapMembers(mapID)
  local stack, put = {}, {}
  f.list.dots = {}
  for i, m in ipairs(on) do
    local d = f.dots[i]
    if not d then
      d = ns.GuildMapDot(f.pins, DOT); d.openSheet = true
      d:SetScript("OnClick", function(self) if self.member then GameTooltip:Hide(); openSheet(self.member.name) end end)
      d.label = text(f.pins, "GameFontHighlightSmall", 11, "medium"); d.label:SetWordWrap(false)
      -- (capture du 29/12/2026 : un nom vert de chasseur sur le jaune de la carte ne se lisait pas ; un fond sombre dessous)
      d.labelBg = f.pins:CreateTexture(nil, "ARTWORK")
      d.labelBg:SetColorTexture(0.03, 0.04, 0.08, 0.72)
      d.labelBg:SetPoint("TOPLEFT", d.label, "TOPLEFT", -3, 2); d.labelBg:SetPoint("BOTTOMRIGHT", d.label, "BOTTOMRIGHT", 3, -2)
      f.dots[i] = d
    end
    ns.GuildMapPaint(d, m)
    f.list.dots[m.name] = d
    local k = math.floor(m.x * 120) .. ":" .. math.floor(m.y * 120)
    local j = stack[k] or 0
    stack[k] = j + 1
    local ox, oy = 0, 0
    if j > 0 then
      local a, r = j * 2.4, 5 + 2 * math.floor(j / 6)
      ox, oy = math.cos(a) * r, math.sin(a) * r
    end
    d:ClearAllPoints(); d:SetPoint("CENTER", f.pins, "TOPLEFT", m.x * f.vw + ox, -m.y * f.vh + oy)
    d:Show()
    if #on <= LABELS_MAX then
      d.label:SetText(ns.ShortName(m.name)); d.label:SetTextColor(ns.GuildMapClassRGB(m.class))
      d.label:Show(); d.labelBg:Show()
      put[#put + 1] = { d = d, x = m.x * f.vw + ox, y = m.y * f.vh + oy }
    else d.label:Hide(); d.labelBg:Hide() end
  end
  -- Noms : à droite du point, sinon à gauche, dessous ou dessus, là où ils n'en couvrent pas un autre
  local taken = {}
  for _, p in ipairs(put) do taken[#taken + 1] = { p.x - 5, p.x + 5, p.y - 5, p.y + 5, p } end
  for _, p in ipairs(put) do
    local w = p.d.label:GetStringWidth()
    w = ns.isNum(w) and w > 0 and w or 70
    local best, low
    for _, s in ipairs({ { "LEFT", "RIGHT", 2, 0, p.x + 7, p.y - 6 }, { "RIGHT", "LEFT", -2, 0, p.x - 7 - w, p.y - 6 },
      { "TOP", "BOTTOM", 0, -1, p.x - w / 2, p.y + 6 }, { "BOTTOM", "TOP", 0, 1, p.x - w / 2, p.y - 18 } }) do
      local x0, y0, hits = s[5], s[6], 0
      for _, t in ipairs(taken) do if t[5] ~= p and x0 < t[2] and x0 + w > t[1] and y0 < t[4] and y0 + 12 > t[3] then hits = hits + 1 end end
      if x0 < 0 or x0 + w > f.vw then hits = hits + 1 end
      if not low or hits < low then best, low = s, hits end
    end
    p.d.label:ClearAllPoints(); p.d.label:SetPoint(best[1], p.d, best[2], best[3], best[4])
    taken[#taken + 1] = { best[5], best[5] + w, best[6], best[6] + 12 }
  end
  for i = #on + 1, #f.dots do f.dots[i]:Hide(); f.dots[i].label:Hide(); f.dots[i].labelBg:Hide() end
  return on, off
end

-- Points et sous-titre (aussi toutes les 10 s et à chaque position reçue, carte ouverte) ; rien sous la carte
local function fill(f)
  local on, off = drawDots(f, hub.gMapID)
  local data = {}
  for _, m in ipairs(on) do if m.me then table.insert(data, 1, m) else data[#data + 1] = m end end
  for _, m in ipairs(off) do data[#data + 1] = m end
  f.list.data = data
  ns._GuildMapList(f)
  local others = 0
  for _, m in ipairs(on) do if not m.me then others = others + 1 end end
  f.empty:SetText(others == 0 and "Personne d'autre de la guilde en ligne sur cette carte." or "")
  hub.pageSub:SetText((others > 0 and (others .. (others > 1 and " autres membres sur cette carte. " or " autre membre sur cette carte. ")) or "")
    .. "Survol : où ; clic : sa fiche.")
end
ns._GuildMapRedraw = function()
  if tabShown() then fill(hub.gmap) end
end
-- Positions reçues en rafale (connexion d'un membre : tous les autres répondent) : un seul redessin
local redrawPending = false
ns._GuildMapRedrawSoon = function()
  if redrawPending or not tabShown() then return end
  redrawPending = true
  C_Timer.After(0.5, function() redrawPending = false; pcall(ns._GuildMapRedraw) end)
end

local rosterAsk = -1e9
GUILD_TABS.map = function()
  ns._HideRows()
  hub.free:SetText(""); hub.scroll:Hide()
  hub.gmap = hub.gmap or buildMap()
  local f = hub.gmap
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP); f:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", 0, 0)
  f:Show()
  -- Liste de guilde du jeu : zones de ceux qui ne partagent pas leur position remises à jour (le jeu limite la fréquence)
  if GetTime() - rosterAsk > 30 then
    rosterAsk = GetTime()
    if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
  end
  -- Une seule carte : le monde (Azeroth) ; sans carte du monde, ton continent
  local idx = ns:GuildMapIndex()
  local me = ns:GuildMapMyPosition()
  hub.gMapID = idx.world or (me and me.map and ns.GuildMapContinentOf(me.map)) or (idx.conts[1] and idx.conts[1].id) or false
  if not hub.gMapID then
    f.view:Hide(); f.list:Hide()
    f.empty:SetParent(f); f.empty:ClearAllPoints(); f.empty:SetPoint("CENTER")
    f.empty:SetText("La carte du monde n'est pas disponible pour l'instant : ouvre-la une fois dans le jeu (touche M).")
    hub.pageSub:SetText("")
    return {}, "BOARD"
  end
  f.view:Show(); f.list:Show(); f.empty:SetParent(f.pins); f.empty:ClearAllPoints(); f.empty:SetPoint("CENTER")
  drawTiles(f, hub.gMapID)
  fill(f)
  return {}, "BOARD"
end
end)
