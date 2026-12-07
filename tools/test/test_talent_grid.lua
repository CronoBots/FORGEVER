dofile("tools/test/test_drakotan.lua")
local T = {
  { { "Esprit de l'aigle", 1, 1, 2, 5 }, { "Œil de faucon", 1, 2, 0, 5 }, { "Frénésie", 2, 1, 0, 3, pre = { 1, 1 } } },
  { { "Visée", 1, 1, 0, 5 }, { "Précision", 1, 2, 0, 5 }, { "Tir", 2, 2, 0, 1 } },
  { { "Piège", 1, 2, 0, 2 } },
}
ns.TraitTrees = function() return nil end
function GetNumTalentTabs() return 3 end
function GetTalentTabInfo(tab) return ({ "Maîtrise des bêtes", "Précision", "Survie" })[tab], "x", tab == 1 and 2 or 0, "bg" end
function GetNumTalents(tab) return #T[tab] end
function GetTalentInfo(tab, i) local t = T[tab][i]; return t[1], "icon", t[2], t[3], t[4], t[5] end
function GetTalentPrereqs(tab, i) local p = T[tab][i].pre; if p then return p[1], p[2], true end end
local trees = ns:TalentTrees()
print("arbres", #trees)
ns:ShowHub("talents")
assert(WFOHubFrame.talTab == "trees", "vue Arbres par défaut")
local g = WFOHubFrame.talGrid
local shown, total = 0, 0
for _, t in ipairs(trees) do total = total + #t.talents end
for _, b in ipairs(g.buttons or {}) do if b._shown ~= false and b.e then shown = shown + 1 end end
print("icônes", shown, "talents", total)
assert(#trees == 0 or shown == total, "une icône par talent")
-- clic : +1 prévu
if trees[1] then
  local b = g.buttons[1]
  local before = ns:PlannedRank(b.e)
  b._scripts.OnClick(b, "LeftButton")
  print("prévu", before, "->", ns:PlannedRank(b.e))
end
print("OK arbres de talents")
-- Builds conseillés : arbres en comparaison (toi / build), clic sans effet
if #ns:ClassBuilds() > 0 then
  WFOHubFrame.talTab = "builds"; ns:ShowHub("talents")
  assert(g.cmp, "arbres en mode comparaison")
  local diff = 0
  for _, b in ipairs(g.buttons) do if b._shown ~= false and b.e and b.rank._text and b.rank._text:find("/") then diff = diff + 1 end end
  print("sous-titre :", WFOHubFrame.pageSub._text, "| talents différents :", diff)
  local b = g.buttons[1]; local before = ns:PlannedRank(b.e)
  b._scripts.OnClick(b, "LeftButton")
  assert(ns:PlannedRank(b.e) == before, "pas de modification du plan en comparaison")
  WFOHubFrame.talTab = "order"; ns:ShowHub("talents")
  assert(not g.cmp or not g._shown, "ordre des points : liste")
  print("OK build conseillé dessiné dans les arbres")
end
