-- Conforts de la flèche (ConfortFleche.lua) : son à l'arrivée, opacité choisie (opaque sous la souris), verrouillage,
-- et « Rejoins telle zone » au lieu de disparaître quand aucun chemin n'est connu d'ici.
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
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local fails = 0
local function check(ok, label, v) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and v ~= nil) and (" · " .. tostring(v)) or "")); if not ok then fails = fails + 1 end end
local A = ns._Fleche
local function read() A.refresh(true); return A.get() end
local function tick(s) NOW = NOW + s; local w = A.get(); A.step(w, s) end
local function txt(t) return t._text or t:GetText() end
local PING = 0
SOUNDKIT = SOUNDKIT or {}; SOUNDKIT.MAP_PING = 3175
PlaySound = function(id) if id == 3175 then PING = PING + 1 end end
local OVER = false
F.IsMouseOver = function() return OVER end
local MOVED = 0
F.StartMoving = function() MOVED = MOVED + 1 end

for _, k in ipairs({ "arrowSound", "arrowLock" }) do check(ns.ConfortRow(k) ~= nil and ns.ConfortRow(k).parent == "arrow", "réglage " .. k .. " sous la flèche") end
check(ns.ConfortRow("arrowAlpha") ~= nil and ns.ConfortRow("arrowAlpha").owner == "arrow", "choix d'opacité à côté de la flèche")
check(ns:Confort("arrowAlpha") == "100" and ns:Confort("arrowLock") == false and ns:Confort("arrowSound") == true, "au départ : opaque, libre, son allumé")
ns:SetConfort("arrow", true)
standAt(1411, 50, 50)
ns.GoTo(1411, 50, 30, "Le forgeron")
local win = read(); tick(1)
-- 1) Opacité : celle choisie ; sous la souris, toujours opaque ; en combat, jamais plus que discrète
check(win._alpha == 1, "opaque au départ", win._alpha)
ns:SetConfort("arrowAlpha", "60"); win = read(); tick(1)
check(math.abs(win._alpha - 0.6) < 1e-9, "60 %", win._alpha)
OVER = true; tick(1); check(win._alpha == 1, "sous la souris : opaque", win._alpha); OVER = false
COMBAT = true; tick(1); check(math.abs(win._alpha - 0.45) < 1e-9, "en combat : discrète", win._alpha)
ns:SetConfort("arrowAlpha", "40"); win = read(); tick(1); check(math.abs(win._alpha - 0.4) < 1e-9, "en combat, déjà plus pâle : elle le reste", win._alpha)
COMBAT = false; ns:SetConfort("arrowAlpha", "100"); win = read()
-- 2) Verrouillée : elle ne se déplace plus, et l'infobulle ne propose plus de la glisser
win:GetScript("OnDragStart")(win); check(MOVED == 1, "libre : elle se déplace")
win:GetScript("OnEnter")(win); check(table.concat(TIP, "|"):find("Glisser"), "infobulle : glisser")
ns:SetConfort("arrowLock", true); win = read()
win:GetScript("OnDragStart")(win); check(MOVED == 1, "verrouillée : elle ne bouge plus", MOVED)
win:GetScript("OnEnter")(win); check(not table.concat(TIP, "|"):find("Glisser"), "infobulle : plus de « glisser »")
ns:SetConfort("arrowLock", false)
-- 3) Son à l'arrivée : une fois, pas à chaque image ; de nouveau après être reparti
standAt(1411, 50, 30.05); win = read(); tick(1)
check(txt(win.dist) == "Tu y es" and PING == 1, "arrivé : un son", PING)
tick(1); tick(1); check(PING == 1, "… une seule fois", PING)
standAt(1411, 50, 30.4); tick(1); standAt(1411, 50, 30.05); tick(1)
check(PING == 1, "un pas de côté ne le rejoue pas", PING)
standAt(1411, 50, 40); tick(1); standAt(1411, 50, 30.05); tick(1)
check(PING == 2, "reparti puis revenu : il sonne de nouveau", PING)
ns:SetConfort("arrowSound", false); win = read()
standAt(1411, 50, 40); tick(1); standAt(1411, 50, 30.05); tick(1)
check(PING == 2, "son coupé : silence", PING)
ns:SetConfort("arrowSound", true)
-- 4) Aucun chemin connu d'ici (autre continent, trajets coupés) : « Rejoins … » au lieu de disparaître
ns:SetConfort("arrowTravel", false)
standAt(1411, 50, 50)
ns.GoTo(1420, 60, 60, "Brill")
local t, leg, plan, lost
win, t, leg, plan, lost = read()
check(win:IsShown() and lost and not leg, "pas de chemin : la flèche reste", tostring(lost))
check(txt(win.dist) == "Rejoins " .. MAPS[1420][8] and txt(win.name) == "Brill" and not win.tex:IsShown(), "« Rejoins <zone> », sans pointe", txt(win.dist))
tick(1); check(win._alpha == 1, "bien visible")
-- (on réessaie toutes les cinq secondes : dès qu'un chemin existe, la flèche reprend)
ns:SetConfort("arrowTravel", true); A.forget()
NOW = NOW + 6; A.step(win, 6)
win, t, leg, plan, lost = A.get()
check(leg and not lost and win:IsShown(), "chemin retrouvé : la flèche reprend", tostring(lost))
-- 5) En donjon : toujours rien
INSTANCE = true; win, t = read(); check(not win:IsShown(), "en donjon : cachée"); INSTANCE = false

print(fails == 0 and "CONFORTS DE LA FLÈCHE : OK" or (fails .. " échec(s)"))
if fails > 0 then error(fails .. " échec(s)") end
