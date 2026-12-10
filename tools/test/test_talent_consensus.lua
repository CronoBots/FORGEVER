-- Talents conseillés : consensus des guides (demandé le 10/12/2026 : « faire comme pour les équipements, comparer
-- les sources les plus fiables et regarder celles qui correspondent le plus souvent »).
-- Sur les arbres actuels (fixture_trees_live.lua, après la refonte des talents), pour chaque classe : chaque build du
-- consensus se pose en entier (51 points, aucun talent manquant), remplace le build ForeverDB du même usage, et les
-- builds ForeverDB de montée de niveau et de JcJ restent proposés. Page : d'où vient le build ; survol : votes.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

local ALL = dofile("tools/test/fixture_trees_live.lua")
local function useClass(class)
  local F = ALL[class]
  local N, list = {}, {}
  for _, n in ipairs(F.nodes) do
    local id, max, spell, spec, row, col, name = n[1], n[2], n[3], n[4], n[5], n[6], n[7]
    N[id] = { ID = id, posX = (spec - 1) * 3600 + (col - 1) * 600, posY = (row - 1) * 600, maxRanks = max, activeRank = 0,
      entryIDs = { id }, visibleEdges = {}, conditionIDs = F.gates[id] and { id } or {}, _spell = spell, _name = name }
    list[#list + 1] = id
  end
  for _, ed in ipairs(F.edges) do table.insert(N[ed[1]].visibleEdges, { targetNode = ed[2] }) end
  table.sort(list)
  C_Traits = {
    GetConfigInfo = function() return { treeIDs = { 1 } } end,
    GetTreeNodes = function() return list end,
    GetNodeInfo = function(_, i) return N[i] end,
    GetEntryInfo = function(_, e) return { definitionID = e } end,
    GetDefinitionInfo = function(d) return { spellID = N[d]._spell, overrideName = N[d]._name } end,
    GetConditionInfo = function(_, c) return { spentAmountRequired = F.gates[c] } end,
    GetTreeCurrencyInfo = function() return { { quantity = 51, spent = 0 } } end,
  }
  C_ClassTalents = { GetActiveConfigID = function() return 7 end }
  UnitClass = function() return class, class end
  return N
end

local total = 0
for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
  useClass(class)
  local trees = ns:TalentTrees()
  local data = ns.TALENT_CONSENSUS[class]
  local cons = ns:ConsensusBuilds(trees)
  local okAll = #cons == #data
  local keys = {}
  for i, b in ipairs(cons) do
    keys[b.key] = true
    local seq, missing = ns:BuildSequence(b, trees)
    local per = { 0, 0, 0 }
    for _, x in ipairs(seq) do per[x.t.tab] = per[x.t.tab] + 1 end
    if #seq ~= 51 or next(missing) or b.split ~= data[i].split or b.name == b.key or not b.votes or (b.guides or 0) < 2 then
      okAll = false; print("   ", b.key, #seq, next(missing), b.split, data[i].split, b.name)
    end
  end
  total = total + #cons
  check(string.format("%s : %d builds du consensus posés en entier sur l'arbre actuel", class, #cons), okAll)
  -- Remplace le build ForeverDB du même usage ; montée de niveau et JcJ restent
  local fdbSame, fdbOther = 0, 0
  for _, b in ipairs(ns:ClassBuilds()) do
    if b.decoded and keys[b.key] then fdbSame = fdbSame + 1 end
    if b.decoded and (b.role == "level" or b.role == "pvp") then fdbOther = fdbOther + 1 end
  end
  check(class .. " : plus de build ForeverDB pour ces usages, montée de niveau et JcJ toujours là", fdbSame == 0 and fdbOther >= 3)
end
check("28 spécialisations et usages couverts", total == 28)

-- Chasseur : l'ancien build fait main « bm-raid » choisi auparavant suit le consensus Maîtrise des bêtes
useClass("HUNTER")
local trees = ns:TalentTrees()
ns.db.talentBuild = { [ns:TalentGroupKey()] = "bm-raid" }
check("ancien choix « bm-raid » : devient le consensus Maîtrise des bêtes", ns:ChosenBuildKey() == "bm-group")
local bm
for _, b in ipairs(ns:ClassBuilds()) do if b.key == "bm-group" then bm = b end end
check("consensus Maîtrise des bêtes : 31/20/0, 6 guides", bm and bm.split == "31/20/0" and bm.guides == 6 and bm.consensus)
check("plus de build chasseur fait main", #(ns.TALENT_BUILDS.HUNTER or {}) == 0)

-- Page des talents conseillés : d'où vient le build
ns:ApplyBuild(bm)
ns:ShowHub("talents")
WFOHubFrame.talTab = "builds"
ns:ShowHub("talents")
local sub = WFOHubFrame.toolButtons[1].tip or "" -- (infobulle de la liste « Afficher »)
check("page : « Consensus de 6 guides (Icy Veins, Wowhead, …) : NN % de points en commun »",
  sub:find("Consensus de 6 guides (Icy Veins, Wowhead, Method, Warcraft Tavern, WoWSims, ForeverDB)", 1, true) ~= nil
  and sub:find("%% de points en commun") ~= nil)

-- Survol d'un talent : combien de guides le prennent
local lines = {}
rawset(GameTooltip, "AddLine", function(_, t) lines[#lines + 1] = t end)
rawset(GameTooltip, "AddDoubleLine", function(_, t) lines[#lines + 1] = t end)
local function hover(pred)
  for _, b in ipairs(WFOHubFrame.talGrid.buttons or {}) do
    if b.e and pred(b.e) then
      lines = {}
      b:GetScript("OnEnter")(b)
      return table.concat(lines, "\n")
    end
  end
  return ""
end
local bw = hover(function(e) return e.spell == 19574 end) -- Courroux bestial : pris par les 6 guides
check("survol de Courroux bestial : « 6 guides sur 6 le prennent. »", bw:find("6 guides sur 6 le prennent.", 1, true) ~= nil)
local imp = hover(function(e) return e.spell == 19572 end) -- talent pris par un seul guide
check("survol d'un talent écarté : « 1 guide sur 6 le prend : pas assez pour ce build. »",
  imp:find("1 guide sur 6 le prend : pas assez pour ce build.", 1, true) ~= nil)
WFOHubFrame.talTab = "trees"
ns:ShowHub("talents")
check("onglet « Mes talents » : plus de votes affichés", WFOHubFrame.talGrid.votes == false)
WFOHubFrame:Hide()

if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") os.exit(1) else print("OK consensus des guides pour les talents conseillés") end
