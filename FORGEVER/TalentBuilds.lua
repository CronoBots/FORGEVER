local ADDON, ns = ...

-- Builds de talents conseillés (WoW Forever 1.60.1), par classe, spécialisation et usage, avec des étapes par niveau.
-- Les talents sont repérés par leur sort (même identifiant dans toutes les langues ; noms affichés : ceux du jeu).
-- Entre deux étapes, les points sont posés dans l'ordre de la liste, chacun dès que l'arbre le permet
-- (points requis, prérequis, rang précédent). Rien n'est appris automatiquement : le build remplit le plan.
--
-- Sources (consultées le 06/12/2026) :
--   ForeverDB, page Chasseur / talents (builds par niveau, simulateur de DPS vérifié sur le client 71309) ;
--   Icy Veins, Maîtrise des bêtes PvE (points obligatoires en Précision) ; Method (Discipline bestiale pour le mana).
--   Rangs et paliers vérifiés sur les tables de talents du client 1.60.1.

-- Sorts des talents du chasseur
local H = {
  -- Maîtrise des bêtes
  DA = 19552, ET = 19583, IAM = 19549, FF = 1223755, IRP = 24443, PATH = 19559, BS = 19596, UF = 19616,
  IMP = 19572, FER = 19598, HAWK = 1293241, SB = 19578, INT = 19577, BD = 19590, FR = 19621, BW = 19574,
  -- Précision
  HE = 19498, ICS = 19407, LA = 19426, IST = 1310661, EFF = 19416, CA = 1223984, RK = 415405, IAS = 19454,
  LW = 415370, TSA = 1299346, MS = 19485, ISS = 19464, RR = 1223987, BAR = 19461, SCAT = 19503, RWS = 19507, SNIPE = 1310687,
  -- Survie
  IT = 24293, DEFL = 19295, ENT = 19184, SS = 19159, SURV = 19255, IWC = 19228, CT = 19239, SURE = 19290, DET = 19263,
  ST = 19376, PE = 1310627, CTR = 19306, RES = 440529, EP = 1310532, SD = 1310496, SK = 1317257, LR = 19168, LAC = 1310533,
}

-- Étape : « TALENT rang, … » (ordre = ordre de pose)
local function step(s)
  local out = {}
  for code, r in s:gmatch("(%u+)%s*(%d)") do out[#out + 1] = { H[code], tonumber(r), code } end
  return out
end

ns.TALENT_BUILDS = {
  HUNTER = {
    {
      key = "bm-raid", spec = 1, role = "group", name = "Maîtrise des bêtes · raid (le plus joué)", split = "31/20/0",
      source = "Build raid recommandé par Icy Veins et Warcraft Tavern (WoW Forever) : 31/20/0",
      summary = "Le familier fait l'essentiel des dégâts : {BW}, {HAWK} et {FR}. En Précision : {LA}, {CA} et {MS} (indispensables), puis {RK} et {EFF}.",
      steps = {
        [20] = step("DA5 ET3 FF2 UF1"),
        [30] = step("DA5 ET3 FF2 UF5 HAWK1 FER4 BD1"),
        [40] = step("DA5 ET3 FF2 BS1 UF5 FER5 HAWK1 BD2 INT1 FR5 BW1"),
        [50] = step("DA5 ET3 FF2 BS1 UF5 FER5 HAWK1 BD2 INT1 FR5 BW1 LA5 CA5"),
        [60] = step("DA5 ET3 FF2 BS1 UF5 FER5 HAWK1 BD2 INT1 FR5 BW1 LA5 CA5 RK2 EFF3 MS5"),
      },
      notes = {
        DA = "d'abord : plus de vitesse d'attaque après le Tir automatique.",
        HAWK = "nouvel outil de dégâts (15 points requis).",
        BD = "régénération du familier, essentielle pour le mana (Method).",
        BW = "+50 % de dégâts du familier pendant 18 s, toutes les 2 min.",
        LA = "début des 20 points en Précision : critique, puis {CA} (puissance d'attaque tirée de l'Intelligence) et {MS} (critiques plus forts).",
      },
      flex = "Les 3 points de {EFF} peuvent aller dans {IST} si tu ne manques jamais de mana (combats de moins de 2-3 minutes, Icy Veins). {FR} : 4 points suffisent en théorie, 5 est plus sûr quand le familier change souvent de cible.",
    },
  },
}

-- Texte d'un build : {CODE} remplacé par le nom du talent dans la langue du jeu
function ns.BuildText(s)
  if not s then return nil end
  return (s:gsub("{(%u+)}", function(code)
    local id = H[code]
    local name = id and ((C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or (GetSpellInfo and GetSpellInfo(id)))
    return "|cffffd100" .. (ns.isStr(name) and name or code) .. "|r"
  end))
end

---------------------------------------------------------------------------
-- Moteur : ordre des points d'un build sur l'arbre réel du jeu
---------------------------------------------------------------------------

local function findBySpell(trees)
  local by = {}
  for _, t in ipairs(trees) do
    for _, e in ipairs(t.talents) do if e.spell then by[e.spell] = { t = t, e = e } end end
  end
  return by
end

local function levelsOf(build)
  local lv = {}
  for l in pairs(build.steps) do lv[#lv + 1] = l end
  table.sort(lv)
  return lv
end

-- Suite des points, un par un : { { t, e, rank } } ; manquants : talents du build absents de l'arbre du jeu
-- Chaîne ForeverDB « version.a-b-c » décodée sur l'arbre du jeu : un chiffre par talent, rangée puis colonne
function ns:DecodeTalentString(trees, str)
  local body = type(str) == "string" and str:match("^[^.]*%.(.*)$")
  if not body then return nil, "chaîne illisible" end
  local out, total, ti = {}, 0, 0
  for part in (body .. "-"):gmatch("([^-]*)-") do
    ti = ti + 1
    local t = trees[ti]
    if part ~= "" then
      if not t then return nil, "arbre " .. ti .. " absent" end
      local ordered = {}
      for _, e in ipairs(t.talents) do ordered[#ordered + 1] = e end
      table.sort(ordered, function(x, y) if x.tier ~= y.tier then return x.tier < y.tier end return x.column < y.column end)
      if #part > #ordered then return nil, "arbre " .. ti .. " : " .. #part .. " talents pour " .. #ordered end
      for i = 1, #part do
        local r = tonumber(part:sub(i, i)) or 0
        if r > 0 then
          local e = ordered[i]
          if r > e.max then return nil, e.name .. " " .. r .. "/" .. e.max end
          out[#out + 1] = { t = t, e = e, rank = r }
          total = total + r
        end
      end
    end
  end
  return out, nil, total
end

-- Builds ForeverDB de ta classe, décodés et vérifiés sur ton arbre (mis en cache par arbre lu)
local fdbCache = { sig = nil, list = {} }
function ns:FdbBuilds(trees)
  local _, class = UnitClass("player")
  local src = self.TALENT_BUILDS_FDB and self.TALENT_BUILDS_FDB[class or ""]
  if not src then return {} end
  local n = 0
  for _, t in ipairs(trees) do n = n * 31 + #t.talents end
  local sig = (class or "") .. ":" .. n .. ":" .. #trees
  if fdbCache.sig == sig then return fdbCache.list end
  local list, rejected = {}, {}
  for _, b in ipairs(src) do
    local lv = {}
    for l in pairs(b.steps) do lv[#lv + 1] = l end
    table.sort(lv)
    local steps, prev, why = {}, nil, nil
    for _, l in ipairs(lv) do
      local dec, err, total = self:DecodeTalentString(trees, b.steps[l])
      if not dec then why = l .. " : " .. err
      elseif total ~= l - 9 then why = l .. " : " .. total .. " points au lieu de " .. (l - 9)
      else
        -- Une étape doit contenir la précédente ; sinon on repart de celle-ci
        local cur = {}
        for _, x in ipairs(dec) do cur[x.e] = x.rank end
        if prev then for e, r in pairs(prev) do if (cur[e] or 0) < r then steps = {}; break end end end
        local st = {}
        for _, x in ipairs(dec) do st[#st + 1] = { e = x.e, t = x.t, rank = x.rank } end
        -- Sa spécialisation d'abord, puis rangée et colonne
        table.sort(st, function(x, y)
          local sx, sy = x.t.tab == b.spec and 0 or 1, y.t.tab == b.spec and 0 or 1
          if sx ~= sy then return sx < sy end
          if x.t.tab ~= y.t.tab then return x.t.tab < y.t.tab end
          if x.e.tier ~= y.e.tier then return x.e.tier < y.e.tier end
          return x.e.column < y.e.column
        end)
        steps[l] = st
        prev = cur
      end
    end
    -- Build retenu seulement si toute la suite des points passe sur ton arbre (paliers, prérequis)
    if steps[60] then
      local seq, missing = self:BuildSequence({ steps = steps }, trees)
      local gap = next(missing)
      if gap or #seq ~= 51 then why = "60 : " .. (gap or (#seq .. " points posés")); steps[60] = nil end
    end
    if steps[60] then
      local per = { 0, 0, 0 }
      for _, x in ipairs(steps[60]) do per[x.t.tab] = (per[x.t.tab] or 0) + x.rank end
      list[#list + 1] = { key = b.key, spec = b.spec, role = b.role, name = b.name, split = per[1] .. "/" .. per[2] .. "/" .. per[3],
        source = "ForeverDB, builds recommandés (décodés sur ton arbre)", url = "https://foreverdb.net/class/" .. (class:sub(1, 1) .. class:sub(2):lower()) .. "/talents",
        summary = "Build " .. b.name:lower() .. " de ForeverDB, étapes aux niveaux " .. table.concat(lv, ", ") .. ".", steps = steps, decoded = true }
    else
      rejected[#rejected + 1] = b.key .. " (" .. (why or "pas d'étape 60") .. ")"
    end
  end
  if ns.db then ns.db.talentBuildsRejected = rejected end
  fdbCache.sig, fdbCache.list = sig, list
  return list
end

function ns:BuildSequence(build, trees)
  trees = trees or self:TalentTrees()
  local by = findBySpell(trees)
  -- Talents de l'arbre lu maintenant (rangs à jour), par arbre et nœud : les builds décodés une fois (ForeverDB,
  -- gardés en cache) pointent vers l'arbre lu à ce moment-là, dont les rangs ne bougent plus
  local byKey = {}
  for _, t in ipairs(trees) do for _, e in ipairs(t.talents) do byKey[t.tab .. ":" .. tostring(e.index)] = { t = t, e = e } end end
  local ranks, seq, missing = {}, {}, {}
  local function rankOf(_, e) return ranks[e] or 0 end
  local function legal(x, r)
    local e = x.e
    if (ranks[e] or 0) ~= r - 1 or r > e.max then return false end
    local gate = ns.TalentGate(e)
    if ns.TalentPlannedBelow(x.t, gate, rankOf) < gate then return false end
    for _, pq in ipairs(e.prereqs or (e.prereq and { e.prereq }) or {}) do
      for _, o in ipairs(x.t.talents) do
        if o.tier == pq.tier and o.column == pq.column and (ranks[o] or 0) < o.max then return false end
      end
    end
    return true
  end
  for _, lvl in ipairs(levelsOf(build)) do
    local pending = {}
    for _, p in ipairs(build.steps[lvl]) do
      local x
      if p.e then
        local fresh = byKey[p.e.tab .. ":" .. tostring(p.e.index)]
        x = fresh and { t = fresh.t, e = fresh.e } or { t = p.t, e = p.e }
        p = { p.e.spell, p.rank }
      else x = p[1] and by[p[1]]; if x then x.code = p[3] end end
      if not x then
        missing[p[3] or tostring(p[1])] = true
      else
        for r = (ranks[x.e] or 0) + 1, p[2] do pending[#pending + 1] = { x = x, r = r } end
      end
    end
    -- Pose gloutonne : le premier point permis de la liste, jusqu'à épuisement
    while #pending > 0 do
      local done = false
      for i, p in ipairs(pending) do
        if legal(p.x, p.r) then
          ranks[p.x.e] = p.r
          seq[#seq + 1] = { t = p.x.t, e = p.x.e, rank = p.r, step = lvl, code = p.x.code }
          table.remove(pending, i)
          done = true
          break
        end
      end
      if not done then
        for _, p in ipairs(pending) do missing[p.x.e.name .. " (ordre impossible)"] = true end
        break
      end
    end
  end
  return seq, missing
end

-- Builds de ta classe (spécialisation actuelle en premier)
function ns:ClassBuilds()
  local _, class = UnitClass("player")
  local list = {}
  for _, b in ipairs(self.TALENT_BUILDS[class or ""] or {}) do list[#list + 1] = b end
  for _, b in ipairs(self:FdbBuilds(self:TalentTrees())) do list[#list + 1] = b end
  local spec = self.ActiveSpecIndex and self:ActiveSpecIndex()
  table.sort(list, function(a, b)
    local sa, sb = a.spec == spec and 0 or 1, b.spec == spec and 0 or 1
    if sa ~= sb then return sa < sb end
    if a.spec ~= b.spec then return a.spec < b.spec end
    local R = { group = 0, heal = 0, tank = 1, level = 2, pvp = 3 }
    if (R[a.role] or 9) ~= (R[b.role] or 9) then return (R[a.role] or 9) < (R[b.role] or 9) end
    if (a.decoded and 1 or 0) ~= (b.decoded and 1 or 0) then return not a.decoded end
    return a.key < b.key
  end)
  return list
end

-- Arbre où tu as le plus de points (ta spécialisation)
function ns:ActiveSpecIndex()
  local best, bi = -1, nil
  for i, t in ipairs(self:TalentTrees()) do if t.spent > best then best, bi = t.spent, i end end
  return bi
end

-- Rangs cibles d'un build pour un nombre de points (par défaut : ceux que le jeu t'accorde)
function ns:BuildTarget(build, trees, points)
  local seq, missing = self:BuildSequence(build, trees)
  points = points or self:TalentBudget()
  local target = {}
  for i = 1, math.min(points, #seq) do local s = seq[i]; target[s.e] = s.rank end
  return target, seq, missing
end

-- Accord avec tes talents appris : points du build déjà en place sur les points que tu as
function ns:BuildMatch(build, trees)
  trees = trees or self:TalentTrees()
  local target = self:BuildTarget(build, trees)
  local want, have = 0, 0
  for e, r in pairs(target) do want = want + r; have = have + math.min(r, e.rank) end
  return want > 0 and (have / want * 100) or 0, target
end

-- Le build remplit le plan (jamais sous ce qui est déjà appris)
-- Empreinte de tes talents appris (rangs, arbre par arbre) au moment où un build est choisi
local function talentPrint(trees)
  local t = {}
  for _, tr in ipairs(trees or {}) do for _, e in ipairs(tr.talents or {}) do t[#t + 1] = e.rank or 0 end end
  return table.concat(t, ",")
end

function ns:ApplyBuild(build)
  local trees = self:TalentTrees()
  local target = self:BuildTarget(build, trees)
  local plan = self:TalentPlan()
  wipe(plan)
  for e, r in pairs(target) do plan[e.tab .. ":" .. e.index] = math.max(r, e.rank) end
  local gk = ns:TalentGroupKey()
  self.db.talentBuild = self.db.talentBuild or {}
  self.db.talentBuild[gk] = build.key
  self.db.talentBuildAt = self.db.talentBuildAt or {}
  self.db.talentBuildAt[gk] = talentPrint(trees)
end

function ns:ChosenBuildKey()
  return self.db.talentBuild and self.db.talentBuild[ns:TalentGroupKey()]
end

-- Build suivi : celui choisi avec « Suivre ce build », sinon celui qui correspond le mieux à tes talents appris
-- (à égalité : ta spécialisation principale d'abord, dans l'ordre de la liste), jamais simplement le premier
function ns:FollowedBuild(builds, trees, chosenKey)
  builds = builds or self:ClassBuilds()
  if #builds == 0 then return nil, 0 end
  trees = trees or self:TalentTrees()
  chosenKey = chosenKey or self:ChosenBuildKey()
  for _, b in ipairs(builds) do
    if b.key == chosenKey then
      local ok, pct = pcall(self.BuildMatch, self, b, trees)
      return b, ok and pct or 0
    end
  end
  local best, bestPct
  for _, b in ipairs(builds) do
    local ok, pct = pcall(self.BuildMatch, self, b, trees)
    if ok and ns.isNum(pct) and (not bestPct or pct > bestPct + 0.001) then best, bestPct = b, pct end
  end
  return best or builds[1], bestPct or 0
end

-- Plan qui ne tient plus dans tes points (talents changés depuis, ancien build) : remis sur tes talents appris,
-- avec le build conseillé qui leur correspond (s'il tient dans tes points), sinon tes talents tels quels.
-- Renvoie true quand le plan a été remis.
function ns:TalentPlanSync(trees, quiet)
  trees = trees or self:TalentTrees()
  if not trees or #trees == 0 then return false end
  -- Build choisi dans le menu, talents inchangés depuis : il reste, même d'une autre spé (« pas possible de changer
  -- d'arbre pour voir les autres spés conseillées », 10/12/2026 : son plan dépassait les points du jeu, car un plan
  -- ne retire jamais un talent appris, et le choix était aussitôt remplacé par le build le plus proche)
  local gk = ns:TalentGroupKey()
  local chosen = self.db.talentBuild and self.db.talentBuild[gk]
  if chosen and self.db.talentBuildAt and self.db.talentBuildAt[gk] == talentPrint(trees) then
    for _, b in ipairs(self:ClassBuilds()) do if b.key == chosen then return false end end
  end
  local budget = self:TalentBudget()
  if self:PlannedTotal(trees) <= budget then return false end
  -- L'ancien choix ne correspond plus à tes talents (changés depuis) : le build qui leur correspond le mieux le remplace
  if self.db.talentBuild then self.db.talentBuild[ns:TalentGroupKey()] = nil end
  local b, pct = self:FollowedBuild(self:ClassBuilds(), trees)
  local applied
  if b and pct > 0 then
    self:ApplyBuild(b)
    if self:PlannedTotal(trees) <= budget then applied = b end
  end
  if not applied then
    self:CopyTalentsToPlan(trees)
    if self.db.talentBuild then self.db.talentBuild[ns:TalentGroupKey()] = nil end
  end
  if not quiet and ns.Print then
    if applied then
      ns.Print(string.format("Plan de talents remis sur tes talents actuels : %s (%.0f %% déjà en place).", applied.name, pct))
    else
      ns.Print("Plan de talents remis sur tes talents actuels.")
    end
  end
  return true
end
