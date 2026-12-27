local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Familiers : la table partagée de FORGEVER, Data.lua)

-- Repère sur une bête (page Familiers) : sur la carte du monde, en plus du repère du jeu, le contour de la zone où elle
-- vit (FamilierZonesData.lua, ns.PET_AREAS). Le contour reste tant que ton repère est là ; il part avec lui.
local area     -- { map, x, y (repère), polys = { { x, y, x, y… }, … } }
local layer, lines, dots, nums = nil, {}, {}, {}

local function num(v) return type(v) == "number" and v == v end
local function canvas() return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child end

-- Le repère est-il encore celui posé sur la bête ?
local function pinStillThere()
  if not (area and C_Map and C_Map.GetUserWaypoint) then return false end
  local ok, p = pcall(C_Map.GetUserWaypoint)
  if not (ok and type(p) == "table" and p.uiMapID == area.map and p.position) then return false end
  local px, py = p.position.x, p.position.y
  if p.position.GetXY then px, py = p.position:GetXY() end
  return num(px) and num(py) and math.abs(px * 100 - area.x) < 0.5 and math.abs(py * 100 - area.y) < 0.5
end

local function draw()
  for _, l in ipairs(lines) do l:Hide() end
  for _, t in ipairs(dots) do t:Hide() end
  for _, t in ipairs(nums) do t:Hide() end
  local c = canvas()
  if not (area and c and layer and WorldMapFrame:IsShown()) then return end
  if not pinStillThere() then area = nil return end
  local shown = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
  -- Carte d'un seul tenant à l'écran (27/12/2026) : contour et points à leur place convertie (CarteOpenMap.lua)
  local bridge = ns.MapBridge
  local far = shown ~= area.map
  if far and not (bridge and bridge.on()) then return end
  local function at(x, y)
    if not far then return x, y end
    local px, py = bridge.place(area.map, x / 100, y / 100, shown)
    if px and py then return px * 100, py * 100 end
  end
  layer:SetFrameLevel((ns.MapPinLevel and ns.MapPinLevel() or 2017) + 1)
  local w, h = c:GetWidth(), c:GetHeight()
  local z = WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale() or 1
  if not (num(w) and num(h) and w > 0) then return end
  local k = 0
  for _, p in ipairs(area.polys) do
    local n = #p / 2
    for i = 1, n do
      local j = i % n + 1
      local ax, ay = at(p[2 * i - 1], p[2 * i])
      local bx, by = at(p[2 * j - 1], p[2 * j])
      if ax and bx then
        k = k + 1
        local l = lines[k]
        if not l then l = layer:CreateLine(nil, "OVERLAY"); lines[k] = l end
        l:SetColorTexture(1, 0.82, 0.2, 0.9)
        l:SetThickness(3 / (num(z) and z > 0 and z or 1))
        l:SetStartPoint("TOPLEFT", layer, ax / 100 * w, -ay / 100 * h)
        l:SetEndPoint("TOPLEFT", layer, bx / 100 * w, -by / 100 * h)
        l:Show()
      end
    end
  end
  -- Une rare, ou pas de contour connu : un point doré à chaque lieu où elle apparaît, avec son numéro s'il y en a plusieurs
  -- (celui de la fiche)
  local size = 11 / (num(z) and z > 0 and z or 1)
  for i, p in ipairs(area.spots or {}) do
    local sx, sy = at(p[1], p[2])
    local t = dots[i]
    if not t then t = layer:CreateTexture(nil, "OVERLAY"); t:SetTexture("Interface\\AddOns\\FORGEVER\\Media\\circle"); dots[i] = t end
    t:SetVertexColor(1, 0.82, 0.2, 0.95); t:SetSize(size, size); t:ClearAllPoints()
    if sx then t:SetPoint("CENTER", layer, "TOPLEFT", sx / 100 * w, -sy / 100 * h) end
    t:SetShown(sx ~= nil)
    local f = nums[i]
    if not f then f = layer:CreateFontString(nil, "OVERLAY", "GameFontNormal"); nums[i] = f end
    f:SetShown(area.numbered and sx ~= nil)
    if area.numbered and sx then
      pcall(f.SetFont, f, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 15 / (num(z) and z > 0 and z or 1), "OUTLINE")
      f:SetText(tostring(i)); f:SetTextColor(1, 0.9, 0.4)
      f:ClearAllPoints(); f:SetPoint("LEFT", t, "RIGHT", size * 0.35, 0)
    end
  end
end

local hooked = false
local function hook()
  if hooked or not (WorldMapFrame and canvas()) then return end
  hooked = true
  layer = CreateFrame("Frame", nil, canvas())
  layer:SetAllPoints(canvas())
  layer:SetFrameLevel((ns.MapPinLevel and ns.MapPinLevel() or 2017) + 1) -- (plus bas, les zones explorées du jeu cachaient tout : 22/12/2026)
  WorldMapFrame:HookScript("OnShow", draw)
  hooksecurefunc(WorldMapFrame, "OnMapChanged", draw)
  if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", draw) end
  if ns.MapBridge then ns.MapBridge.onChange(draw) end
end

-- Contour de la bête npc, si on le connaît sur la carte de son repère ; rend true s'il est montré
function ns.ShowPetArea(npc, map, x, y)
  map = tonumber(map)
  local a = ns.PET_AREAS and ns.PET_AREAS[tonumber(npc) or 0]
  if a and a[1] ~= map then a = nil end
  area = nil
  local polys = {}
  local b = ns.PetBeast and ns.PetBeast(npc)
  local spots = ns.PetSpots and (not a or (b and b.rare)) and ns.PetSpots(npc, map) or nil
  if spots and #spots < 2 and not a then spots = nil end
  for part in (a and a[2] or ""):gmatch("[^|]+") do
    local p = {}
    for px, py in part:gmatch("([%d.]+),([%d.]+)") do p[#p + 1] = tonumber(px); p[#p + 1] = tonumber(py) end
    if #p >= 6 then polys[#polys + 1] = p end
  end
  if #polys == 0 and not spots then draw() return false end
  area = { map = map, x = tonumber(x) or 0, y = tonumber(y) or 0, polys = polys, spots = spots, numbered = spots ~= nil and #spots > 1 and b ~= nil and b.rare or false }
  hook()
  draw()
  return true
end
ns._PetArea = function() return area end -- (tests)
ns._PetAreaLines = function() local n = {}; for _, l in ipairs(lines) do if l:IsShown() then n[#n + 1] = l end end return n end -- (tests)
