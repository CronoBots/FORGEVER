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
      key = "bm-group", spec = 1, role = "group", name = "Maîtrise des bêtes · raid et donjon", split = "31/20/0",
      source = "Consensus des guides Forever (ForeverDB, Icy Veins, Method) : 68 % des chasseurs BM jouent 31/20/0",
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
    {
      key = "bm-level", spec = 1, role = "level", name = "Maîtrise des bêtes · montée de niveau", split = "35/16/0",
      source = "ForeverDB (builds de montée : familier solide, puis Courroux bestial et Aura de précision)",
      summary = "Familier plus solide ({ET} 5/5) pour tenir les monstres pendant que tu tires ; {SB} pour la régénération ; {TSA} à 60.",
      steps = {
        [20] = step("DA3 ET5 FF2 UF1"),
        [30] = step("DA5 ET5 FF2 UF5 HAWK1 FER2 BD1"),
        [40] = step("DA5 ET5 FF2 BS1 UF5 FER5 HAWK1 SB2 INT1 BD2 FR1 BW1"),
        [50] = step("DA5 ET5 FF2 BS1 UF5 FER5 HAWK1 SB2 INT1 BD2 FR5 BW1 LA5 EFF1"),
        [60] = step("DA5 ET5 FF2 BS1 UF5 FER5 HAWK1 SB2 INT1 BD2 FR5 BW1 LA5 EFF5 CA5 TSA1"),
      },
      notes = {
        ET = "le familier tient les monstres pendant que tu tires.",
        BW = "le gros temps de recharge du familier, à 40.",
        TSA = "puissance d'attaque à distance pour tout le groupe.",
      },
    },
    {
      key = "mm-group", spec = 2, role = "group", name = "Précision · raid et donjon", split = "0/38/13",
      source = "ForeverDB (Précision dungeon DPS, puis « Marksman with Surefooted for groups »)",
      summary = "{SNIPE} en ouverture, {BAR} et {RWS} ; {SURE} pour le toucher contre les boss.",
      steps = {
        [20] = step("LA5 CA5 EFF1"),
        [30] = step("LA5 CA5 EFF3 RK2 TSA1 MS4 RR1"),
        [40] = step("LA5 CA5 EFF3 RK2 TSA1 MS5 RR2 BAR2 RWS5 SNIPE1"),
        [50] = step("LA5 CA5 EFF5 RK2 TSA1 MS5 RR2 BAR3 RWS5 SNIPE1 IAS2 IT5"),
        [60] = step("LA5 CA5 EFF5 RK2 TSA1 MS5 RR2 BAR3 RWS5 SNIPE1 IAS4 IT5 SURV5 SURE3"),
      },
      notes = { SNIPE = "l'ouverture à longue portée.", SURE = "du toucher en plus, utile contre les boss.", IT = "dégâts contre le type de créature suivi (donjons)." },
    },
    {
      key = "mm-level", spec = 2, role = "level", name = "Précision · montée de niveau", split = "9/42/0",
      source = "ForeverDB (Marksman leveling, puis « Marksman with a pet »)",
      summary = "Mana tenu par {EFF} et {RR} ; à 60, quelques points pour le familier.",
      steps = {
        [20] = step("LA5 EFF5 CA1"),
        [30] = step("LA5 EFF5 CA5 RK2 TSA1 MS2 RR1"),
        [40] = step("LA5 EFF5 CA5 RK2 TSA1 MS5 RR2 RWS5 SNIPE1"),
        [50] = step("LA5 EFF5 CA5 RK2 TSA1 MS5 RR2 RWS5 SNIPE1 IAS5 BAR3 IST2"),
        [60] = step("LA5 EFF5 CA5 RK2 TSA1 MS5 RR2 RWS5 SNIPE1 IAS5 BAR3 IST3 DA5 FF2 ET2"),
      },
      notes = { DA = "des dégâts en plus quand le familier est là.", EFF = "le mana tient en solo." },
    },
    {
      key = "sv-group", spec = 3, role = "group", name = "Survie · raid et donjon (mêlée)", split = "16/10/25",
      source = "ForeverDB : meilleur DPS simulé à 60 (389 DPS), identique au build raid mêlée de Wowhead",
      summary = "Mêlée : {PE}, {RES}, {EP} et {SK} ; {HAWK} et {DA} en Maîtrise des bêtes, {LA} et {CA} en Précision.",
      -- Une seule étape (build de niveau 60) : posé dans l'ordre Survie, Précision, puis Maîtrise des bêtes
      steps = {
        [60] = step("IT5 SS2 SURV3 CT2 SURE3 PE5 RES2 EP2 SK1 LA5 CA5 DA5 ET1 FF2 IRP2 UF5 HAWK1"),
      },
      notes = { HAWK = "le build le plus fort au simulateur laisse {LR} et {LAC} pour le faucon et {CA}." },
      flex = "Les meilleurs builds Survie simulés sont à moins de 3 % l'un de l'autre : choisis selon l'utilité.",
    },
    {
      key = "sv-level", spec = 3, role = "level", name = "Survie · montée de niveau (mêlée)", split = "5/8/38",
      source = "ForeverDB (Lacerating Strikes, puis « Melee Survival with Deadly Aspects » ; 2 points de Déviation avancés pour éviter une réattribution)",
      summary = "Mêlée solide : {DET}, {CTR} et {DEFL}, avec {DA}.",
      -- 40 et 50 : {DEFL} 2 au lieu de {CT} 2 (ForeverDB), pour que le build de 60 suive sans réattribution
      steps = {
        [40] = step("IT5 SS2 SURV3 DEFL2 DET1 SURE3 PE5 SK1 EP2 RES1 LR5 LAC1"),
        [50] = step("IT5 SS2 SURV5 DEFL2 DET1 SURE3 PE5 SK1 EP2 RES2 LR5 LAC1 SD2 LA5"),
        [60] = step("IT5 SS2 SURV5 DET1 SURE3 PE5 SK1 EP2 RES2 LR5 LAC1 DEFL3 CTR1 SD2 LA5 EFF3 DA5"),
      },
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
function ns:BuildSequence(build, trees)
  trees = trees or self:TalentTrees()
  local by = findBySpell(trees)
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
      local x = p[1] and by[p[1]]
      if x then x.code = p[3] end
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
  local spec = self.ActiveSpecIndex and self:ActiveSpecIndex()
  table.sort(list, function(a, b)
    local sa, sb = a.spec == spec and 0 or 1, b.spec == spec and 0 or 1
    if sa ~= sb then return sa < sb end
    if a.spec ~= b.spec then return a.spec < b.spec end
    return a.role == "group" and b.role ~= "group"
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
function ns:ApplyBuild(build)
  local trees = self:TalentTrees()
  local target = self:BuildTarget(build, trees)
  local plan = self:TalentPlan()
  wipe(plan)
  for e, r in pairs(target) do plan[e.tab .. ":" .. e.index] = math.max(r, e.rank) end
  self.db.talentBuild = self.db.talentBuild or {}
  self.db.talentBuild[ns.charKey or "?"] = build.key
end

function ns:ChosenBuildKey()
  return self.db.talentBuild and self.db.talentBuild[ns.charKey or "?"]
end
