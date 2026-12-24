-- Où trouver un composant, suite : herbes et filons (zones), vraie distance, « tout afficher », désenchantement, entrée du
-- donjon pour un butin de donjon
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
C_Map.GetMapInfo = function(m) return { mapID = m, name = "Zone" .. m } end
local function flat(t) local o = {}; for _, l in ipairs(t or {}) do o[#o + 1] = l[1] .. "=" .. l[2] end return table.concat(o, " / ") end

-- Herbes et filons : les zones les plus fournies
local s = flat(ns.ReagentWhere(2447)) -- Pacifique
check("herbe : sa compétence et ses zones", s:find("compétence 1 · Zone", 1, true) ~= nil, s)
local g = ns.GatherZones(2447)
check("zones les plus fournies d'abord", g and #g.zones >= 3 and g.zones[1].n >= g.zones[2].n, g and #g.zones)
s = flat(ns.ReagentWhere(2770)) -- minerai de cuivre
check("filon : minage", s:find("compétence 1", 1, true) ~= nil, s)
local shown
ns.GatherShow = function(map, item, nodes) shown = { map, nodes } end
ns.GoTo = function() return true end
local sold = ns.REAGENT_WHERE[2447]; ns.REAGENT_WHERE[2447] = nil -- (sans marchand : la cueillette)
check("clic : la carte de la zone, ses points seulement", ns.ReagentGo(2447) and shown and shown[1] == g.zones[1].map and shown[2][1] == g.zones[1].node)
ns.REAGENT_WHERE[2447] = sold

-- Désenchantement : quels objets le donnent
check("poussière étrange : objets verts de bas niveau", (ns.DisenchantSources(10940) or ""):find("verts (niveau 5 à 25)", 1, true), ns.DisenchantSources(10940))
local shard = ns.DisenchantSources(10978) or ""
check("petit éclat scintillant : verts et bleus", shard:find("verts", 1, true) and shard:find("bleus", 1, true), shard)
-- (24/12/2026) ce que WoW Forever change au désenchantement
check("grand éclat brillant : aussi les épiques dès 56", (ns.DisenchantSources(14344) or ""):find("épiques (niveau 56 et plus)", 1, true), ns.DisenchantSources(14344))
check("petit éclat scintillant : bleus de 16 à 25", (ns.DisenchantSources(10978) or ""):find("bleus (niveau 16 à 25)", 1, true), ns.DisenchantSources(10978))
check("poussière étrange : aussi les bleus sous 21", (ns.DisenchantSources(10940) or ""):find("bleus (niveau 5 à 20)", 1, true), ns.DisenchantSources(10940))
check("cristal du Néant : épiques", (ns.DisenchantSources(20725) or ""):find("épiques", 1, true), ns.DisenchantSources(20725))
check("dans « où le trouver »", flat(ns.ReagentWhere(10940)):find("Désenchantement=objets", 1, true), flat(ns.ReagentWhere(10940)))
check("rien à désenchanter : rien", ns.DisenchantSources(2589) == nil)

-- Vraie distance : le plus proche d'abord, et à combien
CreateVector2D = function(x, y) return { x = x, y = y } end
C_Map.GetBestMapForUnit = function() return 1413 end
C_Map.GetPlayerMapPosition = function() return { GetXY = function() return 0.5, 0.5 end } end
C_Map.GetWorldPosFromMapPos = function(map, v)
  -- un continent pour tout, 10 000 m de large par carte, cartes côte à côte
  return 1, { GetXY = function() return (map % 100) * 10000 + v.x * 10000, v.y * 10000 end }
end
local w = ns.ReagentWhere(2589, 8) -- étoffe de lin : beaucoup de créatures
local d, sorted, prev = 0, true, -1
for _, l in ipairs(w or {}) do
  local km = l[2]:match("· ([%d,]+) km") or l[2]:match("· (%d+) m$")
  if l.way then
    d = d + 1
    local v = ns.DistanceTo(l.way.map, l.way.x, l.way.y)
    if not v or v < prev then sorted = false end
    prev = v or prev
  end
end
check("créatures : la plus proche d'abord", d >= 2 and sorted, flat(w))
check("et à combien", flat(w):find(" m", 1, true) or flat(w):find(" km", 1, true), flat(w))
check("distance : mètres puis kilomètres", ns.DistanceText(812) == "810 m" and ns.DistanceText(2400) == "2,4 km", ns.DistanceText(2400))

-- Tout afficher
local few, all = ns.ReagentWhere(2589, 4), ns.ReagentWhere(2589, 4, true)
check("« et N autres » : il y a plus à voir", ns.ReagentWhereMore(few))
local ids = 0; for _ in ns.REAGENT_WHERE[2589]:match("d%d*:([%d,]+)"):gmatch("%d+") do ids = ids + 1 end
check("tout afficher : toutes les créatures connues", #all > #few and #all >= ids - 1, #all .. "/" .. #few .. "/" .. ids)

-- Butin de donjon : l'entrée du donjon
local item, npc
for id, raw in pairs(ns.REAGENT_WHERE) do
  local list = raw:match("d%d*:([%d,]+)")
  for x in (list or ""):gmatch("%d+") do
    local n = ns.RecipeNpc(x)
    if n and n.area and ns.INSTANCE_INFO[n.area] and n.map and not item then item, npc = id, n end
  end
end
check("un composant tombé en donjon", item ~= nil)
if item then
  local lines = ns.ReagentWhere(item, 60, true)
  local hit
  for _, l in ipairs(lines) do if l.way and l.way.zone == npc.area then hit = l end end
  check("son entrée, nommée", hit and hit[2]:find("(entrée)", 1, true) and hit.way.name:find("entrée", 1, true), hit and hit[2])
end
-- Essence de terre au cratère d'Un'Goro (capture du 24/12/2026) : avec cinq créatures gardées, l'infobulle envoyait à
-- Gangrebois alors qu'une créature du cratère en donne
do
  C_Map.GetBestMapForUnit = function() return 1449 end
  local realDist = ns.DistanceTo
  ns.DistanceTo = function(map) return map == 1449 and 300 or 12500 end -- (tu es dans le cratère)
  local where = ns.ReagentWhere(7076, 2)
  ns.DistanceTo = realDist
  check("Essence de terre à Un'Goro : la première créature est sur ta carte", where and where[1] and where[1].way and where[1].way.map == 1449, where and where[1] and where[1][2])
  local n = 0
  for _ in tostring(ns.REAGENT_WHERE[7076]):match("d%d*:([%d,]+)"):gmatch("%d+") do n = n + 1 end
  check("jusqu'à 16 créatures gardées par composant", n == 16, n)
end
print(fails == 0 and "OK     où trouver un composant, suite" or ("ÉCHEC  " .. fails))
if fails > 0 then os.exit(1) end
