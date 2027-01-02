dofile("tools/test/test_drakotan.lua")
-- Arbres actuels du jeu : Volonté de fer (Guerrier) réduite de 5 à 3 rangs (build 71542). Les builds de ForeverDB qui en
-- prenaient plus restent proposés, avec leurs points en trop à placer, tant que
-- leurs talents restent accessibles ; un seul point impossible de plus écarte le build.
local ALL = dofile("tools/test/fixture_trees_live.lua")
for _, class in ipairs({ "WARRIOR" }) do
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
  local n, reduced, over = 0, 0, 0
  for _, b in ipairs(ns:FdbBuilds(trees)) do
    n = n + 1
    local sum = 0
    for _, x in ipairs(b.steps[60]) do sum = sum + x.rank; if x.rank > x.e.max then over = over + 1 end end
    assert(sum == 51 or sum == 50 or sum == 49, b.key .. " : " .. sum .. " points")
    if sum < 51 then reduced = reduced + 1 end
  end
  print(n .. " builds gardés, " .. reduced .. " réduits ; écartés : " .. table.concat(ns.db.talentBuildsRejected or {}, " ; "))
  -- Protection JcJ : un palier manque aux étapes basses, mais tous les points sont posés à l'étape 60 (25/12/2026)
  local r = ns.db.talentBuildsRejected or {}
  assert(#r == 0, "aucun build écarté")
  for _, b in ipairs(ns:FdbBuilds(trees)) do
    local seq, missing = ns:BuildSequence(b, trees)
    local sum, set = 0, {}
    for _, x in ipairs(b.steps[60]) do sum = sum + x.rank end
    for _, x in ipairs(seq) do set[x.e] = x.rank end
    assert(#seq == sum and next(missing) == nil, b.key .. " : tous les points posés")
    for _, x in ipairs(b.steps[60]) do assert(set[x.e] == x.rank, b.key .. " : " .. x.e.name) end
  end
  -- (depuis le 02/01/2027, ForeverDB a mis ses builds de guerrier à l'arbre actuel : plus rien à rogner ; un ancien l'est toujours)
  assert(reduced == 0 and over == 0, "builds du site à l'arbre actuel")
  local old, _, oldTotal, oldCut = ns:DecodeTalentString(trees, "0a9a63.35023210130015231-0505013-005")
  assert(old and oldCut == 2, "ancien build JcJ : Volonté de fer ramenée de 5 à 3")
  for _, x in ipairs(old) do assert(x.rank <= x.e.max, x.e.name) end
  -- Arbre trop changé : 4 points en trop, build écarté
  local t = { { tab = 1, talents = { { tier = 1, column = 1, max = 1, name = "A" }, { tier = 1, column = 2, max = 5, name = "B" } } } }
  assert(ns:DecodeTalentString(t, "1.55") == nil, "4 points en trop : refusé")
  local dec, _, total, cut = ns:DecodeTalentString(t, "1.35")
  assert(dec and dec[1].rank == 1 and total == 8 and cut == 2, "2 points en trop : ramenés au maximum")
end
print("OK test_talent_rangs_reduits")
