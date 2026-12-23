-- Tous les objets, menu Source (23/12/2026) : trois façons de jouer en tête : sans donjon ni raid, à acheter (marchand ou vu
-- à l'hôtel des ventes), dans ma zone (butin, quêtes et marchands de l'endroit où tu es).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 60, faction = "Horde", name = "Test" }
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local ZONE, AREA = "", {}
GetRealZoneText = function() return ZONE end
C_Map.GetAreaInfo = function(id) return AREA[id] end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local ok = ns._LookSrcOk
-- Un objet de chaque sorte, pris dans la base
local pick = {}
for id, raw in pairs(ns.ITEMS_DB) do
  local t, z = raw:match("|(%a):?(%d*)[^|]*$")
  local d = ns.DBItem(id)
  if t == "d" then
    local kind = ns.INSTANCES[tonumber(z) or 0]
    local k = kind == 2 and "raid" or kind == 1 and "dungeon" or "world"
    pick[k] = pick[k] or d
  elseif t == "w" then if not pick.w or (not pick.wOk and ns:CanWear(d)) then pick.w = d; pick.wOk = ns:CanWear(d) end -- (un que tu peux porter)
  elseif t == "q" or t == "v" or t == "c" or t == "r" then pick[t] = pick[t] or d end
end
check("un objet de chaque sorte dans la base", pick.raid and pick.dungeon and pick.world and pick.q and pick.v and pick.c and pick.r and pick.w ~= nil)

-- Sans donjon ni raid
check("sans donjon ni raid : butin de donjon et de raid écartés", not ok(pick.dungeon, "solo") and not ok(pick.raid, "solo"))
check("… quête, marchand, métier, réputation, monde gardés", ok(pick.q, "solo") and ok(pick.v, "solo") and ok(pick.c, "solo") and ok(pick.r, "solo") and ok(pick.world, "solo") and ok(pick.w, "solo"))
-- À acheter
local PRICE = {}
ns.AHPrice = function(_, id) return PRICE[id] end
check("à acheter : un objet de marchand", ok(pick.v, "buy"))
check("… un butin jamais vu à l'hôtel des ventes : non", not ok(pick.w, "buy") and not ok(pick.dungeon, "buy"))
PRICE[pick.w.id] = 12345
check("… le même, vu à l'hôtel des ventes : oui", ok(pick.w, "buy"))
ns.AHPrice = function() error("panne") end
check("… lecture des prix en panne : pas d'erreur, le marchand reste", ok(pick.v, "buy") and not ok(pick.w, "buy"))
ns.AHPrice = function(_, id) return PRICE[id] end
-- Dans ma zone
local function zoneOf(d) return tonumber((select(2, ns.ParseSource(d.src)))) end
local qz, vz, dz = zoneOf(pick.q), zoneOf(pick.v), zoneOf(pick.dungeon)
AREA[qz] = "Zone de la quête"; AREA[vz] = AREA[vz] or "Ville du marchand"
ZONE = "Zone de la quête"
local here, name = ns._LookHere()
check("l'endroit où tu es est reconnu par son nom", here[qz] == true and name == "Zone de la quête")
check("dans ma zone : la quête d'ici, pas le marchand d'ailleurs", ok(pick.q, "zone", here) and (vz == qz or not ok(pick.v, "zone", here)))
check("… ni métier, ni réputation, ni butin sans zone", not ok(pick.c, "zone", here) and not ok(pick.r, "zone", here) and not ok(pick.w, "zone", here))
ZONE = "Nulle part"; here = ns._LookHere()
check("zone inconnue de la base : rien", next(here) == nil and not ok(pick.q, "zone", here))
ns.HereInstance = function() return dz end
here = ns._LookHere()
check("dans un donjon : son butin", here[dz] == true and ok(pick.dungeon, "zone", here) and not ok(pick.q, "zone", here) or qz == dz)
ns.HereInstance = function() return nil end
-- Les choix d'origine marchent comme avant
check("les anciens choix : inchangés", ok(pick.dungeon, "dungeon") and not ok(pick.q, "dungeon") and ok(pick.q, "quest") and ok(pick.v, false))

-- La page
ns:ShowHub("lookup")
local hub = WFOHubFrame
local F = ns._LookFilters
local function rows() local n, ids = 0, {}; for _, r in ipairs(hub.rows) do if r._shown and r.data and r.data.id then n = n + 1; ids[#ids + 1] = r.data.id end end return n, ids end
F.src = false; hub.query = ""; ns:ShowHub("lookup")
check("rien de choisi : la liste des emplacements, pas d'objets", rows() == 0)
F.slot = "head"; ns:ShowHub("lookup"); local all = rows()
F.src = "solo"; ns:ShowHub("lookup"); local solo, ids = rows()
local bad
for _, id in ipairs(ids) do if not ok(ns.DBItem(id), "solo") then bad = id end end
check("un emplacement, sans donjon ni raid : seulement des objets hors donjon", solo > 0 and bad == nil, bad)
F.slot = false; F.src = "buy"; ns:ShowHub("lookup"); local buy
buy, ids = rows(); bad = nil
for _, id in ipairs(ids) do if not ok(ns.DBItem(id), "buy") then bad = id end end
check("à acheter, sans choisir d'emplacement : la liste arrive tout de suite", buy > 0 and bad == nil, buy)
local priced
for _, r in ipairs(hub.rows) do if r._shown and r.data and r.data.id == pick.w.id then priced = r.data.sub end end
check("… un objet vu à l'hôtel des ventes y est, avec son prix", pick.wOk == true and priced ~= nil and priced:find("hôtel des ventes", 1, true) ~= nil, priced)
ZONE = "Nulle part"; F.src = "zone"; ns:ShowHub("lookup")
check("dans ma zone, endroit sans rien : une phrase claire, pas d'objets", rows() == 0)
F.src = false; ns:ShowHub("lookup")
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)")); os.exit(fails == 0 and 0 or 1)
