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
-- Les étapes que le journal ne dit pas (01/01/2027, « corrige ce genre de bug si ça existe pour d'autres quêtes »)
do
  local function name(id) return "objet " .. id end
  local keep = { C_Item.GetItemCount, C_Item.GetItemNameByID, C_QuestLog.GetQuestObjectives, C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition, C_UnitAuras, UnitFactionGroup, ns._Fleche.me }
  local BAGS, OBJ, MAP, PX, PY, AURA, SIDE = {}, {}, 1411, 0.5, 0.5, {}, "Horde"
  C_Item.GetItemCount = function(id) return BAGS[id] or 0 end; C_Item.GetItemNameByID = name
  C_QuestLog.GetQuestObjectives = function() return OBJ end
  C_Map.GetBestMapForUnit = function() return MAP end
  C_Map.GetPlayerMapPosition = function() return { x = PX, y = PY } end
  C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return AURA[id] and {} or nil end }
  UnitFactionGroup = function() return SIDE, SIDE end
  local world = ns._Fleche.world
  ns._Fleche.world = function(m, x, y) return m, -y * 4000, -x * 6000 end -- (chaque carte à part : même carte, même monde)
  ns._Fleche.me = function() return ns._Fleche.world(MAP, PX, PY) end
  local step = ns.QuestStep
  local function at(q, x, y, what, done) local t = step(q, done); check(what, t and math.abs(t.x - x) < 0.01 and math.abs(t.y - y) < 0.01, t and (t.map .. " " .. t.x .. " " .. t.y)); return t or {} end
  -- Toute la table : des cartes, des places et des textes corrects
  local bad, n = nil, 0
  for q, def in pairs(ns._QuestFirst) do
    for _, st in ipairs(def) do
      n = n + 1
      if not (type(st[1]) == "number" and #st >= 3 and #st % 2 == 1) then bad = q end
      for i = 2, #st do if st[i] < 0 or st[i] > 100 then bad = q end end
      if (st.say and #st.say ~= 2) or (def.once and not (st.need or st.has)) then bad = q end
    end
  end
  check("la table des étapes tient debout (" .. n .. ")", not bad and n > 45, bad)
  -- Un objet à trouver, puis plus d'étape ; le nom de l'objet vient du jeu
  local t = at(6395, 36.68, 61.56, "les restes de Samuel avant la tombe"); check("… « trouve »", t.text and t.text:find("trouve « objet 16333 »", 1, true), t.text)
  BAGS[16333] = 1; check("restes en poche : la tombe", step(6395) == nil)
  check("quête à rendre : jamais d'étape", step(6395, true) == nil)
  -- Plusieurs endroits : le plus proche
  MAP, PX, PY = 1456, 0.5, 0.52; at(97485, 50.99, 52.45, "à côté de Naal : Naal d'abord"); PX, PY = 0.44, 0.39; at(97485, 44.99, 38.75, "à côté de Nata : Nata")
  for _, i in ipairs({ 278079, 278080, 278081, 278083 }) do BAGS[i] = 1 end
  local none, after = step(97485); check("tout acheté : à assembler", none == nil and after and after:find("assembler", 1, true), after)
  for _, i in ipairs({ 278079, 278080, 278081, 278083 }) do BAGS[i] = 0 end
  check("… assemblé, les objets partis : on n'y renvoie pas", step(97485) == nil)
  -- Le bol vide passe avant les réserves, même loin
  MAP, PX, PY = 1439, 0.52, 0.335; BAGS[12346] = 1; at(4763, 37.78, 44.03, "le puits de lune d'abord"); BAGS[12346] = 0; at(4763, 51.83, 33.5, "puis la réserve la plus proche")
  -- L'endroit exact où l'objet s'utilise (foyers des sorts, classic-db de cMaNGOS) : jamais à plus de 25 m
  for q, p in pairs({ [4506] = { 1448, 32.32, 66.56 }, [5721] = { 1423, 33.61, 78.55 }, [772] = { 1412, 46.8, 61.12 }, [8149] = { 1422, 52.16, 83.65 }, [8150] = { 1440, 82.8, 79.1 },
    [8315] = { 1451, 47.57, 54.3 }, [4763] = { 1439, 37.78, 44.03 }, [6001] = { 1439, 43.5, 46.0 }, [6002] = { 1413, 42.0, 60.9 } }) do
    local st = ns._QuestFirst[q][1]; check("lieu d'usage " .. q, st[1] == p[1] and math.abs(st[2] - p[2]) < 0.1 and math.abs(st[3] - p[3]) < 0.1, st[2] .. " " .. st[3])
  end
  -- Livraisons : une étape même quand le jeu dit « à rendre »
  at(5862, 50.79, 77.85, "l'illusion de Myranda d'abord", true); AURA[17961] = true; check("illusion portée : Taelan", step(5862, true) == nil)
  BAGS[4823] = 1; at(772, 46.8, 61.12, "l'eau des voyants au feu tribal", true); BAGS[4823] = 0; check("bue : suis la vision", step(772, true) == nil)
  -- Chacun son lieu
  at(1517, 44.0, 76.2, "Appel de la terre : Durotar", true); at(1520, 52.0, 80.4, "… et Mulgore pour l'autre", true)
  check("la Horde garde Tirisfal", step(84213) == nil); SIDE = "Alliance"; at(84213, 53.45, 40.01, "l'Alliance va en Marche de l'Ouest"); SIDE = "Horde"
  OBJ = { { finished = true }, { finished = false }, { finished = true } }; at(81924, 66.3, 53.18, "druide : le sanctuaire qui reste")
  OBJ = { { finished = false }, { finished = true } }; at(93122, 60.93, 54.66, "premier lieu à visiter, pas le second")
  -- Échantillons : autant que de bons encore à trouver ; au laboratoire, on vide d'abord le sac
  OBJ = { { finished = false, numRequired = 5, numFulfilled = 2 } }; MAP, PX, PY = 1448, 0.41, 0.52
  BAGS[12230] = 2; at(4293, 41.2, 50.0, "deux échantillons pour trois à trouver : encore"); BAGS[12230] = 3; check("trois : au laboratoire", step(4293) == nil)
  MAP, BAGS[12230] = 1458, 1; check("au laboratoire avec un échantillon : on reste", step(4293) == nil); BAGS[12230] = 0; check("vidé : on retourne en chercher", step(4293) ~= nil)
  -- Reprise après abandon : tout recommence (le jeu n'envoie que le numéro de la quête)
  for _, i in ipairs({ 278079, 278080, 278081, 278083 }) do BAGS[i] = 0 end
  check("encens déjà fait : passé", step(97485) == nil); ns:SetConfort("questAreas", true); FireEvent("QUEST_ACCEPTED", 97485); check("quête reprise : les achats de nouveau", step(97485) ~= nil)
  -- Le portail, puis l'arrivée
  MAP, PX, PY = 2521, 0.6, 0.8; at(92646, 65.55, 50.33, "le portail d'abord"); PX, PY = 0.655, 0.503; check("au portail : la suite", step(92646) == nil); PX, PY = 0.7, 0.3; check("… et on n'y revient pas", step(92646) == nil)
  -- Tubercules de feuille-bleue : Cabestan, puis l'entrée du Kraal
  MAP, PX, PY = 1413, 0.43, 0.9; local one = step(1221); check("à Cabestan d'abord", one and math.abs(one.x - 62.33) < 0.02, one and one.x)
  local two, three = step(1221), step(1221); check("… sans hésiter entre la caisse et le bâton", one.x == two.x and two.x == three.x and one.text == three.text)
  BAGS[5880], BAGS[6684] = 1, 1; at(1221, 62.33, 37.62, "le manuel compte aussi"); BAGS[5897] = 1; at(1221, 42.9, 90.2, "puis le Kraal de Tranchebauge")
  C_Item.GetItemCount, C_Item.GetItemNameByID, C_QuestLog.GetQuestObjectives, C_Map.GetBestMapForUnit, C_Map.GetPlayerMapPosition, C_UnitAuras, UnitFactionGroup, ns._Fleche.me = unpack(keep, 1, 8)
  ns._Fleche.world = world
end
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
---------------------------------------------------------------------------
-- Contrôle de toutes les quêtes (01/01/2027, « contrôle complet des quêtes, et profond »)
---------------------------------------------------------------------------
do
  local objsOf, side = C_QuestLog.GetQuestObjectives, UnitFactionGroup
  local TYPE, all, obj = { m = "monster", i = "item", o = "object", e = "event", x = "log" }, {}, nil
  C_QuestLog.GetQuestObjectives = function() return obj end
  for map, raw in pairs(ns.QUEST_SPOTS) do for q in ("\n" .. raw):gmatch("\n(%d+) ") do q = tonumber(q); local t = ns._QuestSpots(map)[q]; all[q] = all[q] or {}; for k, l in pairs(t) do all[q][k] = true; for _, p in ipairs(l) do if p.x > 100 or p.y > 100 then check("sur la carte " .. q, false) end end end end end
  -- Chaque objectif, seul à faire : ses lieux à lui, jamais ceux d'un autre
  local n, empty, other = 0, nil, nil
  for q, keys in pairs(all) do
    local last = {}; for k in pairs(keys) do local s, r = k:sub(1, 1), tonumber(k:sub(2)); last[s] = math.max(last[s] or 0, r) end
    obj = {}; for s, r in pairs(last) do for i = 1, r do obj[#obj + 1] = { type = TYPE[s], text = "?", key = s .. i } end end
    for i, o in ipairs(obj) do
      for j, p in ipairs(obj) do p.finished = j ~= i end
      local l = ns.QuestPlaces(q); n = n + 1
      if keys[o.key] and #l == 0 then empty = q .. " " .. o.key end
      for _, p in ipairs(l) do if p.key ~= o.key then other = q .. " " .. o.key .. " > " .. p.key end end
    end
  end
  check("tous les objectifs connus ont leur lieu", n > 3500 and not empty, empty or n)
  check("… et jamais celui d'un autre objectif", not other, other)
  -- Le jeu la range autrement que nous (« parler à » : lieu chez lui, monstre chez nous) : trouvée quand même
  obj = { { type = "event", text = "?" } }; check("parler à Winna : trouvée", ns.QuestPlaces(4506)[1] and math.abs(ns.QuestPlaces(4506)[1].y - 52) < 1)
  obj = { { type = "monster", text = "?" }, { type = "item", text = "?" }, { type = "event", text = "?" } }
  check("dans le doute : rien plutôt qu'un lieu faux", #ns.QuestPlaces(93127) == 0)
  -- Les sentinelles d'Hyjal : une place par pierre
  obj = { { type = "object", text = "?" }, { type = "object", text = "?" }, { type = "object", text = "?" } }; check("sentinelles du sommet", #ns.QuestPlaces(93127) == 3)
  -- Où la rendre : les quêtes répétables aussi, chez quelqu'un de ton camp
  local ends = 0; for _, raw in pairs(ns.CONFORT_QUEST_PINS) do for list in raw:gmatch("%?[%d.]+,[%d.]+,o?%d+,([%d/]+)") do for _ in list:gmatch("%d+") do ends = ends + 1 end end end
  check("où rendre : complet", ends > 5900, ends)
  local p = ns.QuestPlaces(768, true)[1]; check("À rendre : aux Pitons-du-Tonnerre", p and p.map == 1456 and math.abs(p.x - 44.4) < 0.2, p and p.map)
  check("… avec le nom de la personne", ns.QuestTurnIn(768) and ns.isStr(ns.QuestTurnIn(768).name), ns.QuestTurnIn(768) and ns.QuestTurnIn(768).name)
  local camps = {}
  for _, s in ipairs({ "Horde", "Alliance" }) do
    UnitFactionGroup = function() return s end
    for _, raw in pairs(ns.CONFORT_QUEST_PINS) do for list in raw:gmatch("%?[%d.]+,[%d.]+,o?%d+,([%d/]+)") do for id in list:gmatch("%d+") do
      local l = ns.QuestPlaces(tonumber(id), true); local bad, good = false, false
      for _, e in ipairs(l) do if ns.EnemyCity(e.map) or (e.who:sub(1, 1) ~= "o" and not ns.NpcTalks(e.who)) then bad = true else good = true end end
      if bad and good then camps[#camps + 1] = s .. id end
    end end end
  end
  check("jamais l'autre camp quand le tien peut la prendre", #camps == 0, camps[1])
  -- Les échanges propres à Forever : un PNJ par camp, chacun le sien
  for s, want in pairs({ Horde = 1413, Alliance = 1433 }) do
    UnitFactionGroup = function() return s end
    local l = ns.QuestPlaces(93862, true); check("échange de Forever, " .. s .. " : le sien seulement", #l == 1 and l[1].map == want, l[1] and l[1].map)
  end
  UnitFactionGroup = side
  check("Rexxar : ses trois passages", #ns.QuestPlaces(6567, true) == 3)
  -- Mémoire (01/01/2027, « Optimise ») : une quête demandée, une seule lue — pas toute la carte
  local fresh = LoadAddon("FORGEVER"); local t = fresh._QuestSpots(1411); local _ = t[790]; local held = 0; for _ in pairs(t) do held = held + 1 end
  check("une quête lue à la fois", t[790] and t[790].i1 and held == 1, held)
  C_QuestLog.GetQuestObjectives, UnitFactionGroup = objsOf, side
end
if fails > 0 then os.exit(1) end
