dofile("tools/test/test_drakotan.lua")
-- Arbre C_Traits simulé : 3 arbres de 2 colonnes x 2 paliers, une flèche
local N = {}
local id = 100
for t = 0, 2 do
  for row = 0, 1 do
    for col = 0, 1 do
      id = id + 1
      N[id] = { ID = id, posX = 1000 + t * 3600 + col * 600, posY = 2000 + row * 600, maxRanks = 5, activeRank = (t == 0 and row == 0) and 5 or 0,
        entryIDs = { id }, visibleEdges = {} }
    end
  end
end
N[101].visibleEdges = { { targetNode = 103 } }
C_ClassTalents = { GetActiveConfigID = function() return 7 end }
C_Traits = {
  GetConfigInfo = function(c) return { treeIDs = { 55 } } end,
  GetTreeNodes = function() local l = {} for k in pairs(N) do l[#l + 1] = k end table.sort(l) return l end,
  GetNodeInfo = function(c, i) return N[i] end,
  GetEntryInfo = function(c, e) return { definitionID = e } end,
  GetDefinitionInfo = function(d) return { overrideName = "Talent " .. d } end,
  GetTreeCurrencyInfo = function() return { { quantity = 46, spent = 5 } } end,
}
local trees = ns:TalentTrees()
print("arbres", #trees, "budget", ns:TalentBudget())
for _, t in ipairs(trees) do
  local s = {}
  for _, e in ipairs(t.talents) do s[#s + 1] = string.format("%s[p%d c%d %d/%d%s]", e.name, e.tier, e.column, e.rank, e.max, e.prereq and (" pre " .. e.prereq.tier .. "," .. e.prereq.column) or "") end
  print(t.name, t.spent, table.concat(s, " "))
end
ns:ShowHub("talents")
print("titre", WFOHubFrame.pageSub._text)

-- Colonne vide dans le 3e arbre : il doit rester un seul onglet (pas d'« Arbre 4 »)
N[200] = { ID = 200, posX = 1000 + 2 * 3600 + 3 * 600, posY = 2000, maxRanks = 1, activeRank = 0, entryIDs = { 200 }, visibleEdges = {} }
ns.gen = (ns.gen or 0) + 1
local t2 = ns:TraitTrees()
local names = {}
for _, t in ipairs(t2) do names[#names + 1] = t.name .. ":" .. #t.talents end
print("colonne vide", #t2, table.concat(names, " "))
assert(#t2 == 3, "un arbre coupé en deux par une colonne vide")
