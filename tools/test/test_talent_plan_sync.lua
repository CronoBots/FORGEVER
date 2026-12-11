-- Plan de talents périmé (talents changés depuis) : remis sur les talents appris, avec le build conseillé qui leur
-- correspond ; build suivi par défaut = le plus proche de tes talents, pas le premier de la liste
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end

-- Arbre actuel du chasseur (après la refonte des talents) dans un C_Traits simulé
local F = dofile("tools/test/fixture_trees_live.lua").HUNTER
local N, list = {}, {}
for _, n in ipairs(F.nodes) do
  local id, max, spell, spec, row, col, name = n[1], n[2], n[3], n[4], n[5], n[6], n[7]
  N[id] = { ID = id, posX = (spec - 1) * 3600 + (col - 1) * 600, posY = (row - 1) * 600, maxRanks = max, activeRank = 0,
    entryIDs = { id }, visibleEdges = {}, conditionIDs = F.gates[id] and { id } or {}, _spell = spell, _name = name }
  list[#list + 1] = id
end
for _, ed in ipairs(F.edges) do table.insert(N[ed[1]].visibleEdges, { targetNode = ed[2] }) end
table.sort(list)
C_ClassTalents = { GetActiveConfigID = function() return 7 end }
C_Traits = {
  GetConfigInfo = function() return { treeIDs = { 1091 } } end,
  GetTreeNodes = function() return list end,
  GetNodeInfo = function(_, i) return N[i] end,
  GetEntryInfo = function(_, e) return { definitionID = e } end,
  GetDefinitionInfo = function(d) return { spellID = N[d]._spell, overrideName = N[d]._name } end,
  GetConditionInfo = function(_, c) return { spentAmountRequired = F.gates[c] } end,
  GetTreeCurrencyInfo = function() return { { quantity = 0, spent = 51 } } end,
}
local function learn(target) for _, n in pairs(N) do n.activeRank = 0 end; for e, r in pairs(target) do N[e.index].activeRank = r end end
local function find(key) for _, b in ipairs(ns:ClassBuilds()) do if b.key == key then return b end end end

local trees = ns:TalentTrees()
-- raid : consensus des guides Maîtrise des bêtes (31/20/0) ; grp : ancien build ForeverDB « donjon et raid » (35/16),
-- plus au menu (le consensus du même usage le remplace) mais encore suivi par d'anciens plans ; mm : Précision
local raid, mm = find("bm-group"), find("mm-group")
local grp
for _, b in ipairs(ns:FdbBuilds(trees)) do if b.key == "bm-group" then grp = b end end
check("builds du chasseur trouvés (consensus Maîtrise des bêtes, ancien ForeverDB donjon et raid, Précision)",
  raid ~= nil and raid.consensus and raid.split == "31/20/0" and grp ~= nil and grp.decoded and grp.split ~= raid.split and mm ~= nil)

-- 0) Builds ForeverDB (décodés une fois, en cache) : comparés aux talents lus maintenant, pas à ceux du décodage
learn(ns:BuildTarget(grp, trees))
trees = ns:TalentTrees()
check("build ForeverDB : talents appris depuis le décodage vus (100 %)", ns:BuildMatch(grp, trees) >= 99.9)
learn({})
trees = ns:TalentTrees()
check("build ForeverDB : talents retirés vus (0 %)", ns:BuildMatch(grp, trees) < 0.1)

-- 1) Cas réel : plan « donjon et raid » (35/16) suivi autrefois, talents appris = build raid le plus joué (31/20/0)
ns:ApplyBuild(grp)
local raidTarget = ns:BuildTarget(raid, trees)
learn(raidTarget)
trees = ns:TalentTrees()
check("ancien plan : plus de points que le jeu n'en donne (" .. ns:PlannedTotal(trees) .. " / 51)", ns:PlannedTotal(trees) > ns:TalentBudget())
SCREEN = {}
local changed = ns:TalentPlanSync(trees)
trees = ns:TalentTrees()
check("plan remis", changed == true)
check("plan = tes talents (51 / 51), plus rien à placer", ns:PlannedTotal(trees) == 51 and #ns:TalentNext(trees) == 0)
check("build suivi : consensus Maîtrise des bêtes, 100 % en place", ns:ChosenBuildKey() == "bm-group" and ns:BuildMatch(raid, trees) >= 99.9)
print("  discussion :", SCREEN[1])
check("message dans la discussion", SCREEN[1] and SCREEN[1]:find("Plan de talents remis sur tes talents actuels", 1, true) ~= nil)

-- 1 bis) Choisir dans le menu le build d'une autre spé (Précision, alors que tes talents sont en Maîtrise des bêtes) :
-- il reste affiché et suivi tant que tes talents ne changent pas (avant, il était aussitôt remplacé)
ns:ApplyBuild(mm)
trees = ns:TalentTrees()
SCREEN = {}
check("autre spé choisie : son plan dépasse les points du jeu (un plan ne retire pas un talent appris)", ns:PlannedTotal(trees) > ns:TalentBudget())
check("autre spé choisie : gardée (talents inchangés depuis le choix), aucun message", ns:TalentPlanSync(trees) == false
  and ns:ChosenBuildKey() == "mm-group" and #SCREEN == 0)
ns:ShowHub("talents"); WFOHubFrame.talTab = "builds"
ns:ShowHub("talents")
check("page « Talents conseillés » : le build choisi est montré", tostring(WFOHubFrame.pageSub._text):find(mm.name, 1, true) ~= nil
  and ns:ChosenBuildKey() == "mm-group")
ns:ApplyBuild(raid)
ns:ShowHub("talents")
check("puis un autre build du menu : montré à son tour", tostring(WFOHubFrame.pageSub._text):find(raid.name, 1, true) ~= nil
  and ns:ChosenBuildKey() == "bm-group")
-- Tes talents changent ensuite (respé, nouveau point) : le choix périmé est remplacé par le build le plus proche
ns:ApplyBuild(mm)
local t2 = {}
for e, r in pairs(raidTarget) do t2[e] = r end
for e, r in pairs(t2) do if r > 0 then t2[e] = r - 1; break end end
learn(t2)
trees = ns:TalentTrees()
SCREEN = {}
check("talents changés depuis le choix : autre spé remplacée par le build le plus proche", ns:TalentPlanSync(trees, true) == true
  and ns:ChosenBuildKey() ~= "mm-group")
learn(raidTarget)
trees = ns:TalentTrees()
ns:TalentPlanSync(trees, true)
WFOHubFrame.talTab = "trees"; WFOHubFrame:Hide()

-- 2) Plan qui tient dans les points : rien n'est touché
SCREEN = {}
check("plan à jour : rien de changé, aucun message", ns:TalentPlanSync(trees) == false and #SCREEN == 0)

-- 3) Page Talents : plan affiché = talents, build montré = le plus proche
ns:ApplyBuild(grp)
ns.db.talentBuild = nil
ns:ShowHub("talents")
local sub = WFOHubFrame.pageSub._text or ""
print("  page :", sub)
check("page : « Tes talents : 31/20/0 · 51 / 51 points », rien à placer", sub:find("51 / 51 points", 1, true) ~= nil and not sub:find("à placer", 1, true))
ns.db.talentBuild = nil
local fb, pct = ns:FollowedBuild(ns:ClassBuilds(), ns:TalentTrees())
check("sans choix : build le plus proche de tes talents (raid), pas le premier de la liste", fb == raid and pct >= 99.9)
WFOHubFrame.talTab = "builds"
ns:ShowHub("talents")
local bsub = WFOHubFrame.pageSub._text or ""
print("  builds :", (bsub:gsub("\n.*", "")))
check("onglet « Talents conseillés » : build de tes talents, 100 %, rien en vert ni en rouge", bsub:find(raid.name, 1, true) ~= nil
  and bsub:find("100 %", 1, true) ~= nil and bsub:find("0 à prendre", 1, true) ~= nil and bsub:find("0 en trop", 1, true) ~= nil)
local ord, first = 0, nil
for e, o in pairs(WFOHubFrame.talGrid.order or {}) do ord = ord + 1; if o[1] == 10 then first = e end end
check("talents conseillés : niveau de chaque talent du build (1er point au niveau 10)", ord > 10 and first ~= nil)
WFOHubFrame.talTab = "trees"

-- 4) Talents qui ne suivent aucun build à 100 % : le plan reprend tes talents tels quels
local moved = {}
for e, r in pairs(raidTarget) do moved[e] = r end
local drop
for e, r in pairs(moved) do if r == 1 and e.tier >= 3 then drop = e; break end end
if drop then
  moved[drop] = nil
  for _, t in ipairs(ns:TalentTrees()) do
    if t.tab == 3 then
      for _, e in ipairs(t.talents) do if e.tier == 1 and e.max >= 1 then moved[e] = 1; break end end
    end
  end
end
-- (Précision choisie autrefois, puis tes talents ont changé : le choix est périmé)
ns:ApplyBuild(mm)
learn(moved)
trees = ns:TalentTrees()
ns:TalentPlanSync(trees, true)
trees = ns:TalentTrees()
check("talents hors build : plan = talents appris", drop ~= nil and ns:PlannedTotal(trees) == 51 and #ns:TalentNext(trees) == 0)

-- 5) Aucun build choisi : build suivi = le plus proche de tes talents, plan périmé remis sans message
learn(raidTarget)
ns:ApplyBuild(grp)
ns.db.talentBuild = nil
SCREEN = {}
trees = ns:TalentTrees()
ns:TalentPlanSync(trees, true)
local fb = ns:FollowedBuild(ns:ClassBuilds(), trees)
local pct = fb and ns:BuildMatch(fb, trees) or 0
print("  build suivi :", fb and fb.name or "?", pct)
check("build suivi : celui de tes talents, 100 %", fb and fb.name == raid.name and pct >= 99.5)
check("aucun message pendant la remise du plan", #SCREEN == 0)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) else print("PLAN DE TALENTS OK") end
