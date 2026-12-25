dofile("tools/test/test_drakotan.lua")
-- Chaque classe : arbre de la fixture (client 1.60.1 70450) dans un C_Traits simulé, builds ForeverDB décodés
local ALL = dofile("tools/test/fixture_trees.lua")
local kept = 0
for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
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
  local trees = ns:TalentTrees()
  local fdb = ns:FdbBuilds(trees)
  local bad = 0
  for _, b in ipairs(fdb) do
    local seq, missing = ns:BuildSequence(b, trees)
    local m = 0 for _ in pairs(missing) do m = m + 1 end
    if #seq ~= 51 or m > 0 then bad = bad + 1; local k = {} for x in pairs(missing) do k[#k + 1] = x end; print("  ", b.key, #seq, table.concat(k, ", ")) end
  end
  print(string.format("%-8s gardés %2d  écartés %2d  séquences en erreur %d", class, #fdb, #(ns.db.talentBuildsRejected or {}), bad))
  kept = kept + #fdb
  assert(bad == 0, "ÉCHEC séquences de talents en erreur pour " .. class .. " : " .. bad)
end
assert(kept > 0, "ÉCHEC aucun build de talents gardé")
print("OK séquences de talents de toutes les classes")
