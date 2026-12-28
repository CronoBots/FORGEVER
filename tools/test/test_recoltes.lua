-- Herbes et minerais (Recoltes.lua, RecoltesData.lua) : carte du monde, liste à cocher, tournée, minicarte, récoltes retenues
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
NOW = 1000
function GetTime() return NOW end
local CLOCK = 1796900000
time = function() return CLOCK end
InCombatLockdown = function() return false end
local INSTANCE = false
IsInInstance = function() return INSTANCE end
hooksecurefunc = function(a, b, c)
  if type(a) == "string" then local old = _G[a]; _G[a] = function(...) local r = old(...); b(...); return r end
  else local old = a[b]; a[b] = function(...) local r = old(...); c(...); return r end end
end
local F = MockFrame
F.SetAlpha = function(s, v) s._alpha = v end
F.SetTexture = function(s, t) s._tex = t end
F.SetPoint = function(s, ...) s._point = { ... } end
F.SetThickness = function(s, v) s._thick = v end
F.SetStartPoint = function(s, ...) s._from = { ... } end
F.SetEndPoint = function(s, ...) s._to = { ... } end
F.CreateLine = function() return F.new() end
F.SetMask = function(s, v) s._mask = v end
F.GetEffectiveScale = function() return 1 end
local TIP, OWNER = {}, nil
GameTooltip.SetOwner = function(_, o) OWNER = o; TIP = {}; GameTooltip._shown = true end
GameTooltip.IsOwned = function(_, o) return OWNER == o and GameTooltip._shown end
GameTooltip.AddLine = function(_, t) TIP[#TIP + 1] = tostring(t) end
GameTooltip.AddDoubleLine = function(_, a, b) TIP[#TIP + 1] = a .. " | " .. b end
local canvas = F.new()
canvas.GetWidth = function() return 1000 end; canvas.GetHeight = function() return 667 end
canvas.GetLeft = function() return 0 end; canvas.GetTop = function() return 667 end
WorldMapFrame = F.new("WorldMapFrame")
WorldMapFrame.ScrollContainer = F.new(); WorldMapFrame.ScrollContainer.Child = canvas
WorldMapFrame.ScrollContainer.IsMouseOver = function() return true end
WorldMapFrame.ScrollContainer.GetChildren = function() end
WorldMapFrame.GetChildren = function() end
local MAP, ZOOM = 1411, 1
WorldMapFrame.GetMapID = function() return MAP end
WorldMapFrame.GetCanvasScale = function() return ZOOM end
WorldMapFrame.SetMapID = function() error("la carte du jeu ne doit pas être réglée par l'addon") end
WorldMapFrame.OnMapChanged = function() end
WorldMapFrame.OnCanvasScaleChanged = function() end
F.IsMouseOver = function() return false end
local CX, CY = 0, 0
GetCursorPosition = function() return CX, CY end

-- Durotar : 5000 mètres sur 3333 ; nord et ouest comptés comme le jeu
local HERE, PX, PY = 1411, 0.5, 0.5
CreateVector2D = function(x, y) return { x = x, y = y } end
C_Map = {
  GetAreaInfo = function(id) return "Zone" .. id end,
  GetBestMapForUnit = function() return HERE end,
  GetPlayerMapPosition = function() return { x = PX, y = PY } end,
  GetMapWorldSize = function() return 5000, 3333 end,
  GetWorldPosFromMapPos = function(_, p) return 1, { x = 3333 - p.y * 3333, y = 5000 - p.x * 5000 } end,
  GetMapInfo = function(id)
    if id == 1414 then return { mapID = id, name = "Kalimdor", mapType = 2, parentMapID = 947 } end
    if id == 9999 then return { mapID = id, name = "Cave", mapType = 5, parentMapID = 1411 } end
    return { mapID = id, name = "Carte " .. id, mapType = 3, parentMapID = 1414 }
  end,
  SetUserWaypoint = function(p) WAYPOINT = p end, ClearUserWaypoint = function() WAYPOINT = nil end,
  GetMapRectOnMap = function() return 0.4, 0.6, 0.4, 0.6 end,
}
UnitPosition = function() return 3333 - PY * 3333, 5000 - PX * 5000, 0, 1 end
local FACING, ROTATE = 0, "0"
GetPlayerFacing = function() return FACING end
C_CVar = C_CVar or {}
local oldGet = C_CVar.GetCVar
C_CVar.GetCVar = function(n) if n == "rotateMinimap" then return ROTATE end return oldGet and oldGet(n) end
local RADIUS = 233
C_Minimap = { GetViewRadius = function() return RADIUS end }
Minimap = F.new("Minimap"); Minimap.GetWidth = function() return 200 end
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m, x, y } end }

local MINE, HERB = 300, 20
GetProfessions = function() return MINE and 1 or nil, HERB and 2 or nil end
GetProfessionInfo = function(i) if i == 1 then return "Minage", 1, MINE, 300, 0, 0, 186 end return "Herboristerie", 1, HERB, 75, 0, 0, 182 end

ns = LoadAddon("FORGEVER")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Données
do
  local bad, n = nil, 0
  for map, l in pairs(ns.NODE_SPOTS) do for i, s in pairs(l) do
    if not ns.NODES[i] or #s % 3 ~= 0 then bad = map .. ":" .. i end
    for _, p in ipairs(ns._NodeCode.decode(s, {})) do n = n + 1; if not (p[1] >= 0 and p[1] <= 100 and p[2] >= 0 and p[2] <= 100) then bad = map .. ":" .. i end end
  end end
  check("points tous lisibles et sur leur carte (" .. n .. ")", not bad and n > 15000, bad)
  local worst = 0
  for x = 0.5, 99.5, 7.3 do for y = 0.5, 99.5, 5.1 do
    local p = ns._NodeCode.decode(ns._NodeCode.encode(x, y), {})[1]
    worst = math.max(worst, math.abs(p[1] - x), math.abs(p[2] - y))
  end end
  check("un point écrit puis relu garde sa place", worst < 0.08, worst)
  local names = {}
  for _, l in pairs(ns.NODE_SKILLS) do for _, r in ipairs(l) do names[r[2]] = r end end
  for _, n in ipairs(ns.NODES) do local r = names[n[4]]; if not r or r[1] ~= n[2] or r[3] ~= n[5] then bad = n[4] end end
  check("mêmes noms et compétences que l'infobulle des filons", not bad, bad)
end

local PRICE = { [2770] = 120, [2447] = 45 }
ns.AHValue = function(_, id) return PRICE[id] end
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
for _, k in ipairs({ "gatherMap" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
local function index(en) for i, n in ipairs(ns.NODES) do if n[4] == en then return i end end end
local COPPER, PEACE, MAGE = index("Copper Vein"), index("Peacebloom"), index("Mageroyal")
WorldMapFrame:Show(); RunTimers()
local function has(i) for _, p in ipairs(ns._GatherShown() or {}) do for _, j in ipairs(p.nodes) do if j == i then return true end end end return false end
check("Durotar : le cuivre et la pacifique, pas une herbe trop haute", has(COPPER) and has(PEACE) and not has(MAGE))
local near = false
local L = ns._GatherShown()
for a = 1, #L do for b = a + 1, #L do if (L[a].x - L[b].x) ^ 2 + ((L[a].y - L[b].y) * 0.667) ^ 2 < 0.8 then near = true end end end
check("deux points au même endroit n'en font qu'un", not near)
local btn = WFOGatherButton
check("le bouton rond est sur la carte, la liste fermée", btn and btn._shown and not (WFOGatherPanel and WFOGatherPanel._shown))

-- La souris sur un point
local p = L[1]
CX, CY = p.x * 10, 667 - p.y * 6.67
ns._GatherHover()
local tip = table.concat(TIP, " / ")
check("infobulle : nom, prix et compétence", tip:find(ns.NODES[p.nodes[1]][5], 1, true) and tip:find("toi : ", 1, true), tip)
CX, CY = -50, -50; ns._GatherHover()
check("souris partie : infobulle fermée", not GameTooltip._shown)

-- La liste : cocher, seulement celui-ci, retour au départ
btn:GetScript("OnClick")(btn)
local panel = WFOGatherPanel
check("la liste s'ouvre avec tout ce qui pousse ici", panel._shown and #panel.rows >= 4, #panel.rows)
local function row(i) for _, r in ipairs(panel.rows) do if r.i == i and r._shown then return r end end end
row(COPPER):GetScript("OnClick")(row(COPPER), "LeftButton")
check("clic : le cuivre se cache", not has(COPPER) and has(PEACE))
row(MAGE):GetScript("OnClick")(row(MAGE), "LeftButton")
check("clic : une herbe trop haute peut être montrée quand même", has(MAGE))
row(COPPER):GetScript("OnClick")(row(COPPER), "RightButton")
check("clic droit : seulement le cuivre", has(COPPER) and not has(PEACE) and not has(MAGE))
row(COPPER):GetScript("OnClick")(row(COPPER), "RightButton")
check("clic droit encore : comme au départ", has(COPPER) and has(PEACE) and not has(MAGE))
row(COPPER):GetScript("OnEnter")(row(COPPER)); tip = table.concat(TIP, " / ")
check("ligne de la liste : combien d'endroits", tip:find("endroits possibles ici", 1, true), tip)

-- La tournée : une boucle courte, étapes sur la carte, sans croisement évident
panel.tour:GetScript("OnClick")(panel.tour)
local t = ns._GatherTour(1411)
check("tournée : des étapes, une longueur", t and #t >= 6 and #t <= 46 and t.length > 1000, t and #t)
do
  local function d(a, b) return math.sqrt(((a.x - b.x) * 50) ^ 2 + ((a.y - b.y) * 33.33) ^ 2) end
  local better = false
  for i = 1, #t - 1 do for j = i + 1, #t do
    local a, b, c, e = t[i], t[i + 1], t[j], t[j % #t + 1]
    if a ~= e and d(a, c) + d(b, e) < d(a, b) + d(c, e) - 1 then better = true end
  end end
  check("tournée : aucun raccourci évident", not better)
  local sum = 0
  for i = 1, #t do sum = sum + d(t[i], t[i % #t + 1]) end
  check("tournée : la longueur affichée est la bonne", math.abs(sum - t.length) < 5, sum .. " " .. t.length)
end
check("la longueur est écrite dans la liste", (panel.info._text or ""):find("km pour", 1, true), panel.info._text)
panel.go:GetScript("OnClick")(panel.go)
local f = ns._GatherFollow.get()
check("« Me guider » : repère posé à l'étape la plus proche", f and WAYPOINT and math.abs(WAYPOINT[2] - t[f.i].x / 100) < 0.001 and ns.GoLabel.label:find("étape 1 sur", 1, true), ns.GoLabel and ns.GoLabel.label)
local first = f.i
PX, PY = t[first].x / 100, t[first].y / 100
RunTimers()
check("étape atteinte : la flèche passe à la suivante", f.i == first % #t + 1 and ns.GoLabel.label:find("étape 2 sur", 1, true), ns.GoLabel.label)
ns.GoTo(1454, 50, 50, "Ailleurs")
RunTimers()
check("autre repère posé : la tournée s'arrête et le laisse", ns._GatherFollow.get() == nil and WAYPOINT[1] == 1454)
panel.tour:GetScript("OnClick")(panel.tour)
check("tournée cachée", not ns._GatherShown().tour)

-- Récolter : le point s'efface, un endroit inconnu est retenu
local function harvest(name)
  FireEvent("UNIT_SPELLCAST_SENT", "player", name, "guid-1", 2575)
  FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "guid-1", 2575)
end
local spot
for _, q in ipairs(ns._GatherShown()) do if q.nodes[1] == COPPER then spot = q break end end
PX, PY = spot.x / 100, spot.y / 100
local before = #ns._NodeCode.decode(ns.NODE_SPOTS[1411][COPPER], {})
harvest("Filon de cuivre")
check("filon connu : rien d'ajouté, mais récolté", not (ns.db.recoltes[1411] or {})[COPPER] and #ns.db.recoltesPris == 1)
GameTooltip:Hide()
CX, CY = spot.x * 10, 667 - spot.y * 6.67
ns._GatherHover(); tip = table.concat(TIP, " / ")
check("infobulle : récolté à l'instant", tip:find("Récolté à l'instant", 1, true), tip)
CX = -50; ns._GatherHover()
PX, PY = 0.02, 0.97
harvest("Copper Vein")
check("endroit inconnu : retenu pour toi", #((ns.db.recoltes[1411] or {})[COPPER] or "") == 3)
local found = false
for _, q in ipairs(ns._GatherShown()) do if math.abs(q.x - 2) < 0.2 and math.abs(q.y - 97) < 0.2 then found = true end end
check("et il apparaît sur la carte", found)
harvest("Coffre solide"); check("autre chose qu'un filon : rien", #ns.db.recoltesPris == 2)
CLOCK = CLOCK + 900
harvest("Filon de cuivre"); check("les vieilles récoltes sont oubliées", #ns.db.recoltesPris == 1)

-- Minicarte
local M = ns._GatherMini
local function dotsOn() local n = 0; for _, d in ipairs(M.dots) do if d.on then n = n + 1 end end return n end
local q = M.area().list[1]
PX, PY = q.x / 100, q.y / 100; M.tick()
local center
for _, d in ipairs(M.dots) do if d.on and math.abs(d.tex._point[4]) < 1 and math.abs(d.tex._point[5]) < 1 then center = d end end
check("minicarte : le point où tu es est au milieu, et s'efface", center and center.tex._alpha < 0.5)
-- À 100 mètres à l'est et au nord du point : il est à l'ouest et au sud
PX, PY = (q.x + 2) / 100, (q.y - 3) / 100; M.tick()
local want = { -100 / 233 * 100, -3 * 33.33 / 233 * 100 }
local ok = false
for _, d in ipairs(M.dots) do if d.on and math.abs(d.tex._point[4] - want[1]) < 1 and math.abs(d.tex._point[5] - want[2]) < 1 then ok = true end end
check("minicarte : bonne direction et bonne distance", ok)
ROTATE, FACING = "1", math.pi / 2 -- (je regarde l'ouest : l'ouest est en haut)
M.tick(); ok = false
for _, d in ipairs(M.dots) do if d.on and math.abs(d.tex._point[5] + want[1]) < 1 and math.abs(d.tex._point[4] - want[2]) < 1 then ok = true end end
check("minicarte qui tourne : l'ouest est en haut", ok)
ROTATE, FACING = "0", 0
local all = dotsOn(); RADIUS = 60; M.tick()
check("minicarte zoomée : moins de points", dotsOn() < all, dotsOn() .. " / " .. all)
RADIUS = 233
INSTANCE = true; FireEvent("ZONE_CHANGED_NEW_AREA"); RunTimers()
check("instance : aucun point", dotsOn() == 0)
INSTANCE, HERE = false, 9999; FireEvent("ZONE_CHANGED_NEW_AREA"); RunTimers()
check("dans une cave : la carte de la zone", M.area() and M.area().map == 1411)
HERE = 1411
ns:SetConfort("gatherMini", false)
check("option coupée : minicarte vide", dotsOn() == 0)

-- Ouvert depuis le guide des métiers : seulement ce qu'il montre, le temps que la carte reste ouverte
ns:SetConfort("gatherMini", true)
MINE, HERB = 300, 300; FireEvent("SKILL_LINES_CHANGED"); RunTimers()
local function saved() local t = {}; for k, v in pairs(ns.ConfortChar().recoltes) do t[#t + 1] = tostring(k) .. "=" .. tostring(v) end table.sort(t); return table.concat(t, " ") end
WorldMapFrame:Show(); MAP = 1411; WorldMapFrame:OnMapChanged()
local mine, both = saved(), has(COPPER) and has(PEACE)
ns.GatherShow(1411, nil, { COPPER })
check("guide : seulement le cuivre", both and has(COPPER) and not has(PEACE) and panel:IsShown())
check("guide : la minicarte suit", #M.area().list == #ns._GatherShown())
check("guide : tes choix ne bougent pas", saved() == mine, saved() .. " / " .. mine)
WorldMapFrame:Hide(); for _, f in ipairs(WorldMapFrame._hooks.OnHide or {}) do f(WorldMapFrame) end WorldMapFrame:Show(); RunTimers()
check("carte refermée : tes choix reviennent", has(COPPER) and has(PEACE) and saved() == mine)
ns:SetConfort("gatherMini", false)

-- Carte d'un seul tenant à l'écran (27/12/2026, « tout autre élément aussi sur la carte ? ») : la carte du jeu dessous
-- n'est plus la zone ; les points de la zone au centre de sa vue, à leur place convertie
do
  local full = #ns._GatherShown()
  local ZONE, CENTRE = 1411, 1411
  local heard = {}
  OpenMapAPI = {
    IsStitched = function() return true end,
    GetView = function() return 0.5, 0.5, 4 end,
    MapAt = function() return CENTRE end,
    WorldFromMap = function(m, x, y) if m == ZONE then return x / 2, y / 2 end end,
    MapFromWorld = function(m, u, v) return u + 1, v end,
    ArtTopLevel = function() return 5000 end,
    RegisterCallback = function(owner, event, fn) heard[#heard + 1] = { event, fn } end,
  }
  local keepHere = C_Map.GetBestMapForUnit
  C_Map.GetBestMapForUnit = function() return 99998 end
  MAP = 99999; WorldMapFrame:OnMapChanged()
  local L = ns._GatherShown()
  check("carte d'un seul tenant : les points de la zone au centre de sa vue", L ~= nil and #L == full and full > 10 and L.map == 1411, L and #L)
  local p = L and L[1]
  check("… à la place convertie", p and math.abs(p.dx - (p.x / 2 + 100)) < 1e-6 and math.abs(p.dy - p.y / 2) < 1e-6, p and p.dx)
  CENTRE = 99997
  for _, h in ipairs(heard) do if h[1] == "OpenMap_ViewChanged" then h[2]() end end
  check("sa vue glisse vers une zone sans rien : plus de points", ns._GatherShown() == nil)
  C_Map.GetBestMapForUnit = function() return 1411 end
  WorldMapFrame:OnMapChanged()
  check("la zone où tu es sert quand le centre n'a rien", ns._GatherShown() ~= nil and #ns._GatherShown() == full)
  OpenMapAPI.WorldFromMap = function() error("changé") end
  check("interface de cette carte qui échoue : pas d'erreur, aucun point mal placé", pcall(function() WorldMapFrame:OnMapChanged() end) and #(ns._GatherShown() or {}) == 0)
  OpenMapAPI = nil
  C_Map.GetBestMapForUnit = keepHere
  MAP = 1411; WorldMapFrame:OnMapChanged()
  local back = ns._GatherShown()
  check("sans elle : comme avant, sans place convertie", back and #back == full and back[1].dx == nil, (back and #back or "nil") .. " / " .. full .. " " .. tostring(back and back[1] and back[1].dx))
end

-- Sans métier de récolte : rien du tout
MINE, HERB = nil, nil
FireEvent("SKILL_LINES_CHANGED"); RunTimers()
WorldMapFrame:Hide(); WorldMapFrame:Show(); RunTimers()
check("sans métier de récolte : ni points ni bouton", ns._GatherShown() == nil and not btn._shown)
MINE = 300; FireEvent("SKILL_LINES_CHANGED"); RunTimers()
MAP = 1414; WorldMapFrame:OnMapChanged()
check("carte d'un continent : rien", ns._GatherShown() == nil)
MAP = 1411; WorldMapFrame:OnMapChanged()
check("minage seul : pas d'herbes", has(COPPER) and not has(PEACE))
ns:SetConfort("gatherMap", false)
check("option coupée : tout disparaît", ns._GatherShown() == nil and not btn._shown)

print(fails == 0 and "OK: herbes et minerais" or ("FAIL: " .. fails .. " échec(s)"))
if fails > 0 then os.exit(1) end
