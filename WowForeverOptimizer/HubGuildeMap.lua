local _, ns = ...
-- Guilde, onglet « Carte » : un continent (ou le monde) avec les membres en ligne. Positions : GuildMap.lua.
-- Fond : les tuiles de la carte du jeu (C_Map.GetMapArtLayers et GetMapArtLayerTextures), posées comme le fait
-- MapCanvasDetailLayerMixin:RefreshDetailTiles dans l'interface de Forever (rangée par rangée, de gauche à droite).
ns.DeferModule("guild", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GUILD_TABS = ns._GuildTabs
if not GUILD_TABS then return end

local FOOT_H, DOT, LABELS_MAX = 46, 14, 24

-- Fiche d'un membre (comme depuis les autres onglets) : « ← Retour » ramène à la carte
local function openSheet(name)
  if hub.gtab ~= "members" or not hub.gMember then hub.gBack = hub.gtab end
  hub.gtab, hub.gMember, hub.query = "members", name, nil
  resetScroll(); ns:ShowHub("guild")
end
local function tabShown()
  return hub and hub:IsShown() and hub.page == "guild" and hub.gtab == "map" and hub.gmap and hub.gmap:IsShown() and hub.gMapID
end

local function buildMap()
  local f = CreateFrame("Frame", nil, hub.body)
  f:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, LIST_TOP); f:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", -2, 4)
  f.view = CreateFrame("Frame", nil, f)
  pcall(f.view.SetClipsChildren, f.view, true)
  f.back = f.view:CreateTexture(nil, "BACKGROUND", nil, -8); f.back:SetAllPoints(); f.back:SetColorTexture(0, 0, 0, 0.6)
  f.tiles, f.dots = {}, {}
  f.pins = CreateFrame("Frame", nil, f.view); f.pins:SetAllPoints()
  f.pins:SetFrameLevel((f.view:GetFrameLevel() or 0) + 5)
  f.empty = text(f.pins, "GameFontHighlight", 13); f.empty:SetPoint("CENTER"); f.empty:SetTextColor(0.85, 0.85, 0.9)
  f.foot = text(f, "GameFontHighlightSmall", 11); f.foot:SetPoint("BOTTOMLEFT", 2, 0); f.foot:SetPoint("RIGHT", -2, 0)
  f.foot:SetJustifyH("LEFT"); f.foot:SetWordWrap(true); f.foot:SetTextColor(0.6, 0.6, 0.65)
  f.tileKey, f.vw, f.vh = false, 0, 0
  return f
end

-- Fond de la carte, à la plus grande taille qui tient au-dessus du bas de page
local function drawTiles(f, mapID)
  local W = f:GetWidth(); if not (ns.isNum(W) and W > 100) then W = BODY_W - 2 end
  local H = f:GetHeight(); if not (ns.isNum(H) and H > 100) then H = 480 end
  H = H - FOOT_H
  local okL, layers = pcall(C_Map.GetMapArtLayers, mapID)
  local L = okL and type(layers) == "table" and type(layers[1]) == "table" and layers[1] or {}
  local lw, lh = ns.isNum(L.layerWidth) and L.layerWidth or 1002, ns.isNum(L.layerHeight) and L.layerHeight or 668
  local tw, th = ns.isNum(L.tileWidth) and L.tileWidth or 256, ns.isNum(L.tileHeight) and L.tileHeight or 256
  local s = math.min(W / lw, H / lh)
  local vw, vh = math.floor(lw * s), math.floor(lh * s)
  f.view:ClearAllPoints(); f.view:SetSize(vw, vh); f.view:SetPoint("TOP", f, "TOP", 0, 0)
  f.vw, f.vh = vw, vh
  local key = mapID .. ":" .. vw .. "x" .. vh
  if f.tileKey == key then return end
  f.tileKey = key
  local okT, tex = pcall(C_Map.GetMapArtLayerTextures, mapID, 1)
  tex = okT and type(tex) == "table" and tex or {}
  local cols, rows = math.ceil(lw / tw), math.ceil(lh / th)
  for row = 1, rows do
    for col = 1, cols do
      local i = (row - 1) * cols + col
      local t = f.tiles[i]
      if not t then t = f.view:CreateTexture(nil, "BACKGROUND", nil, -7); f.tiles[i] = t end
      t:ClearAllPoints(); t:SetSize(tw * s, th * s)
      t:SetPoint("TOPLEFT", f.view, "TOPLEFT", (col - 1) * tw * s, -(row - 1) * th * s)
      if tex[i] then t:SetTexture(tex[i], nil, nil, "TRILINEAR"); t:Show() else t:Hide() end
    end
  end
  for i = cols * rows + 1, #f.tiles do f.tiles[i]:Hide() end
end

-- Membres qui ne sont pas sur cette carte : par continent, en champ de bataille, position inconnue
local function elsewhere(off)
  local groups, order = {}, {}
  for _, m in ipairs(off) do
    local where
    if m.kind == "p" then where = "en champ de bataille"
    elseif m.map then
      local c = ns.GuildMapContinentOf(m.map)
      local ci = c and ns.GuildMapInfo(c)
      where = ci and ci.name or "ailleurs"
    else where = "position inconnue" end
    if not groups[where] then groups[where] = {}; order[#order + 1] = where end
    table.insert(groups[where], ns.ShortName(m.name))
  end
  local parts = {}
  for _, w in ipairs(order) do parts[#parts + 1] = w .. " : " .. table.concat(groups[w], ", ") end
  return parts
end

-- Points des membres sur la carte ; plusieurs au même endroit (entrée d'un donjon, centre d'une zone) : en rosace
local function drawDots(f, mapID)
  local on, off = ns:GuildMapMembers(mapID)
  local stack = {}
  for i, m in ipairs(on) do
    local d = f.dots[i]
    if not d then
      d = ns.GuildMapDot(f.pins, DOT); d.openSheet = true
      d:SetScript("OnClick", function(self) if self.member then GameTooltip:Hide(); openSheet(self.member.name) end end)
      d.label = text(f.pins, "GameFontHighlightSmall", 10); d.label:SetWordWrap(false)
      f.dots[i] = d
    end
    ns.GuildMapPaint(d, m)
    local k = math.floor(m.x * 120) .. ":" .. math.floor(m.y * 120)
    local j = stack[k] or 0
    stack[k] = j + 1
    local ox, oy = 0, 0
    if j > 0 then
      local a, r = j * 2.4, 7 + 3 * math.floor(j / 6)
      ox, oy = math.cos(a) * r, math.sin(a) * r
    end
    d:ClearAllPoints(); d:SetPoint("CENTER", f.pins, "TOPLEFT", m.x * f.vw + ox, -m.y * f.vh + oy)
    d:Show()
    if #on <= LABELS_MAX then
      d.label:SetText(ns.ShortName(m.name)); d.label:SetTextColor(ns.GuildMapClassRGB(m.class))
      d.label:ClearAllPoints(); d.label:SetPoint("LEFT", d, "RIGHT", 2, 0); d.label:Show()
    else d.label:Hide() end
  end
  for i = #on + 1, #f.dots do f.dots[i]:Hide(); f.dots[i].label:Hide() end
  return on, off
end

-- Points, bas de page et sous-titre (aussi toutes les 10 s et à chaque position reçue, carte ouverte)
local function fill(f)
  local on, off = drawDots(f, hub.gMapID)
  local others = 0
  for _, m in ipairs(on) do if not m.me then others = others + 1 end end
  f.empty:SetText(others == 0 and "Personne d'autre de la guilde en ligne sur cette carte." or "")
  local parts = elsewhere(off)
  -- (textes de la fenêtre : traduits à l'affichage)
  local where = #parts > 0 and ("Ailleurs — " .. table.concat(parts, " · ")) or false
  f.foot:SetText((where and (where .. "\n") or "")
    .. "Contour doré : en donjon ou en raid (montré à l'entrée) · point pâle : sa zone seulement (sans l'addon ou sans partage) · contour blanc : toi.")
  hub.pageSub:SetText((others > 0 and (others .. (others > 1 and " membres sur cette carte. " or " membre sur cette carte. ")) or "")
    .. "Survol : où ; clic : sa fiche.")
end
ns._GuildMapRedraw = function()
  if tabShown() then fill(hub.gmap) end
end

local rosterAsk = -1e9
GUILD_TABS.map = function()
  for _, r in ipairs(hub.rows) do r:Hide() end
  hub.free:SetText(""); hub.scroll:Hide()
  hub.gmap = hub.gmap or buildMap()
  local f = hub.gmap
  f:Show()
  -- Liste de guilde du jeu : zones des membres sans l'addon remises à jour (le jeu limite la fréquence)
  if GetTime() - rosterAsk > 30 then
    rosterAsk = GetTime()
    if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) end
  end
  local idx = ns:GuildMapIndex()
  local choices = {}
  for _, c in ipairs(idx.conts) do choices[#choices + 1] = { id = c.id, name = c.name } end
  if idx.world then
    local wi = ns.GuildMapInfo(idx.world)
    choices[#choices + 1] = { id = idx.world, name = wi and wi.name or "Monde" }
  end
  local valid = false
  for _, c in ipairs(choices) do if c.id == hub.gMapID then valid = true end end
  if not valid then
    -- Au départ : ton continent
    local me = ns:GuildMapMyPosition()
    hub.gMapID = (me and me.map and ns.GuildMapContinentOf(me.map)) or (choices[1] and choices[1].id) or false
  end
  if not hub.gMapID then
    f.view:Hide(); f.foot:SetText("")
    f.empty:SetParent(f); f.empty:ClearAllPoints(); f.empty:SetPoint("CENTER")
    f.empty:SetText("La carte du monde n'est pas disponible pour l'instant : ouvre-la une fois dans le jeu (touche M).")
    hub.pageSub:SetText("")
    return {}, "BOARD"
  end
  f.view:Show(); f.empty:SetParent(f.pins); f.empty:ClearAllPoints(); f.empty:SetPoint("CENTER")
  -- Un bouton par continent, et le monde ; entre parenthèses : membres en ligne qui y sont
  local _, all = ns:GuildMapMembers(nil)
  local counts, total = {}, 0
  for _, m in ipairs(all) do
    local c = m.map and ns.GuildMapContinentOf(m.map)
    if c then counts[c] = (counts[c] or 0) + 1; total = total + 1 end
  end
  for i, c in ipairs(choices) do
    local n = (c.id == idx.world) and total or (counts[c.id] or 0)
    toolButton(i, c.name .. (n > 0 and (" (" .. n .. ")") or ""), 110, function() hub.gMapID = c.id; ns:ShowHub("guild") end, hub.gMapID == c.id)
  end
  drawTiles(f, hub.gMapID)
  fill(f)
  return {}, "BOARD"
end
end)
