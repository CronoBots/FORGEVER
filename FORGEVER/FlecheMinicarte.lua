local _, ns = ...

-- FORGEVER — Le chemin de la flèche, aussi sur la minicarte (31/12/2026 : « chemin tracé sur la map mais pas la
-- minimap ? » — « oui, et optimise tout ça super professionnel »).
-- Le même trajet que sur la carte du monde (FlecheChemin.lua), pour le bout qui passe près de toi : des points de la
-- couleur du thème, posés à intervalle régulier le long du chemin à pied. Ils sont comptés depuis l'arrivée, donc ils
-- restent fixés au sol quand tu avances ; ils suivent le zoom, la rotation et la forme (ronde ou carrée) de la
-- minicarte, s'estompent près du bord et laissent ta flèche dégagée au centre.
-- Rien quand la flèche ne mène nulle part, en vol ou en bateau (ces morceaux ne se suivent pas au sol), ni en donjon.
-- Le calcul des positions est séparé du dessin (points), pour être vérifié sans le jeu.

local DOT = "Interface\\AddOns\\FORGEVER\\Media\\circle"
local GAP, SIZE, MOST = 8, 4, 90 -- pixels entre deux points ; taille d'un point ; points à l'écran au plus
local CENTER, FADE = 8, 10 -- pixels laissés libres autour de toi ; largeur du fondu au bord

local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(f, ...)
  if ok then return a, b, c, d end
end
local function on() return ns:ConfortOn("arrow") and ns:ConfortOn("arrowPathMini") end

---------------------------------------------------------------------------
-- Où poser les points : { x, y, opacité, x, y, opacité… } en pixels depuis le centre de la minicarte, et leur nombre
--   list : les morceaux du trajet (FlecheChemin.lua) ; c, n, w : toi (continent, nord, ouest, en mètres)
--   radius : mètres visibles du centre au bord ; half : pixels du centre au bord ; turn : rotation (radians)
---------------------------------------------------------------------------
local function points(list, c, n, w, radius, half, turn, square)
  local out, k = {}, 0
  local scale = half / radius -- pixels par mètre
  local gap = GAP / scale -- mètres entre deux points
  local reach = radius * (square and 1.42 or 1) -- (carrée : les coins voient plus loin)
  local edge = half * 0.94
  local cos, sin = math.cos(turn), math.sin(turn)
  for _, p in ipairs(list) do
    local pts = p.pts
    if not p.ride and p.c == c and type(pts) == "table" then
      local left = gap / 2 -- du bout du morceau au prochain point, en remontant vers toi
      for i = #pts - 1, 3, -2 do
        local an, aw, bn, bw = pts[i], pts[i + 1], pts[i - 2], pts[i - 1]
        local dn, dw = bn - an, bw - aw
        local seg = math.sqrt(dn * dn + dw * dw)
        if seg > 0 then
          -- (seul le bout du trait qui passe dans la minicarte est parcouru : un trait d'un kilomètre ne coûte rien)
          -- (la distance se prend à la droite entière, pas au bout du trait : la fenêtre « t ± span » est posée autour de
          -- ta projection sur cette droite. Prise au bout du trait, elle était trop courte dès que tu n'étais pas en
          -- face de lui, et des points manquaient après chaque tournant, vers le bord de la minicarte.)
          local t = ((n - an) * dn + (w - aw) * dw) / seg
          local d2 = (an + dn * t / seg - n) ^ 2 + (aw + dw * t / seg - w) ^ 2
          if d2 < reach * reach then
            local span = math.sqrt(reach * reach - d2)
            local from, to = math.max(0, t - span), math.min(seg, t + span)
            local s = left
            if from > s then s = s + math.ceil((from - s) / gap) * gap end
            while s <= to and k < MOST do
              local e, u = w - (aw + dw * s / seg), (an + dn * s / seg) - n -- (mètres vers l'est, vers le nord)
              local x, y = (e * cos + u * sin) * scale, (u * cos - e * sin) * scale
              local near = math.sqrt(x * x + y * y)
              local far = square and math.max(math.abs(x), math.abs(y)) or near
              if far < edge and near > CENTER then
                k = k + 1
                out[k * 3 - 2], out[k * 3 - 1], out[k * 3] = x, y, math.min(1, (edge - far) / FADE)
              end
              s = s + gap
            end
          end
          -- (le rythme continue d'un trait au suivant : pas de trou ni de point double aux tournants)
          if seg >= left then left = gap - (seg - left) % gap else left = left - seg end
        end
      end
    end
  end
  return out, k
end

---------------------------------------------------------------------------
-- Le dessin
---------------------------------------------------------------------------
local frame, dots = nil, {}
local list, listAt = nil, -1e9
local last = {}
local shown = 0
-- (les points au-delà de « shown » sont déjà cachés : sans rien d'affiché, cacher ne coûte rien)
local function hideFrom(i)
  for j = i, shown do dots[j].shade:Hide(); dots[j].core:Hide() end
  shown = math.min(shown, i - 1)
end
-- Le trajet en une chaîne : sert à ne redessiner que s'il a changé
local function listSig(l)
  local t = {}
  for i, p in ipairs(l) do
    local pts = type(p.pts) == "table" and p.pts or {}
    t[i] = tostring(p.c) .. (p.ride and "r" or "") .. #pts .. ":" .. tostring(pts[1]) .. ":" .. tostring(pts[2]) .. ":" .. tostring(pts[#pts - 1]) .. ":" .. tostring(pts[#pts])
  end
  return table.concat(t, "|")
end
local sigNow
local function dot(i)
  local d = dots[i]
  if not d then
    d = { shade = frame:CreateTexture(nil, "ARTWORK"), core = frame:CreateTexture(nil, "OVERLAY") }
    d.shade:SetTexture(DOT); d.core:SetTexture(DOT)
    d.shade:SetSize(SIZE * 1.7, SIZE * 1.7); d.core:SetSize(SIZE, SIZE)
    dots[i] = d
  end
  return d
end
local function tick(force)
  if not frame then return end
  if not on() then list = nil; hideFrom(1) return end
  local now = GetTime and GetTime() or 0
  -- Le trajet lui-même : relu deux fois par seconde (le chemin à pied se recalcule quand tu t'en écartes)
  if force or now - listAt >= 0.5 or now < listAt then
    listAt = now
    local C = ns._FlecheChemin
    local ok, l = pcall(C and C.pieces or function() end, true)
    list = ok and type(l) == "table" and l or nil
    -- (même trajet qu'à la dernière lecture : rien à refaire si tu n'as pas bougé)
    local sig = list and listSig(list) or nil
    if sig ~= sigNow then sigNow = sig; force = true end
  end
  if not list then hideFrom(1) return end
  local n, w, _, c = ask(UnitPosition, "player")
  local radius = num(ask(C_Minimap and C_Minimap.GetViewRadius))
  if not (num(n) and num(w) and num(c) and radius and radius > 0) then hideFrom(1) return end
  local turn = ns.ConfortGetCVar and ns.ConfortGetCVar("rotateMinimap") == "1" and num(ask(GetPlayerFacing)) or 0
  local half = (num(Minimap:GetWidth()) or 140) / 2
  local square = _G.GetMinimapShape and ask(_G.GetMinimapShape) == "SQUARE" or false
  local col = ns.Theme and ns.Theme.accent() or { 1, 0.82, 0 }
  -- (immobile, même zoom, même trajet, même forme, même couleur : rien à refaire)
  if not force and last.n == n and last.w == w and last.r == radius and last.t == turn and last.h == half
    and last.s == square and last.c1 == col[1] and last.c2 == col[2] and last.c3 == col[3] then return end
  last.n, last.w, last.r, last.t, last.h = n, w, radius, turn, half
  last.s, last.c1, last.c2, last.c3 = square, col[1], col[2], col[3]
  local out, k = points(list, c, n, w, radius, half, turn, square)
  for i = 1, k do
    local d = dot(i)
    local x, y, a = out[i * 3 - 2], out[i * 3 - 1], out[i * 3]
    d.core:SetVertexColor(col[1], col[2], col[3], a); d.shade:SetVertexColor(0, 0, 0, 0.6 * a)
    d.core:ClearAllPoints(); d.core:SetPoint("CENTER", Minimap, "CENTER", x, y)
    d.shade:ClearAllPoints(); d.shade:SetPoint("CENTER", Minimap, "CENTER", x, y)
    d.core:Show(); d.shade:Show()
  end
  if k >= shown then shown = k else hideFrom(k + 1) end
end
local function safe(force)
  local ok, err = pcall(tick, force)
  if not ok and ns.LogError then pcall(ns.LogError, ns, err) end
end

local function setup()
  local want = on() and Minimap ~= nil
  if want and not frame then
    frame = CreateFrame("Frame", nil, Minimap)
    frame:SetAllPoints(Minimap)
    local wait = 0
    -- (vingt fois par seconde, pour suivre tes pas et la rotation ; presque rien quand rien ne bouge)
    frame:SetScript("OnUpdate", function(_, e)
      wait = wait + (e or 0)
      if wait < 0.05 then return end
      wait = 0
      safe()
    end)
  end
  if frame then frame:SetShown(want and true or false) end
  if want then safe(true) elseif frame then list = nil; hideFrom(1) end
end
ns.ConfortEvent("arrowPathMini", { "PLAYER_ENTERING_WORLD" }, setup)
ns.ConfortWhen({ "arrow", "arrowPathMini" }, setup)

ns._FlecheMinicarte = { points = points, tick = function() safe(true) end, step = function() safe() end, -- (tests)
  shown = function() return shown end, dots = dots }
