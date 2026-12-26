local ADDON, ns = ...

---------------------------------------------------------------------------
-- FORGEVER — Trajets : la ronde d'un monstre qui patrouille, tracée sur la carte du monde à la demande (26/12/2026 :
-- « est-ce possible d'afficher les trajets de monstres que l'on veut ? exemple Diablosaure », « garde de pierre etc »).
-- Rien n'est tracé tant que tu n'as pas choisi un monstre (pages « Monstres à marquer » et « Rares et coffres ») ;
-- le choix ne dure que la session. Données : TrajetsData.lua (rondes de Classic, une par individu).
--   ns.MobPaths(ids)                 → { { npc, map, pieces = { { x, y, x, y… }… } }… } (x, y en pourcentage)
--   ns.MobHasPath(ids)               → vrai si l'un d'eux patrouille
--   ns.PathShown(key) / ns.PathToggle(key, ids, label) / ns.PathClear() / ns.PathCount()
---------------------------------------------------------------------------
local parsed = {}
local function pathsOf(id)
  if parsed[id] ~= nil then return parsed[id] or nil end
  local raw = type(ns.MOB_PATHS) == "table" and ns.MOB_PATHS[id]
  local out = {}
  if ns.isStr(raw) then
    for part in raw:gmatch("[^|]+") do
      local map, rest = part:match("^(%d+):(.+)$")
      map = tonumber(map)
      for one in (rest or ""):gmatch("[^;]+") do
        local pieces = {}
        for piece in one:gmatch("[^/]+") do
          local pts = {}
          for x, y in piece:gmatch("(%-?[%d.]+),(%-?[%d.]+)") do pts[#pts + 1] = tonumber(x); pts[#pts + 1] = tonumber(y) end
          if #pts >= 4 then pieces[#pieces + 1] = pts end
        end
        if map and #pieces > 0 then out[#out + 1] = { npc = id, map = map, pieces = pieces } end
      end
    end
  end
  parsed[id] = #out > 0 and out or false
  return parsed[id] or nil
end
local function idList(ids)
  if ns.isNum(ids) then return { ids } end
  return type(ids) == "table" and ids or {}
end
function ns.MobPaths(ids)
  local out = {}
  for _, id in ipairs(idList(ids)) do
    for _, p in ipairs(ns.isNum(id) and pathsOf(id) or {}) do out[#out + 1] = p end
  end
  return out
end
function ns.MobHasPath(ids)
  for _, id in ipairs(idList(ids)) do if ns.isNum(id) and pathsOf(id) then return true end end
  return false
end

-- Monstres dont la ronde est tracée : [clé] = { ids, label }, dans l'ordre des clics
local shown, order = {}, {}
function ns.PathShown(key) return shown[key] ~= nil end
function ns.PathCount() return #order end

-- Une couleur par individu : franches, loin du jaune des quêtes et du vert de la réputation suivie
local COLORS = { { 1, 0.35, 0.25 }, { 0.3, 0.8, 1 }, { 1, 0.55, 0.9 }, { 1, 0.65, 0.15 }, { 0.65, 0.5, 1 }, { 0.95, 0.95, 0.95 } }
local layer, lines, tags = nil, {}, {}
local function canvas() return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child end
local function draw()
  for _, l in ipairs(lines) do l:Hide() end
  for _, t in ipairs(tags) do t:Hide() end
  local c = canvas()
  if not (layer and c and WorldMapFrame:IsShown() and #order > 0) then return end
  local map = WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
  local w, h = c:GetWidth(), c:GetHeight()
  local z = WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale()
  if not (ns.isNum(map) and ns.isNum(w) and ns.isNum(h) and w > 0) then return end
  z = ns.isNum(z) and z > 0 and z or 1
  -- (carte d'OpenMap à l'écran : chaque point converti vers sa carte, au-dessus de son dessin — CarteOpenMap.lua)
  local bridge = ns.MapBridge
  layer:SetFrameLevel((ns.MapPinLevel and ns.MapPinLevel() or 2017) + 3)
  local function at(m, x, y)
    if m == map then return x / 100, y / 100 end
    if bridge then return bridge.place(m, x / 100, y / 100, map) end
  end
  local k, nTag, colour = 0, 0, 0
  for _, key in ipairs(order) do
    local s = shown[key]
    for _, p in ipairs(ns.MobPaths(s.ids)) do
      -- (le nom au départ de chaque ronde, de sa couleur : « on ne voit pas tous les noms ? », 26/12/2026)
      local named = false
      colour = colour % #COLORS + 1
      local col = COLORS[colour]
      local drawn = false
      for _, pts in ipairs(p.pieces) do
        local px, py = at(p.map, pts[1], pts[2])
        for i = 3, #pts, 2 do
          local nx, ny = at(p.map, pts[i], pts[i + 1])
          if px and py and nx and ny then
            k = k + 1
            local l = lines[k]
            if not l then l = layer:CreateLine(nil, "OVERLAY"); lines[k] = l end
            l:SetColorTexture(col[1], col[2], col[3], 0.95)
            l:SetThickness(2.5 / z)
            l:SetStartPoint("TOPLEFT", layer, px * w, -py * h)
            l:SetEndPoint("TOPLEFT", layer, nx * w, -ny * h)
            l.from, l.to, l.npc, l.col = { px, py }, { nx, ny }, p.npc, colour -- (tests)
            l:Show()
            if not named then
              named = true
              nTag = nTag + 1
              local t = tags[nTag]
              if not t then t = layer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); tags[nTag] = t end
              pcall(t.SetFont, t, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12 / z, "OUTLINE")
              t:SetText(s.label or ""); t:SetTextColor(col[1], col[2], col[3])
              t:ClearAllPoints(); t:SetPoint("BOTTOM", layer, "TOPLEFT", px * w, -py * h + 4 / z)
              t.label = s.label -- (tests)
              t:Show()
            end
            drawn = true
          end
          px, py = nx, ny
        end
      end
      if not drawn then colour = colour - 1 end -- (ronde d'une autre carte : sa couleur reste libre)
    end
  end
end
ns._PathDraw, ns._PathLines, ns._PathTags = draw, lines, tags -- (tests)

local hooked = false
local function hook()
  if hooked or not (WorldMapFrame and canvas()) then return end
  hooked = true
  layer = CreateFrame("Frame", nil, canvas())
  layer:SetAllPoints(canvas())
  WorldMapFrame:HookScript("OnShow", function() pcall(draw) end)
  if hooksecurefunc then
    if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", function() pcall(draw) end) end
    if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", function() pcall(draw) end) end
  end
  if ns.MapBridge then ns.MapBridge.onChange(function() pcall(draw) end) end
end

-- Trace ou efface la ronde d'un monstre. Rend : tracée maintenant ?, la carte de sa première ronde
function ns.PathToggle(key, ids, label)
  if shown[key] then
    shown[key] = nil
    for i, k in ipairs(order) do if k == key then table.remove(order, i) break end end
    pcall(draw)
    return false
  end
  local paths = ns.MobPaths(ids)
  if #paths == 0 then return false end
  shown[key] = { ids = idList(ids), label = label }
  order[#order + 1] = key
  pcall(hook)
  pcall(draw)
  return true, paths[1].map
end
function ns.PathClear()
  shown, order = {}, {}
  pcall(draw)
end
-- Après un clic du joueur : la carte du monde s'ouvre sur la zone de la ronde (le jeu la change lui-même ; jamais en combat)
function ns.PathOpenMap(map)
  if not ns.isNum(map) or (InCombatLockdown and InCombatLockdown()) or (ns.Restricted and ns.Restricted()) then return false end
  return pcall((C_Map and C_Map.OpenWorldMap) or function() error("absent") end, map)
end
