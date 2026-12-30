local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Monstres : la table partagée de FORGEVER, Data.lua)

---------------------------------------------------------------------------
-- FORGEVER — Trajets : la ronde d'un monstre qui patrouille, tracée sur la carte du monde et la minicarte à la demande (26/12/2026 :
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
            if not named and s.label then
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

---------------------------------------------------------------------------
-- La minicarte (26/12/2026 : « j'aimerais voir ces parcours sur la minimap aussi ») : les rondes tracées de ta zone,
-- des mêmes couleurs que sur la carte, coupées au bord de la minicarte. Rien ne tourne tant qu'aucune ronde n'est tracée.
---------------------------------------------------------------------------
local mini, miniLines, miniArea, miniLast = nil, {}, nil, {}
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b = pcall(f, ...)
  if ok then return a, b end
end
local function num(v) return ns.isNum(v) and v or nil end
local function world(map, x, y)
  if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
  local ok, _, p = pcall(function() return C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x, y)) end)
  if not (ok and type(p) == "table") then return nil end
  local n, w
  if p.GetXY then n, w = p:GetXY() else n, w = p.x, p.y end
  if num(n) and num(w) then return n, w end
end
-- Les traits des rondes de ta zone, en mètres (nord, ouest) ; nil hors d'une zone connue, en donjon, sans ronde ici
local function readMini()
  miniArea, miniLast = nil, {}
  if #order == 0 then return end
  local inside = ask(IsInInstance)
  if inside and not (issecretvalue and issecretvalue(inside)) then return end
  local map = num(ask(C_Map and C_Map.GetBestMapForUnit, "player"))
  if not map then return end
  local n0, w0 = world(map, 0, 0)
  local n1, w1 = world(map, 1, 1)
  if not (n0 and n1) then return end
  local segs, colour = {}, 0
  for _, key in ipairs(order) do
    for _, p in ipairs(ns.MobPaths(shown[key].ids)) do
      if p.map == map then
        colour = colour % #COLORS + 1 -- (comme sur la carte : une couleur par ronde de cette zone)
        for _, pts in ipairs(p.pieces) do
          for i = 3, #pts, 2 do
            segs[#segs + 1] = { n0 + pts[i - 1] / 100 * (n1 - n0), w0 + pts[i - 2] / 100 * (w1 - w0),
              n0 + pts[i + 1] / 100 * (n1 - n0), w0 + pts[i] / 100 * (w1 - w0), colour }
          end
        end
      end
    end
  end
  miniArea = { map = map, segs = segs }
end
-- Le morceau d'un trait qui tient dans la minicarte (ronde : un cercle ; carrée : un carré), ou nil
local function clip(ax, ay, bx, by, r, square)
  local dx, dy = bx - ax, by - ay
  local t0, t1 = 0, 1
  if square then
    for side = 1, 4 do -- (les quatre bords, sans rien créer : appelé pour chaque trait à chaque pas)
      local p, q
      if side == 1 then p, q = -dx, ax + r elseif side == 2 then p, q = dx, r - ax elseif side == 3 then p, q = -dy, ay + r else p, q = dy, r - ay end
      if p == 0 then
        if q < 0 then return nil end
      else
        local t = q / p
        if p < 0 then if t > t1 then return nil end; if t > t0 then t0 = t end
        else if t < t0 then return nil end; if t < t1 then t1 = t end end
      end
    end
  else
    local a, b, c = dx * dx + dy * dy, 2 * (ax * dx + ay * dy), ax * ax + ay * ay - r * r
    if a == 0 then
      if c > 0 then return nil end
    else
      local disc = b * b - 4 * a * c
      if disc < 0 then return nil end
      local s = math.sqrt(disc)
      t0, t1 = math.max(0, (-b - s) / (2 * a)), math.min(1, (-b + s) / (2 * a))
      if t0 >= t1 then return nil end
    end
  end
  return ax + dx * t0, ay + dy * t0, ax + dx * t1, ay + dy * t1
end
local function tickMini(force)
  -- (aucun trajet dans cette zone : pas de position à lire vingt fois par seconde ; les traits d'avant ont été rangés
  -- par le passage forcé du changement de zone)
  if not force and not (miniArea and miniArea.segs and miniArea.segs[1]) then return end
  local k = 0
  local n, w = ask(UnitPosition, "player")
  local radius = num(ask(C_Minimap and C_Minimap.GetViewRadius))
  if miniArea and mini and num(n) and num(w) and radius and radius > 0 then
    local turn = ns.ConfortGetCVar and ns.ConfortGetCVar("rotateMinimap") == "1" and num(ask(GetPlayerFacing)) or 0
    if not force and miniLast.n == n and miniLast.w == w and miniLast.r == radius and miniLast.t == turn then return end
    miniLast.n, miniLast.w, miniLast.r, miniLast.t = n, w, radius, turn
    local half = (num(Minimap:GetWidth()) or 140) / 2
    local cos, sin = math.cos(turn), math.sin(turn)
    local square = _G.GetMinimapShape and ask(_G.GetMinimapShape) == "SQUARE"
    local edge, reach = radius * 0.95, radius * 1.42
    for _, s in ipairs(miniArea.segs) do
      local e0, u0, e1, u1 = w - s[2], s[1] - n, w - s[4], s[3] - n -- (mètres vers l'est, vers le nord)
      if not ((e0 > reach and e1 > reach) or (e0 < -reach and e1 < -reach) or (u0 > reach and u1 > reach) or (u0 < -reach and u1 < -reach)) then
        local ax, ay, bx, by = clip(e0 * cos + u0 * sin, u0 * cos - e0 * sin, e1 * cos + u1 * sin, u1 * cos - e1 * sin, edge, square)
        if ax then
          k = k + 1
          local l = miniLines[k]
          if not l then l = mini:CreateLine(nil, "OVERLAY"); miniLines[k] = l end
          local col = COLORS[s[5]]
          l:SetColorTexture(col[1], col[2], col[3], 0.9)
          l:SetThickness(2)
          l:SetStartPoint("CENTER", mini, ax / radius * half, ay / radius * half)
          l:SetEndPoint("CENTER", mini, bx / radius * half, by / radius * half)
          -- (tests ; les deux mêmes tables resservent : rien de créé à chaque pas pendant que tu marches)
          local from, to = rawget(l, "from"), rawget(l, "to")
          if not (from and to) then from, to = {}, {}; l.from, l.to = from, to end
          from[1], from[2], to[1], to[2], l.col = ax / radius * half, ay / radius * half, bx / radius * half, by / radius * half, s[5]
          l:Show()
        end
      end
    end
  end
  for i = k + 1, #miniLines do miniLines[i]:Hide() end
end
local function setupMini()
  local want = #order > 0 and Minimap ~= nil
  if want and not mini then
    mini = CreateFrame("Frame", nil, Minimap)
    mini:SetAllPoints(Minimap)
    local wait, slow = 0, 0
    mini:SetScript("OnUpdate", function(_, e)
      wait, slow = wait + e, slow + e
      if slow > 1 then -- (changement de zone : relu une fois par seconde, pas plus)
        slow = 0
        local map = num(ask(C_Map and C_Map.GetBestMapForUnit, "player"))
        if map ~= (miniArea and miniArea.map or nil) then readMini(); pcall(tickMini, true) end
      end
      if wait > 0.05 then wait = 0; pcall(tickMini) end
    end)
  end
  if mini then mini:SetShown(want) end
  if want then readMini() else miniArea = nil end
  pcall(tickMini, true)
end
ns._PathMini = { lines = miniLines, tick = function() readMini(); tickMini(true) end, step = function() tickMini() end, clip = clip } -- (tests)

-- Trace ou efface la ronde d'un monstre (carte du monde et minicarte). Rend : tracée maintenant ?, la carte de sa première ronde
function ns.PathToggle(key, ids, label)
  if shown[key] then
    shown[key] = nil
    for i, k in ipairs(order) do if k == key then table.remove(order, i) break end end
    pcall(draw); pcall(setupMini)
    return false
  end
  local paths = ns.MobPaths(ids)
  if #paths == 0 then return false end
  shown[key] = { ids = idList(ids), label = label }
  order[#order + 1] = key
  pcall(hook)
  pcall(draw); pcall(setupMini)
  return true, paths[1].map
end
function ns.PathClear()
  shown, order = {}, {}
  pcall(draw); pcall(setupMini)
end
-- Après un clic du joueur : la carte du monde s'ouvre sur la zone de la ronde (le jeu la change lui-même ; jamais en combat)
function ns.PathOpenMap(map)
  if not ns.isNum(map) or (InCombatLockdown and InCombatLockdown()) or (ns.Restricted and ns.Restricted()) then return false end
  return pcall((C_Map and C_Map.OpenWorldMap) or function() error("absent") end, map)
end
