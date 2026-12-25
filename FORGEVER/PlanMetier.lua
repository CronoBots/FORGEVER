local _, ns = ...

-- Monter son métier au moindre coût : de ta compétence d'aujourd'hui jusqu'à celle que tu vises, quoi fabriquer, combien de
-- fois, et ce que ça te coûte avec les prix de ton royaume.
--   * chance de gagner un point : 100 % tant que la recette est orange, puis (gris − compétence) ÷ (gris − jaune). Formule
--     relevée par les joueurs (givuppejo.pages.dev et metabot.gg, calculateur Forever, lus le 11/12/2026) ; paliers : table
--     SkillLineAbility du client Forever (RecipeDetailsData.lua) ;
--   * prix : hôtel des ventes lu par toi ou ta guilde, marchands (Crafting.lua) ; un composant que ton métier fabrique compte
--     au prix de ses matières quand c'est moins cher ;
--   * « Je récolte » : ce que tes métiers de récolte ramassent ne coûte rien, mais pèse un peu dans le choix du chemin ;
--   * ce que tu fabriques se revend au moins au marchand : ce prix-là est déduit, jamais un bénéfice espéré à l'HV ;
--   * recette à apprendre : son coût est compté une fois (maître, marchand ou hôtel des ventes) ; outil manquant : de même ;
--   * recette qui demande un atelier particulier (enclume noire, forge de maître…) : seulement quand rien d'autre n'avance.
-- Récolte : ce qui donne encore des points à ta compétence, dans les zones les plus fournies de ton niveau.
-- À l'écran : PlanGuide.lua suit le plan étape par étape ; page : HubPlanMetier.lua.
local CAP = { Journeyman = 150, Expert = 225, Artisan = 300 }
local COOLDOWN = { [22430] = true, [17187] = true, [11479] = true, [11480] = true, [17559] = true, [17560] = true, [17561] = true, [17562] = true, [17563] = true,
  [17564] = true, [17565] = true, [17566] = true, [18560] = true, [19566] = true, [1317279] = true,
  [25146] = true } -- (Transmutation : feu élémentaire, 10 min sur Forever : SpellCooldowns du client, ajoutée le 24/12/2026)
ns.COOLDOWN_RECIPES = COOLDOWN -- (Crafting.lua : le Lot du jour)
-- Le cuir se dépèce ou s'achète, jamais fabriqué avec le cuir du dessous comme composant : une retaille bon marché
-- donnait 360 retailles pour un cuir épais (léger, moyen, lourd, épais, robuste). Ces recettes restent des étapes du plan.
ns.SKINNED_LEATHER = { [2318] = true, [2319] = true, [4234] = true, [4304] = true, [8170] = true }
-- (une fois par jour ou plus : on ne monte pas avec ; liste de ProfessionFees.lua de OneForAll, dont la Légionite de Forever)
ns.GATHERING = { [182] = true, [393] = true, [356] = true }
local MINING, SKINNING, FISHING = 186, 393, 356
local EFFORT, EFFORT_MIN = 0.25, 25 -- ce que pèse une matière récoltée : un quart de son prix, au moins 25 pièces de cuivre

local function num(v) return ns.isNum(v) and v or nil end
local function ask(f, ...)
  if type(f) ~= "function" then return nil end
  local ok, a, b, c = pcall(f, ...)
  if ok then return a, b, c end
end
local function myLevel() return num(ask(UnitLevel, "player")) or 1 end
local function mySide()
  local f = ask(UnitFactionGroup, "player")
  return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end
local function forMe(side) local s = mySide(); return side == "AH" or not s or side == s end

local FIRST = { [2657] = true } -- fondre du cuivre : su avec le métier, même si les fichiers du jeu disent 25
-- Talent d'héritage « Heures supplémentaires » (24/12/2026) : « augmente de 4 % par rang vos chances de bénéficier d'une
-- augmentation de compétence » (sort 1225451, cinq rangs). Son rang se lit dans l'arbre d'héritage des métiers (arbre
-- 1187, nœud 110290 : il n'y a ni sort connu ni effet à lire). D'après 408 fabrications relevées au rang 5, le serveur
-- multiplie la chance (× 1,2) au lieu d'ajouter 20 points ; les rangs 1 à 4 sont déduits (× 1,04 par rang).
-- Numéros et relevé : addon « SkillUp Forever » de cjber (GPL-3, voir NOTICE.md).
local OVERTIME_TREE, OVERTIME_NODE, OVERTIME_RANKS, OVERTIME_STEP = 1187, 110290, 5, 0.04
local overtime -- rang lu (nil : à relire)
local function overtimeRead()
  local T = C_Traits
  if type(T) ~= "table" or not (T.GetConfigIDByTreeID and T.GetNodeInfo) then return 0 end
  local consts = type(Constants) == "table" and Constants.LegacyConsts
  local tree = type(consts) == "table" and ns.isNum(consts.LEGACY_TREE_PROFESSIONS_ID) and consts.LEGACY_TREE_PROFESSIONS_ID or OVERTIME_TREE
  local ok, config = pcall(T.GetConfigIDByTreeID, tree)
  if not (ok and ns.isNum(config)) then return 0 end
  local ok2, info = pcall(T.GetNodeInfo, config, OVERTIME_NODE)
  if not (ok2 and type(info) == "table") then return 0 end
  local rank = ns.isNum(info.activeRank) and info.activeRank or ns.isNum(info.currentRank) and info.currentRank or 0
  return math.max(0, math.min(OVERTIME_RANKS, math.floor(rank)))
end
-- Rang du talent (0 à 5), et ce par quoi il multiplie la chance (1 : option coupée ou talent non pris)
function ns.OvertimeRank()
  if overtime == nil then overtime = overtimeRead() end
  return overtime
end
function ns.OvertimeFactor()
  if not ns.Confort or ns:Confort("planOvertime") == false then return 1 end
  return 1 + OVERTIME_STEP * ns.OvertimeRank()
end
-- (relu quand l'arbre change ; la page du plan se refait seulement si le rang a bougé)
do
  local f = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED" }) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function()
    local was = overtime
    overtime = overtimeRead()
    if was ~= nil and was ~= overtime and ns.RefreshHub then pcall(ns.RefreshHub, ns, "profs") end
  end)
end
-- Chance de gagner un point à cette compétence (0 à 1) ; « plain » : sans le talent
function ns.SkillUpChance(e, s, plain)
  if not e.gr or e.gr <= 0 or s < (FIRST[e.spell] and 1 or e.skill or 0) or s >= e.gr then return 0 end
  if s < e.y or e.gr <= e.y then return 1 end
  local ch = (e.gr - s) / (e.gr - e.y)
  return plain and ch or math.min(1, ch * ns.OvertimeFactor())
end
-- Fabrications pour aller de from à to : en moyenne, et leur variance (chaque point est un tirage à pile ou face répété
-- jusqu'au succès : 1/p essais en moyenne, (1 − p)/p² de variance)
function ns.SkillUpCrafts(e, from, to)
  local n, v = 0, 0
  for s = from, to - 1 do
    local ch = math.max(0.01, ns.SkillUpChance(e, s))
    n, v = n + 1 / ch, v + (1 - ch) / (ch * ch)
  end
  return n, v
end
-- « Assez 9 fois sur 10 » (Réglages › Monter son métier) : la somme des tirages suit à peu près une loi normale ; 1,2816
-- écart type au-dessus de la moyenne, c'est assez dans 90 % des cas. 0 : le nombre moyen seulement.
local Z90 = 1.2816
function ns.PlanMarginOn() return ns:Confort("planMargin") ~= false end

---------------------------------------------------------------------------
-- Outils et ateliers (PlanMetierData.lua)
---------------------------------------------------------------------------
local needs
-- atelier (« anvil », « forge », « fire », « rare », ou vide), outils { objets }
function ns.RecipeNeeds(spell)
  if not needs then
    needs = {}
    for _, n in ipairs(ns.PLAN_NEEDS or {}) do for s in n[3]:gmatch("%d+") do needs[tonumber(s)] = n end end
  end
  local n = needs[spell]
  if n then return n[1], n[2] end
  return "", {}
end
-- Atelier de campement d'une recette « à un atelier particulier » (PlanStationData.lua) : { nom, objet, compétence, sort, recettes }
local stations
function ns.RecipeStation(spell)
  if not stations then
    stations = {}
    for _, s in ipairs(ns.PLAN_STATIONS or {}) do for id in s[5]:gmatch("%d+") do stations[tonumber(id)] = s end end
  end
  return stations[spell]
end
-- Tu peux le poser : l'objet sur toi ou à la banque, ou sa recette de campement apprise
function ns.HasStation(s)
  if not s then return false end
  if ns:OwnedCount(s[2]) > 0 then return true end
  return IsPlayerSpell and IsPlayerSpell(s[4]) or false
end
-- Un bâtonnet d'enchanteur plus fin remplace les précédents
local RODS = { 6218, 6339, 11130, 11145, 16207 }
local RODRANK = {}
for i, id in ipairs(RODS) do RODRANK[id] = i end
function ns.HasTool(id)
  for i = RODRANK[id] or 1, RODRANK[id] and #RODS or 1 do
    if ns:OwnedCount(RODRANK[id] and RODS[i] or id) > 0 then return true end
  end
  return false
end

---------------------------------------------------------------------------
-- Ce que tes métiers ramassent : objet → métier
---------------------------------------------------------------------------
local GATHERED
local function gathered(id)
  if not GATHERED then
    GATHERED = {}
    for _, n in ipairs(ns.NODES or {}) do GATHERED[n[3]] = n[1] end
    for line, ids in pairs({ [MINING] = { 2835, 2836, 2838, 7912, 12365 }, [SKINNING] = { 2934, 2318, 783, 2319, 4232, 4234, 4235, 4304, 8169, 8170, 8171 },
      [FISHING] = { 6303, 6291, 6289, 6317, 6308, 6361, 6362, 8365, 4603, 13754, 13755, 13756, 13758, 13759, 13760, 13889, 13893, 13888, 21071, 21153 } }) do
      for _, i in ipairs(ids) do GATHERED[i] = line end
    end
  end
  return GATHERED[id]
end
ns.GatheredBy = gathered
-- « buy » : tout acheter ; « own » : ce que tes métiers ramassent ne s'achète pas
function ns:PlanMode(set)
  local c = ns.ConfortChar()
  if set then c.planMode = set end
  return c.planMode == "own" and "own" or "buy"
end

---------------------------------------------------------------------------
-- Apprendre : recettes et rangs
---------------------------------------------------------------------------
-- Prix vu chez le maître (lu quand sa fenêtre est ouverte, Professions.lua) : il passe avant celui des données
function ns.TrainerCostSeen(spell)
  local t = ns.db and ns.db.trainerCost
  return type(t) == "table" and spell and num(t[spell]) or nil
end
-- Ce que coûte d'apprendre une recette que tu n'as pas : prix, où ; nil si rien ne la vend. Le patron déjà à toi (sacs,
-- banque) ne coûte rien : « bag ».
local function learnCost(e)
  local r = e.r or {}
  if (r.level or 0) > myLevel() or not ns:RecipeOpen(r) then return nil end
  local _, repOk = ns:RecipeRep(r)
  if repOk == false then return nil end
  if FIRST[e.spell] or (r.src == "" and (e.skill or 0) <= 1) then return 0 end -- (sue dès le premier jour, avec le métier)
  local cost, how
  -- (maître d'un seul camp : l'autre l'apprend par le livre, comme dans Professions.lua)
  local only = ns.TRAINER_SIDE and ns.TRAINER_SIDE[e.spell]
  if r.src:find("t", 1, true) and not (only and not forMe(only)) and not ns:TrainerBlocked()[e.spell] then cost, how = ns.TrainerCostSeen(e.spell) or r.cost or 0, "t" end
  if r.teach then
    if ns:OwnedCount(r.teach) > 0 then return 0, "bag" end
    -- (Réglages › Monter son métier : recettes achetées aux marchands, à l'hôtel des ventes)
    local v = ns:Confort("planBookVendor") ~= false and r.src:find("v", 1, true) and ns:BookPrice(r.teach) or nil
    local a = ns:Confort("planBookAH") ~= false and ns:AHPrice(r.teach) or nil
    if v and (not cost or v < cost) then cost, how = v, "v" end
    if a and (not cost or a < cost) then cost, how = a, "ah" end
  end
  return cost, how
end

-- Rangs du métier encore à apprendre jusqu'à « to » : { at (plafond d'aujourd'hui), from (compétence demandée), cap, rank,
-- cost, level, quest } ; 2e valeur : le rang que ton niveau interdit encore
local function ranksFor(line, max, to)
  local out, fac, lvl = {}, mySide(), myLevel()
  if max < 75 then out[1] = { at = 1, from = 1, cap = 75, rank = "Apprentice", cost = 0, level = 0 } end
  for _, r in ipairs(ns.ProfessionRecipes(line)) do
    local cap = r.rank and CAP[r.rank]
    if cap and cap > max and cap - 75 < to and (not r.side or not fac or r.side == fac) then
      local book = r.teach and r.src:find("v", 1, true) and r.teach or nil
      local cost = ns.TrainerCostSeen(r.spell) or r.cost or (book and ns:BookPrice(book)) or 0
      if book and ns:OwnedCount(book) > 0 then cost = 0 end -- (le livre est déjà à toi)
      out[#out + 1] = { at = cap - 75, from = r.skill, cap = cap, rank = r.rank, cost = cost, level = r.level or 0,
        quest = r.src:find("q", 1, true) and true or nil, book = book, spell = r.spell }
    end
  end
  table.sort(out, function(a, b) return a.cap < b.cap end)
  for i, r in ipairs(out) do if r.level > lvl then return out, r, i end end
  return out
end
ns._PlanRanks = ranksFor -- (tests)

-- Où se trouve un point, en mètres, et son continent
local function world(map, x, y)
  if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D and map and x) then return nil end
  local cont, pos = ask(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x / 100, y / 100))
  if not (cont and pos and pos.GetXY) then return nil end
  local a, b = pos:GetXY()
  return cont, num(a), num(b)
end
-- Distance à vol d'oiseau entre toi et ce point (mètres du jeu) ; nil : autre continent, ou position inconnue
local here = { at = -1 }
local function myWorld()
  local now = GetTime and GetTime() or 0
  if here.at == now and here.c then return here.c, here.x, here.y end -- (une seule lecture par image)
  here.at, here.c, here.x, here.y = now, nil, nil, nil
  local map = num(ask(C_Map and C_Map.GetBestMapForUnit, "player"))
  local p = map and ask(C_Map and C_Map.GetPlayerMapPosition, map, "player")
  if p and p.GetXY then local a, b = p:GetXY(); if num(a) and num(b) then here.c, here.x, here.y = world(map, a * 100, b * 100) end end
  return here.c, here.x, here.y
end
function ns.DistanceTo(map, x, y)
  local c0, x0, y0 = myWorld()
  if not c0 then return nil end
  local c, a, b = world(map, x, y)
  if c ~= c0 or not a then return nil end
  return math.sqrt((a - x0) ^ 2 + (b - y0) ^ 2)
end
-- « 820 m », « 2,4 km »
function ns.DistanceText(d)
  if not d then return nil end
  if d < 995 then return math.max(10, math.floor(d / 10 + 0.5) * 10) .. " m" end
  return (string.format("%.1f km", d / 1000):gsub("%.", ns.LANG == "en" and "." or ","))
end
-- Le plus près de toi ; list : { { map, x, y, … }, … }
function ns.NearestPlace(list)
  local map = num(ask(C_Map and C_Map.GetBestMapForUnit, "player"))
  local p = map and ask(C_Map and C_Map.GetPlayerMapPosition, map, "player")
  local c0, x0, y0
  if p and p.GetXY then local a, b = p:GetXY(); if num(a) and num(b) then c0, x0, y0 = world(map, a * 100, b * 100) end end
  local best, score
  for _, t in ipairs(list) do
    local s = 1e9
    if t.map == map then s = 0 end
    local c, x, y = world(t.map, t.x, t.y)
    if c0 and c == c0 and x and y and x0 and y0 then s = math.sqrt((x - x0) ^ 2 + (y - y0) ^ 2) elseif s > 0 and c0 and c then s = 2e9 end
    if not score or s < score then best, score = t, s end
  end
  return best
end
-- Qui enseigne ce rang : maître, marchand du livre ou donneur de la quête, le plus près de toi
function ns:RankTeacher(line, cap)
  local list = {}
  for _, n in ipairs(ns.PLAN_RANKS and ns.PLAN_RANKS[line] and ns.PLAN_RANKS[line][cap] or {}) do
    if forMe(n[1]) then list[#list + 1] = { name = ns.FrEn(n[3], n[2]), map = n[4], x = n[5], y = n[6] } end
  end
  if #list == 0 then
    -- (un maître d'Artisan ne t'apprend pas Compagnon : il te renvoie avant 200)
    local from = ({ [75] = 0, [150] = 50, [225] = 125, [300] = 200 })[cap] or 0
    for _, t in ipairs(self:ProfTrainers(ns.RecipeLineName(line))) do
      if t.cap >= cap and not t.spec and t.map and t.x and ns.TrainerMinSkill(t) <= from then list[#list + 1] = t end
    end
  end
  return ns.NearestPlace(list)
end
-- Tous les composants d'un métier, pour lire leurs prix à l'hôtel des ventes (même ceux des recettes pas encore apprises)
function ns:ProfessionReagents(line)
  local out, seen = {}, {}
  for _, e in ipairs(self:RecipeBook(line)) do
    if e.skill <= 300 then
      for i = 1, #e.reag, 2 do local id = e.reag[i]; if not seen[id] then seen[id] = true; out[#out + 1] = id end end
    end
  end
  table.sort(out)
  return out
end
-- Qui enseigne ou vend cette recette : { name, map, x, y } ; nil : à l'hôtel des ventes, ou on ne sait pas
function ns:RecipeTeacher(e, how)
  if how == "ah" or how == "bag" then return nil end
  local list = {}
  if how == "v" then
    for _, l in ipairs(self:RecipeSources(e) or {}) do if l.way and l.way.map and l.way.x then list[#list + 1] = l.way end end
  else
    for _, t in ipairs((self:RecipeTeachers(e.r, e.prof))) do if t.map and t.x then list[#list + 1] = t end end
  end
  return ns.NearestPlace(list)
end

---------------------------------------------------------------------------
-- Le plan d'un métier de fabrication
---------------------------------------------------------------------------
-- line : métier ; rank, max : ta compétence et son plafond (0 : pas encore appris) ; to : jusqu'où
-- { steps = { { kind = "craft", e, from, to, n, cost, mats, learn, how, at, tool } | { kind = "rank", … } | { kind = "tool", id, cost, how } },
--   cost, crafts, learn, learnN, from, to, src = { [objet] = d'où il vient }, makes = { [objet] = recette },
--   blocked = rang interdit par ton niveau, unpriced = recettes sans prix, gap = compétence sans recette }
local function build(self, line, rank, max, to, rare)
  rank = math.max(1, rank)
  local res = { steps = {}, cost = 0, crafts = 0, learn = 0, learnN = 0, from = rank, to = to, unpriced = 0, line = line, src = {}, makes = {}, unit = {}, choice = {} }
  local ranks, blocked = ranksFor(line, max, to)
  if blocked then res.blocked = blocked; to = math.max(rank, math.min(to, blocked.at)); res.to = to end
  local prep = ns.PlanPrep()
  local book, known, mine = self:RecipeBook(line), {}, self:MyProfessionRanks()
  local prof = ns.RecipeLineName(line)
  local spec = self:ProfessionSpec(prof)
  local own = self:PlanMode() == "own"
  -- Une unité, au moins cher : l'acheter, la fabriquer avec ce métier, ou la récolter
  local makes, unit, src = res.makes, res.unit, res.src
  for _, e in ipairs(book) do
    known[e] = self:RecipeKnown(e, mine)
    if e.item and not COOLDOWN[e.spell] and not ns.SKINNED_LEATHER[e.item] and #e.reag > 0 and (known[e] or (e.r and e.r.src:find("t", 1, true))) and not makes[e.item]
      and ns.RecipeNeeds(e.spell) ~= "rare" then makes[e.item] = e end
  end
  -- Ton minage fond les lingots des autres métiers ; en récoltant, il monte avec le reste
  if line ~= MINING and mine[MINING] then
    for _, e in ipairs(self:RecipeBook(MINING)) do
      if e.item and #e.reag > 0 and not makes[e.item] and ns.RecipeNeeds(e.spell) ~= "rare" and (own or (e.skill or 0) <= mine[MINING]) then makes[e.item] = e end
    end
  end
  local price
  -- prix des composants d'une recette, et ce qu'ils pèsent dans le choix
  local function sumOf(e, deep)
    local c, w = 0, 0
    for i = 1, #e.reag, 2 do
      local uc, uw = price(e.reag[i], deep)
      if not uc then return nil end
      c, w = c + uc * e.reag[i + 1], w + uw * e.reag[i + 1]
    end
    return c, w
  end
  function price(id, deep)
    local u = unit[id]
    if u ~= nil then if u then return u[1], u[2] end return nil end
    local best = self:ItemCost(id)
    local c, w, how = best.unit, best.unit, best.src
    if own and gathered(id) and mine[gathered(id)] then
      c, w, how = 0, math.max(EFFORT_MIN, (best.unit or 0) * EFFORT), "gather"
    end
    -- Un composant que ton métier fabrique : au moins cher, ou comme tu l'as choisi (acheter tout fait, fabriquer)
    local e = makes[id]
    if e and deep < 3 and (e.line ~= line or (e.skill or 0) <= to) then
      local sc, sw = sumOf(e, deep + 1)
      local m = math.max(1, e.made)
      local want = prep[id]
      if sc and want ~= "buy" and (want == "craft" or not w or sw / m < w) then c, w, how = sc / m, sw / m, "made" end
      if sc then res.choice[id] = { craft = sc / m, buy = best.unit, made = how == "made", want = want } end
    end
    unit[id] = c and { c, w } or false
    src[id] = how
    return c, w
  end
  -- Recettes candidates : coût d'une fabrication, revente au marchand déduite ; sans celles que tu as écartées
  local pool, ignored = {}, ns.PlanIgnored()
  for _, e in ipairs(book) do
    local at = math.max(rank, FIRST[e.spell] and 1 or e.skill or 0)
    local station = ns.RecipeNeeds(e.spell)
    -- Atelier de campement : tu peux le poser, ou l'acheter à l'hôtel des ventes à cette compétence (le plan l'achète une fois)
    local camp = station == "rare" and ns.RecipeStation(e.spell)
    local campOK = camp and (ns.HasStation(camp) or (camp[3] <= at and price(camp[2], 0) ~= nil))
    if #e.reag > 0 and (e.gr or 0) > at and at < to and not COOLDOWN[e.spell] and (rare or station ~= "rare" or campOK) and not ignored[e.spell] then
      local learn, how = 0, nil
      if not known[e] then learn, how = learnCost(e) end
      local req = learn and self:RecipeSpec(e.spell, prof)
      if learn and not (req and req ~= spec) then
        local mats, weight = sumOf(e, 0)
        if mats then
          local sell = (e.item and self:VendorSellPrice(e.item) or 0) * math.max(1, e.made)
          local net, hard = math.max(0, mats - sell), math.max(0, weight - sell)
          local x = { e = e, learn = learn, how = how, net = net, at = at, best = math.huge, from = at, sum = { [at] = 0 }, station = station }
          for s = at, math.min(e.gr, to) - 1 do x.sum[s + 1] = x.sum[s] + hard / ns.SkillUpChance(e, s) end
          pool[#pool + 1] = x
        else res.unpriced = res.unpriced + 1 end
      end
    end
  end
  table.sort(pool, function(a, b) return a.e.spell < b.e.spell end)
  -- Chemin le moins cher, point par point ; changer de recette coûte un peu, pour ne pas en changer à chaque point
  local dp, back = { [rank] = 0 }, {}
  for s = rank, to - 1 do
    for _, x in ipairs(pool) do
      if x.sum[s] and x.sum[s + 1] then
        if dp[s] and dp[s] - x.sum[s] < x.best then x.best, x.from = dp[s] - x.sum[s], s end
        local c = x.best + x.sum[s + 1] + x.learn + 2 * s
        if c < (dp[s + 1] or math.huge) then dp[s + 1] = c; back[s + 1] = { x = x, from = x.from } end
      end
    end
    if not dp[s + 1] then res.gap = s; break end -- (aucune recette avec un prix : le plan s'arrête là)
  end
  local last = res.gap or to
  res.to = last
  local steps, s = {}, last
  while s > rank do local b = back[s]; table.insert(steps, 1, { x = b.x, from = b.from, to = s }); s = b.from end
  -- Marge « 9 fois sur 10 » sur tout le plan, partagée entre les étapes selon leur part de hasard
  local totalV, margin = 0, 0
  for _, st in ipairs(steps) do local _, v = ns.SkillUpCrafts(st.x.e, st.from, st.to); totalV = totalV + v end
  if totalV > 0 and ns.PlanMarginOn() then margin = Z90 * math.sqrt(totalV) end
  -- Étapes, avec les rangs et les outils à leur place ; ce qu'une étape fabrique sert aux suivantes
  local stock, learned, tools, k = {}, {}, {}, 1
  local function rankStep(upTo)
    while ranks[k] and ranks[k] ~= blocked and ranks[k].at <= upTo do
      local r = ranks[k]
      res.steps[#res.steps + 1] = { kind = "rank", rank = r.rank, from = r.from, at = r.at, cap = r.cap, cost = r.cost, level = r.level, quest = r.quest, book = r.book }
      res.cost, res.learn = res.cost + r.cost, res.learn + r.cost
      k = k + 1
    end
  end
  local function matsOf(st, e, n)
    for i = 1, #e.reag, 2 do
      local id, need = e.reag[i], e.reag[i + 1] * n
      local have = math.min(stock[id] or 0, need)
      local u = unit[id] and unit[id][1] or 0
      if have > 0 then
        stock[id] = stock[id] - have
        st.cost = math.max(0, st.cost - have * (u - (self:VendorSellPrice(id) or 0)))
      end
      st.mats[#st.mats + 1] = { id = id, n = need, own = have, unit = u, src = src[id] }
    end
  end
  local function tool(e, at)
    local where, list = ns.RecipeNeeds(e.spell)
    local camp = where == "rare" and ns.RecipeStation(e.spell)
    if camp and not tools["camp:" .. camp[1]] and not ns.HasStation(camp) then
      tools["camp:" .. camp[1]] = true
      local c = price(camp[2], 0)
      res.steps[#res.steps + 1] = { kind = "tool", id = camp[2], from = at, cost = c or 0, how = src[camp[2]], unknown = not c, camp = true }
      res.cost = res.cost + (c or 0)
    end
    for _, id in ipairs(list) do
      local r = RODRANK[id]
      local got = tools[r and "rod" or id]
      if not got and (stock[id] or 0) > 0 then got = r or true; tools[r and "rod" or id] = got end -- (une étape l'a fabriqué)
      if not (got and (not r or got >= r)) and not ns.HasTool(id) then
        tools[r and "rod" or id] = r or true
        local c = price(id, 0)
        local m = src[id] == "made" and makes[id]
        local st
        if m and (m.skill or 0) <= at then
          st = { kind = "craft", tool = true, e = m, from = at, to = at, n = 1, cost = c or 0, mats = {}, learn = 0, at = ns.RecipeNeeds(m.spell) }
          matsOf(st, m, 1)
        else st = { kind = "tool", id = id, from = at, cost = c or 0, how = src[id], unknown = not c } end
        res.steps[#res.steps + 1] = st
        res.cost = res.cost + st.cost
      end
    end
  end
  local function craft(x, from, upTo)
    tool(x.e, from)
    local avg, v = ns.SkillUpCrafts(x.e, from, upTo)
    local extra = margin > 0 and margin * v / totalV or 0
    local n = math.ceil(avg + extra - 0.001)
    local st = { kind = "craft", e = x.e, from = from, to = upTo, n = n, avg = math.ceil(avg - 0.001), extra = extra, cost = n * x.net, mats = {}, learn = 0, how = x.how, at = x.station,
      camp = x.station == "rare" and ns.RecipeStation(x.e.spell) or nil }
    if not known[x.e] and not learned[x.e] then
      learned[x.e] = true
      st.learn = x.learn; res.learn = res.learn + x.learn
      if x.how then res.learnN, st.new = res.learnN + 1, true end
    end
    matsOf(st, x.e, n)
    if x.e.item then stock[x.e.item] = (stock[x.e.item] or 0) + n * math.max(1, x.e.made) end
    res.steps[#res.steps + 1] = st
    res.cost, res.crafts, res.avg = res.cost + st.cost + st.learn, res.crafts + n, (res.avg or 0) + st.avg
  end
  if ranks[1] and ranks[1].rank == "Apprentice" then rankStep(1) end
  for _, st in ipairs(steps) do
    local from = st.from
    -- Un rang à apprendre au milieu d'une étape la coupe en deux
    while ranks[k] and ranks[k] ~= blocked and ranks[k].at >= from and ranks[k].at < st.to do
      local at = ranks[k].at
      if at > from then craft(st.x, from, at) end
      rankStep(at); from = at
    end
    craft(st.x, from, st.to)
  end
  -- Ce que tu as déjà (sacs, banque) ne compte pas dans le coût du plan (Réglages › Monter son métier)
  if ns:Confort("planOwnFree") ~= false then
    local list, _, saved = self:PlanShopping(res) -- (saved : ce que valent les composants déjà fabriqués)
    for _, m in ipairs(list) do saved = saved + math.min(m.have, m.need) * (m.unit or 0) end
    res.owned = saved
    res.cost = math.max(0, res.cost - saved)
  end
  return res
end

-- Recettes que tu as écartées du plan (clic droit sur la page) : le chemin passe par d'autres. Par personnage.
function ns.PlanIgnored()
  local c = ns.ConfortChar()
  c.planIgnore = type(c.planIgnore) == "table" and c.planIgnore or {}
  return c.planIgnore
end
function ns.PlanIgnore(spell, on) if spell then ns.PlanIgnored()[spell] = on and true or nil end end
-- Objectif de chaque métier, gardé par personnage : { [métier] = compétence visée }
function ns.PlanTargets()
  local c = ns.ConfortChar()
  c.planTo = type(c.planTo) == "table" and c.planTo or {}
  return c.planTo
end
function ns:SkillPlan(line, rank, max, to)
  local p = build(self, line, rank, max, to)
  if p.gap then -- (rien d'ordinaire n'avance plus : les ateliers particuliers)
    local q = build(self, line, rank, max, to, true)
    if not q.gap or q.gap > p.gap then return q end
  end
  return p
end

-- Jusqu'où ce personnage peut aller aujourd'hui : les plafonds possibles au-dessus de sa compétence
function ns:SkillTargets(line, rank, max)
  local out = {}
  for _, cap in ipairs({ 75, 150, 225, 300 }) do if cap > rank and (cap >= max or cap == 300) then out[#out + 1] = cap end end
  return out
end

-- Tout le plan dans la liste de courses
function ns:SkillPlanToList(plan)
  local n = 0
  for _, st in ipairs(plan.steps) do if st.kind == "craft" then self:CraftListAdd(st.e.spell, st.n); n = n + 1 end end
  return n
end

-- Composants fabriqués : acheter tout fait ou fabriquer, par personnage ; nil : le moins cher
function ns.PlanPrep()
  local c = ns.ConfortChar()
  c.planPrep = type(c.planPrep) == "table" and c.planPrep or {}
  return c.planPrep
end
-- Ce que tu as d'un composant pour le plan : ce personnage (sacs, banque) et, au choix, tes autres personnages
-- (Réglages › Monter son métier) ; 2e valeur : la part de tes autres personnages
function ns:PlanOwned(id)
  local mine, others = self:OwnedCount(id), 0
  if self:Confort("planAlts") ~= false then
    for _, c in ipairs(self.ItemCounts and self:ItemCounts(id) or {}) do
      if c.who ~= ns.charKey then others = others + (c.bags or 0) + (c.bank or 0) end
    end
  end
  return mine + others, others
end
-- Ce qu'il faut réunir pour tout le plan : { { id, need, have, others, miss, unit, src } }, coût de ce qui manque,
-- valeur des composants fabriqués que tu as déjà et qui servent. Ce que
-- ton métier fabrique lui-même est compté par ses matières. rank (plan suivi) : seulement ce qui reste à partir de ta
-- compétence d'aujourd'hui ; les étapes finies ou passées à la main ne comptent plus.
function ns:PlanShopping(plan, rank)
  local need, order, cost = {}, {}, 0
  local pool, saved = {}, 0 -- (composants déjà fabriqués : chacun ne sert qu'une fois, toutes étapes comprises)
  local function add(id, n, deep)
    local e = plan.src[id] == "made" and plan.makes[id]
    if e and deep < 4 then
      pool[id] = pool[id] or self:PlanOwned(id)
      local use = math.min(pool[id], n)
      pool[id], n = pool[id] - use, n - use
      saved = saved + use * (plan.unit[id] and plan.unit[id][1] or 0)
      if n <= 0 then return end
      local times = math.ceil(n / math.max(1, e.made))
      for i = 1, #e.reag, 2 do add(e.reag[i], e.reag[i + 1] * times, deep + 1) end
      return
    end
    if not need[id] then need[id] = 0; order[#order + 1] = id end
    need[id] = need[id] + n
  end
  for i, st in ipairs(plan.steps) do
    local skip = rank and type(plan.skip) == "table" and plan.skip[i]
    if st.kind == "craft" and not skip then
      local part = 1
      if rank and not st.tool then
        if rank >= st.to then part = 0
        elseif rank > st.from and (st.n or 0) > 0 then
          local avg, v = ns.SkillUpCrafts(st.e, rank, st.to)
          local _, full = ns.SkillUpCrafts(st.e, st.from, st.to)
          part = math.min(1, math.max(1, math.ceil(avg + (st.extra or 0) * (full > 0 and v / full or 0) - 0.001)) / st.n)
        end
      elseif rank and st.tool and ns.HasTool(st.e.item) then part = 0 end
      if part >= 1 then for _, m in ipairs(st.mats) do if m.n > m.own then add(m.id, m.n - m.own, 0) end end
      elseif part > 0 then for _, m in ipairs(st.mats) do add(m.id, math.ceil(m.n * part - 0.001), 0) end end
    end
    if st.kind == "tool" and not skip and not (rank and ns.HasTool(st.id)) then add(st.id, 1, 9) end
  end
  local out = {}
  for _, id in ipairs(order) do
    local have, others = self:PlanOwned(id)
    local u = plan.unit[id]
    local m = { id = id, need = need[id], have = have, others = others, miss = math.max(0, need[id] - have), unit = u and u[1] or nil, src = plan.src[id] }
    -- (24/12/2026) acheter beaucoup coûte plus que tant de fois le premier prix : quand les offres de l'objet ont été
    -- lues, la quantité est comptée palier par palier ; m.rising : plus cher en quantité, m.thin : pas assez en vente
    m.cost = m.miss * (m.unit or 0)
    if m.miss > 1 and m.src == "ah" and m.unit and self.AHQuantityCost then
      local x = self:ItemCost(id)
      local total, thin = self:AHQuantityCost(id, m.miss, m.unit, x.vendor and not x.limited and x.vendor or nil)
      if total and total > m.cost + 0.5 then m.cost, m.rising = total, true end
      if total and thin then m.thin = true end
    end
    cost = cost + m.cost
    out[#out + 1] = m
  end
  return out, cost, saved
end

---------------------------------------------------------------------------
-- Les métiers de récolte : ce qui donne encore des points, et où
---------------------------------------------------------------------------
-- Compétence pour dépecer une bête de ce niveau (wow-professions.com/forever, lu le 11/12/2026)
function ns.SkinSkill(level) return level <= 10 and 1 or level < 20 and (level - 10) * 10 or level * 5 end
-- L'inverse : le niveau de bête le plus haut que tu peux dépecer avec cette compétence
function ns.SkinLevel(skill)
  skill = skill or 0
  if skill >= 100 then return math.floor(skill / 5) end
  return math.min(19, 10 + math.floor(skill / 10))
end
-- Ce que ta compétence de récolte permet aujourd'hui, en une phrase ; nil : rien à dire (pas un métier de récolte, pas appris)
function ns.GatherReach(line, rank)
  if not rank or rank < 1 then return nil end
  if line == SKINNING then
    return ns.FrEn("Tu peux dépecer les bêtes jusqu'au niveau " .. ns.SkinLevel(rank) .. ".", "You can skin beasts up to level " .. ns.SkinLevel(rank) .. ".")
  end
  if line ~= MINING and line ~= 182 then return nil end
  local top, nxt
  for _, n in ipairs(ns.NODES or {}) do
    if n[1] == line then
      if n[2] <= rank and (not top or n[2] >= top[2]) then top = n end
      if n[2] > rank and (not nxt or n[2] < nxt[2]) then nxt = n end
    end
  end
  if not top then return nil end
  local verb = line == MINING and { "Tu peux miner jusqu'à : ", "You can mine up to: " } or { "Tu peux cueillir jusqu'à : ", "You can pick up to: " }
  return ns.FrEn(verb[1] .. top[5], verb[2] .. top[4]) .. (nxt and ns.FrEn(" · ensuite " .. nxt[5] .. " à " .. nxt[2] .. ".", " · next " .. nxt[4] .. " at " .. nxt[2] .. ".") or ".")
end
-- Zones de départ et des premiers niveaux du camp d'en face
local ENEMY = { A = { [1411] = 1, [1412] = 1, [1420] = 1, [1421] = 1, [1413] = 1, [1454] = 1, [1456] = 1, [1458] = 1 },
  H = { [1426] = 1, [1429] = 1, [1438] = 1, [1432] = 1, [1436] = 1, [1439] = 1, [1433] = 1, [1453] = 1, [1455] = 1, [1457] = 1 } }
local function zoneOk(map, strict)
  if (ENEMY[mySide() or ""] or {})[map] then return false end
  local lo = ns.ZoneLevels and ns.ZoneLevels(map)
  return not strict or not lo or lo <= myLevel() + 2
end
local function zoneSize(map)
  local w, h = ask(C_Map and C_Map.GetMapWorldSize, map)
  if num(w) and num(h) and w > 0 and h > 0 then return math.sqrt(w * h) end
  return 4000
end
local function giving(skill, at) -- ce que rapporte encore un filon : orange, jaune, vert, gris
  local d = at - skill
  return d < 0 and 0 or d < 25 and 1 or d < 50 and 0.75 or d < 100 and 0.25 or 0
end
-- herbes et filons : les zones qui en ont le plus, et ce qu'on y ramasse
local function nodeStep(line, from, to)
  local mid, zones = (from + to) / 2, {}
  for _, strict in ipairs({ true, false }) do
    for map, l in pairs(ns.NODE_SPOTS or {}) do
      if zoneOk(map, strict) then
        local z = { map = map, score = 0, n = 0, nodes = {} }
        for i in pairs(l) do
          local n = ns.NODES[i]
          local w = n[1] == line and n[2] <= from and giving(n[2], mid) or 0
          if w > 0 then
            local c = #ns.NodePoints(map, i)
            z.score, z.n = z.score + c * w, z.n + c
            z.nodes[#z.nodes + 1] = { i = i, v = c * w }
          end
        end
        z.score = z.score / zoneSize(map)
        if z.n >= 8 then zones[#zones + 1] = z end
      end
    end
    if #zones > 0 then break end
  end
  table.sort(zones, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.map < b.map end)
  local top = zones[1]
  if not top then return nil end
  table.sort(top.nodes, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.i > b.i end)
  local nodes = {}
  for k = 1, math.min(3, #top.nodes) do nodes[k] = top.nodes[k].i end
  return { kind = "gather", from = from, to = to, zones = { zones[1], zones[2], zones[3] }, nodes = nodes }
end
-- bêtes à dépecer : les plus hautes que ta compétence permet
local function skinStep(from, to)
  local best, score
  for _, strict in ipairs({ true, false }) do
    for _, s in ipairs(ns.PLAN_SKIN or {}) do
      if forMe(s[1]) and (not strict or s[2] <= myLevel() + 3) and ns.SkinSkill(s[2]) <= from then
        local v = math.min(ns.SkinSkill(s[3]), from + 5)
        if not score or v > score then best, score = s, v end
      end
    end
    if best then break end
  end
  return best and { kind = "gather", from = from, to = to, beast = { lo = best[2], hi = best[3], map = best[4], x = best[5], y = best[6], name = ns.FrEn(best[8], best[7]) }, zones = { { map = best[4] } } } or nil
end
-- eaux où ta compétence suffit, un petit appât (+25) aidant
local function fishStep(from, to)
  local zones, top = {}, nil
  for map, need in pairs(ns.FISH_NEED or {}) do
    if need - 25 <= from and zoneOk(map, true) and (not top or need >= top) then
      if need ~= top then zones, top = {}, need end
      zones[#zones + 1] = { map = map, lo = ns.ZoneLevels and ns.ZoneLevels(map) or 0 }
    end
  end
  table.sort(zones, function(a, b) if a.lo ~= b.lo then return a.lo < b.lo end return a.map < b.map end)
  return top and { kind = "gather", from = from, to = to, water = top, zones = { zones[1], zones[2], zones[3] } } or nil
end
---------------------------------------------------------------------------
-- Crochetage des voleurs : une compétence, pas un métier pour le jeu (fenêtre Compétences). Où monter : faits relevés dans
-- le guide de récolte de OneForAll (Data/GatheringGuide.lua, GPL-3, d'après les guides Forever de wow-professions.com) ;
-- textes à nous. Ta compétence ne dépasse pas 5 fois ton niveau.
---------------------------------------------------------------------------
ns.LOCKPICK = 633
ns.LOCKPICK_ICON = "Interface\\Icons\\Spell_Nature_MoonKey"
-- { de, à, { cartes }, { texte fr, texte en } }
ns.LOCKPICK_STEPS = {
  { 1, 100, { 1413, 1433 }, { "Les coffres du navire pirate près de Cabestan : ils reviennent en quelques secondes. Celui du fond fait venir un ennemi solide.",
    "The strongboxes on the pirate ship near Ratchet come back within seconds. The one at the bottom brings a strong enemy." } },
  { 100, 150, { 1440 }, { "Les cantines du rivage de Zoram : celles de la plage d'abord, celles dans l'eau à partir de 110.",
    "The footlockers of Zoram Strand: those on the beach first, those in the water from 110." } },
  { 150, 225, { 1418 }, { "Les cantines de la forteresse d'Angor : l'étage d'abord, le bas à partir de 175.",
    "The footlockers of Angor Fortress: upstairs first, downstairs from 175." } },
  { 225, 300, { 1427, 1446 }, { "Les cantines de la fosse aux scories (gorge des Vents brûlants), ou celles de la crique des pirates de Tanaris.",
    "The footlockers of the Slag Pit (Searing Gorge), or those of the pirate cove in Tanaris." } },
}
-- Ta compétence de crochetage et son plafond ; nil : pas un voleur
function ns.LockpickSkill()
  local _, class = ask(UnitClass, "player")
  if class ~= "ROGUE" then return nil end
  for _, s in ipairs(ns.SkillLines and ns.SkillLines() or {}) do
    if not s.header and (s.name == "Crochetage" or s.name == "Lockpicking") then return s.rank, s.max end
  end
  return 0, 0
end
-- Jusqu'où ton niveau te laisse monter
function ns.LockpickCap() return math.min(300, myLevel() * 5) end

-- Le plan d'un métier de récolte, étapes et rangs : même forme que SkillPlan
function ns:GatherPlan(line, rank, max, to)
  rank = math.max(1, rank)
  local res = { steps = {}, cost = 0, crafts = 0, learn = 0, learnN = 0, from = rank, to = to, unpriced = 0, line = line, gather = true, src = {}, makes = {}, unit = {} }
  local ranks, blocked = ranksFor(line, max, to)
  if blocked then res.blocked = blocked; to = math.max(rank, math.min(to, blocked.at)); res.to = to end
  local k = 1
  local function rankStep(upTo)
    while ranks[k] and ranks[k] ~= blocked and ranks[k].at <= upTo do
      local r = ranks[k]
      res.steps[#res.steps + 1] = { kind = "rank", rank = r.rank, from = r.from, at = r.at, cap = r.cap, cost = r.cost, level = r.level, quest = r.quest, book = r.book }
      res.cost, res.learn = res.cost + r.cost, res.learn + r.cost
      k = k + 1
    end
  end
  if ranks[1] and ranks[1].rank == "Apprentice" then rankStep(1) end
  local s = rank
  while s < to do
    local e = math.min(to, (math.floor(s / 25) + 1) * 25)
    local st
    if line == SKINNING then st = skinStep(s, e) elseif line == FISHING then st = fishStep(s, e) else st = nodeStep(line, s, e) end
    local last = res.steps[#res.steps]
    local same = st and last and last.kind == "gather" and last.zones[1].map == st.zones[1].map and last.water == st.water
      and (last.beast and last.beast.name) == (st.beast and st.beast.name) and (last.nodes and last.nodes[1]) == (st.nodes and st.nodes[1])
    if same then last.to = e elseif st then res.steps[#res.steps + 1] = st elseif not res.gap then res.gap = s end
    rankStep(e < to and e or to - 1)
    s = e
  end
  return res
end
-- Le plan qui convient au métier et à ta façon de faire
function ns:ProfessionPath(line, rank, max, to)
  if ns.GATHERING[line] or (line == MINING and self:PlanMode() == "own") then return self:GatherPlan(line, rank, max, to) end
  local p = self:SkillPlan(line, rank, max, to)
  if line == MINING and p.gap then -- (la fonte ne suffit pas : le reste se gagne au filon)
    local g, has = self:GatherPlan(line, p.gap, max, to), {}
    for _, st in ipairs(p.steps) do if st.kind == "rank" then has[st.cap] = true end end
    for _, st in ipairs(g.steps) do
      if not (st.kind == "rank" and has[st.cap]) then p.steps[#p.steps + 1] = st; p.cost, p.learn = p.cost + (st.cost or 0), p.learn + (st.cost or 0) end
    end
    p.to, p.gap, p.blocked, p.gatherFrom = g.to, g.gap, g.blocked, p.gap
  end
  return p
end

---------------------------------------------------------------------------
-- Plan suivi à l'écran : gardé tel quel, pour que tes achats servent vraiment. Les recettes y sont notées par leur sort.
---------------------------------------------------------------------------
local KEEP = { "kind", "from", "to", "n", "avg", "extra", "cost", "learn", "how", "at", "tool", "new", "rank", "cap", "level", "quest", "book", "id", "unknown" }
function ns.PlanFreeze(plan, to, mode)
  local p = { line = plan.line, to = to, mode = mode, start = plan.from, cost = plan.cost, steps = {}, src = {}, unit = {}, makes = {} }
  for i, st in ipairs(plan.steps) do
    if st.kind ~= "gather" then -- (la récolte se choisit sur le moment)
      local o = {}
      for _, k in ipairs(KEEP) do o[k] = st[k] end
      if st.e then o.spell = st.e.spell end
      if st.kind == "tool" then o.camp = st.camp end -- (atelier de campement ; celui d'une fabrication est relu par PlanThaw)
      if st.mats then
        o.mats = {}
        for k, m in ipairs(st.mats) do
          o.mats[k] = { m.id, m.n, m.own }
          p.src[m.id], p.unit[m.id] = m.src, math.floor(m.unit + 0.5)
        end
      end
      p.steps[#p.steps + 1] = o
    end
  end
  -- Composants que ton métier fabrique : leur recette, et d'où viennent leurs matières
  local function deep(id, d)
    local e = d < 5 and plan.src[id] == "made" and plan.makes[id]
    if not e then return end
    p.makes[id] = e.spell
    for i = 1, #e.reag, 2 do
      local r = e.reag[i]
      p.src[r] = plan.src[r]
      if plan.unit[r] then p.unit[r] = math.floor(plan.unit[r][1] + 0.5) end
      deep(r, d + 1)
    end
  end
  local ids = {}
  for id in pairs(p.src) do ids[#ids + 1] = id end
  for _, id in ipairs(ids) do deep(id, 0) end
  p.gap = plan.gap
  return p
end
-- Le même plan, prêt pour la page ; nil si une recette n'existe plus
function ns.PlanThaw(p)
  local plan = { line = p.line, from = p.start, to = p.to, steps = {}, src = p.src, unit = {}, makes = {}, cost = p.cost, crafts = 0, learn = 0, learnN = 0, unpriced = 0, gap = p.gap, kept = true, skip = p.skip }
  for id, u in pairs(p.unit) do plan.unit[id] = { u, u } end
  for id, s in pairs(p.makes) do plan.makes[id] = ns:RecipeBySpell(s) end
  for _, o in ipairs(p.steps) do
    local st = {}
    for _, k in ipairs(KEEP) do st[k] = o[k] end
    st.camp = o.camp
    if o.spell then
      if o.at == "rare" and not o.tool then st.camp = ns.RecipeStation(o.spell) end
      st.e = ns:RecipeBySpell(o.spell)
      if not st.e then return nil end
      st.mats = {}
      for k, m in ipairs(o.mats or {}) do st.mats[k] = { id = m[1], n = m[2], own = m[3], unit = p.unit[m[1]] or 0, src = p.src[m[1]] } end
      plan.crafts = plan.crafts + (o.n or 0)
    end
    plan.learn = plan.learn + (o.learn or 0) + (o.kind == "rank" and o.cost or 0)
    plan.steps[#plan.steps + 1] = st
  end
  return plan
end
