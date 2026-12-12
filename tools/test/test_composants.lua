-- Où trouver chaque composant (ComposantsData.lua, RecipeBook.lua) : marchands de ton camp, créatures, dépeçage, pêche,
-- contenants ; stock limité ; infobulle à allumer ; repère sur la carte
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local MAPS = { [1426] = "Dun Morogh", [1412] = "Mulgore", [1429] = "Forêt d'Elwynn", [1413] = "Les Tarides", [1453] = "Hurlevent", [1420] = "Clairières de Tirisfal" }
C_Map.GetMapInfo = function(m) return MAPS[m] and { mapID = m, name = MAPS[m] } or nil end
C_Map.GetBestMapForUnit = function() return 1413 end
local function flat(t) local o = {}; for _, l in ipairs(t or {}) do o[#o + 1] = l[1] .. "=" .. l[2] end return table.concat(o, " / ") end

-- Données
local n = 0; for _ in pairs(ns.REAGENT_WHERE) do n = n + 1 end
check("près de 300 composants placés", n >= 250, n)
check("Feuillargent : vendu en quantité limitée", ns.VendorLimited(765) and not ns.VendorLimited(2589))

-- Marchands de ton camp seulement, celui de ta carte d'abord
local w = ns.ReagentWhere(765)
local s = flat(w)
check("Horde : pas de marchand de l'Alliance", not s:find("Maria Lumere", 1, true), s)
check("celui de ta carte en premier, avec stock limité", w and w[1][1] == "Marchand" and w[1][2]:find("Hula'mahi", 1, true) and w[1][2]:find("stock limité", 1, true) and w[1].way, s)
-- Créatures, dépeçage, pêche, contenant
s = flat(ns.ReagentWhere(2589))
check("étoffe de lin : butin, et combien d'autres", s:find("^Butin=") and s:find("autres", 1, true), s)
s = flat(ns.ReagentWhere(4235))
check("cuir lourd : dépeçage", s:find("^Dépeçage=") ~= nil, s)
s = flat(ns.ReagentWhere(6291))
check("pêche : les zones, nommées par le jeu", s == "Pêche=Dun Morogh, Mulgore, Forêt d'Elwynn", s)
check("contenant : son objet", flat(ns.ReagentWhere(7974)):find("^Dans=") ~= nil, flat(ns.ReagentWhere(7974)))
check("pas dans les données : rien", ns.ReagentWhere(999999) == nil)

-- Repère sur le premier endroit
local went; ns.GoTo = function(map, x, y, name) went = { map, x, y, name } return true end
check("repère : le marchand de ta carte", ns.ReagentGo(765) and went[1] == 1413 and went[4]:find("Hula'mahi", 1, true), went and went[4])

-- Stock limité : l'hôtel des ventes compte quand il en a
ns.AHPrice = function(_, id) return id == 765 and 30 or nil end
ns.VendorPrice = function(_, id) return (id == 765 or id == 2589) and 20 or nil end
local c = ns:ItemCost(765)
check("stock limité et prix à l'HV : l'HV", c.src == "ah" and c.unit == 30 and c.limited, c.src)
ns.AHPrice = function() return nil end
c = ns:ItemCost(765)
check("sans prix à l'HV : le marchand quand même", c.src == "vendor" and c.unit == 20)
check("toujours en vente : le marchand", ns:ItemCost(2589).src == "vendor" and not ns:ItemCost(2589).limited)

-- Infobulle : coupée au départ, puis deux lignes au plus
local lines = {}
local fake = { AddDoubleLine = function(_, a, b) lines[#lines + 1] = tostring(a) .. " " .. tostring(b) end, AddLine = function(_, a) lines[#lines + 1] = tostring(a) end }
local function tipFor(id) lines = {}; for _, f in ipairs(ns.TOOLTIP_EXTRA) do pcall(f, fake, id, nil, function() end) end return lines end
check("infobulle coupée au départ", #tipFor(765) == 0 and ns:Confort("reagentTip") == false)
ns:SetConfort("reagentTip", true)
local t = tipFor(765)
check("infobulle : le marchand, deux lignes au plus", #t >= 1 and #t <= 2 and t[1]:find("Hula'mahi", 1, true), table.concat(t, " / "))

if fails > 0 then print(fails .. " ÉCHEC(S)") os.exit(1) end
print("COMPOSANTS OK")
