-- 29/12/2026, captures : « de temps en temps les icônes disparaissent puis reviennent avec le zoom/dézoom ». Sur la
-- carte d'un seul tenant, seule la zone au centre de la vue avait ses points : ceux de la zone voisine, encore à
-- l'écran, s'effaçaient dès que le centre passait la frontière. Toutes les zones visibles ont maintenant les leurs.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, info) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and info) and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end end
local B = ns.MapBridge
check("sans la carte d'un seul tenant : aucune zone", #B.viewMaps() == 0 and B.viewKey() == "" and #B.zones(1) == 0)
-- Un monde de test : à gauche de u = 0,5 la zone 1440, à droite la zone 1447 ; tout en bas (v > 0,95) la zone 1454
local view = { 0.45, 0.5, 4 }
local heard = {}
OpenMapAPI = {
  IsStitched = function() return true end,
  GetView = function() return view[1], view[2], view[3] end,
  MapAt = function(u, v) if v > 0.95 then return 1454 end return u < 0.5 and 1440 or 1447 end,
  WorldFromMap = function(m, x, y) return x, y end,
  MapFromWorld = function(m, u, v) return u, v end,
  ArtTopLevel = function() return 5000 end,
  RegisterCallback = function(_, event, fn) heard[#heard + 1] = { event, fn } end,
}
local keepHere = C_Map.GetBestMapForUnit
C_Map.GetBestMapForUnit = function() return 1411 end
local z = B.viewMaps()
check("centre à gauche de la frontière : les deux zones visibles, celle du centre d'abord", #z == 2 and z[1] == 1440 and z[2] == 1447, table.concat(z, ","))
view[1] = 0.55
z = B.viewMaps()
check("centre passé à droite : les deux zones toujours là (avant : celle de gauche s'effaçait)", #z == 2 and z[1] == 1447 and z[2] == 1440, table.concat(z, ","))
local all = B.zones(99999)
check("zones à dessiner : les visibles, puis celle où tu es", #all == 3 and all[3] == 1411, table.concat(all, ","))
check("… jamais la carte déjà affichée", #B.zones(1440) == 2)
view[1] = 0.9
z = B.viewMaps()
check("zone voisine sortie de l'écran : une seule zone", #z == 1 and z[1] == 1447, table.concat(z, ","))
-- Une zone qui ne tient qu'un coin de la vue ne compte pas ; vue de très loin : six zones au plus
view[1], view[2], view[3] = 0.2, 0.86, 4
z = B.viewMaps()
check("zone qui n'occupe que le bas de la vue : comptée", #z == 2 and z[2] == 1454, table.concat(z, ","))
OpenMapAPI.MapAt = function(u, v) return 2000 + math.floor(u * 10) * 10 + math.floor(v * 10) end
view[1], view[2], view[3] = 0.5, 0.5, 1
z = B.viewMaps()
check("vue de loin : six zones au plus, celle du centre d'abord", #z <= 6 and z[1] == 2055, #z .. " " .. tostring(z[1]))
-- Le dessin est refait quand les zones visibles changent, pas à chaque glissement
OpenMapAPI.MapAt = function(u, v) return u < 0.5 and 1440 or 1447 end
view[1], view[2], view[3] = 0.3, 0.5, 4
local draws = 0
WorldMapFrame = WorldMapFrame or CreateFrame("Frame")
WorldMapFrame.IsShown = function() return true end
B.watch(function() draws = draws + 1 end, function() return true end)
local onView
for _, h in ipairs(heard) do if h[1] == "OpenMap_ViewChanged" then onView = h[2] end end
check("abonné aux mouvements de sa vue", type(onView) == "function")
onView(); local first = draws
view[1] = 0.32; onView()
check("glissement dans les mêmes zones : rien n'est refait", draws == first, draws .. " / " .. first)
view[1] = 0.45; onView()
check("une zone de plus entre dans la vue : redessiné", draws == first + 1)
view[1] = 0.55; onView()
check("le centre passe la frontière : redessiné, avec les deux zones", draws == first + 2 and #B.viewMaps() == 2)
-- Interface qui échoue : pas d'erreur, aucune zone
OpenMapAPI.MapAt = function() error("changé") end
check("interface qui échoue : pas d'erreur", pcall(B.viewMaps) and #B.viewMaps() == 0)
OpenMapAPI.GetView = function() error("changé") end
check("… vue illisible : aucune zone", #B.viewMaps() == 0)
OpenMapAPI = nil
C_Map.GetBestMapForUnit = keepHere
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
