dofile("tools/test/test_drakotan.lua")
-- Talents conseillés du chasseur sur l'arbre actuel du jeu (après la refonte des talents) : chaque build du menu
-- (consensus des guides pour groupe, soins et tank ; ForeverDB pour la montée de niveau et le JcJ) se pose en entier
local fails = 0
local function check(label, ok) print((ok and "OK     " or "ÉCHEC  ") .. label); if not ok then fails = fails + 1 end end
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
  GetTreeCurrencyInfo = function() return { { quantity = 51, spent = 0 } } end,
}
local trees = ns:TalentTrees()
print("arbres", #trees, trees[1].name, trees[2].name, trees[3].name, "budget", ns:TalentBudget())
check("3 arbres, 51 points", #trees == 3 and ns:TalentBudget() == 51)

local builds = ns:ClassBuilds()
local bad, cons, keys = 0, 0, {}
for _, b in ipairs(builds) do
  local seq, missing = ns:BuildSequence(b, trees)
  local per = { 0, 0, 0 }
  for _, st in ipairs(seq) do per[st.t.tab] = per[st.t.tab] + 1 end
  local m = {}
  for k in pairs(missing) do m[#m + 1] = tostring(k) end
  local split = per[1] .. "/" .. per[2] .. "/" .. per[3]
  local ok = #seq == 51 and #m == 0 and split == b.split and not keys[b.key]
  keys[b.key] = true
  if b.consensus then cons = cons + 1 end
  if not ok then bad = bad + 1 end
  local first = {}
  for i = 1, 4 do if seq[i] then first[#first + 1] = seq[i].e.name .. " " .. seq[i].rank end end
  print(string.format("  %-10s %s %s %s · %s", b.key, ok and "OK " or "ERR", split, b.consensus and "consensus" or "ForeverDB",
    table.concat(first, ", ")))
end
check(#builds .. " builds au menu, tous posés en entier (51 points, répartition annoncée)", bad == 0 and #builds >= 9)
check("Maîtrise des bêtes, Précision, Survie : consensus des guides (3)", cons == 3 and keys["bm-group"] and keys["mm-group"] and keys["sv-group"])
check("montée de niveau et JcJ : ForeverDB", keys["bm-level"] and keys["mm-pvp"] and keys["sv-level"])

-- Consensus : posé dans l'ordre du build (arbre de la spé d'abord), 1er point au niveau 10, 51e au niveau 60
local bm
for _, b in ipairs(builds) do if b.key == "bm-group" then bm = b end end
local seq = ns:BuildSequence(bm, trees)
check("consensus Maîtrise des bêtes : les 31 premiers points dans son arbre", (function()
  for i = 1, 31 do if seq[i].t.tab ~= 1 then return false end end
  return true end)())

-- Plan suivi au niveau 60, puis page
ns:ApplyBuild(bm)
check("plan : 51 points", ns:PlannedTotal(trees) == 51)
ns:ShowHub("talents")
print("page", WFOHubFrame.pageSub._text)
WFOHubFrame:Hide()
local fdb = ns:FdbBuilds(trees)
check("builds ForeverDB : tous décodés sur l'arbre actuel (" .. #fdb .. ")", #fdb == 9 and #(ns.db.talentBuildsRejected or {}) == 0)
if fails > 0 then print("ÉCHEC " .. fails .. " vérification(s)") os.exit(1) else print("OK builds de talents du chasseur") end
