local _, ns = ...

-- FORGEVER — Tes objectifs, suivis comme des quêtes (31/12/2026 : « j'aimerais que le fait de vouloir obtenir un
-- équipement, un enchantement, monter un métier… puisse avoir son propre suivi comme une quête, ainsi que les repères
-- directionnels pour guider le joueur. Ça doit être super intuitif, comme si l'on faisait réellement une quête du jeu »).
-- Choix du joueur : un bloc sous les quêtes du jeu, des étapes comme une quête, le guidage au clic, l'équipement d'abord.
--
-- Ici : le moteur, sans rien à l'écran (le bloc : ButsEcran.lua).
--   · un objectif = { kind = "item", id, t = date, done = date une fois atteint } gardé par personnage (db.goals) ;
--   · ses étapes viennent de la source de l'objet, celle que l'addon connaît déjà (Items.lua) : donjon et boss, quête et
--     son donneur, marchand et réputation, fabrication et ses matières, rang JcJ. Rien d'inventé : une étape sans lieu
--     connu n'a pas de repère ;
--   · l'étape en cours est la première qui reste à faire ; l'objectif est atteint quand la pièce est à toi ;
--   · mettre une pièce dans ta liste de souhaits la suit (réglage) ; l'en retirer ne la suit plus.
--   · comme une quête, un objectif peut rester dans le journal sans être suivi (off = true, 01/01/2027) : rien à l'écran, ni
--     flèche ni points sur la carte, mais il avance et se remet d'un clic. « Abandonner » le retire pour de bon.
-- Les autres sortes (enchantements, métiers, réputations) s'ajoutent par G.kinds, sans toucher au bloc.

local G = { kinds = {}, MAX = 12, TOTAL = 30 } -- (suivis à l'écran ; gardés en tout, journal compris)
ns.Goals = G

ns.ConfortDefine("cadres", "Objectifs à l'écran", {
  { key = "goals", label = "Tes objectifs suivis comme des quêtes", desc = "Sous les quêtes du jeu : les pièces que tu veux obtenir, avec leurs étapes. Un clic sur un objectif lance la flèche et le chemin.", def = true },
  { key = "goalsWish", parent = "goals", label = "Suivre ce que j'ajoute à ma liste de souhaits", desc = "Une pièce ajoutée à ta liste de souhaits devient un objectif à l'écran.", def = true },
  { key = "goalsLog", parent = "goals", label = "Tes objectifs dans le journal des quêtes", desc = "Une rubrique « FORGEVER » sous tes quêtes. Un clic ouvre la page de l'objectif : explication, étapes, récompense. Une case le suit à l'écran ou non.", def = true },
  { key = "goalsSound", parent = "goals", label = "Son quand un objectif est atteint", desc = "Le son d'une quête terminée, quand la pièce est à toi.", def = true },
})

local function L(fr, en) return ns.FrEn(fr, en) end
local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(f, ...)
  if ok then return a, b, c, d end
end
local function call(name, ...) return ask(ns[name], ns, ...) end -- (méthode de l'addon, sans erreur si son module n'est pas chargé)
local function fn(name, ...) return ask(ns[name], ...) end
function G.on() return ns:ConfortOn("goals") end

---------------------------------------------------------------------------
-- La liste, par personnage
---------------------------------------------------------------------------
local function store()
  if not (ns.db and ns.charKey) then return {} end
  ns.db.goals = type(ns.db.goals) == "table" and ns.db.goals or {}
  local l = ns.db.goals[ns.charKey]
  if type(l) ~= "table" then l = {}; ns.db.goals[ns.charKey] = l end
  return l
end
function G.list() return store() end
-- Un objectif se montre si sa sorte est là (elle peut venir d'un module décoché) et allumée : G.shown[sorte] = fonction
G.shown = {}
function G.visible(g)
  local on = G.shown[g.kind]
  return G.kinds[g.kind] ~= nil and (not on or on() and true or false)
end
local guided -- l'objectif que la flèche suit : { g = objectif, at = lieu donné à la flèche, chosen = l'étape choisie par le joueur }
function G._lead() return guided end
local function find(kind, id)
  for i, g in ipairs(store()) do if g.kind == kind and g.id == id then return g, i end end
end
function G.get(kind, id) return (find(kind, id)) end -- (gardé, suivi ou non)
-- Gardé dans le journal sans être suivi. Journal coupé (réglage) : il n'y aurait plus d'endroit pour le reprendre, il
-- revient donc à l'écran.
function G.keeps() return ns:ConfortOn("goalsLog") and true or false end
function G.isOff(g) return g.off == true and G.keeps() end
function G.has(kind, id) local g = find(kind, id); return g ~= nil and not G.isOff(g) end -- (suivi)

local subs = {}
function G.onChange(f) subs[#subs + 1] = f end
local cache = {} -- [objectif] = ses étapes, jusqu'au prochain changement
local lastSig -- ce que montrait la liste à la dernière relecture (G.refresh) : identique, rien n'est redessiné
local function changed()
  cache = {}
  lastSig = nil
  for _, f in ipairs(subs) do pcall(f) end
end
G.changed = changed

---------------------------------------------------------------------------
-- La pièce est-elle à toi ? « worn » (sur toi), « bags » (sacs ou banque), nil
---------------------------------------------------------------------------
local wornAt, wornIds = -1e9, {}
local function owned(id)
  local now = GetTime and GetTime() or 0
  if now - wornAt > 1 or now < wornAt then
    wornAt, wornIds = now, {}
    local eq = call("Equipped")
    for _, l in pairs(type(eq) == "table" and eq.links or {}) do local w = ns.GetItemID(l); if w then wornIds[w] = true end end
  end
  if wornIds[id] then return "worn" end
  local n = call("OwnedCount", id)
  return num(n) and n > 0 and "bags" or nil
end
G.owned = owned
function G.forget() wornAt = -1e9; cache = {} end -- (tests, et après un changement d'équipement)

---------------------------------------------------------------------------
-- Nom, icône et qualité d'une pièce
---------------------------------------------------------------------------
local waiting, asked = {}, {} -- noms attendus du jeu ; objets déjà demandés (une seule demande par objet et par session)
-- L'annonce du jeu peut nous échapper (arrivée avant que les objectifs écoutent, juste après un /reload : « Objet en
-- chargement… » restait à l'écran, 02/01/2027) : les noms attendus sont aussi relus, de plus en plus espacés, puis on cesse
local LOOKS, looking = { 1, 1, 2, 4, 8, 15, 30 }, 0
local function lookAgain()
  if looking > 0 or not (C_Timer and C_Timer.After) then return end
  local function look()
    local came, left = false, false
    for id in pairs(waiting) do
      local name = ask((C_Item and C_Item.GetItemInfo) or GetItemInfo, id)
      if ns.isStr(name) and name ~= "" then waiting[id] = nil; came = true else left = true end
    end
    if came then G.soon("NAMES") end
    looking = looking + 1
    if not left or not LOOKS[looking] then looking = 0 return end
    C_Timer.After(LOOKS[looking], look)
  end
  looking = 1
  C_Timer.After(LOOKS[1], look)
end
local function itemName(id)
  local name, _, q = ask((C_Item and C_Item.GetItemInfo) or GetItemInfo, id)
  local d = ns.DBItem and ns.DBItem(id)
  if ns.isStr(name) and name ~= "" then waiting[id] = nil; return name, num(q) or (d and d.q) or 2 end
  if not asked[id] then
    asked[id], waiting[id] = true, true
    ask(C_Item and C_Item.RequestLoadItemDataByID, id)
    lookAgain()
  end
  return fn("KeptItemName", id) or L("Objet en chargement…", "Loading item…"), d and d.q or 2
end
local function itemIcon(id)
  return ask((C_Item and C_Item.GetItemIconByID) or GetItemIcon, id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end
G.itemName = itemName

---------------------------------------------------------------------------
-- Les étapes d'une pièce, d'après sa source. Une étape : { text, done, at = { map, x, y, label }, cur, need }
---------------------------------------------------------------------------
local function place(map, x, y, label)
  if num(map) and num(x) and num(y) then return { map = map, x = x, y = y, label = label } end
end
local function entrance(zone)
  local map, x, y = fn("InstanceDoor", zone, G.way)
  if not map and ns.WingParent then map, x, y = fn("InstanceEntrance", ns.WingParent(zone)) end
  -- (le donjon entier, quand seules ses ailes ont une entrée notée)
  local wings = not map and ns.INSTANCE_WINGS and ns.INSTANCE_WINGS[zone]
  if wings and wings[1] then map, x, y = fn("InstanceEntrance", wings[1].zid) end
  return map, x, y
end
-- Es-tu dans cette instance (ou une autre aile de la même) ?
local function insideOf(zone)
  local here = fn("InstanceByMap")
  if not here then return false end
  local parent = ns.WingParent or function(z) return z end
  return here == zone or parent(here) == parent(zone)
end
G.inside = insideOf
function G.entrance(zone, label)
  local map, x, y = entrance(zone)
  return place(map, x, y, label or ns.Tr(fn("InstanceName", zone) or ""))
end
local function npcPlace(id, label)
  local n = fn("RecipeNpc", id)
  if type(n) == "table" then return place(n.map, n.x, n.y, label or n.name or n.fr or n.en) end
end

local BY = {}
-- Butin d'un donjon ou d'un raid
function BY.d(d, a, b, c, steps)
  local zone = tonumber(a)
  if zone and ns.WingOf then zone = ns.WingOf(zone, "d", b) or zone end
  local name = zone and fn("InstanceName", zone) or fn("ZoneName", a)
  if b == "-1" then b = fn("LearnedBoss", d.id) or b end
  local boss = fn("NpcName", b)
  local token = ns.TOKEN_ITEMS and ns.TOKEN_ITEMS[d.id]
  name = name and ns.Tr(name) -- (les ailes n'ont que leur nom français : « Stratholme – Vivante »)
  local known = zone and ns.INSTANCE_INFO and ns.INSTANCE_INFO[zone]
  if known and name then
    local map, x, y = entrance(zone)
    local open = call("InstanceOpen", zone)
    steps[#steps + 1] = G.group(zone) -- (à plusieurs : ButsOu.lua)
    steps[#steps + 1] = { text = string.format(L("Va à : %s", "Go to: %s"), name) .. (open == false and L(" (pas encore ouvert)", " (not open yet)") or ""),
      done = insideOf(zone), at = place(map, x, y, name), zid = zone }
  end
  local p = boss and tonumber(b) and ask(ns.DropChance, tonumber(b), token or d.id)
  local chance = num(p) and (" · " .. (fn("ChanceText", p) or (math.floor(p + 0.5) .. " %")) .. L(" de chance", " chance")) or ""
  if boss then
    steps[#steps + 1] = { text = string.format(token and L("Récupère le jeton sur %s", "Get the token from %s") or L("Tue %s", "Kill %s"), boss) .. chance }
    if chance ~= "" then local s = steps[#steps]; s.short = s.text:gsub(L(" de chance", " chance") .. "$", "") end
  elseif name then
    steps[#steps + 1] = { text = string.format(L("Butin des monstres de %s", "Loot from the monsters of %s"), name) .. chance }
    if chance ~= "" then local s = steps[#steps]; s.short = s.text:gsub(L(" de chance", " chance") .. "$", "") end
  else
    steps[#steps + 1] = { text = L("Butin de monstres", "Loot from monsters") }
  end
  if token then steps[#steps + 1] = { text = L("Échange le jeton contre la pièce", "Trade the token for the piece") } end
end
-- Récompense de quête : la prochaine quête de la suite à prendre, puis la quête elle-même
function BY.q(d, a, b, c, steps)
  local q = tonumber(b)
  local title = q and fn("QuestTitle", q, nil)
  if title and title:find("^Quête n° ") then title = nil end
  local onIt = q and ask(C_QuestLog and C_QuestLog.IsOnQuest, q) and true or false
  local chain = q and ns.QuestChain and call("QuestChain", q)
  local todo = 0
  for _, s in ipairs(type(chain) == "table" and chain.steps or {}) do if s.id ~= q and s.state ~= "done" then todo = todo + 1 end end
  if todo > 0 and type(chain) == "table" then
    -- (une suite : d'abord les quêtes d'avant)
    local nextName = chain.next and chain.next ~= q and fn("QuestTitle", chain.next, nil)
    if nextName and nextName:find("^Quête n° ") then nextName = nil end
    local g = chain.next and chain.next ~= q and chain.giver
    -- (déjà dans ton journal : ce qu'elle demande, où tu en es et où aller)
    local doing = chain.next and chain.next ~= q and G.questSteps(chain.next)
    for _, s in ipairs(doing or {}) do steps[#steps + 1] = s end
    if doing then nextName, g = nil, nil end
    steps[#steps + 1] = { text = nextName and string.format(L("Suite de quêtes : prends « %s »", "Quest chain: take “%s”"), nextName)
      or L("Avance dans la suite de quêtes", "Progress in the quest chain"), cur = 0, need = todo,
      at = type(g) == "table" and place(g.map, g.x, g.y, g.name) or nil, count = L("quêtes avant", "quests before") }
  end
  local giver = q and (not chain or not chain.next or chain.next == q) and fn("QuestGiverAt", q)
  steps[#steps + 1] = { text = title and string.format(L("Prends la quête « %s »", "Take the quest “%s”"), title) or L("Prends la quête", "Take the quest"),
    done = onIt, at = type(giver) == "table" and place(giver.map, giver.x, giver.y, giver.name) or nil }
  local doing = onIt and G.questSteps(q)
  for _, s in ipairs(doing or {}) do steps[#steps + 1] = s end
  -- (pas encore prise : si elle se fait dans un donjon, autant le savoir tout de suite)
  local zone = q and not onIt and G.questZone(q)
  if zone then steps[#steps + 1] = G.group(zone) end
  steps[#steps + 1] = { text = doing and L("Choisis la pièce en récompense", "Pick the piece as your reward") or L("Termine-la et choisis la pièce en récompense", "Complete it and pick the piece as your reward") }
end
-- Chez un marchand, avec ou sans réputation
function BY.v(d, a, b, c, steps)
  local rq = call("RepRequirement", d.id)
  if type(rq) == "table" then G.repSteps(steps, rq.id, rq.need) end
  local npc = fn("NpcName", b)
  local zone = fn("ZoneName", a)
  local token = ns.TOKEN_ITEMS and ns.TOKEN_ITEMS[d.id]
  local who = (npc or L("le marchand", "the vendor")) .. (zone and (" (" .. zone .. ")") or "")
  steps[#steps + 1] = { text = string.format(token and L("Échange ton jeton auprès de %s", "Trade your token with %s") or L("Achète-la à %s", "Buy it from %s"), who),
    at = npcPlace(b, npc) }
end
-- Fabriquée par un métier : ses matières, puis la fabrication
function BY.c(d, a, b, c, steps)
  local spell = fn("RecipeSpellOfItem", d.id)
  local mats = spell and call("RecipeReagents", spell, d.id)
  for i, m in ipairs(type(mats) == "table" and mats or {}) do
    if i > 6 then break end
    steps[#steps + 1] = G.mat(m.id, m.n) -- (combien, où, à quel prix : ButsOu.lua)
  end
  local e = spell and call("RecipeBySpell", spell)
  local mine = type(e) == "table" and call("RecipeKnown", e) and true or false
  local prof = ns.Tr(select(2, call("SourceBrief", d)) or "métier")
  -- (pas toi : un de tes personnages ou quelqu'un de la guilde qui la sait, sinon le métier à chercher)
  local makers = not mine and type(e) == "table" and call("CraftListMakers", e)
  local who = type(makers) == "table" and ns.isStr(makers[1]) and makers[1] or nil
  steps[#steps + 1] = { text = mine and L("Fabrique-la", "Craft it")
    or who and string.format(L("Fais-la fabriquer par %s (%s)", "Have %s craft it (%s)"), who, prof)
      .. (#makers > 1 and (L(" ou ", " or ") .. ns.N(#makers - 1, L("autre", "other"), L("autres", "others"))) or "")
    or string.format(L("Fais-la fabriquer (%s)", "Have it crafted (%s)"), prof) }
end
-- Réputation
function BY.r(d, a, b, c, steps)
  -- (01/01/2027, « pas de guide ? le suivi n'indique rien » : comment la monter, puis chez qui et contre quoi — ButsReput)
  local rq = call("RepRequirement", d.id)
  local fid, need = type(rq) == "table" and rq.id or tonumber(a) or 0, type(rq) == "table" and rq.need or tonumber(b) or 0
  local ok = G.repSteps(steps, fid, need)
  G.repBuy(steps, d.id, fid, ok)
end
-- JcJ : le rang, puis l'honneur et les marques
function BY.p(d, a, b, c, steps)
  local need, rank = num(call("PvPRankRequired", d)) or 0, num(call("PvPRank")) or 0
  if need > 0 then
    steps[#steps + 1] = { text = string.format(L("Atteins le rang %d", "Reach rank %d"), need), cur = math.min(rank, need), need = need, done = rank >= need }
  end
  local cost = ns.PvPCostShort and ask(ns.PvPCostShort, d, false)
  steps[#steps + 1] = { text = ns.isStr(cost) and cost ~= "" and string.format(L("Réunis : %s", "Gather: %s"), cost) or L("Réunis l'honneur demandé", "Gather the honor asked") }
  steps[#steps + 1] = { text = L("Achète-la aux vendeurs PvP", "Buy it from the PvP vendors") }
end
-- Butin dans le monde : rien à situer, mais l'hôtel des ventes peut l'avoir
function BY.w(d, a, b, c, steps)
  local price = num(call("AHPrice", d.id))
  if price and price > 0 or G.inMail(d.id) > 0 then
    -- (en vente : c'est ce qu'il y a de sûr à faire ; le butin au hasard n'est qu'une chance)
    steps[#steps + 1] = { text = L("Butin de monstres, dans le monde", "Loot from monsters, in the world"), quiet = true }
    local s = G.market({ item = d.id, at = G.auction() }, d.id, 1, price)
    s.text, s.where = s.where, s.at and G.mapName(s.at.map) or nil
    steps[#steps + 1] = s
    return
  end
  steps[#steps + 1] = { text = L("Butin de monstres, dans le monde", "Loot from monsters, in the world") }
  steps[#steps + 1] = { text = L("Ou achète-la à l'hôtel des ventes", "Or buy it at the auction house"), how = "ah", item = d.id, buy = 1 }
end

function G.kinds.item(g)
  local id = g.id
  local name, q = itemName(id)
  local o = { title = name, icon = itemIcon(id), quality = q, steps = {}, item = id, reward = { item = id } }
  local own = owned(id)
  o.done = own ~= nil
  if o.done then
    o.steps[1] = { text = own == "worn" and L("Tu la portes", "You are wearing it") or L("Elle est à toi", "It is yours"), done = true }
    return o
  end
  local d = ns.DBItem and ns.DBItem(id)
  local t, a, b, c = ns.ParseSource(d and d.src)
  if d and BY[t] then
    local ok = pcall(BY[t], d, a, b, c, o.steps)
    if not ok then o.steps = {} end
  end
  if d and #o.steps == 0 then
    local text = call("SourceText", d, true)
    o.steps[1] = { text = ns.isStr(text) and ns.Tr(text) or L("Source inconnue", "Unknown source") }
  elseif not d then
    o.steps[1] = { text = L("Obtiens cette pièce", "Get this piece") }
  end
  return o
end

-- Où tu es : carte, x, y (en pour cent) ; x et y absents dans un donjon
function G.here()
  local map = num(ask(C_Map and C_Map.GetBestMapForUnit, "player"))
  local p = map and ask(C_Map.GetPlayerMapPosition, map, "player")
  local x, y
  if type(p) == "table" then
    x, y = num(p.x), num(p.y)
    if not x and p.GetXY then x, y = ask(p.GetXY, p); x, y = num(x), num(y) end
  end
  return map, x and x * 100, y and y * 100
end
-- Ce qu'un lieu demande comme chemin, pour comparer : des mètres ; ta zone compte pour moitié (pas de mer ni de montagne
-- entre les deux) ; un autre continent ou un lieu inconnu vient en dernier.
local FAR = 1e7
local function way(at)
  if not at then return FAR * 2 end
  local map, x, y = G.here()
  local d = num(fn("DistanceTo", at.map, at.x, at.y))
  if at.map == map then
    if not d then d = x and y and math.sqrt(((at.x - x) * 1.5) ^ 2 + (at.y - y) ^ 2) * 35 or 0 end
    return d / 2
  end
  return d or FAR
end
G.way = way
local function stepKey(s) return s.item or s.text end
-- (01/01/2027, « s'il y a une étape réalisable plus proche, elle doit être proposée avant »)
-- Parmi des choses faisables maintenant ({ key, at, late, steps }…), laquelle d'abord : celle que tu as choisie toi-même sur
-- la page de l'objectif, sinon la plus proche. late : s'achète à l'hôtel des ventes, après ce qui se ramasse, sauf si tu es
-- dans cette ville. Le choix d'avant tient tant qu'un autre n'est pas nettement plus près : rien ne clignote en marchant.
local before = setmetatable({}, { __mode = "k" })
local choices = false -- (au moins un objectif a le choix : il faut regarder où tu vas — G.moved)
function G.near(g, list)
  if #list > 1 then choices = true end
  local lead = G._lead()
  local chosen = lead and lead.g == g and lead.chosen
  local map = num(ask(C_Map and C_Map.GetBestMapForUnit, "player"))
  local best, far, was, wasFar
  for i, c in ipairs(list) do
    if chosen then
      if c.key == chosen then return i end
      for _, s in ipairs(c.steps or {}) do if not s.done and stepKey(s) == chosen then return i end end
    end
    local d = way(c.at) + (c.late and c.at and c.at.map ~= map and FAR / 2 or 0)
    if not far or d < far then best, far = i, d end
    if c.key == before[g] then was, wasFar = i, d end
  end
  if was and wasFar <= far * 1.5 then best = was end
  if best and g then before[g] = list[best].key end
  return best
end

-- L'étape en cours : la première qui reste. Des matières à réunir (any) se prennent dans l'ordre qu'on veut : la plus
-- proche d'abord (G.near).
function G.pick(steps, g, from)
  local first
  for i = from or 1, #steps do if not steps[i].done and not steps[i].quiet then first = i break end end
  if not first or not steps[first].any then return first end
  local list = {}
  for i = first, #steps do
    local s = steps[i]
    if not s.any then break end
    if not s.done and s.at then list[#list + 1] = { i = i, key = stepKey(s), at = s.at, late = s.how == "ah" } end
  end
  local n = G.near(g, list)
  return n and list[n].i or first
end

-- Les étapes d'un objectif, avec l'étape en cours (now) et son lieu (at : celui de l'étape en cours, sinon le premier
-- lieu qui reste à atteindre). Gardées jusqu'au prochain changement.
function G.steps(g)
  local o = cache[g]
  if o then return o end
  local build = G.kinds[g.kind]
  local ok, r = pcall(build or function() end, g)
  o = ok and type(r) == "table" and r or { title = "?", steps = {} }
  if G.fetch and not o.done then G.fetch(o, g) end -- (ce qui est resté à la banque : ButsOu.lua)
  if not o.now then o.now = G.pick(o.steps, g) end
  local cur = o.now and o.steps[o.now]
  o.at = cur and cur.at or nil
  if not o.at then
    for i = (o.now or 1), #o.steps do if not o.steps[i].done and o.steps[i].at then o.at = o.steps[i].at break end end
  end
  cache[g] = o
  return o
end

-- Zone, donjon ou raid de l'objectif (01/01/2027, « indiquer la zone, donjon, raid avant le titre ») : l'instance de
-- l'étape en cours, sinon la zone où elle mène, sinon ce que disent les étapes autour. Rien de sûr : rien.
local function instOf(s) return s and (s.zid or s.group) end
local function instText(zid)
  local name = fn("InstanceName", zid)
  return name and (ask(ns.IsRaidInstance, zid) == true and L("Raid", "Raid") or L("Donjon", "Dungeon")), name and ns.Tr(name)
end
function G.place(g)
  local o = G.steps(g)
  if o.place == nil then
    o.place = false
    local now = o.now or 1
    local s = o.steps[now]
    if o.done or g.done or not s then return nil end
    local zid, map, said = instOf(s), s.at and s.at.map, s.zoneText -- (pas s.place : c'est le nom du lieu à découvrir)
    if not (zid or map or said) then
      for i = now - 1, 1, -1 do zid = zid or instOf(o.steps[i]) end
      for i = now + 1, #o.steps do
        local x = o.steps[i]
        if zid or map or said then break end
        if not x.done then zid, map, said = instOf(x), x.at and x.at.map, x.zoneText end
      end
    end
    if said then o.place = said
    elseif zid then
      local kind, name = instText(zid)
      -- (l'objectif EST ce donjon : son nom est déjà le titre)
      if kind then o.place = (ns.isStr(o.title) and o.title:find(name, 1, true)) and kind or kind .. " · " .. name; o.placeName = name end
    elseif map then o.place = G.mapName(map) or false; o.placeName = o.place end
  end
  return o.place or nil
end
-- Cet objet est-il demandé par un de tes objectifs ? « quest » : pour une vraie quête du jeu ; « goal » : pour le reste.
-- (le sac le range avec les objets de quête, RubriquesObjets.lua)
local wanted
function G.wants(id)
  if not wanted or wanted.of ~= cache then
    wanted = { of = cache }
    for _, g in ipairs(G.on() and G.list() or {}) do
      local o = not g.done and g.kind ~= "prof" and g.kind ~= "rep" and G.steps(g) or nil
      if o and not o.done then
        local function see(list) for _, s in ipairs(list or {}) do if s.item and s.need then wanted[s.item] = o.quest and "quest" or wanted[s.item] or "goal" end end end
        see(o.steps); see(o.all)
      end
    end
  end
  return wanted[id]
end
function G.again(g) cache[g] = nil return G.steps(g) end

---------------------------------------------------------------------------
-- Suivre, ne plus suivre
---------------------------------------------------------------------------
-- Les places libres. Un objectif atteint garde sa place jusqu'à ce qu'il soit rangé (une pièce revendue le remet en
-- cours : la liste ne dépasse donc jamais G.MAX) ; le plan de métier et la réputation suivis ne comptent pas, ils
-- viennent d'ailleurs (G.mirror, ButsSortes.lua).
G.mirror = {}
function G.room()
  local n = 0
  for _, g in ipairs(store()) do if not G.mirror[g.kind] and G.visible(g) and not G.isOff(g) then n = n + 1 end end
  return G.MAX - n
end
-- Rend true, ou false et la raison (« full », « have », « owned »)
function G.add(kind, id)
  if not (G.kinds[kind] and id) then return false end
  local had = find(kind, id)
  if had then if G.isOff(had) then return G.track(had, true) end return false, "have" end
  if kind == "item" and owned(id) then return false, "owned" end
  if kind ~= "item" then -- (déjà fait : rien à suivre)
    local ok, o = pcall(G.kinds[kind], { kind = kind, id = id })
    if ok and type(o) == "table" and o.done then return false, "owned" end
  end
  local l = store()
  if G.room() <= 0 or #l >= G.TOTAL then return false, "full" end
  l[#l + 1] = { kind = kind, id = id, t = time and time() or 0 }
  changed()
  return true
end
local function release(g) if guided and guided.g == g then if G.guided() == g then ns.DropPin() end guided = nil end end
function G.remove(kind, id)
  local g, i = find(kind, id)
  if not i then return false end
  release(g)
  table.remove(store(), i)
  changed()
  return true
end
-- Suivre ou non un objectif gardé, comme la case d'une quête dans le journal. Rend true s'il est suivi ; false et « full »
-- (plus de place à l'écran), « kept » (il reste dans le journal) ou « gone » (journal coupé : retiré).
function G.track(g, on)
  if on then
    if not G.isOff(g) then return true end
    if not G.mirror[g.kind] and not g.done and G.room() <= 0 then return false, "full" end
    g.off = nil
    changed()
    return true
  end
  if not G.keeps() then G.drop(g) return false, "gone" end
  release(g)
  g.off = true
  changed()
  return false, "kept"
end
-- L'abandonner (ou le ranger quand il est atteint)
function G.drop(g) if G.unfollow then G.unfollow(g) else G.remove(g.kind, g.id) end end
-- Le même, après un clic : ce qui vient de se passer est dit
function G.trackSay(g, on)
  local name = tostring(G.steps(g).title or "")
  local ok, why = G.track(g, on)
  if why == "full" then ns.Notice(G.fullText(), true)
  elseif on then ns.Notice(string.format(L("%s : suivi à l'écran, sous tes quêtes.", "%s: tracked on screen, under your quests."), name), true)
  elseif why == "kept" then ns.Notice(string.format(L("%s : plus à l'écran. Il reste dans ton journal de quêtes.", "%s: off your screen. It stays in your quest log."), name), true)
  else ns.Notice(string.format(L("%s : tu ne le suis plus.", "%s: no longer tracked."), name), true) end
  return ok, why
end
-- Ce que dit l'écran après un clic (jamais sans clic : rien n'est écrit tout seul)
function G.follow(kind, id, quiet)
  local ok, why = G.add(kind, id)
  if quiet == true then return ok, why end
  local name = ""
  if kind == "item" then name = itemName(id)
  elseif G.kinds[kind] then local o = G.steps({ kind = kind, id = id }); name = o.name or o.title or "" end
  if ok then
    ns.Notice(string.format(L("%s : suivi à l'écran, sous tes quêtes.", "%s: tracked on screen, under your quests."), name), true)
    -- (02/01/2027, « utilité d'avoir guidage et suivre ? » : suivre, c'est aussi partir ; la flèche va à la première étape)
    -- (« here » : une zone proposée d'elle-même décide seule de la flèche, elle ne remplace pas ta destination)
    local g = quiet ~= "here" and find(kind, id)
    if g and G.steps(g).at then G.go(g, true) end
  elseif why == "full" then ns.Notice(G.fullText(), true)
  elseif why == "owned" then ns.Notice(string.format(L("%s : tu l'as déjà.", "%s: you already have it."), name), true) end
  return ok, why
end

---------------------------------------------------------------------------
-- Le guidage : au clic sur un objectif, le repère du jeu, la flèche et le chemin vers l'étape en cours
---------------------------------------------------------------------------
local function samePlace(a, b) return a and b and a.map == b.map and math.abs(a.x - b.x) < 0.01 and math.abs(a.y - b.y) < 0.01 end
-- L'objectif guidé : seulement tant que le repère du jeu est encore le sien
function G.guided()
  if not guided then return nil end
  if not samePlace(ns.GoLabel, guided.at) then guided = nil return nil end
  if C_Map and C_Map.GetUserWaypoint then
    local p = ask(C_Map.GetUserWaypoint)
    if p == nil then guided = nil return nil end
    -- (repère posé par le joueur lui-même sur la carte : le nom sous la flèche n'a pas bougé, mais ce n'est plus le nôtre)
    local at = type(p) == "table" and p.position
    if type(at) == "table" and num(p.uiMapID) and num(at.x) and num(at.y) and not (p.uiMapID == guided.at.map
      and math.abs(at.x * 100 - guided.at.x) < 0.3 and math.abs(at.y * 100 - guided.at.y) < 0.3) then guided = nil return nil end
  end
  return guided.g
end
-- Rend true si la flèche est partie ; false si l'étape n'a pas de lieu connu
-- (auto : l'étape a changé sans clic — la flèche suit seulement si le joueur l'a laissée allumée)
-- (step : une étape précise, choisie sur la page de l'objectif)
function G.go(g, quiet, auto, step)
  if auto and not ns:ConfortOn("arrow") then guided = nil return false end
  if not auto then cache[g] = nil; if G.forgetWhere then G.forgetWhere() end end -- (le lieu le plus proche d'où tu es maintenant)
  local o = G.steps(g)
  if step then o = { title = o.title, at = step.at } end
  if not auto and o.at then G.track(g, true) end -- (y aller, c'est le suivre ; écran plein : la flèche part quand même)
  if not o.at then
    if not quiet then ns.Notice(L("Pas de lieu connu pour cette étape : ouvre la fiche avec un clic droit.", "No known location for this step: right-click to open its page.")) end
    return false
  end
  -- (déjà devant l'hôtel des ventes : l'objet y est cherché, la flèche n'a plus rien à montrer)
  if not quiet and not auto and ns:IsAHOpen() then
    local s = step or G.toBuy(g)
    if s and s.how == "ah" and s.item and G.search(s) then return true end
  end
  if not ns:ConfortOn("arrow") then ns:SetConfort("arrow", true) end
  if not ns.GoTo(o.at.map, o.at.x, o.at.y, o.at.label or o.title, nil, true) then
    if not quiet then ns.Notice(L("Le jeu n'a pas pu poser le repère.", "The game could not set the pin.")) end
    return false
  end
  if ns.GoLabel then ns.GoLabel.goal = true end
  guided = { g = g, at = { map = o.at.map, x = o.at.x, y = o.at.y }, chosen = step and stepKey(step) or nil }
  if not quiet then
    local inside = ask(IsInInstance)
    if inside and not (issecretvalue and issecretvalue(inside)) then
      ns.Notice(string.format(L("Repère posé : %s. La flèche reprend dès ta sortie de l'instance.", "Pin placed: %s. The arrow resumes once you leave the instance."), o.at.label or o.title), true)
    else ns.Notice(string.format(L("En route : %s.", "On your way: %s."), o.at.label or o.title), true) end
  end
  changed()
  return true
end
-- Suivre ou ne plus suivre, d'un bouton d'une page de FORGEVER : son texte, et ce que fait le clic
function G.toggleLabel(kind, id) return G.has(kind, id) and L("Ne plus suivre", "Stop tracking") or L("Suivre", "Track") end
function G.toggle(kind, id)
  if not G.has(kind, id) then return (G.follow(kind, id)) end
  local g = find(kind, id)
  local name = G.steps(g).title or ""
  G.drop(g)
  ns.Notice(string.format(L("%s : tu ne le suis plus.", "%s: no longer tracked."), name), true)
  return false
end
-- La fiche de la pièce dans la fenêtre FORGEVER (Équipement › Souhaits) ; pour les autres sortes, leur page
function G.open(g)
  if g.kind ~= "item" then
    local o = G.steps(g)
    if type(o.open) == "function" then pcall(o.open) return end
    local page = o.page
    if page == "plan" then if ns.PlanGuidePage then pcall(ns.PlanGuidePage, ns) end
    elseif page then pcall(ns.ShowHub, ns, page) end
    return
  end
  local H = ns.HubEnv
  pcall(function()
    ns:ShowHub("gear")
    if H and H.hub then H.hub.planTab = ns:Wishlist()[g.id] and "wish" or "detail"; H.hub.selKey = "i" .. g.id end
    ns:ShowHub("gear")
  end)
end

---------------------------------------------------------------------------
-- Ce qui change en jeu : sacs, équipement, quêtes, réputation, zone. Relu une fois, un instant après.
---------------------------------------------------------------------------
local pending = false
local function sound()
  -- (le son d'une quête terminée dans le journal du jeu)
  if ns:ConfortOn("goalsSound") and PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE) or 878) end
end
-- Tout ce que la liste montre, en une chaîne : sert à ne redessiner que si quelque chose a vraiment bougé
-- (les sacs changent sans cesse ; la plupart du temps aucun objectif n'est concerné)
local function signature(l)
  local t = {}
  local lead = G.guided()
  for _, g in ipairs(l) do
    local o = G.steps(g)
    t[#t + 1] = (lead == g and ">" or "") .. g.kind .. ":" .. tostring(g.id) .. (g.done and "!" or "") .. "=" .. tostring(o.title) .. "#" .. tostring(o.icon)
    for _, s in ipairs(o.steps) do
      t[#t + 1] = tostring(s.text) .. "/" .. tostring(s.cur) .. "/" .. tostring(s.need) .. (s.done and "+" or "-") .. tostring(s.how) .. tostring(s.buy)
    end
    if o.at then t[#t + 1] = "@" .. tostring(o.at.map) .. ":" .. tostring(o.at.x) .. ":" .. tostring(o.at.y) end
  end
  return table.concat(t, "|")
end
G._signature = function() return lastSig end -- (tests)
-- Un objectif atteint reste coché dix secondes, puis s'en va (01/01/2027, « retrait automatique quand objectif terminé »).
-- Relu juste avant : ce qui n'est plus fait reste. Sa page ouverte : il attend qu'on la ferme.
local DONE_STAY = 10
local leaving = setmetatable({}, { __mode = "k" })
local function leave(g)
  if leaving[g] or not (ns:ConfortOn("goalsTidy") and C_Timer and C_Timer.After) then return end
  leaving[g] = true
  C_Timer.After(DONE_STAY, function()
    leaving[g] = nil
    if not g.done or find(g.kind, g.id) ~= g or not ns:ConfortOn("goalsTidy") then return end
    if G.reading == g then leave(g) return end
    G.forget()
    if not G.steps(g).done then return end
    G.drop(g)
  end)
end
function G.refresh()
  pending = false
  local kept = lastSig
  G.forget()
  if G.sync then pcall(G.sync) end -- (ButsSortes.lua : le plan de métier et la réputation que tu suis)
  local l = store()
  if #l == 0 then guided = nil return end
  local was = guided and G.guided()
  if was and not find(was.kind, was.id) then guided, was = nil, nil end -- (retiré entre-temps : plus rien à guider)
  for _, g in ipairs(l) do
    local o = G.steps(g)
    if o.done and not g.done then
      g.done = time and time() or 0
      if guided and guided.g == g then if was == g then ns.DropPin() end guided = nil end
      sound()
    elseif not o.done and g.done then g.done = nil end -- (pièce vendue ou détruite : l'objectif reprend)
    if g.done then leave(g) end
  end
  -- L'objectif guidé a avancé d'une étape : la flèche suit, sans autre clic
  if was and guided and guided.g == was then
    local o = G.steps(was)
    -- (une étape choisie sur la page de l'objectif : la flèche y reste tant qu'elle n'est pas faite)
    local mine
    for _, s in ipairs(guided.chosen and (G.allSteps and G.allSteps(o) or o.steps) or {}) do
      if stepKey(s) == guided.chosen and not s.done and s.at then mine = s break end
    end
    if not mine and guided.chosen then guided.chosen = nil; o = G.again(was) end
    local at = mine and mine.at or o.at
    if at and not samePlace(at, guided.at) then G.go(was, true, true, mine) end
  end
  local sig = signature(l)
  if sig ~= kept then
    changed()
  end
  lastSig = sig
end
-- Objectifs atteints d'une autre session : rangés à l'arrivée en jeu (comme une quête rendue)
local tidied = false
local function tidy()
  if tidied or not (ns.db and ns.charKey) then return end
  tidied = true
  local l = store()
  for i = #l, 1, -1 do
    local g = l[i]
    -- (un plan de métier ou une réputation arrivés au bout : on cesse aussi de les suivre — ButsSortes.lua)
    if g and g.done then if G.unfollow then pcall(G.unfollow, g) end; if l[i] == g then table.remove(l, i) end end
  end
  -- La première fois : cinq pièces de ta liste de souhaits deviennent des objectifs (les plus récentes fiches d'abord),
  -- pour que le bloc ne commence pas vide. Une seule fois par personnage.
  ns.db.goalsSeeded = type(ns.db.goalsSeeded) == "table" and ns.db.goalsSeeded or {}
  if not ns.db.goalsSeeded[ns.charKey] then
    ns.db.goalsSeeded[ns.charKey] = true
    if G.on() and ns:ConfortOn("goalsWish") and #l == 0 then
      local ids = {}
      for id in pairs(ns.db.wish and ns.db.wish[ns.charKey] or {}) do
        if num(id) and ns.DBItem and ns.DBItem(id) and not owned(id) then ids[#ids + 1] = id end
      end
      table.sort(ids, function(x, y) return x > y end)
      for i = 1, math.min(5, #ids) do l[#l + 1] = { kind = "item", id = ids[i], t = time and time() or 0 } end
    end
  end
  cache = {}
end
G._retidy = function() tidied = false; tidy() end -- (tests)
local late = false -- quelque chose a changé pendant un combat : relu à la fin du combat, jamais pendant
local function inCombat() return InCombatLockdown and ask(InCombatLockdown) == true end
local groupSize = -1
local function soon(event, id, ok)
  if (event == "QUEST_ACCEPTED" or event == "QUEST_TURNED_IN" or event == "QUEST_REMOVED") and G.forgetPrep then G.forgetPrep() end
  if event == "PLAYER_ENTERING_WORLD" then tidy() end
  if event == "GROUP_ROSTER_UPDATE" then
    -- (annoncé sans cesse en raid : seul le nombre de joueurs compte ici)
    local n = num(ask(GetNumGroupMembers)) or 0
    if n == groupSize then return end
    groupSize = n
  end
  if event == "GET_ITEM_INFO_RECEIVED" then
    -- (le jeu charge des objets sans cesse : seul un nom que nous attendions compte, et seulement s'il est arrivé)
    if not waiting[id] or ok == false then return end
    waiting[id] = nil
  end
  if event == "PLAYER_REGEN_ENABLED" then
    if not late then return end
    late = false
  elseif event ~= "PLAYER_ENTERING_WORLD" and inCombat() then
    late = true
    return
  end
  if pending or #store() == 0 then return end
  pending = true
  local function run()
    -- (le combat a commencé entre-temps : remis à la fin du combat)
    if inCombat() then pending, late = false, true return end
    pcall(G.refresh)
  end
  if C_Timer and C_Timer.After then C_Timer.After(0.4, run) else run() end
end
G.soon = soon
-- En marchant, l'étape la plus proche peut changer : relu quand tu as fait du chemin (environ 100 m) ou changé de carte, et
-- après cinq puis vingt secondes sur le lieu montré (rien à y prendre : on passe au suivant). Appelé toutes les cinq secondes par le
-- bloc à l'écran, et seulement si un objectif a le choix.
local spotMap, spotX, spotY
local stood = 0
function G.hasChoice() choices = true end
function G.moved()
  if not choices or #store() == 0 then return false end
  local map, x, y = G.here()
  if not map then return false end
  local t = guided and guided.at
  if t and t.map == map and x and y and math.abs(t.x - x) < 0.7 and math.abs(t.y - y) < 1 then stood = stood + 1 else stood = 0 end
  local far = map ~= spotMap or x and y and (not spotX or ((x - spotX) * 1.5) ^ 2 + (y - spotY) ^ 2 > 9)
  if not far and stood ~= 1 and stood ~= 4 then return false end
  spotMap, spotX, spotY = map, x, y
  soon("MOVED")
  return true
end
ns.ConfortEvent("goals", { "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_WATCH_UPDATE", "UPDATE_FACTION",
  "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "GET_ITEM_INFO_RECEIVED", "PLAYER_REGEN_ENABLED", "USER_WAYPOINT_UPDATED",
  "GROUP_ROSTER_UPDATE", "BOSS_KILL", "NEW_MOUNT_ADDED", "NEW_PET_ADDED", "COMPANION_LEARNED", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "PLAYER_LEVEL_UP" }, soon)
-- Au démarrage des aides (une seconde après la connexion : l'évènement d'arrivée en jeu est déjà passé) et quand le
-- réglage est rallumé : la liste est rangée, les reflets relus, puis tout est redessiné.
ns.ConfortWhen("goals", function(on)
  if on then
    tidy()
    if G.sync then pcall(G.sync) end
  end
  changed()
end)

---------------------------------------------------------------------------
-- La liste de souhaits : y mettre une pièce la suit, l'en retirer ne la suit plus (ton personnage seulement).
-- Appelé par ns:ToggleWish (Hub.lua), après le changement.
---------------------------------------------------------------------------
-- Rend true si la pièce est maintenant suivie, sinon false et la raison (« full » : la liste est pleine).
function G.wish(id, key)
  if not id or (key and key ~= ns.charKey) then return end
  if ns:Wishlist()[id] then
    if G.on() and ns:ConfortOn("goalsWish") then return G.add("item", id) end
  else G.remove("item", id) end
  return false
end
-- Ce que l'écran dit quand la liste est pleine (après un clic seulement)
function G.fullText()
  if G.room() > 0 then return string.format(L("Ton journal garde déjà %d objectifs : abandonnes-en un d'abord.", "Your log already holds %d goals: abandon one first."), G.TOTAL) end
  return string.format(L("Tu suis déjà %d objectifs : cesse d'en suivre un pour voir celui-ci à l'écran.", "You already track %d goals: stop tracking one to see this one on screen."), G.MAX)
end
