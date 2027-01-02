-- Le maître de vol où descendre, mis en évidence sur la carte des vols (FlecheChemin.lua, 01/01/2027 : « quand un suivi est
-- actif et que je dois aller à une zone différente en fly, cela doit me mettre en évidence le point où je dois aller »).
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local MAPS = dofile("tools/test/cartes_monde.lua")
NOW = 1000
function GetTime() return NOW end
local COMBAT, INSTANCE, TAXI = false, false, false
InCombatLockdown = function() return COMBAT end
IsInInstance = function() return INSTANCE end
UnitOnTaxi = function() return TAXI end
local F = MockFrame
F.SetAlpha = function(s, v) s._alpha = v end
F.SetVertexColor = function(s, r, g, b) s._color = { r, g, b } end
F.SetRotation = function(s, r) s._rot = r end
F.SetShown = function(s, v) if v then s:Show() else s:Hide() end end
local TIP = {}
GameTooltip.SetOwner = function() TIP = {} end
GameTooltip.AddLine = function(_, t) TIP[#TIP + 1] = tostring(t) end

-- Le monde : position du joueur en nord et ouest, carte, continent
local HERE, N, W, FACING = 1411, 0, 0, 0
local function worldOf(map, x, y) local m = MAPS[map]; return m[4] - (m[4] - m[2]) * y, m[5] - (m[5] - m[3]) * x end
local function standAt(map, x, y) HERE = map; N, W = worldOf(map, x / 100, y / 100) end
CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(s) return s.x, s.y end } end
UnitPosition = function() if INSTANCE then return nil end return N, W, 0, MAPS[HERE][1] end
GetPlayerFacing = function() return FACING end
local WAY
C_Map = {
  GetAreaInfo = function(id) return "Zone" .. id end,
  GetBestMapForUnit = function() return HERE end,
  GetPlayerMapPosition = function() end,
  GetMapInfo = function(id)
    if id == 9001 then return { mapID = id, name = "Grotte", mapType = 5, parentMapID = 1411 } end
    local m = MAPS[id]; return m and { mapID = id, name = m[8], mapType = m[6], parentMapID = m[7] } or nil
  end,
  GetMapInfoAtPosition = function(id, x, y) if id == 1414 then return { mapID = 1411 } end end,
  GetWorldPosFromMapPos = function(map, p) local n, w = worldOf(map, p.x, p.y); return MAPS[map][1], CreateVector2D(n, w) end,
  GetUserWaypoint = function() return WAY end,
  ClearUserWaypoint = function() WAY = nil; CLEARED = true end,
  SetUserWaypoint = function(p) WAY = p end,
}
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = { x = x, y = y } } end }
local TRACK, QUEST, CORPSE = nil, nil, false
C_SuperTrack = {
  IsSuperTrackingCorpse = function() return CORPSE end, IsSuperTrackingUserWaypoint = function() return TRACK == "pin" end,
  GetSuperTrackedQuestID = function() return TRACK == "quest" and QUEST or nil end, IsSuperTrackingAnything = function() return TRACK ~= nil end,
  SetSuperTrackedUserWaypoint = function(v) TRACK = v and "pin" or nil end, ClearAllSuperTracked = function() TRACK = nil end,
}
C_DeathInfo = { GetCorpseMapPosition = function() return { x = 0.5, y = 0.5 } end }
C_Navigation = { GetNextWaypointForMap = function() return 0.6, 0.6, "Objet suivi" end }
local NEXT, POI, WATCH, DIST, READY = {}, {}, {}, {}, {}
C_QuestLog.GetNextWaypoint = function(q) if NEXT[q] then return unpack(NEXT[q]) end end
C_QuestLog.GetQuestsOnMap = function(m) return POI[m] or {} end
C_QuestLog.GetTitleForQuestID = function(q) return "Quête " .. q end
C_QuestLog.ReadyForTurnIn = function(q) return READY[q] or false end
C_QuestLog.IsComplete = C_QuestLog.ReadyForTurnIn
C_QuestLog.GetNumQuestWatches = function() return #WATCH end
C_QuestLog.GetQuestIDForQuestWatchIndex = function(i) return WATCH[i] end
C_QuestLog.GetDistanceSqToQuest = function(q) return DIST[q], DIST[q] ~= nil end
GetQuestUiMapID = function(q) return q == 77 and 1411 or 0 end
-- La carte du monde : une toile de 1000 × 600, la carte affichée et son zoom
local SHOWN, ZOOM = 1411, 1
local cv = CreateFrame("Frame")
cv.GetWidth = function() return 1000 end; cv.GetHeight = function() return 600 end
hooksecurefunc = function(t, name, fn)
  if type(t) == "string" then t, name, fn = _G, t, name end
  local old = t[name]
  if type(old) == "function" then t[name] = function(...) local r = { old(...) }; fn(...); return unpack(r) end end
end
WorldMapFrame = CreateFrame("Frame")
WorldMapFrame.ScrollContainer = CreateFrame("Frame")
WorldMapFrame.ScrollContainer.Child = cv
WorldMapFrame.ScrollContainer.GetChildren = function() end
WorldMapFrame.GetChildren = function() end
WorldMapFrame.GetMapID = function() return SHOWN end
WorldMapFrame.GetCanvasScale = function() return ZOOM end
WorldMapFrame.OnMapChanged = function() end
WorldMapFrame.OnCanvasScaleChanged = function() end
WorldMapFrame:Hide()

-- La carte des vols du jeu : un bouton par maître de vol
TAXI_MAP_WIDTH = 580
F.GetStringWidth = function(s) return #tostring(s._text or "") * 7 end
F.SetPoint = function(s, ...) s._pt = { ... } end
F.GetPoint = function(s) return table.unpack(s._pt or {}) end
TaxiFrame = CreateFrame("Frame", "TaxiFrame"); TaxiFrame:Hide()
TaxiRouteMap = CreateFrame("Frame", "TaxiRouteMap", TaxiFrame)
TaxiNodeOnButtonEnter = function() end
GetTaxiMapID = function() return 1414 end
local NODES = {}
C_TaxiMap = { GetAllTaxiNodes = function() return NODES end }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local fails = 0
local function check(ok, label, v) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local A, C = ns._Fleche, ns._FlecheChemin
local function go(map, x, y) TRACK = "pin"; WAY = UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100); A.forget(); A.refresh(true); ns.Chemins.finish() end
local function dotsNow() C.draw(); ns.Chemins.finish(); C.draw(); return C.shown() end
local function list() local o = {}; for _, d in ipairs(C.dots) do if d.on then o[#o + 1] = d end end return o end
local known = ns.ConfortChar()
known.vols = { known = {}, seen = {} }


-- Carte des vols : ids = { { n° du maître de vol, état (0 ici, 1 accessible, 2 hors d'atteinte), x, y } }
local function openTaxi(ids)
  NODES = {}
  for i, v in ipairs(ids) do
    NODES[i] = { nodeID = v[1], slotIndex = i, state = v[2], name = "Nom " .. v[1] .. ", Zone", position = { x = 0, y = 0 } }
    local b = _G["TaxiButton" .. i] or CreateFrame("Button", "TaxiButton" .. i, TaxiRouteMap); _G["TaxiButton" .. i] = b
    b._id = i; b:SetPoint("CENTER", TaxiRouteMap, "BOTTOMLEFT", v[3] or 300, v[4] or 300); b:Show()
  end
  TaxiFrame:Hide(); TaxiFrame:Show(); if TaxiFrame:GetScript("OnShow") then TaxiFrame:GetScript("OnShow")(TaxiFrame) end
  FireEvent("TAXIMAP_OPENED"); RunTimers()
end
local function lit() local f, slot = ns._Landing(); return f and f:IsShown() and slot and NODES[slot].nodeID or nil, f end
local function trueVol(id) for _, v in ipairs(ns.LIEUX.vols) do if v[1] == id then return v end end end
check(ns.ConfortRow("arrowFlight") ~= nil and ns.ConfortRow("arrowFlight").parent == "arrow", "le réglage existe, sous la flèche")
for _, v in ipairs(ns.LIEUX.vols) do if v[5] ~= "A" and not v[9] then known.vols.known[v[1]] = true end end

-- 1) Le cas vu en jeu : au maître de vol du Berceau-de-l'Hiver, une quête à rendre en Gangrebois
ns:SetConfort("arrow", true)
local function at(id) local v = trueVol(id); standAt(v[2], v[3], v[4]) end
local BERCEAU, POSTE = nil, 48
for _, v in ipairs(ns.LIEUX.vols) do if v[2] == 1452 and v[5] ~= "A" then BERCEAU = v[1] end end
check(BERCEAU ~= nil, "maître de vol du Berceau-de-l'Hiver connu")
at(BERCEAU); go(1448, 36, 53)
openTaxi({ { BERCEAU, 0, 440, 530 }, { 23, 1, 440, 340 }, { POSTE, 1, 318, 480 } })
local id, f = lit()
check(id == POSTE, "le Poste de la Vénéneuse brille", id)
check(f and f.tag.name:GetText() == "Nom 48" and f.tag.sub:GetText() ~= "", "son nom (celui du jeu, sans la zone) et ce que tu suis", f and f.tag.name:GetText())
-- 2) Ce n'est jamais un point où le jeu ne peut pas t'emmener
openTaxi({ { BERCEAU, 0 }, { POSTE, 2 } }); check(lit() == nil, "hors d'atteinte d'ici : rien ne brille", lit())
openTaxi({ { BERCEAU, 0 }, { 23, 1 } }); check(lit() == nil, "pas sur cette carte : rien ne brille", lit())
-- 3) Une destination à pied : aucun vol, rien
do local v = trueVol(BERCEAU); go(v[2], v[3] + 2, v[4] + 2) end
openTaxi({ { BERCEAU, 0 }, { POSTE, 1 } }); check(lit() == nil, "destination tout près : rien ne brille", lit())
-- 4) Tu changes de quête, carte ouverte : le point suit
go(1448, 36, 53); ns.MarkLanding(); check(lit() == POSTE, "autre quête choisie carte ouverte : le point suit", lit())
-- 5) Plus de suivi, option coupée, carte fermée
TRACK = nil; WAY = nil; A.refresh(true); ns.MarkLanding(); check(lit() == nil, "plus de suivi : éteint", lit())
go(1448, 36, 53); ns.MarkLanding()
ns:SetConfort("arrowFlight", false); check(lit() == nil, "option coupée : éteint", lit())
ns:SetConfort("arrowFlight", true); check(lit() == POSTE, "rallumée : revient", lit())
-- 6) L'étiquette reste sur la carte, aux quatre coins
for _, c in ipairs({ { 5, 5 }, { 575, 5 }, { 5, 575 }, { 575, 575 }, { 290, 290 } }) do
  openTaxi({ { BERCEAU, 0 }, { POSTE, 1, c[1], c[2] } })
  local _, g = lit(); local p, w = g.tag._pt, g.tag:GetWidth()
  w = type(w) == "number" and w or 0
  local l = c[1] + p[4] - w / 2
  check(l >= 0 and l + w <= 580, "étiquette sur la carte en " .. c[1], l)
  check(c[2] + p[5] - 27 >= 0 and c[2] + p[5] + 27 <= 580, "… de haut en bas aussi (" .. c[2] .. ")", p[5])
end
-- 6 bis) Vu en jeu (02/01/2027, Baie-du-Butin → Corniches des flammes) : l'étiquette cachait deux points voisins
openTaxi({ { BERCEAU, 0, 251, 40 }, { POSTE, 1, 320, 228 }, { 23, 1, 319, 244 }, { 22, 1, 290, 258 }, { 25, 1, 390, 215 } })
do
  local _, g = lit(); local p, w = g.tag._pt, g.tag:GetWidth()
  local hid = 0
  for i = 1, 5 do if i ~= 2 then local o = _G["TaxiButton" .. i]._pt; if math.abs(o[4] - 320 - p[4]) < w / 2 + 8 and math.abs(o[5] - 228 - p[5]) < 35 then hid = hid + 1 end end end
  check(hid == 0, "l'étiquette ne cache aucun point voisin", hid)
end
-- Mille cartes au hasard : toujours dans la carte ; un point caché seulement quand aucune place n'est libre
do
  math.randomseed(7); local out, hid = 0, 0
  for _ = 1, 1000 do
    local o = {}; for i = 1, 14 do o[i] = { math.random(10, 570), math.random(10, 570) } end
    local w = math.random(80, 190); local _, cx, cy = ns._TagPlace(math.random(5, 575), math.random(5, 575), w, 54, 580, 580, o)
    if cx - w / 2 < 0 or cx + w / 2 > 580 or cy < 27 or cy > 553 then out = out + 1 end
    for _, x in ipairs(o) do if math.abs(x[1] - cx) < w / 2 and math.abs(x[2] - cy) < 27 then hid = hid + 1 break end end
  end
  check(out == 0 and hid < 60, "mille cartes au hasard : jamais dehors, presque jamais un point caché", out .. " dehors, " .. hid .. " cachent")
end
-- Cliquer l'étiquette, c'est cliquer le point : rien sans clic, et le bon numéro
do
  local took = {}; TakeTaxiNode = function(i) took[#took + 1] = i end
  ns.MarkLanding(); check(#took == 0, "rien ne part tout seul")
  local _, g = lit(); g.tag:GetScript("OnClick")(g.tag); check(#took == 1 and took[1] == 2, "un clic sur l'étiquette : ce vol-là", took[1])
  local over = 0; _G.TaxiButton2:SetScript("OnEnter", function() over = over + 1 end); g.tag:GetScript("OnEnter")(g.tag)
  check(g.tag:GetHeight() == nil or not rawget(g.tag, "go"), "deux lignes, comme la première étiquette")
  check(over == 1, "au survol : l'infobulle du point (prix, tracé)", over); _G.TaxiButton2:SetScript("OnEnter", nil)
end
-- 7) L'infobulle du jeu dit pourquoi, sur ce point seulement
TIP = {}; TaxiNodeOnButtonEnter(_G.TaxiButton2); check(table.concat(TIP, "|"):find("Pour aller à", 1, true) ~= nil, "infobulle du bon point")
TIP = {}; TaxiNodeOnButtonEnter(_G.TaxiButton1); check(table.concat(TIP, "|"):find("Pour aller à", 1, true) == nil, "pas sur les autres")
-- 8) Tous les maîtres de vol, des deux camps, vers chaque zone de leur continent : ce qui brille est toujours appris,
-- accessible, et c'est bien là que la flèche fait descendre
local function pass(side)
  PLAYER.faction = side
  known.vols.known = {}
  local mine = {}
  for _, v in ipairs(ns.LIEUX.vols) do if (v[5]:find(side == "Horde" and "H" or "A")) and not v[9] and MAPS[v[2]] then mine[#mine + 1] = v; known.vols.known[v[1]] = true end end
  local tried, shone, bad = 0, 0, 0
  for i = 1, #mine, 3 do for j = 2, #mine, 4 do
    local a, b = mine[i], mine[j]
    if a[2] ~= b[2] and MAPS[a[2]][1] == MAPS[b[2]][1] then
      tried = tried + 1
      standAt(a[2], a[3], a[4]); go(b[2], b[3], b[4])
      local ids = {}; for _, v in ipairs(mine) do if MAPS[v[2]][1] == MAPS[a[2]][1] then ids[#ids + 1] = { v[1], v[1] == a[1] and 0 or 1 } end end
      openTaxi(ids)
      local got = lit()
      if got then shone = shone + 1; if got ~= ns._FlightGoal() or got == a[1] then bad = bad + 1 end end
      if got and got == b[1] then RIGHT = (RIGHT or 0) + 1 end
    end
  end end
  check(tried > 20 and bad == 0 and shone > tried * 0.6, side .. " : toujours un vrai point où descendre", tried .. " essais, " .. shone .. " allumés, " .. bad .. " faux")
  print("       " .. side .. " : " .. tried .. " trajets, " .. shone .. " avec vol, " .. (RIGHT or 0) .. " droit sur la destination"); RIGHT = 0
end
pass("Horde"); pass("Alliance")
print(fails == 0 and "CARTE DES VOLS : OK" or ("CARTE DES VOLS : " .. fails .. " défaut(s)"))
if fails > 0 then os.exit(1) end
