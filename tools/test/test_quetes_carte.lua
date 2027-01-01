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
-- Carte d'OpenMap à l'écran (« Quêtes et lieux utiles », 26/12/2026) : la carte du jeu dessous n'est plus la zone ;
-- les zones d'objectifs de toutes les cartes où tes quêtes se passent se posent à leur place sur sa carte
do
  local plain = #ns.QuestAreas(MAP)
  ns._QuestAreasDraw()
  local zone = MAP
  local a0 = ns._QuestAreasPins[1].area
  local x0, y0, span0 = a0.x, a0.y, ns._QuestAreasPins[1].span
  OpenMapAPI = {
    IsStitched = function() return true end,
    WorldFromMap = function(m, x, y) if m == zone then return x / 2, y / 2 end end,
    MapFromWorld = function(m, u, v) return u + 1, v - 0.25 end,
    ArtTopLevel = function() return 5000 end,
    RegisterCallback = function() end,
  }
  MAP = 99999 -- (la carte hôte)
  ns._QuestAreasDraw()
  check("carte d'OpenMap : les zones de la quête sont dessinées", plain > 0 and shownPins() == plain, shownPins())
  local p = ns._QuestAreasPins[1]
  check("… à la place convertie", math.abs(p.area.x - (x0 / 2 + 1)) < 1e-6 and math.abs(p.area.y - (y0 / 2 - 0.25)) < 1e-6, p.area.x)
  check("… le rayon suit l'échelle de sa carte", span0 == 0 and p.span == 0 or math.abs(p.span - span0 / 2) < 1e-6, tostring(p.span) .. " / " .. tostring(span0))
  check("… le survol cite toujours la quête", p.under and p.under[1].text == "Tigre tué : 2/5")
  OpenMapAPI.WorldFromMap = function() error("changé") end
  check("interface d'OpenMap qui échoue : rien, pas d'erreur", pcall(ns._QuestAreasDraw) and shownPins() == 0, shownPins())
  OpenMapAPI.IsStitched = function() return false end
  ns._QuestAreasDraw()
  check("sa carte pas à l'écran, autre carte du jeu : rien", shownPins() == 0)
  OpenMapAPI = nil
  MAP = zone
  ns._QuestAreasDraw()
  check("sans OpenMap : comme avant", shownPins() == plain and math.abs(ns._QuestAreasPins[1].area.x - x0) < 1e-9)
end
-- Autre carte : rien de cette quête
MAP = 1412; check("autre carte : rien", #ns.QuestAreas(MAP) == 0)
print(fails == 0 and "OK objectifs sur la carte" or ("ÉCHEC " .. fails))
-- Étape d'une quête prise (« Sabres corrompus » : ramener le chat à Winna) : trois points, jamais un « ! » ni « À découvrir »
do
  WATCHED[4506] = 0
  local info, n, objs = C_QuestLog.GetInfo, C_QuestLog.GetNumQuestLogEntries, C_QuestLog.GetQuestObjectives
  C_QuestLog.GetNumQuestLogEntries = function() return 1 end
  C_QuestLog.GetInfo = function() return { questID = 4506, title = "Sabres corrompus" } end
  C_QuestLog.GetQuestObjectives = function() return { { type = "event", text = "Rapporter le Chat corrompu à Winna Hazzard", finished = false } } end
  local found
  for map in pairs(ns.QUEST_SPOTS) do for _, a in ipairs(ns.QuestAreas(map)) do if a.quest == "Sabres corrompus" then found = { map, a } end end end
  check("Sabres corrompus : son étape est placée à Gangrebois", found and found[1] == 1448 and found[2].kind == "e", found and found[1])
  local src = io.open("FORGEVER_Quetes/QuetesCarte.lua", "rb"):read("a")
  check("trois points de quête en cours, pas le « ! »", src:find('"quest-in-progress-icon-yellow"', 1, true) and not src:find("Crosshair_Quest_32", 1, true) and not src:find('"À découvrir" }', 1, true))
  -- Le panier encore dans les sacs : le puits de lune d'abord, pour la carte comme pour la flèche ; lâché : Winna
  local count, bag, st, title, done = C_Item.GetItemCount, 1, C_SuperTrack, C_QuestLog.GetTitleForQuestID, C_QuestLog.ReadyForTurnIn
  C_Item.GetItemCount = function(id) return id == 12565 and bag or 0 end
  C_QuestLog.GetTitleForQuestID = function() return "Sabres corrompus" end; C_QuestLog.ReadyForTurnIn = function() return false end
  C_SuperTrack = { GetSuperTrackedQuestID = function() return 4506 end }
  C_QuestLog.GetQuestsOnMap = function(m) return m == 1448 and { { questID = 4506, x = 0.342, y = 0.523 } } or {} end
  local bestMap = C_Map.GetBestMapForUnit; C_Map.GetBestMapForUnit = function() return 1448 end
  local a = ns.QuestAreas(1448); check("carte : seulement le puits", #a == 1 and math.abs(a[1].x - 0.3232) < 1e-6 and a[1].text:find("chaton", 1, true), #a)
  local t = ns._Fleche.target(); check("flèche : au puits d'abord, et elle dit quoi faire", t and t.map == 1448 and math.abs(t.y - 0.6656) < 1e-6 and t.sub and t.sub:find("lâche le chaton", 1, true), t and t.y)
  bag = 0
  t = ns._Fleche.target(); check("chaton lâché : retour chez Winna", t and math.abs(t.y - 0.523) < 0.01 and t.sub == "Ramène le chat à Winna", t and t.y)
  C_QuestLog.ReadyForTurnIn = function() return true end; bag = 1
  t = ns._Fleche.target(); check("quête finie : jamais renvoyé au puits", t and t.y < 0.6 and t.sub == nil, t and t.y)
  C_Item.GetItemCount, C_SuperTrack, C_QuestLog.GetTitleForQuestID, C_QuestLog.ReadyForTurnIn, C_QuestLog.GetQuestsOnMap, C_Map.GetBestMapForUnit = count, st, title, done, nil, bestMap
  C_QuestLog.GetInfo, C_QuestLog.GetNumQuestLogEntries, C_QuestLog.GetQuestObjectives = info, n, objs
end
if fails > 0 then os.exit(1) end
