dofile("tools/test/test_drakotan.lua")
-- Arbre réel du chasseur (tables du client) dans un C_Traits simulé
local F = dofile("tools/test/fixture_hunter_tree.lua")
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
  GetTreeCurrencyInfo = function() return { { quantity = 51, spent = 0 } } end,
}
local trees = ns:TalentTrees()
print("arbres", #trees, trees[1].name, trees[2].name, trees[3].name, "budget", ns:TalentBudget())
local bad = 0
for _, b in ipairs(ns.TALENT_BUILDS.HUNTER) do
  local seq, missing = ns:BuildSequence(b, trees)
  local per = { 0, 0, 0 }
  for _, st in ipairs(seq) do per[st.t.tab] = per[st.t.tab] + 1 end
  local m = {}
  for k in pairs(missing) do m[#m + 1] = k end
  local split = per[1] .. "/" .. per[2] .. "/" .. per[3]
  local ok = #seq == 51 and #m == 0 and split == b.split
  if not ok then bad = bad + 1 end
  print(string.format("%-8s %s points=%d split=%s (annoncé %s) manquants=%s", b.key, ok and "OK " or "ERR", #seq, split, b.split, table.concat(m, ",")))
  -- premiers points
  local first = {}
  for i = 1, 6 do if seq[i] then first[#first + 1] = seq[i].e.name .. " " .. seq[i].rank end end
  print("   10-15 :", table.concat(first, ", "))
end
print("builds en erreur", bad)
-- Plan suivi au niveau 60, puis page
ns:ApplyBuild(ns.TALENT_BUILDS.HUNTER[1])
print("plan total", ns:PlannedTotal(trees))
ns:ShowHub("talents")
print("page", WFOHubFrame.pageSub._text)
-- Chaque étape correspond exactement aux points du niveau (niveau - 9)
local diff = 0
for _, b in ipairs(ns.TALENT_BUILDS.HUNTER) do
  local seq = ns:BuildSequence(b, trees)
  for lvl, st in pairs(b.steps) do
    local want, got, nwant = {}, {}, 0
    for _, p in ipairs(st) do want[p[1]] = p[2]; nwant = nwant + p[2] end
    for i = 1, lvl - 9 do local s = seq[i]; if s then got[s.e.spell] = s.rank end end
    local same = nwant == lvl - 9
    for k, v in pairs(want) do if got[k] ~= v then same = false end end
    for k, v in pairs(got) do if want[k] ~= v then same = false end end
    if not same then diff = diff + 1; print("étape différente", b.key, lvl, "points de l'étape", nwant) end
  end
end
print("étapes non conformes", diff)
-- Builds ForeverDB décodés sur l'arbre du chasseur
local fdb = ns:FdbBuilds(trees)
print("builds ForeverDB gardés", #fdb, "écartés", #(ns.db.talentBuildsRejected or {}), table.concat(ns.db.talentBuildsRejected or {}, "; "))
local fbad = 0
for _, b in ipairs(fdb) do
  local seq, missing = ns:BuildSequence(b, trees)
  local m = 0 for _ in pairs(missing) do m = m + 1 end
  if #seq ~= 51 or m > 0 then fbad = fbad + 1; print("ERR", b.key, #seq, m) end
end
print("builds ForeverDB en erreur", fbad)
for _, b in ipairs(fdb) do if b.key == "sv-group" then
  local seq = ns:BuildSequence(b, trees)
  local t = {} for i = 1, #seq do local s = seq[i]; if s.rank == s.e.max or i == #seq then t[#t + 1] = s.e.name .. " " .. s.rank end end
  print("sv-group", b.split, table.concat(t, ", "))
end end
print("liste", #ns:ClassBuilds(), ns:ClassBuilds()[1].key)
