-- Marcher en suivant la pointe de la flèche (01/01/2027, « la flèche à l'écran bug souvent et n'est pas optimale par rapport au
-- pointillé » ; « Bug dans caverne ? ») : un joueur simulé va toujours là où elle pointe. Il doit arriver, sans détour, sans
-- que la pointe saute, et rester sur les points de la carte. Dans un tunnel connu, dans une grotte inconnue, et dehors.
local f = assert(io.open("tools/test/test_fleche.lua", "rb")); local head = f:read("a"); f:close()
head = head:sub(1, head:find("-- Rien de suivi : pas de flèche", 1, true) - 1)
head = head .. [[
return { A = A, go = function(map, x, y) TRACK = "pin"; WAY = UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100); A.refresh(true); ns.Chemins.finish() end,
  standAt = standAt, worldOf = worldOf, pos = function() return N, W end, set = function(n, w) N, W = n, w end, map = function(m) HERE = m end, face = function(a) FACING = a end }
]]
local X = assert(load(head, "@test_fleche (début)"))()
local A, P = X.A, ns.Chemins
local IN = false
IsIndoors = function() return IN end
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
ns:SetConfort("arrow", true); RunTimers()

-- Marche au cap de la flèche, 20 images par seconde, 14 m/s. each(n, w) : à chaque pas. Rend mètres faits, plus grand écart au
-- tracé, plus grand saut de la pointe en une image, arrivé ou non
local function walk(tn, tw, most, each)
  X.face(0)
  local done, off, jump, last, facing = 0, 0, 0, nil, 0
  for i = 1, most / 0.7 do
    NOW = NOW + 0.05
    local win, _, leg = A.get()
    if not leg then return done, off, jump, false end
    A.step(win, 0.05)
    if i % 10 == 0 then A.crumb() end
    P.tick()
    local n, w = X.pos()
    if (n - tn) ^ 2 + (w - tw) ^ 2 < 14 ^ 2 then return done, off, jump, true end
    if each then each(n, w, leg) end
    local a = facing + (win.tex._rot or 0)
    if last then local d = math.abs((a - last + math.pi) % (2 * math.pi) - math.pi); if d > jump then jump = d end end
    last = a
    if leg.pts then local _, d = P.project(leg.pts, n, w); off = math.max(off, d) end
    facing = a; X.face(a)
    X.set(n + math.cos(a) * 0.7, w + math.sin(a) * 0.7)
    done = done + 0.7
  end
  return done, off, jump, false
end
local function length(pts) local l = 0; for i = 3, #pts, 2 do l = l + math.sqrt((pts[i] - pts[i - 2]) ^ 2 + (pts[i + 1] - pts[i - 1]) ^ 2) end return l end

-- 1) Le repaire des Grumegueules : du fond du tunnel (la capture : 67.5, 4.0 puis 65.6, 2.6) au Val Grêlé
for _, s in ipairs({ { 67.5, 4.0 }, { 65.6, 2.6 } }) do
  X.standAt(1448, s[1], s[2]); IN = true
  X.go(1448, 50, 50); X.go(1448, 41, 42) -- (un autre but entre les deux : rien de gardé du premier passage)
  local n, w = X.pos()
  check("au repaire (" .. s[1] .. ", " .. s[2] .. ") : un couloir connu", P.tunnel(1, n, w))
  local _, _, leg = A.get()
  check("un chemin", leg and leg.pts)
  -- Tant qu'il est sous terre, il suit le couloir jusqu'à la bouche de Gangrebois
  local T, mouth = {}, nil
  for a, b in ns.RELIEF_TUNNELS[1][9]:gmatch("(%-?%d+),(%-?%d+)") do T[#T + 1] = tonumber(a); T[#T + 1] = tonumber(b) end
  local worst = 0
  local tn, tw = X.worldOf(1448, 0.41, 0.42)
  local long = length(leg.pts)
  local done, off, jump, ok = walk(tn, tw, long * 1.3, function(a, b)
    if IN then
      local _, d = P.project(T, a, b); worst = math.max(worst, d)
      if (a - T[1]) ^ 2 + (b - T[2]) ^ 2 < 64 then IN = false; mouth = true end
    end
  end)
  check("il sort par la bouche de Gangrebois", mouth)
  check("sous terre, jamais hors du couloir", worst < 12, worst)
  check("il arrive, en marchant la longueur annoncée", ok and done < long * 1.08, done .. " pour " .. long)
  check("la pointe ne saute pas", jump < 0.9, jump)
  check("la marche reste sur les points de la carte", off < 12, off)
end

-- 2) Traverser : de Gangrebois au Reflet-de-Lune par le tunnel, le chemin passe dans le couloir
do
  IN = false; X.standAt(1448, 64, 12)
  local a, b
  P.start(function() local n, w = X.pos(); a = P.way(1, n, w, 7354, -2204) end); P.finish()
  local T, worst = {}, 0
  for x, y in ns.RELIEF_TUNNELS[1][10]:gmatch("(%-?%d+),(%-?%d+)") do T[#T + 1] = tonumber(x); T[#T + 1] = tonumber(y) end
  for i = 1, a and #T or 0, 2 do local _, d = P.project(a, T[i], T[i + 1]); worst = math.max(worst, d) end
  check("dehors → dehors, par le tunnel : chaque tournant du couloir", a and worst < 20, worst)
  -- Une destination au milieu du couloir, depuis dehors ; et de là, un autre point du même couloir
  P.start(function() local n, w = X.pos(); a = P.way(1, n, w, 7024, -2160); b = P.way(1, 7024, -2160, 6904, -2086, { inside = true }) end); P.finish()
  check("dehors → un point sous terre", a and length(a) > 250 and length(a) < 700, a and length(a))
  check("d'un point à l'autre du même couloir", b and length(b) > 150 and length(b) < 260, b and length(b))
end

-- 3) Une grotte que nos données ne connaissent pas : on ressort par où l'on est entré
do
  IN = false; X.standAt(1411, 50, 50); A.crumb()
  local n0, w0 = X.pos()
  IN = true
  for _, s in ipairs({ { 1, 0, 60 }, { 0, 1, 40 }, { 1, 0, 50 } }) do for _ = 1, s[3] / 5 do local n, w = X.pos(); X.set(n + s[1] * 5, w + s[2] * 5); A.crumb() end end
  check("ses pas sont retenus", #A.trail() >= 30, #A.trail())
  -- (un aller-retour dans une salle s'efface)
  local before = #A.trail()
  for _, d in ipairs({ 5, 5, 5, -5, -5, -5 }) do local n, w = X.pos(); X.set(n, w - d); A.crumb() end
  check("une boucle s'efface", #A.trail() <= before + 4, #A.trail() .. " contre " .. before)
  X.go(1411, 50, 20)
  local _, _, leg = A.get()
  local _, d = P.project(leg.pts, n0, w0)
  local _, e = P.project(leg.pts, n0 + 60, w0 + 20)
  check("le chemin repasse par ses pas, puis par l'entrée", d < 6 and e < 6, d .. " / " .. e)
  local n, w = X.pos()
  X.go(1411, 50, 47.5); _, _, leg = A.get()
  check("destination toute proche, sans doute dans la grotte : pas de détour par l'entrée", not leg.pts)
  IN = false; X.standAt(1411, 50, 50); NOW = NOW + 2; A.step(A.get(), 0.05); P.finish(); _, _, leg = A.get()
  check("sorti de la grotte : le chemin revient aussitôt", leg.pts ~= nil)
  A.crumb(); check("dehors : les pas repartent de zéro", #A.trail() == 2)
end

-- 4) Dehors, sur six trajets réels : arrivé, sans détour, sans saut
for _, r in ipairs({ { 1411, 45, 12, 1411, 52, 43 }, { 1448, 51, 82, 1448, 41, 42 }, { 1452, 60, 38, 1452, 30, 37 }, { 1413, 52, 30, 1413, 45, 59 }, { 1448, 64, 12, 1448, 42, 62 }, { 1411, 53, 42, 1411, 43, 20 } }) do
  X.standAt(r[1], r[2], r[3]); IN = false; A.crumb()
  X.go(r[4], r[5], r[6])
  local _, _, leg = A.get()
  local tn, tw = X.worldOf(r[4], r[5] / 100, r[6] / 100)
  local name = string.format("%d (%d, %d) → (%d, %d)", r[1], r[2], r[3], r[5], r[6])
  if not (leg and leg.last and leg.pts) then check(name .. " : un chemin", false, leg and tostring(leg.last) .. tostring(leg.pts)) else
    local long = length(leg.pts)
    local done, off, jump, ok = walk(tn, tw, long * 1.3)
    check(name .. " : arrivé, sans détour", ok and done < long * 1.06, done .. " pour " .. long)
    check(name .. " : pointe stable, sur les points", jump < 0.9 and off < 12, jump .. " rad, " .. off .. " m")
  end
end
-- 5) Écarté du chemin : il est refait depuis là où tu es
do
  local _, _, leg = A.get()
  X.standAt(1411, 45, 12); X.go(1411, 52, 43); _, _, leg = A.get()
  local old = leg.pts
  local n, w = X.pos(); X.set(n - 150, w - 120)
  NOW = NOW + 2; A.step(A.get(), 0.05); P.finish()
  _, _, leg = A.get(); n, w = X.pos()
  local _, d = P.project(leg.pts, n, w)
  check("écarté de 190 m : nouveau chemin depuis ta place", leg.pts ~= old and d < 1, d)
end
if fails > 0 then print(fails .. " ÉCHEC(S)"); error("échecs") end
print("OK : la marche suit la flèche")
