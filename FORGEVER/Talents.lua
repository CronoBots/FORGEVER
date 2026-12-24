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
  return "Arbre " .. i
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

-- cfg, ids : une autre configuration que la tienne (celle d'un joueur inspecté) et ses arbres quand le jeu ne les dit pas
function ns:TraitTrees(cfg, ids)
  if not (C_Traits and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo) then return nil end
  local config = cfg or traitConfig()
  if not config then return nil end
  local ci = call(C_Traits.GetConfigInfo, config)
  local treeIDs = type(ci) == "table" and type(ci.treeIDs) == "table" and #ci.treeIDs > 0 and ci.treeIDs or (cfg and ids) or nil
  if type(treeIDs) ~= "table" then return nil end
  local nodes, treeID = {}, nil
  for _, tid in ipairs(treeIDs) do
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
          nodes[#nodes + 1] = { id = ni.ID, x = ni.posX, y = ni.posY, name = name, icon = icon, spell = spell, gate = gate, entry = entry,
            rank = ni.activeRank or ni.currentRank or 0, max = ni.maxRanks or 1, edges = ni.visibleEdges, sub = ni.subTreeID }
        end
      end
    end
    treeID = treeID or tid
  end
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
      local e = { tab = ti, index = n.id, name = n.name, icon = n.icon, spell = n.spell, entry = n.entry,
        tier = tier, column = math.min(4, colOf(n.x)),
        rank = n.rank, max = n.max, edges = n.edges, gate = n.gate }
      t.spent = t.spent + e.rank
      t.talents[#t.talents + 1] = e
      byId[n.id] = e
    end
    t.icon = t.talents[1] and t.talents[1].icon
    trees[#trees + 1] = t
  end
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
  -- (tes arbres seulement : lire ceux d'un joueur inspecté remplaçait ton nombre de points, 24/12/2026)
  if not cfg and C_Traits.GetTreeCurrencyInfo and treeID then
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

-- Numéro d'entrée d'un talent dans le jeu : il donne le texte de chaque rang (C_Traits.GetTraitDescription).
-- Ta classe : tes arbres ; une autre classe : l'aperçu d'arbre du jeu (celui d'un lien de talents), lu une fois, hors
-- combat et quand la fenêtre des talents du jeu est fermée. Lecture seule : rien n'est appris ni changé.
local entryMaps = {}
local function readEntries(config, out)
  local ci = call(C_Traits.GetConfigInfo, config)
  if type(ci) ~= "table" or type(ci.treeIDs) ~= "table" then return end
  for _, tid in ipairs(ci.treeIDs) do
    for _, id in ipairs(call(C_Traits.GetTreeNodes, tid) or {}) do
      local ni = call(C_Traits.GetNodeInfo, config, id)
      for _, en in ipairs(type(ni) == "table" and type(ni.entryIDs) == "table" and ni.entryIDs or {}) do
        local name, _, spell = entryInfo(config, en)
        if spell then out[spell] = en end
        if ns.isStr(name) then out[ns.Fold(name)] = out[ns.Fold(name)] or en end
      end
    end
  end
end
local function gameTalentsOpen()
  for _, n in ipairs({ "PlayerSpellsFrame", "ClassTalentFrame", "TalentFrame", "PlayerTalentFrame" }) do
    local f = _G[n]
    if type(f) == "table" and f.IsShown and f:IsShown() then return true end
  end
end
local function entryMap(token)
  local m = entryMaps[token]
  if m ~= nil then return m end
  if not (C_Traits and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo) then entryMaps[token] = false return false end
  local _, mine = UnitClass("player")
  m = {}
  if token == mine then
    local config = traitConfig()
    if config then readEntries(config, m) end
  else
    if InCombatLockdown and InCombatLockdown() or gameTalentsOpen() then return nil end -- (réessayé plus tard)
    local view = Constants and Constants.TraitConsts and Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID
    local d = ns.TALENT_CLASSES and ns.TALENT_CLASSES[token]
    local CT = C_ClassTalents
    if view and d and d.id and CT and CT.InitializeViewLoadout and CT.ViewLoadout and GetSpecializationInfoForClassID then
      local spec = call(GetSpecializationInfoForClassID, d.id, 1)
      if type(spec) == "number" and pcall(CT.InitializeViewLoadout, spec, 60) then
        local ok, res = pcall(CT.ViewLoadout, {})
        if ok and res ~= false then readEntries(view, m) end
      end
    end
  end
  entryMaps[token] = next(m) and m or false
  return entryMaps[token]
end
ns._TalentEntryMaps = entryMaps -- (tests)

-- Texte du rang suivant d'un talent (rank : le rang montré), nil si inconnu ou au rang maximum
function ns.TalentNextRankText(token, e, rank)
  rank = rank or 0
  if not (e and C_Traits and C_Traits.GetTraitDescription) or rank < 1 or rank >= (e.max or 1) then return nil end
  local en = e.entry
  if not en then
    local m = entryMap(token or select(2, UnitClass("player")))
    en = m and ((e.spell and m[e.spell]) or (e.name and m[ns.Fold(e.name)]) or (e.en and m[ns.Fold(e.en)]))
  end
  if not en then return nil end
  local now = call(C_Traits.GetTraitDescription, en, rank)
  local nxt = call(C_Traits.GetTraitDescription, en, rank + 1)
  if not ns.isStr(nxt) or nxt == "" or nxt == now then
    if e.spell and C_Spell and C_Spell.RequestLoadSpellData then call(C_Spell.RequestLoadSpellData, e.spell) end
    return nil
  end
  return nxt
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
  local k = ns:TalentGroupKey()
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

function ns:PlannedTotal(trees)
  local n = 0
  for _, t in ipairs(trees) do for _, e in ipairs(t.talents) do n = n + self:PlannedRank(e) end end
  return n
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

function ns:CopyTalentsToPlan(trees)
  local plan = self:TalentPlan()
  wipe(plan)
  for _, t in ipairs(trees or self:TalentTrees()) do for _, e in ipairs(t.talents) do if e.rank > 0 then plan[key(e)] = e.rank end end end
end

