local _, ns = ...

-- FORGEVER — Le chemin de la flèche, tracé sur la carte du monde (30/12/2026 : « fais tout cela, mais vraiment pro »).
-- La flèche (ConfortFleche.lua) sait déjà par où passer : à pied en suivant le relief (Chemins.lua), puis par les vols,
-- les bateaux et les passages entre les zones. Ici, ce trajet se voit sur la carte :
--   · à pied : des points de la couleur du thème, qui contournent montagnes et ravins ;
--   · en vol, en bateau, en zeppelin, en tram : des points bleu pâle, plus espacés, en ligne droite.
-- Le premier morceau à pied vient du calcul de la flèche ; les suivants (après un vol, entre deux zones) se calculent en
-- arrière-plan, carte ouverte seulement, et sont tracés tout droit en attendant.
-- Rien ne tourne carte fermée, sauf le premier morceau à pied quand la minicarte le montre (FlecheMinicarte.lua).
-- Avec la carte d'un seul tenant, tout passe par le lien commun (ns.MapBridge).

local P = ns.Chemins
local DOT = "Interface\\AddOns\\FORGEVER\\Media\\circle"
local WALK, RIDE = { gap = 9, size = 5 }, { gap = 15, size = 6, col = { 0.62, 0.84, 1 } }
local MOST = 320 -- points à l'écran au plus : au-delà, ils s'espacent

local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(f, ...)
  if ok then return a, b, c, d end
end
local function now() return GetTime and GetTime() or 0 end
local function me()
  local n, w, _, c = ask(UnitPosition, "player")
  if num(n) and num(w) and num(c) then return c, n, w end
end
local function canvas() return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child end
local function mapOpen() return WorldMapFrame and WorldMapFrame:IsShown() and canvas() ~= nil end

---------------------------------------------------------------------------
-- Du monde (continent, nord, ouest) à la carte affichée (x, y de 0 à 1)
---------------------------------------------------------------------------
-- Une carte du jeu est un rectangle du monde : ses deux coins suffisent. { c, n0, w0, n1, w1 } ou false
local rect = {}
local function rectOf(map)
  local r = rect[map]
  if r ~= nil then return r or nil end
  r = false
  if C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
    local function corner(x, y)
      local ok, c, p = pcall(function() return C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x, y)) end)
      if not (ok and num(c) and type(p) == "table") then return nil end
      local n, w
      if p.GetXY then n, w = p:GetXY() else n, w = p.x, p.y end
      if num(n) and num(w) then return c, n, w end
    end
    local c, n0, w0 = corner(0, 0)
    local c1, n1, w1 = corner(1, 1)
    if c and c1 == c and n0 ~= n1 and w0 ~= w1 then r = { c, n0, w0, n1, w1 } end
  end
  rect[map] = r
  return r or nil
end
-- zone : une zone du même continent que le point (sert quand la carte d'un seul tenant est à l'écran)
local function place(c, n, w, zone, shown, stitched)
  local ref = stitched and zone or shown
  local r = ref and rectOf(ref)
  if not (r and r[1] == c) then return nil end
  local x, y = (r[3] - w) / (r[3] - r[5]), (r[2] - n) / (r[2] - r[4])
  if ref == shown then return x, y end
  return ns.MapBridge.place(ref, x, y, shown)
end

---------------------------------------------------------------------------
-- Les morceaux du trajet : { ride = vrai/faux, c, zone, pts = { n, w, n, w… } }
---------------------------------------------------------------------------
-- Le chemin à pied du premier morceau : les tournants, depuis là où tu es. Recalculé quand la flèche change de chemin
-- ou que tu t'en écartes de plus de 60 mètres.
local first = {}
local later, laterCount = {}, 0 -- [clé] = { pts, job, failed } : les morceaux à pied suivants
local redraw
local function turns(c, path, n, w)
  local out = {}
  for i, k in ipairs(path) do
    local a, b = P.pos(k)
    out[#out + 1] = a; out[#out + 1] = b
  end
  if n then out[#out + 1] = n; out[#out + 1] = w end -- (la dernière ligne droite : le lieu exact)
  return out
end
-- Le point du chemin le plus proche de toi : on repart du bout de son trait. Rend l'indice (du n) et l'écart en mètres.
local function nearest(pts, n, w)
  local best, bd = nil, nil
  for i = 1, #pts - 3, 2 do
    local an, aw, bn, bw = pts[i], pts[i + 1], pts[i + 2], pts[i + 3]
    local dn, dw = bn - an, bw - aw
    local len = dn * dn + dw * dw
    local t = len > 0 and ((n - an) * dn + (w - aw) * dw) / len or 0
    t = t < 0 and 0 or t > 1 and 1 or t
    local d = (an + dn * t - n) ^ 2 + (aw + dw * t - w) ^ 2
    if not bd or d < bd then best, bd = i + 2, d end
  end
  return best, bd and math.sqrt(bd) or nil
end
local function firstWalk(leg, c, n, w)
  local direct = { n, w, leg.n, leg.w }
  if not (P and P.has(c) and leg.field) then return direct end
  if first.field ~= leg.field then
    if first.job then first.job.cancelled = true end
    first = { field = leg.field }
  end
  if first.pts then
    local i, d = nearest(first.pts, n, w)
    if i and d < 60 then
      local out = { n, w }
      for j = i, #first.pts do out[#out + 1] = first.pts[j] end
      return out
    end
    first.pts = nil
  end
  if not first.job and now() - (first.tried or -10) > 2 then
    first.tried = now()
    local k = P.cell(c, n, w, 2)
    local field = leg.field
    if k and field[k] then
      local mine = first
      mine.job = P.start(function()
        local path = P.follow(c, field, k, 4000)
        mine.job = nil
        if path and path[2] then mine.pts = turns(c, path, leg.n, leg.w); if redraw then redraw() end end
      end, false, function() mine.job = nil end)
    end
  end
  return direct
end
-- Un morceau à pied plus loin sur le trajet : calculé une fois, l'un après l'autre
local busy = false
local function laterWalk(c, an, aw, bn, bw)
  local direct = { an, aw, bn, bw }
  if not (P and P.has(c)) then return direct end
  local key = string.format("%d:%d:%d:%d:%d", c, math.floor(an), math.floor(aw), math.floor(bn), math.floor(bw))
  local e = later[key]
  if not e then
    -- (pas plus de 30 morceaux gardés : au-delà, on repart de zéro ; un calcul en cours finit dans le vide)
    if laterCount >= 30 then later, laterCount = {}, 0 end
    e = {}; later[key] = e; laterCount = laterCount + 1
  end
  if e.pts then return e.pts end
  if e.failed or e.job or busy then return direct end
  busy = true
  e.job = P.start(function()
    local goal, from = P.cell(c, bn, bw, 6), P.cell(c, an, aw, 6)
    local path
    if goal and from and goal ~= from then
      local field = P.spread(c, goal, { [from] = true }, 0)
      path = field[from] and P.follow(c, field, from, 5000) or nil
    end
    e.job, busy = nil, false
    if path and path[2] then
      e.pts = turns(c, path, bn, bw)
      e.pts[1], e.pts[2] = an, aw
    else e.failed = true end
    if redraw then redraw() end
  end, false, function() e.job, e.failed, busy = nil, true, false end)
  return direct
end

local function world(map, x, y)
  local r = rectOf(map)
  if r then return r[1], r[2] - (r[2] - r[4]) * y, r[3] - (r[3] - r[5]) * x end
end
local function zoneOfStep(s)
  if s.p.map then return s.p.map end
  for z in pairs(s.p.zones or {}) do return z end
end
-- Tous les morceaux, du joueur à la destination. Rien si la flèche ne mène nulle part.
-- near : seulement le morceau où tu marches (la minicarte, FlecheMinicarte.lua : rien d'autre n'est calculé pour elle)
local function pieces(near)
  local target, leg, plan = ns.ArrowTrip()
  if not (target and leg) then return nil end
  local c, n, w = me()
  if not c or c ~= leg.c then return nil end
  local here = leg.map
  local out = { { c = c, zone = here, pts = firstWalk(leg, c, n, w) } }
  if near then return out end
  local zoneT = target.zone or ns._Fleche.zoneOf(target.map) or target.map
  local tc, tn, tw = world(target.map, target.x, target.y)
  for i, s in ipairs(not leg.last and plan or {}) do
    local nx = plan[i + 1]
    local bc, bn, bw, bz
    if nx then bc, bn, bw, bz = nx.c, nx.n, nx.w, zoneOfStep(nx) else bc, bn, bw, bz = tc, tn, tw, zoneT end
    if not bc then break end
    local ride = (s.air or s.line) and true or false
    if ride then
      -- (un bateau change de continent : chaque bout garde le sien)
      out[#out + 1] = { ride = true, c = s.c, zone = zoneOfStep(s), c2 = bc, zone2 = bz, pts = { s.n, s.w, bn, bw } }
    elseif bc == s.c and (s.n ~= bn or s.w ~= bw) then
      out[#out + 1] = { c = s.c, zone = bz or zoneOfStep(s), pts = laterWalk(s.c, s.n, s.w, bn, bw) }
    end
  end
  -- Trajet à plusieurs arrêts (FlecheArrets.lua) : d'un arrêt au suivant, à pied quand ils sont sur le même continent
  local S = ns.Stops
  if S and target.key:sub(1, 1) == "w" and S.count() >= 2 and not S.paused() then
    local L = S.list()
    for i = 1, #L - 1 do
      local a, b = L[i], L[i + 1]
      local ac, an, aw = world(a.map, a.x / 100, a.y / 100)
      local bc, bn, bw = world(b.map, b.x / 100, b.y / 100)
      if ac and bc == ac then
        out[#out + 1] = { c = ac, zone = ns._Fleche.zoneOf(b.map) or b.map, pts = laterWalk(ac, an, aw, bn, bw) }
      end
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Le dessin : des points à intervalle régulier à l'écran, comptés depuis l'arrivée (ils ne glissent pas quand tu avances)
---------------------------------------------------------------------------
local layer, dots, used = nil, {}, 0
local function dot()
  used = used + 1
  local d = dots[used]
  if not d then
    d = { shade = layer:CreateTexture(nil, "ARTWORK"), core = layer:CreateTexture(nil, "OVERLAY") }
    d.shade:SetTexture(DOT); d.core:SetTexture(DOT)
    d.shade:SetVertexColor(0, 0, 0, 0.6)
    dots[used] = d
  end
  return d
end
local function hideFrom(i)
  for j = i, #dots do dots[j].shade:Hide(); dots[j].core:Hide(); dots[j].on = false end
end
local function draw()
  used = 0
  if not layer then return end
  if not (ns:ConfortOn("arrow") and ns:ConfortOn("arrowPath") and mapOpen()) then hideFrom(1) return end
  local cv = canvas()
  local shown = num(ask(WorldMapFrame.GetMapID, WorldMapFrame))
  local W, H = num(cv:GetWidth()), num(cv:GetHeight())
  local list = shown and W and H and W > 0 and pieces()
  if not list then hideFrom(1) return end
  local z = num(ask(WorldMapFrame.GetCanvasScale, WorldMapFrame))
  z = z and z > 0 and z or 1
  local stitched = ns.MapBridge and ns.MapBridge.on() or false
  layer:SetFrameLevel((ns.MapPinLevel and ns.MapPinLevel() or 2017) + 2)
  -- Chaque morceau en pixels de la carte ; sa longueur dit combien de points il lui faut
  local total = 0
  for _, p in ipairs(list) do
    local xy, len = {}, 0
    for i = 1, #p.pts, 2 do
      local last = p.ride and i > 1
      local x, y = place(last and p.c2 or p.c, p.pts[i], p.pts[i + 1], last and p.zone2 or p.zone, shown, stitched)
      if not x then xy = nil break end
      xy[#xy + 1] = x * W; xy[#xy + 1] = y * H
      if i > 1 then len = len + math.sqrt((xy[i] - xy[i - 2]) ^ 2 + (xy[i + 1] - xy[i - 1]) ^ 2) end
    end
    p.xy, p.len = xy, xy and len or 0
    p.count = p.len * z / (p.ride and RIDE.gap or WALK.gap)
    total = total + p.count
  end
  local stretch = total > MOST and total / MOST or 1
  local accent = ns.Theme and ns.Theme.accent() or { 1, 0.82, 0 }
  for _, p in ipairs(list) do
    local style = p.ride and RIDE or WALK
    local col = style.col or accent
    local gap, size = style.gap * stretch / z, style.size / z
    local xy = p.xy
    -- (depuis l'arrivée du morceau, en remontant)
    local left = gap / 2
    for i = xy and #xy - 1 or 0, 3, -2 do
      local ax, ay, bx, by = xy[i], xy[i + 1], xy[i - 2], xy[i - 1]
      local seg = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
      while left <= seg do
        local t = left / seg
        local x, y = ax + (bx - ax) * t, ay + (by - ay) * t
        if x >= 0 and x <= W and y >= 0 and y <= H then
          local d = dot()
          d.core:SetVertexColor(col[1], col[2], col[3], 1)
          d.core:SetSize(size, size); d.shade:SetSize(size * 1.7, size * 1.7)
          d.core:ClearAllPoints(); d.core:SetPoint("CENTER", layer, "TOPLEFT", x, -y)
          d.shade:ClearAllPoints(); d.shade:SetPoint("CENTER", layer, "TOPLEFT", x, -y)
          d.core:Show(); d.shade:Show()
          d.on, d.x, d.y, d.ride = true, x / W, y / H, p.ride or false -- (tests)
        end
        left = left + gap
      end
      left = left - seg
    end
  end
  hideFrom(used + 1)
end
function redraw() local ok, err = pcall(draw); if not ok and ns.LogError then pcall(ns.LogError, ns, err) end end

local hooked = false
local function hook()
  if hooked or not (WorldMapFrame and canvas()) then return end
  hooked = true
  layer = CreateFrame("Frame", nil, canvas())
  layer:SetAllPoints(canvas())
  -- Tu avances : le chemin raccourcit. Deux fois par seconde, carte ouverte seulement (le cadre est sur la carte).
  local wait = 0
  layer:SetScript("OnUpdate", function(_, e)
    wait = wait + (e or 0)
    if wait < 0.5 then return end
    wait = 0
    if ns:ConfortOn("arrow") and ns:ConfortOn("arrowPath") then redraw() end
  end)
  WorldMapFrame:HookScript("OnShow", redraw)
  if hooksecurefunc then
    if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", redraw) end
    if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", redraw) end
  end
  if ns.MapBridge then
    ns.MapBridge.onChange(redraw)
    ns.MapBridge.onView(function() if mapOpen() and ns:ConfortOn("arrowPath") then redraw() end end)
  end
end
local function setup()
  if ns:ConfortOn("arrow") and ns:ConfortOn("arrowPath") then pcall(hook) end
  redraw()
end
ns.ConfortEvent("arrowPath", { "PLAYER_ENTERING_WORLD" }, function() rect = {}; setup() end)
ns.ConfortWhen({ "arrow", "arrowPath" }, setup)

-- Un lieu d'une carte (x, y de 0 à 1) sur la carte affichée : x, y de 0 à 1, ou nil s'il n'y est pas (FlecheArrets.lua)
function ns.PathPlace(map, x, y, shown)
  if map == shown then return x, y end
  local stitched = ns.MapBridge and ns.MapBridge.on() or false
  local r = rectOf(map)
  if not r then return stitched and ns.MapBridge.place(map, x, y, shown) or nil end
  return place(r[1], r[2] - (r[2] - r[4]) * y, r[3] - (r[3] - r[5]) * x, map, shown, stitched)
end
ns._FlecheChemin = { draw = redraw, dots = dots, pieces = pieces, nearest = nearest, place = place, -- (tests)
  shown = function() local n, r = 0, 0; for _, d in ipairs(dots) do if d.on then n = n + 1; if d.ride then r = r + 1 end end end return n, r end }
