-- FORGEVER — Lien avec la carte d'OpenMap (26/12/2026 : « avec OpenMap, les points verts n'apparaissent pas », puis
-- « ok » pour brancher). OpenMap montre tout Azeroth d'un seul tenant sur la carte du monde : la carte du jeu dessous
-- n'est plus la zone mais une carte « hôte », et un repère posé sur « la carte de Feralas » n'a plus où se poser.
-- Tout ce qui touche à OpenMap est ici, et seulement par son interface publique (OpenMapAPI, lecture seule) :
-- rien d'OpenMap n'est modifié, et sans lui ce fichier ne fait rien.
--   ns.MapBridge.place(carte, x, y, affichée) → x, y sur la carte affichée (0 à 1, parfois au-delà), ou nil
--   ns.MapBridge.top()                        → niveau au-dessus duquel un cadre se voit sur sa carte, ou nil
--   ns.MapBridge.onChange(fn)                 → fn() quand sa carte prend ou rend la place
--   ns.MapBridge.cursor()                     → la zone sous le curseur sur sa carte, et x, y dans cette zone
--   ns.MapBridge.viewMap()                    → la zone au centre de sa vue, ou nil
--   ns.MapBridge.onView(fn)                   → fn() quand sa vue bouge (quelques fois par seconde au plus)
--   ns.MapBridge.viewMaps()                   → les zones visibles dans sa vue, celle du centre d'abord
--   ns.MapBridge.zones(affichée)              → les zones dont on montre les points (visibles dans sa vue, puis la tienne)
--   ns.MapBridge.watch(dessin, actif)         → dessin() quand sa carte arrive, part, ou que les zones visibles changent
-- (dans le cœur de l'addon : les repères de la carte s'en servent, comme le module Quêtes et réputations)
local ADDON, ns = ...

local B = {}
ns.MapBridge = B
local function api()
  local a = rawget(_G, "OpenMapAPI")
  return type(a) == "table" and a or nil
end
local function call2(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b = pcall(fn, ...)
  if ok then return a, b end
end
-- Abonnements demandés avant qu'OpenMap soit chargé : faits dès qu'il est là
local waiting, hooked = {}, {}
local function subscribe()
  local a = api()
  if not (a and type(a.RegisterCallback) == "function") or #waiting == 0 then return end
  local list = waiting
  waiting = {}
  -- (CallbackHandler n'accepte qu'une fonction par propriétaire et par événement : un propriétaire par abonné)
  for _, w in ipairs(list) do pcall(a.RegisterCallback, {}, w[1], function() pcall(w[2]) end) end
end
-- Sa carte d'un seul tenant est-elle à l'écran ?
function B.on()
  local a = api()
  if a and #waiting > 0 then subscribe() end
  return a ~= nil and call2(a.IsStitched) == true
end
function B.place(map, x, y, shown)
  if not (ns.isNum(map) and ns.isNum(x) and ns.isNum(y) and ns.isNum(shown)) then return nil end
  if map == shown then return x, y end
  local a = api()
  if not (a and B.on()) then return nil end
  -- (de la zone au monde d'OpenMap, puis du monde à la carte hôte affichée ; hors de son monde : nil)
  local u, v = call2(a.WorldFromMap, map, x, y)
  if not (ns.isNum(u) and ns.isNum(v)) then return nil end
  local cx, cy = call2(a.MapFromWorld, shown, u, v)
  if ns.isNum(cx) and ns.isNum(cy) then return cx, cy end
end
function B.top()
  local a = api()
  local t = a and B.on() and call2(a.ArtTopLevel)
  return ns.isNum(t) and t or nil
end
-- Le lieu sous le curseur sur sa carte : la zone, et x, y dans cette zone (0 à 1) ; rien hors de sa carte
function B.cursor()
  local a = api()
  if not (a and B.on()) then return nil end
  local u, v = call2(a.CursorPosition)
  if not (ns.isNum(u) and ns.isNum(v)) then return nil end
  local m = call2(a.MapAt, u, v)
  if not ns.isNum(m) then return nil end
  local x, y = call2(a.MapFromWorld, m, u, v)
  if ns.isNum(x) and ns.isNum(y) then return m, x, y end
end
-- La zone au centre de sa vue : celle dont on montre les repères (tout Azeroth d'un coup en ferait des centaines)
function B.viewMap()
  local a = api()
  if not (a and B.on()) then return nil end
  local u, v = call2(a.GetView)
  if not (ns.isNum(u) and ns.isNum(v)) then return nil end
  local m = call2(a.MapAt, u, v)
  return ns.isNum(m) and m or nil
end
-- Les zones visibles dans sa vue (29/12/2026, captures : « de temps en temps les icônes disparaissent puis reviennent
-- avec le zoom/dézoom ») : seule la zone au centre de la vue avait ses points ; dès que le centre passait la frontière,
-- ceux de la zone voisine, encore à l'écran, s'effaçaient. La vue est sondée en 25 endroits : une zone qui en tient au
-- moins deux est à l'écran. Celle du centre d'abord, six au plus (vue de loin : pas tout Azeroth d'un coup).
local STEPS, MAX_ZONES = { -0.42, -0.21, 0, 0.21, 0.42 }, 6
function B.viewMaps()
  local out = {}
  local a = api()
  if not (a and B.on() and type(a.GetView) == "function") then return out end
  local ok, u, v, zoom = pcall(a.GetView)
  if not (ok and ns.isNum(u) and ns.isNum(v)) then return out end
  zoom = ns.isNum(zoom) and zoom > 0 and zoom or 1
  local centre = call2(a.MapAt, u, v)
  centre = ns.isNum(centre) and centre or nil
  local count, order = {}, {}
  for _, dv in ipairs(STEPS) do
    for _, du in ipairs(STEPS) do
      local m = (du == 0 and dv == 0) and centre or call2(a.MapAt, u + du / zoom, v + dv / zoom)
      if ns.isNum(m) then
        if not count[m] then count[m] = 0; order[#order + 1] = m end
        count[m] = count[m] + 1
      end
    end
  end
  if centre then out[1] = centre end
  local rest = {}
  for i, m in ipairs(order) do if m ~= centre and count[m] >= 2 then rest[#rest + 1] = { m, count[m], i } end end
  table.sort(rest, function(x, y) if x[2] ~= y[2] then return x[2] > y[2] end return x[3] < y[3] end)
  for _, r in ipairs(rest) do if #out < MAX_ZONES then out[#out + 1] = r[1] end end
  return out
end
-- (une ligne qui change dès que ces zones changent)
function B.viewKey() return table.concat(B.viewMaps(), ",") end
local function listen(event, fn)
  local key = event .. tostring(fn)
  if type(fn) ~= "function" or hooked[key] then return end
  hooked[key] = true
  waiting[#waiting + 1] = { event, fn }
  subscribe()
end
function B.onChange(fn) listen("OpenMap_StitchedChanged", fn) end
function B.onView(fn) listen("OpenMap_ViewChanged", fn) end

---------------------------------------------------------------------------
-- Le même chemin pour tout ce qui se dessine sur la carte (27/12/2026, « il faut un module map ») : rares, coffres,
-- bancs, bêtes, herbes et minerais, membres de la guilde, contour d'une bête passent par ces deux fonctions.
---------------------------------------------------------------------------
-- Les zones dont on montre les points quand sa carte est à l'écran : celles qui sont visibles dans sa vue (le centre
-- d'abord), puis celle où tu es (sans « shown », la carte du jeu dessous). Rien sans sa carte.
function B.zones(shown)
  local out = {}
  if not B.on() then return out end
  local seen = { [shown or 0] = true }
  local okH, here = pcall(function() return C_Map.GetBestMapForUnit("player") end)
  local list = B.viewMaps()
  list[#list + 1] = okH and here or false
  for _, m in ipairs(list) do
    if ns.isNum(m) and not seen[m] then seen[m] = true; out[#out + 1] = m end
  end
  return out
end
-- draw() rappelé quand sa carte prend ou rend la place, et quand les zones visibles dans sa vue changent (pas à chaque
-- glissement) ; active() : y a-t-il quelque chose à montrer
function B.watch(draw, active)
  local last
  local function run() last = B.viewKey(); draw() end
  B.onChange(run)
  B.onView(function()
    if not (WorldMapFrame and WorldMapFrame:IsShown()) or (active and not active()) then return end
    if B.viewKey() ~= last then run() end
  end)
  return function() last = B.viewKey() end -- (à appeler quand draw() tourne pour une autre raison)
end
