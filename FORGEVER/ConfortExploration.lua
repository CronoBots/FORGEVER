local ADDON, ns = ...

-- Confort : exploration. Zones pas encore explorées sur la carte du monde, carte transparente en marchant, niveaux
-- conseillés des zones. Comportements étudiés dans OneForAll (GPL-3), écrits ici pour FORGEVER.
-- La carte du jeu n'est jamais modifiée : on dessine par-dessus, une fois qu'elle a fini.
-- (Carte de l'intérieur des donjons : le client WoW Forever n'en contient aucune, rien à afficher pour l'instant.)

local function str(v) return ns.isStr(v) and v or nil end
local function num(v) return ns.isNum(v) and v or nil end
local function nearest(list, v)
  local best
  for _, o in ipairs(list) do if not best or math.abs(o[1] - v) < math.abs(best - v) then best = o[1] end end
  return best
end

local OPACITY = { { 25, "25 %" }, { 50, "50 %" }, { 75, "75 %" }, { 100, "100 %" } }
local FADE = { { 20, "20 %" }, { 30, "30 %" }, { 40, "40 %" }, { 50, "50 %" }, { 60, "60 %" }, { 70, "70 %" }, { 80, "80 %" } }
local TINTS = { red = { 1, 0.6, 0.6 }, gold = { 1, 0.9, 0.5 }, blue = { 0.6, 0.6, 1 }, green = { 0.6, 1, 0.6 }, grey = { 0.6, 0.6, 0.6 } }

ns.ConfortDefine("carte", "Exploration", {
  { key = "mapFog", label = "Voir les zones pas encore explorées", desc = "La carte montre aussi les endroits où tu n'es jamais allé. La teinte les distingue des autres.", def = false, ofa = "mapFog", ofaDef = true,
    more = { { key = "mapFogAlpha", kind = "choice", options = OPACITY, def = 100, ofa = "mapFogAlpha", ofaDef = 100, fromOfa = function(v) return tonumber(v) and nearest(OPACITY, tonumber(v)) or nil end },
      { key = "mapFogTint", kind = "choice", def = "off", ofa = "mapFogTint",
        options = { { "off", "Sans teinte" }, { "blue", "Bleue" }, { "gold", "Dorée" }, { "green", "Verte" }, { "red", "Rouge" }, { "grey", "Grise" } } } } },
  { key = "mapFade", cvar = "mapFade", cvarCombat = true, label = "Carte transparente en marchant", desc = "Le réglage du jeu. Elle redevient opaque à l'arrêt ou sous ta souris.",
    more = { { key = "mapFadeAlpha", kind = "choice", options = FADE, def = 50, ofa = "mapFadeAlpha", ofaDef = 50, fromOfa = function(v) return tonumber(v) and nearest(FADE, tonumber(v)) or nil end } } },
  { key = "mapZoneLevel", label = "Niveaux conseillés des zones", desc = "En haut à droite de la carte, et à côté du nom de la zone survolée sur le continent.", def = false, ofa = "mapZoneLevel", ofaDef = true },
})

local function mapShown() return type(WorldMapFrame) == "table" and WorldMapFrame:IsShown() end
local function mapID() return mapShown() and num(WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()) or nil end

---------------------------------------------------------------------------
-- Zones pas encore explorées
---------------------------------------------------------------------------
-- Le jeu ne dessine que les morceaux de carte explorés, sur une « épingle » à la taille de la carte. Après lui, les
-- morceaux qui manquent sont dessinés au même endroit, avec le même découpage (ConfortBrouillardData.lua).
local fog = { used = 0, tex = {} }
local pieces = {} -- [dessin de la carte] = { { w, h, x, y, images } }, lu à la première ouverture
local function piecesOf(art)
  local list = pieces[art]
  if list then return list end
  list = {}
  for w, h, x, y, files in ((ns.CONFORT_FOG or {})[art] or ""):gmatch("(%d+),(%d+),(%-?%d+),(%-?%d+),([%d:%+]+)") do
    local ids = {}
    for sign, id in files:gmatch("([:%+]?)(%d*)") do
      if id ~= "" then ids[#ids + 1] = tonumber(id) elseif sign == "+" then ids[#ids + 1] = ids[#ids] + 1 end
    end
    list[#list + 1] = { w = tonumber(w), h = tonumber(h), x = tonumber(x), y = tonumber(y), ids = ids }
  end
  pieces[art] = list
  return list
end
-- Les images du jeu ont des côtés de 16, 32, 64, 128 ou 256 points ; le dernier morceau n'en remplit qu'une partie
local function fileSize(px) local s = 16; while s < px do s = s * 2 end return s end
local function drawFog()
  for i = 1, fog.used do fog.tex[i]:Hide() end
  fog.used = 0
  local id = fog.pin and ns:ConfortOn("mapFog") and mapID()
  local art = id and C_Map.GetMapArtID and C_Map.GetMapArtID(id)
  local list = art and piecesOf(art)
  if not list or #list == 0 then return end
  local layers = C_Map.GetMapArtLayers and C_Map.GetMapArtLayers(id)
  local layer = type(layers) == "table" and layers[1]
  local TW, TH = layer and num(layer.tileWidth) or 256, layer and num(layer.tileHeight) or 256
  local seen = {}
  local got = C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures and C_MapExplorationInfo.GetExploredMapTextures(id)
  for _, e in ipairs(got or {}) do seen[e.offsetX .. "," .. e.offsetY] = true end
  local alpha, tint = (tonumber(ns:Confort("mapFogAlpha")) or 100) / 100, TINTS[ns:Confort("mapFogTint")] or { 1, 1, 1 }
  for _, o in ipairs(list) do
    if not seen[o.x .. "," .. o.y] then
      local wide, tall = math.ceil(o.w / TW), math.ceil(o.h / TH)
      for k, file in ipairs(o.ids) do
        local col, row = (k - 1) % wide, math.floor((k - 1) / wide)
        local pw, ph = math.min(TW, o.w - col * TW), math.min(TH, o.h - row * TH)
        if row < tall and pw > 0 and ph > 0 then
          fog.used = fog.used + 1
          local t = fog.tex[fog.used]
          -- (juste sous les morceaux explorés, dessinés par le jeu)
          if not t then t = fog.pin:CreateTexture(nil, "ARTWORK", nil, -1); fog.tex[fog.used] = t end
          t:SetSize(pw, ph)
          t:SetTexCoord(0, pw / (pw == TW and TW or fileSize(pw)), 0, ph / (ph == TH and TH or fileSize(ph)))
          t:ClearAllPoints(); t:SetPoint("TOPLEFT", o.x + col * TW, -(o.y + row * TH))
          t:SetTexture(file, nil, nil, "TRILINEAR")
          t:SetVertexColor(tint[1], tint[2], tint[3]); t:SetAlpha(alpha)
          t:Show()
        end
      end
    end
  end
end
ns._ConfortFog = fog -- (tests)
local function findFogPin()
  if fog.pin or type(WorldMapFrame) ~= "table" then return fog.pin ~= nil end
  for dp in pairs(type(WorldMapFrame.dataProviders) == "table" and WorldMapFrame.dataProviders or {}) do
    local p = type(dp) == "table" and rawget(dp, "pin")
    if type(p) == "table" and p.RefreshOverlays and p.CreateTexture then
      fog.pin = p
      hooksecurefunc(p, "RefreshOverlays", drawFog)
      return true
    end
  end
  return false
end
local function openFog()
  if ns:ConfortOn("mapFog") and mapShown() and findFogPin() then drawFog() end
end
ns.ConfortWhen({ "mapFog", "mapFogAlpha", "mapFogTint" }, function()
  local on = ns:ConfortOn("mapFog") -- (l'opacité et la teinte ont toujours une valeur : seule l'option compte)
  if on and not fog.hooked and type(WorldMapFrame) == "table" and WorldMapFrame.HookScript then
    fog.hooked = true
    WorldMapFrame:HookScript("OnShow", openFog)
  end
  if on then openFog() else drawFog() end
end)

---------------------------------------------------------------------------
-- Carte transparente en marchant : le jeu le fait lui-même (réglage « mapFade »), toujours à 50 %. Une autre valeur
-- choisie ici est posée par-dessus, image par image, seulement carte ouverte et en marche.
---------------------------------------------------------------------------
local fade = { alpha = 1 }
local function fadeTick(_, elapsed)
  if not mapShown() or WorldMapFrame:IsMouseOver() then fade.alpha = num(mapShown() and WorldMapFrame:GetAlpha()) or 1; return end
  local want = (tonumber(ns:Confort("mapFadeAlpha")) or 50) / 100
  fade.alpha = fade.alpha + (want - fade.alpha) * math.min(1, elapsed * 6)
  WorldMapFrame:SetAlpha(fade.alpha)
end
local function fadeRun()
  local moving = IsPlayerMoving and IsPlayerMoving() and true or false
  local run = moving and mapShown() and ns:ConfortOn("mapFade") and (tonumber(ns:Confort("mapFadeAlpha")) or 50) ~= 50
  if run and not fade.frame then fade.frame = CreateFrame("Frame") end
  if not fade.frame then return end
  if run and not fade.run then fade.alpha = num(WorldMapFrame:GetAlpha()) or 1 end
  fade.run = run and true or false
  fade.frame:SetScript("OnUpdate", run and fadeTick or nil)
end
ns._ConfortFade = fade -- (tests)
ns.ConfortEvent("mapFade", { "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING" }, function(event)
  if event == "PLAYER_STOPPED_MOVING" then
    -- À l'arrêt, le jeu ramène seul la carte à l'opaque
    if fade.frame then fade.run = false; fade.frame:SetScript("OnUpdate", nil) end
  else fadeRun() end
end)
ns.ConfortWhen({ "mapFade", "mapFadeAlpha" }, function()
  if ns:ConfortOn("mapFade") and not fade.hooked and type(WorldMapFrame) == "table" and WorldMapFrame.HookScript then
    fade.hooked = true
    WorldMapFrame:HookScript("OnShow", fadeRun)
    WorldMapFrame:HookScript("OnHide", fadeRun)
  end
  fadeRun()
end)

---------------------------------------------------------------------------
-- Niveaux conseillés des zones
---------------------------------------------------------------------------
-- Le jeu n'en donne pas sur Forever (C_Map.GetMapLevels répond 0) ; s'il en donne un jour, c'est le sien qui compte.
-- Liste de OneForAll (GPL-3) : niveaux de WoW Classic et zones propres à Forever ; Gorge des Vents brûlants et Reflet-de-Lune
-- corrigés le 20/12/2026 d'après warcraft.wiki.gg, « Zones by level (original) ».
local LEVELS = {
  [1411] = { 1, 10 }, [1412] = { 1, 10 }, [1438] = { 1, 10 }, [1439] = { 10, 20 }, [1413] = { 10, 25 }, [1442] = { 15, 27 },
  [1440] = { 18, 30 }, [1441] = { 25, 35 }, [1443] = { 30, 40 }, [1445] = { 35, 45 }, [1444] = { 40, 50 }, [1446] = { 40, 50 },
  [1447] = { 45, 55 }, [1448] = { 48, 55 }, [1449] = { 48, 55 }, [1450] = { 55, 60 }, [1451] = { 55, 60 }, [1452] = { 55, 60 },
  [1429] = { 1, 10 }, [1426] = { 1, 10 }, [1420] = { 1, 10 }, [1436] = { 10, 20 }, [1432] = { 10, 20 }, [1421] = { 10, 20 },
  [1433] = { 15, 25 }, [1431] = { 18, 30 }, [1437] = { 20, 30 }, [1424] = { 20, 30 }, [1416] = { 30, 40 }, [1417] = { 30, 40 },
  [1434] = { 30, 45 }, [1418] = { 35, 45 }, [1435] = { 35, 45 }, [1425] = { 40, 50 }, [1427] = { 45, 50 }, [1419] = { 45, 55 },
  [1428] = { 50, 58 }, [1422] = { 51, 58 }, [1423] = { 53, 60 }, [1430] = { 55, 60 },
  [2521] = { 1, 12 }, [2665] = { 1, 12 }, [2548] = { 35, 45 }, [2482] = { 60, 60 }, -- Île de Zephras, Riverglades, Hyjal
}
local function gameLevels(id)
  local ok, lo, hi = pcall(C_Map.GetMapLevels or function() end, id)
  lo, hi = ok and num(lo), ok and num(hi)
  if lo and hi and lo > 0 and hi > 0 then return lo, hi end
end
local function levels(id)
  local lo, hi = gameLevels(id)
  if lo then return lo, hi end
  local l = LEVELS[id]
  if l then return l[1], l[2] end
end
ns.ZoneLevels = levels -- (guide des métiers)
local function range(lo, hi) return lo == hi and tostring(lo) or lo .. "-" .. hi end
-- Rouge : trop haut pour toi ; gris : tu l'as dépassée ; or : c'est ta zone
local function paint(fs, lo, hi)
  local my = num(UnitLevel and UnitLevel("player")) or lo
  if my < lo then fs:SetTextColor(1, 0.35, 0.3) elseif my > hi then fs:SetTextColor(0.65, 0.65, 0.65) else fs:SetTextColor(1, 0.82, 0.2) end
end

local zone = {}
local function drawZone()
  local id = ns:ConfortOn("mapZoneLevel") and mapID()
  local lo, hi
  if id then lo, hi = levels(id) end
  if not lo then if zone.frame then zone.frame:Hide() end return end
  if not zone.frame then
    local area = WorldMapFrame.ScrollContainer or WorldMapFrame
    local f = CreateFrame("Frame", nil, area)
    f:SetSize(160, 20); f:SetPoint("TOPRIGHT", area, "TOPRIGHT", -12, -10); f:SetFrameStrata("HIGH")
    f.text = ns.TrFS(f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"))
    f.text:SetPoint("TOPRIGHT"); f.text:SetShadowOffset(1, -1)
    zone.frame = f
  end
  zone.frame.text:SetText("Niveau " .. range(lo, hi))
  paint(zone.frame.text, lo, hi)
  zone.frame:Show()
end

-- Nom de la zone survolée (continent) : les niveaux s'ajoutent à droite du nom écrit par le jeu
local byName
local function zoneByName(name)
  if not byName then
    byName = {}
    for id in pairs(LEVELS) do
      local info = C_Map.GetMapInfo and C_Map.GetMapInfo(id)
      local n = type(info) == "table" and str(info.name)
      if n then byName[n] = id end
    end
  end
  return byName[name]
end
local function labelTick(self)
  local text = str(self.name:GetText()) or ""
  if text == self.last then return end
  self.last = text
  local id = text ~= "" and zoneByName(text)
  local lo, hi
  -- (niveaux donnés par le jeu : il les écrit déjà lui-même)
  if id and not gameLevels(id) then lo, hi = levels(id) end
  if not lo then self.text:Hide() return end
  self.text:SetText("(" .. range(lo, hi) .. ")")
  paint(self.text, lo, hi)
  self.text:Show()
end
local function findLabel()
  if zone.label or type(WorldMapFrame) ~= "table" then return end
  for dp in pairs(type(WorldMapFrame.dataProviders) == "table" and WorldMapFrame.dataProviders or {}) do
    local label = type(dp) == "table" and rawget(dp, "Label")
    if type(label) == "table" and label.EvaluateLabels and type(label.Name) == "table" then
      local f = CreateFrame("Frame", nil, label) -- (enfant du nom : arrêté dès que la carte se ferme)
      f.name = label.Name
      f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
      f.text:SetPoint("LEFT", label.Name, "RIGHT", 8, 0)
      local font, size, flags = label.Name:GetFont()
      if str(font) and num(size) then f.text:SetFont(font, math.floor(size * 0.8 + 0.5), str(flags) or "") end
      zone.label = f
      return
    end
  end
end
local function refreshZone()
  drawZone()
  if ns:ConfortOn("mapZoneLevel") and mapShown() then findLabel() end
  local f = zone.label
  if not f then return end
  f.last = nil
  -- Sur une zone, le nom survolé est celui d'un lieu : rien à chercher
  local id = mapID()
  local info = id and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
  local wide = type(info) == "table" and num(info.mapType) and info.mapType < 3
  local on = wide and ns:ConfortOn("mapZoneLevel")
  f:SetScript("OnUpdate", on and labelTick or nil)
  if not on then f.text:Hide() end
end
ns._ConfortZone = zone -- (tests)
ns.ConfortWhen("mapZoneLevel", function(on)
  if on and not zone.hooked and type(WorldMapFrame) == "table" and WorldMapFrame.HookScript then
    zone.hooked = true
    WorldMapFrame:HookScript("OnShow", function() if ns:ConfortOn("mapZoneLevel") then refreshZone() end end)
    if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", function() if ns:ConfortOn("mapZoneLevel") then refreshZone() end end) end
  end
  refreshZone()
end)
