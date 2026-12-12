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
-- Lecture seule : un clic ne change rien, et les rangs montrés sont ceux appris
if trees[1] then
  local b = g.buttons[1]
  -- (le clic ne sert qu'au planificateur, Talents › Planifier)
  local before = b.e.rank
  if b._scripts and b._scripts.OnClick then b._scripts.OnClick(b, "LeftButton") end
  assert(not g.onTalentClick and b.e.rank == before, "un clic ne change rien")
  assert(b.rank._text == tostring(b.e.rank), "rang appris affiché")
end
local labels = {}
for _, bt in ipairs(WFOHubFrame.toolButtons) do if bt:IsShown() then labels[#labels + 1] = bt.text:GetText() end end
print("barre :", table.concat(labels, " | "))
assert((labels[1] == nil or labels[1] == "Afficher : mes talents") and #labels <= 1, "une seule liste")
print("sous-titre :", WFOHubFrame.pageSub._text)
assert((WFOHubFrame.pageSub._text or ""):find("Tes talents", 1, true), "sous-titre : tes talents")
print("OK arbres de talents")
-- Talents conseillés : arbres en comparaison (toi / build), sans clic, niveaux du build dans l'infobulle
if #ns:ClassBuilds() > 0 then
  WFOHubFrame.talTab = "builds"; ns:ShowHub("talents")
  assert(g.cmp, "arbres en mode comparaison")
  local diff = 0
  for _, b in ipairs(g.buttons) do if b._shown ~= false and b.e and b.rank._text and b.rank._text:find("/") then diff = diff + 1 end end
  print("sous-titre :", WFOHubFrame.pageSub._text, "| talents différents :", diff)
  local labels2 = {}
  for _, bt in ipairs(WFOHubFrame.toolButtons) do if bt:IsShown() then labels2[#labels2 + 1] = bt.text:GetText() end end
  print("barre :", table.concat(labels2, " | "))
  for _, l in ipairs(labels2) do assert(not l:find("Copier") and not l:find("Effacer") and not l:find("Suivre") and not l:find("Ordre"), "pas de bouton " .. l) end
  local withOrder = 0
  for e in pairs(g.order or {}) do withOrder = withOrder + 1 end
  print("talents avec leurs niveaux :", withOrder, "(arbre de test : noms inventés, absents du build)")
  print("OK build conseillé dessiné dans les arbres")
end
