local _, ns = ...

-- FORGEVER — Les autres sortes d'objectifs (31/12/2026, après l'équipement : « Go »), branchées sur le même bloc
-- (moteur : Buts.lua ; écran : ButsEcran.lua). Rien n'est refait : chacune lit ce que l'addon sait déjà.
--   · « ench » : l'enchantement conseillé pour un emplacement (Enchants.lua) — ses matières, puis qui le pose ;
--     suivi depuis la page « Mes enchantements » ;
--   · « prof » : le plan de métier que tu suis (PlanGuide.lua) — l'étape du moment, ce qui manque, ta compétence ;
--     c'est le reflet du plan : suivre un plan l'ajoute, l'arrêter l'enlève, et l'inverse ;
--   · « rep » : la réputation que tu suis (ReputationSuivie.lua, module Quêtes) — où tu en es, et le donneur de quêtes
--     le plus proche qui a quelque chose pour toi ; reflet, de la même façon.

local G = ns.Goals
if not G then return end

local function L(fr, en) return ns.FrEn(fr, en) end
local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(f, ...)
  if ok then return a, b, c, d end
end
local function call(name, ...) return ask(ns[name], ns, ...) end
local function plain(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

---------------------------------------------------------------------------
-- Enchantement d'un emplacement
---------------------------------------------------------------------------
local ENCH_ICON = "Interface\\Icons\\Trade_Engraving"
local function slotName(slot)
  local n = ns.SLOT_NAMES and ns.SLOT_NAMES[slot]
  return ns.isStr(n) and ns.Tr(n) or (L("emplacement ", "slot ") .. tostring(slot))
end
-- Le conseil de tous les emplacements : calculé une fois par relecture et partagé entre les objectifs
local advice
local function allAdvice()
  if not advice then
    local adv = call("EnchantAdvice")
    advice = type(adv) == "table" and adv or {}
  end
  return advice
end
G.onChange(function() advice = nil end)
do
  local forget = G.forget
  G.forget = function() advice = nil; forget() end
end
local function adviceFor(slot)
  for _, x in ipairs(allAdvice()) do if x.slot == slot then return x end end
end
-- Les emplacements où un enchantement reste à poser (page « Mes enchantements »)
function G.enchTodo()
  local out = {}
  advice = nil
  for _, x in ipairs(allAdvice()) do
    if (x.status == "missing" or x.status == "better") and call("EnchantPick", x) then out[#out + 1] = x.slot end
  end
  return out
end
-- (01/01/2027, « pas de suivi/guide pour ceci ? » : l'arcanum du casque, sa quête, ses matières et où les prendre)
-- Où ramasser ce que demandent les quêtes des librams : « x,y x,y … » par carte. Cristaux, pylônes et sang des héros :
-- QuestieDB Forever (GPL-3.0). Plantes corrompues de Gangrebois : seulement celles que QuestieDB Forever et classic-db de
-- cMaNGOS (GPL-3.0) placent au même endroit ; les autres sont laissées de côté.
local SPOTS = {
  blue = { [1449] = "20.6,50.04 61.96,85.29 56.21,60.57 67.73,40.37 30.78,63.28 59.52,60.24 56.88,76.15 51.33,61.56 63.14,75.32 45.77,92.58 45.37,38.68 25.8,53.84 43.77,16.85 43.87,21.43 75.92,40.16 71.66,73.65 71.71,63.36 69.52,69.51 81.47,39.02 29.76,79.09 21.89,61.42 49.98,92.38 75.7,28.81 66.69,47.04 45.45,65.94 58.63,78.36 60.36,77.52 39.36,14.46 65.18,79.76 60.34,59.67 59.23,20.25 57.34,10.14 55.69,7.91 43.0,45.55 63.39,23.14 74.39,63.86 62.14,40.49" },
  green = { [1449] = "30.34,70.49 24.01,42.79 32.66,73.53 26.45,29.18 79.92,61.96 81.47,39.02 31.27,18.52 68.04,51.44 78.9,28.93 76.97,28.39 25.09,67.02 42.79,66.02 37.77,66.48 25.55,39.83 62.33,70.34 60.86,68.55 51.76,34.96 42.76,86.17 69.83,18.85 42.88,52.81 51.54,13.54 68.38,59.8 73.78,53.4 62.35,68.45 56.52,12.3 29.65,64.8 46.95,61.02 51.92,87.44 75.0,70.52 28.99,51.67 34.69,33.22 33.0,29.56 80.64,43.13 40.67,79.89 44.18,88.85 62.61,26.96 66.73,73.24 62.58,16.63 46.24,19.59 74.75,58.85" },
  red = { [1449] = "19.65,38.87 38.08,41.86 79.4,57.92 43.86,74.68 36.15,69.0 58.31,10.81 58.21,65.87 72.78,51.94 40.57,50.01 78.19,40.1 33.85,44.34 46.84,15.06 47.34,12.89 76.71,57.7 70.23,64.11 81.61,60.57 38.22,81.82 42.52,34.02 27.74,46.44 49.96,15.57 39.72,26.92 69.58,34.97 68.34,25.38 51.54,13.54" },
  yellow = { [1449] = "27.46,70.16 31.14,81.26 72.22,21.24 72.14,33.23 37.76,20.57 60.94,15.12 58.14,49.91 23.69,58.95 58.16,8.76 71.14,42.94 74.41,57.08 69.43,79.99 72.34,35.53 80.51,49.78 74.81,29.49 56.07,18.55 26.85,50.54 33.86,76.88 23.14,40.19 25.73,63.3 28.95,76.89 40.49,75.26 35.77,54.57 30.1,21.19 57.37,82.63 56.32,73.63 53.73,38.78 73.03,65.46 76.62,43.84 66.18,21.11 69.04,28.81 75.1,37.59 26.07,59.52 23.01,59.18 71.97,23.07 72.92,46.79 75.29,61.52 70.0,77.19 59.76,49.35" },
  root = { [1448] = "50.59,18.26 49.42,12.17 40.56,20.35" },
  -- (01/01/2027, « impossible de trouver les tubercules de navetille ? » : les places qu'une seule des deux bases connaît ne
  -- sont proposées qu'après toutes les sûres, et l'étiquette le dit)
  rootMaybe = { [1448] = "45.19,21.6 43.04,46.96 34.06,60.2 40.15,85.22" },
  dragonMaybe = { [1448] = "49.0,87.47 52.45,86.14 40.73,78.26 50.58,30.43" },
  -- (Ambre de sang : les monstres Crochebois. Fragments d'âme : les camps des monstres ordinaires qui en laissent le plus,
  -- 14 % ou mieux. Places et taux : QuestieDB Forever, GPL-3.0)
  amber = { [1448] = "57.82,18.49 59.26,20.25 57.23,21.94 55.47,16.62 56.55,17.91 55,19.63 54.39,16.92 58.06,20.35 58.44,22.41" },
  shard = { [1448] = "38.26,47.1 36.61,55.06 40.69,83.79 62.33,9.25 42.68,17.98 36.92,61.28 44.25,85.96 37.39,68.84 50.74,21.14 50.28,83.03 45.55,70.58 54.26,84.79 50.29,32.62 43.16,63.42 46.39,78.56 41.19,23.56 47.84,26.45 56.52,89.79 40.56,34.27 32.29,67.26 46.25,15.59 40.42,78.02 41.33,57.01 38.23,42.02" },
  dragon = { [1448] = "35.23,59.12 42.94,14.03" },
  heroes = { [1423] = "48.31,47.04 34.97,42.56 33.62,32.13 43.79,58.68 44.65,37.23 59.18,42.82 63.64,42.8 70.79,53.16 61.46,60.21 60.88,70.25 62.92,71.83 13.1,57.37 23.11,64.7 51.06,67.8 33.28,20.24 56.58,69.27 36.47,64.36 22.32,74.59 56.59,54.97 21.69,63.43 42.54,28.02 22.9,53.98 28.57,25.59 51.67,52.29", [1422] = "62.41,57.5 68.97,77.28 65.72,77.13 42.11,56.61 36.73,56.65 38.05,52.62 51.94,53.22 41.84,70.61 66.5,42.1 43.89,64.68 42.06,64.78 46.64,63.34 49.18,68.08 39.6,69.09 47.13,69.85 44.57,53.33 53.32,66.32 45.76,71.36 43.83,69.64 52.35,54.95 49.73,33.28" },
  west = { [1449] = "23.86,59.19" },
  east = { [1449] = "77.16,49.98" },
}
-- Une place où tu viens de passer n'est plus proposée pendant un moment : la flèche va à la suivante. « Passé » veut dire
-- allé jusqu'à la plante (17 m), puis reparti ou resté douze secondes : elle changeait dès 38 m, avant qu'on la voie.
local passed, reached = {}, {}
-- (stay : un camp de monstres, on y reste ; une plante ou un cristal déjà pris laisse la place au suivant)
local nearest
function nearest(spots, first, label, stay, rest, maybe, maybeLabel)
  local map, px, py = G.here()
  G.hasChoice()
  local onIt = map and spots[map] and px and py
  local list = onIt and spots[map] or spots[first]
  local t = GetTime and GetTime() or 0
  local best, far, any, anyFar
  for xs, ys in list:gmatch("([%d%.]+),([%d%.]+)") do
    local x, y = tonumber(xs), tonumber(ys)
    -- (les cartes sont une fois et demie plus larges que hautes)
    local d = onIt and math.sqrt(((x - px) * 1.5) ^ 2 + (y - py) ^ 2) or 0
    local key = (onIt and map or first) .. ":" .. xs .. ":" .. ys
    if onIt and not stay then
      if d < 0.45 then reached[key] = reached[key] or t end
      if reached[key] and (d > 1.1 or t - reached[key] > 12 or t < reached[key]) then passed[key], reached[key] = t, nil end
    end
    local free = not passed[key] or t - passed[key] > (rest or 300) or t < passed[key]
    if free and (not far or d < far) then best, far = { map = onIt and map or first, x = x, y = y, label = label }, d end
    if not anyFar or d < anyFar then any, anyFar = { map = onIt and map or first, x = x, y = y, label = label }, d end
  end
  -- Toutes les places sûres sont vides : les autres, sans jamais les faire passer pour sûres
  if not best and maybe then
    local p, _, free = nearest(maybe, first, maybeLabel or label, stay, rest)
    if free then return p, nil, true end
  end
  return best or any, nil, best ~= nil
end
G.nearest = nearest
local function countOf(id) return num(call("OwnedCount", id)) or 0 end
local function questDone(id) return ask(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted, id) == true end
local function bagStep(id, need, at, tipText, spots)
  local have = countOf(id)
  return { spots = spots, text = (G.itemName(id)), cur = math.min(have, need), need = need, done = have >= need, item = id, at = at, tip = tipText,
    where = have < need and at and G.mapName(at.map) or nil }
end
-- Ce qui précède une matière (rend les étapes, puis le lieu de la matière elle-même). Quantités : quêtes 4381 à 4386,
-- 2583 et 2603, 4108 et 5887 de classic-db ; donneurs et suites de quêtes : QuestieDB Forever.
local SALVE, SHARD, AMBER = 11516, 11515, 11503
local function felwood(spots, plants, label)
  return function()
    local pre = {}
    local horde = ask(UnitFactionGroup, "player") == "Horde"
    local who = horde and "Maybess Riverbreeze" or "Arathandris Silversky"
    local at = horde and { map = 1448, x = 46.75, y = 83.13, label = who } or { map = 1448, x = 54.15, y = 86.83, label = who }
    if countOf(SALVE) < plants then
      if not questDone(horde and 4102 or 4101) then
        -- Sa première quête (4102, Alliance 4101) : la prendre, quinze ambres de sang, les rapporter
        local q = horde and 4102 or 4101
        local title, on = G.questName(q), G.onQuest(q)
        local zone = G.mapName(1448)
        if not on then
          pre[1] = { text = title and string.format(L("Prends la quête « %s »", "Take the quest “%s”"), title) or string.format(L("Prends la première quête de %s", "Take the first quest of %s"), who),
            at = at, where = who .. (zone and (", " .. zone) or "") }
        end
        pre[#pre + 1] = bagStep(AMBER, 15, nearest(SPOTS.amber, 1448, (G.itemName(AMBER)), true),
          L("Sur les monstres Crochebois, au nord-est de Gangrebois.", "On the Warpwood elementals, in the north-east of Felwood."), SPOTS.amber)
        if on and not pre[#pre].done then pre[#pre].where = G.questWhere(q, 1448) end
        pre[#pre + 1] = { text = string.format(L("Rapporte l'ambre à %s", "Bring the amber to %s"), who), at = at }
      end
      pre[#pre + 1] = bagStep(SHARD, math.ceil((plants - countOf(SALVE)) / 2) * 6, nearest(SPOTS.shard, 1448, (G.itemName(SHARD)), true),
        L("Sur les monstres de Gangrebois, avec la balise cénarienne dans le sac. Mineur, herboriste, dépeceur ou enchanteur : tes trouvailles s'échangent aussi.",
          "On Felwood monsters, with the Cenarion Beacon in your bags. Miners, herbalists, skinners and enchanters can trade their finds too."), SPOTS.shard)
      pre[#pre + 1] = { text = string.format(L("Échange-les contre des baumes : %s", "Trade them for salves: %s"), who), cur = countOf(SALVE), need = plants, at = at }
    elseif ns:ConfortOn("goalsBank") and (num(call("OwnedCount", SALVE, true)) or 0) < plants then
      pre[#pre + 1] = bagStep(SALVE, plants) -- (les baumes sont à la banque : G.fetch le dit)
      pre[#pre].must = true
    end
    -- (une plante cueillie met près d'une heure à repousser)
    local at = nearest(SPOTS[spots], 1448, label(), false, 1800, SPOTS[spots .. "Maybe"], label() .. " " .. L("(endroit possible)", "(possible spot)"))
    return pre, at, SPOTS[spots]
  end
end
-- (01/01/2027, « rien ne me dit que je dois collecter des cristaux et le nombre » : l'échange est dit avec ses nombres, et
-- les matières déjà réunies restent cochées dessous. Un échange en donne six : quêtes 4381 à 4386 de Forever.)
local function crystals(a, aId, b, bId, pylon, label)
  return function()
    local pre = {}
    -- (ses quêtes dans l'ordre : les cristaux, les trois pylônes, la conclusion ; celle de ton journal est détaillée)
    local doing
    for _, q in ipairs({ 4284, 4285, 4287, 4288, 4321 }) do
      if not doing and not questDone(q) then doing = G.questSteps(q) end
    end
    if questDone(4321) then doing = nil
    elseif doing then for _, s in ipairs(doing) do pre[#pre + 1] = s end
    else
      local title
      for _, q in ipairs({ 4284, 4285, 4287, 4288, 4321 }) do if not title and not questDone(q) then title = G.questName(q) end end
      pre[1] = { where = title and string.format(L("Quête « %s »", "Quest “%s”"), title) or nil, text = L("Termine les quêtes de J.D. Collie sur les pylônes", "Complete J.D. Collie's pylon quests"), at = { map = 1449, x = 41.92, y = 2.7, label = "J.D. Collie" },
        tip = L("Au refuge des Marshal : « Cristaux de puissance », puis les trois pylônes.", "At Marshal's Refuge: “Crystals of Power”, then the three pylons.") }
    end
    pre[#pre + 1] = bagStep(aId, 10, nearest(SPOTS[a], 1449, (G.itemName(aId))), nil, SPOTS[a])
    pre[#pre + 1] = bagStep(bId, 10, nearest(SPOTS[b], 1449, (G.itemName(bId))), nil, SPOTS[b])
    return pre, nearest(SPOTS[pylon], 1449, label()), nil,
      string.format(L("Échange 10 × %s et 10 × %s : %s (tu en reçois 6)", "Trade 10 × %s and 10 × %s: %s (you get 6)"), (G.itemName(aId)), (G.itemName(bId)), label())
  end
end
local function bloodmage(who, x, y, ...)
  local list = { ... }
  return function()
    local pre = {}
    for i = 1, #list, 2 do pre[#pre + 1] = bagStep(list[i], list[i + 1], nil, L("Sur les bêtes des Terres foudroyées.", "On the beasts of the Blasted Lands.")) end
    local mats = {}
    for i = 1, #list, 2 do mats[#mats + 1] = list[i + 1] .. " × " .. (G.itemName(list[i])) end
    return pre, { map = 1419, x = x, y = y, label = who }, nil, string.format(L("Donne à %s : %s", "Give %s: %s"), who, table.concat(mats, ", "))
  end
end
local function dungeon(zone)
  return function()
    local map, x, y = ask(ns.InstanceEntrance, zone)
    return { G.group(zone) }, num(map) and num(x) and num(y) and { map = map, x = x, y = y, label = ns.Tr(ask(ns.InstanceName, zone) or "") } or nil
  end
end
local EAST, WEST = function() return L("Pylône de cristal est", "Eastern Crystal Pylon") end, function() return L("Pylône de cristal ouest", "Western Crystal Pylon") end
local function shade() return {}, { map = 1430, x = 50.1, y = 77.4, label = ask(ns.NpcName, 7370) or L("Âme errante", "Restless Shade") } end
local GET = {
  [11951] = felwood("root", 1, function() return L("Navetille corrompue", "Corrupted Whipper Root") end),
  [11952] = felwood("dragon", 4, function() return L("Dragon nocturne corrompu", "Corrupted Night Dragon") end),
  [11563] = crystals("green", 11185, "blue", 11184, "east", EAST),
  [11564] = crystals("red", 11186, "green", 11185, "west", WEST),
  [11567] = crystals("blue", 11184, "yellow", 11188, "east", EAST),
  [8411] = bloodmage("Bloodmage Drazial", 50.55, 14.2, 8392, 3, 8393, 2, 8394, 1),
  [8424] = bloodmage("Bloodmage Lynnore", 50.64, 14.3, 8396, 10, 8391, 2),
  [11751] = shade, [11752] = shade, [11753] = shade,
  [12938] = function() return {}, nearest(SPOTS.heroes, 1423, (G.itemName(12938))), SPOTS.heroes end,
  [12753] = dungeon(2057), [12735] = dungeon(9020172),
}
-- La quête d'un libram, étape par étape. Chaque matière a sa propre suite (une quête à faire avant, un échange) ; les suites
-- se font dans l'ordre qu'on veut : la plus proche de toi passe en tête, puis le reste, ce qui est réuni, et la livraison.
-- Le bloc reste court : la suite en cours n'y montre que ses deux prochaines étapes, la page les montre toutes (o.all).
local function libram(o, pick, quest, rows, g)
  local open, ready, all = {}, {}, {}
  for _, r in ipairs(rows) do
    local pre, at, spots, w, give = {}, nil, nil, nil, nil
    if (num(r.have) or 0) < r.n then
      if GET[r.id] then pre, at, spots, give = GET[r.id]()
      elseif not r.bound then w = G.where(r.id); at = w.at end
    end
    local price = not r.bound and num(call("AHPrice", r.id))
    local s = bagStep(r.id, r.n, at,
      (r.how or "") .. (price and price > 0 and ns.MoneyText and ("\n" .. L("Hôtel des ventes : ", "Auction house: ") .. ns.MoneyText(price)) or ""), spots)
    if give and not s.done then
      s.where = give
      s.tip = give .. (s.tip and s.tip ~= "" and (".\n" .. s.tip) or "")
    end
    if w and not s.done then
      s.where, s.how = w.text, w.how
      s.cost = w.unit and w.unit * (s.need - s.cur) or nil
      if w.how == "ah" or G.inMail(r.id) >= s.need - s.cur then G.market(s, r.id, s.need - s.cur, w.unit); at = s.at end
    end
    if s.done then ready[#ready + 1] = s
    else
      -- (où commencer : la première étape de la suite qu'on sait situer)
      local c = { key = r.id, at = nil, late = s.how == "ah", steps = {} }
      for _, p in ipairs(pre) do c.steps[#c.steps + 1] = p end
      c.steps[#c.steps + 1] = s
      for _, p in ipairs(c.steps) do if not p.done and p.at then c.at = p.at break end end
      c.pre, c.last = pre, s
      open[#open + 1] = c
    end
  end
  local lead = G.near(g, open)
  if lead then table.insert(open, 1, table.remove(open, lead)) end
  local had = {}
  for i, c in ipairs(open) do
    local n = 0
    for _, p in ipairs(c.pre) do
      all[#all + 1] = p
      if i == 1 and not p.done and n < 2 then n = n + 1; o.steps[#o.steps + 1] = p end
      -- (une matière de l'échange déjà réunie reste, cochée, avec son nombre)
      if i == 1 and p.done and p.item and p.need then had[#had + 1] = p end
    end
    all[#all + 1] = c.last
    o.steps[#o.steps + 1] = c.last
  end
  for _, p in ipairs(had) do p.short = p.text .. L(" : ", ": ") .. p.cur .. "/" .. p.need; o.steps[#o.steps + 1] = p end
  for _, s in ipairs(ready) do o.steps[#o.steps + 1] = s; all[#all + 1] = s end
  if #open > 0 then o.now = 1 end
  o.all = all
  local west = pick.item >= 18329
  local stats = not west and pick.item >= 11645 and call("EnchantStatsText", pick)
  local map2, x2, y2
  if west then
    map2, x2, y2 = ask(ns.InstanceEntrance, 9025572)
    local group = G.group(9025572)
    o.steps[#o.steps + 1] = group; all[#all + 1] = group
  end
  o.steps[#o.steps + 1] = { text = west and L("Apporte tout à Lydros, à Hache-tripes Ouest", "Bring everything to Lydros, in Dire Maul West")
      or string.format(L("Apporte tout à Mathredis Firestar, avec %d po", "Bring everything to Mathredis Firestar, with %dg"), math.floor(quest.gold / 10000))
        .. (ns.isStr(stats) and stats ~= "" and string.format(L(" (choisis %s)", " (pick %s)"), ns.Tr(stats)) or ""),
    at = not west and { map = 1428, x = 64.99, y = 23.58, label = "Mathredis Firestar" }
      or num(map2) and { map = map2, x = x2, y = y2, label = L("Hache-tripes", "Dire Maul") } or nil }
  all[#all + 1] = o.steps[#o.steps]
end

-- La fiche de la pièce, dans Équipement
local function openSlot(slot)
  local H = ns.HubEnv
  ns:ShowHub("gear")
  if H and H.hub then H.hub.planTab, H.hub.selKey = "detail", "slot:" .. slot end
  ns:ShowHub("gear")
end
function G.kinds.ench(g)
  local slot = g.id
  local x = adviceFor(slot)
  local o = { icon = ENCH_ICON, steps = {}, page = "enchants", open = function() openSlot(slot) end }
  if not x then
    o.title = L("Enchantement · ", "Enchant · ") .. slotName(slot)
    o.steps[1] = { text = L("Équipe d'abord une pièce à cet emplacement", "Equip a piece in this slot first") }
    return o
  end
  local pick = call("EnchantPick", x)
  -- (un arcanum, un renfort : son nom est celui de son objet, attendu du jeu comme les autres)
  for _, e in pairs({ pick or false, x.cur or false }) do if e and (e.item or 0) > 0 then G.itemName(e.item) end end
  if x.status == "ok" or not pick then
    local cur = x.cur or pick
    o.title = (cur and call("EnchantName", cur) or L("Enchantement", "Enchant")) .. " · " .. slotName(slot)
    o.done = true
    o.steps[1] = { text = x.status == "ok" and L("Il est posé sur ta pièce", "It is on your piece") or L("Rien de mieux à poser ici", "Nothing better to put here"), done = true }
    return o
  end
  o.title = (call("EnchantName", pick) or L("Enchantement", "Enchant")) .. " · " .. slotName(slot)
  o.icon = ask(ns._EnchantIcon, pick) or ENCH_ICON
  do
    local what = call("EnchantStatsText", pick)
    what = ns.isStr(what) and what ~= "" and ns.Tr(what) or nil
    o.reward = what and { text = what } or nil
    o.story = string.format(L("L'enchantement conseillé pour cet emplacement (%s). Réunis ses matières dans l'ordre que tu veux, puis fais-le poser.", "The enchant advised for this slot (%s). Gather its materials in any order, then have it put on."), slotName(slot))
  end
  local needs = call("EnchantNeeds", pick)
  if type(needs) == "table" and type(needs.quest) == "table" and pick.item and #(needs.rows or {}) > 0 then
    o.story = string.format(L("Un arcanum pour cet emplacement (%s) : la quête d'un libram, avec ses matières et ce qu'il faut faire avant de pouvoir les ramasser.", "An arcanum for this slot (%s): a libram's quest, with its materials and what must be done before you can pick them up."), slotName(slot))
    o.quest = true -- (c'est une vraie quête du jeu : ses matières vont avec les objets de quête — G.wants)
    libram(o, pick, needs.quest, needs.rows, g)
    return o
  end
  for i, r in ipairs(type(needs) == "table" and needs.rows or {}) do
    if i > 6 then break end
    o.steps[#o.steps + 1] = G.mat(r.id, r.n, r.have) -- (combien, où, à quel prix : ButsOu.lua)
  end
  -- Qui le pose : toi, un de tes personnages, la guilde ; sinon comment avoir la recette ou l'objet
  -- (la page liste les matières sous ce texte ; ici elles sont au-dessus : la phrase « dans la liste » n'a pas sa place)
  local how = plain(call("EnchantHowTo", pick)):gsub(" Apporte%-lui tout ce qui est dans la liste%.", "")
  local makers = call("EnchantMakers", pick)
  local last
  if type(needs) == "table" and needs.all and pick.item and needs.rows[1] and needs.rows[1].id == pick.item then
    last = L("Utilise-le depuis tes sacs, puis clique la pièce", "Use it from your bags, then click the piece")
  elseif how:find("Tu sais le faire", 1, true) then last = L("Pose-le sur ta pièce", "Put it on your piece")
  elseif type(makers) == "table" and makers[1] then
    last = string.format(L("Demande-le à %s", "Ask %s for it"), makers[1].name) .. (makers[1].online and L(" (en ligne)", " (online)") or "")
      .. (#makers > 1 and (L(" ou ", " or ") .. ns.N(#makers - 1, L("autre de la guilde", "other in the guild"), L("autres de la guilde", "others in the guild"))) or "")
  elseif how:find("recette", 1, true) then last = string.format(L("Fais-le poser par un artisan (%s)", "Have a crafter put it on (%s)"), ns.Tr(how))
  elseif how ~= "" then last = ns.Tr(how)
  else last = L("Fais-le poser par un artisan", "Have a crafter put it on") end
  o.steps[#o.steps + 1] = { text = last }
  return o
end

---------------------------------------------------------------------------
-- Le plan de métier suivi
---------------------------------------------------------------------------
function G.kinds.prof(g)
  local line = g.id
  local label = ask(ns.RecipeLineLabel, line) or L("Métier", "Profession")
  local o = { title = label, icon = ask(ns.RecipeLineIcon, line) or "Interface\\Icons\\INV_Misc_Note_01", steps = {}, page = "plan" }
  local act, p, rank = ask(ns._PlanNow)
  if not (type(act) == "table" and type(p) == "table" and p.line == line) then
    o.steps[1] = { text = L("Plan arrêté", "Plan stopped") }
    return o
  end
  o.title = label .. L(" : ", ": ") .. tostring(p.to)
  if act.done then
    o.done = true
    o.steps[1] = { text = string.format(L("%s est à %d", "%s is at %d"), label, num(rank) or p.to), done = true }
    return o
  end
  local text = ns.Tr(act.title or "")
  if ns.isStr(act.sub) and act.sub ~= "" then text = text .. " · " .. ns.Tr(act.sub) end
  local at = type(act.button) == "table" and type(act.button.place) == "table" and act.button.place or nil
  o.steps[1] = { text = text, at = at and num(at.map) and num(at.x) and num(at.y) and at or nil }
  local shown = 0
  for _, m in ipairs(type(act.mats) == "table" and act.mats or {}) do
    if (num(m.have) or 0) < (num(m.need) or 0) and shown < 5 then
      shown = shown + 1
      o.steps[#o.steps + 1] = G.mat(m.id, m.need, m.have)
    end
  end
  -- (tout y est, mais à la banque : chaque matière à y prendre — G.fetch)
  for _, m in ipairs(act.bank and ns:ConfortOn("goalsBank") and type(act.mats) == "table" and act.mats or {}) do
    if (num(call("OwnedCount", m.id, true)) or 0) < (num(m.need) or 0) then
      local s = G.mat(m.id, m.need, m.have)
      s.must = true
      o.steps[#o.steps + 1] = s
    end
  end
  -- (il manque des matières : c'est elles qu'on cherche d'abord)
  if shown > 0 and not o.steps[1].at then o.now = G.pick(o.steps, g, 2) end
  o.steps[#o.steps + 1] = { text = L("Compétence", "Skill"), cur = num(rank) or 0, need = p.to }
  o.reward = { text = string.format(L("%s à %d", "%s at %d"), label, p.to) }
  o.story = string.format(L("Monter %s jusqu'à %d, au moins cher. L'étape change toute seule avec ta compétence.", "Raise %s to %d, as cheaply as possible. The step changes by itself with your skill."), label, p.to)
    .. (ns.isStr(act.next) and act.next ~= "" and ("\n" .. ns.Tr(act.next)) or "")
  o.cost = num(act.left) and act.left > 0 and act.left or nil
  return o
end

---------------------------------------------------------------------------
-- La réputation suivie
---------------------------------------------------------------------------
local function standingName(st)
  local n = st and _G["FACTION_STANDING_LABEL" .. st]
  return ns.isStr(n) and n or nil
end
-- Le donneur le plus proche de toi (à égalité : toujours le même)
local function nearestGiver(list)
  G.hasChoice()
  local ids = {}
  for npc in pairs(list) do ids[#ids + 1] = npc end
  table.sort(ids, function(a, b) return tostring(a) < tostring(b) end)
  local best, far
  for _, npc in ipairs(ids) do
    local who = ask(ns.RepNpc, npc)
    if type(who) == "table" and num(who.map) and num(who.x) and who.x > 0 then
      local at = { map = who.map, x = who.x, y = who.y, label = who.name or who.fr or who.en }
      local d = G.way(at)
      if not far or d < far then best, far = at, d end
    end
  end
  return best
end
-- Une réputation à atteindre pour acheter quelque chose (01/01/2027, « pas de guide ? le suivi n'indique rien » : la
-- chevalière des Guetteurs disait « exalté, tu es neutre » et rien d'autre). Les étapes : où tu en es en points, puis ce
-- qu'il y a à faire maintenant — un apport que tu as déjà, un donneur de quêtes, le raid ou le champ de bataille qui la
-- donne, ce qui se rend en boucle, les monstres. Rend true quand le rang est atteint.
local TOTAL = { [5] = 3000, [6] = 9000, [7] = 21000, [8] = 42000 } -- (points depuis le début de Neutre : règle du jeu)
-- Les Guetteurs : tout se gagne dans les profondeurs des Saisons. Les monstres s'arrêtent à Amical, les boss continuent
-- (guides de Forever, décembre 2026 : d'accord entre eux, mais pas sur le nombre de points par boss ; on n'en donne pas)
local RAID_REP = { [2819] = { zone = 16871, trash = 5 } }
local BG_REP = { [509] = 1461, [510] = 1461, [889] = 1460, [890] = 1460, [729] = 1459, [730] = 1459 } -- (cartes)
local DARKSPEAR = { [2798] = true, [2799] = true }
local function factionName(fid)
  local _, name = ask(ns._FactionProgress, fid)
  return ns.isStr(name) and name or ask(ns.FactionName, fid) or L("la faction", "the faction")
end
function G.repSteps(steps, fid, need)
  local st, _, cur, max = ask(ns._FactionProgress, fid)
  st, cur, max = num(st) or num(ask(ns.FactionStanding, ns, fid)), num(cur), num(max)
  local name, rank = factionName(fid), standingName(need) or "?"
  local text = string.format(L("Deviens %s · %s", "Become %s · %s"), rank, name)
  if st and st >= need then steps[#steps + 1] = { text = text, done = true } return true end
  local first = { text = text, rep = fid, done = false }
  steps[#steps + 1] = first
  if st and TOTAL[need] then
    local got = st >= 4 and (TOTAL[st] or 0) + (cur or 0) or 0
    first.cur, first.need = math.min(got, TOTAL[need]), TOTAL[need]
    first.tip = string.format(L("Rang actuel : %s", "Current rank: %s"), (standingName(st) or "?") .. (cur and max and max > 0 and string.format(" (%s/%s)", ns.BigNum(cur), ns.BigNum(max)) or ""))
  end
  local from = #steps
  -- Ce que tu peux déjà rendre
  for _, t in ipairs(ask(ns.RepTurnIns, fid) or {}) do
    if t.have then
      -- (à la banque : à prendre avant d'aller le rendre — G.fetch)
      if ns:ConfortOn("goalsBank") and num(t.n) and (num(call("OwnedCount", t.item, true)) or 0) < t.n then
        steps[#steps + 1] = { text = (G.itemName(t.item)), item = t.item, cur = t.n, need = t.n, done = true, must = true }
      end
      steps[#steps + 1] = { text = string.format(L("Rends : %s", "Hand in: %s"), (G.itemName(t.item))), at = t.at, item = t.item,
        where = (t.at and t.at.label and (t.at.label .. " · ") or "") .. "+" .. ns.BigNum(t.pts) }
    end
  end
  -- Les quêtes à prendre maintenant
  local list, n = ask(ns._RepGivers, fid)
  n = num(n) or 0
  local giver = n > 0 and type(list) == "table" and nearestGiver(list) or nil
  if giver then
    steps[#steps + 1] = { at = giver, where = G.mapName(giver.map),
      text = giver.label and string.format(L("%s a une quête pour toi", "%s has a quest for you"), giver.label) or L("Un donneur de quêtes a quelque chose pour toi", "A quest giver has something for you"),
      tip = n > 1 and string.format(L("%d donneurs de quêtes ont quelque chose pour toi : le plus proche d'abord.", "%d quest givers have something for you: the closest first."), n) or nil }
  end
  local raid, bg = RAID_REP[fid], BG_REP[fid]
  if raid then
    local info = ns.INSTANCE_INFO and ns.INSTANCE_INFO[raid.zone]
    local lvl = num(ask(UnitLevel, "player")) or 60
    if info and lvl < info[1] then steps[#steps + 1] = { text = L("Niveau", "Level"), cur = lvl, need = info[1] } end
    steps[#steps + 1] = G.group(raid.zone)
    local door, place = G.entrance(raid.zone), ns.Tr(ask(ns.InstanceName, raid.zone) or "?")
    steps[#steps + 1] = { text = string.format(L("Va à : %s", "Go to: %s"), place), at = door, done = G.inside(raid.zone), zid = raid.zone }
    local low = (st or 4) < raid.trash
    steps[#steps + 1] = { text = low and L("Bats ses monstres et ses boss", "Defeat its monsters and bosses") or L("Bats ses boss", "Defeat its bosses"), at = door, zid = raid.zone,
      where = low and string.format(L("Les monstres en donnent jusqu'à %s, les boss ensuite", "Monsters give some until %s, then the bosses"), standingName(raid.trash) or "?")
        or string.format(L("À partir de %s, seuls les boss en donnent", "From %s on, only the bosses give some"), standingName(raid.trash) or "?") }
    for _, t in ipairs(ask(ns.RepTurnIns, fid) or {}) do
      if not t.have then
        steps[#steps + 1] = { text = (G.itemName(t.item)), cur = 0, need = t.n, item = t.item, quiet = true, zid = raid.zone,
          where = string.format(L("Butin du raid, à rendre à %s : +%s", "Raid loot, hand in to %s: +%s"), t.at and t.at.label or name, ns.BigNum(t.pts)),
          tip = string.format(L("Butin du raid, à rendre à %s : +%s", "Raid loot, hand in to %s: +%s"), t.at and t.at.label or name, ns.BigNum(t.pts)) }
      end
    end
  elseif bg or DARKSPEAR[fid] then
    local where = bg and G.mapName(bg) or DARKSPEAR[fid] and ns.Tr("Îles des Sombrelances") or nil
    steps[#steps + 1] = { text = where and string.format(L("Joue des parties : %s", "Play games: %s"), where) or L("Joue des parties sur son champ de bataille", "Play games on its battleground"), zoneText = where }
  end
  -- Ce qui se rend en boucle, puis les monstres : jusqu'au rang suivant
  for i, s in ipairs(ask(ns.RepBest, fid, st, cur, max) or {}) do if i <= 2 then steps[#steps + 1] = s end end
  if #steps == from then
    local where = ask(ns.RepQuestPlaces, fid)
    if ns.isStr(where) then steps[#steps + 1] = { text = L("Fais ses quêtes", "Do its quests"), where = where } end
  end
  first.quiet = #steps > from or nil -- (l'étape en cours : ce qu'il y a à faire, pas le total)
  return false
end
-- Chez qui l'acheter, et contre quoi (RepReqsData.lua). ok : le rang est atteint, la flèche peut y mener.
function G.repBuy(steps, id, fid, ok)
  local who, copper, mats = ((ns.REP_SOLD or {})[id] or ""):match("^([%d,]+)|(%d*)|(.*)$")
  local horde = ask(UnitFactionGroup, "player") == "Horde"
  local list = {}
  for n, v in pairs(ns.REP_SELLERS or {}) do
    local sells = who and ("," .. who .. ","):find("," .. n .. ",", 1, true) or not who and v[1] == fid
    if sells and (v[2] == "" or (v[2] == "H") == horde) then list[#list + 1] = { npc = n, map = v[3], x = v[4], y = v[5], label = ask(ns.NpcName, n) or v[6] } end
  end
  table.sort(list, function(a, b) return a.npc < b.npc end)
  for m, n in (mats or ""):gmatch("(%d+)%*(%d+)") do steps[#steps + 1] = G.mat(tonumber(m), tonumber(n)) end
  local best, far
  if who or #list == 1 then
    if #list > 1 then G.hasChoice() end
    for _, v in ipairs(list) do local d = G.way(v); if not far or d < far then best, far = v, d end end
  end
  copper = tonumber(copper)
  local zone = best and G.mapName(best.map)
  local price = copper and copper > 0 and ns.MoneyText and ns.MoneyText(copper) or nil
  steps[#steps + 1] = { text = best and string.format(L("Achète-la à %s", "Buy it from %s"), best.label) or L("Achète-la à l'intendant de la faction", "Buy it from the faction's quartermaster"),
    at = ok and best and { map = best.map, x = best.x, y = best.y, label = best.label } or nil, cost = price and copper or nil, seller = best or nil,
    where = zone and (zone .. (price and (" · " .. price) or "")) or price,
    tip = not who and best and L("Son prix n'est pas encore connu : il se lit chez cet intendant.", "Its price is not known yet: see it at this quartermaster.") or nil }
end
function G.kinds.rep(g)
  local fid = g.id
  local st, name, cur, max = ask(ns._FactionProgress, fid)
  name = ns.isStr(name) and name or ask(ns.FactionName, fid) or L("Réputation", "Reputation")
  local o = { title = name, icon = ask(ns._FactionIcon, fid) or "Interface\\Icons\\INV_Misc_Note_02", steps = {}, page = "reps" }
  if num(st) and st >= 8 then
    o.done = true
    o.steps[1] = { text = standingName(8) or L("Exalté", "Exalted"), done = true }
    return o
  end
  local label = standingName(st) or L("Ta réputation", "Your standing")
  o.steps[1] = { text = label, cur = num(cur), need = num(cur) and num(max) or nil }
  local list, n = ask(ns.RepWatchGivers)
  n = num(n) or 0
  if type(list) == "table" and n > 0 then
    local at = nearestGiver(list)
    o.steps[2] = { at = at, short = n > 1 and string.format(L("%d donneurs de quêtes pour toi", "%d quest givers for you"), n) or nil, text = n > 1 and string.format(L("%d donneurs de quêtes ont quelque chose pour toi", "%d quest givers have something for you"), n)
      or (at and at.label and string.format(L("%s a une quête pour toi", "%s has a quest for you"), at.label) or L("Un donneur de quêtes a quelque chose pour toi", "A quest giver has something for you")) }
  else
    o.steps[2] = { text = L("Aucune quête à prendre pour l'instant", "No quest to take for now"), quiet = true }
  end
  -- Les meilleures façons de la monter, après les quêtes : ce qui s'échange encore et encore, puis les monstres
  for i, s in ipairs(ask(ns.RepBest, fid, st, num(cur), num(max)) or {}) do
    if i <= 2 then o.steps[#o.steps + 1] = s end
    o.full = o.full or {}
    o.full[i] = s
  end
  o.now = G.pick(o.steps, g, 2) or 1
  local left = ask(ns._RepToExalted, st, num(cur), num(max))
  o.reward = { text = string.format(L("Exalté : %s", "Exalted: %s"), name) }
  o.story = (num(left) and string.format(L("Encore %s points jusqu'à Exalté. ", "%s points left to Exalted. "), ns.BigNum(left)) or "")
    .. L("Fais d'abord les quêtes : elles rapportent le plus. Ensuite, choisis ce qui te plaît dans la liste.", "Do the quests first: they give the most. Then pick what you like from the list.")
  return o
end

---------------------------------------------------------------------------
-- Les reflets : le plan de métier et la réputation que tu suis sont toujours dans la liste, et rien d'autre de leur sorte
---------------------------------------------------------------------------
local MIRROR = G.mirror
MIRROR.prof, MIRROR.rep = true, true
local function wanted()
  local p = ask(ns.PlanFollowed)
  return { prof = type(p) == "table" and p.on and num(p.line) or nil, rep = num(ask(ns.RepWatched)) }
end
function G.sync()
  if not (ns.db and ns.charKey) then return end
  local l, want, moved = G.list(), wanted(), false
  local have = {}
  for i = #l, 1, -1 do
    local g = l[i]
    if MIRROR[g.kind] then
      if g.id == want[g.kind] and not have[g.kind] then have[g.kind] = true
      else table.remove(l, i); moved = true end
    end
  end
  for _, kind in ipairs({ "prof", "rep" }) do
    if want[kind] and not have[kind] then l[#l + 1] = { kind = kind, id = want[kind], t = time and time() or 0 }; moved = true end
  end
  if moved then G.changed() end
end
-- Ne plus suivre, depuis le bloc : un reflet arrête ce qu'il reflète
function G.unfollow(g)
  if g.kind == "prof" then
    if ns.PlanGuideStop then pcall(ns.PlanGuideStop, ns) end
    G.sync()
  elseif g.kind == "rep" then
    if ns.RepWatch and ask(ns.RepWatched) == g.id then pcall(ns.RepWatch, g.id) end
    G.sync()
  end
  if G.get(g.kind, g.id) then G.remove(g.kind, g.id) end
end
-- Suivre plusieurs objectifs d'un coup, ou ne plus les suivre (page « Mes enchantements ») ; rend combien ont changé,
-- et combien n'ont pas pu être suivis faute de place (G.MAX)
function G.followMany(kind, ids, on)
  local n, full = 0, 0
  for _, id in ipairs(ids or {}) do
    if on then
      local ok, why = G.add(kind, id)
      if ok then n = n + 1 elseif why == "full" then full = full + 1 end
    elseif G.remove(kind, id) then n = n + 1 end
  end
  if on and n > 0 then -- (la flèche part vers le premier qui a un lieu)
    for _, id in ipairs(ids) do local g = G.has(kind, id) and G.get(kind, id); if g and G.steps(g).at then G.go(g, true) break end end
  end
  return n, full
end
-- Tous suivis ? (ceux qui ne tiennent plus dans la liste pleine ne comptent pas : le bouton doit pouvoir les retirer)
function G.hasAll(kind, ids)
  if not ids or #ids == 0 then return false end
  local some, room = false, G.room()
  for _, id in ipairs(ids) do
    if G.has(kind, id) then some = true elseif room > 0 then return false end
  end
  return some
end

ns.ConfortEvent("goals", { "PLAYER_ENTERING_WORLD", "SKILL_LINES_CHANGED", "NEW_RECIPE_LEARNED" }, function(event)
  -- (l'équipement, les sacs et les quêtes sont déjà écoutés par le moteur ; pas d'évènement qui tombe sans cesse ici)
  pcall(G.sync)
  if G.soon then G.soon(event) end
end)
