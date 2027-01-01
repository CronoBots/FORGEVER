-- Lot A1 (revue OneForAll, 12/12/2026) : préparation d'un donjon — repère sur l'objectif d'une quête en cours (page et
-- « Me guider »), petite fenêtre qui suit la préparation (réglage coupé au départ), « Tout remettre »
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
UnitFactionGroup = function() return "Horde", "Horde" end

local LOGLIST, DONE = {}, {}
C_QuestLog = C_QuestLog or {}
C_QuestLog.GetNumQuestLogEntries = function() return #LOGLIST end
C_QuestLog.GetInfo = function(i) return LOGLIST[i] and { questID = LOGLIST[i], title = "q" .. LOGLIST[i], isHeader = false, isHidden = false } or nil end
C_QuestLog.GetAllCompletedQuestIDs = function() local t = { 1 } for id in pairs(DONE) do t[#t + 1] = id end return t end
C_QuestLog.IsQuestFlaggedCompleted = function(q) return DONE[q] == true end
C_QuestLog.GetLogIndexForQuestID = function(q) for i, id in ipairs(LOGLIST) do if id == q then return i end end end
C_QuestLog.GetQuestObjectives = function(q)
  if q == 6563 then return { { type = "item", text = "Saphir d'Aku'Mai : 7/20", finished = false } } end
  return {}
end
C_QuestLog.GetMaxNumQuestsCanAccept = function() return 25 end
local PINS = {}
local realGoTo = ns.GoTo
ns.GoTo = function(map, x, y, label, open) PINS[#PINS + 1] = { map = map, x = x, y = y, label = label, open = open }; return true end
local notices = {}
local realNotice = ns.Notice
ns.Notice = function(m) notices[#notices + 1] = m end
local function relog() if ns._QuestLib then ns._QuestLib.refresh() end end

-- Objectif d'une quête du journal : lieu connu (QuestieDB)
LOGLIST = { 6563 }; relog()
local spot = ns.QuestObjectiveSpot(6563)
check("L'Essence d'Aku'Mai : un lieu pour l'objectif pas fini", spot and spot.map and spot.x and spot.y and spot.text == "Saphir d'Aku'Mai : 7/20",
  spot and (tostring(spot.map) .. " " .. tostring(spot.text)))
check("quête sans lieu connu : rien", ns.QuestObjectiveSpot(999999) == nil)

-- Page : bouton « Objectif » sur la quête du journal
ns:ShowHub("home")
local hub = WFOHubFrame
hub.instSel = 719; hub.instTab = "quests"; hub.instQuest = 6563; ns:ShowHub("instances")
local v = hub.instView
check("bandeau : « Objectif »", v.objective and v.objective._shown and v.objective.spot)
v.objective:GetScript("OnClick")(v.objective)
local p = PINS[#PINS]
check("… pose un repère sur l'objectif et ouvre la carte", p and p.map == spot.map and p.open == true)

-- « Me guider » : rien à prendre, une étape à finir dans ton journal → repère sur son objectif
-- (Stratholme : la quête 6135 dans le journal, elle mène à la quête 6163 du donjon ; son lieu est donné ici)
LOGLIST = { 6135 }; relog()
local realSpot = ns.QuestObjectiveSpot
ns.QuestObjectiveSpot = function(id) if id == 6135 then return { map = 1440, x = 11.6, y = 34.3 } end return realSpot(id) end
local r = ns:DungeonPrep(2017)
for _ = 1, 10 do -- (les autres quêtes à prendre : enlevées de la liste, jusqu'à ce qu'il n'en reste plus)
  if #r.take + #r.lost == 0 then break end
  for _, x in ipairs(r.take) do ns:PrepHide(x.qid, true) end
  for _, x in ipairs(r.lost) do ns:PrepHide(x.qid, true) end
  r = ns:DungeonPrep(2017)
end
local before = #PINS
ns:PrepGuide(2017, false)
r = ns:DungeonPrep(2017)
local onStep = false
for _, x in ipairs(r.log) do if x.onStep then onStep = true end end
if #r.take == 0 and onStep then
  check("guide : repère posé sur l'objectif de l'étape en cours", #PINS > before and PINS[#PINS].map == 1440)
  check("… et il le dit", notices[#notices] and notices[#notices]:find("Repère posé sur son objectif", 1, true) ~= nil, notices[#notices])
else
  check("guide : une étape en cours et rien à prendre", false, #r.take .. " à prendre")
end
ns:PrepGuide(false)
ns:PrepReset()
ns.QuestObjectiveSpot = realSpot

-- Petite fenêtre : coupée au départ ; allumée, elle suit « Me guider »
LOGLIST = {}; DONE = {}; relog()
check("réglage « Petite fenêtre de préparation » coupé au départ, dans les nouveautés", ns:Confort("prepWindow") == false and (function()
  for _, k in ipairs(ns.NEW_FEATURES) do if k == "prepWindow" then return true end end end)())
ns:PrepGuide(719, false)
check("réglage coupé : pas de fenêtre", not (ns._PrepWindow() and ns._PrepWindow():IsShown()))
ns:PrepGuide(false)
ns:SetConfort("prepWindow", true)
IsInInstance = function() return false end
ns:PrepGuide(719, false)
local win = ns._PrepWindow()
check("allumé : la fenêtre s'ouvre avec le guide", win and win:IsShown())
ns:SetConfort("prepWindow", false); check("coupé fenêtre ouverte : elle se ferme tout de suite", not win:IsShown())
ns:SetConfort("prepWindow", true); ns:PrepGuide(false); ns:PrepGuide(719, false); check("rallumé : le guide la rouvre", win:IsShown())
check("… son titre : le donjon", win and clean(win.title._text):find("Préparation", 1, true) ~= nil, win and win.title._text)
local shown = {}
for _, rr in ipairs(win and win.rows or {}) do if rr._shown and rr.x then shown[#shown + 1] = rr end end
check("… les quêtes à prendre", #shown > 0, #shown)
if shown[1] then
  local n = #PINS
  shown[1]:GetScript("OnClick")(shown[1], "LeftButton")
  check("clic sur une ligne : un repère", #PINS == n + 1 or not shown[1].x.at)
  local qid = shown[1].x.qid
  shown[1]:GetScript("OnClick")(shown[1], "RightButton")
  local hidden = ((ns.db.prepHide or {})[ns.charKey] or {})[qid]
  check("clic droit : enlevée de la liste", hidden == true)
  -- « Tout remettre » (page du donjon)
  ns:PrepGuide(false)
  hub.instSel = 719; hub.instTab = "quests"; hub.instQuest = false; hub.bossOff = 0; ns:ShowHub("instances")
  local reset
  for off = 0, 40, 4 do
    hub.bossOff = off; ns:ShowHub("instances")
    for _, rr in ipairs(v.questRows) do if rr._shown and not rr.x and rr.reset and rr.reset._shown then reset = rr.reset end end
    if reset then break end
  end
  check("page : « Tout remettre » sur le titre des quêtes enlevées", reset ~= nil)
  if reset then
    reset:GetScript("OnClick")(reset)
    check("… elles reviennent", not (((ns.db.prepHide or {})[ns.charKey] or {})[qid]))
  end
end
-- En entrant dans le donjon, elle se ferme
ns:PrepGuide(719, false)
IsInInstance = function() return true, "party" end
win:GetScript("OnShow")(win)
FireEvent("ZONE_CHANGED_NEW_AREA")
check("en entrant dans le donjon : fermée", not win:IsShown())
IsInInstance = function() return false end
ns:PrepGuide(false)

ns.GoTo, ns.Notice = realGoTo, realNotice
print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
