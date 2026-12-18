-- Objectifs des quêtes du journal sur la carte du monde (18/12/2026, QuetesCarte.lua) : zones des monstres à tuer, des
-- porteurs d'objets et des objets à ramasser, seulement pour les objectifs pas finis des quêtes du journal.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 10, faction = "Horde", name = "Drakotan" }
NEW_PLAYER = true
local MAP = 1411 -- Durotar
local LOG = { { questID = 788, title = "Cortège de cendres" }, { questID = 786, title = "Menace" } }
local OBJ = {
  [788] = { { type = "monster", text = "Tigre tué : 2/5", finished = false } },
  [786] = { { type = "object", text = "Tente brûlée : 3/3", finished = true } },
}
local WATCHED = { [788] = 0 }
C_QuestLog = C_QuestLog or {}
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.GetQuestObjectives = function(q) return OBJ[q] end
C_QuestLog.IsComplete = function() return false end
C_QuestLog.GetQuestWatchType = function(q) return WATCHED[q] end
local child = CreateFrame("Frame")
child.GetWidth = function() return 1000 end
child.GetHeight = function() return 660 end
WorldMapFrame = CreateFrame("Frame")
WorldMapFrame.ScrollContainer = { Child = child }
WorldMapFrame.GetMapID = function() return MAP end
WorldMapFrame.GetCanvasScale = function() return 1 end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function shownPins() local n = 0 for _, p in ipairs(ns._QuestAreasPins) do if p._shown then n = n + 1 end end return n end

check("coupé au départ", ns:ConfortOn("questAreas") == false)
WorldMapFrame:Show(); ns._QuestAreasDraw()
check("coupé : rien sur la carte", shownPins() == 0)
ns:SetConfort("questAreas", true); RunTimers()
local areas = ns.QuestAreas(MAP)
check("zones de la quête du journal", #areas > 0, #areas)
local kinds, quests = {}, {}
for _, a in ipairs(areas) do kinds[a.kind] = true; quests[a.quest] = true end
check("monstres à tuer seulement (l'objectif fini de l'autre quête n'est pas montré)", kinds.m and not kinds.o and quests["Cortège de cendres"] and not quests.Menace)
check("dessinées sur la carte", shownPins() == #areas, shownPins())
check("survol : la quête et l'objectif", ns._QuestAreasPins[1].under and ns._QuestAreasPins[1].under[1].text == "Tigre tué : 2/5")
-- Objectif fini : la zone disparaît
OBJ[788][1].finished = true; ns._QuestAreasDraw()
check("objectif fini : plus de zone", shownPins() == 0)
OBJ[788][1].finished = false
-- Seulement les quêtes suivies
WATCHED[788] = nil; ns:SetConfort("questAreasTracked", true); RunTimers()
check("quête pas suivie : cachée", #ns.QuestAreas(MAP) == 0)
WATCHED[788] = 0; check("quête suivie : montrée", #ns.QuestAreas(MAP) > 0)
-- Autre carte : rien de cette quête
MAP = 1412; check("autre carte : rien", #ns.QuestAreas(MAP) == 0)
print(fails == 0 and "OK objectifs sur la carte" or ("ÉCHEC " .. fails))
if fails > 0 then os.exit(1) end
