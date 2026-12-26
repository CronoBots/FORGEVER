-- FORGEVER — Lien avec la carte d'OpenMap (26/12/2026 : « avec OpenMap, les points verts n'apparaissent pas », puis
-- « ok » pour brancher). OpenMap montre tout Azeroth d'un seul tenant sur la carte du monde : la carte du jeu dessous
-- n'est plus la zone mais une carte « hôte », et un repère posé sur « la carte de Feralas » n'a plus où se poser.
-- Tout ce qui touche à OpenMap est ici, et seulement par son interface publique (OpenMapAPI, lecture seule) :
-- rien d'OpenMap n'est modifié, et sans lui ce fichier ne fait rien.
--   ns.MapBridge.place(carte, x, y, affichée) → x, y sur la carte affichée (0 à 1, parfois au-delà), ou nil
--   ns.MapBridge.top()                        → niveau au-dessus duquel un cadre se voit sur sa carte, ou nil
--   ns.MapBridge.onChange(fn)                 → fn() quand sa carte prend ou rend la place
--   ns.MapBridge.viewMap()                    → la zone au centre de sa vue, ou nil
--   ns.MapBridge.onView(fn)                   → fn() quand sa vue bouge (quelques fois par seconde au plus)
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
-- La zone au centre de sa vue : celle dont on montre les repères (tout Azeroth d'un coup en ferait des centaines)
function B.viewMap()
  local a = api()
  if not (a and B.on()) then return nil end
  local u, v = call2(a.GetView)
  if not (ns.isNum(u) and ns.isNum(v)) then return nil end
  local m = call2(a.MapAt, u, v)
  return ns.isNum(m) and m or nil
end
local function listen(event, fn)
  local key = event .. tostring(fn)
  if type(fn) ~= "function" or hooked[key] then return end
  hooked[key] = true
  waiting[#waiting + 1] = { event, fn }
  subscribe()
end
function B.onChange(fn) listen("OpenMap_StitchedChanged", fn) end
function B.onView(fn) listen("OpenMap_ViewChanged", fn) end
