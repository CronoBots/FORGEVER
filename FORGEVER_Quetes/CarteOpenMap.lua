-- FORGEVER — Lien avec la carte d'OpenMap (26/12/2026 : « avec OpenMap, les points verts n'apparaissent pas », puis
-- « ok » pour brancher). OpenMap montre tout Azeroth d'un seul tenant sur la carte du monde : la carte du jeu dessous
-- n'est plus la zone mais une carte « hôte », et un repère posé sur « la carte de Feralas » n'a plus où se poser.
-- Tout ce qui touche à OpenMap est ici, et seulement par son interface publique (OpenMapAPI, lecture seule) :
-- rien d'OpenMap n'est modifié, et sans lui ce fichier ne fait rien.
--   ns.MapBridge.place(carte, x, y, affichée) → x, y sur la carte affichée (0 à 1, parfois au-delà), ou nil
--   ns.MapBridge.top()                        → niveau au-dessus duquel un cadre se voit sur sa carte, ou nil
--   ns.MapBridge.onChange(fn)                 → fn() quand sa carte prend ou rend la place
local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes et réputations : la table partagée de FORGEVER, Data.lua)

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
-- Sa carte d'un seul tenant est-elle à l'écran ?
function B.on()
  local a = api()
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
local hooked = {}
function B.onChange(fn)
  local a = api()
  if not (a and type(fn) == "function" and type(a.RegisterCallback) == "function") or hooked[fn] then return end
  hooked[fn] = true
  -- (CallbackHandler : le propriétaire, l'événement, la fonction)
  pcall(a.RegisterCallback, B, "OpenMap_StitchedChanged", function() pcall(fn) end)
end
