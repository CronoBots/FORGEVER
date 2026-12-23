-- FORGEVER — Mon personnage : page « Caisses et commissions » (calcul : Caisses.lua)
-- Deux vues : les caisses détournées, la moins chère par faveur d'abord, et les commissions d'artisan pas encore faites.
local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GREEN_T, GOLD_T, GREY_T = { 0.35, 1, 0.45 }, { 1, 0.82, 0.3 }, { 0.6, 0.6, 0.62 }
local ICON = "Interface\\Icons\\"
local M = function(v) return ns.MoneyText(math.floor((v or 0) + 0.5)) end
local SRC = { vendor = "chez un marchand", ah = "à l'hôtel des ventes", craft = "à fabriquer" }
local STANDING = { "Détesté", "Hostile", "Inamical", "Neutre", "Amical", "Honoré", "Révéré", "Exalté" }
local function again() ns:ShowHub("crates") end

-- Clic : la recette si tu sais le fabriquer pour moins cher, sinon l'objet à l'hôtel des ventes
local function buy(x)
  local spell = x.src == "craft" and ns.RecipeSpellOfItem(x.item)
  if spell then return function() ns:_ShowRecipe(spell) end, "Clic : voir la recette" end
  return function() ns:SearchAH(x.item) end, "Clic : le chercher à l'hôtel des ventes"
end
local function ownText(x)
  if x.own >= x.n then return "|cff59ff73" .. ns.Tr(x.n == 1 and "tu l'as déjà" or "tu les as déjà") .. "|r" end
  if x.own > 0 then return ns.FrEn("tu en as " .. x.own, "you have " .. x.own) end
end
local function perFavor(v) return ns.FrEn(M(v) .. " la faveur", M(v) .. " per Favor") end
local function crateRow(c, level)
  local crate, x = c.crate, c.best or c.lots[1]
  local far = level < crate.level
  local tips = { c.lots[2] and "Un seul de ces lots la remplit :" or "Ce qui la remplit :" }
  for _, l in ipairs(c.lots) do
    tips[#tips + 1] = ns.LotText(l) .. " · " .. (l.cost and M(l.cost) or ns.Tr("prix inconnu")) .. (l.cost and l.src and " " .. ns.Tr(SRC[l.src]) or "") .. (ownText(l) and " · " .. ownText(l) or "")
  end
  tips[#tips + 1] = ns.FrEn("Rapporte " .. crate.favor .. " faveurs marchandes et " .. M(crate.money), "Gives " .. crate.favor .. " Merchant's Favor and " .. M(crate.money))
  local go, tip = buy(x)
  local show = c.ready and c.have > 0 and c.ready or x
  return { key = "crate:" .. crate.id, title = (c.have > 1 and c.have .. " × " or "") .. ns.CrateName(crate), quality = crate.craft and 2 or 1, icon = itemIcon(x.item), noWish = true,
    titleColor = far and GREY_T or nil, sub = ns.LotText(show) .. (ownText(show) and " · " .. ownText(show) or ""),
    right = far and ns.FrEn("niveau " .. crate.level, "level " .. crate.level) or show.own >= show.n and c.have > 0 and "Prête à remplir" or x.cost and M(x.cost) or "", rightColor = far and GREY_T or show.own >= show.n and c.have > 0 and GREEN_T or nil,
    right2 = not far and c.per and perFavor(c.per) or "+" .. crate.favor, tipLines = tips, tip = tip, onClick = go }
end
local function crateRows(all, level)
  local list, mine, near, blind, far = {}, {}, {}, {}, {}
  for _, c in ipairs(all) do
    local t = c.have > 0 and mine or level < c.crate.level and far or c.per and near or blind
    t[#t + 1] = c
  end
  local function put(header, t)
    if #t == 0 then return end
    list[#list + 1] = { header = header, count = #t }
    for _, c in ipairs(t) do list[#list + 1] = crateRow(c, level) end
  end
  put("Dans tes sacs", mine); put("Les moins chères à remplir", near); put("Prix à lire", blind); put("Plus tard", far)
  return list, near[1] or mine[1]
end

local function writRow(w)
  local wr, x = w.writ, w.lot
  local tips = { ns.LotText(x) .. (x.cost and " · " .. M(x.cost) .. " " .. ns.Tr(SRC[x.src]) or " · " .. ns.Tr("prix inconnu")) .. (ownText(x) and " · " .. ownText(x) or "") }
  if w.have > 0 then tips[2] = "La commission est dans tes sacs."
  else tips[2] = w.paper and ns.FrEn("La commission : " .. M(w.paper) .. " à l'hôtel des ventes", "The writ: " .. M(w.paper) .. " at the auction house") or "La commission n'a pas de prix connu : elle n'est pas comptée." end
  tips[3] = ns.FrEn("Rapporte " .. wr.rep .. " de réputation et une bourse, jusqu'à " .. M(wr.purse), "Gives " .. wr.rep .. " reputation and a pouch, up to " .. M(wr.purse))
  if x.craft then tips[4] = "Un de tes personnages sait le fabriquer." end
  local go, tip = buy(x)
  local ready = w.have > 0 and x.own >= x.n
  return { key = "writ:" .. wr.id, title = (x.n > 1 and x.n .. " × " or "") .. (ns:ItemLinkOrName(x.item):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|H.-|h", ""):gsub("|[hr]", ""):gsub("[%[%]]", "")), id = x.item,
    sub = ns.CrateRank(wr.rank) .. " · +" .. wr.rep .. ns.Tr(" de réputation") .. (ownText(x) and " · " .. ownText(x) or "") .. (x.craft and " · " .. ns.Tr("tu sais le fabriquer") or ""), noWish = true,
    right = ready and "À livrer" or w.cost and M(w.cost) or "", rightColor = ready and GREEN_T or nil, right2 = w.have > 0 and "dans tes sacs" or w.paper and "commission comprise" or "", tipLines = tips, tip = tip, onClick = go }
end
local function writRows(all)
  local list, mine, near, blind, done, left = {}, {}, {}, {}, 0, 0
  for _, w in ipairs(all) do
    if not w.done then left = left + w.writ.rep end
    if w.done then done = done + 1
    elseif hub.writMine ~= true or w.lot.craft or w.have > 0 then local t = w.have > 0 and mine or w.per and near or blind; t[#t + 1] = w end
  end
  local function put(header, t)
    if #t == 0 then return end
    list[#list + 1] = { header = header, count = #t }
    for _, w in ipairs(t) do list[#list + 1] = writRow(w) end
  end
  put("Dans tes sacs", mine); put("Les moins chères pour ta réputation", near); put("Prix à lire", blind)
  return list, done, #mine, left
end

-- Calculateur : quelles caisses acheter et remplir pour l'objectif choisi, au moins cher (Caisses.lua)
local GOALS = { 100, 250, 500, 1000, 2000, 4000, 6000 }
local function plainName(id) return (ns:ItemLinkOrName(id):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|H.-|h", ""):gsub("|[hr]", ""):gsub("[%[%]]", "")) end
-- Âge d'un prix de l'hôtel des ventes, en clair (« hier », « il y a 3 j ») ; rien s'il est d'aujourd'hui
local function ageOf(id)
  local p, t = ns:AHPriceInfo(id)
  return p and ns.AHAge(t) or nil, p and t or nil
end
local function planRows(plan, compare)
  local list = {}
  if #plan.rows > 0 then
    list[#list + 1] = { header = "Caisses à rendre", count = plan.crates }
    for _, r in ipairs(plan.rows) do
      local go, tip = buy({ item = r.lot.item, src = ns:ItemCost(r.lot.item).src })
      list[#list + 1] = { key = "plan:" .. r.crate.id .. ":" .. r.lot.item, title = r.n .. " × " .. ns.CrateName(r.crate), quality = r.crate.craft and 2 or 1,
        icon = itemIcon(r.lot.item), noWish = true, sub = ns.FrEn("chacune avec ", "each with ") .. ns.LotText(r.lot)
          .. ((r.own or 0) > 0 and " · " .. ns.FrEn(r.own .. " de tes sacs", r.own .. " from your bags") or ""),
        right = M(r.cost), right2 = "+" .. r.n * r.crate.favor, tip = tip, onClick = go }
    end
  end
  local items = {}
  for id, n in pairs(plan.buy) do items[#items + 1] = { id = id, n = n } end
  table.sort(items, function(a, b) return a.id < b.id end)
  if #items > 0 then
    list[#list + 1] = { header = "À acheter", count = #items }
    for _, x in ipairs(items) do
      local c = ns:ItemCost(x.id)
      local go, tip = buy({ item = x.id, src = c.src })
      local spend, top = plan.spend[x.id], plan.max[x.id]
      local first = c.unit
      -- « jusqu'à 2 pa l'unité » : acheter autant fait monter le prix (paliers de l'hôtel des ventes)
      local climb = top and first and top > first and ns.FrEn("jusqu'à " .. M(top) .. " l'unité", "up to " .. M(top) .. " each") or nil
      local age = c.src == "ah" and ageOf(x.id)
      list[#list + 1] = { key = "buy:" .. x.id, id = x.id, title = x.n .. " × " .. plainName(x.id),
        icon = itemIcon(x.id), noWish = true,
        sub = (c.src and ns.Tr(SRC[c.src]) or "") .. (climb and " · " .. climb or "") .. ((plan.own[x.id] or 0) > 0 and " · " .. ns.FrEn("+" .. plan.own[x.id] .. " de tes sacs", "+" .. plan.own[x.id] .. " from your bags") or "")
          .. (age and " · " .. ns.FrEn("prix lu " .. age, "price read " .. age) or "") .. (plan.thin[x.id] and " · " .. ns.Tr("l'hôtel des ventes n'en a pas plus") or ""),
        right = spend and M(spend) or c.unit and M(c.unit * x.n) or "", tip = tip, onClick = go }
    end
  end
  -- Ce qui vient de tes sacs, sans rien acheter
  local mine = {}
  for id, n in pairs(plan.own) do if not plan.buy[id] then mine[#mine + 1] = { id = id, n = n } end end
  table.sort(mine, function(a, b) return a.id < b.id end)
  if #mine > 0 then
    list[#list + 1] = { header = "Déjà dans tes sacs", count = #mine }
    for _, x in ipairs(mine) do
      list[#list + 1] = { key = "own:" .. x.id, id = x.id, title = x.n .. " × " .. plainName(x.id), icon = itemIcon(x.id), noWish = true,
        sub = "Rien à acheter", right = "", rightColor = GREEN_T }
    end
  end
  -- Toutes les caisses comparées, chacune seule pour le même objectif
  if compare and #compare > 0 then
    list[#list + 1] = { header = "Toutes les caisses comparées", count = #compare }
    for _, c in ipairs(compare) do
      local x = ns:CrateCost(c.id)
      local lot = x and (x.best or x.lots[1])
      list[#list + 1] = { key = "cmp:" .. c.id, title = ns.CrateName(c.crate), quality = c.crate.craft and 2 or 1, icon = lot and itemIcon(lot.item), noWish = true,
        sub = ns.FrEn("+" .. c.crate.favor .. " chacune", "+" .. c.crate.favor .. " each") .. (c.each and " · " .. ns.FrEn(M(c.each) .. " la première, remplie", M(c.each) .. " for the first, filled") or "")
          .. (c.n > 0 and " · " .. ns.FrEn(c.n .. " caisses pour " .. c.favor .. " faveurs", c.n .. " crates for " .. c.favor .. " Favor") or "")
          .. (c.short and " · |cffff7a4d" .. ns.Tr("pas assez en vente") .. "|r" or ""),
        titleColor = not c.per and GREY_T or nil,
        right = c.per and M(c.cost) or ns.Tr("pas d'offre"), rightColor = not c.per and GREY_T or nil, right2 = c.per and perFavor(c.per) or "" }
    end
  end
  return list
end
-- Comment ça marche : les étapes, et ce que rapporte chaque rang de caisse (FAVOR et LEVEL de Caisses.lua ; étapes
-- d'après le guide de faveur de OneForAll, GPL-3.0-or-later, et Wowhead Forever)
local STEPS = {
  "Ramasse une caisse détournée en faisant tes quêtes, dès le niveau 10 environ.",
  "Clic droit dessus : elle dit ce qu'elle transporte et les lots qui la remplissent.",
  "Remplis-la avec UN seul lot de sa liste : pas besoin des autres.",
  "Rends la caisse scellée au marchand du commerce de ta faction.",
  "Dépense tes faveurs chez les intendants des métiers : de nouvelles recettes.",
}
local function guideRows()
  local list = { { header = "Les étapes", count = #STEPS } }
  for i, t in ipairs(STEPS) do list[#list + 1] = { key = "step:" .. i, title = i .. ". " .. ns.Tr(t), noWish = true, icon = ICON .. "INV_Crate_03" } end
  local map, x, y, who = ns.CrateDesk()
  list[#list + 1] = { key = "step:desk", title = ns.FrEn("Où les rendre : " .. who, "Where to turn in: " .. who), noWish = true, icon = ICON .. "INV_Misc_Map_01",
    sub = "Clic : un repère sur la carte", onClick = function() ns.GoTo(map, x, y, who, true) end }
  list[#list + 1] = { header = "Ce que rapporte chaque caisse", count = 9 }
  list[#list + 1] = { key = "tier:label", title = "Première caisse rendue", noWish = true, icon = ICON .. "INV_Misc_Note_01",
    sub = ns.FrEn("Une seule fois : la quête de l'étiquette d'expédition", "Once only: the shipping label quest"), right = "+" .. ns.FAVOR_LABEL, right2 = ns.FrEn("niveau 10+", "level 10+") }
  local seen = {}
  for _, c in ipairs(ns:CrateList()) do
    local k = c.crate.rank .. ":" .. (c.crate.craft and 2 or 1)
    if not seen[k] then seen[k] = c.crate end
  end
  for rank = 1, 4 do
    for craft = 1, 2 do
      local c = seen[rank .. ":" .. craft]
      if c then
        list[#list + 1] = { key = "tier:" .. rank .. ":" .. craft, title = ns.CrateRank(rank) .. (craft == 2 and ns.Tr(" (verte)") or ns.Tr(" (blanche)")), quality = craft == 2 and 2 or 1,
          noWish = true, icon = ICON .. "INV_Crate_03", sub = craft == 2 and "Matières travaillées" or "Matières brutes",
          right = "+" .. c.favor, right2 = ns.FrEn("niveau " .. c.level .. "+", "level " .. c.level .. "+") }
      end
    end
  end
  return list
end
PAGE_FUNCS.crates = function()
  clearToolbar()
  hub.pageTitle:SetText("Caisses et commissions")
  local view = (hub.crateView == "writs" or hub.crateView == "plan" or hub.crateView == "guide") and hub.crateView or "crates"
  ns._ToolChoice(1, "Voir", { { "crates", "Les caisses détournées", "les caisses" }, { "plan", "Le calculateur de faveurs", "le calculateur" },
    { "writs", "Les commissions d'artisan", "les commissions" }, { "guide", "Comment ça marche", "le guide" } }, view, function(v) hub.crateView = v; resetScroll(); again() end)
  local n = 2
  local me = ns.ConfortChar()
  if view == "plan" then
    local goals, cur, listed = {}, me.favorGoal or 500, false
    for i, g in ipairs(GOALS) do goals[i] = { g, ns.FrEn(g .. " faveurs", g .. " Favor"), tostring(g) }; listed = listed or g == cur end
    -- Objectif libre : un nombre de 1 à 6000
    if not listed then goals[#goals + 1] = { cur, ns.FrEn(cur .. " faveurs", cur .. " Favor"), tostring(cur) } end
    goals[#goals + 1] = { "ask", "Autre nombre…" }
    ns._ToolChoice(n, "Objectif", goals, cur, function(v)
      if v ~= "ask" then me.favorGoal = v; again() return end
      ns.Ask({ text = ns.FrEn("Combien de faveurs veux-tu gagner ? (1 à " .. ns.FAVOR_MAX .. ")", "How much Favor do you want to earn? (1 to " .. ns.FAVOR_MAX .. ")"),
        edit = tostring(cur), max = 5, onAccept = function(t)
          local g = tonumber(tostring(t or ""):match("%d+"))
          if g and g > 0 then me.favorGoal = math.min(ns.FAVOR_MAX, g) end
          again()
        end })
    end); n = n + 1
    ns._ToolCheck(n, "Bonus +15 %", me.favorBonus == true, function() me.favorBonus = me.favorBonus ~= true; again() end).tip =
      "Coche-le si ton héritage « Performance Bonus » est au rang 3 : chaque caisse rapporte 15 % de faveurs en plus."; n = n + 1
    ns._ToolCheck(n, "Sans mes caisses", me.favorNoOwn == true, function() me.favorNoOwn = me.favorNoOwn ~= true; again() end).tip =
      "Coche-le pour tout compter comme à acheter : les caisses et les matières de tes sacs et de ta banque restent de côté."; n = n + 1
  elseif view == "guide" then
    toolButton(n, "Où les rendre", 130, function() local map, x, y, who = ns.CrateDesk(); ns.GoTo(map, x, y, who, true) end).tip = "Pose un repère chez le marchand de ta faction et ouvre la carte"; n = n + 1
  elseif view == "crates" then
    toolButton(n, "Où les rendre", 130, function() local map, x, y, who = ns.CrateDesk(); ns.GoTo(map, x, y, who, true) end).tip = "Pose un repère chez le marchand de ta faction et ouvre la carte"; n = n + 1
  else
    ns._ToolCheck(n, "Que je sais fabriquer", hub.writMine == true, function() hub.writMine = hub.writMine ~= true; resetScroll(); again() end).tip = "Seulement les objets qu'un de tes personnages sait faire"; n = n + 1
  end
  if ns:IsAHOpen() and view ~= "guide" then
    local scanning = ns:IsReagentScanning()
    local b = toolButton(n, scanning and "Lecture…" or "Lire les prix (HV)", 150, function() ns:ScanReagentPrices(ns:CrateItems(view), true) end)
    b.tip = "Lit à l'hôtel des ventes le prix de ce qu'il faut fournir."
    b:SetUsable(not scanning)
  end
  local have, icon = ns:FavorCount()
  local st = ns:FactionStanding(ns.TradeFaction())
  local repText = (ns.FactionName(ns.TradeFaction()) or ns.Tr("Ta faction du commerce")) .. " : " .. ns.Tr(st and STANDING[st] or "—")
  local level = UnitLevel and UnitLevel("player") or 60
  -- La fiche, la même sur les quatre vues : à droite, ce que tu peux faire tout de suite
  local crates = ns:CrateList()
  local crList, best = crateRows(crates, level)
  local bags = 0
  for _, c in ipairs(crates) do bags = bags + c.have end
  local wList, wDone, wBags, wLeft = writRows(ns:WritList())
  local function hero(x)
    local rows = {}
    local map, dx, dy, who = ns.CrateDesk()
    local function open(v) return function() hub.crateView = v; resetScroll(); again() end end
    if bags > 0 then rows[#rows + 1] = { icon = ICON .. "INV_Crate_03", title = ns.FrEn("Remplir et rendre tes caisses", "Fill and turn in your crates"), sub = ns.FrEn("Chez " .. who, "At " .. who), right = tostring(bags), tip = "Clic : un repère sur la carte", go = function() ns.GoTo(map, dx, dy, who, true) end } end
    if wBags > 0 and view ~= "writs" then rows[#rows + 1] = { icon = ICON .. "INV_Misc_Note_02", title = ns.FrEn("Livrer tes commissions", "Deliver your writs"), sub = ns.FrEn("Elles sont déjà dans tes sacs", "They are already in your bags"), right = tostring(wBags), tip = "Clic : les voir", go = open("writs") } end
    if best and best.per and view ~= "crates" then rows[#rows + 1] = { icon = ICON .. "INV_Misc_Coin_01", title = ns.CrateName(best.crate), sub = ns.FrEn("La faveur la moins chère", "The cheapest Favor"), right = ns.MoneyShort(best.per + 0.5), tip = "Clic : toutes les caisses", go = open("crates") } end
    if view ~= "plan" then rows[#rows + 1] = { icon = icon or ICON .. "INV_Misc_Coin_02", title = ns.FrEn("Calculer combien il t'en faut", "Work out how many you need"), sub = ns.FrEn("Ton objectif de faveurs, au moins cher", "Your Favor goal, as cheap as possible"), tip = "Clic : le calculateur", go = open("plan") } end
    if #rows < 3 and bags == 0 then rows[#rows + 1] = { icon = ICON .. "INV_Misc_Map_01", title = who, sub = ns.FrEn("Où rendre les caisses", "Where to turn in crates"), tip = "Clic : un repère sur la carte", go = function() ns.GoTo(map, dx, dy, who, true) end } end
    x.rows, x.line = rows, x.line or repText
    ns._Hero(x)
  end
  if view == "plan" then
    local noOwn = me.favorNoOwn == true
    local plan = ns:FavorPlan(me.favorGoal or 500, me.favorBonus == true, level, { noOwn = noOwn })
    -- Âge des prix : le plus vieux de ceux qui comptent dans le plan
    local oldest
    for id in pairs(plan.buy) do
      local _, t = ageOf(id)
      if t and ns:ItemCost(id).src == "ah" and (not oldest or t < oldest) then oldest = t end
    end
    local age = oldest and ns.AHAge(oldest)
    hub.pageSub:SetText((noOwn and ns.Tr("Les caisses à acheter et à remplir pour ton objectif, au moins cher, sans rien prendre dans tes sacs.")
      or ns.Tr("Les caisses à acheter et à remplir pour ton objectif, au moins cher. Ce que tu as déjà compte en premier."))
      .. (age and " " .. ns.FrEn("Prix lus " .. age .. " : relis-les à l'hôtel des ventes.", "Prices read " .. age .. ": read them again at the auction house.") or ""))
    hero({ icon = icon or ICON .. "INV_Misc_Coin_02", over = ns.FrEn("Ton objectif : " .. plan.want .. " faveurs", "Your goal: " .. plan.want .. " Favor"), title = ns.N(plan.favor, ns.FrEn("faveur prévue", "Favor planned"), ns.FrEn("faveurs prévues", "Favor planned")),
      line = plan.short and ns.FrEn("pas plus aux prix connus", "no more at known prices") or nil, pct = plan.want > 0 and math.min(100, plan.favor / plan.want * 100) or nil,
      stats = { { plan.cost > 0 and ns.MoneyShort(plan.cost + 0.5) or "0", "Ce que ça coûte" }, { plan.per and ns.MoneyShort(plan.per + 0.5) or "—", "La faveur, en moyenne" }, { plan.crates, plan.label and "Caisses (étiquette +50 comprise)" or "Caisses à rendre" } } })
    showRows(planRows(plan, ns:FavorCompare(plan.want, me.favorBonus == true, level, noOwn)), ns:IsAHOpen() and "Aucun prix connu pour les caisses : lis les prix avec le bouton ci-dessus." or "Aucun prix connu pour les caisses : passe à l'hôtel des ventes et lis les prix depuis cette page.")
  elseif view == "guide" then
    hub.pageSub:SetText("Les caisses détournées rapportent des faveurs marchandes, qui achètent des recettes de métier.")
    hero({ icon = ICON .. "INV_Crate_03", over = ns.FrEn("Tes faveurs marchandes", "Your Merchant's Favor"), title = ns.N(have, ns.FrEn("faveur", "Favor"), ns.FrEn("faveurs", "Favor")),
      stats = { { "+" .. ns.FAVOR_LABEL, "Ta première caisse rendue" }, { "1", "Lot suffit pour sceller une caisse" }, { bags, "Caisses dans tes sacs" } } })
    showRows(guideRows())
  elseif view == "crates" then
    hub.pageSub:SetText("Une caisse se remplit avec un seul lot, au choix. Voici le moins cher de chacune, aux prix de ton royaume.")
    hero({ icon = icon or ICON .. "INV_Misc_Coin_02", over = ns.FrEn("Tes faveurs marchandes", "Your Merchant's Favor"), title = ns.N(have, ns.FrEn("faveur", "Favor"), ns.FrEn("faveurs", "Favor")),
      stats = { { best and best.per and ns.MoneyShort(best.per + 0.5) or "—", "La faveur au meilleur prix" }, { bags, "Caisses dans tes sacs" }, { #crates, ns.FrEn("sortes de caisses", "kinds of crates") } } })
    showRows(crList)
  else
    hub.pageSub:SetText("Chacune ne compte qu'une fois par personnage. Celles que tu as déjà faites ne sont plus dans la liste.")
    local list = wList
    hero({ icon = ICON .. "INV_Misc_Note_02", over = ns.FrEn("Une fois par personnage", "Once per character"), title = ns.N(wDone, ns.FrEn("commission faite", "writ done"), ns.FrEn("commissions faites", "writs done")) .. ns.FrEn(" sur ", " out of ") .. "150", pct = wDone / 150 * 100,
      stats = { { wLeft > 0 and "+" .. ns.BigNum(wLeft) or "0", "Réputation encore à gagner" }, { wBags, "Dans tes sacs" }, { math.max(0, 150 - wDone), ns.FrEn("encore à faire", "left to do") } } })
    showRows(list, hub.writMine == true and "Aucune des commissions qui te restent n'est à la portée de tes personnages." or "Tu as fait toutes les commissions, bravo !")
  end
end
end)
