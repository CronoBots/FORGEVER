-- Chemin de la flèche tracé sur la carte du monde (FlecheChemin.lua) : des points de toi à ta destination, à pied par le
-- relief puis en bleu par les vols et les bateaux ; rien carte fermée ou option coupée ; passe par le lien commun.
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

check(ns.ConfortRow("arrowPath") ~= nil and ns.ConfortRow("arrowPath").parent == "arrow", "le réglage existe, sous la flèche")
-- 1) Flèche coupée : rien, même carte ouverte
ns:SetConfort("arrow", false)
standAt(1411, 50, 50)
WorldMapFrame:Show()
go(1411, 50, 30)
check(dotsNow() == 0, "flèche coupée : aucun point")
ns:SetConfort("arrow", true); go(1411, 50, 30)
-- 2) Carte fermée : rien
WorldMapFrame:Hide()
check(dotsNow() == 0, "carte fermée : aucun point")
-- 3) Carte ouverte sur ta zone : des points de toi à la destination, tous à pied
WorldMapFrame:Show()
local n, ride = dotsNow()
check(n >= 10 and ride == 0, "des points à pied sur la carte", n .. " / " .. ride)
local lo, hi, off = 1, 0, 0
for _, d in ipairs(list()) do
  lo, hi = math.min(lo, d.y), math.max(hi, d.y)
  off = math.max(off, math.abs(d.x - 0.5))
end
check(lo >= 0.29 and hi <= 0.51, "entre toi et la destination", lo .. " à " .. hi)
check(off < 0.2, "sans partir au loin", off)
-- 4) Le relief : le chemin a des tournants (plus de deux points), et il part bien de toi pour finir à la destination
local pc = C.pieces()
local pts = pc[1].pts
local tn, tw = worldOf(1411, 0.5, 0.3)
check(#pts >= 4 and math.abs(pts[1] - N) < 0.01 and math.abs(pts[2] - W) < 0.01, "le chemin part de toi")
check(math.abs(pts[#pts - 1] - tn) < 0.01 and math.abs(pts[#pts] - tw) < 0.01, "et finit au lieu exact")
-- 5) Les points ne glissent pas quand tu avances : ceux qui restent gardent leur place
local before = {}
for _, d in ipairs(list()) do before[#before + 1] = { d.x, d.y } end
local keepN, keepW = N, W
N, W = pts[3] and (N + (pts[3] - N) * 0.3) or N, pts[4] and (W + (pts[4] - W) * 0.3) or W
local n2 = dotsNow()
local same = 0
for _, d in ipairs(list()) do
  for _, b in ipairs(before) do if math.abs(b[1] - d.x) < 1e-6 and math.abs(b[2] - d.y) < 1e-6 then same = same + 1 break end end
end
check(n2 <= n and same >= n2 - 2, "tu avances : les points restants ne bougent pas", same .. " sur " .. n2)
N, W = keepN, keepW
-- 6) Zoom : deux fois plus près, environ deux fois plus de points (même écart à l'écran)
ZOOM = 2
local n3 = dotsNow()
check(n3 >= n * 1.6 and n3 <= n * 2.4, "zoom × 2 : le même écart à l'écran", n3 .. " pour " .. n)
ZOOM = 1
-- 7) Une autre carte, sur l'autre continent : rien à y tracer
SHOWN = 1420
check(dotsNow() == 0, "carte d'un autre continent : aucun point")
SHOWN = 1411
-- 8) Le point du chemin le plus proche de toi
local i, d = ns.Chemins.project({ 0, 0, 100, 0, 100, 100 }, 50, 3)
check(i == 1 and math.abs(d - 3) < 1e-6, "le trait le plus proche", tostring(i) .. " / " .. tostring(d))
i, d = ns.Chemins.project({ 0, 0, 100, 0, 100, 100 }, 104, 50)
check(i == 3 and math.abs(d - 4) < 1e-6, "le second trait", tostring(i) .. " / " .. tostring(d))
-- 9) Vols appris : d'Orgrimmar aux Tarides, sur la carte de Kalimdor, des points de vol en plus des points à pied
for _, v in ipairs(ns.LIEUX.vols) do if v[2] == 1454 or v[2] == 1413 then known.vols.known[v[1]] = true end end
standAt(1454, 50, 50); go(1413, 52, 30)
SHOWN = 1414
n, ride = dotsNow()
check(ride >= 1 and n > ride, "vol : des points bleus et des points à pied", n .. " / " .. ride)
local bad = 0
for _, dd in ipairs(list()) do if dd.x < 0 or dd.x > 1 or dd.y < 0 or dd.y > 1 then bad = bad + 1 end end
check(bad == 0, "aucun point hors de la carte", bad)
-- 10) Très long trajet, vu de très près : jamais plus de points que prévu
ZOOM = 40
n = dotsNow()
check(n > 0 and n <= 330, "pas plus de 320 points", n)
ZOOM = 1
-- 11) La carte d'un seul tenant : chaque point passe par le lien commun
local calls = 0
OpenMapAPI = {
  IsStitched = function() return true end,
  WorldFromMap = function(map, x, y) calls = calls + 1; local n0, w0 = worldOf(map, x, y); return w0, n0 end,
  MapFromWorld = function(shown, u, v) return 0.5 + (16000 - u) / 60000, 0.5 + (2000 - v) / 60000 end,
  RegisterCallback = function() end,
}
SHOWN = 9999 -- (la carte « hôte » : pas une zone)
n = dotsNow()
check(n > 0 and calls > 0, "carte d'un seul tenant : tracé par le lien", n .. " / " .. calls)
OpenMapAPI = nil
SHOWN = 1414
-- 12) Le réglage coupé : tout s'efface
ns:SetConfort("arrowPath", false)
check(dotsNow() == 0, "réglage coupé : aucun point")
ns:SetConfort("arrowPath", true)
check(dotsNow() > 0, "rallumé : les points reviennent")
-- 13) Plus de destination : plus de points
TRACK, WAY = nil, nil; A.refresh(true)
check(dotsNow() == 0, "plus de destination : aucun point")
-- 14) En donjon : rien
go(1413, 52, 30); INSTANCE = true; A.refresh(true)
check(dotsNow() == 0, "en donjon : aucun point")
INSTANCE = false

print(fails == 0 and "CHEMIN DE LA FLÈCHE : OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
