-- Confort, carte et voyages (ConfortLieux.lua, LieuxData.lua) : repères de la carte du monde, maîtres de vol appris,
-- temps de vol, quais, livres, bouton sur la carte. Chaque option fait ce qu'elle dit, coupée elle ne fait rien, rien
-- n'est demandé à la carte du jeu en combat, et ses données ne sont jamais modifiées.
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
HideUIPanel = function(f) assert(not COMBAT, "HideUIPanel en combat"); f:Hide() end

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

-- Données : chaque lieu pointe vers quelque chose que l'addon connaît
do
  local bad
  for _, d in ipairs(D.entrees) do for i = 4, #d do if not ns.INSTANCE_INFO[d[i]] then bad = d[i] end end end
  check("entrées : instances connues", not bad, bad)
  for _, d in ipairs(D.quais) do for i = 6, #d do
    if not D.places[d[i][1]] then bad = d[i][1] end
    for k = 2, #d[i], 2 do if not (D.trajets[d[i][k]] and D.trajets[d[i][k]][2 + d[i][k + 1]]) then bad = d[i][k] end end
  end end
  check("quais : destinations et horaires présents", not bad, bad)
  local ids = {}
  for _, v in ipairs(D.vols) do if ids[v[1]] then bad = v[1] end ids[v[1]] = true end
  for a, l in pairs(D.chemins) do for b in pairs(l) do if not (ids[a] and ids[b]) then bad = a .. ">" .. b end end end
  check("vols : un maître par point de vol, trajets entre maîtres connus", not bad, bad)
  for _, l in ipairs({ D.entrees, D.passages }) do for _, d in ipairs(l) do if d[2] <= 0 or d[2] >= 100 or d[3] <= 0 or d[3] >= 100 then bad = d[1] end end end
  check("positions entre 0 et 100", not bad, bad)
  check("livres : 38, chacun avec ses deux titres", #D.livres == 38 and (function() for _, b in ipairs(D.livres) do if b[6] == "" or b[7] == "" then return false end end return true end)())
end

FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local T = ns._Lieux
local function count(kind) local n = 0; for _, e in ipairs(T.shown()) do if not kind or e.kind == kind then n = n + 1 end end return n end
local function find(kind, fn) for i, e in ipairs(T.shown()) do if e.kind == kind and (not fn or fn(e.d)) then return T.pins[i], e end end end
local function go(map) MAP = map; WorldMapFrame:OnMapChanged() end

-- Repères
check("valeurs de départ", ns:Confort("mapLandmarks") and ns:Confort("lmTransport") and not ns:Confort("lmSkyborne") and not ns:Confort("bookAlertNoFly"))
check("carte fermée : rien n'est dessiné", count() == 0 and #T.pins == 0)
local before = {}
for k in pairs(WorldMapFrame) do before[k] = true end
WorldMapFrame:Show(); RunTimers()
check("Tarides : 3 donjons", count("entree") == 3, count("entree"))
check("Tarides : 3 maîtres de vol de la Horde", count("vol") == 3, count("vol"))
check("Tarides : le bateau de Cabestan", count("quai") == 1, count("quai"))
check("Tarides : passages et livres", count("passage") >= 4 and count("livre") == 3, count("passage") .. " / " .. count("livre"))
check("pas de lignes telluriques sans l'option", count("ligne") == 0)
local same = true
for k in pairs(WorldMapFrame) do if not before[k] then same = k end end
check("aucune donnée ajoutée à la carte du jeu", same == true, same)
local vol, entree = find("vol"), find("entree", function(d) return d[4] == 718 end)
check("un maître de vol laisse passer les clics, un donjon se clique", vol._click == false and entree._click == true)
check("clic droit rendu à la carte", entree._pass == "RightButton")
check("sous la flèche du joueur et les quêtes de la carte", entree._level and entree._level < 2100, entree._level)
check("placé au bon endroit", math.abs(entree._point[4] - 460) < 1 and math.abs(entree._point[5] + 0.365 * 667) < 1, entree._point[4])
local _, book = find("livre", function(b) return b[1] == 78143 end)
check("le livre des Cavernes est décalé, pas caché sous l'entrée", book.px > 470, book.px)
WorldMapFrame.dataProviders = { [{ pin = { RefreshOverlays = function() end, GetFrameLevel = function() return 3002 end } }] = true }
go(1413); check("terres explorées remontées par le jeu : les repères restent au-dessus", find("vol")._level == 3017, find("vol")._level)
entree = find("entree", function(d) return d[4] == 718 end)
ZOOM = 2; WorldMapFrame:OnCanvasScaleChanged()
check("zoom : le repère suit", math.abs(entree._point[4] - 920) < 1, entree._point[4])
ZOOM = 1; WorldMapFrame:OnCanvasScaleChanged()

entree._scripts.OnEnter(entree)
check("infobulle du donjon : nom, niveaux, clic", TIP[1] and TIP[1]:find("17 – 24", 1, true) and TIP[2]:find("Clic"), TIP[1])
entree._scripts.OnClick(entree)
check("clic : page du donjon ouverte, carte laissée au joueur (jamais fermée par l'addon)", WFOHubFrame.page == "instances" and WFOHubFrame.instSel == 718 and WFOHubFrame.instTab == "boss" and WorldMapFrame:IsShown())
WorldMapFrame:Show()
go(1428)
local roche = find("entree")
local menu
local realMenu = ns._OpenChoiceMenu
ns._OpenChoiceMenu = function(_, l, fn) menu = { l = l, fn = fn } end
roche._scripts.OnClick(roche)
check("mont Rochenoire : le choix entre les cinq instances", menu and #menu.l == 5, menu and #menu.l)
menu.fn(1584)
check("choix : la page de Profondeurs de Rochenoire", WFOHubFrame.instSel == 1584)
WorldMapFrame:Show(); go(1413)
local quai = find("quai")
quai._scripts.OnClick(quai)
check("bateau : clic vers la carte d'arrivée, demandée au jeu", ASKED == 1434, ASKED)
quai._scripts.OnEnter(quai)
check("bateau : destination et horaire", TIP[1] == "Bateau" and TIP[2]:find("^Baie%-du%-Butin | %a+ dans ~?.*%d+:%d%d"), TIP[2])
quai._scripts.OnLeave(quai)
COMBAT = true; ASKED = nil
local pass = find("passage")
pass._scripts.OnClick(pass)
check("en combat : la carte n'est pas changée, un mot l'explique", ASKED == nil and SCREEN[#SCREEN]:find("En combat"))
go(1446) -- (plus de repères que de points déjà créés ? la règle du clic droit attend la fin du combat)
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED")
pass = nil; go(1413)
pass = find("passage"); pass._scripts.OnClick(pass)
check("passage : clic vers la zone voisine", ASKED ~= nil)
DONE[79097] = true; BAG[209847] = 1; go(1413)
check("livre rapporté ou dans les sacs : plus sur la carte", count("livre") == 1, count("livre"))
ns:SetConfort("lmSkyborne", true); go(2482)
check("Célestins : convergences de la Horde avec l'option", count("ligne") == (function() local n = 0; for _, d in ipairs(D.celestins.H) do if d[1] == 2482 then n = n + 1 end end return n end)(), count("ligne"))
ns:SetConfort("lmSkyborne", false)
for _, k in ipairs({ { "lmDungeons", "entree" }, { "lmFlight", "vol" }, { "lmTransport", "quai" }, { "mapBooks", "livre" }, { "lmTransitions", "passage" } }) do
  go(1413); local had = count(k[2])
  ns:SetConfort(k[1], false); local off = count(k[2]); ns:SetConfort(k[1], true)
  check("option " .. k[1] .. " : coupée, ses repères partent tout de suite", had > 0 and off == 0 and count(k[2]) == had, had .. " / " .. off)
end
ns:SetConfort("mapLandmarks", false)
check("tout coupé : carte vide", count() == 0 and not T.pins[1]:IsShown())
ns:SetConfort("mapLandmarks", true)
go(2159); check("carte inconnue : rien, sans erreur", count() == 0)
PLAYER.faction = "Alliance"; go(1413)
check("Alliance : un seul maître de vol aux Tarides", count("vol") == 1, count("vol"))
go(1453); check("Hurlevent : le tram et le bateau du port", count("quai") == 2, count("quai"))
go(1434); check("Strangleronce : pas les zeppelins de la Horde", count("quai") == 1, count("quai"))
PLAYER.faction = "Horde"
go(1450); check("Reflet-de-Lune : le maître des druides pas pour un chasseur", count("vol") == 1, count("vol"))
PLAYER.class = "DRUID"; go(1450); check("… mais pour un druide", count("vol") == 2, count("vol")); PLAYER.class = "HUNTER"

-- Maîtres appris
go(1413)
check("carte des vols jamais vue : aucun maître en rouge", (function() for _, v in ipairs(D.vols) do if T.learned(v) == false then return false end end return true end)())
FireEvent("TAXIMAP_OPENED"); go(1413)
local function red(node) local p = find("vol", function(v) return v[1] == node end); return p.tex._color[2] < 0.5 end
check("carte des vols lue : Camp Taurajo en rouge, La Croisée et Cabestan non", red(77) and not red(25) and not red(80))
go(1414)
check("continent : les maîtres de vol seulement, sans ceux de l'autre continent", count("vol") > 10 and count("vol") == count() and not find("vol", function(v) return v[2] == 1417 end), count())
ns:SetConfort("lmFlightCont", false); check("option du continent coupée", count() == 0); ns:SetConfort("lmFlightCont", true)
for _, v in ipairs(D.vols) do if v[2] == 1434 and T.learned(v) ~= nil then check("autre continent : on ne sait pas", false) end end

-- Rappel
local function chat(p) local n = 0; for _, m in ipairs(SCREEN) do if m:find(p, 1, true) then n = n + 1 end end return n end
FireEvent("ZONE_CHANGED_NEW_AREA"); RunTimers()
check("rappel : le maître de vol manquant de la zone", chat("pas encore appris dans cette zone") == 1 and chat("Camp Taurajo (45, 59)") == 1, SCREEN[#SCREEN])
FireEvent("ZONE_CHANGED_NEW_AREA"); RunTimers()
check("rappel : une seule fois par zone", chat("pas encore appris dans cette zone") == 1)
HERE = 1442; ns:SetConfort("flightRemind", false); FireEvent("ZONE_CHANGED_NEW_AREA"); RunTimers()
check("rappel coupé : rien", chat("pas encore appris dans cette zone") == 1)
ns:SetConfort("flightRemind", true); TAXI = true; FireEvent("ZONE_CHANGED_NEW_AREA"); RunTimers(); TAXI = false
check("rappel : pas en vol", chat("pas encore appris dans cette zone") == 1)
HERE = 1413; PX, PY = 0.445, 0.59
FireEvent("UI_INFO_MESSAGE", 1, "autre chose"); check("message du jeu quelconque : ignoré", not ns.ConfortChar().vols.known[77])
FireEvent("UI_INFO_MESSAGE", 1, ERR_NEWTAXIPATH); go(1413)
check("nouvelle destination apprise : plus en rouge", ns.ConfortChar().vols.known[77] and not red(77))

-- Horaires
do
  local dest = { "BB", "RA_BB", 1 }
  local run = D.trajets.RA_BB
  local ok, seen, prev = true, { true, true }, nil
  seen = {}
  for s = 0, 800 do
    local docked, secs = T.nextRun(dest, SERVER + s)
    if secs < -0.001 or secs > run[1] then ok = false end
    seen[docked and "quai" or "mer"] = true
    if prev and prev.docked == docked and math.abs(prev.secs - secs - 1) > 0.01 then ok = false end
    prev = { docked = docked, secs = secs }
  end
  check("horaire : une seconde passe, une seconde de moins ; à quai puis en mer", ok and seen.quai and seen.mer)
  local tram = { "IF", "TRAM_N", 1, "TRAM_S", 2 }
  local best = math.huge
  for _, r in ipairs({ { "IF", "TRAM_N", 1 }, { "IF", "TRAM_S", 2 } }) do local d, s = T.nextRun(r, SERVER); if d then s = s else s = s + 12.1 end; best = math.min(best, s) end
  local d, s = T.nextRun(tram, SERVER)
  check("tram : la rame qui part la première", math.abs((d and s or s + 12.1) - best) < 2, s)
end

-- Temps de vol
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
TaxiNodeOnButtonEnter({ GetID = function() return 2 end })
local orgri = D.chemins[25][23] / 30
check("carte des vols : durée exacte, sans « environ »", TIP[1] == "Temps de vol : 2:22", TIP[1])
local two = T.flightTo(5)
check("vol avec escale : les deux trajets s'ajoutent", math.abs(two.secs - ((D.chemins[25][23] + D.chemins[23][53]) / 30)) < 0.01 and two.exact, two.secs)
check("maître de vol d'ici : pas de durée", T.flightTo(1) == nil)
local function fly(slot, secs, after)
  FireEvent("TAXIMAP_OPENED"); TakeTaxiNode(slot)
  TAXI = true; FireEvent("PLAYER_CONTROL_LOST"); local t0 = NOW
  -- (minuteries une par une jusqu'à l'atterrissage)
  while NOW - t0 < secs do
    local best = 1
    for i = 2, #TIMERS do if TIMERS[i].t < TIMERS[best].t or (TIMERS[i].t == TIMERS[best].t and TIMERS[i].s < TIMERS[best].s) then best = i end end
    local tm = table.remove(TIMERS, best); if tm.t > NOW then NOW = tm.t end; tm.fn()
    if after and NOW - t0 > 10 then after(); after = nil end
  end
end
-- Le bouton rouge du jeu, près des barres
MainMenuBarVehicleLeaveButton = CreateFrame("Button"); MainMenuBarVehicleLeaveButton.isInEditMode = false
local red = MainMenuBarVehicleLeaveButton
red.IsProtected = function() return false end
red.Hide = function() error("bouton du jeu caché : sa mise en page partirait de l'addon") end; red.SetShown = red.Hide
local w
fly(2, 100, function() w = T.windows().vol; check("pendant le vol : fenêtre avec la destination et le temps restant", w and w:IsShown() and w.title._text == "Orgrimmar" and w.right._text:find("^2:1"), w and w.right._text) end)
TAXI = false; FireEvent("PLAYER_CONTROL_GAINED")
check("arrivée : fenêtre fermée, durée gardée", not w:IsShown() and ns.db.confortVols.t["25>23"] and math.abs(ns.db.confortVols.t["25>23"] - 100) <= 1, ns.db.confortVols.t["25>23"])
check("trajet connu : il ne corrige pas les estimations", ns.db.confortVols.k == 1, ns.db.confortVols.k)
FireEvent("TAXIMAP_OPENED"); TaxiNodeOnButtonEnter({ GetID = function() return 2 end })
check("durée mesurée : plus « environ »", TIP[1]:find("^Temps de vol : 1:4"), TIP[1])
fly(3, 45, function()
  check("vol direct : dit dans la fenêtre, pas de bouton qui ne servirait à rien", w.next:IsShown() and w.next._text == "Vol direct, sans arrêt" and not w.stop:IsShown() and not w.nextIn:IsShown())
  check("en vol : le bouton rouge du jeu invisible et sans clic", red._alpha == 0 and red._mouse == false)
  TaxiRequestEarlyLanding()
  check("arrêt demandé par une touche : noté", w.sub._text:find("^Arrêt demandé, arrivée vers %d+:%d%d$") and not w.next:IsShown() and T.trip().cut == true, w.sub._text)
end); TAXI = false; FireEvent("PLAYER_CONTROL_GAINED")
check("après le vol : le bouton du jeu est rendu", red._alpha == 1 and red._mouse == true)
check("arrêt demandé en route : pas gardé", ns.db.confortVols.t["25>80"] == nil)
fly(3, 12); TAXI = false; FireEvent("PLAYER_CONTROL_GAINED")
check("durée invraisemblable : pas gardée", ns.db.confortVols.t["25>80"] == nil, ns.db.confortVols.t["25>80"])
-- Trajet avec une étape : la ville et sa zone, puis l'étape quand l'arrêt est demandé
do -- tronçon absent de nos données : une estimation, que tes vols corrigent
  local len = D.chemins[25][23]; D.chemins[25][23] = nil
  ns.db.confortVols.t["25>23"] = nil; FireEvent("TAXIMAP_OPENED")
  local e = T.flightTo(2)
  check("tronçon inconnu : estimation annoncée comme telle", e and e.secs and not e.exact, e and e.secs)
  fly(2, e.base * 0.8, function() check("… aussi dans la fenêtre", w.right._text:find("^~ ") ~= nil, w.right._text) end)
  TAXI = false; FireEvent("PLAYER_CONTROL_GAINED")
  check("… corrigée par ton vol", ns.db.confortVols.k < 1 and ns.db.confortVols.k > 0.9, ns.db.confortVols.k)
  FireEvent("TAXIMAP_OPENED"); check("… et ton vol sert la fois d'après", T.flightTo(2).exact and math.abs(T.flightTo(2).secs - e.base * 0.8) <= 1)
  -- Estimation très en dessous du vrai vol (Orgrimmar → Gadgetzan, 18/12/2026) : ton vol est gardé quand même
  ns.db.confortVols.t["25>23"] = nil; local k0 = ns.db.confortVols.k; FireEvent("TAXIMAP_OPENED")
  fly(2, e.base * 2.2); TAXI = false; FireEvent("PLAYER_CONTROL_GAINED")
  FireEvent("TAXIMAP_OPENED")
  check("estimation bien trop courte : ton vol gardé, la fois d'après juste", T.flightTo(2).exact and math.abs(T.flightTo(2).secs - e.base * 2.2) <= 1, T.flightTo(2).secs)
  check("… sans fausser les autres estimations", ns.db.confortVols.k == k0, ns.db.confortVols.k)
  D.chemins[25][23] = len; ns.db.confortVols.t["25>23"] = len / 30 + 0.6; FireEvent("TAXIMAP_OPENED")
  check("mesure proche du calcul : le calcul", T.flightTo(2).secs == len / 30)
  ns.db.confortVols = { k = 0.99, t = {} }; FireEvent("TAXIMAP_OPENED"); T.flightTo(3)
  check("correction d'avant (3 secondes de trop) : oubliée", ns.db.confortVols.k == 1)
end
local name5, leg = T.flightTo(5).name, D.chemins[25][23] / 30
fly(5, 30, function()
  T.trip().name = "Thunder Bluff, Mulgore"; T.trip().stops[1].name = "Camp Taurajo, Les Tarides"
  T.step()
  check("ville et zone, arrivée dessous, barre d'avancement, largeur qui suit le nom", (w.fit or 0) >= 230 and w.title._text == "Thunder Bluff, Mulgore" and w.sub._text:find("^Arrivée vers %d+:%d%d$") and w.bar:IsShown() and w.bar._value > 0 and w.bar._value < 0.2)
  local total = w.right._text
  local k = T.trip().secs / T.trip().base
  local function reste() local s = math.floor(leg * k - (NOW - T.trip().t0) + 0.5); return string.format("%d:%02d", math.floor(s / 60), s % 60) end
  check("prochain arrêt possible : la ville, dans combien de temps, et le bouton", clean(w.next._text) == "Prochain arrêt : Camp Taurajo" and w.nextIn._text == reste() and w.nextIn:IsShown() and w.stop:IsShown(), clean(w.next._text) .. " " .. tostring(w.nextIn._text))
  check("un trait sur la barre pour l'arrêt, pas pour l'arrivée", #w.ticks == 1 and w.ticks[1]:IsShown())
  TIP = {}; w._scripts.OnEnter(w)
  local tip = table.concat(TIP, "|")
  check("infobulle : tous les arrêts du trajet", tip:find("Arrêts du trajet", 1, true) and tip:find("Camp Taurajo, Les Tarides", 1, true) ~= nil, tip)
  TIP = {}; w.stop._scripts.OnEnter(w.stop)
  check("infobulle du bouton : où il te pose", table.concat(TIP, "|") == "Demander l'arrêt|Tu te poses ici : Camp Taurajo, Les Tarides", table.concat(TIP, "|"))
  w.stop._scripts.OnLeave(w.stop)
  -- L'arrêt est passé : plus rien avant l'arrivée
  local t0 = T.trip().t0
  T.trip().t0 = NOW - leg * k - 5; T.step()
  check("arrêt passé : plus de bouton, et c'est dit", w.next._text == "Plus d'arrêt avant l'arrivée" and not w.stop:IsShown() and not w.nextIn:IsShown())
  T.trip().t0 = t0; T.step()
  w.stop._scripts.OnClick(w.stop)
  check("arrêt demandé : l'étape et son temps à elle, la ligne du dessous s'en va", w.title._text == "Camp Taurajo, Les Tarides" and w.sub._text:find("^Arrêt demandé, arrivée vers %d+:%d%d$") and w.right._text ~= total
    and not w.next:IsShown() and not w.stop:IsShown() and not w.ticks[1]:IsShown()
    and w.right._text == string.format("%d:%02d", math.floor(math.floor(leg * k - (NOW - T.trip().t0) + 0.5) / 60), math.floor(leg * k - (NOW - T.trip().t0) + 0.5) % 60), w.right._text)
end)
-- /reload en plein vol : le compte reprend
local saved = ns.ConfortChar().vol
check("vol en cours noté avec le personnage", saved and saved.at and saved.secs)
TAXI = false; FireEvent("PLAYER_CONTROL_GAINED")
check("… et oublié à l'arrivée", ns.ConfortChar().vol == nil)
-- Champ de bataille pris en plein vol : au retour, le jeu te remet en vol et le compte reprend (18/12/2026)
fly(2, 30)
local goneBefore = NOW - T.trip().t0
TAXI, INSTANCE = false, true; FireEvent("PLAYER_ENTERING_WORLD"); T.step()
check("en champ de bataille : fenêtre du vol fermée, vol mis de côté", not w:IsShown() and T.trip() == nil and ns.ConfortChar().vol and ns.ConfortChar().vol.gone)
NOW = NOW + 900
TAXI, INSTANCE = true, false; local n0 = NOW; FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
check("retour du champ de bataille : destination, temps restant et arrêt retrouvés", w:IsShown() and w.title._text == "Orgrimmar" and T.trip() and math.abs(T.trip().t0 - (n0 + 1 - goneBefore)) < 2 and w.next:IsShown(), w.right._text)
TAXI = false; FireEvent("PLAYER_CONTROL_GAINED")
check("… et le vol repris ne compte pas comme une mesure fausse", ns.ConfortChar().vol == nil)
ns:SetConfort("flightTimes", false)
TAXI = true; ns.ConfortChar().vol = { key = "25>23", name = "Orgrimmar, Durotar", secs = 120, exact = true, at = time() - 40, t0 = 1 }
ns:SetConfort("flightTimes", true)
check("étapes inconnues, durée connue : l'arrêt reste possible", w.next:IsShown() and w.next._text == "Arrêt possible en route" and w.stop:IsShown() and not w.nextIn:IsShown())
check("rechargé en plein vol : destination et temps retrouvés", w:IsShown() and w.title._text == "Orgrimmar, Durotar" and w.right._text:find("^1:[12]") ~= nil and red._alpha == 0, w.right._text)
ns:SetConfort("flightTimes", false)
check("option coupée en vol : fenêtre fermée, bouton du jeu rendu", not w:IsShown() and red._alpha == 1 and red._mouse == true)
ns:SetConfort("flightTimes", true)
check("vol sans destination connue : pas de temps inventé, l'arrêt reste possible", w:IsShown() and w.title._text == "En vol" and w.right._text == "" and not w.bar:IsShown() and w.stop:IsShown() and w.sub._text == "Arrêt possible en route" and not w.next:IsShown())
TaxiRequestEarlyLanding()
check("… arrêt demandé : au prochain maître de vol", w.title._text == "Prochain maître de vol")
TAXI = false; FireEvent("PLAYER_CONTROL_GAINED")
check("perte de contrôle sans vol (peur…) : rien", (function() FireEvent("PLAYER_CONTROL_LOST"); RunTimers(); return not w:IsShown() and T.trip() == nil end)())
-- Bouton du jeu protégé en combat : on attend, puis on le rend
red.IsProtected = function() return true end; COMBAT = true; TAXI = true; ns.ConfortChar().vol = nil
FireEvent("PLAYER_CONTROL_LOST"); RunTimers()
check("en combat, un bouton protégé n'est pas touché", T.trip() ~= nil and w:IsShown() and red._alpha == 1)
COMBAT = false; T.step(); check("… puis il l'est, hors combat", red._alpha == 0)
TAXI = false; FireEvent("PLAYER_CONTROL_GAINED")
TIP = {}; ns:SetConfort("flightTimes", false); FireEvent("TAXIMAP_OPENED"); TaxiNodeOnButtonEnter({ GetID = function() return 2 end }); TakeTaxiNode(2)
check("option coupée : ni durée, ni vol suivi", #TIP == 0 and T.trip() == nil)
ns:SetConfort("flightTimes", true)

-- Quai (place gardée un peu à gauche du milieu, comme dans la sauvegarde du 11/12/2026)
ns.db.confortPos = ns.db.confortPos or {}
ns.db.confortPos.quai = { "TOP", "TOP", -29.98, -38.08 }
HERE, PX, PY = 1413, 0.5, 0.5
FireEvent("ZONE_CHANGED_NEW_AREA"); RunTimers()
check("loin du quai : pas de fenêtre", not (T.windows().quai and T.windows().quai:IsShown()) and T.windows().tick ~= nil)
PX, PY = 0.637, 0.382; T.nearStep()
local q = T.windows().quai
check("au quai : le bateau et son horaire", q and q:IsShown() and q.rows[1].name._text == "Vers Baie-du-Butin" and q.rows[1].time._text:find("^%d:%d%d$"), q and q.rows[1].name._text)
check("… « Départ dans » ou « Arrivée dans », et la durée du trajet", (q.rows[1].state._text == "Départ dans" or q.rows[1].state._text == "Arrivée dans") and q.rows[1].sub._text:find("trajet 1:47$") ~= nil, q.rows[1].state._text .. " / " .. q.rows[1].sub._text)
check("place gardée à 30 points du milieu : remise au milieu", ns.db.confortPos.quai[3] == 0 and ns.db.confortPos.quai[4] == -38.08)
-- Lâchée près du milieu : centrée tout juste ; loin du milieu : là où tu la lâches
rawset(UIParent, "GetCenter", function() return 960, 540 end); rawset(UIParent, "GetTop", function() return 1080 end)
rawset(q, "GetCenter", function() return 985, 1000 end); rawset(q, "GetTop", function() return 1030 end)
rawset(q, "GetPoint", function() return "TOPLEFT", UIParent, "TOPLEFT", 853, -50 end)
q._scripts.OnDragStop(q)
local pos = ns.db.confortPos.quai
check("lâchée à 25 points du milieu : centrée", pos[1] == "TOP" and pos[2] == "TOP" and pos[3] == 0 and pos[4] == -50, table.concat({ tostring(pos[1]), tostring(pos[3]), tostring(pos[4]) }, " "))
rawset(q, "GetCenter", function() return 1300, 1000 end)
rawset(q, "GetPoint", function() return "TOPLEFT", UIParent, "TOPLEFT", 1170, -50 end)
q._scripts.OnDragStop(q)
pos = ns.db.confortPos.quai
check("lâchée loin du milieu : gardée là", pos[1] == "TOPLEFT" and pos[3] == 1170)
rawset(UIParent, "GetCenter", nil); rawset(UIParent, "GetTop", nil)
q.close._scripts.OnClick(q.close); T.nearStep()
check("fermée à la main : elle ne revient pas tant que tu es là", not q:IsShown())
PX = 0.5; T.nearStep(); PX = 0.637; T.nearStep()
check("reparti puis revenu : elle revient", q:IsShown())
TAXI = true; T.nearStep(); check("en vol au-dessus du quai : rien", not q:IsShown()); TAXI = false
T.nearStep(); ns:SetConfort("dockTimer", false); check("option coupée : fermée", not q:IsShown()); ns:SetConfort("dockTimer", true)

-- Horaire recalé en voyant partir le bateau où tu es monté (19/12/2026 : « le temps restant des transports bug sur une
-- dizaine de secondes ») : la boucle connue est un peu courte, l'écart s'est accumulé depuis la remise à zéro de l'horloge
do
  local WRAP = 4294967.296
  local function since(at) return at - math.floor((at - 1) / WRAP) * WRAP end
  local run, dest = D.trajets.RA_BB, { "BB", "RA_BB", 1 }
  local stop, P = run[3], run[1]
  local base = SERVER + 100000
  local n = math.ceil((since(base) - stop[2]) / P) + 2
  local real = base + (n * P + stop[2] - since(base)) + 8 -- (le bateau part 8 secondes après l'heure prévue)
  local docked, secs = T.nextRun(dest, real - 3)
  check("avant : l'heure prévue est en avance (« parti » alors qu'il est encore là)", not docked, secs)
  ns.db.transportFix = nil; T.resetClock()
  local t0 = NOW
  local function at(s) SERVER = math.floor(s); NOW = t0 + (s - (real - 6)); T.nearStep() end
  PX, PY = 0.637, 0.382
  for s = real - 6, real, 1 do at(s) end
  for k = 1, 8 do PX = 0.637 + k * 0.002; at(real + k) end
  local f = ns.db.transportFix and ns.db.transportFix.RA_BB
  check("départ vu depuis le bateau : la boucle est corrigée", f and math.abs(f * n - 8) < 1.5, f and f * n)
  local P2 = P + f
  local real2 = real + P2 -- (le tour suivant)
  docked, secs = T.nextRun(dest, real2 - 3)
  check("ensuite : départ dans 3 secondes, à une seconde près, sans « environ »", docked and math.abs(secs - 3) < 1.5, secs)
  ns.db.transportFix = nil; T.resetClock()
  PX = 0.637
  for s = real - 6, real, 1 do at(s) end
  IsPlayerMoving = function() return true end
  for k = 1, 8 do PX = 0.637 + k * 0.002; at(real + k) end
  IsPlayerMoving = function() return false end
  check("toi qui marches : rien d'appris", not (ns.db.transportFix and ns.db.transportFix.RA_BB))
  for k = 1, 3 do PX = 0.637 + k * 0.0005; at(real + 20 + k) end
  check("poussé de quelques mètres : rien d'appris", not (ns.db.transportFix and ns.db.transportFix.RA_BB))
  ns.db.transportFix = nil; T.resetClock(); PX, PY = 0.637, 0.382; T.nearStep()
end
INSTANCE = true; T.nearSetup(); check("en donjon : plus aucune vérification", T.windows().tick == nil); INSTANCE = false
HERE = 1438; T.nearSetup(); check("zone sans quai ni livre : aucune vérification", T.windows().tick == nil)

-- Livre tout près
HERE, PX, PY = 1413, 0.46, 0.375; T.nearSetup(); T.nearStep()
local b = T.windows().livre
check("livre tout près : signalé", b and b:IsShown() and b.name._text == "Secrets des Rêveurs", b and b.name._text)
b.map._scripts.OnClick(b.map)
check("« Voir sur la carte » : repère du jeu et carte", WAYPOINT and WAYPOINT[1] == 1413 and math.abs(WAYPOINT[2] - 0.46) < 0.001 and ASKED == 1413)
BAG[209846] = 1; T.nearStep(); check("ramassé : la fenêtre se ferme", not b:IsShown()); BAG[209846] = nil
T.nearStep(); check("signalé une fois par passage", not b:IsShown())
PX = 0.6; T.nearStep(); PX = 0.46; T.nearStep(); check("reparti puis revenu : signalé de nouveau", b:IsShown())
b.close._scripts.OnClick(b.close)
ns:SetConfort("bookAlertNoFly", true); PX = 0.6; T.nearStep(); PX = 0.46; FLYING = true; T.nearStep()
check("« pas en vol » : rien en survolant", not b:IsShown())
FLYING = false; T.nearStep(); check("… mais une fois posé, oui", b:IsShown())
b.later._scripts.OnClick(b.later); PX = 0.6; T.nearStep(); PX = 0.46; T.nearStep()
check("« pas d'alerte pendant 30 minutes » : silence", not b:IsShown())
ns.ConfortChar().livrePause = nil
OneForAllDB = {}; local OFA = true
C_AddOns = C_AddOns or {}; C_AddOns.IsAddOnLoaded = function(n) return n == "OneForAll" and OFA end
T.nearSetup(); PX = 0.6; T.nearStep(); PX = 0.46; T.nearStep()
check("OneForAll installé : FORGEVER prévient quand même", b:IsShown())
OneForAllDB = nil; OFA = false; ns:ConfortRefresh()
ns:SetConfort("bookAlert", false); T.nearStep(); check("alerte coupée : rien", not b:IsShown()); ns:SetConfort("bookAlert", true)

-- Bouton sur la carte
WorldMapFrame:Show(); RunTimers()
local btn = T.windows().bouton
check("bouton sur la carte", btn and btn:IsShown())
-- Le panneau (27/12/2026, à la place de la liste de 38 lignes) : deux colonnes, un titre par groupe, une case par option
btn._scripts.OnClick(btn)
local MP = ns.MapPanel
local panel = MP._frame()
check("clic sur le bouton : le panneau s'ouvre", MP.shown() and panel ~= nil)
local cols = MP.model()
local keys, titles, n = {}, {}, 0
for c, col in ipairs(cols) do
  for _, g in ipairs(col) do
    titles[#titles + 1] = c .. ":" .. g.title
    for _, r in ipairs(g.rows) do keys[r.key] = r; n = n + 1 end
  end
end
print("   groupes : " .. table.concat(titles, " · ") .. " ; " .. n .. " options")
check("panneau : les repères, pas les temps de vol ni le bouton lui-même", keys.mapLandmarks and keys.lmDungeons and keys.mapBooks and not keys.flightTimes and not keys.mapButton)
check("deux colonnes : les repères seuls en tête de la seconde", #cols == 2 and cols[2][1].title == "Repères" and cols[1][1].title ~= "Repères")
check("chaque groupe a son titre, sans doublon (« Voyages » réuni)", (function() local seen = {} for _, t in ipairs(titles) do local k = t:gsub("^%d:", ""); if seen[k] then return false end seen[k] = true end return true end)())
check("retrait : une option dépendante sous la sienne", keys.mapLandmarks.depth == 0 and keys.lmDungeons.depth == 1 and keys.lmTransportOther.depth == 2)
local function rowOf(key) for _, b in ipairs(panel.rows) do if b._shown and b.x and b.x.key == key then return b end end end
local function headOf(title) for _, h in ipairs(panel.heads) do if h._shown and h.title._text == title then return h end end end
check("une ligne par option, une case cochée quand elle est allumée", rowOf("lmDungeons") and rowOf("lmDungeons").check._shown == (ns:Confort("lmDungeons") and true or false))
local was = ns:Confort("lmDungeons")
rowOf("lmDungeons")._scripts.OnClick(rowOf("lmDungeons"))
check("clic : option changée, panneau toujours ouvert, case à jour", ns:Confort("lmDungeons") == not was and MP.shown() and rowOf("lmDungeons").check._shown == not was)
rowOf("lmDungeons")._scripts.OnClick(rowOf("lmDungeons"))
check("second clic : revenue", ns:Confort("lmDungeons") == was)
local head = headOf("Repères")
check("titre du groupe : le compte des options allumées", head and tostring(head.count._text):find("^%d+ / %d+$") ~= nil, head and head.count._text)
-- Repères coupés : leurs options restent à leur place, pâles, et ne se cochent plus
local before = n
ns:SetConfort("mapLandmarks", false); MP.redraw()
local now = 0
for _, col in ipairs((MP.model())) do for _, g in ipairs(col) do now = now + #g.rows end end
check("repères coupés : aucune ligne ne quitte le panneau", now == before, now .. " / " .. before)
local dead = rowOf("lmDungeons")
check("repères coupés : l'option dépendante est éteinte pour le clic", dead and dead.x.live == false)
local v = ns:Confort("lmDungeons"); dead._scripts.OnClick(dead)
check("clic sur une option éteinte : rien ne change", ns:Confort("lmDungeons") == v)
TIP = {}; dead._scripts.OnEnter(dead)
check("survol : l'explication, et quoi allumer d'abord", #TIP >= 2 and table.concat(TIP, " | "):find("Allume d'abord", 1, true) ~= nil, table.concat(TIP, " | "))
dead._scripts.OnLeave(dead)
ns:SetConfort("mapLandmarks", true); MP.redraw()
check("repères rallumés : l'option revit", rowOf("lmDungeons").x.live == true)
check("sous-titre : le compte de tout le panneau", tostring(panel.sub._text):find("^%d+ options allumées sur " .. before .. "$") ~= nil, panel.sub._text)
check("recettes favorites : le lien suit l'option", panel.fav._shown == (ns:ConfortOn("lmRecipes") and true or false))
panel.all._scripts.OnClick(panel.all)
check("« Tous les réglages » : la page de la carte, panneau fermé", WFOHubFrame.page == "settings" and ns._ConfortPage.cat == "carte" and not MP.shown())
btn._scripts.OnClick(btn); check("rouvert d'un clic", MP.shown())
btn._scripts.OnClick(btn); check("second clic sur le bouton : fermé", not MP.shown())
btn._scripts.OnClick(btn); panel.x._scripts.OnClick(panel.x); check("la croix ferme", not MP.shown())
btn._scripts.OnClick(btn); WorldMapFrame:Hide(); check("carte fermée : panneau fermé", not MP.shown())
WorldMapFrame:Show(); RunTimers()
btn._scripts.OnClick(btn)
ns:SetConfort("mapButton", false); check("option coupée : bouton caché, panneau fermé", not btn:IsShown() and not MP.shown())
ns._OpenChoiceMenu = realMenu
ns:SetConfort("mapButton", true); WorldMapFrame:Show(); T.openMenu()
check("T.openMenu : le panneau", MP.shown()); MP.close()

-- Anglais
ns.LANG = "en"; go(1413)
local port = find("vol", function(v) return v[1] == 80 end); port._scripts.OnEnter(port)
check("client anglais : noms anglais", TIP[1] == "Ratchet", TIP[1]); ns.LANG = "fr"

-- Tout coupé : plus rien ne travaille
-- Carte d'OpenMap à l'écran (« Quêtes et lieux utiles », 26/12/2026) : la carte du jeu dessous n'est plus la zone ;
-- les repères de la zone au centre de sa vue se posent à leur place sur sa carte, au-dessus de son dessin
do
  go(1413)
  local plain = { entree = count("entree"), vol = count("vol") }
  local centre, heard = 1413, {}
  OpenMapAPI = {
    IsStitched = function() return true end,
    GetView = function() return 0.5, 0.5, 4 end,
    MapAt = function() return centre end,
    WorldFromMap = function(m, x, y) if m == 1413 or m == 1411 then return x / 2, y / 2 end end,
    MapFromWorld = function(m, u, v) return u + 1, v end,
    ArtTopLevel = function() return 5000 end,
    RegisterCallback = function(owner, event, fn) heard[#heard + 1] = { event, fn } end,
  }
  local keepHere = C_Map.GetBestMapForUnit
  C_Map.GetBestMapForUnit = function() return 99998 end
  go(99999) -- (la carte hôte : ni les Tarides ni une carte connue)
  check("carte d'OpenMap : les repères de la zone au centre de la vue", count("entree") == plain.entree and plain.entree == 3, count("entree") .. " / " .. count("vol"))
  check("… sans nos maîtres de vol : cette carte dessine déjà les siens (pas d'ombre dessous)", count("vol") == 0 and plain.vol > 0, count("vol") .. " / " .. plain.vol)
  local e718, en = find("entree", function(d) return d[4] == 718 end)
  check("… à la place convertie", e718 and en.x > 1 and en.x < 1.5 and en.y > 0 and en.y < 0.5, en and en.x)
  check("… au-dessus du dessin de sa carte", e718 and e718._level >= 5001, e718 and e718._level)
  local views = 0
  for _, h in ipairs(heard) do if h[1] == "OpenMap_ViewChanged" then views = views + 1 end end
  -- (quatre abonnés à sa vue au plus : les repères, le chemin de la flèche, les arrêts du trajet — FlecheChemin.lua,
  -- FlecheArrets.lua — et le bouton « Explorer » — FORGEVER_Heritage/Suivi.lua)
  check("… abonné à sa vue et à son changement de carte", views >= 1 and views <= 4 and #heard >= 2, #heard)
  centre = 1411
  for _, h in ipairs(heard) do if h[1] == "OpenMap_ViewChanged" then h[2]() end end
  check("sa vue glisse vers Durotar : les repères de Durotar", count() >= 1 and not find("entree", function(d) return d[4] == 718 end), count())
  C_Map.GetBestMapForUnit = function() return 1413 end
  go(99999)
  check("la zone où tu es s'ajoute à celle du centre", find("entree", function(d) return d[4] == 718 end) ~= nil)
  centre = 1440 -- (une zone hors de son monde : rien de plus, pas d'erreur)
  C_Map.GetBestMapForUnit = function() return 99998 end
  check("zone hors de son monde : aucun repère, pas d'erreur", pcall(go, 99999) and count() == 0, count())
  OpenMapAPI.MapAt = function() error("changé") end
  check("interface d'OpenMap qui échoue : pas d'erreur", pcall(go, 99999))
  OpenMapAPI = nil
  C_Map.GetBestMapForUnit = keepHere
  go(1413)
  check("sans OpenMap : comme avant", count("entree") == plain.entree and find("vol")._level < 5000)
end

for _, g in ipairs(ns.CONFORT_ROWS) do for _, r in ipairs(g.rows) do if not r.kind and not r.opt and not r.cvar then ns:SetConfort(r.key, false) end end end
go(1413)
check("tout coupé : carte vide, aucune vérification", count() == 0 and T.windows().tick == nil and not btn:IsShown())

print(fails == 0 and "CONFORT LIEUX OK" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
