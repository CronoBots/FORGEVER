local ADDON, ns = ...

-- Planificateur de talents : les arbres de ta classe lus dans le jeu, un plan de points par personnage
-- (clic : +1, clic droit : -1), avec les règles du jeu : 5 points par palier dans l'arbre, prérequis au rang
-- maximum, total = niveau - 9. Indique le prochain point à mettre et ce qui reste à placer.

-- Arbres : { { name, icon, spent, talents = { { tab, index, name, icon, tier, column, rank, max, prereq = {tier, column} } } } }
function ns:TalentTrees()
  local trees = {}
  if not (GetNumTalentTabs and GetNumTalents and GetTalentInfo) then return trees end
  for tab = 1, GetNumTalentTabs() or 0 do
    local info = { pcall(GetTalentTabInfo, tab) }
    local name, icon, spent
    if info[1] then
      -- Classique : nom, icône, points, fond ; moderne : id, nom, description, icône, points…
      if type(info[2]) == "number" then name, icon, spent = info[3], info[5], info[6]
      else name, icon, spent = info[2], info[3], info[4] end
    end
    local t = { tab = tab, name = ns.isStr(name) and name or ("Arbre " .. tab), icon = icon, spent = tonumber(spent) or 0, talents = {} }
    for i = 1, GetNumTalents(tab) or 0 do
      local ok, tname, ticon, tier, column, rank, max = pcall(GetTalentInfo, tab, i)
      if ok and ns.isStr(tname) then
        local e = { tab = tab, index = i, name = tname, icon = ticon, tier = tier or 1, column = column or 1, rank = rank or 0, max = max or 1 }
        if GetTalentPrereqs then
          local okP, ptier, pcol = pcall(GetTalentPrereqs, tab, i)
          if okP and ptier then e.prereq = { tier = ptier, column = pcol } end
        end
        t.talents[#t.talents + 1] = e
      end
    end
    table.sort(t.talents, function(a, b) if a.tier ~= b.tier then return a.tier < b.tier end return a.column < b.column end)
    trees[#trees + 1] = t
  end
  return trees
end

function ns:TalentPlan()
  self.db.talentPlan = self.db.talentPlan or {}
  local k = ns.charKey or "?"
  self.db.talentPlan[k] = self.db.talentPlan[k] or {}
  return self.db.talentPlan[k]
end

local function key(e) return e.tab .. ":" .. e.index end
-- Rang prévu (jamais sous le rang déjà appris)
function ns:PlannedRank(e)
  local p = self:TalentPlan()[key(e)]
  return math.max(e.rank, p or 0)
end

function ns:TalentBudget()
  return math.max(0, (UnitLevel("player") or 1) - 9)
end

-- Points prévus dans un arbre sous un palier donné
local function plannedBelow(tree, tier)
  local n = 0
  for _, e in ipairs(tree.talents) do if e.tier < tier then n = n + ns:PlannedRank(e) end end
  return n
end

local function findAt(tree, tier, column)
  for _, e in ipairs(tree.talents) do if e.tier == tier and e.column == column then return e end end
end

function ns:PlannedTotal(trees)
  local n = 0
  for _, t in ipairs(trees) do for _, e in ipairs(t.talents) do n = n + self:PlannedRank(e) end end
  return n
end

-- Peut-on ajouter un point prévu ? (raison sinon)
function ns:CanPlanUp(trees, tree, e)
  local p = self:PlannedRank(e)
  if p >= e.max then return false, "rang maximum" end
  if self:PlannedTotal(trees) >= self:TalentBudget() then return false, "plus de points (niveau " .. (UnitLevel("player") or "?") .. ")" end
  if plannedBelow(tree, e.tier) < (e.tier - 1) * 5 then return false, ((e.tier - 1) * 5) .. " points requis plus haut dans l'arbre" end
  if e.prereq then
    local pre = findAt(tree, e.prereq.tier, e.prereq.column)
    if pre and self:PlannedRank(pre) < pre.max then return false, "requiert " .. pre.name .. " au maximum" end
  end
  return true
end

-- Peut-on retirer un point prévu ? (pas sous le rang appris, et sans casser les paliers ou prérequis au-dessus)
function ns:CanPlanDown(tree, e)
  local p = self:PlannedRank(e)
  if p <= e.rank then return false, "déjà appris" end
  for _, o in ipairs(tree.talents) do
    if o ~= e and self:PlannedRank(o) > 0 then
      if o.tier > e.tier and plannedBelow(tree, o.tier) - 1 < (o.tier - 1) * 5 then return false, "palier de " .. o.name end
      if o.prereq and o.prereq.tier == e.tier and o.prereq.column == e.column then return false, "prérequis de " .. o.name end
    end
  end
  return true
end

function ns:PlanTalent(tree, e, delta)
  local trees = self:TalentTrees()
  local plan = self:TalentPlan()
  -- Arbre frais (rangs à jour)
  for _, t in ipairs(trees) do if t.tab == tree.tab then tree = t end end
  for _, o in ipairs(tree.talents) do if o.index == e.index then e = o end end
  local ok, why
  if delta > 0 then ok, why = self:CanPlanUp(trees, tree, e) else ok, why = self:CanPlanDown(tree, e) end
  if not ok then ns.Print("Talent « " .. e.name .. " » : " .. why .. "."); return end
  plan[key(e)] = self:PlannedRank(e) + delta
end

-- Prochains points à mettre : talents prévus pas encore appris, dans l'ordre des paliers
function ns:TalentNext(trees)
  local out = {}
  for _, t in ipairs(trees) do
    for _, e in ipairs(t.talents) do
      local p = self:PlannedRank(e)
      if p > e.rank then out[#out + 1] = { tree = t, e = e, missing = p - e.rank } end
    end
  end
  table.sort(out, function(a, b)
    if a.e.tier ~= b.e.tier then return a.e.tier < b.e.tier end
    if a.tree.tab ~= b.tree.tab then return a.tree.tab < b.tree.tab end
    return a.e.column < b.e.column
  end)
  return out
end

function ns:CopyTalentsToPlan()
  local plan = self:TalentPlan()
  wipe(plan)
  for _, t in ipairs(self:TalentTrees()) do for _, e in ipairs(t.talents) do if e.rank > 0 then plan[key(e)] = e.rank end end end
end

function ns:ResetTalentPlan() wipe(self:TalentPlan()) end
