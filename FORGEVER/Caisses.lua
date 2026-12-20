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
-- opts : { noOwn = sans ce que tu as déjà (sacs et banque), only = une seule sorte de caisse (comparaison) }
-- Les prix montent avec la quantité : quand les offres d'un objet ont été lues (ns:AHDepth), chaque exemplaire de plus se
-- paie au palier suivant ; plus rien en vente : seulement chez un marchand ou à fabriquer, sinon plus possible.
-- Rend aussi : max[id] = prix le plus haut payé à l'unité, spend[id] = total payé, own[id] = pris dans tes sacs,
-- thin[id] = l'hôtel des ventes n'en a pas assez.
function ns:FavorPlan(want, bonus, level, opts)
  read()
  opts = type(opts) == "table" and opts or {}
  want = math.max(0, math.min(ns.FAVOR_MAX, math.floor(tonumber(want) or 0)))
  local mult, used, bought, costs, depths = bonus and 1.15 or 1, {}, {}, {}, {}
  local plan = { want = want, favor = 0, cost = 0, crates = 0, rows = {}, buy = {}, max = {}, spend = {}, own = {}, thin = {}, label = false }
  local function left(id)
    if opts.noOwn then return 0 end
    return math.max(0, self:OwnedCount(id) - (used[id] or 0))
  end
  local function info(id)
    local c = costs[id]
    if c == nil then
      local x = self:ItemCost(id)
      -- Sans limite : le marchand (sauf ceux qui n'en ont que quelques-uns), ou la fabrication
      local alt = x.vendor and not x.limited and x.vendor or nil
      if x.craft and (not alt or x.craft.unit < alt) then alt = x.craft.unit end
      c = { unit = x.unit, alt = alt, depth = x.ah and self.AHDepth and self:AHDepth(id) or nil }
      if c.depth and #c.depth == 0 then c.depth = nil end
      costs[id] = c
    end
    return c
  end
  -- Ce que coûtent k exemplaires de plus, quand « b » sont déjà achetés : prix total, prix le plus haut ; nil : impossible
  local function buyCost(id, k, b)
    local c = info(id)
    if not c.depth then
      if not c.unit then return nil end
      return c.unit * k, c.unit
    end
    local total, top, skip = 0, 0, b
    for _, lv in ipairs(c.depth) do
      if k <= 0 then break end
      if c.alt and c.alt <= lv.p then break end -- (plus cher que le marchand : le reste chez lui)
      local avail = lv.n
      if skip > 0 then local s2 = math.min(skip, avail); skip, avail = skip - s2, avail - s2 end
      local take = math.min(k, avail)
      if take > 0 then total, top, k = total + take * lv.p, math.max(top, lv.p), k - take end
    end
    if k > 0 then
      if not c.alt then return nil, nil, true end
      total, top = total + k * c.alt, math.max(top, c.alt)
    end
    return total, top
  end
  -- Ce que coûtent n de plus : les tiens d'abord ; nil : pas de prix (ou plus assez en vente)
  local function cost(id, n)
    local own = math.min(left(id), n)
    if own >= n then return 0, own, 0 end
    local v, top, thin = buyCost(id, n - own, bought[id] or 0)
    if thin then plan.thin[id] = true end
    if not v then return nil end
    return v, own, top
  end
  local list = {}
  for id, c in pairs(crates) do if (level or 60) >= c.level and (not opts.only or opts.only == id) then list[#list + 1] = c end end
  table.sort(list, function(a, b) return a.id < b.id end)
  local label, byKey = opts.only == nil and self.FavorLabelOpen(), {}
  for _ = 1, 400 do -- (au plus 400 caisses : 6000 faveurs à 15 par caisse)
    if plan.favor >= want then break end
    local best
    for _, c in ipairs(list) do
      local cc, co, ct = cost(c.id, 1)
      if cc then
        for i, lot in ipairs(c.lots) do
          local lc, lo, lt = cost(lot.item, lot.n)
          if lc then
            local per = (cc + lc) / (c.favor * mult)
            if not best or per < best.per then best = { per = per, c = c, i = i, cc = cc, co = co, ct = ct, lc = lc, lo = lo, lt = lt } end
          end
        end
      end
    end
    if not best then plan.short = true break end
    local c, lot = best.c, best.c.lots[best.i]
    used[c.id] = (used[c.id] or 0) + best.co
    used[lot.item] = (used[lot.item] or 0) + best.lo
    local function took(id, own, paid, n, top)
      if own > 0 then plan.own[id] = (plan.own[id] or 0) + own end
      if n > 0 then
        plan.buy[id] = (plan.buy[id] or 0) + n
        bought[id] = (bought[id] or 0) + n
        plan.spend[id] = (plan.spend[id] or 0) + paid
        plan.max[id] = math.max(plan.max[id] or 0, top or 0)
      end
    end
    took(c.id, best.co, best.cc, 1 - best.co, best.ct)
    took(lot.item, best.lo, best.lc, lot.n - best.lo, best.lt)
    local key = c.id .. ":" .. best.i
    local r = byKey[key]
    if not r then r = { crate = c, lot = lot, n = 0, cost = 0, own = 0 }; byKey[key] = r; plan.rows[#plan.rows + 1] = r end
    r.n, r.cost, r.own = r.n + 1, r.cost + best.cc + best.lc, r.own + best.co + best.lo
    plan.favor = plan.favor + c.favor * mult
    if label then plan.favor, plan.label, label = plan.favor + ns.FAVOR_LABEL, true, false end
    plan.cost, plan.crates = plan.cost + best.cc + best.lc, plan.crates + 1
  end
  plan.per = plan.favor > 0 and plan.cost / plan.favor or nil
  plan.favor = math.floor(plan.favor + 0.001)
  return plan
end
-- Toutes les caisses comparées pour le même objectif, chacune seule : { crate, n (caisses), cost, favor, each (la première,
-- remplie), per, short (l'hôtel des ventes n'en a pas assez) }, la moins chère par faveur d'abord, sans prix à la fin
function ns:FavorCompare(want, bonus, level, noOwn)
  read()
  local out = {}
  for id, c in pairs(crates) do
    if (level or 60) >= c.level then
      local one = self:FavorPlan(1, bonus, level, { noOwn = noOwn, only = id })
      local all = self:FavorPlan(want, bonus, level, { noOwn = noOwn, only = id })
      out[#out + 1] = { crate = c, id = id, n = all.crates, cost = all.cost, favor = all.favor, each = one.crates > 0 and one.cost or nil,
        per = all.per, short = all.short and all.crates > 0 or nil }
    end
  end
  table.sort(out, function(a, b)
    if (a.per == nil) ~= (b.per == nil) then return b.per == nil end
    if a.per ~= b.per then return a.per < b.per end
    return a.id < b.id
  end)
  return out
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
-- Une caisse de commerce, n'importe laquelle, demande cet objet (même sans l'avoir encore) : { caisse, n } ou nil
function ns.CrateGood(item)
  read()
  for _, x in pairs(crates) do
    for _, lot in ipairs(x.lots) do if lot.item == item then return { crate = x, n = lot.n } end end
  end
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

---------------------------------------------------------------------------
-- Caisse de ravitaillement endommagée de Terremine (272151, vendue par Pix Xizzix contre des Réaux) : ce qu'elle peut
-- contenir et ce qu'elle vaut en moyenne aux prix de l'hôtel des ventes de ton royaume.
-- Contenu, nombre de fois et quantités : onglet « Contains » de Wowhead Forever, 1 108 caisses ouvertes (20/12/2026).
---------------------------------------------------------------------------
ns.REAL_CRATE = { id = 272151, opened = 1108, items = { -- { objet, fois, quantité min, max }
  { 15417, 103, 2, 3 }, { 13467, 103, 2, 5 }, { 13755, 103, 2, 4 }, { 13422, 97, 2, 5 }, { 13466, 95, 2, 5 },
  { 13465, 94, 2, 5 }, { 12820, 90, 2, 3 }, { 8846, 89, 2, 5 }, { 13463, 89, 2, 5 }, { 10620, 85, 2, 5 },
  { 14344, 66, 1, 3 }, { 13468, 64, 1, 1 }, { 7082, 62, 1, 1 }, { 7078, 57, 1, 1 }, { 12363, 55, 1, 1 },
  { 7080, 48, 1, 1 }, { 16203, 47, 2, 3 }, { 12811, 46, 1, 1 }, { 12364, 22, 1, 1 },
} }
-- Valeur moyenne d'une caisse (prix connus seulement) et le détail trié du plus rentable au moins rentable
function ns:RealCrateValue()
  local c, rows, total, missing = ns.REAL_CRATE, {}, 0, 0
  for _, x in ipairs(c.items) do
    local p, avg = x[2] / c.opened, (x[3] + x[4]) / 2
    local unit = self.AHPrice and self:AHPrice(x[1]) or nil
    local v = unit and p * avg * unit or nil
    if v then total = total + v else missing = missing + 1 end
    rows[#rows + 1] = { item = x[1], p = p, min = x[3], max = x[4], value = v }
  end
  table.sort(rows, function(a, b)
    if (a.value or -1) ~= (b.value or -1) then return (a.value or -1) > (b.value or -1) end
    return a.p > b.p
  end)
  return rows, total, missing
end
table.insert(ns.TOOLTIP_EXTRA, function(tip, id, _, head)
  if id ~= ns.REAL_CRATE.id or not ns:ConfortOn("crateTip") then return end
  local rows, total, missing = ns:RealCrateValue()
  head()
  ns.TrAdd(tip, "|cffffd100" .. ns.Tr("Peut contenir") .. "|r")
  for i, x in ipairs(rows) do
    if i > 6 then break end
    local q = x.min == x.max and tostring(x.min) or (x.min .. "-" .. x.max)
    ns.TrAdd2(tip, q .. " × " .. plain(x.item), string.format("%.0f %%", x.p * 100), 1, 1, 1, 1, 1, 1)
  end
  if #rows > 6 then ns.TrAdd(tip, "|cff9a9a9a" .. string.format(ns.Tr("et %d autres objets"), #rows - 6) .. "|r") end
  if total > 0 then
    ns.TrAdd2(tip, "|cffffd100" .. ns.Tr("Valeur moyenne à l'hôtel des ventes") .. "|r", (missing > 0 and "≈ " or "") .. m(total), 1, 1, 1, 1, 1, 1)
  end
end)
