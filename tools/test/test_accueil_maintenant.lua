-- Accueil « Que faire maintenant » (30/12/2026, grand chantier, point 6) : trois cartes au plus (quête la plus proche,
-- meilleure amélioration qu'on sait situer, donjon à ton niveau), chacune avec un bouton « M'y emmener » qui pose le
-- repère du jeu et allume la flèche. Coupé : rien. Une carte sans lieu connu n'est pas montrée.
dofile("tools/test/wowmock.lua")
EN = os.getenv("ACCUEIL_EN")
if EN then GetLocale = function() return "enUS" end end
PLAYER = { class = "HUNTER", level = 22, faction = "Horde", name = "Drakotan", surname = "Hurlesang" }
NEW_PLAYER = true
local way
C_Map = C_Map or {}
C_Map.SetUserWaypoint = function(p) way = p end
UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { map = map, x = x, y = y } end }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
local hub
local function cards() local n = {} for _, b in ipairs(hub.homeView.now or {}) do if b._shown ~= false and b.d then n[#n + 1] = b end end return n end

-- (allumé chez un nouveau joueur depuis le 01/01/2027, ns.START_ON ; il se coupe)
check("allumé au départ d'un nouveau joueur", ns:ConfortOn("homeNow") == true)
ns:SetConfort("homeNow", false)
ns:ShowHub("home"); RunTimers()
hub = WFOHubFrame
check("coupé : aucune carte", #cards() == 0, #cards())

-- La quête la plus proche, lue dans le journal du jeu : objectif pas fini → son lieu ; quête finie → où la rendre ;
-- la plus proche des deux gagne ; sans lieu connu, elle est laissée de côté
do
  local LOG = {}
  local OBJ = { [788] = { { type = "monster", text = "Tigre tué : 2/5", finished = false } } }
  local DONE = {}
  C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
  C_QuestLog.GetInfo = function(i) return LOG[i] end
  C_QuestLog.GetQuestObjectives = function(q) return OBJ[q] end
  C_QuestLog.IsComplete = function(q) return DONE[q] or false end
  check("journal vide : aucune quête", ns.NearestQuest() == nil)
  LOG = { { questID = 999999, title = "Sans lieu" }, { questID = 788, title = "Cortège de cendres" } }
  local q = ns.NearestQuest()
  check("objectif pas fini : son lieu sur la carte", q and q.q == 788 and q.map == 1411 and q.x and q.text == "Tigre tué : 2/5" and not q.turnIn, q and q.q)
  DONE[788] = true
  local back = ns.QuestTurnIn(788)
  q = ns.NearestQuest()
  check("quête finie : là où la rendre", back and q and q.turnIn and q.map == back.map and q.x == back.x, q and q.map)
  LOG, DONE = {}, {}
end
-- Une quête du journal avec un lieu, une amélioration de donjon : données posées par le test
ns.NearestQuest = function() return { q = 788, title = "Cortège de cendres", map = 1411, x = 44.5, y = 62.1, text = "Tigre tué : 2/5", dist = 236 } end
ns:SetConfort("homeNow", true); RunTimers()
ns:ShowHub("home"); RunTimers()
local list = ns._HomeNow()
local by = {}
for _, d in ipairs(list) do by[d.key] = d end
check("la quête la plus proche a sa carte", by.quest and by.quest.title == "Cortège de cendres" and by.quest.sub:find("240 m", 1, true) and by.quest.sub:find("Tigre", 1, true), by.quest and by.quest.sub)
check("un donjon à ton niveau, ouvert, avec son entrée", by.dungeon and by.dungeon.map and by.dungeon.title ~= "" and by.dungeon.sub:find("%d+"), by.dungeon and by.dungeon.sub)
do
  local d = by.dungeon
  local info
  for zid, i in pairs(ns.INSTANCE_INFO) do if ns.InstanceName(zid) == d.title and i[1] <= 22 and 22 <= i[2] then info = i end end
  check("sa tranche de niveaux contient le tien, donjon à cinq", info and info[3] == 5, d.title)
end
check("la meilleure amélioration qu'on sait situer mène à un lieu nommé", by.upgrade and by.upgrade.map and by.upgrade.x and by.upgrade.label ~= "" and by.upgrade.sub:find("^%+%d+ %%"), by.upgrade and by.upgrade.sub)
check("dans l'ordre : quête, amélioration, donjon", list[1].key == "quest" and list[2].key == "upgrade" and list[3].key == "dungeon")
local shown = cards()
check("autant de cartes à l'écran que de sujets connus", #shown == #list and #shown >= 2, #shown .. "/" .. #list)
local q
for _, b in ipairs(shown) do if b.d.key == "quest" then q = b end end
check("chaque carte a son bouton « M'y emmener »", q and q.go and q.go.text._text == (EN and "Take me there" or "M'y emmener"), q and q.go and q.go.text._text)

-- Le bouton : repère posé, flèche allumée, un mot à l'écran (après un clic)
ns:SetConfort("arrow", false)
local said
local notice = ns.Notice
ns.Notice = function(t) said = t end
q.go:GetScript("OnClick")(q.go)
check("le repère du jeu est posé au bon endroit", way and way.map == 1411 and math.abs(way.x - 0.445) < 1e-6 and math.abs(way.y - 0.621) < 1e-6, way and way.map)
check("la flèche s'allume", ns:ConfortOn("arrow") == true)
check("le nom sous la flèche", ns.GoLabel and ns.GoLabel.label == "Cortège de cendres", ns.GoLabel and ns.GoLabel.label)
check("un mot dit où tu vas", type(said) == "string" and said:find("Cortège de cendres", 1, true), said)
-- En instance : le mot prévient que la flèche attend la sortie
IsInInstance = function() return true, "party" end
said = nil; ns._HomeTakeMe(by.dungeon)
check("en instance : la flèche reprend à la sortie", type(said) == "string" and said:find(EN and "leave the instance" or "sortie de l'instance", 1, true), said)
IsInInstance = function() return false, "none" end
-- Sans lieu : rien, et pas d'erreur
said = nil; ns._HomeTakeMe({ label = "x" }); ns._HomeTakeMe(nil)
check("sans lieu : rien", said == nil)
ns.Notice = notice

-- Quête finie : « à rendre », avec le nom de celui qui la prend
ns.NearestQuest = function() return { q = 788, title = "Cortège de cendres", map = 1411, x = 50, y = 40, turnIn = true, who = "Gar'Thok" } end
local t = ns._HomeNow()[1]
check("quête finie : à rendre, à qui", t.key == "quest" and t.sub:find("Gar'Thok", 1, true) and not t.sub:find(" m$"), t.sub)
-- Pas de quête située : pas de carte de quête, les autres restent
ns.NearestQuest = function() return nil end
local l2 = ns._HomeNow()
check("pas de quête située : pas de carte de quête", l2[1] == nil or l2[1].key ~= "quest")
-- Une erreur dans la recherche de quête ne casse pas la page
ns.NearestQuest = function() error("boum") end
ns:ShowHub("home"); RunTimers()
check("erreur d'un sujet : la page tient", hub.homeView:IsShown() and not tostring(hub.free._text):find("pas pu", 1, true), hub.free._text)
-- Niveau sans donjon : pas de carte de donjon
PLAYER.level = 5
local l3, hasD = ns._HomeNow(), false
for _, d in ipairs(l3) do if d.key == "dungeon" then hasD = true end end
check("niveau 5 : aucun donjon à ton niveau, pas de carte", not hasD)
PLAYER.level = 22
-- Coupé de nouveau : les cartes s'en vont
ns:SetConfort("homeNow", false); ns:ShowHub("home"); RunTimers()
check("coupé : les cartes s'en vont", #cards() == 0, #cards())

print(fails == 0 and "QUE FAIRE MAINTENANT OK" or ("ÉCHEC : " .. fails))
if fails > 0 then os.exit(1) end
