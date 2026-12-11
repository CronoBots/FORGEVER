local _, ns = ...

-- Monter son métier au moindre coût : de ta compétence d'aujourd'hui jusqu'à celle que tu vises, quoi fabriquer, combien de
-- fois, et ce que ça te coûte avec les prix de ton royaume.
--   * chance de gagner un point : 100 % tant que la recette est orange, puis (gris − compétence) ÷ (gris − jaune). Formule
--     relevée par les joueurs (givuppejo.pages.dev et metabot.gg, calculateur Forever, lus le 11/12/2026) ; paliers : table
--     SkillLineAbility du client Forever (RecipeDetailsData.lua) ;
--   * prix : hôtel des ventes lu par toi ou ta guilde, marchands (Crafting.lua) ; un composant que ton métier fabrique compte
--     au prix de ses matières quand c'est moins cher ;
--   * ce que tu fabriques se revend au moins au marchand : ce prix-là est déduit, jamais un bénéfice espéré à l'HV ;
--   * recette à apprendre : son coût est compté une fois (maître, marchand ou hôtel des ventes).
local CAP = { Journeyman = 150, Expert = 225, Artisan = 300 }
local COOLDOWN = { [17187] = true, [11479] = true, [11480] = true, [17559] = true, [17560] = true, [17561] = true, [17562] = true, [17563] = true,
  [17564] = true, [17565] = true, [17566] = true, [18560] = true, [19566] = true } -- (une fois par jour ou plus : on ne monte pas avec)
ns.GATHERING = { [182] = true, [393] = true, [356] = true }

-- Chance de gagner un point à cette compétence (0 à 1)
function ns.SkillUpChance(e, s)
  if not e.gr or e.gr <= 0 or s < (e.skill or 0) or s >= e.gr then return 0 end
  if s < e.y or e.gr <= e.y then return 1 end
  return (e.gr - s) / (e.gr - e.y)
end

-- Ce que coûte d'apprendre une recette que tu n'as pas : prix, où ; nil si rien ne la vend
local function learnCost(e)
  local r = e.r or {}
  local lvl = UnitLevel("player") or 1
  if (r.level or 0) > lvl or not ns:RecipeOpen(r) then return nil end
  local _, repOk = ns:RecipeRep(r)
  if repOk == false then return nil end
  if r.src == "" and (e.skill or 0) <= 1 then return 0 end -- (sue dès le premier jour, avec le métier)
  local cost, how
  if r.src:find("t", 1, true) and not ns:TrainerBlocked()[e.spell] then cost, how = r.cost or 0, "t" end
  if r.teach then
    local v, a = r.src:find("v", 1, true) and ns:BookPrice(r.teach) or nil, ns:AHPrice(r.teach)
    if v and (not cost or v < cost) then cost, how = v, "v" end
    if a and (not cost or a < cost) then cost, how = a, "ah" end
  end
  return cost, how
end

-- Rangs du métier encore à apprendre jusqu'à « to » : { at (compétence), cap, rank, cost, level, quest } ; 2e valeur : le
-- rang que ton niveau interdit encore
local function ranksFor(line, max, to)
  local out, fac, lvl = {}, UnitFactionGroup and UnitFactionGroup("player"), UnitLevel("player") or 1
  fac = fac == "Alliance" and "A" or fac == "Horde" and "H" or nil
  for _, r in ipairs(ns.ProfessionRecipes(line)) do
    local cap = r.rank and CAP[r.rank]
    if cap and cap > max and cap - 75 < to and (not r.side or not fac or r.side == fac) then
      out[#out + 1] = { at = cap - 75, from = r.skill, cap = cap, rank = r.rank, cost = r.cost or 0, level = r.level or 0, quest = not r.src:find("t", 1, true), spell = r.spell }
    end
  end
  table.sort(out, function(a, b) return a.cap < b.cap end)
  for i, r in ipairs(out) do if r.level > lvl then return out, r, i end end
  return out
end

-- Le plan. line : métier ; rank, max : ta compétence et son plafond ; to : jusqu'où
-- { steps = { { kind = "craft", e, from, to, n, cost, mats, learn, how } | { kind = "rank", … } }, cost, crafts, learn, learnN,
--   from, to, blocked = rang interdit par ton niveau, unpriced = recettes sans prix, gap = compétence sans recette }
function ns:SkillPlan(line, rank, max, to)
  local res = { steps = {}, cost = 0, crafts = 0, learn = 0, learnN = 0, from = rank, to = to, unpriced = 0 }
  local ranks, blocked = ranksFor(line, max, to)
  if blocked then res.blocked = blocked; to = math.min(to, blocked.at); res.to = to end
  local book, known, mine = self:RecipeBook(line), {}, self:MyProfessionRanks()
  local prof = ns.RecipeLineName(line)
  local spec = self:ProfessionSpec(prof)
  -- Prix d'une unité : le moins cher entre l'acheter et la fabriquer avec ce métier
  local makes, unit = {}, {}
  for _, e in ipairs(book) do
    known[e] = self:RecipeKnown(e, mine)
    if e.item and not COOLDOWN[e.spell] and #e.reag > 0 and (known[e] or (e.r and e.r.src:find("t", 1, true))) and not makes[e.item] then makes[e.item] = e end
  end
  local function price(id, deep)
    if unit[id] ~= nil then return unit[id] or nil end
    local best = self:ItemCost(id).unit
    local e = makes[id]
    if e and deep < 3 and (e.skill or 0) <= to then
      local sum = 0
      for i = 1, #e.reag, 2 do
        local u = price(e.reag[i], deep + 1)
        if not u then sum = nil break end
        sum = sum + u * e.reag[i + 1]
      end
      if sum and (not best or sum / math.max(1, e.made) < best) then best = sum / math.max(1, e.made) end
    end
    unit[id] = best or false
    return best
  end
  -- Recettes candidates : coût d'une fabrication, revente au marchand déduite
  local pool = {}
  for _, e in ipairs(book) do
    local at = math.max(rank, e.skill or 0)
    if #e.reag > 0 and (e.gr or 0) > at and at < to and not COOLDOWN[e.spell] then
      local learn, how = 0, nil
      if not known[e] then learn, how = learnCost(e) end
      local req = learn and self:RecipeSpec(e.spell, prof)
      if learn and not (req and req ~= spec) then
        local mats = 0
        for i = 1, #e.reag, 2 do
          local u = price(e.reag[i], 0)
          if not u then mats = nil break end
          mats = mats + u * e.reag[i + 1]
        end
        if mats then
          local sell = e.item and self:VendorSellPrice(e.item) or 0
          local net = math.max(0, mats - sell * math.max(1, e.made))
          local x = { e = e, learn = learn, how = how, mats = mats, net = net, at = at, best = math.huge, from = at, sum = { [at] = 0 } }
          for s = at, math.min(e.gr, to) - 1 do x.sum[s + 1] = x.sum[s] + net / ns.SkillUpChance(e, s) end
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
  -- Étapes, avec les rangs à leur place ; ce qu'une étape fabrique sert aux suivantes
  local stock, learned, k = {}, {}, 1
  local function rankStep(upTo)
    while ranks[k] and ranks[k] ~= blocked and ranks[k].at <= upTo do
      local r = ranks[k]
      res.steps[#res.steps + 1] = { kind = "rank", rank = r.rank, from = r.from, at = r.at, cap = r.cap, cost = r.cost, level = r.level, quest = r.quest }
      res.cost, res.learn = res.cost + r.cost, res.learn + r.cost
      k = k + 1
    end
  end
  local function craft(x, from, upTo)
    local n = 0
    for q = from, upTo - 1 do n = n + 1 / ns.SkillUpChance(x.e, q) end
    n = math.ceil(n - 0.001)
    local st = { kind = "craft", e = x.e, from = from, to = upTo, n = n, cost = n * x.net, mats = {}, learn = 0, how = x.how }
    if not known[x.e] and not learned[x.e] then
      learned[x.e] = true
      st.learn = x.learn; res.learn = res.learn + x.learn
      if x.how then res.learnN, st.new = res.learnN + 1, true end
    end
    for i = 1, #x.e.reag, 2 do
      local id, need = x.e.reag[i], x.e.reag[i + 1] * n
      local have = math.min(stock[id] or 0, need)
      if have > 0 then
        stock[id] = stock[id] - have
        st.cost = math.max(0, st.cost - have * ((unit[id] or 0) - (self:VendorSellPrice(id) or 0)))
      end
      st.mats[#st.mats + 1] = { id = id, n = need, own = have, unit = unit[id] or 0, made = makes[id] ~= nil }
    end
    if x.e.item then stock[x.e.item] = (stock[x.e.item] or 0) + n * math.max(1, x.e.made) end
    res.steps[#res.steps + 1] = st
    res.cost, res.crafts = res.cost + st.cost + st.learn, res.crafts + n
  end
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
  return res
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
