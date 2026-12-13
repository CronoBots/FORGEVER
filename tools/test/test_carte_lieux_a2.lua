-- Carte du monde (lot A2) : transports de l'autre camp (option, plus pâles), et nos repères pâlis sous l'épingle que
-- le joueur pose sur la carte du jeu (ils lui laissent la souris)
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
local COMBAT, INSTANCE, TAXI, FLYING = false, false, false, false
InCombatLockdown = function() return COMBAT end
IsInInstance = function() return INSTANCE end
UnitOnTaxi = function() return TAXI end
IsFlying = function() return FLYING end
IsShiftKeyDown = function() return false end
local SERVER = 1796900000
GetServerTime = function() return SERVER end
hooksecurefunc = function(a, b, c)
  if type(a) == "string" then local old = _G[a]; _G[a] = function(...) local r = old(...); b(...); return r end
  else local old = a[b]; a[b] = function(...) local r = old(...); c(...); return r end end
end

-- La carte du jeu : fond de 1000 × 667, zoom 1
local F = MockFrame
F.SetMouseClickEnabled = function(s, v) s._click = v end
F.SetPassThroughButtons = function(s, b) assert(not COMBAT, "SetPassThroughButtons en combat"); s._pass = b end
F.SetAlpha = function(s, v) s._alpha = v end
F.SetVertexColor = function(s, r, g, b) s._color = { r, g, b } end
F.SetTexture = function(s, t) s._tex = t end
F.SetFrameLevel = function(s, n) s._level = n end
F.SetPoint = function(s, ...) s._point = { ... } end
F.IsVisible = function(s) return s._shown end
F.SetEnabled = function(s, v) s._enabled = v end
F.EnableMouse = function(s, v) s._mouse = v end
F.SetValue = function(s, v) s._value = v end
F.IsOwned = function() return true end
local TIP = {}
GameTooltip.SetOwner = function() TIP = {} end
GameTooltip.AddLine = function(_, t) TIP[#TIP + 1] = tostring(t) end
GameTooltip.AddDoubleLine = function(_, a, b) TIP[#TIP + 1] = a .. " | " .. b end
local canvas = F.new(); canvas.GetWidth = function() return 1000 end; canvas.GetHeight = function() return 667 end
WorldMapFrame = F.new("WorldMapFrame")
WorldMapFrame.ScrollContainer = F.new(); WorldMapFrame.ScrollContainer.Child = canvas
WorldMapFrame.ScrollContainer.GetChildren = function() end
WorldMapFrame.GetChildren = function() end
local MAP, ZOOM, ASKED = 1413, 1, nil
WorldMapFrame.GetMapID = function() return MAP end
WorldMapFrame.GetCanvasScale = function() return ZOOM end
WorldMapFrame.SetMapID = function() error("la carte du jeu ne doit pas être réglée par l'addon") end
WorldMapFrame.OnMapChanged = function() end
WorldMapFrame.OnCanvasScaleChanged = function() end
HideUIPanel = function() error("la carte du jeu ne doit pas être fermée par l'addon") end

local HERE, PX, PY = 1413, 0.5, 0.5
C_Map = {
  GetAreaInfo = function(id) return "Zone" .. id end,
  GetBestMapForUnit = function() return HERE end,
  GetPlayerMapPosition = function() if PX then return { x = PX, y = PY } end end,
  GetMapWorldSize = function() return 10000, 6667 end, -- 1 % = 100 mètres
  GetMapInfo = function(id)
    if id == 1414 or id == 1415 then return { mapID = id, name = "Continent " .. id, mapType = 2, parentMapID = 947 } end
    if id == 947 then return { mapID = 947, name = "Azeroth", mapType = 1, parentMapID = 0 } end
    local east = id >= 1416 and id <= 1437 or id == 1453 or id == 1455 or id == 1458 or id == 2548
    return { mapID = id, name = "Carte " .. id, mapType = 3, parentMapID = east and 1415 or 1414 }
  end,
  GetMapRectOnMap = function() return 0.4, 0.6, 0.4, 0.6 end,
  OpenWorldMap = function(id) ASKED = id end,
  SetUserWaypoint = function(p) WAYPOINT = p end,
}
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m, x, y } end }
local DONE, BAG = {}, {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return DONE[q] or false end
C_Item.GetItemCount = function(id) return BAG[id] or 0 end

-- Carte des vols : La Croisée (ici), Orgrimmar, Cabestan ; Camp Taurajo hors d'atteinte
local ROUTES = { [2] = { { 1, 2 } }, [3] = { { 1, 3 } }, [5] = { { 1, 2 }, { 2, 5 } } }
C_TaxiMap = { GetAllTaxiNodes = function() return {
  { slotIndex = 1, nodeID = 25, name = "La Croisée", state = 0, position = { x = 0.5, y = 0.5 } },
  { slotIndex = 2, nodeID = 23, name = "Orgrimmar", state = 1, position = { x = 0.6, y = 0.4 } },
  { slotIndex = 3, nodeID = 80, name = "Cabestan", state = 1, position = { x = 0.6, y = 0.6 } },
  { slotIndex = 4, nodeID = 77, name = "Camp Taurajo", state = 2, position = { x = 0.45, y = 0.6 } },
  { slotIndex = 5, nodeID = 53, name = "Long-Guet", state = 1, position = { x = 0.7, y = 0.2 } },
} end }
GetTaxiMapID = function() return 1414 end
GetNumRoutes = function(s) return ROUTES[s] and #ROUTES[s] or 0 end
TaxiGetNodeSlot = function(s, r, src) return ROUTES[s][r][src and 1 or 2] end
TakeTaxiNode = function() end
TaxiRequestEarlyLanding = function() end
TaxiNodeOnButtonEnter = function() TIP = {} end
ERR_NEWTAXIPATH = "Nouvelle destination apprise !"

ns = LoadAddon("FORGEVER")
local D = ns.LIEUX
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
F.SetMouseMotionEnabled = function(s, v) s._motion = v end

FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local T = ns._Lieux
local function count(kind) local n = 0; for _, e in ipairs(T.shown()) do if not kind or e.kind == kind then n = n + 1 end end return n end
local function find(kind, fn) for i, e in ipairs(T.shown()) do if e.kind == kind and (not fn or fn(e.d)) then return T.pins[i], e end end end
local function go(map) MAP = map; WorldMapFrame:OnMapChanged() end
WorldMapFrame:Show(); RunTimers()

-- Transports de l'autre camp (option « lmTransportOther », sous « Bateaux, zeppelins et tram ») ----------------------
check("option coupée au départ", ns:Confort("lmTransportOther") ~= true and ns.ConfortRow("lmTransportOther").parent == "lmTransport")
go(1437)
check("Les Paluns, Horde : pas les bateaux de l'Alliance", count("quai") == 0, count("quai"))
ns:SetConfort("lmTransportOther", true)
go(1437)
check("avec l'option : les deux bateaux de l'Alliance", count("quai") == 2, count("quai"))
local quai, e = find("quai")
check("… plus pâles", quai and quai._alpha == 0.45 and e.other == true, quai and quai._alpha)
quai._scripts.OnEnter(quai)
check("… infobulle : réservé à l'Alliance", TIP[2] == "Réservé à l'Alliance", TIP[2])
quai._scripts.OnLeave(quai)
go(1413)
local mine = find("quai")
check("les quais de ton camp restent comme avant", mine and mine._alpha == 1, mine and mine._alpha)
ns:SetConfort("lmTransportOther", false)
check("option coupée : partis tout de suite", (function() go(1437); return count("quai") == 0 end)())
ns:SetConfort("lmTransportOther", true); ns:SetConfort("lmTransport", false); go(1437)
check("bateaux coupés : ceux de l'autre camp aussi", count("quai") == 0)
ns:SetConfort("lmTransport", true); ns:SetConfort("lmTransportOther", false)

-- Épingle posée par le joueur : nos repères dessous pâlissent et lui laissent la souris -------------------------------
local PIN
C_Map.GetUserWaypoint = function() return PIN end
go(1413)
local wc = find("entree", function(d) return d[4] == 718 end)
check("sans épingle : l'entrée des Cavernes des lamentations normale", wc and wc._alpha == 1 and wc._click == true)
PIN = { uiMapID = 1413, position = { x = 0.465, y = 0.37 } } -- (à 0,5 % de l'entrée)
FireEvent("USER_WAYPOINT_UPDATED"); RunTimers()
wc = find("entree", function(d) return d[4] == 718 end)
check("épingle posée dessus : l'entrée pâlit", wc and wc._alpha == 0.25, wc and wc._alpha)
check("… et laisse la souris à l'épingle", wc and wc._click == false and wc._motion == false)
local other = find("entree", function(d) return d[4] == 491 end)
check("les autres repères ne changent pas", other and other._alpha == 1 and other._click == true)
PIN = { uiMapID = 1413, position = { x = 0.3, y = 0.3 } }
FireEvent("USER_WAYPOINT_UPDATED"); RunTimers()
wc = find("entree", function(d) return d[4] == 718 end)
check("épingle déplacée : l'entrée revient", wc and wc._alpha == 1 and wc._click == true)
PIN = { uiMapID = 1437, position = { x = 0.46, y = 0.365 } }
FireEvent("USER_WAYPOINT_UPDATED"); RunTimers()
wc = find("entree", function(d) return d[4] == 718 end)
check("épingle sur une autre carte : rien ne change ici", wc and wc._alpha == 1)
C_Map.GetUserWaypoint = function() error("API absente") end
go(1413)
check("le jeu ne répond pas : les repères restent normaux", find("entree")._alpha ~= nil)
C_Map.GetUserWaypoint = nil

print(fails == 0 and "CARTE : AUTRE CAMP ET ÉPINGLE OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
