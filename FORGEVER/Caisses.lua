local _, ns = ...

-- Caisses détournées et commissions d'artisan : ce que chacune te coûte aux prix de ton royaume (données : CaissesData.lua).
--   * Une caisse étiquetée se remplit avec UN des lots de sa liste ; scellée, elle se rend à Marcy Baker (Alliance, Les
--     Carmines) ou à Dokimi (Horde, Les Tarides) contre des faveurs marchandes (monnaie 3402) et un peu d'argent.
--   * Une commission demande un objet fabriqué, à porter au client que montre ta carte. Depuis le 08/12/2026 chacune ne
--     compte qu'une fois par personnage, et le jeu ne dit pas lesquelles sont faites : leur quête, elle, le sait.
-- Rien ne s'achète tout seul : la page dit quoi acheter, un clic le cherche à l'hôtel des ventes.
ns.FAVOR_CURRENCY = 3402
local FAVOR = { { 5, 10 }, { 10, 20 }, { 15, 30 }, { 20, 40 } } -- par rang : matière brute, matière travaillée
local LEVEL = { 10, 10, 20, 35 } -- niveau demandé par les caisses (table ItemSparse)
local REP, PURSE = { [2] = 175, [3] = 225, [4] = 300 }, { [2] = 10000, [3] = 25000, [4] = 60000 } -- commissions : réputation, bourse au mieux
local RANK = { { "Apprenti", "Apprentice" }, { "Compagnon", "Journeyman" }, { "Expert", "Expert" }, { "Artisan", "Artisan" } }
function ns.CrateRank(r) return ns.FrEn(RANK[r][1], RANK[r][2]) end

local crates, writs
local function read()
  if crates then return end
  crates, writs = {}, {}
  for id, rank, craft, lots in (ns.CRATES or ""):gmatch("(%d+)=(%d)(%d):(%S+)") do
    rank, craft = tonumber(rank), tonumber(craft)
    local c = { id = tonumber(id), rank = rank, craft = craft == 2, favor = FAVOR[rank][craft], level = LEVEL[rank], lots = {} }
    c.money = c.favor * 50 -- (la moitié du nombre de faveurs, en pièces d'argent)
    for item, n in lots:gmatch("(%d+)x(%d+)") do c.lots[#c.lots + 1] = { item = tonumber(item), n = tonumber(n) } end
    crates[c.id] = c
  end
  for id, fr, en in (ns.CRATE_NAMES or ""):gmatch("(%d+)=([^|\n]+)|([^\n]+)") do if crates[tonumber(id)] then crates[tonumber(id)].name = { fr, en } end end
  for id, rank, quest, item, n in (ns.WRITS or ""):gmatch("(%d+)=(%d):(%d+):(%d+)x(%d+)") do
    rank = tonumber(rank)
    writs[tonumber(id)] = { id = tonumber(id), rank = rank, quest = tonumber(quest), item = tonumber(item), n = tonumber(n), rep = REP[rank], purse = PURSE[rank] }
  end
end
function ns.CrateOf(id) read(); return crates[id] end
function ns.WritOf(id) read(); return writs[id] end
function ns.CrateName(c) return c.name and ns.FrEn(c.name[1], c.name[2]) or ns:ItemLinkOrName(c.id) end

-- Ce que coûte un lot : { item, n, own, unit, src, cost = le lot entier, buy = ce qu'il te reste à payer }
local function priced(lot)
  local c = ns:ItemCost(lot.item)
  local own = ns:OwnedCount(lot.item)
  return { item = lot.item, n = lot.n, own = own, unit = c.unit, src = c.src, cost = c.unit and c.unit * lot.n, buy = own >= lot.n and 0 or c.unit and c.unit * (lot.n - own), craft = c.craft or c.craftIncomplete }
end
-- Les façons de remplir une caisse, la moins chère d'abord (sans prix : à la fin) ; ready : un lot que tu as déjà en entier
function ns:CrateCost(id)
  local c = ns.CrateOf(id)
  if not c then return nil end
  local l, ready = {}, nil
  for i, lot in ipairs(c.lots) do l[i] = priced(lot) end
  table.sort(l, function(a, b)
    if (a.cost == nil) ~= (b.cost == nil) then return b.cost == nil end
    if a.cost ~= b.cost then return a.cost < b.cost end
    return a.item < b.item
  end)
  for _, x in ipairs(l) do if not ready and x.own >= x.n then ready = x end end
  return { crate = c, lots = l, best = l[1].cost and l[1] or nil, ready = ready, per = l[1].cost and l[1].cost / c.favor or nil }
end
-- La commission : son objet, son propre prix si tu ne l'as pas, et si ce personnage l'a déjà faite
function ns:WritDone(id)
  local w = ns.WritOf(id)
  local C = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
  if not (w and C) then return false end
  local ok, done = pcall(C, w.quest)
  return ok and done == true
end
function ns:WritCost(id)
  local w = ns.WritOf(id)
  if not w then return nil end
  local x = priced(w)
  local have = self:OwnedCount(id)
  local paper = have == 0 and self:AHPrice(id) or nil
  return { writ = w, lot = x, have = have, paper = paper, done = self:WritDone(id), cost = x.cost and x.cost + (paper or 0) or nil, per = x.cost and (x.cost + (paper or 0)) / w.rep or nil }
end

-- Toutes les caisses, la moins chère par faveur d'abord, et toutes les commissions, la moins chère par point de réputation
local function byPer(a, b)
  if (a.per == nil) ~= (b.per == nil) then return b.per == nil end
  if a.per ~= b.per then return a.per < b.per end
  return a.id < b.id
end
function ns:CrateList()
  read()
  local out = {}
  for id in pairs(crates) do local c = self:CrateCost(id); c.id, c.have = id, self:OwnedCount(id); out[#out + 1] = c end
  table.sort(out, byPer)
  return out
end
function ns:WritList()
  read()
  local out = {}
  for id in pairs(writs) do local w = self:WritCost(id); w.id = id; out[#out + 1] = w end
  table.sort(out, byPer)
  return out
end
-- Objets dont le prix manque ou date (lus à l'hôtel des ventes sur ton clic, Crafting.lua)
function ns:CrateItems(kind)
  read()
  local out, seen = {}, {}
  local function add(id) if not seen[id] then seen[id] = true; out[#out + 1] = id end end
  if kind == "writs" then for id, w in pairs(writs) do if not self:WritDone(id) then add(w.item) end end
  else for id, c in pairs(crates) do add(id); for _, lot in ipairs(c.lots) do add(lot.item) end end end -- (la caisse aussi : elle s'achète)
  table.sort(out)
  return out
end
-- Calculateur : la façon la moins chère d'obtenir « want » faveurs. Une caisse à la fois, toujours celle qui coûte le moins par
-- faveur pour sa prochaine copie (avec son lot le moins cher) ; caisses et composants que tu as déjà d'abord, gratuits.
--   * bonus : héritage « Performance Bonus » au rang 3, +15 % de faveurs par caisse ;
--   * la toute première caisse rendue rapporte 50 faveurs de plus tant que la quête de l'étiquette d'expédition n'est pas faite
--     (98247 Alliance, 98248 Horde).
-- Source : le calculateur de faveur de OneForAll (GPL-3.0-or-later), règles et quêtes ; le calcul est le nôtre.
ns.FAVOR_MAX, ns.FAVOR_LABEL = 6000, 50 -- (la récompense la plus chère en demande 6000)
function ns.FavorLabelOpen()
  local C = C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
  if not C then return false end
  for _, q in ipairs({ 98247, 98248 }) do local ok, d = pcall(C, q); if ok and d then return false end end
  return true
end
function ns:FavorPlan(want, bonus, level)
  read()
  want = math.max(0, math.min(ns.FAVOR_MAX, math.floor(tonumber(want) or 0)))
  local mult, used, prices = bonus and 1.15 or 1, {}, {}
  local plan = { want = want, favor = 0, cost = 0, crates = 0, rows = {}, buy = {}, label = false }
  local function left(id) return math.max(0, self:OwnedCount(id) - (used[id] or 0)) end
  local function unit(id)
    if prices[id] == nil then prices[id] = self:ItemCost(id).unit or false end
    return prices[id] or nil
  end
  -- Ce que coûtent n de plus : les tiens d'abord ; nil : pas de prix
  local function cost(id, n)
    local own = math.min(left(id), n)
    if own >= n then return 0, own end
    local u = unit(id)
    if not u then return nil end
    return u * (n - own), own
  end
  local list = {}
  for id, c in pairs(crates) do if (level or 60) >= c.level then list[#list + 1] = c end end
  table.sort(list, function(a, b) return a.id < b.id end)
  local label, byKey = self.FavorLabelOpen(), {}
  for _ = 1, 400 do -- (au plus 400 caisses : 6000 faveurs à 15 par caisse)
    if plan.favor >= want then break end
    local best
    for _, c in ipairs(list) do
      local cc, co = cost(c.id, 1)
      if cc then
        for i, lot in ipairs(c.lots) do
          local lc, lo = cost(lot.item, lot.n)
          if lc then
            local per = (cc + lc) / (c.favor * mult)
            if not best or per < best.per then best = { per = per, c = c, i = i, cc = cc, co = co, lc = lc, lo = lo } end
          end
        end
      end
    end
    if not best then plan.short = true break end
    local c, lot = best.c, best.c.lots[best.i]
    used[c.id] = (used[c.id] or 0) + 1
    used[lot.item] = (used[lot.item] or 0) + lot.n
    if best.co < 1 then plan.buy[c.id] = (plan.buy[c.id] or 0) + 1 end
    if best.lo < lot.n then plan.buy[lot.item] = (plan.buy[lot.item] or 0) + lot.n - best.lo end
    local key = c.id .. ":" .. best.i
    local r = byKey[key]
    if not r then r = { crate = c, lot = lot, n = 0, cost = 0 }; byKey[key] = r; plan.rows[#plan.rows + 1] = r end
    r.n, r.cost = r.n + 1, r.cost + best.cc + best.lc
    plan.favor = plan.favor + c.favor * mult
    if label then plan.favor, plan.label, label = plan.favor + ns.FAVOR_LABEL, true, false end
    plan.cost, plan.crates = plan.cost + best.cc + best.lc, plan.crates + 1
  end
  plan.per = plan.favor > 0 and plan.cost / plan.favor or nil
  plan.favor = math.floor(plan.favor + 0.001)
  return plan
end
-- Une caisse ou une commission de tes sacs attend cet objet : { caisse, n }, commission
function ns.CratesWanting(item)
  read()
  local c, w
  for id, x in pairs(crates) do
    for _, lot in ipairs(x.lots) do if lot.item == item and not c and ns:OwnedCount(id) > 0 then c = { crate = x, n = lot.n } end end
  end
  for id, x in pairs(writs) do if x.item == item and not w and ns:OwnedCount(id) > 0 and not ns:WritDone(id) then w = x end end
  return c, w
end
-- Faveurs marchandes en poche ; faction du commerce et ton rang chez elle
function ns:FavorCount()
  local ok, i = pcall(function() return C_CurrencyInfo.GetCurrencyInfo(ns.FAVOR_CURRENCY) end)
  i = ok and type(i) == "table" and i or {}
  return ns.isNum(i.quantity) and i.quantity or 0, i.iconFileID
end
function ns.TradeFaction() return UnitFactionGroup and UnitFactionGroup("player") == "Horde" and 2587 or 2586 end
-- Où se rendent les caisses : carte, x, y, nom
function ns.CrateDesk()
  if UnitFactionGroup and UnitFactionGroup("player") == "Horde" then return 1413, 42, 34, "Dokimi" end
  return 1433, 10.5, 72.7, "Marcy Baker"
end

---------------------------------------------------------------------------
-- Infobulles : le lot le moins cher d'une caisse ; pour une commission, déjà faite ou non, et ce que coûte l'objet
---------------------------------------------------------------------------
local function m(v) return ns.MoneyText(math.floor(v + 0.5)) end
local function plain(id) return (ns:ItemLinkOrName(id):gsub("[%[%]]", "")) end
function ns.LotText(x) return x.n .. " × " .. plain(x.item) end
local function right(x) return x.own >= x.n and "|cff59ff73" .. ns.Tr("déjà dans tes sacs") .. "|r" or x.cost and m(x.cost) or "|cff9a9a9a" .. ns.Tr("prix inconnu") .. "|r" end
table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head)
  local crate, writ = ns.CrateOf(id), ns.WritOf(id)
  if not (crate or writ) or not ns:ConfortOn("crateTip") then return end
  head()
  if crate then
    local c = ns:CrateCost(id)
    ns.TrAdd2(tip, "|cffffd100" .. ns.Tr("Faveurs marchandes") .. "|r", "+" .. crate.favor, 1, 1, 1, 1, 1, 1)
    for i, x in ipairs(c.lots) do
      if i > 3 then break end
      ns.TrAdd2(tip, (i == 1 and x.cost and "|cffffd100" .. ns.Tr("Le moins cher") .. "|r " or "|cff9a9a9a" .. ns.Tr("ou") .. "|r ") .. ns.LotText(x), right(x), 1, 1, 1, 1, 1, 1)
    end
    if c.ready and c.ready ~= c.lots[1] and c.ready ~= c.lots[2] and c.ready ~= c.lots[3] then ns.TrAdd2(tip, "|cff9a9a9a" .. ns.Tr("ou") .. "|r " .. ns.LotText(c.ready), right(c.ready), 1, 1, 1, 1, 1, 1) end
  else
    local w = ns:WritCost(id)
    if w.done then ns.TrAdd(tip, "Déjà faite par ce personnage : elle ne rapporte plus rien.", 1, 0.35, 0.3, true) return end
    ns.TrAdd2(tip, "|cffffd100" .. ns.Tr("Réputation") .. "|r", "+" .. writ.rep, 1, 1, 1, 1, 1, 1)
    ns.TrAdd2(tip, "|cffffd100" .. ns.Tr("À fournir") .. "|r " .. ns.LotText(w.lot), right(w.lot), 1, 1, 1, 1, 1, 1)
  end
end)
