local ADDON, ns = ...

-- Coût de fabrication : pour chaque recette connue de tes personnages, le prix de chaque composant
-- (marchand s'il en vend, sinon hôtel des ventes), et, quand un de tes personnages sait fabriquer le composant,
-- ce qu'il lui coûterait de le faire lui-même. Le moins cher est retenu et expliqué.
--
-- Données lues dans le jeu (rien n'est inventé) :
--   recettes et composants : fenêtre du métier (ouverte par toi ou par la lecture automatique quotidienne) ;
--   prix des marchands : chaque marchand visité (WFO_DB.syncVendor) ;
--   prix de l'hôtel des ventes : scan de l'addon (équipement), puis scan des composants, sinon Auctionator.

local MAX_DEPTH = 3      -- composants de composants : trois niveaux au plus

local function db()
  ns.db.crafts = ns.db.crafts or {}
  return ns.db.crafts
end
function ns:CraftDB() return db() end
-- Un de tes personnages connaît encore cette recette (métier abandonné : « by » est vidé, voir Guild.lua)
local function known(r) return type(r) == "table" and type(r.by) == "table" and next(r.by) ~= nil end
ns.CraftKnown = known

local function itemIdOf(link) return link and tonumber(link:match("item:(%d+)")) end

-- Recette lue : clé = objet fabriqué (nombre) ou « s<sort> » (enchantement sans objet)
local function store(key, name, prof, made, reagents)
  if not key or not next(reagents) then return end
  local d = db()
  local r = d[key] or { by = {} }
  r.n, r.p, r.m, r.r, r.t = name or r.n, prof or r.p, made or r.m or 1, reagents, time()
  r.by = r.by or {}
  r.by[ns.charKey or "?"] = true
  d[key] = r
  if ns.RecipeReadFromGame then pcall(ns.RecipeReadFromGame, key) end
end

-- Fiche d'une recette (son sort) : { item = objet créé, made = quantité, r = { [composant] = nombre } }. Elle ne change
-- pas en cours de jeu : demandée une fois par session (une fiche encore vide est redemandée). nil si le jeu ne répond pas.
local recipeParts = {}
function ns.RecipeParts(rid)
  local c = recipeParts[rid]
  if c then return c end
  if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then return nil end
  local ok, sc = pcall(C_TradeSkillUI.GetRecipeSchematic, rid, false)
  if not ok or type(sc) ~= "table" then return nil end
  local reagents = {}
  for _, slot in ipairs(sc.reagentSlotSchematics or {}) do
    local basic = slot.reagentType == nil or slot.reagentType == 1 or (Enum and Enum.CraftingReagentType and slot.reagentType == Enum.CraftingReagentType.Basic)
    local first = slot.reagents and slot.reagents[1]
    if basic and first and first.itemID and (slot.quantityRequired or 0) > 0 then reagents[first.itemID] = (reagents[first.itemID] or 0) + slot.quantityRequired end
  end
  c = { item = sc.outputItemID, made = ((sc.quantityMin or 1) + (sc.quantityMax or sc.quantityMin or 1)) / 2, r = reagents }
  if next(reagents) then recipeParts[rid] = c end
  return c
end

-- Lecture des composants de toutes les recettes de la fenêtre de métier ouverte.
-- « ids », « names » : recettes apprises déjà lues par l'appelant (sinon relues dans la fenêtre)
function ns:ScanCraftReagents(prof, ids, names)
  if not self.db then return 0 end
  local n = 0
  -- Interface moderne
  if not ids and C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo then
    ids, names = {}, {}
    for _, rid in ipairs(ns.RecipeIDs()) do
      local okI, ri = pcall(C_TradeSkillUI.GetRecipeInfo, rid)
      if okI and ri and ri.learned then ids[#ids + 1] = rid; names[#ids] = ri.name end
    end
  end
  for i, rid in ipairs(ids or {}) do
    local c = ns.RecipeParts(rid)
    if c then store(c.item or ("s" .. rid), names and names[i], prof, c.made, c.r); n = n + 1 end
  end
  -- Ancienne interface : métiers
  if n == 0 and GetNumTradeSkills and GetTradeSkillNumReagents then
    for i = 1, GetNumTradeSkills() or 0 do
      local okI, name, kind = pcall(GetTradeSkillInfo, i)
      if okI and kind and kind ~= "header" and kind ~= "subheader" then
        local link = GetTradeSkillItemLink and GetTradeSkillItemLink(i)
        local key = itemIdOf(link) or (link and link:match("enchant:(%d+)") and ("s" .. link:match("enchant:(%d+)")))
        local reagents = {}
        for j = 1, GetTradeSkillNumReagents(i) or 0 do
          local id = itemIdOf(GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(i, j))
          local _, _, _, count = pcall(GetTradeSkillReagentInfo, i, j)
          if id and (count or 0) > 0 then reagents[id] = (reagents[id] or 0) + count end
        end
        local lo, hi = 1, 1
        if GetTradeSkillNumMade then local okM, a, b = pcall(GetTradeSkillNumMade, i); if okM and a then lo, hi = a, b or a end end
        store(key, name, prof, (lo + hi) / 2, reagents); n = n + 1
      end
    end
  end
  -- Ancienne interface : enchantement (fenêtre « Craft »)
  if n == 0 and GetNumCrafts and GetCraftNumReagents then
    for i = 1, GetNumCrafts() or 0 do
      local okI, name, _, kind = pcall(GetCraftInfo, i)
      if okI and kind ~= "header" then
        local link = GetCraftItemLink and GetCraftItemLink(i)
        local sp = link and (link:match("enchant:(%d+)") or link:match("spell:(%d+)"))
        local key = itemIdOf(link) or (sp and ("s" .. sp))
        local reagents = {}
        for j = 1, GetCraftNumReagents(i) or 0 do
          local id = itemIdOf(GetCraftReagentItemLink and GetCraftReagentItemLink(i, j))
          local _, _, _, count = pcall(GetCraftReagentInfo, i, j)
          if id and (count or 0) > 0 then reagents[id] = (reagents[id] or 0) + count end
        end
        store(key, name, prof, 1, reagents); n = n + 1
      end
    end
  end
  return n
end

---------------------------------------------------------------------------
-- Prix d'un objet : marchand, hôtel des ventes, fabrication
---------------------------------------------------------------------------
-- Prix marchand (en cuivre) d'un objet vendu contre de l'or seulement, vu chez un marchand
-- Composants d'un enchantement (ou de toute recette par son sort) : lus de la recette déjà vue dans une fenêtre de
-- métier, sinon demandés au jeu (fiche de la recette, même si personne ne la connaît ici). { { id, n }, … } ou nil.
function ns:RecipeReagents(spell, item)
  local r = (spell and db()["s" .. spell]) or (item and db()[item])
  local out = {}
  if r and type(r.r) == "table" and next(r.r) then
    for id, n in pairs(r.r) do out[#out + 1] = { id = id, n = n } end
  elseif spell then
    local c = ns.RecipeParts(spell)
    for id, n in pairs(c and c.r or {}) do out[#out + 1] = { id = id, n = n } end
  end
  if #out == 0 then return nil end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end
-- Combien tu en as (sacs + banque du personnage ; la banque est connue une fois ouverte). « bags » : tes sacs seulement
function ns:OwnedCount(id, bags)
  local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not GetCount then return 0 end
  local ok, n = pcall(GetCount, id, not bags)
  return ok and ns.isNum(n) and n or 0
end

-- Prix de base du jeu (PrixMarchandsData.lua), en attendant celui d'un marchand visité : fournitures toujours en vente, recettes
local function prices(text)
  local t = {}
  for id, p in (text or ""):gmatch("(%d+):(%d+)") do t[tonumber(id)] = tonumber(p) end
  return t
end
local STAPLES, BOOKS = prices(ns.VENDOR_PRICES), prices(ns.VENDOR_BOOKS)
function ns:BookPrice(id) return self:VendorPrice(id) or BOOKS[id] end
function ns:VendorPrice(id)
  local v = self.db and self.db.syncVendor and self.db.syncVendor[id]
  if not ns.isStr(v) then return STAPLES[id] end
  local price, costs = v:match("^(%d+)~([^~]*)")
  price = tonumber(price)
  if price and price > 0 and (costs == nil or costs == "") then return price end
end

local function nameOf(id)
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, n = pcall(GetInfo, id)
  if ok and ns.isStr(n) then return n end
  n = ns.KeptItemName(id)
  if n then return n end
  -- (absent des fichiers du jeu aussi : le nom de la recette qui le fabrique)
  local spell = ns.RecipeSpellOfItem(id)
  local okS, s = pcall(C_Spell and C_Spell.GetSpellName or function() end, spell or 0)
  return spell and okS and ns.isStr(s) and s ~= "" and s or ("objet n° " .. id)
end
ns.CraftItemName = nameOf

local function whoText(by)
  local t = {}
  for k in pairs(by or {}) do t[#t + 1] = ns.ShortName and ns.ShortName(k) or k end
  table.sort(t)
  return table.concat(t, ", ")
end

-- Vendus en quantité limitée (ComposantsData.lua) : le marchand n'en a que quelques-uns, son prix ne vaut pas pour une grosse
-- quantité quand l'hôtel des ventes en a. Ce que tu as vu chez les marchands (Export.lua, ScanMerchant) passe avant : un
-- marchand qui en a sans limite l'emporte.
local LIMITED
function ns.VendorLimited(id)
  local seen = ns.db and type(ns.db.vendorLimited) == "table" and ns.db.vendorLimited[id]
  if seen == "u" then return false elseif seen == true then return true end
  if not LIMITED then LIMITED = {}; for x in tostring(ns.VENDOR_LIMITED or ""):gmatch("%d+") do LIMITED[tonumber(x)] = true end end
  return LIMITED[id] or false
end
-- Recettes à temps de recharge : sort → groupe. Les transmutations partagent la même recharge (catégorie 310 des
-- fichiers du jeu, build 1.60.1.71619 : arcanite, essences, légionite…) : une seule par recharge, toutes confondues.
local TRANSMUTES = { 17187, 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566, 22430, 25146, 1289305, 1317279 }
local cdGroup
local function cooldownGroup(spell)
  if not cdGroup then
    cdGroup = {}
    for _, c in ipairs(ns.CD_SPELLS or {}) do for _, sp in ipairs(c.spells) do cdGroup[sp] = c.key end end
    for _, sp in ipairs(TRANSMUTES) do cdGroup[sp] = "tr" end
    for sp in pairs(ns.COOLDOWN_RECIPES or {}) do cdGroup[sp] = cdGroup[sp] or ("s" .. sp) end
  end
  return spell and cdGroup[spell] or nil
end
-- Meilleure façon d'obtenir une unité : { unit, src = "vendor"|"ah"|"craft", vendor, ah, craft = { unit, recipe, missing }, limited }
function ns:ItemCost(id, depth, seen)
  depth, seen = depth or 0, seen or {}
  local res = { id = id }
  res.vendor = self:VendorPrice(id)
  res.ah = self:AHPrice(id)
  -- Recette d'un de tes personnages qui fabrique cet objet
  -- (cuir : dépecé ou acheté, jamais fait avec le cuir du dessous ; PlanMetier.lua)
  local r = depth < MAX_DEPTH and not seen[id] and not (ns.SKINNED_LEATHER and ns.SKINNED_LEATHER[id]) and db()[id]
  if known(r) then
    seen[id] = true
    local total, missing = 0, 0
    for rid, cnt in pairs(r.r or {}) do
      local c = self:ItemCost(rid, depth + 1, seen)
      if c.unit then total = total + c.unit * cnt else missing = missing + 1 end
    end
    if missing == 0 then res.craft = { unit = total / math.max(1, r.m or 1), recipe = r } else res.craftIncomplete = r end
    seen[id] = nil
  end
  -- Le moins cher (à égalité : marchand, puis hôtel des ventes). Sans liste intermédiaire : appelé pour chaque
  -- composant de chaque recette, et à chaque infobulle
  res.limited = res.vendor and ns.VendorLimited(id) or nil
  if res.vendor and not (res.limited and res.ah) then res.src, res.unit = "vendor", res.vendor end
  if res.ah and (not res.unit or res.ah < res.unit) then res.src, res.unit = "ah", res.ah end
  if res.craft and (not res.unit or res.craft.unit < res.unit) then
    -- (à temps de recharge, arcanite par exemple : une à la fois, jamais le prix d'une quantité)
    -- Sans prix d'achat connu, la fabrication reste le seul coût chiffré
    if res.unit and cooldownGroup(ns.RecipeSpellOfItem(id, r)) then res.craft.cd = true
    else res.src, res.unit = "craft", res.craft.unit end
  end
  return res
end

-- Coût d'une recette, composant par composant
-- { total, missing, lines = { { id, name, n, cost (ItemCost), sub } }, sale (prix de vente retenu), deposit, margin, via }
-- margin : ce qui te reste par objet, une fois retirés la commission, le dépôt et les composants (dépôt demandé le
-- 11/12/2026 : compté comme une dépense, par prudence ; le jeu le rend si l'objet se vend). via = « vendor » : le
-- marchand paie davantage que l'HV. unsure : une seule offre, jamais vue avant.
-- rec : une fiche à la place de celle lue (recette pas encore apprise : { n, p, m, r })
function ns:RecipeCost(key, rec)
  local r = rec or db()[key]
  if not r then return nil end
  local out = { key = key, recipe = r, lines = {}, total = 0, missing = 0 }
  for id, cnt in pairs(r.r or {}) do
    local c = self:ItemCost(id)
    local line = { id = id, name = nameOf(id), n = cnt, cost = c, sub = c.unit and c.unit * cnt or nil }
    if line.sub then out.total = out.total + line.sub else out.missing = out.missing + 1 end
    -- Tout acheté (hôtel des ventes, ou marchand quand il est moins cher), sans rien fabriquer soi-même
    local buy = (c.vendor and c.ah) and math.min(c.vendor, c.ah) or c.vendor or c.ah
    out.buyTotal = (out.buyTotal or 0) + (buy and buy * cnt or 0)
    if not buy then out.buyMissing = (out.buyMissing or 0) + 1 end
    out.lines[#out.lines + 1] = line
  end
  table.sort(out.lines, function(a, b) return (a.sub or math.huge) > (b.sub or math.huge) end)
  local made = math.max(1, r.m or 1)
  out.unit = out.total / made
  out.buyUnit = (out.buyTotal or 0) / made
  if type(key) == "number" then
    local p = self:AHPrice(key)
    local safe = p and self:AHValue(key)
    local net
    if p then
      out.sale, out.unsure, out.deposit = safe or p, not safe, self:AHDepositFor(key)
      net = out.sale * (1 - ns.AHCutRate()) - out.deposit
    end
    local sell = self:VendorSellPrice(key)
    if sell and out.missing == 0 and (net and sell >= net or not net and sell > out.unit) then
      net, out.sale, out.via, out.unsure, out.deposit = sell, sell, "vendor", false, 0
    end
    if net and out.missing == 0 then out.margin = net - out.unit end
  end
  return out
end

-- Fabrications qui rapportent, de la meilleure à la moins bonne (les prix pas sûrs à la fin) : { { kind = "craft", id, g =
-- bénéfice par objet, p = composants, v = prix de vente, dep, via, unsure, recipe } }. Toutes les recettes connues de tes
-- personnages ; refait au plus toutes les 20 s, ou après une nouvelle lecture des prix.
local grade
local PROFIT_MIN = 10000 -- une pièce d'or au moins par objet, au départ (26/12/2026 ; avant : une pièce d'argent, la liste
-- se remplissait de fabrications à quelques pièces d'argent). Réglages › Hôtel des ventes
function ns.ProfitMin() return math.max(1, tonumber(ns:Confort("profitMin")) or PROFIT_MIN) end
local profits = { t = -1e9 }
function ns._ProfitsReset() profits.t = -1e9 end
-- Ce que vaut vraiment une fabrication qui rapporte (26/12/2026, « la logique des objets affichés et des prix ») : un gros
-- bénéfice sur le papier ne dit pas s'il est fiable. Chaque ligne reçoit :
--   pct   le bénéfice rapporté à ce que coûtent les composants (%) ;
--   n     combien il y en avait en vente à la dernière lecture (la concurrence), quand on le sait ;
--   old   un des prix du calcul (l'objet, ou un composant acheté à l'HV) a plus de deux jours ou un âge inconnu ;
--   thin  marge fragile : moins de 10 % de la mise, une petite baisse du prix de vente l'efface ;
--   rank  1 = prix frais et vraie marge (ou revente au marchand), 2 = marge fragile, 3 = prix ancien ou pas sûr.
local PROFIT_OLD, PROFIT_THIN = 2 * 86400, 10
ns.PROFIT_THIN = PROFIT_THIN
grade = function(self, d, c)
  d.pct = c.unit and c.unit > 0 and math.floor(c.margin / c.unit * 100 + 0.5) or nil
  d.n, d.old, d.thin = nil, false, false
  local now = time()
  local function stale(id)
    local ok, _, t = pcall(self.AHPriceInfo, self, id)
    return not (ok and ns.isNum(t) and t > 0 and now - t <= PROFIT_OLD)
  end
  if not d.via then
    if stale(d.id) then d.old = true end
    if ns.AHCountInfo then
      local ok, n, t = pcall(ns.AHCountInfo, ns, d.id)
      if ok and ns.isNum(n) and ns.isNum(t) and now - t <= PROFIT_OLD then d.n = n end
    end
    d.thin = d.pct ~= nil and d.pct < PROFIT_THIN
  end
  for _, l in ipairs(c.lines or {}) do
    if not d.old and l.cost and l.cost.src == "ah" and stale(l.id) then d.old = true end
  end
  d.rank = (d.unsure or d.old) and 3 or d.thin and 2 or 1
end
function ns:CraftProfits()
  local now, read, least = GetTime(), self:AHData().t or 0, ns.ProfitMin()
  if profits.list and profits.read == read and profits.least == least and now - profits.t < 20 and now >= profits.t then return profits.list end
  local list, old = {}, profits.by or {}
  profits = { t = now, read = read, least = least, list = list, by = {} }
  for key, r in pairs(db()) do
    if type(key) == "number" and known(r) then
      local ok, c = pcall(self.RecipeCost, self, key)
      if ok and c and c.margin and c.margin >= least then
        local d = old[key] or { kind = "craft", id = key } -- (même fiche tant qu'elle rapporte : la ligne choisie le reste)
        d.g, d.p, d.v, d.dep, d.via, d.unsure, d.recipe = math.floor(c.margin), c.unit, c.sale, c.deposit, c.via, c.unsure and true or false, r
        grade(self, d, c)
        profits.by[key] = d; list[#list + 1] = d
      end
    end
  end
  table.sort(list, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.g ~= b.g then return a.g > b.g end
    return a.id < b.id
  end)
  return list
end

---------------------------------------------------------------------------
-- Lot du jour (24/12/2026) : quoi fabriquer, et combien, avec l'or que tu as. recipes : les recettes chiffrées de la
-- page Coûts et bénéfices ({ key, r, cost, e, unknown }) ; budget : en cuivre (nil : sans limite).
--  * Seulement les recettes connues (de toi ou d'un de tes personnages, comme la page), au prix complet et sûr, qui rapportent au moins le bénéfice
--    minimum par objet (Réglages).
--  * Combien : pas plus de la moitié de ce qui est déjà en vente (pour ne pas faire tomber le prix), 20 au plus ; une
--    seule fois par recharge (les transmutations la partagent : une en tout), et pas du tout tant qu'elle court ; ce
--    qui se revend au marchand n'a que la limite de 20.
--  * Les matières achetées en quantité coûtent plus cher palier par palier (ns:AHQuantityCost), et deux recettes qui
--    prennent la même matière se la partagent : chaque fabrication ajoutée est celle qui rapporte le plus par pièce
--    dépensée, tant qu'elle rapporte encore le minimum et que le budget suit.
-- Renvoie { rows = { { key, x, n, spend, gain } }, spend, gain, crafts } (du plus gros gain au plus petit), ou nil.
---------------------------------------------------------------------------
local BATCH_MAX, BATCH_RECIPES = 20, 30
-- La recharge de ce groupe court encore pour qui connaît la recette (toi d'abord)
local function cooldownRunning(group, r)
  local cds = ns.db and ns.db.cds
  if type(cds) ~= "table" then return false end
  local who = r and type(r.by) == "table" and (r.by[ns.charKey] and ns.charKey or next(r.by)) or ns.charKey
  local e = type(cds[who]) == "table" and cds[who][group]
  return type(e) == "table" and ns.isNum(e.e) and e.e > time() or false
end
-- Coût des matières palier par palier : cum(ligne, q) = ce que coûtent q exemplaires de cette matière
local function tierCost(self)
  local memo = {}
  return function(l, q)
    if q <= 0 then return 0 end
    local unit = l.cost.unit or 0
    if l.cost.src ~= "ah" then return q * unit end
    local m = memo[l.id]
    if not m then m = {}; memo[l.id] = m end
    if not m[q] then
      local total = self:AHQuantityCost(l.id, q, unit, l.cost.vendor and not l.cost.limited and l.cost.vendor or nil)
      m[q] = math.max(total or 0, q * unit)
    end
    return m[q]
  end
end
-- Ce que coûte et rapporte un ensemble de fabrications { { x = recette chiffrée, n = fois } }, les matières communes
-- comptées ensemble et palier par palier : dépense, bénéfice. Même calcul que le Lot du jour.
function ns:CraftPlanCost(list)
  local cum, need, line, net = tierCost(self), {}, {}, 0
  for _, e in ipairs(list or {}) do
    local c = e.x.cost
    local made = math.max(1, e.x.r and e.x.r.m or 1)
    net = net + ((c.margin or 0) * made + (c.total or 0)) * e.n
    for _, l in ipairs(c.lines or {}) do need[l.id] = (need[l.id] or 0) + l.n * e.n; line[l.id] = l end
  end
  local spend = 0
  for id, q in pairs(need) do spend = spend + cum(line[id], q) end
  return spend, net - spend
end
function ns:CraftBatch(recipes, budget)
  local least, cands = ns.ProfitMin(), {}
  local prices = self:AHData().prices or {}
  for _, x in ipairs(recipes or {}) do
    local c = x.cost
    if not x.unknown and type(c) == "table" and c.missing == 0 and c.margin and c.margin >= least and not c.unsure and c.total and c.total > 0 then
      local made = math.max(1, x.r and x.r.m or 1)
      local cap = BATCH_MAX
      if c.via ~= "vendor" then
        local listed = 0
        for _, lv in ipairs(type(x.key) == "number" and self:AHDepth(x.key) or {}) do listed = listed + lv.n end
        if listed == 0 then local p = prices[x.key]; listed = type(p) == "table" and tonumber(p.n) or 0 end
        cap = math.max(1, math.min(BATCH_MAX, math.floor(listed / 2 / made)))
      end
      local spell = x.e and x.e.spell or (type(x.key) == "number" and ns.RecipeSpellOfItem(x.key, x.r)) or nil
      local group = cooldownGroup(spell)
      if group then cap = cooldownRunning(group, x.r) and 0 or 1 end
      if cap > 0 then
        cands[#cands + 1] = { x = x, made = made, cap = cap, n = 0, spend = 0, gain = 0, net = c.margin * made + c.total, margin = c.margin, group = group }
      end
    end
  end
  if #cands == 0 then return nil end
  table.sort(cands, function(a, b) if a.margin ~= b.margin then return a.margin > b.margin end return tostring(a.x.key) < tostring(b.x.key) end)
  for i = #cands, BATCH_RECIPES + 1, -1 do cands[i] = nil end
  local cum, used, groupUsed = tierCost(self), {}, {}
  local function extra(c)
    local s = 0
    for _, l in ipairs(c.x.cost.lines) do local u = used[l.id] or 0; s = s + cum(l, u + l.n) - cum(l, u) end
    return s
  end
  local spend, gain, crafts = 0, 0, 0
  while true do
    local best, bestCost, bestGain, bestRatio
    for _, c in ipairs(cands) do
      if c.n < c.cap and not (c.group and groupUsed[c.group]) then
        local mc = extra(c)
        local g = c.net - mc
        if g >= least * c.made and (not budget or spend + mc <= budget) then
          local ratio = g / math.max(1, mc)
          if not best or ratio > bestRatio then best, bestCost, bestGain, bestRatio = c, mc, g, ratio end
        end
      end
    end
    if not best then break end
    for _, l in ipairs(best.x.cost.lines) do used[l.id] = (used[l.id] or 0) + l.n end
    if best.group then groupUsed[best.group] = true end
    best.n, best.spend, best.gain = best.n + 1, best.spend + bestCost, best.gain + bestGain
    spend, gain, crafts = spend + bestCost, gain + bestGain, crafts + 1
  end
  if crafts == 0 then return nil end
  local rows = {}
  for _, c in ipairs(cands) do if c.n > 0 then rows[#rows + 1] = { key = c.x.key, x = c.x, n = c.n, spend = c.spend, gain = c.gain } end end
  table.sort(rows, function(a, b) if a.gain ~= b.gain then return a.gain > b.gain end return tostring(a.key) < tostring(b.key) end)
  return { rows = rows, spend = spend, gain = gain, crafts = crafts }
end

-- Sort d'une recette d'après l'objet qu'elle crée (données des recettes de Forever : sort|compétence|objet créé|…)
-- made : la recette telle que le personnage la connaît. Quelques objets se font de deux façons (les essences transmutées) :
-- c'est alors celle qui a les mêmes composants.
local spellOfItem, twins
function ns.RecipeSpellOfItem(item, made)
  if not item then return nil end
  if not spellOfItem then
    spellOfItem, twins = {}, {}
    for _, rows in pairs(ns.RECIPES or {}) do
      for _, raw in ipairs(rows) do
        local sp, it = raw:match("^(%d+)|%d*|(%d+)|")
        sp, it = tonumber(sp), tonumber(it)
        if sp and not spellOfItem[it] then spellOfItem[it] = sp
        elseif sp then twins[it] = twins[it] or { spellOfItem[it] }; table.insert(twins[it], sp) end
      end
    end
  end
  for _, sp in ipairs(made and type(made.r) == "table" and twins[item] or {}) do
    local c, same = ns.RecipeParts(sp), true
    for id, n in pairs(c and c.r or {}) do same = same and made.r[id] == n end
    if c and next(c.r) and same then return sp end
  end
  return spellOfItem[item]
end

-- Coût des composants d'une recette (sort, ou objet créé) au meilleur prix connu de chacun (marchand, hôtel des
-- ventes, fabrication) : { total, missing, lines = { { id, n, unit, src } } } ou nil si ses composants sont inconnus.
-- Les composants d'une recette ne changent pas : gardés pour la session (les prix, eux, sont relus à chaque fois).
local matsCache = {}
function ns:RecipeMatsCost(spell, item)
  spell = spell or ns.RecipeSpellOfItem(item)
  local key = spell and ("s" .. spell) or item
  if not key then return nil end
  local reag = matsCache[key]
  if not reag then
    local ok, r = pcall(self.RecipeReagents, self, spell, item)
    if not (ok and r) then return nil end
    reag = r; matsCache[key] = r
  end
  local out = { total = 0, missing = 0, lines = {} }
  for _, r in ipairs(reag) do
    local c = self:ItemCost(r.id)
    if c.unit then out.total = out.total + c.unit * r.n else out.missing = out.missing + 1 end
    out.lines[#out.lines + 1] = { id = r.id, n = r.n, unit = c.unit, src = c.src }
  end
  return out
end

local SRC = { vendor = "marchand", ah = "hôtel des ventes", craft = "fabrication" }
ns.CRAFT_SRC = SRC

-- Explication d'un composant en une ou deux phrases
function ns:ComponentAdvice(line)
  local c, M = line.cost, ns.MoneyText
  if not c.unit then
    if c.craftIncomplete then
      return "|cffff8000Prix inconnu.|r " .. whoText(c.craftIncomplete.by) .. " sait le fabriquer, mais certains de ses composants n'ont pas encore de prix."
    end
    return "|cffff8000Prix inconnu :|r passe chez un marchand qui le vend, ou lance « Prix des composants » à l'hôtel des ventes."
  end
  local parts = { string.format("%d × %s l'unité (%s) = %s", line.n, M(math.floor(c.unit + 0.5)), SRC[c.src], M(math.floor(line.sub + 0.5))) }
  if c.craft then
    local who = whoText(c.craft.recipe.by)
    local buy = (c.vendor and c.ah) and math.min(c.vendor, c.ah) or c.vendor or c.ah
    if c.src == "craft" and buy then
      parts[#parts + 1] = string.format("|cff40ff40Plus avantageux de le fabriquer|r : %s (%s) le fait pour %s l'unité au lieu de %s " .. ns.FrEn("à l'achat, soit %s d'économie.", "to buy, saving %s."),
        who, c.craft.recipe.p or "métier", M(math.floor(c.craft.unit + 0.5)), M(math.floor(buy + 0.5)), M(math.floor((buy - c.craft.unit) * line.n + 0.5)))
    elseif c.src == "craft" then
      parts[#parts + 1] = string.format("Fabriqué par %s (%s) : seule source chiffrée.", who, c.craft.recipe.p or "métier")
    elseif c.craft.cd then
      parts[#parts + 1] = string.format(ns.FrEn("%s (%s) peut le fabriquer pour %s l'unité, mais une seule fois par temps de recharge.", "%s (%s) can craft it for %s each, but only once per cooldown."),
        who, ns.Tr(c.craft.recipe.p or "métier"), M(math.floor(c.craft.unit + 0.5)))
    else
      parts[#parts + 1] = string.format("%s (%s) pourrait le fabriquer pour %s l'unité : l'acheter reste moins cher.", who, c.craft.recipe.p or "métier", M(math.floor(c.craft.unit + 0.5)))
    end
  end
  if c.src == "ah" and not c.vendor then parts[#parts + 1] = "Aucun marchand connu ne le vend." end
  local have = 0
  for _, x in ipairs(self:ItemCounts(line.id)) do have = have + x.bags + x.bank end
  if have > 0 then parts[#parts + 1] = string.format("Tu en as déjà %d sur tes personnages.", have) end
  return table.concat(parts, " ")
end

-- Infobulle d'un objet fabriqué : coût de revient (le plus bas : sous-composants fabriqués s'ils reviennent moins
-- cher) et bénéfice ou perte à l'HV (prix à l'HV moins la commission, le dépôt et ce coût).
-- Renvoie une liste de { gauche, droite }.
function ns:CraftTooltipLines(id)
  if not (self.db and self.db.crafts and known(self.db.crafts[id])) then return nil end
  local rc = self:RecipeCost(id)
  if not rc then return nil end
  local function m(v) return ns.MoneyShort(math.floor(v + 0.5)) end
  local out = {}
  if rc.missing == 0 then
    out[#out + 1] = { "Coût de fabrication", m(rc.unit) }
  elseif (rc.buyMissing or 0) == 0 then
    out[#out + 1] = { "Coût de fabrication", m(rc.buyUnit) }
  else
    local n = rc.buyMissing or rc.missing
    out[#out + 1] = { "Coût de fabrication", string.format("|cffff8000%d composant%s sans prix|r", n, n > 1 and "s" or "") }
  end
  if rc.margin then
    if rc.margin >= 0 then out[#out + 1] = { rc.via and "Bénéfice au marchand" or "Bénéfice à l'HV", "|cff40ff40+" .. m(rc.margin) .. "|r" }
    else out[#out + 1] = { "Perte à l'HV", "|cffff6060−" .. m(-rc.margin) .. "|r" } end
  end
  return out, rc.margin ~= nil and rc.margin < 0 -- (vrai : le fabriquer fait perdre de l'argent)
end

-- Ancienne forme (une ligne), gardée pour les autres appels
function ns:CraftTooltipLine(id)
  local l = self:CraftTooltipLines(id)
  if not l or not l[1] then return nil end
  local t = {}
  for _, x in ipairs(l) do t[#t + 1] = x[1] .. " : " .. x[2] end
  return table.concat(t, "  ·  ")
end

---------------------------------------------------------------------------
-- Prix des composants à l'hôtel des ventes (une recherche par objet, à ton initiative)
---------------------------------------------------------------------------
local queue, busy = {}, false
local qFrame = CreateFrame("Frame")

local function reagentData()
  local d = ns:AHData()
  d.reagents = d.reagents or {}
  return d.reagents
end

-- Composants de tes recettes sans prix marchand
function ns:ReagentsToPrice()
  local want, out = {}, {}
  for _, r in pairs(db()) do
    if known(r) then for id in pairs(r.r or {}) do if not self:VendorPrice(id) then want[id] = true end end end
  end
  for id in pairs(want) do out[#out + 1] = id end
  table.sort(out)
  return out
end

local function done(n)
  busy = false
  qFrame:UnregisterAllEvents(); qFrame:SetScript("OnEvent", nil); qFrame:SetScript("OnUpdate", nil)
  ns.Notice(string.format("Prix des composants : %d objet%s lus à l'hôtel des ventes.", n, n > 1 and "s" or ""))
  -- Prix lus envoyés à la guilde (GuildAH.lua)
  if n > 0 and ns.ShareAHPrices then pcall(ns.ShareAHPrices, ns) end
  if ns.RefreshHub then ns:RefreshHub() end
end

-- list : ces objets-là à la place (Monter son métier, Caisses et commissions), sauf ceux que vend un marchand ou lus il y a
-- moins d'une heure. depth : il faut aussi les quantités en vente à chaque prix (calculateur de faveur) ; la lecture
-- complète ne note que le prix le plus bas, alors un objet n'est sauté que si ses paliers ont moins d'une heure.
local FRESH = 3600
function ns:ScanReagentPrices(list, depth)
  if busy then return end
  if not self:IsAHOpen() then ns.Notice("Ouvre l'hôtel des ventes, puis relance « Prix des composants ».") return end
  if self:IsScanning() then ns.Notice("Attends la fin de la lecture en cours.") return end
  local AH = C_AuctionHouse
  if not (AH and AH.SendSearchQuery and AH.MakeItemKey) then ns.Notice("Ce client n'expose pas l'hôtel des ventes aux addons.") return end
  wipe(queue)
  if list then
    for _, id in ipairs(list) do
      local p, t = self:AHPriceInfo(id)
      if depth then p, t = self:AHDepth(id) end
      if not self:VendorPrice(id) and not (p and (t or 0) > time() - FRESH) then queue[#queue + 1] = id end
    end
    if #queue == 0 then ns.Notice("Tous ces prix ont moins d'une heure : rien à relire.") return end
  else for _, id in ipairs(self:ReagentsToPrice()) do queue[#queue + 1] = id end end
  if #queue == 0 then ns.Notice("Aucun composant à chiffrer : ouvre d'abord tes métiers une fois.") return end
  busy = true
  local store_ = reagentData()
  local n, cur, waitUntil = 0, nil, 0
  local function nextItem()
    cur = table.remove(queue, 1)
    if not cur or not ns:IsAHOpen() then done(n) return end
    waitUntil = GetTime() + 4
    local okK, key = pcall(AH.MakeItemKey, cur)
    if not okK or not pcall(AH.SendSearchQuery, key, { { sortOrder = 0, reverseSort = false } }, true) then cur = nil end
  end
  local function record(price)
    if cur and price and price > 0 then store_[cur] = { p = price, t = time() }; n = n + 1 end
    cur = nil
  end
  for _, ev in ipairs({ "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "AUCTION_HOUSE_CLOSED" }) do pcall(qFrame.RegisterEvent, qFrame, ev) end
  qFrame:SetScript("OnEvent", function(_, ev, arg)
    if ev == "AUCTION_HOUSE_CLOSED" then done(n) return end
    if not cur then return end
    -- Résultat tardif d'une recherche précédente, ou objet consulté à la main : ignoré
    if ev == "COMMODITY_SEARCH_RESULTS_UPDATED" and ns.isNum(arg) and arg ~= cur then return end
    if ev == "ITEM_SEARCH_RESULTS_UPDATED" and type(arg) == "table" and ns.isNum(arg.itemID) and arg.itemID ~= cur then return end
    -- Le prix le plus bas des autres vendeurs : tes propres offres n'y comptent pas (liste illisible : la première offre)
    local function other(first, ok, l)
      if not (ok and type(l) == "table") then return first() end
      for _, o in ipairs(l) do if o.n - (o.mine or 0) > 0 then return o.p end end
    end
    if ev == "COMMODITY_SEARCH_RESULTS_UPDATED" and AH.GetCommoditySearchResultInfo then
      record(other(function()
        local ok, info = pcall(AH.GetCommoditySearchResultInfo, cur, 1)
        return ok and info and info.unitPrice
      end, pcall(ns.AHOffers, ns, { itemID = cur }, true)))
    elseif ev == "ITEM_SEARCH_RESULTS_UPDATED" and AH.GetItemSearchResultInfo then
      local okK, key = pcall(AH.MakeItemKey, cur)
      record(other(function()
        local ok, info = pcall(AH.GetItemSearchResultInfo, key, 1)
        return ok and info and info.buyoutAmount
      end, pcall(ns.AHOffers, ns, okK and key or nil, false)))
    end
  end)
  -- Une recherche toutes les 0,7 s au plus, et seulement quand le jeu l'accepte (10 s d'attente au plus) ;
  -- 4 s sans réponse : objet suivant, celui-ci est cherché une seconde fois à la fin
  local last, blockedSince, retried = 0, nil, {}
  qFrame:SetScript("OnUpdate", function()
    local now = GetTime()
    if now - last < 0.7 then return end
    if cur and now < waitUntil then return end
    if not ns.AHReady() then
      blockedSince = blockedSince or now
      if now - blockedSince < 10 then return end
    end
    blockedSince = nil
    if cur and not retried[cur] then retried[cur] = true; queue[#queue + 1] = cur end
    last = now
    cur = nil
    nextItem()
  end)
  ns.Notice(ns.N(#queue, "prix à lire, environ ", "prix à lire, environ ") .. math.ceil(#queue * 0.8) .. " s.")
end
function ns:IsReagentScanning() return busy end

---------------------------------------------------------------------------
-- Marchand ou hôtel des ventes ? (achat et revente)
---------------------------------------------------------------------------
-- Prix de rachat d'un objet par un marchand (ce qu'il te paie), lu dans les données de l'objet
local sellAsked = {}
function ns:VendorSellPrice(id)
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, name, _, _, _, _, _, _, _, _, _, sell = pcall(GetInfo, id)
  if ok and name and type(sell) == "number" and sell > 0 then return sell end
  -- Pas encore chargé : demandé une fois, et la page des coûts est refaite à son arrivée (Hub.lua, RefreshHubItems)
  if ok and not name and ns.isNum(id) and not sellAsked[id] and C_Item and C_Item.RequestLoadItemDataByID then
    sellAsked[id] = true; ns._sellWait = true
    pcall(C_Item.RequestLoadItemDataByID, id)
  end
end

-- Phrases de conseil d'une comparaison (vue « Vendre » de la page HV) : liste de textes, vide sans prix à l'HV
local function priceAdvice(c)
  local out, M = {}, ns.MoneyText
  if not c.ah then return out end
  if c.buy then
    if c.save then
      out[#out + 1] = string.format("Moins cher à l'HV que chez le marchand : %s d'économie par unité.", M(math.floor(c.save + 0.5)))
    else
      out[#out + 1] = string.format("Moins cher chez le marchand (%s) qu'à l'HV (%s).", M(c.buy), M(math.floor(c.ah + 0.5)))
    end
    if c.resale then
      out[#out + 1] = string.format("Revente rentable : acheté %s au marchand, revendu %s à l'HV après commission, soit |cff40ff40+%s|r par unité (si ça se vend à ce prix).",
        M(c.buy), M(math.floor(c.net + 0.5)), M(math.floor(c.resale + 0.5)))
    end
  end
  if c.sell then
    if c.better then
      out[#out + 1] = string.format("À vendre : l'HV rapporte %s (après commission) contre %s au marchand, soit |cff40ff40+%s|r par unité.",
        M(math.floor(c.net + 0.5)), M(c.sell), M(math.floor(c.better + 0.5)))
    else
      out[#out + 1] = string.format("À vendre : le marchand paie %s, plus que l'HV après commission (%s). Vends-le au marchand.", M(c.sell), M(math.floor(c.net + 0.5)))
    end
  end
  return out
end
-- « advice » n'est écrit que si on le lit : la comparaison est faite sur des milliers d'objets et à chaque infobulle,
-- les phrases ne servent qu'aux lignes affichées
local COMPARE = { __index = function(c, k)
  if k ~= "advice" then return nil end
  local a = priceAdvice(c)
  c.advice = a
  return a
end }

-- Où vendre une pièce d'équipement pas encore liée (23/12/2026, demande d'un membre : « certains objets se vendent mieux à
-- l'HV, les enchanteurs les achètent pour leurs composants ») : { ah = prix à demander, net, sell = marchand, mats = valeur
-- des composants, guess = prix déduit des composants (aucun prix sûr à l'HV), wanted = un enchanteur y gagne, best = "ah"/"vendor" }
-- nil : pas une pièce qui se désenchante, ou qui ne se vend pas (liée quand ramassée)
local ENCH_SHARE = 0.8 -- (un enchanteur garde sa marge : il paie moins que les composants)
function ns:SellAdvice(id, link)
  local mats, missing
  if ns.DisenchantOf then mats, missing = self:DisenchantOf(link or id) end
  if not mats then return nil end
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local okB, bind = pcall(function() return (select(14, GetInfo(link or id))) end)
  if okB and bind == 1 then return nil end
  local c = { id = id, sell = self:VendorSellPrice(link or id) or self:VendorSellPrice(id), mats = mats, ah = self:AHValue(id, link) }
  if not c.ah and mats > 0 then c.ah = math.floor(mats * ENCH_SHARE + 0.5); c.guess = true end
  c.wanted = c.ah and mats > 0 and c.ah <= mats * 0.9 or nil
  c.net = c.ah and c.ah * (1 - ns.AHCutRate()) or nil
  if c.net and c.net > (c.sell or 0) then c.best = "ah" elseif c.sell and c.ah and not (c.guess and missing) then c.best = "vendor" end -- (un composant sans prix connu : on ne tranche pas)
  return c
end

-- Comparaison pour un objet : { buy (marchand), sell (rachat marchand), ah, net (HV après commission), save, resale,
-- better (écarts, s'ils sont à ton avantage), advice = { … } }
function ns:PriceCompare(id)
  local c = setmetatable({ id = id, buy = self:VendorPrice(id), sell = self:VendorSellPrice(id), ah = self:AHPrice(id) }, COMPARE)
  if not c.ah then return c end
  c.net = c.ah * (1 - ns.AHCutRate())
  if c.buy then
    if c.ah < c.buy then c.save = c.buy - c.ah end
    if c.net > c.buy then c.resale = c.net - c.buy end
  end
  if c.sell and c.net > c.sell then c.better = c.net - c.sell end
  return c
end

-- Liste pour la page HV : objets avec un prix HV et un prix marchand (achat) ou de rachat
function ns:PriceCompareList()
  local data = self:AHData()
  local prices, reagents, guild = ns._AHCol(data.prices), data.reagents or {}, data.guild or {}
  local old = time() - 7 * 86400 -- (prix lus par la guilde : moins de 7 jours)
  local resale, cheaper, bags = {}, {}, {}
  -- Revente et économie demandent un prix marchand : seuls les objets vus chez un marchand sont comparés
  for id in pairs(self.db.syncVendor or {}) do
    local g = guild[id]
    if prices[id] or reagents[id] or (g and (g.t or 0) >= old) then
      local c = self:PriceCompare(id)
      if c.resale and c.resale > 0 then resale[#resale + 1] = c end
      if c.save and c.save > 0 then cheaper[#cheaper + 1] = c end
    end
  end
  -- Tes sacs : où vendre chaque objet (HV ou marchand)
  local inv = self.MyInventory and self:MyInventory()
  local free, tied = {}, {} -- (objets encore à vendre ; objets déjà liés à toi)
  if ns.ConfortEachBagSlot then
    ns.ConfortEachBagSlot(function(i)
      if not i.itemID then return end
      if i.isBound then tied[i.itemID] = true else free[i.itemID] = i.hyperlink or i.itemID end
    end)
  end
  -- (ni la munition équipée, ni le tamis à sel d'un travailleur du cuir : ils servent, 01/01/2027)
  local okA, ammo = pcall(GetInventoryItemID, "player", 0)
  local ranks = self.MyProfessionRanks and self:MyProfessionRanks() or {}
  for id, n in pairs(inv and inv.bags or {}) do
    local c = (id == (okA and ns.isNum(ammo) and ammo) or id == 15846 and ranks[165]) and {} or self:PriceCompare(id)
    local a = free[id] and self:SellAdvice(id, free[id])
    if a and a.ah then
      c.ah, c.net, c.guess, c.wanted, c.save, c.resale = a.ah, a.net, a.guess, a.wanted, nil, nil
      c.better = a.best == "ah" and a.net - (a.sell or 0) or nil
    elseif tied[id] and not free[id] then c.ah = nil end
    if c.ah and c.sell then c.count = n; bags[#bags + 1] = c end
  end
  table.sort(resale, function(a, b) return a.resale > b.resale end)
  table.sort(cheaper, function(a, b) return a.save > b.save end)
  table.sort(bags, function(a, b) return ((a.better or 0) * a.count) > ((b.better or 0) * b.count) end)
  return resale, cheaper, bags
end
