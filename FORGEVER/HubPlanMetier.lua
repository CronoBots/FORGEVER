-- FORGEVER — Mon personnage : page « Monter son métier » (calcul : PlanMetier.lua ; à l'écran : PlanGuide.lua)
-- Trois vues : les étapes jusqu'à 300, les composants à réunir, et tous les métiers comparés (même ceux que tu n'as pas).
local _, ns = ...
-- Partie « Mon personnage » : exécutée au démarrage seulement si le choix d'utilisation la comprend (Modules.lua)
ns.DeferModule("perso", function()
if not ns.HubEnv then return end
if setfenv then setfenv(1, ns.HubEnv) end
local GOLD_T, GREY_T, GREEN_T = { 1, 0.82, 0.3 }, { 0.6, 0.6, 0.62 }, { 0.35, 1, 0.45 }
local RANK = { Apprentice = { "Apprenti", "Apprentice" }, Journeyman = { "Compagnon", "Journeyman" }, Expert = { "Expert", "Expert" }, Artisan = { "Artisan", "Artisan" } }
local HOW = { t = "chez le maître", v = "chez un marchand", ah = "à l'hôtel des ventes", bag = "déjà dans tes sacs" }
local STATION = { anvil = { "près d'une enclume", "next to an anvil" }, forge = { "près d'une forge", "next to a forge" }, fire = { "près d'un feu", "next to a fire" },
  rare = { "à un atelier particulier", "at a special workstation" } }
local M = function(v) return ns.MoneyText(math.floor((v or 0) + 0.5)) end
local TIER = { orange = { 1, 0.5, 0.25 }, yellow = { 1, 1, 0 }, green = { 0.25, 0.75, 0.25 } }
local ICON = "Interface\\Icons\\"
local function again() ns:ShowHub("profs") end
local function rankName(r) local n = RANK[r] or { r, r }; return ns.FrEn(n[1], n[2]) end
local function mapName(map)
  local ok, i = pcall((C_Map and C_Map.GetMapInfo) or function() end, map)
  return ok and type(i) == "table" and ns.isStr(i.name) and i.name or "?"
end
local function zoneText(map, n)
  local lo, hi
  if ns.ZoneLevels then lo, hi = ns.ZoneLevels(map) end
  return mapName(map) .. (n and " (" .. ns.N(n, "endroit", "endroits") .. ")" or lo and " (" .. lo .. "-" .. hi .. ")" or "")
end

---------------------------------------------------------------------------
-- Les étapes
---------------------------------------------------------------------------
local function rankRow(line, st, rank, max)
  local done = max >= st.cap
  local t = not done and ns:RankTeacher(line, st.cap)
  local first = st.rank == "Apprentice"
  -- Rang appris par un livre : son nom (dans tes sacs : il n'y a plus qu'à le lire)
  local book = st.book and (ns:OwnedCount(st.book) > 0 and ns.FrEn("Le livre « " .. ns.CraftItemName(st.book) .. " » est dans tes sacs", "The book \"" .. ns.CraftItemName(st.book) .. "\" is in your bags")
    or ns.FrEn("Le livre « " .. ns.CraftItemName(st.book) .. " », chez un marchand", "The book \"" .. ns.CraftItemName(st.book) .. "\", from a vendor"))
  local sub = done and "Déjà appris" or (st.quest and "Par une quête" or book or "Chez le maître") .. (t and " : " .. t.name .. " (" .. mapName(t.map) .. ")" or "")
    .. (first and "." or ns.FrEn(", dès " .. st.from .. " de compétence.", ", from skill " .. st.from .. "."))
  return { key = "planr:" .. st.rank, id = st.book, title = first and "Apprendre le métier" or ns.FrEn("Apprendre le rang " .. rankName(st.rank), "Learn the " .. rankName(st.rank) .. " rank"), titleColor = done and GREY_T or GOLD_T, quality = 1,
    icon = ICON .. "INV_Misc_Book_11", sub = sub, right = done and "" or st.cost > 0 and M(st.cost) or "", noWish = true,
    tip = t and "Clic : me guider jusque-là" or nil, onClick = t and function() ns.GoTo(t.map, t.x, t.y, t.name, true) end or nil }
end
local function craftRow(st, rank, frozen)
  local e = st.e
  local done = not st.tool and rank >= st.to
  local tips = { "Composants :" }
  for _, m in ipairs(st.mats) do
    tips[#tips + 1] = string.format("%d × %s", m.n, ns.CraftItemName(m.id))
      .. (m.own >= m.n and " · déjà fabriqué plus haut" or m.src == "gather" and " · à récolter" or " · " .. M(m.unit) .. " l'unité")
  end
  if not st.tool then
    -- Nombre prévu : la moyenne, plus une marge pour en avoir assez 9 fois sur 10 (Réglages › Monter son métier)
    if st.avg and st.n > st.avg then tips[#tips + 1] = ns.FrEn("En moyenne " .. st.avg .. " ; " .. st.n .. " prévues pour en avoir assez 9 fois sur 10.", "On average " .. st.avg .. "; " .. st.n .. " planned to have enough 9 times out of 10.")
    else tips[#tips + 1] = "Nombre moyen : une recette jaune ou verte ne donne pas un point à chaque fois." end
  end
  -- Ce que rapporte la revente à l'hôtel des ventes de ce que l'étape fabrique (commission et dépôt déduits)
  local sale = not st.tool and e.item and ns:AHPrice(e.item) or nil
  if sale and sale > 0 then
    local net = math.floor((sale * (1 - ns.AHCutRate()) - (ns:AHDepositFor(e.item) or 0)) * math.max(1, e.made or 1) * st.n + 0.5)
    if net > 0 then tips[#tips + 1] = ns.FrEn("Revente à l'hôtel des ventes : " .. M(net) .. " (commission et dépôt déduits)", "Auction house resale: " .. M(net) .. " (cut and deposit deducted)") end
  end
  local where = STATION[st.at or ""]
  if st.camp then
    local nm = ns.CraftItemName(st.camp[2])
    where = { "près de ton feu de camp (" .. nm .. ")", "by your campfire (" .. nm .. ")" }
    tips[#tips + 1] = ns.FrEn("Pose ton " .. nm .. " près de ton feu de camp pour cette recette.", "Put down your " .. nm .. " by your campfire for this recipe.")
  end
  local per = st.cost / math.max(1, st.to - st.from)
  -- Chance qu'une fabrication fasse monter ta compétence : au début de l'étape, ou maintenant si tu y es
  local at = math.max(st.from, math.min(rank, st.to - 1))
  local ch = not st.tool and not done and ns.SkillUpChance(e, at) or 1
  local chance = ch > 0 and ch < 0.995 and " · " .. ns.FrEn(math.floor(ch * 100 + 0.5) .. " % de chance", math.floor(ch * 100 + 0.5) .. "% chance") or ""
  return { key = (st.tool and "plant:" or "plan:") .. e.spell .. ":" .. st.from, id = e.item, title = st.n .. " × " .. ns:RecipeTitle(e), titleColor = done and GREY_T or TIER[ns.RecipeTier(e, st.from) or ""], quality = 1, icon = ns:RecipeIcon(e), noWish = true,
    sub = (st.tool and "L'outil de la suite" or ns.FrEn("De " .. st.from .. " à " .. st.to, "From " .. st.from .. " to " .. st.to)) .. (where and " · " .. ns.FrEn(where[1], where[2]) or "")
      .. chance .. (st.new and " · |cffffd100à apprendre " .. (HOW[st.how] or "") .. (st.learn > 0 and " (" .. M(st.learn) .. ")" or "") .. "|r" or ""),
    right = done and "fait" or st.cost >= 1 and M(st.cost) or "", rightColor = done and GREY_T or nil, right2 = not done and not st.tool and st.cost >= 1 and ns.FrEn(M(per) .. " le point", M(per) .. " per point") or nil,
    tipLines = tips, tip = frozen and "Clic : voir la recette" or "Clic : voir la recette · clic droit : l'écarter du plan", onClick = function() ns:_ShowRecipe(e.spell) end,
    onRightClick = not frozen and not st.tool and function() ns.PlanIgnore(e.spell, true); ns:ShowHub("profs") end or nil }
end
local function gatherRow(st)
  local span = ns.FrEn("De " .. st.from .. " à " .. st.to, "From " .. st.from .. " to " .. st.to)
  local d = { key = "plang:" .. st.from, quality = 1, noWish = true }
  local z = {}
  for i, v in ipairs(st.zones) do z[i] = zoneText(v.map, v.n) end
  if st.beast then
    local b = st.beast
    d.title, d.icon = b.name, ICON .. "INV_Misc_Pelt_Wolf_01"
    d.sub = span .. " · " .. mapName(b.map) .. " · " .. ns.FrEn("niveaux " .. b.lo .. " à " .. b.hi, "levels " .. b.lo .. " to " .. b.hi)
    d.tip, d.onClick = "Clic : me guider jusque-là", function() ns.GoTo(b.map, b.x, b.y, b.name, true) end
  elseif st.water then
    d.title, d.icon = table.concat(z, ", "), ICON .. "Trade_Fishing"
    d.sub = span .. ns.FrEn(" · avec " .. st.water .. " de compétence, aucun poisson ne s'échappe", " · with skill " .. st.water .. ", no fish gets away")
    d.tip, d.onClick = "Clic : voir sur la carte", function() ns.OpenMapOn(st.zones[1].map) end
  else
    local names = {}
    for i, k in ipairs(st.nodes) do names[i] = ns.FrEn(ns.NODES[k][5], ns.NODES[k][4]) end
    local item = ns.NODES[st.nodes[1]][3]
    local v = ns:AHValue(item)
    d.title, d.icon, d.id = table.concat(names, ", "), itemIcon(item), item
    d.sub = span .. " · " .. table.concat(z, ", ")
    d.right, d.right2 = v and M(v) or nil, v and "l'unité à l'HV" or nil
    d.tip, d.onClick = "Clic : voir sur la carte, avec une tournée", function() ns.GatherShow(st.zones[1].map, nil, st.nodes) end
  end
  return d
end
local function stepRows(plan, line, rank, max)
  local list, group = {}, nil
  -- Plan suivi : n'importe quelle étape se marque faite (ou à refaire) d'un clic droit ; le guide la passe
  local followed = plan.frozen and ns.PlanFollowed()
  local skip = followed and type(followed.skip) == "table" and followed.skip or {}
  for i, st in ipairs(plan.steps) do
    local g
    if st.kind == "rank" then g = st.cap else g = st.from < 75 and 75 or st.from < 150 and 150 or st.from < 225 and 225 or 300 end
    if g ~= group then group = g; list[#list + 1] = { header = ns.FrEn("Jusqu'à " .. g, "Up to " .. g) } end
    local d
    if st.kind == "rank" then d = rankRow(line, st, rank, max)
    elseif st.kind == "tool" then
      local has = ns.HasTool(st.id)
      d = { key = "plant:" .. st.id, id = st.id, title = ns.CraftItemName(st.id), titleColor = has and GREY_T or GOLD_T, quality = 1, icon = itemIcon(st.id), noWish = true,
        sub = (st.camp and ns.FrEn("L'atelier de campement de la suite, à poser près de ton feu de camp", "The campsite station for what follows, to put down by your campfire") or "L'outil de la suite")
          .. (has and "" or st.how == "vendor" and " · chez un marchand de fournitures" or " · à l'hôtel des ventes"), right = has and "fait" or st.cost > 0 and M(st.cost) or "?" }
    elseif st.kind == "gather" then d = gatherRow(st)
    else d = craftRow(st, rank, plan.frozen) end
    if followed and st.kind ~= "gather" then
      local marked = skip[i] and true or false
      if marked then d.titleColor, d.right, d.rightColor, d.right2 = GREY_T, ns.FrEn("fait", "done"), GREY_T, ns.Tr("marquée à la main") end
      d.tip = (d.tip and d.tip .. " · " or "") .. (marked and "clic droit : la remettre à faire" or "clic droit : la marquer comme faite")
      d.onRightClick = function() ns:PlanGuideMark(i, not marked); again() end
    end
    list[#list + 1] = d
  end
  return list
end
-- Ce qui arrête le plan : ton niveau, ou des prix qui manquent
local function notes(list, plan, open, scanning, line)
  if plan.blocked then
    local n = rankName(plan.blocked.rank)
    list[#list + 1] = { title = ns.FrEn("Rang " .. n .. " au niveau " .. plan.blocked.level, n .. " rank at level " .. plan.blocked.level), titleColor = GOLD_T, quality = 1, icon = ICON .. "INV_Misc_PocketWatch_01", noWish = true,
      sub = "Ton personnage est encore trop bas pour aller plus loin que " .. plan.blocked.at .. "." }
  end
  if (plan.gap or plan.unpriced > 0) and not plan.gather then
    local say = plan.gap and "Il manque des prix pour aller plus loin que " .. plan.gap .. "." or ns.N(plan.unpriced, "recette laissée de côté : un de ses composants n'a pas de prix.", "recettes laissées de côté : un de leurs composants n'a pas de prix.")
    list[#list + 1] = { title = plan.gap and "Prix à lire" or "Peut-être encore moins cher", titleColor = plan.gap and GOLD_T or nil, quality = 1, icon = ICON .. "INV_Misc_Coin_01", noWish = true,
      sub = say .. (open and "" or " Ouvre l'hôtel des ventes, puis « Lire les prix »."), onClick = open and not scanning and function() ns:ScanReagentPrices(ns:ProfessionReagents(line)) end or nil }
  end
end

---------------------------------------------------------------------------
-- Les composants à réunir
---------------------------------------------------------------------------
local GROUPS = { { "ah", "À l'hôtel des ventes" }, { "vendor", "Chez un marchand" }, { "gather", "À récolter" }, { "craft", "Fabriqués par tes personnages" } }
local function shopRows(mats)
  local list = {}
  for _, g in ipairs(GROUPS) do
    local rows = {}
    for _, m in ipairs(mats) do
      if (m.src or "ah") == g[1] or (g[1] == "ah" and m.src == "made") then
        local map = g[1] == "gather" and ns.GatherFind and ns.GatherFind(m.id)
        local act = map and function() ns.GatherShow(nil, m.id) end or g[1] == "ah" and function() ns:SearchAH(m.id) end or nil
        -- Où le trouver (marchands, créatures…) ; sans autre clic utile : repère sur le premier endroit
        local where, tips = ns.ReagentWhere and ns.ReagentWhere(m.id, 4), nil
        if where then tips = {}; for _, l in ipairs(where) do tips[#tips + 1] = (l[1] ~= "" and l[1] .. " : " or "   ") .. l[2] end end
        local go = not act and where and function() ns.ReagentGo(m.id) end or nil
        rows[#rows + 1] = { key = "plans:" .. m.id, id = m.id, title = ns.CraftItemName(m.id), titleColor = m.miss == 0 and GREY_T or nil, quality = 1, icon = itemIcon(m.id), noWish = true, miss = m.miss,
          sub = m.have .. " / " .. m.need .. ((m.others or 0) > 0 and " · " .. ns.FrEn("dont " .. m.others .. " sur tes autres personnages", m.others .. " of them on your other characters") or "")
            .. (m.unit and m.unit > 0 and " · " .. M(m.unit) .. " l'unité" or "")
            .. (m.miss > 0 and (m.thin and ns.FrEn(" · |cffffb347pas assez en vente|r", " · |cffffb347not enough on sale|r")
              or m.rising and ns.FrEn(" · plus cher en quantité", " · dearer in bulk")) or ""),
          right = m.miss == 0 and "réuni" or m.unit and m.unit > 0 and M(math.floor((m.cost or m.unit * m.miss) + 0.5)) or "", rightColor = m.miss == 0 and GREEN_T or nil, right2 = m.miss > 0 and ns.FrEn("il en manque " .. m.miss, m.miss .. " missing") or nil,
          tip = map and "Clic : voir où le récolter" or act and "Clic : le chercher à l'hôtel des ventes" or go and "Clic : repère sur la carte" or nil, onClick = act or go, tipLines = tips }
      end
    end
    if #rows > 0 then
      table.sort(rows, function(a, b) if (a.miss > 0) ~= (b.miss > 0) then return a.miss > 0 end return a.id < b.id end)
      list[#list + 1] = { header = g[2], count = #rows }
      for _, r in ipairs(rows) do list[#list + 1] = r end
    end
  end
  return list
end

local cmp = { key = nil, at = 0, done = {} } -- (comparaison de tous les métiers, plus bas)
-- Composants que ton métier fabrique : les fabriquer ou les acheter tout faits, au moins cher ou à ton choix (par personnage)
local function choiceRows(plan)
  local rows, seen = {}, {}
  local function walk(id, d)
    local c = plan.choice and plan.choice[id]
    if not c or seen[id] or d > 4 then return end
    seen[id] = true
    local cheap = (not c.buy or c.craft <= c.buy) and "craft" or "buy"
    rows[#rows + 1] = { key = "planp:" .. id, id = id, title = ns.CraftItemName(id), quality = 1, icon = itemIcon(id), noWish = true,
      sub = ns.FrEn("Fabriqué : ", "Crafted: ") .. M(c.craft) .. " · " .. (c.buy and ns.FrEn("tout fait : ", "ready-made: ") .. M(c.buy) or ns.Tr("pas de prix tout fait")),
      right = c.made and ns.Tr("je le fabrique") or ns.Tr("je l'achète"), right2 = c.want and ns.Tr("ton choix") or ns.Tr("le moins cher"),
      tip = plan.frozen and "Refais le plan pour changer" or "Clic : fabriquer ou acheter tout fait",
      onClick = not plan.frozen and function()
        local want = c.made and "buy" or "craft"
        ns.PlanPrep()[id] = want ~= cheap and want or nil
        cmp.key = nil; again()
      end or nil }
    local e = c.made and plan.makes[id]
    for i = 1, e and #e.reag or 0, 2 do walk(e.reag[i], d + 1) end
  end
  for _, st in ipairs(plan.steps) do for _, m in ipairs(st.mats or {}) do walk(m.id, 0) end end
  return rows
end

---------------------------------------------------------------------------
-- Tous les métiers comparés : calculés un par un, pour ne rien figer
---------------------------------------------------------------------------
local LINES = { 197, 165, 164, 202, 171, 333, 185, 129, 186 }
local function compareKey()
  local k = { ns:PlanMode(), UnitLevel("player") or 1 }
  for _, p in ipairs(ns:MyProfessions()) do k[#k + 1] = p.skillLine .. "=" .. p.rank .. "/" .. p.max end
  return table.concat(k, ",")
end
local function compareRun(key)
  local i = 1
  local function step()
    if cmp.key ~= key then return end
    local line = LINES[i]
    if not line then cmp.busy = nil; if hub:IsShown() and hub.page == "profs" and hub.profTab == "plan" and hub.planLine == 0 then again() end return end
    local rank, max = 0, 0
    for _, p in ipairs(ns:MyProfessions()) do if p.skillLine == line then rank, max = p.rank, p.max end end
    local ok, plan = pcall(ns.ProfessionPath, ns, line, rank, max, 300)
    cmp.done[line] = ok and { rank = rank, max = max, cost = plan.cost, to = plan.to, gap = plan.gap, crafts = plan.crafts, blocked = plan.blocked } or false
    i = i + 1
    C_Timer.After(0.02, step)
  end
  step()
end
local function compareRows()
  local key = compareKey()
  if cmp.key ~= key or (GetTime() - cmp.at > 120 and not cmp.busy) then cmp = { key = key, at = GetTime(), done = {}, busy = true }; C_Timer.After(0.05, function() compareRun(key) end) end
  local rows = {}
  for _, line in ipairs(LINES) do
    local c = cmp.done[line]
    local full = c and not c.gap and not c.blocked
    rows[#rows + 1] = { key = "planc:" .. line, line = line, title = ns.RecipeLineLabel(line), quality = 1, icon = ns.RecipeLineIcon(line), noWish = true,
      order = not c and 3e12 or full and c.cost or c.blocked and 1e12 + c.cost or 2e12 - c.to,
      sub = not c and "Calcul en cours…" or c.rank >= 300 and "Au maximum" or (c.rank > 0 and ns.FrEn("Tu es à " .. c.rank, "You are at " .. c.rank) or "Pas encore appris")
        .. (c.blocked and ns.FrEn(" · jusqu'à " .. c.blocked.at .. " à ton niveau", " · up to " .. c.blocked.at .. " at your level") or c.gap and ns.FrEn(" · il manque des prix après " .. c.gap, " · prices missing after " .. c.gap) or " · " .. ns.N(c.crafts, "fabrication", "fabrications")),
      right = c and c.rank < 300 and c.to > math.max(1, c.rank) and M(c.cost) or "", right2 = c and c.rank < 300 and c.to > math.max(1, c.rank) and ns.FrEn("jusqu'à " .. c.to, "up to " .. c.to) or nil, rightColor = not full and GREY_T or nil,
      tip = "Clic : voir les étapes", onClick = function() hub.planLine = line; resetScroll(); again() end }
  end
  table.sort(rows, function(a, b) if a.order ~= b.order then return a.order < b.order end return a.line < b.line end)
  return rows
end

---------------------------------------------------------------------------
-- Crochetage des voleurs : où monter, étape par étape (PlanMetier.lua)
---------------------------------------------------------------------------
local function lockpickPage()
  local rank, max = ns.LockpickSkill()
  rank, max = rank or 0, max or 0
  local cap = ns.LockpickCap()
  hub.pageSub:SetText(ns.Tr("Crochetage") .. " " .. rank .. "/" .. max .. ". " .. ns.FrEn("Ta compétence ne dépasse pas 5 fois ton niveau : jusqu'à " .. cap .. " aujourd'hui.",
    "Your skill can't go past 5 times your level: up to " .. cap .. " today."))
  local list = {}
  if rank >= cap and cap < 300 then
    list[#list + 1] = { key = "lockcap", title = ns.FrEn("Au plafond de ton niveau (" .. cap .. ")", "At your level's cap (" .. cap .. ")"), titleColor = GOLD_T, quality = 1,
      icon = ICON .. "INV_Misc_PocketWatch_01", noWish = true, sub = "Prends un niveau pour pouvoir monter encore." }
  end
  list[#list + 1] = { header = ns.FrEn("Où monter", "Where to level") }
  for i, st in ipairs(ns.LOCKPICK_STEPS) do
    local done, now = rank >= st[2], rank >= st[1] and rank < st[2]
    local z = {}
    for k, m in ipairs(st[3]) do z[k] = mapName(m) end
    list[#list + 1] = { key = "lock:" .. i, title = ns.FrEn("De " .. st[1] .. " à " .. st[2], "From " .. st[1] .. " to " .. st[2]) .. " · " .. table.concat(z, ", "),
      titleColor = done and GREY_T or now and GOLD_T or nil, quality = 1, icon = ns.LOCKPICK_ICON, noWish = true, sub = ns.FrEn(st[4][1], st[4][2]),
      right = done and ns.FrEn("fait", "done") or now and ns.FrEn("en cours", "now") or nil, rightColor = done and GREY_T or nil,
      tip = "Clic : voir sur la carte", onClick = function() ns.OpenMapOn(st[3][1]) end }
  end
  ns._Hero({ icon = ns.LOCKPICK_ICON, over = "Crochetage", title = ns.FrEn("Compétence ", "Skill ") .. rank .. " / 300", pct = rank / 300 * 100,
    line = ns.FrEn("Jusqu'à " .. cap .. " à ton niveau", "Up to " .. cap .. " at your level"),
    stats = { { cap, "Plafond à ton niveau" }, { math.max(0, cap - rank), "Points à gagner aujourd'hui", rank < cap and GOLD_T or nil } },
    rows = ns._HeroRows(list, function(d) return tostring(d.key):find("^lock:") and d.rightColor == nil end), none = ns.FrEn("Compétence au maximum.", "Skill maxed out.") })
  showRows(list, "Rien à proposer pour l'instant.")
end

-- Métier au maximum : plus rien à monter, la page dit à quoi il sert maintenant (recettes qui manquent, ce qui rapporte) et
-- lequel de tes autres métiers reste à monter
local function maxedPage(line, name, rank, max, profs)
  local function go(tab) return function() hub.profTab, hub.profSel = tab, line; resetScroll(); again() end end
  local list, others = { { header = ns.FrEn("Et maintenant ?", "What now?") } }, {}
  local total, known = 0, 0
  if ns._CraftCountOf then total, known = ns._CraftCountOf(line) end
  list[2] = { key = "max:learn", title = ns.FrEn("Trouver les recettes qui te manquent", "Find the recipes you are missing"), quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Scroll_03",
    sub = ns.FrEn("Celles qui t'améliorent d'abord, et où les trouver", "The ones that upgrade you first, and where to find them"), right = total > known and tostring(total - known) or "", onClick = go("learn") }
  if not ns.GATHERING[line] then
    list[#list + 1] = { key = "max:cost", title = ns.FrEn("Fabriquer pour revendre", "Craft to resell"), quality = 1, noWish = true, icon = "Interface\\Icons\\INV_Misc_Coin_02",
      sub = ns.FrEn("Ce que chaque recette coûte et rapporte, aux prix de ton royaume", "What each recipe costs and earns, at your realm's prices"), onClick = go("cost") }
  end
  list[#list + 1] = { key = "max:book", title = ns.FrEn("Voir toutes ses recettes", "See all its recipes"), quality = 1, noWish = true, icon = ns.RecipeLineIcon(line),
    sub = total > 0 and ns.FrEn(known .. (known > 1 and " connues" or " connue") .. " sur " .. total, known .. " of " .. total .. " known") or "", pct = total > 0 and known / total * 100 or nil, onClick = function() ns._CraftOpen(line) end }
  for _, p in ipairs(profs) do
    if p.skillLine ~= line and p.skillLine and #ns:SkillTargets(p.skillLine, p.rank, p.max) > 0 then others[#others + 1] = p end
  end
  if #others > 0 then
    list[#list + 1] = { header = ns.FrEn("Il te reste à monter", "Still to level"), count = #others }
    for _, p in ipairs(others) do
      list[#list + 1] = { key = "max:p" .. p.skillLine, title = ns.RecipeLineLabel(p.skillLine), quality = 1, noWish = true, icon = p.icon or ns.RecipeLineIcon(p.skillLine), right = p.rank .. " / 300", pct = p.rank / 3,
        sub = ns.FrEn("Son chemin le moins cher, étape par étape", "Its cheapest path, step by step"), onClick = function() hub.planLine = p.skillLine; resetScroll(); again() end }
    end
  end
  showTiles({}); placeList(LIST_TOP)
  hub.pageSub:SetText(name .. " " .. rank .. "/" .. max .. ". " .. ns.Tr("Métier au maximum, bravo ! Plus un point à gagner."))
  showRows(list)
end

---------------------------------------------------------------------------
-- La page
---------------------------------------------------------------------------
-- Le métier que montre « Monter son métier » (0 : la comparaison) ; la liste de gauche l'allume (HubMetiers.lua)
function ns._PlanLine(profs)
  local line = ns.isNum(hub.planLine) and hub.planLine or nil
  profs = profs or ns:MyProfessions()
  if not line then
    -- (à l'ouverture : un métier qui a encore des points à gagner, sinon la comparaison ; un métier au maximum n'a rien à dire)
    local first
    for _, p in ipairs(profs) do
      if #ns:SkillTargets(p.skillLine, p.rank, p.max) > 0 then
        first = first or p.skillLine
        if p.skillLine == hub.profSel then line = p.skillLine end
      end
    end
    line = line or first or 0
  end
  return line
end
function ns._ProfPlan(profs)
  local line = ns._PlanLine(profs)
  local open, scanning = ns:IsAHOpen(), ns:IsReagentScanning()
  hub.pageTitle:SetText("Monter son métier")
  local mode = ns:PlanMode()
  local function modeButton(i)
    ns._ToolChoice(i, "Composants", { { "buy", "Tout acheter", "tout acheter" }, { "own", "Je récolte ce que je peux", "je récolte" } }, mode, function(v) ns:PlanMode(v); cmp.key = nil; resetScroll(); again() end)
  end
  local function pricesButton(i)
    if not open then return end
    local b = toolButton(i, scanning and "Lecture…" or "Lire les prix (HV)", 150, function() ns:ScanReagentPrices(line > 0 and ns:ProfessionReagents(line) or nil) end)
    b.tip = "Lit à l'hôtel des ventes le prix de tous les composants."
    b:SetUsable(not scanning)
  end
  if line == 0 then
    hub.pageSub:SetText("Ce que coûte chaque métier jusqu'à 300 avec les prix de ton royaume, le moins cher d'abord.")
    modeButton(1); pricesButton(2)
    showTiles({}); placeList(LIST_TOP)
    showRows(compareRows(), "Rien à comparer pour l'instant.")
    return
  end
  if line == ns.LOCKPICK then return lockpickPage() end -- (voleur : le crochetage)
  local cur = { skillLine = line, rank = 0, max = 0 }
  for _, p in ipairs(profs) do if p.skillLine == line then cur = p end end
  local rank, max = cur.rank, cur.max
  local name = ns.RecipeLineLabel(line)
  hub.pageTitle:SetText(name .. " · " .. ns.Tr("Monter son métier")); ns._CraftTitle(ns.RecipeLineIcon(line))
  local targets = ns:SkillTargets(line, rank, max)
  if #targets == 0 then
    hub.pageSub:SetText(name .. " " .. rank .. "/" .. max)
    maxedPage(line, name, rank, max, profs)
    return
  end
  -- Plan suivi à l'écran : la page montre le même, étapes faites comprises
  local p = ns.PlanFollowed()
  local following = p and p.on and p.line == line and p or nil
  -- Objectif gardé par métier (et par personnage) : un des plafonds, ou une compétence au choix
  local want = ns.PlanTargets()[line]
  local to = ns.isNum(want) and want > rank and want <= 300 and want or targets[#targets]
  local kept = following and #following.steps > 0 and ns.PlanThaw(following) or nil
  if kept then to = kept.to; kept.frozen = true end
  local plan = kept or ns:ProfessionPath(line, rank, max, to)
  local crafts = plan.crafts > 0
  local view = crafts and hub.planView == "shop" and "shop" or "steps"
  local n = 1
  if following then
    toolButton(n, "Arrêter le suivi", 150, function() ns:PlanGuideStop(); again() end); n = n + 1
    toolButton(n, "Refaire le plan", 150, function() ns:PlanGuideStart(line, to); again() end).tip = "Recalcule le chemin avec les prix d'aujourd'hui"; n = n + 1
  else
    toolButton(n, "Suivre à l'écran", 150, function() ns:PlanGuideStart(line, to, plan); again() end, true, "secondary").tip = "Une petite fenêtre te dit quoi faire, étape par étape, et avance avec toi"; n = n + 1
    local choices, has = {}, false
    for _, t in ipairs(targets) do choices[#choices + 1] = { t, tostring(t) }; has = has or t == to end
    if not has then table.insert(choices, 1, { to, tostring(to) }) end
    choices[#choices + 1] = { "other", ns.Tr("Autre…"), ns.Tr("autre") }
    ns._ToolChoice(n, "Jusqu'à", choices, to, function(v)
      if v ~= "other" then ns.PlanTargets()[line] = v; resetScroll(); return again() end
      ns.Ask({ text = ns.FrEn("Jusqu'à quelle compétence ? (de " .. (rank + 1) .. " à 300)", "Up to which skill? (" .. (rank + 1) .. " to 300)"), edit = tostring(to), max = 3,
        accept = "OK", cancel = "Annuler", onAccept = function(t)
          local v2 = tonumber(t)
          if v2 and v2 > rank and v2 <= 300 then ns.PlanTargets()[line] = math.floor(v2); resetScroll(); again() end
        end })
    end); n = n + 1
    if not ns.GATHERING[line] then modeButton(n); n = n + 1 end
  end
  if not following then
    toolButton(n, "Comparer les métiers", 150, function() hub.planLine = 0; resetScroll(); again() end).tip = "Ce que coûte chaque métier jusqu'à 300"; n = n + 1
  end
  if crafts then
    ns._ToolChoice(n, "Voir", { { "steps", "Les étapes", "les étapes" }, { "shop", "Ce qu'il faut réunir", "ce qu'il faut réunir" } }, view, function(v) hub.planView = v; resetScroll(); again() end); n = n + 1
    if view == "shop" then
      -- Liste déjà remplie : la garder ou la vider d'abord, au choix
      toolButton(n, "Ajouter à mes courses", 180, function(self)
        local function go(v) if v == "clear" then ns:CraftListClear() end ns:SkillPlanToList(plan); ns:OpenCraftList() end
        if #ns:CraftList() == 0 then return go("add") end
        ns._OpenChoiceMenu(self, { { "add", "Ajouter à ma liste actuelle" }, { "clear", "Vider ma liste d'abord" } }, go)
      end).tip = "Les composants de tout le plan vont dans ta liste de courses"; n = n + 1
    end
  end
  if not plan.gather and open then pricesButton(n); n = n + 1 end
  -- Recettes écartées de ce métier (clic droit sur une étape) : les remettre
  local out = {}
  for spell in pairs(ns.PlanIgnored()) do local e = ns:RecipeBySpell(spell); if e and e.line == line then out[#out + 1] = spell end end
  if #out > 0 and not kept then
    toolButton(n, ns.FrEn("Remettre les écartées (" .. #out .. ")", "Restore set aside (" .. #out .. ")"), 190, function()
      for _, s in ipairs(out) do ns.PlanIgnore(s, false) end
      cmp.key = nil; again()
    end).tip = "Les recettes que tu as écartées du plan reviennent dans le calcul"
    n = n + 1
  end
  hub.pageSub:SetText(name .. " " .. rank .. "/" .. max .. ". " .. ns.Tr(plan.gather and "Ce qui donne encore des points, dans les zones de ton niveau." or kept and "Le plan que tu suis, gardé tel quel."
    or "Le chemin le moins cher avec les prix de ton royaume, revente au marchand déduite."))
  local mats, missing = {}, 0
  if crafts then mats, missing = ns:PlanShopping(plan, kept and rank or nil) end
  local list
  -- Récolte : ce que ta compétence permet déjà (dépecer jusqu'au niveau N, l'herbe ou le filon le plus haut)
  local reach = plan.gather and rank > 0 and ns.GatherReach(line, rank)
  if view == "shop" then
    list = shopRows(mats)
    local ch = choiceRows(plan)
    if #ch > 0 then
      list[#list + 1] = { header = ns.Tr("Fabriquer ou acheter tout fait"), count = #ch }
      for _, r in ipairs(ch) do list[#list + 1] = r end
    end
  else list = stepRows(plan, line, rank, max); notes(list, plan, open, scanning, line) end
  if reach and view ~= "shop" then
    table.insert(list, 1, { key = "planreach", title = reach, titleColor = GOLD_T, quality = 1, icon = ns.RecipeLineIcon(line), noWish = true,
      sub = ns.FrEn("Avec ta compétence d'aujourd'hui : " .. rank, "With your skill today: " .. rank) })
  end
  local done = plan.to - rank
  -- La fiche : où tu en es, ce que ça coûte, et les prochaines étapes (ou ce qu'il reste à acheter)
  local rows = ns._HeroRows(list, function(d) return d.key ~= "planreach" and d.key and d.rightColor == nil and d.right ~= "fait" and d.right ~= "réuni" end)
  local spot = 0
  for _, st in ipairs(plan.steps) do if st.kind == "gather" then spot = spot + 1 end end
  -- Plan arrêté avant l'objectif (prix manquants, ou rang fermé par ton niveau) : ce n'est pas « Objectif atteint »
  local stop = done <= 0 and to > rank and not plan.gather and (plan.blocked and "level" or plan.gap and "price") or nil
  local learn = plan.learn > 0 and ns.MoneyShort(plan.learn) or "0"
  ns._Hero({ icon = ns.RecipeLineIcon(line), over = name, title = ns.FrEn("Compétence ", "Skill ") .. rank .. " / " .. to, pct = to > 0 and rank / to * 100 or nil,
    line = done > 0 and ns.N(done, ns.FrEn("point à gagner", "point to gain"), ns.FrEn("points à gagner", "points to gain"))
      or stop == "level" and ns.FrEn("Ton niveau ne permet pas encore d'aller plus loin", "Your level does not allow going further yet")
      or stop and ns.FrEn("Plan arrêté à " .. plan.to .. " : il manque des prix", "Plan stopped at " .. plan.to .. ": prices are missing") or ns.FrEn("Objectif atteint", "Goal reached"),
    stats = plan.gather and { { spot, "Endroits où aller" }, { learn, "Rangs à apprendre" } }
      or { { done > 0 and ns.MoneyShort(plan.cost + 0.5) or "—", done > 0 and ns.FrEn("Pour arriver à " .. plan.to, "To reach " .. plan.to) or "Coût du plan" },
        { missing >= 1 and ns.MoneyShort(missing) or "0", ns.FrEn("à acheter encore", "left to buy") }, { learn, ns.FrEn("à apprendre", "to learn") } },
    head = view == "shop" and ns.FrEn("À acheter d'abord", "Buy these first") or ns.FrEn("Prochaines étapes", "Next steps"), rows = rows, none = stop == "price" and ns.FrEn("Lis les prix à l'hôtel des ventes pour voir la suite.", "Read the prices at the auction house to see what comes next.") or ns.FrEn("Rien à faire pour l'instant.", "Nothing to do for now.") })
  showRows(list, "Rien à proposer pour l'instant.")
end
-- Depuis la petite fenêtre ou /wfo metier ; sans métier : tous comparés
function ns:OpenPlanPage(line)
  if not hub then self:ShowHub() end
  hub.profTab, hub.planLine = "plan", line or false
  self:ShowHub("profs")
end
end)
