local ADDON, ns = ...

-- Planificateur de talents : les arbres de ta classe lus dans le jeu, un plan de points par personnage
-- (clic : +1, clic droit : -1), avec les règles du jeu : 5 points par palier dans l'arbre, prérequis au rang
-- maximum, total = niveau - 9. Indique le prochain point à mettre et ce qui reste à placer.

-- Forever : talents en arbre C_Traits (trois colonnes de spécialisation côte à côte, une case = 600 unités).
-- On lit la configuration active, on range chaque nœud dans son arbre (groupes de positions X), son palier et
-- sa colonne, ses rangs et ses prérequis (flèches entre nœuds). Lecture seule : rien n'est appris ni modifié.
local function call(fn, ...)
  if not fn then return nil end
  local ok, a, b = pcall(fn, ...)
  if ok then return a, b end
end
local function traitConfig()
  local S = C_SpecializationInfo
  if S and S.GetActiveSpecGroup and S.GetCombatConfigIDForSpecGroup then
    local g = call(S.GetActiveSpecGroup)
    local c = type(g) == "number" and call(S.GetCombatConfigIDForSpecGroup, g)
    if type(c) == "number" then return c end
  end
  local c = C_ClassTalents and call(C_ClassTalents.GetActiveConfigID)
  if type(c) == "number" then return c end
end
local SPEC_FR = { WARRIOR = { "Armes", "Fureur", "Protection" }, PALADIN = { "Sacré", "Protection", "Vindicte" },
  HUNTER = { "Maîtrise des bêtes", "Précision", "Survie" }, ROGUE = { "Assassinat", "Combat", "Finesse" },
  PRIEST = { "Discipline", "Sacré", "Ombre" }, SHAMAN = { "Élémentaire", "Amélioration", "Restauration" },
  MAGE = { "Arcanes", "Feu", "Givre" }, WARLOCK = { "Affliction", "Démonologie", "Destruction" },
  DRUID = { "Équilibre", "Combat farouche", "Restauration" } }
local function specName(i)
  -- Noms officiels français des trois arbres (l'API de spécialisation de Forever renvoie parfois le nom de la classe)
  local _, cls = UnitClass("player")
  local known = SPEC_FR[cls or ""]
  if known and known[i] then return known[i] end
  local _, _, classID = UnitClass("player")
  if classID and GetSpecializationInfoForClassID then
    local _, name = call(GetSpecializationInfoForClassID, classID, i)
    if ns.isStr(name) then return name end
  end
  if GetTalentTabInfo then
    local a, b = call(GetTalentTabInfo, i)
    if ns.isStr(a) then return a end
    if ns.isStr(b) then return b end
  end
  local _, class = UnitClass("player")
  local fr = ({ WARRIOR = { "Armes", "Fureur", "Protection" }, PALADIN = { "Sacré", "Protection", "Vindicte" },
    HUNTER = { "Maîtrise des bêtes", "Précision", "Survie" }, ROGUE = { "Assassinat", "Combat", "Finesse" },
    PRIEST = { "Discipline", "Sacré", "Ombre" }, SHAMAN = { "Élémentaire", "Amélioration", "Restauration" },
    MAGE = { "Arcanes", "Feu", "Givre" }, WARLOCK = { "Affliction", "Démonologie", "Destruction" },
    DRUID = { "Équilibre", "Combat farouche", "Restauration" } })[class or ""]
  return (fr and fr[i]) or ("Arbre " .. i)
end
local function entryInfo(config, entryID)
  local e = entryID and call(C_Traits.GetEntryInfo, config, entryID)
  local d = e and e.definitionID and call(C_Traits.GetDefinitionInfo, e.definitionID)
  if not d then return nil end
  local spell = d.spellID or d.overriddenSpellID
  local name = (ns.isStr(d.overrideName) and d.overrideName ~= "") and d.overrideName or nil
  if not name and spell then
    name = (C_Spell and C_Spell.GetSpellName and call(C_Spell.GetSpellName, spell)) or (GetSpellInfo and call(GetSpellInfo, spell))
  end
  local icon = d.overrideIcon or (spell and ((C_Spell and C_Spell.GetSpellTexture and call(C_Spell.GetSpellTexture, spell)) or (GetSpellTexture and call(GetSpellTexture, spell))))
  return name, icon, spell
end

-- Ce que le client a donné (gardé dans les données sauvegardées pour la mise au point)
local function diag(k, v) if ns.db then ns.db.talentDiag = ns.db.talentDiag or {}; ns.db.talentDiag[k] = v end end

function ns:TraitTrees()
  diag("api", (C_Traits and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo) and true or false)
  if not (C_Traits and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo) then return nil end
  local config = traitConfig()
  diag("config", config or false)
  if not config then return nil end
  local ci = call(C_Traits.GetConfigInfo, config)
  diag("trees", type(ci) == "table" and type(ci.treeIDs) == "table" and #ci.treeIDs or false)
  if type(ci) ~= "table" or type(ci.treeIDs) ~= "table" then return nil end
  local nodes, treeID = {}, nil
  local dump = {}
  for _, tid in ipairs(ci.treeIDs) do
    for _, id in ipairs(call(C_Traits.GetTreeNodes, tid) or {}) do
      local ni = call(C_Traits.GetNodeInfo, config, id)
      if type(ni) == "table" and ni.ID and ni.ID ~= 0 and ni.posX and ni.posY and ni.isVisible ~= false then
        local entry = (type(ni.activeEntry) == "table" and ni.activeEntry.entryID) or (ni.entryIDs and ni.entryIDs[1])
        local name, icon, spell = entryInfo(config, entry)
        -- Points requis dans l'arbre (conditions du nœud) : la mise en page ne suit pas toujours les paliers
        local gate
        if C_Traits.GetConditionInfo and type(ni.conditionIDs) == "table" then
          for _, cid in ipairs(ni.conditionIDs) do
            local c = call(C_Traits.GetConditionInfo, config, cid)
            if type(c) == "table" and type(c.spentAmountRequired) == "number" and c.spentAmountRequired > 0 then gate = math.max(gate or 0, c.spentAmountRequired) end
          end
        end
        if ns.isStr(name) then
          nodes[#nodes + 1] = { id = ni.ID, x = ni.posX, y = ni.posY, name = name, icon = icon, spell = spell, gate = gate,
            rank = ni.activeRank or ni.currentRank or 0, max = ni.maxRanks or 1, edges = ni.visibleEdges, sub = ni.subTreeID }
          dump[#dump + 1] = string.format("%s,%s,%s,%s,%s,%s,%s", tostring(ni.posX), tostring(ni.posY), tostring(gate or 0),
            tostring(ni.activeRank or ni.currentRank or 0), tostring(ni.maxRanks or 1), tostring(ni.subTreeID or ""), name)
        end
      end
    end
    treeID = treeID or tid
  end
  diag("nodes", #nodes)
  diag("dump", table.concat(dump, ";"))
  if #nodes == 0 then return nil end
  -- Positions aberrantes des données de Forever (un zéro de trop : 102800 au lieu de 10280) ramenées
  -- avant tout découpage, sinon elles créent un faux arbre
  local function median(key)
    local vals = {}
    for _, n in ipairs(nodes) do vals[#vals + 1] = n[key] end
    table.sort(vals)
    return vals[math.ceil(#vals / 2)] or 0
  end
  for _, key in ipairs({ "x", "y" }) do
    local med = median(key)
    for _, n in ipairs(nodes) do
      local guard = 0
      while med > 0 and n[key] > med * 4 and guard < 3 do n[key] = n[key] / 10; guard = guard + 1 end
    end
  end
  -- Arbres : groupes de positions X séparés par un écart de plus d'une case et demie
  table.sort(nodes, function(a, b) return a.x < b.x end)
  local step
  for i = 2, #nodes do
    local dx = nodes[i].x - nodes[i - 1].x
    if dx > 100 and (not step or dx < step) then step = dx end
  end
  step = step or 600
  -- Les trois spécialisations sont séparées par les deux plus grands écarts horizontaux
  -- (une colonne vide à l'intérieur d'un arbre crée aussi un écart, mais plus petit)
  local gaps = {}
  for i = 2, #nodes do
    local dx = nodes[i].x - nodes[i - 1].x
    if dx > step * 1.5 then gaps[#gaps + 1] = { i = i, dx = dx } end
  end
  table.sort(gaps, function(a, b) return a.dx > b.dx end)
  local cuts = {}
  for k = 1, math.min(2, #gaps) do cuts[gaps[k].i] = true end
  local groups, cur = {}, nil
  for i, n in ipairs(nodes) do
    if not cur or cuts[i] then cur = {}; groups[#groups + 1] = cur end
    cur[#cur + 1] = n
  end
  local byId, trees = {}, {}
  -- Rang d'une valeur parmi les positions distinctes (écarts de moins d'un tiers de case fusionnés)
  local function ranks(vals)
    table.sort(vals)
    local uniq = {}
    for _, v in ipairs(vals) do if #uniq == 0 or v - uniq[#uniq] > step * 0.35 then uniq[#uniq + 1] = v end end
    return function(v)
      local best, bd = 1, math.huge
      for i, u in ipairs(uniq) do local d = math.abs(u - v); if d < bd then best, bd = i, d end end
      return best
    end
  end
  for ti, g in ipairs(groups) do
    local xs, ys = {}, {}
    for _, n in ipairs(g) do xs[#xs + 1] = n.x; ys[#ys + 1] = n.y end
    local colOf, rowOf = ranks(xs), ranks(ys)
    local t = { tab = ti, name = specName(ti), spent = 0, talents = {} }
    for _, n in ipairs(g) do
      -- Palier : points requis (0, 5, 10…) quand le jeu les donne, sinon la ligne de la mise en page
      -- Ligne de la mise en page du jeu (les points requis ne suivent pas les lignes dans Forever)
      local tier = rowOf(n.y)
      local e = { tab = ti, index = n.id, name = n.name, icon = n.icon, spell = n.spell,
        tier = tier, column = math.min(4, colOf(n.x)),
        rank = n.rank, max = n.max, edges = n.edges, gate = n.gate }
      t.spent = t.spent + e.rank
      t.talents[#t.talents + 1] = e
      byId[n.id] = e
    end
    t.icon = t.talents[1] and t.talents[1].icon
    trees[#trees + 1] = t
  end
  diag("groups", #groups); diag("step", step)
  -- Prérequis : flèche d'un nœud vers un autre
  for _, e in pairs(byId) do
    for _, ed in ipairs(type(e.edges) == "table" and e.edges or {}) do
      local tgt = byId[ed.targetNode]
      -- Une flèche descend toujours : on ignore celle qui remonterait (le client en déclare dans les deux sens)
      local down = tgt and (ns.TalentGate(e) < ns.TalentGate(tgt) or (ns.TalentGate(e) == ns.TalentGate(tgt) and e.tier < tgt.tier))
      if tgt and tgt.tab == e.tab and down then
        tgt.prereqs = tgt.prereqs or {}
        tgt.prereqs[#tgt.prereqs + 1] = { tier = e.tier, column = e.column }
        tgt.prereq = tgt.prereq or tgt.prereqs[1]
      end
    end
    e.edges = nil
  end
  for _, t in ipairs(trees) do
    table.sort(t.talents, function(a, b) if a.tier ~= b.tier then return a.tier < b.tier end return a.column < b.column end)
  end
  -- Points accordés par le jeu (dépensés + libres) : remplacent le calcul « niveau - 9 »
  if C_Traits.GetTreeCurrencyInfo and treeID then
    local list = call(C_Traits.GetTreeCurrencyInfo, config, treeID, false)
    if type(list) == "table" and type(list[1]) == "table" then
      local total
      for _, c in ipairs(list) do
        if type(c.quantity) == "number" then total = (total or 0) + c.quantity + (type(c.spent) == "number" and c.spent or 0) end
      end
      ns._traitBudget = total
    end
  end
  return trees
end

-- Arbres : { { name, icon, spent, talents = { { tab, index, name, icon, tier, column, rank, max, prereq = {tier, column} } } } }
function ns:TalentTrees()
  local trees = {}
  -- Forever : arbre C_Traits ; sinon l'ancienne API (GetTalentInfo)
  local tt = self:TraitTrees()
  if tt and #tt > 0 then return tt end
  if not (GetNumTalentTabs and GetNumTalents and GetTalentInfo) then return trees end
  for tab = 1, call(GetNumTalentTabs) or 0 do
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
    if #t.talents > 0 then trees[#trees + 1] = t end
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
  if ns._traitBudget and ns._traitBudget > 0 then return ns._traitBudget end
  return math.max(0, (UnitLevel("player") or 1) - 9)
end

-- Points requis dans l'arbre pour un talent : condition du jeu si connue, sinon 5 par palier
local function gateOf(e) return e.gate or (e.tier - 1) * 5 end
ns.TalentGate = gateOf
-- Points prévus dans l'arbre qui comptent pour ce seuil (talents d'un seuil plus bas)
local function plannedBelow(tree, gate, rankOf)
  local n = 0
  for _, e in ipairs(tree.talents) do if gateOf(e) < gate then n = n + (rankOf or ns.PlannedRank)(ns, e) end end
  return n
end
ns.TalentPlannedBelow = plannedBelow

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
  if plannedBelow(tree, gateOf(e)) < gateOf(e) then return false, gateOf(e) .. " points requis plus haut dans l'arbre" end
  for _, pq in ipairs(e.prereqs or (e.prereq and { e.prereq }) or {}) do
    local pre = findAt(tree, pq.tier, pq.column)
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
      if gateOf(o) > gateOf(e) and plannedBelow(tree, gateOf(o)) - 1 < gateOf(o) then return false, "palier de " .. o.name end
      for _, pq in ipairs(o.prereqs or (o.prereq and { o.prereq }) or {}) do
        if pq.tier == e.tier and pq.column == e.column then return false, "prérequis de " .. o.name end
      end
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
