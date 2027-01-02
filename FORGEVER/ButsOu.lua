local _, ns = ...

-- FORGEVER — Où trouver ce que demande un objectif (01/01/2027 : « un guide suivi qui me dit où aller chercher quel
-- ingrédient, combien, vraiment comme une récolte de quête officielle »). Une matière devient une étape complète :
-- combien, chez qui ou sur quoi, la flèche, et ce que coûte ce qui manque. Le choix du lieu : un marchand qui en a
-- toujours, puis ta propre récolte, puis un monstre, sinon l'hôtel des ventes. Données : ns.ReagentWhere (RecipeBook.lua).

local G = ns.Goals
if not G then return end

ns.ConfortDefine("cadres", "Objectifs à l'écran", {
  { key = "goalsWhere", parent = "goals", label = "Dire où aller sous l'étape en cours", desc = "Une petite ligne sous l'étape du moment : chez quel marchand, sur quel monstre ou dans quelle zone.", def = true },
  { key = "goalsBank", parent = "goals", label = "Prévenir quand un objet est resté à la banque", desc = "Un objet à rendre ou à donner n'est coché que s'il est dans tes sacs. Sinon, l'objectif t'envoie d'abord à la banque. Et devant un personnage qui le demande, un mot à l'écran te le dit.", def = true, search = "banque sacs oublié manque rendre diamant" },
  { key = "goalsTidy", parent = "goals", label = "Retirer seuls les objectifs terminés", desc = "Un objectif atteint reste coché quelques secondes, puis s'en va de l'écran et du journal, comme une quête rendue.", def = true },
  { key = "goalsPlace", parent = "goals", label = "Zone, donjon ou raid au-dessus du titre", desc = "Juste avant le nom de chaque objectif : où il se passe en ce moment. À l'écran, dans le journal et sur sa page.", def = true },
  { key = "goalsAH", parent = "goals", label = "Hôtel des ventes ouvert sur l'objet à acheter", desc = "Si la flèche t'a mené à l'hôtel des ventes pour un objectif, l'objet y est cherché dès l'ouverture. Rien ne s'achète sans tes clics.", def = true, search = "objectif acheter enchère achat recherche hv goal buy auction search" },
})

local function L(fr, en) return ns.FrEn(fr, en) end
local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(f, ...)
  if ok then return a, b, c, d end
end
local function call(name, ...) return ask(ns[name], ns, ...) end
local function here() return num(ask(C_Map and C_Map.GetBestMapForUnit, "player")) end
local function mapName(map)
  local i = map and ask(C_Map and C_Map.GetMapInfo, map)
  return type(i) == "table" and ns.isStr(i.name) and i.name or nil
end
G.mapName = mapName

-- Le marché le plus proche : pour ce qui s'achète à d'autres joueurs
local function auction()
  local p = ask(ns.NearestService, "hv")
  return type(p) == "table" and num(p.map) and num(p.x) and { map = p.map, x = p.x, y = p.y, label = L("Hôtel des ventes", "Auction house") } or nil
end
G.auction = auction
-- Resté à la banque (02/01/2027, « mon diamant noir était à la banque, je n'avais pas vu ») : une matière n'est cochée que si
-- elle est dans tes sacs. Tant qu'il en manque d'autres, c'est seulement dit ; l'étape vient quand tout le reste est réuni,
-- avant la livraison, ou tout de suite quand tu passes dans une ville qui a une banque.
local function bagCount(id) return num(call("OwnedCount", id, true)) or 0 end
local function bankAt()
  local p = ask(ns.NearestService, "banque")
  return type(p) == "table" and num(p.map) and num(p.x) and { map = p.map, x = p.x, y = p.y, label = L("Banque", "Bank") } or nil
end
-- L'étape « va le prendre à la banque » d'un objet que tu as, mais pas sur toi ; nil s'il est dans tes sacs
function G.fromBank(id)
  if bagCount(id) > 0 then return nil end
  return { text = (G.itemName(id)), item = id, at = bankAt(), bank = 1, where = L("À la banque : prends-le", "In your bank: take it") }
end
function G.fetch(o, g)
  if not ns:ConfortOn("goalsBank") then return end
  local seen, kept, missing, must = {}, {}, false, false
  for _, list in ipairs({ o.steps, o.all or {} }) do
    for _, s in ipairs(list) do
      if not seen[s] and s.item and num(s.need) then
        seen[s] = true
        local bags = s.done and bagCount(s.item) or 0
        if s.done and bags < s.need and (num(call("OwnedCount", s.item)) or 0) >= s.need then
          kept[#kept + 1] = s
          s.done, s.cur, s.bank, s.how, s.any = false, bags, s.need - bags, "bank", true
          s.short, s.buy, s.cost = nil, nil, nil
          if s.must then must = true end
        elseif not s.done and not s.quiet then missing = true end
      end
    end
  end
  if #kept == 0 then return end
  local at = bankAt()
  local near = at and at.map == here()
  for _, s in ipairs(kept) do
    s.at = at
    s.where = s.bank > 1 and string.format(L("À la banque : prends-en %d", "In your bank: take %d"), s.bank) or L("À la banque : prends-le", "In your bank: take it")
    s.quiet = missing and not near and not must or nil
  end
  local lead = G._lead()
  if (near or must) and not (lead and lead.g == g and lead.chosen) then
    for i, s in ipairs(o.steps) do if s.bank then o.now = i break end end
  end
end
-- Devant un personnage qui demande des objets (quête, don) : ceux que tu as laissés à la banque
ns.ConfortEvent("goalsBank", "QUEST_PROGRESS", function()
  local left = {}
  for i = 1, num(ask(GetNumQuestItems)) or 0 do
    local ok, name, _, n, _, _, id = pcall(GetQuestItemInfo, "required", i)
    local link = ok and not num(id) and ask(GetQuestItemLink, "required", i)
    id = ok and (num(id) or ns.isStr(link) and ns.GetItemID(link)) or nil
    n = ok and num(n) or 1
    if id then
      local bags = bagCount(id)
      local bank = (num(call("OwnedCount", id)) or 0) - bags
      if bags < n and bank > 0 then
        local take = math.min(n - bags, bank)
        left[#left + 1] = (take > 1 and take .. " × " or "") .. (ns.isStr(name) and name ~= "" and name or (G.itemName(id)))
      end
    end
  end
  if #left > 0 then ns.Notice(string.format(L("Resté à la banque : %s", "Left in your bank: %s"), table.concat(left, ", ")), true) end
end)
-- Acheté, mais encore au courrier (01/01/2027) : sans cela l'étape redemanderait d'acheter ce qui attend dans ta boîte aux
-- lettres. Retenu à chaque achat (Auction.lua, noteBuy) : combien, et combien tu en avais ; oublié quand c'est arrivé dans
-- tes sacs, quand la boîte est vide, ou au bout d'un mois (le jeu renvoie le courrier).
local MONTH = 30 * 86400
local function mailStore()
  if not (ns.db and ns.charKey) then return {} end
  ns.db.goalsMail = type(ns.db.goalsMail) == "table" and ns.db.goalsMail or {}
  local t = ns.db.goalsMail[ns.charKey]
  if type(t) ~= "table" then t = {}; ns.db.goalsMail[ns.charKey] = t end
  return t
end
-- (02/01/2027, « ça me met déjà acheté, mais c'était pour un autre enchantement fait quelques minutes avant » : ce qui
-- arrive dans tes sacs est retiré du compte tout de suite, même si aucun objectif ne le demande à ce moment-là ; utilisé
-- ensuite, il ne redevient pas « au courrier ». base : combien tu en avais au dernier regard.)
local loading = false -- (après un chargement, les sacs se remplissent peu à peu : ce n'est pas du courrier)
local function settle(t, id)
  local m = t[id]
  if type(m) ~= "table" then return 0 end
  if not loading then
    local have = num(call("OwnedCount", id)) or 0
    if have > m.base then m.n = m.n - (have - m.base) end
    m.base = have
  end
  if m.n <= 0 or (time and time() or 0) - (m.t or 0) > MONTH then t[id] = nil return 0 end
  return m.n
end
function G.inMail(id) return settle(mailStore(), id) end
function G.bought(id, n)
  if not (num(id) and num(n) and n > 0 and G.on() and #G.list() > 0) then return end
  local left = G.inMail(id)
  mailStore()[id] = { n = left + n, base = num(call("OwnedCount", id)) or 0, t = time and time() or 0, v = 1 }
  G.soon("BOUGHT")
end
local function settleAll()
  local t = mailStore()
  for id in pairs(t) do settle(t, id) end
end
ns.ConfortEvent("goals", { "BAG_UPDATE_DELAYED" }, function() if not loading then settleAll() end end)
-- Ce que la boîte contient vraiment, à ta dernière visite (Bags.lua, ScanMail). Un achat de moins d'une minute peut ne pas
-- y être encore. old : seulement les achats retenus par une version d'avant.
local function trust(old)
  local r = call("MyInventory")
  if not (type(r) == "table" and type(r.mail) == "table" and num(r.mailT)) then return end
  local t, moved = mailStore(), false
  for id, m in pairs(t) do
    if type(m) == "table" and not (old and m.v) and r.mailT - (m.t or 0) > 60 then
      local n = num(r.mail[id]) or 0
      if n ~= m.n then m.n, moved = n, true end
      m.base = num(call("OwnedCount", id)) or 0
      if n <= 0 then t[id] = nil end
    end
    if old and type(m) == "table" then m.v = 1 end
  end
  if moved then G.soon("MAIL") end
end
local boxed, whole -- lettres restantes à la dernière lecture de la boîte ; whole : elles étaient toutes montrées
ns.ConfortEvent("goals", { "MAIL_INBOX_UPDATE", "MAIL_CLOSED" }, function(event)
  if event == "MAIL_INBOX_UPDATE" then
    local shown, total = ask(GetInboxNumItems)
    boxed = num(shown) and math.max(shown, num(total) or 0) or nil
    whole = boxed ~= nil and boxed == shown
  else
    if boxed == 0 and next(mailStore()) then wipe(mailStore()); G.soon("MAIL")
    elseif boxed and whole then
      trust()
      -- (une lettre prise juste avant de fermer arrive dans les sacs un instant après)
      if C_Timer and C_Timer.After then C_Timer.After(1, function() trust() end) end
    end
    boxed = nil
  end
end)
local function wait()
  if not (C_Timer and C_Timer.After) then return end
  loading = true
  C_Timer.After(6, function() loading = false end)
end
ns.ConfortEvent("goals", { "PLAYER_ENTERING_WORLD" }, wait)
ns.ConfortWhen("goals", function(on) if on then trust(true); wait() end end)
-- Ce qui s'achète à d'autres joueurs, dit en entier : combien, où, et pour combien environ (01/01/2027, « ça ne me dit pas
-- quoi faire, juste hôtel des ventes »). buy : combien il en reste à acheter.
function G.market(s, id, missing, unit)
  local mail = G.inMail(id)
  if mail >= missing then
    s.how, s.buy, s.at, s.cost = "mail", nil, nil, nil
    s.where = L("Déjà acheté : il t'attend dans une boîte aux lettres", "Already bought: it is waiting in a mailbox")
    return s
  end
  local n = missing - mail
  s.how, s.buy, s.cost = "ah", n, unit and unit > 0 and unit * n or nil
  s.where = (n > 1 and string.format(L("Achètes-en %d à l'hôtel des ventes", "Buy %d at the auction house"), n) or L("Achète-le à l'hôtel des ventes", "Buy it at the auction house"))
    .. (s.cost and ns.MoneyText and string.format(L(" · environ %s", " · about %s"), ns.MoneyText(s.cost)) or "")
  return s
end
-- L'achat à faire pour cet objectif : l'étape en cours, ou la première à acheter quand l'étape en cours n'a pas de lieu
function G.toBuy(g)
  local o = g and not g.done and G.steps(g)
  local cur = o and o.now and o.steps[o.now]
  if cur and cur.how == "ah" and cur.item and not cur.done then return cur end
  if not cur or cur.at then return nil end
  for _, s in ipairs(o.steps) do if s.how == "ah" and s.item and not s.done then return s end end
end
-- Chercher cet achat dans l'hôtel des ventes ouvert : la ligne de l'objet choisie, la quantité déjà mise ; l'achat reste à
-- tes deux clics. auto : à l'ouverture (sans message, et ta vue habituelle reste retenue).
function G.search(s, auto, try)
  if not (s and ns:IsAHOpen()) then return false end
  local name = ask((C_Item and C_Item.GetItemInfo) or GetItemInfo, s.item)
  if not (ns.isStr(name) and name ~= "") then
    -- (le jeu n'a pas encore donné le nom : redemandé, trois essais)
    ask(C_Item and C_Item.RequestLoadItemDataByID, s.item)
    if (try or 0) < 3 and C_Timer and C_Timer.After then C_Timer.After(0.7, function() G.search(s, auto, (try or 0) + 1) end) return true end
    return false
  end
  if ask(ns.AHTabFind, name, { id = s.item, n = s.buy, keep = auto }) then return true end
  if not auto then ns.Notice(string.format(L("Cherche « %s » dans l'hôtel des ventes.", "Search for “%s” in the auction house."), name), true) end
  return false
end
-- L'hôtel des ventes s'ouvre : seulement si c'est cet achat que la flèche suivait (venir vendre n'ouvre rien)
local function arrived()
  if not ns:IsAHOpen() then return end
  local g = G.guided()
  if not g then
    -- (après un rechargement, le repère posé sur la carte dit encore où tu allais)
    local p = ask(C_Map and C_Map.GetUserWaypoint)
    local at = type(p) == "table" and p.position
    for _, x in ipairs(type(at) == "table" and num(p.uiMapID) and num(at.x) and num(at.y) and G.list() or {}) do
      local s = G.toBuy(x)
      if s and s.at and s.at.map == p.uiMapID and math.abs(s.at.x - at.x * 100) < 0.3 and math.abs(s.at.y - at.y * 100) < 0.3 then g = x break end
    end
  end
  G.search(G.toBuy(g), true)
end
ns.ConfortEvent("goalsAH", { "AUCTION_HOUSE_SHOW" }, function()
  if not G.on() then return end
  if C_Timer and C_Timer.After then C_Timer.After(0.2, arrived) else arrived() end
end)
-- « Xizk · Baie-du-Butin (29, 77) · 320 m » : « Xizk, Baie-du-Butin »
local function short(t)
  t = tostring(t or ""):gsub(" %(%d+, %d+%).*$", ""):gsub(" · ", ", ")
  return t
end
local SKINNING = 393
-- L'endroit d'une récolte : le point le plus proche dans ta zone si elle y pousse, sinon dans la zone la plus fournie
local function gatherSpot(g)
  local map, zone = here(), g.zones[1]
  for _, z in ipairs(g.zones) do if z.map == map then zone = z break end end
  local best, far
  for _, p in ipairs(zone and ask(ns.NodePoints, zone.map, zone.node) or {}) do
    local x, y = num(p[1] or p.x), num(p[2] or p.y)
    local d = x and (zone.map == map and num(ask(ns.DistanceTo, zone.map, x, y)) or 0)
    if d and (not far or d < far) then best, far = { map = zone.map, x = x, y = y }, d end
  end
  return best, zone
end

-- La zone la plus généreuse à ton niveau : ta zone si elle vaut la moitié de la meilleure, sinon la meilleure
local function bestFarm(id)
  local lvl, map, top, mine = num(ask(UnitLevel, "player")) or 60, here(), nil, nil
  for _, z in ipairs(ask(ns.FindZones, id) or {}) do
    if not z.skin and not z.elite and not (z.lo and z.lo > lvl + 2) then
      top = top or z
      if z.map == map and z.score * 2 >= top.score then mine = z end
    end
  end
  local z = mine or top
  local zone = z and mapName(z.map)
  if not zone then return nil end
  local names, first = {}, nil
  for _, m in ipairs(z.mobs) do
    local name = ask(ns.NpcName, m.npc) or m.name
    if name and m.x and #names < 3 then names[#names + 1] = name; first = first or { m = m, name = name } end
  end
  if not first then return nil end
  return { zone = zone, name = first.name, names = table.concat(names, ", "), at = { map = z.map, x = first.m.x, y = first.m.y, label = first.name } }
end

-- { at, text (où, en une ligne), lines (tout, pour la page et l'infobulle), unit (prix d'un seul), how } ; gardé vingt
-- secondes : les distances changent quand tu marches, pas à chaque objet ramassé
local kept = {}
local function look(id)
  local lines = ask(ns.ReagentWhere, id, 8) or {}
  local ranks = call("MyProfessionRanks") or {}
  local raw = ns.REAGENT_WHERE and ns.REAGENT_WHERE[id]
  local wide = (tonumber(tostring(raw or ""):match("d(%d+):")) or 0) > 40 -- (butin de tout le monde : citer un monstre n'aide pas)
  local ah, shop = num(call("AHPrice", id)), num(call("VendorPrice", id))
  local V, D, S = ns.Tr("Marchand"), ns.Tr("Butin"), ns.Tr("Dépeçage")
  local found, title, all = {}, "", {}
  for _, l in ipairs(lines) do
    if l[1] ~= "" then title = l[1] end
    all[#all + 1] = (l[1] ~= "" and (l[1] .. L(" : ", ": ")) or "") .. tostring(l[2] or "")
    local kind = title == V and (tostring(l[2]):find(ns.Tr("stock limité"), 1, true) and "few" or "shop") or title == D and "drop" or title == S and "skin" or nil
    if kind and l.way and not found[kind] then
      found[kind] = { at = { map = l.way.map, x = l.way.x, y = l.way.y, label = l.way.name },
        text = (kind == "drop" and L("Sur : ", "On: ") or kind == "skin" and L("À dépecer : ", "Skin: ") or L("Chez : ", "From: ")) .. short(l[2]) }
    end
  end
  local gather = ask(ns.GatherZones, id)
  local r = gather and num(ranks[gather.line])
  if r and r >= gather.skill then
    local at, zone = gatherSpot(gather)
    local name = zone and mapName(zone.map)
    if at then at.label = (G.itemName(id)); found.gather = { at = at, text = L("À récolter", "Gather") .. (name and (L(" : ", ": ") .. name) or "") } end
  end
  -- Ce que tant de monstres laissent : la zone qui en rapporte le plus à ton niveau (module Monstres, s'il est là)
  local farm = wide and bestFarm(id) or nil
  if farm then all[#all + 1] = L("Meilleure zone pour toi : ", "Best zone for you: ") .. farm.zone .. " · " .. farm.names end
  -- Un cuir vient du dépeçage : sans ce métier il s'achète, et on ne cite pas la rare bête qui en laisse un
  local hide = found.skin ~= nil
  if not ranks[SKINNING] then found.skin = nil end
  if wide or hide and (found.skin or ah) then found.drop = nil end
  -- Ce qui se fabrique : par toi si tu sais, sinon au marché ; un monstre qui en laisse parfois n'est pas un conseil
  local recipe = not found.shop and not found.gather and ask(ns.RecipeSpellOfItem, id)
  local e = recipe and call("RecipeBySpell", recipe)
  if type(e) == "table" and #(e.reag or {}) > 0 then
    if call("RecipeKnown", e, ranks) then
      found.made = { text = string.format(L("À fabriquer : %d × %s", "Craft it: %d × %s"), e.reag[2], (G.itemName(e.reag[1]))) }
      all[#all + 1] = L("Tu sais le fabriquer", "You can craft it")
    end
    if found.made or ah then found.drop = nil end
  end
  local how, best
  for _, k in ipairs({ "shop", "gather", "made", "drop", "skin" }) do if found[k] then how, best = k, found[k] break end end
  if not best and ah and ah > 0 then how, best = "ah", { at = auction(), text = L("Hôtel des ventes", "Auction house") } end
  if not best and found.few then how, best = "few", found.few end
  if not best and farm then how, best = "farm", { at = farm.at, text = L("Sur : ", "On: ") .. farm.name .. ", " .. farm.zone } end
  if not best and wide then how, best = "wide", { text = L("Butin de nombreux monstres", "Loot from many monsters") } end
  best = best or {}
  if ah and ah > 0 then all[#all + 1] = L("Hôtel des ventes : ", "Auction house: ") .. ns.MoneyText(ah) end
  local unit = (how == "shop" or how == "few") and shop or how == "ah" and ah or nil
  return { at = best.at, text = best.text, lines = all, unit = unit, how = how }
end
function G.where(id)
  local t, map = GetTime and GetTime() or 0, here()
  local k = kept[id]
  if k and k.map == map and t - k.t < 20 and t >= k.t then return k.w end
  local ok, w = pcall(look, id)
  w = ok and w or { lines = {} }
  kept[id] = { t = t, map = map, w = w }
  return w
end
function G.forgetWhere() kept = {} end

-- Donjon ou raid : d'abord du monde (01/01/2027, « pour les donjons et raids, il ne faut pas oublier d'indiquer qu'il faut
-- monter un groupe »). Combien vous êtes sur combien, les niveaux conseillés, et la recherche de groupe du jeu d'un clic
-- sur la page de l'objectif. Fait : le groupe est complet, tu es dans un raid (on y entre rarement à 40 tout juste), ou tu
-- es déjà dans l'instance. Très au-dessus du niveau du donjon : un simple conseil, l'étape ne t'arrête pas.
local function groupNow()
  local _, kind = ask(IsInInstance)
  if kind == "pvp" or kind == "arena" then return 1, false end -- (le groupe d'un champ de bataille n'est pas le tien)
  return math.max(1, num(ask(GetNumGroupMembers)) or 0), ask(IsInRaid) == true
end
function G.group(zone)
  local i = ns.INSTANCE_INFO and ns.INSTANCE_INFO[zone]
  local size = i and num(i[3]) or 5
  if size < 2 then return nil end
  local cur, raid = groupNow()
  local lvl = num(ask(UnitLevel, "player")) or 60
  local easy = i and lvl > i[2] + 10
  local s = { group = zone, cur = math.min(cur, size), need = size, quiet = easy or nil,
    text = easy and L("Groupe conseillé", "Group advised") or size > 10 and L("Rejoins ou forme un raid", "Join or form a raid") or size > 5 and L("Forme un groupe de raid", "Form a raid group") or L("Forme un groupe", "Form a group"),
    count = L("joueurs", "players"), done = G.inside(zone) or cur >= size or size > 5 and raid or false }
  if i then s.where = i[1] == i[2] and string.format(L("Niveau %d conseillé", "Level %d advised"), i[1]) or string.format(L("Niveaux %d à %d conseillés", "Levels %d to %d advised"), i[1], i[2]) end
  s.tip = (s.where and (s.where .. ".\n") or "") .. L("Demande à ta guilde, dans la discussion, ou passe par la recherche de groupe du jeu.", "Ask your guild, ask in chat, or use the game's group finder.")
  local acts = not s.done and ask(ns.GroupActivitiesOf, zone)
  if type(acts) == "table" and #acts > 0 and ns.SearchGroupFor then
    s.act, s.actText = function() ns.SearchGroupFor(zone) end, L("Clic : chercher un groupe", "Click: look for a group")
  end
  return s
end
-- Le donjon ou le raid d'une quête (son aile si on la connaît), d'après la liste des quêtes de chaque instance
local zoneOf
function G.questZone(q)
  if not zoneOf then
    if not ns.INST_QUESTS then return nil end
    zoneOf = {}
    for zid, list in pairs(ns.INST_QUESTS) do
      for _, raw in ipairs(list) do
        local id = tonumber(raw:match("^(%d+)|"))
        if id then zoneOf[id] = ask(ns.WingOf, zid, "q", id) or zid end
      end
    end
  end
  return zoneOf[q]
end

-- Une quête de ton journal, racontée par le jeu (01/01/2027, « terminer la quête ne dit pas quoi, ni l'état actuel, ni où ») :
-- une étape par objectif pas fini (« Ambre de sang : 7/15 »), son endroit, et le nom de la quête dessous ; finie : à qui la
-- rendre. Rend nil si elle n'est pas dans le journal.
function G.questName(q)
  local t = ask(ns.QuestTitle, q)
  return ns.isStr(t) and not t:find("^Quête n° ") and t or nil
end
local function spot(p, label)
  return type(p) == "table" and num(p.map) and num(p.x) and num(p.y) and p.x > 0 and { map = p.map, x = p.x, y = p.y, label = label } or nil
end
function G.onQuest(q) return ask(C_QuestLog and C_QuestLog.IsOnQuest, q) == true end
function G.questWhere(q, map)
  local name, zone = G.questName(q), mapName(map)
  name = name and string.format(L("Quête « %s »", "Quest “%s”"), name) or nil
  return name and zone and (name .. ", " .. zone) or name or zone
end
function G.questSteps(q)
  if not (num(q) and G.onQuest(q)) then return nil end
  local name = G.questName(q)
  if ask(C_QuestLog.IsComplete, q) == true then
    local e = ask(ns.QuestTurnIn, q)
    e = type(e) == "table" and e or {}
    local who = ns.isStr(e.name) and e.name or nil
    return { { text = who and name and string.format(L("Rends « %s » à %s", "Hand in “%s” to %s"), name, who) or string.format(L("Rends « %s »", "Hand in “%s”"), name or "?"),
      at = spot(e, who or name), where = mapName(e.map) } }
  end
  local out, near = {}, ask(ns.QuestObjectiveSpot, q)
  near = type(near) == "table" and near or {}
  local list = ask(C_QuestLog.GetQuestObjectives, q)
  for _, o in ipairs(type(list) == "table" and list or {}) do
    local t = type(o) == "table" and ns.isStr(o.text) and o.text or ""
    -- (le jeu écrit « 7/15 Ambre de sang » ou « Ambre de sang : 7/15 » : le compte est montré à part)
    local clean = t:gsub("^%s*%d+/%d+%s+", ""):gsub("%s*:%s*%d+/%d+%s*$", "")
    if clean:find("%S") then
      local need, cur = num(o.numRequired), num(o.numFulfilled)
      local s = { text = clean, done = o.finished == true }
      if need and need > 1 then s.need, s.cur = need, math.min(cur or 0, need) end
      if not s.done and (near.text == nil or near.text == o.text) then s.at = spot(near, clean) end
      if not s.done then s.where = G.questWhere(q, s.at and s.at.map) end
      out[#out + 1] = s
    end
  end
  if #out == 0 then out[1] = { text = string.format(L("Fais « %s »", "Complete “%s”"), name or "?"), at = spot(near, name), where = mapName(near.map) } end
  -- (un objectif qu'on sait situer d'abord)
  for i, s in ipairs(out) do if s.at and not s.done then table.insert(out, 1, table.remove(out, i)) break end end
  -- Elle se passe dans un donjon ou un raid : un groupe, puis l'entrée. (Un objectif qu'on sait situer ailleurs, dehors :
  -- il se fait d'abord, sans groupe.)
  local zone = G.questZone(q)
  local door = zone and G.entrance(zone)
  if zone and (not near.map or door and near.map == door.map and math.abs(near.x - door.x) < 3 and math.abs(near.y - door.y) < 3) then
    local name2 = ns.Tr(ask(ns.InstanceName, zone) or "")
    for _, s in ipairs(out) do
      if not s.done then
        s.at, s.zid = s.at or door, zone
        if name2 ~= "" then s.where = (name and string.format(L("Quête « %s »", "Quest “%s”"), name) .. ", " or "") .. name2 end
      end
    end
    local group = G.group(zone)
    if group then table.insert(out, 1, group) end
  end
  return out
end

-- L'étape d'une matière : « Étoffe runique : 12/20 », où la prendre, ce que coûte ce qui manque. any : ces étapes se font
-- dans l'ordre qu'on veut (G.steps choisit celle qui est dans ta zone).
function G.mat(id, need, have)
  have = num(have) or num(call("OwnedCount", id)) or 0
  need = num(need) or 1
  local s = { text = (G.itemName(id)), cur = math.min(have, need), need = need, done = have >= need, item = id, any = true }
  if not s.done then
    local w = G.where(id)
    s.at, s.where, s.how = w.at, w.text, w.how
    s.tip = #w.lines > 0 and table.concat(w.lines, "\n") or nil
    s.cost = w.unit and w.unit * (need - have) or nil
    if w.how == "ah" or G.inMail(id) >= need - have then G.market(s, id, need - have, w.unit) end
  end
  return s
end
