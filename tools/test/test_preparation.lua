-- Quêtes d'un donjon : celles à prendre avant d'entrer, la plus proche d'abord, première étape d'une suite, repère sur la
-- carte, « Suivre », quêtes enlevées puis remises, niveau trop bas, page et menu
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
local function chat(text) for _, m in ipairs(SCREEN) do if tostring(m):find(text, 1, true) then return true end end return false end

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

-- Page : dans la fiche du donjon, sous « Quêtes » (demandé le 10/12/2026 : « on ne sait même pas de quoi on parle »)
local hub, v
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function fiche(q) ns:ShowHub("instances"); hub = WFOHubFrame; hub.instSel, hub.instTab, hub.instQuest, hub.bossOff = zid, "quests", q or false, 0; ns:ShowHub("instances"); RunTimers(); v = hub.instView end
local function rowOf(qid) for _, x in ipairs(v.questRows) do if x._shown and x.x and x.x.qid == qid then return x end end end
local function headOf(part) for _, x in ipairs(v.questRows) do if x._shown and x.x == false and x.part[1] == part then return x end end end
fiche()
check("le nom du donjon en titre", hub.page == "instances" and hub.pageTitle._text == ns.InstanceName(zid), hub.pageTitle._text)
check("une phrase dit quoi faire", clean(hub.pageSub._text):find("Avant d'entrer, va chercher ces", 1, true), hub.pageSub._text)
local take = ns:DungeonPrep(zid).take
check("à prendre d'abord, la plus proche choisie", headOf("take") and v.questRows[2].x.qid == take[1].qid and v.questRows[2].sel)
check("chaque ligne dit où et chez qui", clean(v.questRows[2].sub._text):find(ns.UiMapName(take[1].at.map), 1, true), v.questRows[2].sub._text)
check("le détail dit où la prendre", clean(v.qinfo._text):find("^Où la prendre"), v.qinfo._text)
-- Toutes les quêtes du donjon sont dans la liste, une seule fois
do
  local seen, dup, n = {}, false, 0
  for off = 0, 80 do
    hub.bossOff = off; ns:ShowHub("instances")
    for _, x in ipairs(v.questRows) do if x._shown and x.x then seen[x.x.qid] = true end end
  end
  for _, q in ipairs(ns:InstanceQuests(zid)) do n = n + 1; if not seen[q.qid] then dup = q.name end end
  check("les " .. n .. " quêtes du donjon sont toutes là", not dup, dup)
  hub.bossOff = 0; ns:ShowHub("instances")
end
PIN, OPENED = nil, nil
check("bouton « Voir sur la carte »", v.go._shown and v.go.text._text == "Voir sur la carte")
v.go._scripts.OnClick(v.go); check("clic : repère posé, carte ouverte", PIN and OPENED == PIN.m and PIN.m == take[1].at.map, tostring(OPENED))
local second = rowOf(take[2].qid); second._scripts.OnClick(second, "LeftButton")
check("clic sur une autre quête : son détail", hub.instQuest == take[2].qid and v.banner.name._text == (take[2].stepName or take[2].name), v.banner.name._text)
second = rowOf(take[2].qid); second._scripts.OnClick(second, "RightButton")
check("clic droit : enlevée", #ns:DungeonPrep(zid).hidden == 1)
-- (en bas : les quêtes de l'autre camp, « Pas pour ce personnage » ; les enlevées juste avant)
local back
for off = 0, 80 do
  hub.bossOff = off; ns:ShowHub("instances")
  back = rowOf(take[2].qid)
  if back then break end
end
check("elle est dans « Enlevées de la liste »", back and back.part[1] == "hidden")
if back then back._scripts.OnClick(back, "RightButton"); check("clic droit : remise", #ns:DungeonPrep(zid).hidden == 0) end
-- « Suivre » depuis l'onglet des quêtes (02/01/2027) : un seul bouton ; les quêtes à prendre l'une après l'autre, puis l'entrée
do
  local G = ns.Goals
  local function button(t) for _, b in ipairs(hub.toolButtons) do if b._shown and clean(b.text._text) == t then return b end end end
  hub.instTab = "quests"; ns:ShowHub("instances")
  check("plus de « Me guider » : un seul « Suivre »", not button("Me guider") and button("Suivre") and tostring(button("Suivre").tip):find("l'une après l'autre", 1, true))
  PIN = nil
  button("Suivre")._scripts.OnClick(button("Suivre"))
  local g, first = G.get("inst", zid), ns:DungeonPrep(zid).take[1]
  check("suivi : l'objectif est là et la flèche part vers la première quête", g and g.quests and PIN and PIN.m == first.at.map, PIN and PIN.m)
  check("… dite en tête de ses étapes", clean(G.steps(g).steps[1].text):find(first.stepName or first.name, 1, true) ~= nil, G.steps(g).steps[1].text)
  check("… et le bouton propose d'arrêter", button("Ne plus suivre") ~= nil and not button("Suivre"))
  -- Chaque quête prise mène à la suivante ; à la fin, l'entrée du donjon
  local seen, n, again = {}, 0, false
  for _ = 1, 80 do
    local r = ns:DungeonPrep(zid)
    if #r.take == 0 then
      local moved = false
      for _, x in ipairs(r.log) do if x.onStep then ON[x.step] = nil; DONE[x.step] = true; moved = true end end
      if not moved then break end
      ns:InvalidateCaches(); FireEvent("QUEST_TURNED_IN", 1); RunTimers(); RunTimers()
    else
      local t = clean(G.steps(g).steps[1].text); local hit
      for _, x in ipairs(r.take) do if t:find("« " .. (x.stepName or x.name) .. " »", 1, true) then hit = x end end
      if not hit then check("l'étape montrée est une quête à prendre", false, t) break end
      if seen[hit.step] then again = true end
      seen[hit.step] = true; n = n + 1; ON[hit.step] = true
      FireEvent("QUEST_ACCEPTED", hit.step); RunTimers(); RunTimers()
    end
  end
  local o = G.steps(g)
  check("toutes prises une fois chacune (" .. n .. ")", n > 1 and not again)
  check("puis l'entrée du donjon, et la flèche y mène", o.at and G.entrance(zid) and o.at.map == G.entrance(zid).map and PIN and PIN.m == o.at.map, o.steps[1].text)
  button = button("Ne plus suivre"); button._scripts.OnClick(button)
  check("arrêté", not G.has("inst", zid))
  for k in pairs(ON) do ON[k] = nil end; for k in pairs(DONE) do DONE[k] = nil end
  ns:InvalidateCaches(); G.forgetPrep()
  -- Objectifs coupés : la flèche seule, du même nom
  ns:SetConfort("goals", false); ns:ShowHub("instances")
  local b; for _, x in ipairs(hub.toolButtons) do if x._shown and clean(x.text._text):find("Suivre", 1, true) then b = x end end
  b._scripts.OnClick(b); check("objectifs coupés : « Suivre » guide quand même", ns:PrepGuiding() == zid); ns:PrepGuide(false)
  ns:SetConfort("goals", true)
end
-- Ouverte par la recherche : la quête demandée est choisie et visible
do
  local last; for _, q in ipairs(ns:InstanceQuests(zid)) do last = q end
  hub.instQuest, hub.instReveal, hub.bossOff = last.qid, true, 0; ns:ShowHub("instances")
  local r = rowOf(last.qid); check("quête demandée : choisie et visible", r and r.sel and hub.instReveal == false, last.name)
end
hub.instTab = "boss"; ns:ShowHub("instances")
check("boss : plus rien de la page des quêtes", not v.go._shown and not v.rewardHead._shown and not v.questRows[1]._shown)
fiche()
-- Sans les objectifs : repère sur la première, puis seul sur la suivante quand elle est prise
SCREEN = {}; PIN = nil
ns:PrepGuide(zid, true)
local g = ns:DungeonPrep(zid).take[1]
check("me guider : la plus proche, annoncée", PIN and PIN.m == g.at.map and chat("Quête suivante"))
SCREEN = {}; ns:PrepHide(g.qid, true); local g0 = ns:DungeonPrep(zid).take[1]
check("la quête guidée est enlevée de la liste : le repère passe à une autre", g0 and (g0.step == g.step or chat("« " .. (g0.stepName or g0.name) .. " »")), table.concat(SCREEN, " / "))
ns:PrepHide(g.qid, false); g = ns:DungeonPrep(zid).take[1]
ON[g.step] = true; PIN = nil; SCREEN = {}; FireEvent("QUEST_ACCEPTED", g.step); RunTimers(); RunTimers()
local g2 = ns:DungeonPrep(zid).take[1]
check("prise : le repère passe à la suivante, sans ouvrir la carte", g2 and g2.step ~= g.step and PIN and chat("Quête suivante"))
for i = 1, 40 do local x = ns:DungeonPrep(zid).take[1]; if not x then break end; ON[x.step] = true end
SCREEN = {}; FireEvent("QUEST_ACCEPTED", 1); RunTimers(); RunTimers()
-- La suite d'une quête déjà prise : le guide ne dit pas que tout est pris, il attend qu'elle soit rendue
check("étape dans le journal : dite, le guide reste là", ns:PrepGuiding() == zid and chat("finis d'abord") and not chat("sont prises"), table.concat(SCREEN, " / "))
SCREEN = {}; FireEvent("QUEST_ACCEPTED", 1); RunTimers(); RunTimers(); check("sans le répéter", #SCREEN == 0)
for i = 1, 5 do local r5 = ns:DungeonPrep(zid); for _, k in ipairs({ "lost", "inside" }) do for _, x in ipairs(r5[k]) do ON[x.step] = true end end end
fiche(); check("page : finir d'abord cette étape", clean(hub.pageSub._text):find("Finis d'abord", 1, true), hub.pageSub._text)
local resumed
for _ = 1, 60 do
  local r6, moved = ns:DungeonPrep(zid), false
  for _, x in ipairs(r6.log) do if x.onStep then ON[x.step] = nil; DONE[x.step] = true; moved = true end end
  for _, k in ipairs({ "take", "lost", "inside" }) do for _, x in ipairs(r6[k]) do if not (resumed == nil and k == "take") then ON[x.step] = true; moved = true end end end
  SCREEN = {}; ns:InvalidateCaches(); FireEvent("QUEST_TURNED_IN", 1); RunTimers(); RunTimers()
  if resumed == nil then resumed = chat("Quête suivante") end
  if not moved then break end
end
check("étape rendue : le guide reprend", resumed)
check("tout pris : guidage fini", ns:PrepGuiding() == false)
fiche(); check("page : « Tout est pris »", clean(hub.pageSub._text):find("Tout est pris", 1, true), hub.pageSub._text)
if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)"); os.exit(1) end
