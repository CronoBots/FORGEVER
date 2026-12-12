-- Lot A1 (revue OneForAll, 12/12/2026) : quêtes de donjon manquées, quêtes de métier, quêtes pas encore dans Forever,
-- « Carte » et « Journal » à chaque étape d'une suite, objets reçus en plus, objet qui commence la quête, récompenses
-- des étapes suivantes
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
UnitFactionGroup = function() return "Horde", "Horde" end

-- Journal et quêtes rendues
local LOGLIST, DONE = {}, {}
C_QuestLog = C_QuestLog or {}
C_QuestLog.GetNumQuestLogEntries = function() return #LOGLIST end
C_QuestLog.GetInfo = function(i) return LOGLIST[i] and { questID = LOGLIST[i], title = "q" .. LOGLIST[i], isHeader = false, isHidden = false } or nil end
C_QuestLog.GetAllCompletedQuestIDs = function() local t = { 1 } for id in pairs(DONE) do t[#t + 1] = id end return t end
C_QuestLog.IsQuestFlaggedCompleted = function(q) return DONE[q] == true end
C_QuestLog.GetLogIndexForQuestID = function(q) for i, id in ipairs(LOGLIST) do if id == q then return i end end end
C_QuestLog.GetQuestObjectives = function() return {} end
C_QuestLog.GetMaxNumQuestsCanAccept = function() return 25 end
local SELECTED, OPENED, PIN
C_QuestLog.SetSelectedQuest = function(q) SELECTED = q end
C_Map.OpenWorldMap = function(m) OPENED = m end
local realGoTo = ns.GoTo
ns.GoTo = function(map, x, y, label, open) PIN = { map = map, x = x, y = y, label = label, open = open }; return true end
local function relog() if ns._QuestLib then ns._QuestLib.refresh() end end

ns:ShowHub("home")
local hub = WFOHubFrame
local v
local function show(zid, qid)
  relog()
  hub.instSel = zid; hub.instTab = "quests"; hub.instQuest = qid; hub.bossOff = 0; ns:ShowHub("instances")
  v = hub.instView
  return clean(v.qinfo._text)
end
local function rowOf(qid)
  for _, r in ipairs(v.questRows) do if r._shown and r.x and r.x.qid == qid then return r end end
  -- (plus bas dans la liste : on fait défiler)
  for off = 5, 60, 5 do
    hub.bossOff = off; ns:ShowHub("instances")
    for _, r in ipairs(v.questRows) do if r._shown and r.x and r.x.qid == qid then return r end end
  end
end

-- Manquée : « Problèmes dans les profondeurs » ne se prend plus une fois « L'Essence d'Aku'Mai » prise
LOGLIST = { 6563 }
local prep = (relog() or true) and ns:DungeonPrep(719)
local missed
for _, x in ipairs(prep.missed) do if x.qid == 6562 then missed = x end end
check("BFD : « Problèmes dans les profondeurs » manquée", missed and missed.missedBy == 6563)
show(719, 6562)
local r = rowOf(6562)
check("… dans la partie « Manquées »", r and r.part[1] == "missed", r and r.part[1])
check("… « prise à la place »", r and clean(r.sub._text):find("prise à la place", 1, true) ~= nil, r and clean(r.sub._text))
hub.instQuest = 6562; hub.bossOff = 0; ns:ShowHub("instances")
check("… le bandeau : Plus possible", clean(v.banner.sub._text):find("Plus possible", 1, true) ~= nil, clean(v.banner.sub._text))
LOGLIST = {}; DONE[6563] = true
prep = (relog() or true) and ns:DungeonPrep(719)
missed = nil
for _, x in ipairs(prep.missed) do if x.qid == 6562 then missed = x end end
check("… ou « faite à la place » (rendue)", missed ~= nil)
DONE[6563] = nil

-- Quête de métier : Le Calice spectral (Minage 230)
GetProfessions = function() return 1 end
GetProfessionInfo = function() return "Minage", 136248, 150, 300, 0, 0, 186 end
local need = ns.QuestProfNeed(4083)
check("Calice spectral : Minage 230, tu es à 150", need and need.line == 186 and need.rank == 230 and need.have == 150 and not need.ok)
prep = (relog() or true) and ns:DungeonPrep(1584)
local later
for _, x in ipairs(prep.later) do if x.qid == 4083 then later = x end end
check("… dans « Plus tard », pour le métier", later and later.why == "prof")
show(1584, 4083)
r = rowOf(4083)
check("… la ligne : « Demande Minage 230 (tu es à 150) »", r and clean(r.sub._text) == "Demande Minage 230 (tu es à 150)", r and clean(r.sub._text))
hub.instQuest = 4083; ns:ShowHub("instances")
check("… la fiche : la ligne Métier", clean(v.qinfo._text):find("Métier  Demande Minage 230", 1, true) ~= nil, clean(v.qinfo._text))
GetProfessionInfo = function() return "Minage", 136248, 240, 300, 0, 0, 186 end
need = ns.QuestProfNeed(4083)
check("… à 240 : bon", need.ok)
GetProfessions = function() return nil end
need = ns.QuestProfNeed(4083)
check("… sans le métier : pas bon, rien d'appris", need.have == nil and not need.ok and need.name == "Minage")
show(1584, 4083)
r = rowOf(4083)
check("… la ligne : « Demande le métier Minage 230 »", r and clean(r.sub._text) == "Demande le métier Minage 230", r and clean(r.sub._text))

-- Pas encore dans WoW Forever : Les ordres de Blackhand (Pic Rochenoire)
prep = (relog() or true) and ns:DungeonPrep(1583)
local gone
for _, x in ipairs(prep.gone) do if x.qid == 7761 then gone = x end end
check("Les ordres de Blackhand : pas encore dans Forever", gone ~= nil)
show(1583, 7761)
r = rowOf(7761)
check("… dans sa partie, « Pas encore dans le jeu »", r and r.part[1] == "gone" and clean(r.sub._text) == "Pas encore dans le jeu", r and r.part[1])

-- Suite de quêtes : Vivian Lagrave (étape 1 sur 2), « Carte » et « Journal » à chaque étape, récompenses de la suite
local info = show(1584, 4133)
local rows = {}
for _, cr in ipairs(v.chainRows) do if cr._shown then rows[#rows + 1] = cr end end
check("Vivian Lagrave : une ligne par étape de la suite", #rows == 2, #rows)
check("… la première marquée « ► »", rows[1] and rows[1].name._text:find("►", 1, true) ~= nil)
local withMap = 0
for _, cr in ipairs(rows) do if cr.map._shown then withMap = withMap + 1 end end
check("… « Carte » sur les étapes dont on connaît le donneur", withMap >= 1, withMap)
for _, cr in ipairs(rows) do
  if cr.map._shown then cr.map:GetScript("OnClick")(cr.map); break end
end
check("… « Carte » pose un repère et ouvre la carte", PIN and PIN.open == true and PIN.map ~= nil)
check("… « Journal » caché : pas dans ton journal", not rows[2].log._shown)
LOGLIST = { 4134 }
show(1584, 4133)
rows = {}
for _, cr in ipairs(v.chainRows) do if cr._shown then rows[#rows + 1] = cr end end
check("étape 2 dans ton journal : « Journal »", rows[2] and rows[2].log._shown and rows[2].log.qid == 4134)
rows[2].log:GetScript("OnClick")(rows[2].log)
check("… la choisit dans ton journal et ouvre la carte", SELECTED == 4134)
LOGLIST = {}
show(1584, 4133)
check("« Plus loin dans la suite » : la récompense de l'étape 2", v.nextHead and v.nextHead._shown)
local fromStep = false
for _, c in ipairs(v.loot) do if c._shown and clean(c.sub._text):find("«", 1, true) then fromStep = true end end
check("… chaque case dit de quelle étape", fromStep)

-- Objets reçus en plus : Vivian Lagrave, 2e étape (potions)
info = show(1584, 4134)
check("Tu reçois aussi : les objets en plus de la récompense", info:find("Tu reçois aussi", 1, true) ~= nil, info)

-- Objet qui commence une quête : Allégeance aux Anciens Dieux (Note humide)
local found = false
for _, q in ipairs(ns:InstanceQuests(719)) do if q.qid == 6564 then found = true end end
if found then
  info = show(719, 6564)
  check("Allégeance aux Anciens Dieux : « Commence avec » l'objet, et où le trouver", info:find("Commence avec", 1, true) ~= nil and info:find("prêtresses", 1, true) ~= nil, info)
else print("(6564 absente de la liste de BFD : objet de départ vérifié par les données)") end
check("données : objet de départ de la quête 6564 = 16790", ns.INST_QUEST_EXTRA[6564].start[1] == 16790)

ns.GoTo = realGoTo
print(fails == 0 and "TOUT EST BON" or (fails .. " échec(s)"))
