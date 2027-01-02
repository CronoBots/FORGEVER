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
-- Le premier morceau à pied : celui que suit la pointe de la flèche (ConfortFleche.lua), depuis là où tu es
local later, laterCount = {}, 0 -- [clé] = { pts, job, failed } : les morceaux à pied suivants
local redraw
local function firstWalk(leg, n, w, rest) return rest(n, w) or { n, w, leg.n, leg.w } end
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
    e.pts = P.way(c, an, aw, bn, bw)
    e.failed = not e.pts
    e.job, busy = nil, false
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
  local target, leg, plan, rest = ns.ArrowTrip()
  if not (target and leg) then return nil end
  local c, n, w = me()
  if not c or c ~= leg.c then return nil end
  local here = leg.map
  local out = { { c = c, zone = here, pts = firstWalk(leg, n, w, rest) } }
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
ns._FlecheChemin = { draw = redraw, dots = dots, pieces = pieces, place = place, -- (tests)
  shown = function() local n, r = 0, 0; for _, d in ipairs(dots) do if d.on then n = n + 1; if d.ride then r = r + 1 end end end return n, r end }

---------------------------------------------------------------------------
-- La carte des vols (01/01/2027, « quand un suivi est actif et que je dois aller à une zone différente en fly, cela doit me
-- mettre en évidence le point où je dois aller ») : le maître de vol où la flèche te fait atterrir brille, son nom et ce que
-- tu suis juste à côté. C'est le même trajet que la flèche (ns.ArrowTrip) : s'il ne passe par aucun vol, rien ne brille.
-- Boutons du jeu : TaxiButton1… (Blizzard_UIPanels_Game/Shared/TaxiFrame.lua). Rien ne part sans ton clic.
---------------------------------------------------------------------------
local landing -- { ring, tag } sur la carte des vols
local landSlot, landName
-- Le maître de vol où descendre : son numéro dans le jeu, son nom et ce que tu suis ; nil : pas de vol dans le trajet
local function flightGoal()
  if not (ns:ConfortOn("arrow") and ns:ConfortOn("arrowFlight")) or not ns.ArrowTrip then return nil end
  local target, _, plan = ns.ArrowTrip()
  for i, s in ipairs(target and plan or {}) do
    local to = s.air and plan[i + 1] and plan[i + 1].p.v
    if to then return to[1], ns.LANG == "en" and to[8] or to[7], target.name end
    if s.line then return nil end -- (un bateau d'abord : ce vol-là se prendra ailleurs)
  end
end
ns._FlightGoal = flightGoal
-- Le repère (refait le 02/01/2027, « on ne voit même pas où cliquer » : une lueur jaune se perdait sur la carte jaune, et
-- l'étiquette cachait les points voisins) : une pastille sombre cerclée d'or sous l'icône du jeu, une flèche qui la montre,
-- et une étiquette posée là où elle ne cache aucun point. Cliquer l'étiquette, c'est cliquer le point.
-- L'étiquette garde son premier style (« j'aime mieux le style de l'ancienne étiquette ») : deux lignes, cadre du jeu.
local TAG_H = 38
local DISC = "Interface\\AddOns\\FORGEVER\\Media\\circle"
local function buildLanding(map)
  local f = CreateFrame("Frame", "FORGEVERVolConseille", map)
  f:SetSize(20, 20); f:EnableMouse(false)
  f.ring = f:CreateTexture(nil, "BACKGROUND"); f.ring:SetTexture(DISC); f.ring:SetSize(34, 34); f.ring:SetPoint("CENTER"); f.ring:SetVertexColor(1, 0.82, 0.1)
  f.dark = f:CreateTexture(nil, "BORDER"); f.dark:SetTexture(DISC); f.dark:SetSize(27, 27); f.dark:SetPoint("CENTER"); f.dark:SetVertexColor(0.05, 0.06, 0.12)
  local a = CreateFrame("Frame", nil, f); a:EnableMouse(false); a:SetSize(32, 32); f.arrow = a
  a.tex = a:CreateTexture(nil, "OVERLAY"); a.tex:SetAllPoints(); a.tex:SetTexture("Interface\\AddOns\\FORGEVER\\Media\\fleche"); a.tex:SetVertexColor(1, 0.82, 0.1)
  if f.ring.CreateAnimationGroup then
    local g = f.ring:CreateAnimationGroup(); g:SetLooping("BOUNCE")
    local x = g:CreateAnimation("Alpha"); x:SetFromAlpha(1); x:SetToAlpha(0.35); x:SetDuration(0.6); x:SetSmoothing("IN_OUT")
    f.pulse = g
  end
  if a.CreateAnimationGroup then
    local g = a:CreateAnimationGroup(); g:SetLooping("BOUNCE")
    a.move = g:CreateAnimation("Translation"); a.move:SetDuration(0.45); a.move:SetSmoothing("IN_OUT")
    a.bob = g
  end
  local t = CreateFrame("Button", nil, f, "TooltipBackdropTemplate")
  t:SetHeight(TAG_H); f.tag = t
  t.name = t:CreateFontString(nil, "OVERLAY", "GameFontNormal"); t.name:SetPoint("TOP", 0, -6)
  t.sub = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); t.sub:SetPoint("TOP", t.name, "BOTTOM", 0, -2)
  t.lit = t:CreateTexture(nil, "HIGHLIGHT"); t.lit:SetPoint("TOPLEFT", 4, -4); t.lit:SetPoint("BOTTOMRIGHT", -4, 4); t.lit:SetColorTexture(1, 0.82, 0.1, 0.16)
  -- (ton clic, et lui seul : la demande est celle du bouton du jeu)
  t:RegisterForClicks("LeftButtonUp")
  t:SetScript("OnClick", function() if landSlot then TakeTaxiNode(landSlot) end end)
  -- (au survol : le prix et le tracé du jeu, comme sur le point)
  local function pass(what)
    return function()
      local b = landSlot and rawget(_G, "TaxiButton" .. landSlot)
      local fn = type(b) == "table" and ask(b.GetScript, b, what)
      if fn then pcall(fn, b) end
    end
  end
  local enter = pass("OnEnter")
  t:SetScript("OnEnter", function()
    enter()
    if GameTooltip:IsShown() then GameTooltip:AddLine(ns.FrEn("Clic : t'y envoler", "Click: fly there"), 0.3, 1, 0.3); GameTooltip:Show() end
  end)
  t:SetScript("OnLeave", pass("OnLeave"))
  f:Hide()
  return f
end
-- Où poser l'étiquette (w × h) : sur la carte, sans cacher un autre point ; dans l'ordre : à droite, à gauche, dessus,
-- dessous, puis en biais. others = { { x, y } … }. Rend la direction et le centre de l'étiquette.
local D = math.sqrt(0.5)
local P4 = math.pi / 4 -- (le 3e nombre : l'angle de la flèche, qui pointe vers le maître de vol)
local SIDES = { { 1, 0, 2 * P4 }, { -1, 0, -2 * P4 }, { 0, 1, 4 * P4 }, { 0, -1, 0 }, { D, D, 3 * P4 }, { -D, D, -3 * P4 }, { D, -D, P4 }, { -D, -D, -P4 } }
local NEAR, ARROW = 50, 33 -- du point au bord de l'étiquette ; du point au milieu de la flèche
local function sign(v) return v > 0.01 and 1 or v < -0.01 and -1 or 0 end
local function tagPlace(x, y, w, h, width, height, others)
  local best, bx, by, least
  for i, s in ipairs(SIDES) do
    local cx, cy = x + s[1] * NEAR + sign(s[1]) * w / 2, y + s[2] * NEAR + sign(s[2]) * h / 2
    local cost = i * 0.1
    if cx - w / 2 < 2 or cx + w / 2 > width - 2 or cy - h / 2 < 2 or cy + h / 2 > height - 2 then cost = cost + 1000 end
    for _, o in ipairs(others) do
      if math.abs(o[1] - cx) < w / 2 + 9 and math.abs(o[2] - cy) < h / 2 + 9 then cost = cost + 10 end
      if (o[1] - x - s[1] * ARROW) ^ 2 + (o[2] - y - s[2] * ARROW) ^ 2 < 20 * 20 then cost = cost + 6 end
    end
    if not least or cost < least then best, bx, by, least = s, cx, cy, cost end
  end
  return best, bx, by, least
end
ns._TagPlace = tagPlace -- (tests)
local function markLanding()
  local map, taxi = rawget(_G, "TaxiRouteMap"), rawget(_G, "TaxiFrame")
  landSlot = nil
  if not (type(taxi) == "table" and type(map) == "table" and ask(taxi.IsShown, taxi)) then if landing then landing:Hide() end return end
  local id, name, what = flightGoal()
  local b
  local list = id and ask(C_TaxiMap and C_TaxiMap.GetAllTaxiNodes, ask(GetTaxiMapID))
  for _, n in ipairs(type(list) == "table" and list or {}) do
    -- (1 : on peut y voler d'ici ; ailleurs, le bouton du jeu ne mènerait nulle part)
    if type(n) == "table" and n.nodeID == id and n.state == 1 and num(n.slotIndex) then
      landSlot, b = n.slotIndex, rawget(_G, "TaxiButton" .. n.slotIndex)
      if ns.isStr(n.name) and n.name ~= "" then name = n.name:match("^([^,]+)") or n.name end
    end
  end
  if not (type(b) == "table" and ask(b.IsShown, b)) then landSlot = nil; if landing then landing:Hide() end return end
  landName = what
  landing = landing or buildLanding(map)
  local f = landing
  f:ClearAllPoints(); f:SetPoint("CENTER", b, "CENTER")
  -- (la pastille sous les icônes du jeu, pour n'en cacher aucune ; la flèche et l'étiquette au-dessus)
  local base = num(ask(map.GetFrameLevel, map)) or 1
  local others = {}
  f:SetFrameLevel(base + 1); f.arrow:SetFrameLevel(base + 6); f.tag:SetFrameLevel(base + 7)
  for i = 1, 200 do
    local o = rawget(_G, "TaxiButton" .. i)
    if type(o) ~= "table" then break end
    if (num(ask(o.GetFrameLevel, o)) or 0) < base + 3 then o:SetFrameLevel(base + 3) end
    if o ~= b and ask(o.IsShown, o) then
      local ok, _, _, _, ox, oy = pcall(o.GetPoint, o, 1)
      if ok and num(ox) and num(oy) then others[#others + 1] = { ox, oy } end
    end
  end
  local t = f.tag
  t.name:SetText(name or ""); t.sub:SetText(what or "")
  local w = 70
  for _, x in ipairs({ t.name, t.sub }) do w = math.max(w, math.ceil(num(ask(x.GetStringWidth, x)) or 0) + 20) end
  t:SetWidth(w)
  local wide, high = num(rawget(_G, "TAXI_MAP_WIDTH")) or 580, num(rawget(_G, "TAXI_MAP_HEIGHT")) or 580
  local ok, _, _, _, x, y = pcall(b.GetPoint, b, 1)
  x, y = ok and num(x) or wide / 2, ok and num(y) or high / 2
  local side, cx, cy = tagPlace(x, y, w, TAG_H, wide, high, others)
  t:ClearAllPoints(); t:SetPoint("CENTER", f, "CENTER", cx - x, cy - y)
  local a = f.arrow
  a:ClearAllPoints(); a:SetPoint("CENTER", f, "CENTER", side[1] * ARROW, side[2] * ARROW)
  a.tex:SetRotation(side[3])
  if a.move then a.move:SetOffset(side[1] * 7, side[2] * 7) end
  f:Show()
  if f.pulse then f.pulse:Play() end
  if a.bob then a.bob:Stop(); a.bob:Play() end
end
ns.MarkLanding = markLanding
ns._Landing = function() return landing, landSlot end
local taxiHook = false
local function setupLanding()
  local taxi = rawget(_G, "TaxiFrame")
  if not taxiHook and ns:ConfortOn("arrow") and ns:ConfortOn("arrowFlight") and type(taxi) == "table" and taxi.HookScript then
    taxiHook = true
    taxi:HookScript("OnShow", function() markLanding() end)
    if hooksecurefunc and rawget(_G, "TaxiNodeOnButtonEnter") then
      hooksecurefunc("TaxiNodeOnButtonEnter", function(b)
        if landSlot and b and ask(b.GetID, b) == landSlot and landing:IsShown() then
          GameTooltip:AddLine(ns.FrEn("Pour aller à : ", "On your way to: ") .. (landName or ""), 1, 0.82, 0, true); GameTooltip:Show()
        end
      end)
    end
  end
  markLanding()
end
-- (les maîtres de vol de ta carte viennent d'être lus : le trajet peut changer, la flèche le refait puis le montre)
ns.ConfortEvent("arrowFlight", "TAXIMAP_OPENED", function()
  C_Timer.After(0.1, function() if ns.ArrowRefresh then pcall(ns.ArrowRefresh) end; setupLanding() end)
end)
ns.ConfortWhen({ "arrow", "arrowFlight" }, function() setupLanding() end)
