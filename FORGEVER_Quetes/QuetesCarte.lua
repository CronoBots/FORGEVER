local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)

-- Objectifs des quêtes de ton journal sur la carte du monde (18/12/2026, demandé : « améliorer la visibilité des monstres
-- à tuer pour une quête ou qui donnent un objet pour une quête, pour les quêtes de notre journal ») : là où vivent les
-- monstres à tuer, ceux qui portent un objet demandé, les objets du décor à utiliser et les lieux à découvrir, pour les
-- objectifs pas encore finis. Rien n'est proposé : seulement ce que ton journal demande. Lieux : ObjectifsData.lua
-- (QuestieDB Forever, GPL-3.0), regroupés en zones avec leur rayon. Survol : la quête, l'objectif et ta progression.

ns.ConfortDefine("carte", "Tes quêtes en cours", {
  { key = "questAreas", label = "Objectifs de tes quêtes sur la carte", desc = "Là où sont les monstres à tuer, ceux qui portent un objet de ta quête et les objets à ramasser. Seulement les quêtes de ton journal, pas encore finies. Passe la souris pour ta progression.", def = false },
  { key = "questAreasTracked", parent = "questAreas", label = "Seulement les quêtes suivies", desc = "Celles affichées à l'écran.", def = false },
}, 3)

local function str(v) return type(v) == "string" and v ~= "" and v or nil end
local function num(v) return type(v) == "number" and v or nil end
local function ask(fn, ...) if type(fn) ~= "function" then return nil end local ok, a = pcall(fn, ...); if ok then return a end end

---------------------------------------------------------------------------
-- Lieux des objectifs (ObjectifsData.lua), lus quête par quête : seules celles de ton journal sont gardées en mémoire
---------------------------------------------------------------------------
local ABC = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+-"
local VAL = {}
for i = 1, #ABC do VAL[ABC:byte(i)] = i - 1 end
local spotMemo = {}
-- La ligne d'une quête sur une carte : { ["m1"] = { { x, y, r, map, key }, … } } ; x, y de 0 à 100, r en mètres ; false : rien
local function read(map, q)
  local raw, head = ns.QUEST_SPOTS and ns.QUEST_SPOTS[map] or "", tostring(q) .. " "
  local from = raw:sub(1, #head) == head and 1 or select(2, raw:find("\n" .. head, 1, true))
  if not from then return false end
  local t = {}
  for key, code in raw:sub(from, (raw:find("\n", from + 1, true) or 0) - 1):gmatch("(%a%d)(%S+)") do
    local list = {}
    for i = 1, #code - 4, 5 do
      local a, b, c, d, e = code:byte(i, i + 4)
      list[#list + 1] = { x = (VAL[a] * 64 + VAL[b]) / 40.95, y = (VAL[c] * 64 + VAL[d]) / 40.95, r = VAL[e] * 5, map = map, key = key }
    end
    t[key] = list
  end
  return t
end
-- { [quête] = { ["m1"] = … } ou false }, chaque quête lue quand on la demande (pas de pairs() dessus)
local function spots(map)
  local s = spotMemo[map]
  if not s then
    s = setmetatable({}, { __index = function(t, q) local v = read(map, q); t[q] = v; return v end })
    spotMemo[map] = s
  end
  return s
end
ns._QuestSpots = spots -- (page d'un donjon)

-- Sortes d'objectifs : couleur de la zone et image au centre
local KIND = { monster = "m", item = "i", object = "o", event = "e", area = "e" }
local LOOK = {
  m = { 1, 0.25, 0.2, "Crosshair_Attack_32", "Interface\\Cursor\\Attack", "À tuer" },
  i = { 0.3, 1, 0.35, "Crosshair_pickup_32", "Interface\\Cursor\\Pickup", "À ramasser" },
  o = { 0.35, 0.7, 1, "Crosshair_interact_32", "Interface\\Cursor\\Interact", "À utiliser" },
  -- (01/01/2027, « la quête a été prise mais ça affiche toujours ça ? » : un « ! » et « À découvrir » faisaient croire à une
  -- quête à prendre ; les trois points sont ceux d'une quête en cours dans le journal)
  e = { 1, 0.82, 0, "quest-in-progress-icon-yellow", "Interface\\GossipFrame\\IncompleteQuestIcon", "Objectif" },
}
-- Où se fait vraiment une quête, d'après nos lieux, dans toutes les zones : { { map, x, y } (x, y de 0 à 100), … }, pour
-- les objectifs pas finis ; done : la place de ceux à qui la rendre. Vide : rien de connu.
-- (01/01/2027, « Ambre de sang à Hyjal ? » : le jeu plaçait « Purifie Gangrebois » au mont Hyjal, alors que l'ambre se
-- ramasse aux Bois d'Arbrefer, à Gangrebois. « Ça ne doit jamais arriver d'envoyer où il ne faut pas » : toute quête est
-- donc comparée à ses lieux connus avant que la flèche y mène.)
local placed, kinds = {}, {} -- [quête] = cartes où l'on a ses lieux ; [quête] = ses objectifs qui en ont un
-- Cartes où l'on a des lieux pour cette quête
local function mapsOf(q)
  if not placed[q] then
    placed[q] = {}
    for map, raw in pairs(ns.QUEST_SPOTS or {}) do
      if raw:sub(1, #tostring(q) + 1) == q .. " " or raw:find("\n" .. q .. " ", 1, true) then table.insert(placed[q], map) end
    end
  end
  return placed[q]
end
ns._QuestMaps = mapsOf -- (Preparation.lua)
-- Objectif du journal → le nôtre. Le jeu et nos données ne rangent pas toujours pareil (« parler à quelqu'un » : monstre ici,
-- lieu là) : ce qui reste seul d'un côté et de l'autre va ensemble s'il n'y en a qu'un, ou autant et d'une seule sorte de
-- chaque côté (l'ordre est alors le même). Sinon rien : jamais le lieu d'un autre objectif. objs : tous ceux du journal.
function ns.QuestKeys(q, objs)
  local keys, rank, lone = {}, {}, nil
  local have = kinds[q]
  if not have then
    have = {}
    for _, map in ipairs(mapsOf(q)) do for key in pairs(spots(map)[q] or {}) do have[key] = true end end
    kinds[q] = have
  end
  for i, o in ipairs(type(objs) == "table" and objs or {}) do
    if type(o) == "table" then
      local k = KIND[str(o.type) or ""] or "x"
      rank[k] = (rank[k] or 0) + 1
      local key = k .. rank[k]
      keys[i] = key
      if not have[key] then lone = lone or {}; lone[#lone + 1] = i end
    end
  end
  if not lone then return keys end -- (presque toujours : tout est rangé pareil)
  local used, free = {}, {}
  for _, key in pairs(keys) do used[key] = true end
  for key in pairs(have) do if not used[key] then free[#free + 1] = key end end
  table.sort(free)
  local sure = #free == #lone
  for n, i in ipairs(sure and lone or {}) do
    if free[n]:sub(1, 1) ~= free[1]:sub(1, 1) or keys[i]:sub(1, 1) ~= keys[lone[1]]:sub(1, 1) then sure = false break end
  end
  if sure then for n, i in ipairs(lone) do keys[i] = free[n] end
  elseif #free == 1 and free[1] == "x1" then for _, i in ipairs(lone) do keys[i] = "x1" end end -- (l'endroit où tout se fait : ponton, cercle d'invocation…)
  return keys
end
function ns.QuestPlaces(q, done)
  local out = {}
  if done then -- (ceux qui te parlent ; tous, si aucun n'est de ton camp)
    local all = ns.QuestEnds and ns.QuestEnds(q) or out
    for _, p in ipairs(all) do if (p.who:sub(1, 1) == "o" or ns.NpcTalks(p.who)) and not ns.EnemyCity(p.map) then out[#out + 1] = p end end
    return #out > 0 and out or all
  end
  if #mapsOf(q) == 0 then return out end
  local objs, seen = ask(C_QuestLog and C_QuestLog.GetQuestObjectives, q), {}
  local keys = ns.QuestKeys(q, objs)
  for i, o in ipairs(type(objs) == "table" and objs or {}) do
    local key = keys[i]
    if key and not o.finished and not seen[key] then
      seen[key] = true
      for _, map in ipairs(mapsOf(q)) do
        for _, p in ipairs((spots(map)[q] or {})[key] or {}) do out[#out + 1] = p end
      end
    end
  end
  return out
end

-- Étapes que le journal ne dit pas (01/01/2027, « Sabres corrompus : ça ne me guide pas où aller ? » : il n'écrit que « ramener
-- le chat à Winna », et la flèche y menait avant que le chaton soit lâché au puits). Lieux : QuestieDB (GPL-3.0). Toutes les
-- quêtes ont été relues : étapes cachées, objets à trouver ou à utiliser avant, livraisons. Seules celles où nos lieux ou
-- ceux du jeu trompaient sont ici, et seulement quand l'étape et son lieu sont sûrs.
-- Étape : { carte, x, y, … d'autres x, y de la même carte }, à faire tant que :
--   has : cet objet est dans tes sacs (il s'utilise là et disparaît) ; need : tu n'as pas cet objet (count : combien)
--   aura : tu n'as pas cet effet ; obj : cet objectif du journal n'est pas fini ; side : pour cette faction ; rien : toujours
--   lead : avant les autres ; say : le texte, sinon tiré du nom de l'objet
-- Quête : after : la suite ; done : vaut aussi quand le jeu la dit « à rendre » (livraisons) ; once : tout réuni une fois, ces
--   étapes sont passées (les objets s'usent avant la fin de la quête) ; lab : avec un reste d'objets, rester sur cette carte
local JOIN = { "Clique sur un morceau dans ton sac pour les assembler", "Click a piece in your bag to put them together" }
local PORTAL = { { 2521, 65.55, 50.33, gate = { 74.9, 53.0 }, say = { "D'abord : prends le portail", "First: take the portal" } } }
local DEMO = { { 1436, 53.45, 40.01, side = "Alliance" } }
local BAUBLE = { { 1450, 53.4, 50.2, need = 15877 } }
local RUNES = { { 1418, 81.33, 64.28, need = 4843 }, { 1418, 72.32, 66.94, need = 4844 }, { 1418, 83.54, 32.84, need = 4845 }, once = true }
local FIRST = {
  -- Un objet à utiliser quelque part avant la suite
  [4506] = { { 1448, 32.32, 66.56, has = 12565, say = { "D'abord : lâche le chaton près du puits de lune corrompu", "First: release the kitten near the corrupted moonwell" } },
    after = { "Ramène le chat à Winna", "Bring the cat back to Winna" } },
  -- (QuestieDB dit 38.8, 91.2, en plein bois ; classic-db de cMaNGOS : le sort des reliques ne se lance que sur la place, ici)
  [5721] = { { 1423, 33.61, 78.55, has = 15209, say = { "D'abord : pose les reliques sur la place de Darrowshire", "First: place the relics in Darrowshire's town square" } } },
  [772] = { { 1412, 46.8, 61.12, has = 4823 }, done = true },
  [8315] = { { 1451, 47.57, 54.3, has = 20464 } },
  [8149] = { { 1422, 52.16, 83.65, has = 19850 }, done = true },
  [8150] = { { 1440, 82.8, 79.1, has = 19851 }, done = true },
  [5862] = { { 1422, 50.79, 77.85, aura = 17961, say = { "D'abord : demande l'illusion à Myranda", "First: ask Myranda for the illusion" } }, done = true },
  [92646] = PORTAL, [93835] = PORTAL,
  -- Un objet à trouver avant
  [28] = BAUBLE, [29] = BAUBLE,
  [30] = { { 1413, 56.67, 8.32, need = 15883 }, { 1421, 29.56, 29.2, need = 15882 } },
  [272] = { { 1439, 48.87, 11.32, need = 15883 }, { 1436, 17.94, 33.18, need = 15882 } },
  [717] = RUNES, [793] = RUNES,
  [924] = { { 1413, 62.34, 20.03, need = 4986 } },
  [1136] = { { 1416, 31.9, 81.6, 30.1, 72.4, 44.1, 78.4, 76.7, 52.1, 54.0, 31.4, need = 5810 }, once = true },
  [1195] = { { 1440, 60.1, 53.8, 58.4, 58.7, need = 5867 } },
  [2879] = { { 1444, 38.5, 15.79, need = 9258 }, { 1444, 37.75, 12.18, need = 9255 }, { 1444, 39.92, 9.44, need = 9256 }, { 1444, 40.54, 12.66, need = 9257 } },
  [2994] = { { 1425, 59.47, 78.26, need = 9472 } },
  [3909] = { { 1444, 44.54, 10.13, need = 11242, say = { "D'abord : un appât chez Miblon, puis la racine à côté", "First: get bait from Miblon, then the root nearby" } } },
  [4293] = { { 1448, 40.4, 69.7, 41.2, 50.0, 40.4, 57.6, need = 12230, count = 5 }, lab = 1458 },
  [4294] = { { 1449, 34.8, 37.4, 43.6, 65.5, 34.8, 76.6, 54.8, 65.4, 33.6, 64.2, 59.1, 50.1, need = 12235, count = 5 }, lab = 1458 },
  [5096] = { { 1420, 83.17, 69.09, need = 12814 } },
  [6395] = { { 1420, 36.68, 61.56, need = 16333 } },
  [4763] = { { 1439, 37.78, 44.03, has = 12346, lead = true }, { 1439, 52.86, 33.42, need = 12341 }, { 1439, 50.66, 34.94, need = 12342 }, { 1439, 51.83, 33.5, need = 12343 }, once = true },
  [97485] = { { 1456, 49.57, 39.57, need = 278079 }, { 1456, 44.99, 38.75, need = 278080 }, { 1456, 43.8, 45.12, need = 278081 }, { 1456, 50.99, 52.45, need = 278083 }, once = true, after = JOIN },
  -- Des morceaux à assembler : aucun lieu dans nos données
  [3924] = { { 1413, 59.99, 4.12, need = 11147 }, { 1413, 60.8, 4.0, need = 11148, count = 5 }, after = JOIN },
  [5051] = { { 1422, 36.83, 58.22, need = 12722 }, after = JOIN },
  [5149] = { { 1423, 32.58, 79.56, 34.07, 77.28, need = 12886 }, { 1423, 33.95, 79.75, 32.72, 79.12, need = 12887 }, { 1423, 33.93, 77.25, 33.1, 79.67, need = 12888 }, after = JOIN },
  -- Un lieu faux pour ta faction ou ta quête, ou un lieu par objectif que nous n'avions pas
  [84213] = DEMO,
  -- (les tubercules sont sous terre, dans le donjon : la caisse et le bâton de Cabestan d'abord, puis son entrée)
  [1221] = { { 1413, 62.32, 37.61, need = 5880, lead = true }, { 1413, 62.34, 37.6, need = 6684, lead = true }, { 1413, 62.33, 37.62, need = 5897, lead = true },
    { 1413, 42.9, 90.2, say = { "Dans le Kraal : ouvre la caisse, puis utilise le bâton sur la bête", "In the Kraul: open the crate, then use the stick on the critter" } } },
  [1517] = { { 1411, 44.0, 76.2 }, done = true }, [1520] = { { 1412, 52.0, 80.4 }, done = true },
  [6001] = { { 1439, 43.5, 46.0 } }, [6002] = { { 1413, 42.0, 60.9 } },
  [81924] = { { 1444, 58.62, 52.17, obj = 1 }, { 1425, 66.3, 53.18, obj = 2 }, { 1447, 34.73, 49.08, obj = 3 } },
  [92328] = { { 2482, 60.18, 61.22 } },
  [92329] = { { 2482, 59.09, 64.15, say = { "Frappe le tambour pour attirer la chimère", "Beat the drum to lure the chimaera" } } },
  [93122] = { { 2652, 60.93, 54.66, obj = 1 }, { 2652, 35.23, 75.41, obj = 2 } },
}
local passed, chosen = {}, {} -- [quête] = étapes passées ; l'endroit montré, qui garde l'avantage sur un voisin
local function bag(id) return num(ask(C_Item and C_Item.GetItemCount or GetItemCount, id)) or 0 end
local function myMap() return num(ask(C_Map and C_Map.GetBestMapForUnit, "player")) end
-- L'effet sur toi ; en combat le jeu peut le cacher : la dernière réponse sûre
local auras = {}
local function aura(id)
  if not (InCombatLockdown and InCombatLockdown()) then auras[id] = type(ask(C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID, id)) == "table" end
  return auras[id] ~= false -- (jamais lu : on ne renvoie personne en plein combat)
end
-- Un portail : à prendre tant que tu n'es ni passé par lui, ni déjà près de l'arrivée
local function gated(q, st)
  if passed[q] then return false end
  local pos = myMap() == st[1] and ask(C_Map and C_Map.GetPlayerMapPosition, st[1], "player")
  local x, y = num(type(pos) == "table" and pos.x), num(type(pos) == "table" and pos.y)
  if not (x and y) then return true end
  local function near(px, py, r) return math.abs(x * 100 - px) < r and math.abs(y * 100 - py) < r * 1.5 end
  if near(st[2], st[3], 0.5) or near(st.gate[1], st.gate[2], 4) then passed[q] = true return false end
  return true
end
local function todo(q, def, st, objs)
  if st.side and st.side ~= ask(UnitFactionGroup, "player") then return false end
  if st.gate then return gated(q, st) end
  if st.has then return bag(st.has) > 0 end
  if st.aura then return not aura(st.aura) end
  if st.obj then local o = objs[st.obj]; return type(o) == "table" and not o.finished end
  if st.need then
    local n = bag(st.need)
    if def.lab then -- (des échantillons à trier au laboratoire : il en faut au moins autant que de bons encore à trouver)
      local o = objs[1]
      if n > 0 and myMap() == def.lab then return false end
      return n < math.max(1, (num(o and o.numRequired) or st.count) - (num(o and o.numFulfilled) or 0))
    end
    return n < (st.count or 1)
  end
  return true
end
local function sayStep(st)
  if st.say then return ns.FrEn(st.say[1], st.say[2]) end
  local name = (st.has or st.need) and str(ask(C_Item and C_Item.GetItemNameByID, st.has or st.need))
  if not name then return nil end
  return (st.has and ns.FrEn("D'abord : utilise ici « %s »", "First: use \"%s\" here") or ns.FrEn("D'abord : trouve « %s »", "First: find \"%s\"")):format(name)
end
-- { map, x, y, text } tant qu'une étape reste à faire (la plus proche) ; sinon nil, et ce qu'il reste à faire après elles
function ns.QuestStep(q, done)
  local def = FIRST[q]
  if not def or done and not def.done then return nil end
  local objs, best, near = ask(C_QuestLog and C_QuestLog.GetQuestObjectives, q), nil, nil
  objs = type(objs) == "table" and objs or {}
  local F = ns._Fleche
  local mc, mn, mw
  if F and F.me then mc, mn, mw = F.me() end
  if not (def.once and passed[q]) then
    for _, st in ipairs(def) do
      if todo(q, def, st, objs) then
        for i = 2, #st, 2 do
          local c, n, w
          if F and F.world then c, n, w = F.world(st[1], st[i] / 100, st[i + 1] / 100) end
          local d = c and c == mc and mn and math.sqrt((n - mn) ^ 2 + (w - mw) ^ 2) or 1e9
          if chosen[q] == st[1] .. ":" .. st[i] then d = d * 0.75 - 20 end
          if st.lead then d = d - 1e10 end
          if not near or d < near then near, best = d, { map = st[1], x = st[i], y = st[i + 1], st = st } end
        end
      end
    end
    if not best and def.once then passed[q] = true end
  end
  if best then
    chosen[q] = best.map .. ":" .. best.x
    return { map = best.map, x = best.x, y = best.y, text = sayStep(best.st) }
  end
  return nil, def.after and ns.FrEn(def.after[1], def.after[2]) or nil
end
ns._QuestFirst = FIRST -- (tests)

local MAX_AREAS = 240 -- zones dessinées au plus sur une carte

-- Quêtes du journal pas encore finies, et pour chacune ses objectifs pas finis : { q, titre, { key, text, kind } }
local function logQuests()
  local out = {}
  local Q = C_QuestLog
  if not (Q and Q.GetNumQuestLogEntries and Q.GetInfo) then return out end
  local tracked = ns:ConfortOn("questAreasTracked")
  local n = num(ask(Q.GetNumQuestLogEntries)) or 0
  for i = 1, n do
    local info = ask(Q.GetInfo, i)
    local q = type(info) == "table" and not info.isHeader and num(info.questID)
    if q and not (Q.IsComplete and ask(Q.IsComplete, q)) and not (tracked and Q.GetQuestWatchType and ask(Q.GetQuestWatchType, q) == nil) then
      local objs, left = ask(Q.GetQuestObjectives, q), {}
      local keys = ns.QuestKeys(q, objs)
      for i, o in ipairs(type(objs) == "table" and objs or {}) do
        if type(o) == "table" and not o.finished then left[#left + 1] = { key = keys[i], text = str(o.text), kind = KIND[str(o.type) or ""] or "x" } end
      end
      if #left > 0 then out[#out + 1] = { q = q, title = str(info.title) or ("#" .. q), left = left } end
    end
  end
  return out
end
ns._QuestAreasLog = logQuests -- (tests)

-- Zones de la carte : { x, y (0 à 1), r (en part de la largeur), kind, quêtes = { { titre, texte } } }
function ns.QuestAreas(mapID)
  local spots = ns._QuestSpots and ns._QuestSpots(mapID)
  if type(spots) ~= "table" then return {} end
  local out = {}
  for _, quest in ipairs(logQuests()) do
    local at, first = spots[quest.q], ns.QuestStep(quest.q)
    if first then -- (le reste attend : seule l'étape à faire maintenant est montrée)
      at = nil
      if first.map == mapID then out[#out + 1] = { x = first.x / 100, y = first.y / 100, r = 15, kind = "e", quest = quest.title, text = first.text } end
    end
    for _, o in ipairs(at and quest.left or {}) do
      for _, p in ipairs(at[o.key] or {}) do
        if #out >= MAX_AREAS then return out end
        out[#out + 1] = { x = p.x / 100, y = p.y / 100, r = p.r, kind = LOOK[o.kind] and o.kind or "e", quest = quest.title, text = o.text }
      end
    end
  end
  return out
end

---------------------------------------------------------------------------
-- Dessin sur la carte du monde (calque à nous, au-dessus de la carte du jeu)
---------------------------------------------------------------------------
local DOT = "Interface\\AddOns\\FORGEVER\\Media\\circle"
local layer, pins, areasShown = nil, {}, {}
local function canvas() return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child end
-- Largeur de la carte dans le monde (pour le rayon des zones), si le jeu la donne
local function mapWidth(m)
  local f = ns._Fleche
  if not (f and f.world) then return nil end
  local c0, _, w0 = f.world(m, 0, 0)
  local c1, _, w1 = f.world(m, 1, 1)
  if c0 and c0 == c1 and w0 ~= w1 then return math.abs(w0 - w1) end
end
local function pinTip(p)
  GameTooltip:SetOwner(p, "ANCHOR_RIGHT")
  -- Toutes les zones sous la souris : plusieurs quêtes au même endroit
  local seen = {}
  for _, a in ipairs(p.under or { p.area }) do
    local key = (a.quest or "") .. "|" .. (a.text or "")
    if not seen[key] then
      seen[key] = true
      GameTooltip:AddLine(a.quest or "?", 1, 0.82, 0)
      local look = LOOK[a.kind]
      GameTooltip:AddLine("  " .. ns.Tr(look[6]) .. (a.text and (" : " .. a.text) or ""), 1, 1, 1, true)
    end
  end
  GameTooltip:Show()
end
-- Survol seulement : une zone couvre une bonne part de la carte, ses clics (dézoomer, glisser, repère) restent à la carte
local function letClicks(p)
  if not p.through and p.SetMouseClickEnabled and not (InCombatLockdown and InCombatLockdown()) then p.through = pcall(p.SetMouseClickEnabled, p, false) end
  return p
end
local function pin(i)
  local p = pins[i]
  if p then return letClicks(p) end
  p = CreateFrame("Frame", nil, layer); p.through = false
  p.zone = p:CreateTexture(nil, "BACKGROUND"); p.zone:SetAllPoints(); p.zone:SetTexture(DOT)
  p.icon = p:CreateTexture(nil, "ARTWORK"); p.icon:SetSize(18, 18); p.icon:SetPoint("CENTER")
  p:EnableMouse(true)
  p:SetScript("OnEnter", pinTip); p:SetScript("OnLeave", function() GameTooltip:Hide() end)
  pins[i] = p
  return letClicks(p)
end
local function layout()
  local cv = canvas()
  if not (cv and layer) then return end
  local w, h = num(cv:GetWidth()), num(cv:GetHeight())
  local z = num(WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale()) or 1
  if not (w and h) then return end
  for _, p in ipairs(pins) do
    if p:IsShown() then
      local a = p.area
      -- Zone : son rayon à l'échelle de la carte (au moins 14 points pour rester visible) ; l'image garde sa taille
      local d = math.max(14 / z, (p.span or 0) * w * 2)
      p:SetSize(d, d)
      p.icon:SetSize(18 / z, 18 / z)
      p:ClearAllPoints(); p:SetPoint("CENTER", layer, "TOPLEFT", a.x * w, -a.y * h)
    end
  end
end
local function draw()
  for _, p in ipairs(pins) do p:Hide() end
  local cv = canvas()
  local shown = cv and WorldMapFrame:IsShown() and num(WorldMapFrame:GetMapID())
  if not (shown and ns:ConfortOn("questAreas")) then if layer then layer:Hide() end return end
  if not layer then layer = CreateFrame("Frame", nil, cv); layer:SetAllPoints(cv) end
  layer:SetFrameLevel((ns.MapPinLevel and ns.MapPinLevel() or 2017) + 1)
  layer:Show()
  local width = mapWidth(shown)
  areasShown = ns.QuestAreas(shown)
  for _, a in ipairs(areasShown) do a.span = width and a.r > 0 and (a.r / width) or 0 end
  -- Carte d'OpenMap à l'écran (« Quêtes et lieux utiles », 26/12/2026) : la carte du jeu dessous n'est plus la zone.
  -- Les zones d'objectifs de toutes les cartes où tes quêtes se passent, posées à leur place sur sa carte.
  local bridge = ns.MapBridge
  if bridge and bridge.on() and ns._QuestMaps then
    local seen = { [shown] = true }
    for _, quest in ipairs(logQuests()) do
      for _, m in ipairs(ns._QuestMaps(quest.q) or {}) do
        if not seen[m] then
          seen[m] = true
          local wm = mapWidth(m)
          for _, a in ipairs(ns.QuestAreas(m)) do
            local x, y = bridge.place(m, a.x, a.y, shown)
            if x and y and #areasShown < MAX_AREAS then
              -- (le rayon suit : un point à un rayon de là, converti lui aussi)
              local span = wm and a.r > 0 and (a.r / wm) or 0
              local x2 = span > 0 and bridge.place(m, a.x + span, a.y, shown)
              a.x, a.y, a.span = x, y, x2 and math.abs(x2 - x) or 0
              areasShown[#areasShown + 1] = a
            end
          end
        end
      end
    end
  end
  for i, a in ipairs(areasShown) do
    local p = pin(i)
    local look = LOOK[a.kind]
    p.area, p.under = a, nil
    p.span = a.span or 0
    p.zone:SetVertexColor(look[1], look[2], look[3], 0.22)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(look[4]) then p.icon:SetAtlas(look[4]) else p.icon:SetTexture(look[5]) end
    p:Show()
  end
  -- Zones qui se recouvrent : l'infobulle les cite toutes
  for _, p in ipairs(pins) do
    if p:IsShown() then
      local list = {}
      for _, a in ipairs(areasShown) do
        local reach = math.max(p.span or 0, 0.01)
        if math.abs(a.x - p.area.x) <= reach and math.abs(a.y - p.area.y) <= reach then list[#list + 1] = a end
      end
      p.under = list
    end
  end
  layout()
end
ns._QuestAreasDraw = draw -- (tests)
ns._QuestAreasPins = pins -- (tests)
local hooked = false
local function hook()
  if hooked or not (WorldMapFrame and WorldMapFrame.HookScript) then return end
  hooked = true
  if ns.MapBridge then ns.MapBridge.onChange(function() draw() end) end
  WorldMapFrame:HookScript("OnShow", function() draw() end)
  if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", function() draw() end) end
  if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", function() layout() end) end
end
local pending = false
local function drawSoon()
  if pending or not (WorldMapFrame and WorldMapFrame:IsShown()) then return end
  pending = true
  C_Timer.After(0.3, function() pending = false; draw() end)
end
ns.ConfortWhen({ "questAreas", "questAreasTracked" }, function(on) if on then pcall(hook) end; draw() end)
-- Un objet vient d'être utilisé ou ramassé : la flèche et la carte passent à l'étape suivante sans attendre
local had = {}
ns.ConfortEvent({ "arrow", "questAreas" }, { "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD", "QUEST_ACCEPTED", "QUEST_REMOVED" }, function(event, a, b)
  if event == "QUEST_ACCEPTED" or event == "QUEST_REMOVED" then
    local q = num(b) or num(a) -- (QUEST_ACCEPTED donne la quête seule, ou sa ligne du journal puis la quête)
    if q then passed[q], chosen[q], had[q] = nil, nil, nil end
    return
  end
  local moved = false
  for q in pairs(FIRST) do
    if ask(C_QuestLog and C_QuestLog.IsOnQuest, q) then
      local st = ns.QuestStep(q, ask(C_QuestLog.ReadyForTurnIn, q) == true)
      local now = st and (st.map .. ":" .. st.x .. ":" .. tostring(st.text)) or ""
      if had[q] ~= now then had[q] = now; moved = true end
    end
  end
  if moved then drawSoon(); if ns._Fleche then ns._Fleche.refresh(true) end end
end)
ns.ConfortEvent("questAreas", { "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED" }, drawSoon)
