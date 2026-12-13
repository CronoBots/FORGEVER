-- Services sur la carte du monde (Services.lua, ServicesData.lua) : maîtres de ta classe, d'armes et de tes métiers, banque,
-- hôtel des ventes, auberge, écurie, munitions, réparation ; maîtrises d'armes à apprendre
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


-- Données : positions justes, camps connus, maîtres d'armes tous présents
do
  local bad, n = nil, 0
  for kind, l in pairs(ns.SERVICES) do for _, row in ipairs(l) do
    local map, x, y, s, fr = row:match("^(%d+)|([%d.]+)|([%d.]+)|(%u+)|([^|]+)|")
    n = n + 1
    if not (map and tonumber(x) > 0 and tonumber(x) < 100 and tonumber(y) > 0 and tonumber(y) < 100 and (s == "A" or s == "H" or s == "AH") and fr ~= "") then bad = kind .. " " .. row end
  end end
  check("lieux complets (" .. n .. ")", not bad and n > 500, bad)
  local who = {}
  for _, row in ipairs(ns.SERVICES.armes) do for id in row:match("|([%d,]+)$"):gmatch("%d+") do who[id] = true end end
  for id, row in pairs(ns.WEAPON_SKILLS) do for m in row:match("^[^|]*|([^|]*)|"):gmatch("%d+") do if not who[m] then bad = id .. " > " .. m end end end
  check("chaque maître d'armes a son lieu", not bad, bad)
end

local KNOWN = {}
ns.TrainerKnown = function(id) return KNOWN[id] or false end
ns.MyProfessions = function() return { { name = "Couture", rank = 80, max = 150, skillLine = 197, icon = 1 }, { name = "Minage", rank = 10, max = 75, skillLine = 186, icon = 1 } } end
local spells = 4
ns.TrainerList = function() local t = {}; for i = 1, spells do t[i] = { id = i } end return t, {}, 12345, { { id = 1 } }, 500 end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
for _, k in ipairs({ "lmBank", "lmHunter", "lmTrainers", "lmProfs" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
local T = ns._Lieux
local function count(svc) local n = 0; for _, e in ipairs(T.shown()) do if e.kind == "service" and (not svc or e.d.svc == svc) then n = n + 1 end end return n end
local function find(svc, fn) for i, e in ipairs(T.shown()) do if e.kind == "service" and e.d.svc == svc and (not fn or fn(e.d)) then return T.pins[i], e end end end
local function go(map) MAP = map; WorldMapFrame:OnMapChanged() end
WorldMapFrame:Show(); go(1454); RunTimers()
check("Orgrimmar : une banque, un hôtel des ventes, une auberge", count("banque") == 1 and count("hv") == 1 and count("auberge") == 1, count("banque") .. count("hv") .. count("auberge"))
check("Orgrimmar : maîtres des chasseurs et dresseur de familiers, pas ceux des autres classes", count("classe") == 2 and find("classe", function(d) return d.extra == "HUNTER:pet" end), count("classe"))
check("Orgrimmar : maîtres d'armes, écurie et munitions", count("armes") == 1 and count("ecurie") == 1 and count("munitions") >= 3)
check("métiers : les tiens seulement, sans les maîtres dépassés", count("metier") >= 2 and not find("metier", function(d) return d.cap < 80 and d.prof == "Couture" end))
check("réparation : coupée au départ", count("repare") == 0)
local pin = find("armes")
check("icône : celle du jeu, sans son cadre", pin.tex._tex == "Interface\\Icons\\INV_Sword_04")
KNOWN[264] = true
pin:GetScript("OnEnter")(pin)
local tip = table.concat(TIP, " / ")
check("maître d'armes : ce qu'il peut m'apprendre, ce que je sais déjà", tip:find("connue", 1, true) and tip:find("10", 1, true), tip)
pin:GetScript("OnClick")(pin)
check("clic : repère posé", WAYPOINT and WAYPOINT[1] == 1454 and math.abs(WAYPOINT[2] - 0.816) < 0.01)
local cl = find("classe", function(d) return d.extra == "HUNTER" end)
cl:GetScript("OnEnter")(cl); tip = table.concat(TIP, " / ")
check("maître de classe : 4 sorts à apprendre et leur prix", tip:find("4 sorts à apprendre", 1, true), tip)
spells = 0; cl:GetScript("OnEnter")(cl); tip = table.concat(TIP, " / ")
check("plus rien à apprendre : il le dit", tip:find("Rien de nouveau pour toi", 1, true), tip)
go(1453)
check("Hurlevent : rien pour la Horde", count() == 0, count())
go(1414)
check("continent : aucun service", count() == 0)
go(1454)
ns:SetConfort("lmBank", false); RunTimers()
check("option coupée : banque, hôtel des ventes et auberge partent", count("banque") + count("hv") + count("auberge") == 0 and count("classe") == 2)
ns:SetConfort("lmRepair", true); RunTimers()
check("réparation affichée sur demande", count("repare") >= 5)
ns:SetConfort("lmBank", true); ns:SetConfort("lmRepair", false)

-- Maîtrises d'armes
HERE = 1456
local w = ns:WeaponsToLearn()
local has = {}; for _, x in ipairs(w) do has[x.id] = x end
check("chasseur : arc connu, pas proposé ; masses jamais", not has[264] and not has[198] and has[266] and has[200], #w)
check("armes d'hast : niveau 20, 1 po", has[200].level == 20 and has[200].cost == 10000)
check("le maître de la ville où je suis d'abord", has[266].masters[1].map == 1456, has[266].masters[1].map)
check("seulement les maîtres de mon camp", (function() for _, x in ipairs(w) do for _, m in ipairs(x.masters) do if not m.side:find("H") then return false end end end return true end)())
ns:ShowHub("trainer")
local shown = 0
for _, d in ipairs(WFOHubFrame.list) do if tostring(d.key):find("^arme:") then shown = shown + 1 end end
check("page des sorts : les maîtrises d'armes à la suite", shown == #w, shown .. "/" .. #w)
PLAYER.class = "MAGE"; go(1454)
check("mage : ni écurie ni munitions, mais son maître des portails", count("ecurie") + count("munitions") == 0 and find("classe", function(d) return d.extra == "MAGE:portal" end) ~= nil)
print(fails == 0 and "OK     services" or ("ÉCHEC  " .. fails))
