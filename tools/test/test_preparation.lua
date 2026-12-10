-- Préparer un donjon : quêtes à prendre avant d'entrer, la plus proche d'abord, première étape d'une suite, repère sur la
-- carte, « Me guider », quêtes enlevées puis remises, niveau trop bas, page et menu
dofile("tools/test/wowmock.lua")
PLAYER = { class = "WARRIOR", level = 18, faction = "Horde", name = "Drakotan" }
CLOCK = 1000
function GetTime() return CLOCK end
local ON, DONE = {}, {}
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] or false end
C_QuestLog.IsOnQuest = function(id) return ON[id] or false end
C_QuestLog.GetLogIndexForQuestID = function(id) return ON[id] and 1 or nil end
C_QuestLog.GetNumQuestLogEntries = function() local n = 0; for _ in pairs(ON) do n = n + 1 end return n end
C_QuestLog.GetInfo = function(i) local n = 0; for id in pairs(ON) do n = n + 1; if n == i then return { questID = id, title = "Quête " .. id, isHeader = false } end end end
C_QuestLog.GetAllCompletedQuestIDs = function() local t = {}; for id in pairs(DONE) do t[#t + 1] = id end return t end
C_QuestLog.IsComplete = function() return false end
function UnitRace() return "Orc", "Orc", 2 end
function CreateVector2D(x, y) return { x = x, y = y } end
-- Chaque carte : un carré de 1000 m ; 1411, 1413, 1454… sur le continent 1, les autres sur le 0
local HERE = { map = 1411, x = 0.5, y = 0.5 }
C_Map = C_Map or {}
C_Map.GetBestMapForUnit = function() return HERE.map end
C_Map.GetPlayerMapPosition = function() return { x = HERE.x, y = HERE.y } end
C_Map.GetWorldPosFromMapPos = function(map, v) local k = (map >= 1411 and map <= 1414 or map >= 1438) and 1 or 0; return k, { x = (map - 1411) * 5000 + v.x * 1000, y = v.y * 1000 } end
C_Map.GetMapInfo = function(map) return { name = "Zone " .. map, mapID = map, mapType = 3 } end
local PIN, OPENED
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m = m, x = x, y = y } end }
C_Map.SetUserWaypoint = function(p) PIN = p end
C_Map.OpenWorldMap = function(m) OPENED = m end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
local function chat(text) for _, m in ipairs(CHAT) do if tostring(m):find(text, 1, true) then return true end end return false end

-- Tous les donjons, à tous les niveaux : aucune erreur, et chaque quête rangée une fois
local zids, placed, lost = {}, 0, 0
for z in pairs(ns:InstanceIndex()) do zids[#zids + 1] = z end
table.sort(zids)
local okAll, errAll = true, nil
for _, lvl in ipairs({ 10, 18, 30, 45, 60 }) do
  PLAYER.level = lvl
  for _, z in ipairs(zids) do
    local ok, r = pcall(ns.DungeonPrep, ns, z)
    if not ok then okAll, errAll = false, r break end
    local n = r.done + #r.hidden + #r.log + #r.later + #r.lost + #r.inside + #r.take
    for _, k in ipairs({ "take", "lost", "inside" }) do for _, x in ipairs(r[k]) do if x.also then n = n + #x.also end end end
    if n ~= r.total then okAll, errAll = false, z .. " niveau " .. lvl .. " : " .. n .. " / " .. r.total end
    if lvl == 60 then placed = placed + #r.take; lost = lost + #r.lost end
  end
end
check("tous les donjons : aucune quête perdue ni comptée deux fois", okAll, errAll)
check("des quêtes placées sur la carte (" .. placed .. " placées, " .. lost .. " sans place)", placed > 100)

-- Donjon qui a le plus de quêtes à prendre au niveau 60
PLAYER.level = 60
local zid, r
for _, z in ipairs(zids) do local x = ns:DungeonPrep(z); if ns:InstanceOpen(z) and (not r or #x.take > #r.take) then zid, r = z, x end end
check("donjon choisi pour l'essai : " .. tostring(ns.InstanceName(zid)), r and #r.take >= 3, r and #r.take)
local first = r.take[1]
local nearest = true
for _, x in ipairs(r.take) do if x.at.d and first.at.d and x.at.d < first.at.d - 0.01 then nearest = false end end
check("la plus proche d'abord", nearest)
-- Placé à côté de la dernière : elle passe devant
local far = r.take[#r.take]
HERE = { map = far.at.map, x = far.at.x / 100, y = far.at.y / 100 }
local r2 = ns:DungeonPrep(zid)
check("je me déplace : l'ordre suit", r2.take[1].at.d and r2.take[1].at.d < 1 and r2.take[1].at.map == far.at.map, r2.take[1].at.d)

-- Prise : elle passe dans le journal ; rendue : comptée
first = r2.take[1]
ON[first.step] = true
local r3 = ns:DungeonPrep(zid)
local inLog; for _, x in ipairs(r3.log) do if x.qid == first.qid then inLog = true end end
check("quête prise : dans le journal, plus à prendre", inLog and #r3.take < #r2.take + 1 and r3.take[1] and r3.take[1].step ~= first.step)
ON[first.step] = nil
-- Suite : la première étape est proposée, avec ce à quoi elle mène
local chained
for _, z in ipairs(zids) do for _, x in ipairs(ns:DungeonPrep(z).take) do if x.stepName and x.left > 1 then chained = chained or x end end end
check("suite de quêtes : la première étape, et ce à quoi elle mène", chained and chained.step ~= chained.qid and ns._QuestLib.available(ns._QuestLib.questInfo(chained.step), true), chained and chained.name)
-- Enlever, remettre
ns:PrepHide(first.qid, true); local h = ns:DungeonPrep(zid); check("enlevée de la liste", #h.hidden == 1 and h.hidden[1].qid == first.qid)
ns:PrepHide(first.qid, false); check("remise", #ns:DungeonPrep(zid).hidden == 0)
-- Niveau trop bas
PLAYER.level = 5; local low = ns:DungeonPrep(zid); check("niveau 5 : plus tard, rien à prendre", #low.take == 0 and #low.later > 0); PLAYER.level = 60

-- Page
ns:ShowHub("prep"); RunTimers()
local hub = WFOHubFrame
check("page ouverte, un donjon proposé", hub.page == "prep" and hub.prepSel and hub.pageTitle._text == "Préparer un donjon", hub.free._text)
hub.prepSel = zid; ns:ShowHub("prep"); RunTimers()
local row; for _, x in ipairs(hub.rows) do if x._shown and x.data and x.data.right == "Carte" and not row then row = x end end
check("une ligne avec sa carte", row ~= nil)
PIN, OPENED = nil, nil
if row then row._scripts.OnClick(row, "LeftButton"); check("clic : repère posé, carte ouverte", PIN and OPENED == PIN.m, tostring(OPENED)) end
if row then
  local key = row.data.key
  row._scripts.OnClick(row, "RightButton")
  local back; for _, x in ipairs(hub.rows) do if x._shown and x.data and x.data.key == key then back = x end end
  check("clic droit : enlevée, en bas de page", back and tostring(back.data.sub):find("remettre", 1, true), back and back.data.sub)
  if back then back._scripts.OnClick(back, "LeftButton"); check("clic : remise", #ns:DungeonPrep(zid).hidden == 0) end
end
-- « Me guider » : repère sur la première, puis seul sur la suivante quand elle est prise
CHAT = {}; PIN = nil
ns:PrepGuide(zid, true)
local g = ns:DungeonPrep(zid).take[1]
check("me guider : la plus proche, annoncée", PIN and PIN.m == g.at.map and chat("Quête suivante"))
CHAT = {}; ns:PrepHide(g.qid, true); local g0 = ns:DungeonPrep(zid).take[1]
check("la quête guidée est enlevée de la liste : le repère passe à une autre", g0 and (g0.step == g.step or chat("« " .. (g0.stepName or g0.name) .. " »")), table.concat(CHAT, " / "))
ns:PrepHide(g.qid, false); g = ns:DungeonPrep(zid).take[1]
ON[g.step] = true; PIN = nil; CHAT = {}; FireEvent("QUEST_ACCEPTED", g.step); RunTimers(); RunTimers()
local g2 = ns:DungeonPrep(zid).take[1]
check("prise : le repère passe à la suivante, sans ouvrir la carte", g2 and g2.step ~= g.step and PIN and chat("Quête suivante"))
for i = 1, 40 do local x = ns:DungeonPrep(zid).take[1]; if not x then break end; ON[x.step] = true end
CHAT = {}; FireEvent("QUEST_ACCEPTED", 1); RunTimers(); RunTimers()
-- La suite d'une quête déjà prise : le guide ne dit pas que tout est pris, il attend qu'elle soit rendue
check("étape dans le journal : dite, le guide reste là", ns:PrepGuiding() == zid and chat("finis d'abord") and not chat("sont prises"), table.concat(CHAT, " / "))
CHAT = {}; FireEvent("QUEST_ACCEPTED", 1); RunTimers(); RunTimers(); check("sans le répéter", #CHAT == 0)
for i = 1, 5 do local r5 = ns:DungeonPrep(zid); for _, k in ipairs({ "lost", "inside" }) do for _, x in ipairs(r5[k]) do ON[x.step] = true end end end
hub.prepSel = zid; ns:ShowHub("prep"); check("page : finir d'abord cette étape", tostring(hub.rows[1].data and hub.rows[1].data.title):find("Finis d'abord", 1, true), hub.rows[1].data and hub.rows[1].data.title)
local resumed
for _ = 1, 60 do
  local r6, moved = ns:DungeonPrep(zid), false
  for _, x in ipairs(r6.log) do if x.onStep then ON[x.step] = nil; DONE[x.step] = true; moved = true end end
  for _, k in ipairs({ "take", "lost", "inside" }) do for _, x in ipairs(r6[k]) do if not (resumed == nil and k == "take") then ON[x.step] = true; moved = true end end end
  CHAT = {}; ns:InvalidateCaches(); FireEvent("QUEST_TURNED_IN", 1); RunTimers(); RunTimers()
  if resumed == nil then resumed = chat("Quête suivante") end
  if not moved then break end
end
check("étape rendue : le guide reprend", resumed)
check("tout pris : guidage fini", ns:PrepGuiding() == false)
ns:ShowHub("prep"); check("page : « Tout est pris »", hub.rows[1].data and tostring(hub.rows[1].data.title):find("Tout est pris", 1, true), hub.rows[1].data and hub.rows[1].data.title)
-- Depuis la fiche du donjon
ns:ShowHub("instances"); hub.instSel = zid; hub.instTab = "boss"; ns:ShowHub("instances")
local btn; for _, b in ipairs(hub.toolButtons) do if b._shown and tostring(b.text and b.text._text):find("Préparer", 1, true) then btn = b end end
check("bouton « Préparer » sur la fiche du donjon", btn ~= nil)
if btn then hub.prepSel = false; btn._scripts.OnClick(btn); check("ouvre ce donjon", hub.page == "prep" and hub.prepSel == zid) end
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
