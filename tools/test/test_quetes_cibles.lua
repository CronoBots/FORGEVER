-- Cibles de tes quêtes (QuetesCibles.lua) : visage, progression, macro du bouton sécurisé, rien de changé en combat
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 50, faction = "Horde", name = "Drakotan" }
NEW_PLAYER = true
COMBAT = false
InCombatLockdown = function() return COMBAT end
local LOG = { { questID = 8460, title = "Allié des Grumegueules" }, { questID = 789, title = "L'aiguillon du scorpide" } }
local function kill(n, have) return { type = "monster", text = n .. " : " .. have .. "/6 personnages tués", finished = have >= 6, numFulfilled = have, numRequired = 6 } end
local OBJ = {
  [8460] = { kill("Guerrier Mort-bois", 6), kill("Guide Mort-bois", 3), kill("Jardinier Mort-bois", 6) },
  [789] = { { type = "item", text = "Queue de scorpide : 3/10", finished = false, numFulfilled = 3, numRequired = 10 } },
}
local WATCH = { [8460] = 1, [789] = 1 }
C_QuestLog = C_QuestLog or {}
C_QuestLog.GetNumQuestLogEntries = function() return #LOG end
C_QuestLog.GetInfo = function(i) return LOG[i] end
C_QuestLog.GetQuestObjectives = function(q) return OBJ[q] end
local ONMAP = { { questID = 8460 }, { questID = 789 } } -- (ce que le jeu montre sur la carte de la zone)
C_QuestLog.GetQuestsOnMap = function() return ONMAP end
C_QuestLog.IsComplete = function() return false end
C_QuestLog.GetQuestWatchType = function(q) return WATCH[q] end
C_Item = C_Item or {}
C_Item.GetItemNameByID = function(id) if id == 4862 then return "Queue de scorpide" end end
C_Item.GetItemIconByID = function() return 134321 end
local NAMES = { [7153] = "Guerrier Mort-bois", [7155] = "Guide Mort-bois", [7154] = "Jardinier Mort-bois", [3124] = "Scorpide ouvrier", [3281] = "Scorpide guerrier" }
C_Map = C_Map or {}; C_Map.GetBestMapForUnit = function() return 1448 end
local TAXI, SUPER, INST = false, 8460, nil
UnitOnTaxi = function() return TAXI end
IsInInstance = function() return INST ~= nil, INST or "none" end
C_SuperTrack = { GetSuperTrackedQuestID = function() return SUPER end }
local plates, UNITS = {}, {}
C_NamePlate = { GetNamePlates = function() return plates end, GetNamePlateForUnit = function() end }
UnitName = function(u) if UNITS[u] then return UNITS[u] end if u == "player" then return "Drakotan" end end
UnitIsDead = function() return false end
MockFrame.SetAttribute = function(s, k, v) assert(not COMBAT, "attribut changé en combat"); local a = rawget(s, "_attr") or {}; s._attr = a; a[k] = v end
MockFrame.GetAttribute = function(s, k) local a = rawget(s, "_attr"); return a and a[k] end
local LOOK = {}
MockFrame.SetCreature = function(s, id) s._creature = id end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
ns.NpcClientName = function(id) return NAMES[id] end
ns._ClientNpcName = function(id) return LOOK[id] and NAMES[id] or nil end
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
local F = ns._QuestFaces
-- (quêtes réelles posées dans une zone d'essai : leurs vrais lieux, ailleurs, sont mis de côté)
local PLACES = ns.QuestPlaces; ns.QuestPlaces = function() return {} end

-- Nom lu dans la phrase de l'objectif
local k = ns._QuestKillName
check("« Nom : 3/6 personnages tués »", k("Guide Mort-bois : 3/6 personnages tués") == "Guide Mort-bois", k("Guide Mort-bois : 3/6 personnages tués"))
check("« Nom tué : 3/8 », « Name slain: 3/8 », « 3/8 Name slain »", k("Sanglier tacheté tué : 3/8") == "Sanglier tacheté" and k("Mottled Boar slain: 3/8") == "Mottled Boar" and k("3/8 Mottled Boar slain") == "Mottled Boar")
check("une autre phrase : rien", k("Péon réveillé : 1/5") == nil and k("Parlez à Salfa") == nil)

check("allumé au départ, pour la zone où tu es", ns:ConfortOn("questFaces") == true and ns:ConfortOn("questFacesHere") == true)
FireEvent("QUEST_LOG_UPDATE"); RunTimers()
local L = F.targets()
check("seulement les objectifs pas finis : le guide et un porteur", #L == 2 and L[1].names[1] == "Guide Mort-bois", #L)
local b = F.rows()[1]
check("la ligne : nom, quête, progression", b and b._shown and b.name._text == "Guide Mort-bois" and F.cards()[1].title._text == "Allié des Grumegueules" and b.count._text == "3/6", b and b.count._text)
local m = b:GetAttribute("macrotext1")
check("clic : la macro cible puis marque un ennemi vivant", b:GetAttribute("type1") == "macro" and m:find("/targetexact Guide Mort-bois\n/cleartarget [dead]", 1, true) and m:find("[harm,nodead] ~8", 1, true), m)
check("macro sous la limite du jeu", #m <= 255 and #F.rows()[2]:GetAttribute("macrotext1") <= 255)
check("porteurs : plusieurs noms, tant que rien n'est ciblé", F.rows()[2]:GetAttribute("macrotext1"):find("/targetexact [noexists] ", 1, true), F.rows()[2]:GetAttribute("macrotext1"))
-- Visage
check("le jeu ne connaît pas encore son allure : pas de modèle", rawget(b.model, "_creature") == nil)
LOOK[7155] = true; F.draw()
check("dès qu'il la connaît : son visage en 3D", b.model._creature == 7155 and b.model._shown, b.model._creature)
-- La 3D reste, même quand le jeu saurait faire un portrait plat ; le logo de la quête, la barre d'avancée
do
  local asked
  MockFrame.GetDisplayInfo = function(s) return rawget(s, "_creature") == 7155 and 6811 or 0 end
  SetPortraitTextureFromCreatureDisplayID = function(_, id) asked = id end
  F.draw(); check("toujours la 3D, jamais un portrait plat", asked == nil and b.model._shown and not b.face._shown, asked)
  local zoom; b.model.SetPortraitZoom = function(_, z) zoom = z end
  b.model:GetScript("OnModelLoaded")(b.model); check("modèle arrivé après coup : cadré sur la tête", zoom == 1, zoom)
  check("le logo de la quête, à côté de son nom", F.cards()[1].ring._shown == true)
  local large; b.bar.SetWidth = function(_, w) large = w end; F.draw()
  check("barre d'avancée : la moitié", b.bar._shown and large > 50 and math.abs(large * 2 - (250 - 16 - 32 - 9 - 66)) < 0.01, large)
  MockFrame.GetDisplayInfo = nil
end
-- Signe choisi
ns:SetConfort("targetMark", 0); RunTimers(); check("aucun signe : la macro cible seulement", not b:GetAttribute("macrotext1"):find("~", 1, true))
check("pas de signe posé sur le visage 3D", rawget(b, "mark") == nil)
do -- en raid, seuls le chef et ses assistants posent un signe : l'infobulle le dit
  ns:SetConfort("targetMark", 8); RunTimers()
  local said, add, chief, raid = {}, ns.TrAdd, false, true
  local r, l, a = IsInRaid, UnitIsGroupLeader, UnitIsGroupAssistant
  ns.TrAdd = function(_, t) said[#said + 1] = t end
  IsInRaid = function() return raid end; UnitIsGroupLeader = function() return chief end; UnitIsGroupAssistant = function() return false end
  local function hover() said = {}; b:GetScript("OnEnter")(b); return table.concat(said, "|") end
  check("simple membre d'un raid : c'est dit", hover():find("seuls le chef", 1, true) and not hover():find("poser ton signe", 1, true), hover())
  chief = true; check("chef du raid : le signe se pose", hover():find("poser ton signe", 1, true) and not hover():find("seuls le chef", 1, true))
  chief, raid = false, false; check("hors raid : pareil", hover():find("poser ton signe", 1, true) ~= nil)
  ns.TrAdd, IsInRaid, UnitIsGroupLeader, UnitIsGroupAssistant = add, r, l, a
end
ns:SetConfort("targetMark", 8); RunTimers()
-- On vise déjà l'un d'eux : le suivant
UNITS.target = "Guide Mort-bois"; b:GetScript("PreClick")(b, "LeftButton")
check("déjà ciblé : la macro passe au suivant", not b:GetAttribute("macrotext1"):find("nocombat", 1, true))
UNITS.target = nil; b:GetScript("PreClick")(b, "LeftButton"); check("sinon elle repart de rien", b:GetAttribute("macrotext1"):find("nocombat", 1, true))
-- Devant toi
plates = { { namePlateUnitToken = "nameplate1" } }; UNITS.nameplate1 = "Scorpide ouvrier"; F.draw()
check("un monstre en vue : son halo, son nom en tête de la macro, sans changer de ligne", F.rows()[2].name._text == "Scorpide ouvrier" and F.rows()[2].glow._shown and not F.rows()[1].glow._shown, F.rows()[2].name._text)
check("une seule ligne : celui qui est devant toi", F.targets(1)[1].names[1] == "Scorpide ouvrier")
plates = {}; F.draw()
-- (02/01/2027, « pas l'image des cibles ? ») Les deux quêtes de Forever vues au Berceau-de-l'Hiver, avec les vraies données
do
  local log, obj, onmap, map, spots = LOG, OBJ, ONMAP, C_Map.GetBestMapForUnit, ns._QuestSpots
  ns._QuestSpots = function() return {} end
  NAMES[7445], NAMES[7449], LOOK[7445], LOOK[7449] = "Ancien Croc acéré", "Ravageur Noroît", true, true
  LOG = { { questID = 97264, title = "Arrachage de crocs acérés" }, { questID = 97403, title = "Ravageurs à deux têtes" }, { questID = 999901, title = "Inconnue" } }
  OBJ = { [97264] = { kill("Ancien Croc acéré", 0) }, [97403] = { kill("Ravageur Noroît", 0) }, [999901] = { kill("Bête inconnue", 0) } }
  ONMAP = { { questID = 97264 }, { questID = 97403 }, { questID = 999901 } }
  for q in pairs(OBJ) do WATCH[q] = 1 end
  F.draw()
  local function row(n) for _, r in ipairs(F.rows()) do if r._shown and r.name._text == n then return r end end end
  local a, r, u = row("Ancien Croc acéré"), row("Ravageur Noroît"), row("Bête inconnue")
  check("quêtes de Forever : le visage en 3D de l'ours et de la chimère", a and a.model._shown and a.model._creature == 7445 and r and r.model._shown and r.model._creature == 7449, r and r.model._creature)
  check("monstre inconnu de nos données : une image en attendant", u and u.face._shown and not u.model._shown)
  -- Il paraît devant toi, en plein combat : son visage, sans toucher au bouton
  local guid = UnitGUID
  UnitGUID = function(x) return x == "nameplate1" and "Creature-0-4463-1-22-880011-0000ABCDEF" or guid and guid(x) end
  NAMES[880011], LOOK[880011] = "Bête inconnue", true
  plates = { { namePlateUnitToken = "nameplate1" } }; UNITS.nameplate1 = "Bête inconnue"
  COMBAT = true; FireEvent("QUEST_LOG_UPDATE"); RunTimers()
  check("croisé en combat : son visage en 3D, lu sur lui", u.model._shown and u.model._creature == 880011 and not u.face._shown, u.model._creature)
  COMBAT, plates = false, {}; FireEvent("PLAYER_REGEN_ENABLED"); RunTimers(); u = row("Bête inconnue")
  check("et il le garde ensuite", u and u.model._shown and u.model._creature == 880011)
  UnitGUID, LOG, OBJ, ONMAP, C_Map.GetBestMapForUnit, ns._QuestSpots = guid, log, obj, onmap, map, spots
  F.draw()
  -- Les données : aucune famille de quêtes oubliée
  local n, new = 0, 0
  for q in pairs(ns.QUEST_KILLS) do n = n + 1; if q > 80000 then new = new + 1 end end
  check("monstres des quêtes : celles de Forever comprises", n > 800 and new > 400, n .. " / " .. new)
  local d = 0
  for q in pairs(ns.CONFORT_QUEST_DROPS) do if q > 80000 then d = d + 1 end end
  check("objets portés : celles de Forever comprises", d > 340 and ns.CONFORT_QUEST_DROPS[97404] ~= nil, d)
end
-- En combat : les chiffres suivent, les boutons ne changent pas
COMBAT = true; OBJ[8460][2] = kill("Guide Mort-bois", 4); FireEvent("QUEST_LOG_UPDATE"); RunTimers()
check("en combat : la progression suit", F.rows()[1].count._text == "4/6", F.rows()[1].count._text)
OBJ[8460][2] = kill("Guide Mort-bois", 6); FireEvent("QUEST_LOG_UPDATE"); RunTimers()
check("fini en combat : une coche, la ligne reste", F.rows()[1]._shown and F.rows()[1].count._text:find("checkmark", 1, true))
COMBAT = false; FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
check("après le combat : la ligne part", F.rows()[1].name._text:find("^Scorpide"), F.rows()[1].name._text)
OBJ[8460][2] = kill("Guide Mort-bois", 3)
-- La poignée : au survol, glisser, clic droit = place de départ ; jamais en combat
do
  local r, box = F.rows()[1], F.box()
  r._scripts.OnEnter(r); local g = F.grip()
  check("la poignée paraît au survol", g and g._shown)
  box.GetLeft, box.GetTop = function() return 300 end, function() return 500 end
  local moved = 0; box.StartMoving = function() moved = moved + 1 end
  COMBAT = true; g._scripts.OnDragStart(g); check("en combat : ne bouge pas", moved == 0 and not box.moving); COMBAT = false
  g._scripts.OnDragStart(g); g._scripts.OnDragStop(g)
  local p = ns.db.confortPos and ns.db.confortPos.ciblesQuete
  check("déplacé : sa place est retenue, par le haut", moved == 1 and p and p[1] == "TOPLEFT" and p[3] == 300 and p[4] == 500)
  g._scripts.OnMouseUp(g, "RightButton"); check("clic droit : place de départ", ns.db.confortPos.ciblesQuete == nil)
  g.IsMouseOver, box.IsMouseOver = function() return false end, function() return false end
  g._scripts.OnUpdate(g, 1); check("souris partie : elle s'efface", not g._shown)
end
-- La zone où tu es
do
  local all, spots = ONMAP, ns._QuestSpots
  ns._QuestSpots = function() return {} end
  ONMAP = { { questID = 789 } }; local l = F.targets()
  ns.QuestPlaces = PLACES; check("montrée ici par le jeu, mais ses lieux connus sont ailleurs : elle attend", #F.targets() == 0, #F.targets()); ns.QuestPlaces = function() return {} end
  check("une quête d'une autre zone attend", #l == 1 and l[1].quest == 789, #l)
  plates = { { namePlateUnitToken = "nameplate1" } }; UNITS.nameplate1 = "Guide Mort-bois"
  check("… sauf si son monstre est devant toi", #F.targets() == 2); plates = {}
  ns:SetConfort("questFacesHere", false); check("toutes les zones, au choix", #F.targets() == 2); ns:SetConfort("questFacesHere", true)
  ns._QuestSpots = function() return { [8460] = { m2 = { { x = 50, y = 50 } } }, [789] = { m9 = { { x = 50, y = 50 } } } } end
  l = F.targets(); check("nos lieux décident d'abord : l'objectif qui se fait ici", #l == 1 and l[1].quest == 8460, #l)
  ns._QuestSpots = function() return {} end
  ONMAP, INST = {}, "party"; local info = GetInstanceInfo; GetInstanceInfo = function() return "Cavernes des Lamentations", "party" end
  table.insert(LOG, 2, { isHeader = true, title = "Cavernes des Lamentations" })
  l = F.targets(); check("dans un donjon : ses quêtes à lui", #l == 1 and l[1].quest == 789, #l)
  table.remove(LOG, 2); INST, GetInstanceInfo = nil, info
  ONMAP, ns._QuestSpots = all, spots
end
-- Déjà attaqué par un autre joueur : ni « en vue », ni ciblé ; un libre du même nom, ou un autre nom qui compte, oui
do
  local plts, tap, note = plates, {}, nil
  local notice = ns.Notice; ns.Notice = function(t) note = t end
  UnitIsTapDenied = function(u) return tap[u] == true end
  local function plate(u, name) UNITS[u] = name; plates[#plates + 1] = { namePlateUnitToken = u } end
  local function row(q) for _, b in ipairs(F.rows()) do if b._shown and b.t.quest == q then return b end end end
  plates = {}; plate("np1", "Guide Mort-bois"); tap.np1 = true; F.draw()
  local b = row(8460)
  check("pris : pas « en vue », et c'est écrit", b and not b.t.near and b.far._text == "déjà pris", b and b.far._text)
  b:GetScript("PreClick")(b, "LeftButton"); check("tous pris : le clic ne cible rien", b:GetAttribute("macrotext1") == "", b:GetAttribute("macrotext1"))
  b:GetScript("PostClick")(b, "LeftButton"); check("… et le dit, puis la macro revient", note and note:find("déjà pris") and b:GetAttribute("macrotext1"):find("Guide Mort-bois", 1, true))
  plate("np2", "Guide Mort-bois"); F.draw(); check("un libre à côté : en vue", row(8460).t.near == "np2")
  plates = {}; plate("np3", "Scorpide ouvrier"); tap.np3 = true; F.draw()
  b = row(789); b:GetScript("PreClick")(b, "LeftButton")
  local m = b:GetAttribute("macrotext1"); check("l'autre monstre qui porte l'objet est visé à la place", m:find("Scorpide guerrier", 1, true) and not m:find("Scorpide ouvrier", 1, true), m)
  for _, u in ipairs({ "np1", "np2", "np3" }) do UNITS[u] = nil end
  plates, UnitIsTapDenied, ns.Notice = plts, nil, notice; F.draw()
end
-- Le repère posé par un clic droit part quand l'objectif est fini
do
  local way; C_QuestLog.IsOnQuest = function() return true end
  C_Map.SetUserWaypoint = function(p) way = p end; C_Map.GetUserWaypoint = function() return way end; C_Map.ClearUserWaypoint = function() way = nil end
  UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = { x = x, y = y } } end }
  ns.GoTo(1448, 50, 50, "Guide Mort-bois"); ns.GoLabel.quest, ns.GoLabel.n = 8460, 1
  local o = OBJ[8460]; OBJ[8460] = { { type = "monster", text = "x", finished = false } }
  ns._PinCheck(); check("objectif pas fini : le repère reste", way ~= nil)
  OBJ[8460] = { { type = "monster", text = "x", finished = true } }
  ns._PinCheck(); check("objectif fini : le repère s'en va", way == nil and ns.GoLabel == nil); OBJ[8460] = o
  way = { uiMapID = 1448, position = { x = 0.2, y = 0.2 } }; check("un repère à toi n'est jamais retiré", ns.DropPin() == false and way ~= nil)
  ns.GoTo(1448, 50, 50, "Lieu"); local S = C_SuperTrack
  S.IsSuperTrackingAnything, S.IsSuperTrackingUserWaypoint = function() return true end, function() return true end
  ns._PinCheck(); check("suivi : il reste", way ~= nil)
  S.IsSuperTrackingUserWaypoint = function() return false end
  ns._PinCheck(); check("tu suis autre chose : il s'en va", way == nil)
  ns.GoTo(1448, 50, 50, "Lieu"); S.IsSuperTrackingUserWaypoint = function() return true end
  ns.PinReached(); RunTimers(); check("arrivé : il s'en va", way == nil)
  ns.GoTo(1448, 50, 50, "Objectif"); ns.GoLabel.goal = true; ns.PinReached(); RunTimers(); check("objectif suivi : il reste tant que l'étape n'est pas faite", way ~= nil); ns.DropPin()
  S.IsSuperTrackingAnything, S.IsSuperTrackingUserWaypoint, C_Map.SetUserWaypoint, C_Map.GetUserWaypoint, C_Map.ClearUserWaypoint = nil, nil, nil, nil, nil
end
-- Une carte par quête : ses monstres à la suite, son titre une seule fois, la distance à droite (01/01/2027)
do
  local log, o1, o2, dist = LOG, OBJ[789], OBJ[8460], ns.DistanceTo
  OBJ[8460] = { kill("Guide Mort-bois", 1), kill("Jardinier Mort-bois", 2) }
  ns.DistanceTo = function() return 85 end
  F.draw()
  local r, c = F.rows(), F.cards()
  local both = 0; for _, b in ipairs(r) do if b._shown and b.t.quest == 8460 then both = both + 1 end end
  check("deux monstres d'une même quête : à la suite", both == 2 and r[1].t.quest == r[2].t.quest and r[3].t.quest ~= r[1].t.quest, both)
  local shown = 0; for _, k in ipairs(c) do if k._shown then shown = shown + 1 end end
  -- Un clic sur le nom de la quête la suit, un second ne la suit plus ; un glissement ne compte pas
  local k, set = c[1], C_SuperTrack.SetSuperTrackedQuestID
  C_SuperTrack.SetSuperTrackedQuestID = function(q) SUPER = q ~= 0 and q or nil end
  local was = SUPER; SUPER = nil
  local function script(n, ...) return k:GetScript(n)(k, ...) end
  script("OnMouseDown"); script("OnMouseUp", "LeftButton"); check("un clic sur la quête la suit", SUPER == k.q and SUPER ~= nil, SUPER)
  script("OnMouseDown"); script("OnMouseUp", "LeftButton"); check("un second clic ne la suit plus", SUPER == nil, SUPER)
  k.dragged = true; script("OnMouseUp", "LeftButton"); check("la déplacer ne la suit pas", SUPER == nil, SUPER)
  SUPER, C_SuperTrack.SetSuperTrackedQuestID = was, set
  check("une carte par quête", shown == 2 and c[1].title._text ~= c[2].title._text, shown)
  OBJ[789], OBJ[8460], ns.DistanceTo = o1, o2, dist; F.draw()
end
-- « Je suis au Berceau-de-l'Hiver et ça me propose des cibles d'une autre région ? » (01/01/2027) : ses trois quêtes, que la
-- carte du jeu dessine toutes ici ; une seule se fait ici. Une quatrième, sans lieu connu, rangée sous Gangrebois
do
  local oldLog, objs, best, info, mapi, places = LOG, {}, C_Map.GetBestMapForUnit, GetInstanceInfo, C_Map.GetMapInfo, ns.QuestPlaces
  local super, here = SUPER, ONMAP
  ns.QuestPlaces = PLACES
  LOG = { { isHeader = true, title = "Berceau-de-l'Hiver" }, { questID = 4521, title = "Gardiens sauvages" }, { isHeader = true, title = "Gangrebois" },
    { questID = 4102, title = "Purifie Gangrebois" }, { questID = 5156, title = "Enquête sur la corruption" }, { questID = 999999, title = "Inconnue" } }
  C_Map.GetBestMapForUnit = function() return 1452 end
  C_Map.GetMapInfo = function(id) return { mapID = id, mapType = 3, name = id == 1452 and "Berceau-de-l'Hiver" or id == 1448 and "Gangrebois" or "Carte " .. id } end
  SUPER, ONMAP = nil, {}
  for _, q in ipairs({ 4521, 4102, 5156, 999999 }) do WATCH[q] = 0; ONMAP[#ONMAP + 1] = { questID = q }; objs[q] = OBJ[q]; OBJ[q] = { kill("Monstre " .. q, 0) } end
  local l, only = F.targets(), true
  for _, t in ipairs(l) do if t.quest ~= 4521 then only = false end end
  check("au Berceau-de-l'Hiver : seulement la quête qui s'y fait", only and #l == 1, #l .. " " .. tostring(l[1] and l[1].quest))
  for _, q in ipairs({ 4521, 4102, 5156, 999999 }) do WATCH[q] = nil; OBJ[q] = objs[q] end
  LOG, C_Map.GetBestMapForUnit, C_Map.GetMapInfo, ns.QuestPlaces, SUPER, ONMAP = oldLog, best, mapi, places, super, here
end
-- Options
SUPER = nil; WATCH[8460] = nil; F.draw(); check("quête pas suivie : pas montrée", F.rows()[1].name._text:find("^Scorpide") and not F.rows()[2]._shown)
ns:SetConfort("questFacesTracked", false); RunTimers(); check("toutes les quêtes du journal, au choix", #F.targets() == 2)
ns:SetConfort("questFacesItems", false); RunTimers(); check("sans les porteurs d'objets, au choix", #F.targets() == 1 and F.targets()[1].names[1] == "Guide Mort-bois")
ns:SetConfort("questFacesItems", true); ns:SetConfort("questFacesMax", 1); RunTimers(); check("nombre de lignes au choix", F.rows()[1]._shown and not F.rows()[2]._shown)
TAXI = true; F.draw(); check("en vol : rien", not F.rows()[1]._shown); TAXI = false
INST = "pvp"; F.draw(); check("en champ de bataille : rien", not F.rows()[1]._shown); INST = nil
F.draw(); ns:SetConfort("questFaces", false); RunTimers(); check("option coupée : rien", not F.rows()[1]._shown)
print(fails == 0 and "CIBLES OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then error("échecs") end
