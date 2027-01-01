-- Arcanum conseillé sur le casque (01/01/2027, « pas de suivi/guide pour ceci ? ») : bouton « Suivre à l'écran » sur la
-- fiche, puis chaque étape de la quête du libram, avec le lieu le plus proche.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local G = ns.Goals
ns:SetConfort("goals", true)
for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
local BEST = { item = 11647, spell = 0, effect = 2543, stats = { AGI = 8 }, name = "x" }
ns.EnchantAdvice = function() return { { slot = 1, status = "missing", best = BEST } } end
ns.EnchantPick = function(_, x) return x.best end
ns.EnchantMakers = function() return {} end
ns.AHPrice = function(_, id) return id == 11737 and 500000 or nil end
local BAG, DONE, MAP, X, Y, FACTION, T = { [11754] = 1 }, {}, 1454, 0.5, 0.5, "Horde", 1000
ns.OwnedCount = function(_, id) return BAG[id] or 0 end
C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] == true end
C_Map.GetBestMapForUnit = function() return MAP end
C_Map.GetPlayerMapPosition = function() return { x = X, y = Y } end
UnitFactionGroup = function() return FACTION end
GetTime = function() return T end
ns:ShowHub("gear")
local hub = WFOHubFrame
local function panel() hub.selKey, hub.planTab = "slot:1", "detail"; ns:ShowHub("gear"); return hub.detail end
local p = panel()
check("fiche du casque : « Suivre à l'écran »", p.primary:IsShown() and p.primary.text:GetText() == "Suivre à l'écran", p.primary.text:GetText())
p.primary:GetScript("OnClick")(p.primary)
check("un clic : suivi", G.has("ench", 1))
local g = G.list()[1]
local function read() G.forget(); local o = G.steps(g); local t = {}; for i, s in ipairs(o.steps) do t[i] = (o.now == i and "> " or "") .. s.text .. (s.need and (" " .. s.cur .. "/" .. s.need) or "") end; return o, table.concat(t, " | ") end
local function now(o) return o.steps[o.now] end
local function byItem(o, id) for _, s in ipairs(o.steps) do if s.item == id then return s end end end
local o, s = read(); print("  " .. s)
-- (01/01/2027, « une étape réalisable plus proche doit être proposée avant ») En ville : le libram, à l'hôtel des ventes
check("à Orgrimmar : le libram d'abord, à l'hôtel des ventes", now(o).item == 11737 and o.at.map == 1454 and now(o).where:find("^Achète%-le à l'hôtel des ventes · environ ") ~= nil and now(o).buy == 1, now(o).where)
MAP, X, Y = 1448, 0.535, 0.834
o, s = read(); print("  " .. s)
check("les quatre matières, le diamant déjà là", byItem(o, 11737) and byItem(o, 11754).done and byItem(o, 11951).need == 4 and byItem(o, 11563).need == 4)
check("libram : son prix dans l'infobulle", byItem(o, 11737).tip:find("Hôtel des ventes", 1, true) ~= nil)
check("le libram passe après, et la livraison reste la dernière", o.now == 1 and byItem(o, 11737) ~= o.steps[1] and o.steps[#o.steps].text:find("Mathredis", 1, true) ~= nil)
check("à Gangrebois, Horde : d'abord la quête de Maybess Riverbreeze", now(o).where:find("Maybess", 1, true) and o.at.map == 1448 and o.at.x == 46.75, s)
check("fin : Mathredis, 30 po, et la caractéristique à choisir", o.steps[#o.steps].text:find("Mathredis Firestar, avec 30 po", 1, true) and o.steps[#o.steps].text:find("Agilité", 1, true) and o.steps[#o.steps].at.map == 1428, o.steps[#o.steps].text)
check("bloc court : les pylônes ne sont pas détaillés tant qu'on est aux plantes", not s:find("Collie", 1, true) and #o.steps <= 8, #o.steps)
FACTION = "Alliance"; o = read(); check("Alliance : Arathandris Silversky", now(o).where:find("Arathandris", 1, true) ~= nil and o.at.x == 54.15); FACTION = "Horde"
local onQuest = false
C_QuestLog.IsOnQuest = function(id) return onQuest and id == 4102 end
onQuest = true; BAG[11503] = 7
ns.QuestTitle = function(q) return q == 4102 and "Purifie Gangrebois" or "Quête n° " .. q end
o, s = read(); check("quête en cours : où tu en es, et son nom dessous", now(o).cur == 7 and now(o).where:find("Purifie Gangrebois", 1, true) ~= nil, now(o).where)
BAG[11503] = nil; o, s = read(); check("quête prise : quinze ambres de sang, au nord-est", now(o).item == 11503 and now(o).need == 15 and o.at.map == 1448 and o.at.x > 54 and o.at.y < 23, s)
BAG[11503] = 15; o, s = read(); check("ambre réuni : le rapporter à Maybess", now(o).text:find("Rapporte", 1, true) ~= nil and o.at.x == 46.75, s)
BAG[11503], onQuest = nil, false
o = read()
check("le bloc : deux étapes de la suite au plus ; la page : toutes, autant que la quête en demande", #o.steps <= 7 and #G.allSteps(o) >= #o.steps + 3, #o.steps .. "/" .. #G.allSteps(o))
do -- la carte montre tous les camps et toutes les plantes connues
  DONE[4102] = true; read(); G.forget()
  local n = 0; for _, d in ipairs(G.mapSpots(1448)) do if d.g == g and d.step.item == 11515 then n = n + 1 end end
  check("carte : tous les camps à fragments", n == 24, n); DONE[4102] = nil
end
DONE[4102] = true; o = read(); check("quête faite : 6 fragments d'âme", now(o).item == 11515 and now(o).need == 6 and o.at.x == 54.26 and o.at.y == 84.79, o.at.x) -- (le camp à côté du joueur, pas chez Maybess)
BAG[11515] = 6; o = read(); check("fragments réunis : les échanger", now(o).text:find("baumes", 1, true) ~= nil)
-- Avec un baume, à Gangrebois : la plante la plus proche ; une fois dessus, la suivante
BAG[11516], MAP, X, Y = 2, 1448, 0.41, 0.25
o = read(); check("baume en poche : la navetille la plus proche", now(o).item == 11951 and o.at.x == 40.56, o.at.x)
X, Y = 0.4056, 0.2110; o = read(); check("à 29 m : toujours elle, tu ne la vois pas encore", o.at.x == 40.56, o.at.x)
X, Y = 0.4056, 0.2035; o = read(); check("arrivé dessus : la flèche y reste", o.at.x == 40.56, o.at.x)
X, Y = 0.41, 0.25; o = read(); check("reparti : la suivante", o.at.x ~= 40.56, o.at.x)
T = T + 400; o = read(); check("pas encore repoussée : pas reproposée", o.at.x ~= 40.56, o.at.x)
-- (les trois places sûres visitées sans rien : les autres, annoncées comme possibles ; puis, le temps passé, la première)
X, Y = 0.5059, 0.1826; read(); T = T + 21; read(); X, Y = 0.4942, 0.1217; read(); T = T + 21; o = read()
check("toutes vides : un endroit possible, et il le dit", o.at.x == 45.19 and o.at.label:find("possible", 1, true) ~= nil, o.at.x)
X, Y = 0.41, 0.25
T = T + 2000; o = read(); check("le temps passé : de nouveau proposée", o.at.x == 40.56 and not o.at.label:find("possible", 1, true), o.at.x)
-- À Un'Goro : les cristaux, même si les tubercules manquent encore
MAP, X, Y = 1449, 0.45, 0.45
o, s = read(); check("à Un'Goro : d'abord les quêtes de J.D. Collie", now(o).text:find("Collie", 1, true) ~= nil and o.at.map == 1449, s)
DONE[4321] = true; o = read(); check("faites : 10 cristaux verts, sur la carte", now(o).item == 11185 and now(o).need == 10 and o.at.map == 1449)
BAG[11185], BAG[11184] = 10, 10
o = read(); check("cristaux réunis : le pylône est", now(o).item == 11563 and o.at.x == 77.16 and o.at.y == 49.98, o.at.x)
BAG[11951], BAG[11563] = 4, 4
o = read(); check("reste le libram à acheter : l'hôtel des ventes", now(o).item == 11737 and o.at and o.at.label == "Hôtel des ventes", o.at and o.at.label)
-- Rien ne clignote : entre deux endroits presque aussi proches, le choix d'avant tient ; nettement plus près, il change
do
  local A, B = { key = "a", at = { map = 1449, x = 40, y = 50 } }, { key = "b", at = { map = 1449, x = 60, y = 50 } }
  local gg, who = {}, nil
  MAP, X, Y = 1449, 0.48, 0.5; who = G.near(gg, { A, B }); check("le plus proche", who == 1)
  X = 0.51; who = G.near(gg, { A, B }); check("à peine plus près de l'autre : on ne change pas", who == 1)
  X = 0.57; who = G.near(gg, { A, B }); check("nettement plus près : on change", who == 2)
  MAP = 1454; check("pas de lieu connu : on garde", G.near(gg, { A, B }) == 2)
  check("acheter passe après ramasser", G.near({}, { { key = "x", late = true, at = { map = 1411, x = 1, y = 1 } }, A }) == 2)
end
-- En marchant : relu seulement après du chemin
do
  local ran, soon = 0, C_Timer.After
  MAP, X, Y = 1448, 0.3, 0.3; G.moved()
  check("sans bouger : rien n'est relu", G.moved() == false)
  X = 0.31; check("dix pas : rien non plus", G.moved() == false)
  X = 0.36; check("du chemin : relu", G.moved() == true)
  MAP, X, Y = 1449, 0.45, 0.45
end
-- Une quête du journal racontée par le jeu : chaque objectif, son compte, son lieu ; finie : à qui la rendre
do
  local isOn, objs, full, spot, turn = C_QuestLog.IsOnQuest, C_QuestLog.GetQuestObjectives, C_QuestLog.IsComplete, ns.QuestObjectiveSpot, ns.QuestTurnIn
  check("pas dans le journal : rien", G.questSteps(4285) == nil)
  C_QuestLog.IsOnQuest = function(q) return q == 4284 end
  C_QuestLog.IsComplete = function() return false end
  C_QuestLog.GetQuestObjectives = function() return { { text = "7/7 Cristal rouge", type = "item", finished = true, numFulfilled = 7, numRequired = 7 },
    { text = "Cristal bleu : 3/7", type = "item", finished = false, numFulfilled = 3, numRequired = 7 }, { text = "Pylône trouvé", type = "event", finished = false, numFulfilled = 0, numRequired = 1 } } end
  ns.QuestObjectiveSpot = function() return { map = 1449, x = 50, y = 60, text = "Cristal bleu : 3/7" } end
  local t = G.questSteps(4284)
  check("trois objectifs, celui qu'on sait situer d'abord", #t == 3 and t[1].text == "Cristal bleu" and t[1].cur == 3 and t[1].need == 7 and t[1].at.x == 50, t[1].text)
  check("le fini est coché, sans son compte dans le nom", t[2].text == "Cristal rouge" and t[2].done)
  check("« trouver » : pas de 0/1", t[3].text == "Pylône trouvé" and not t[3].need and not t[3].at)
  DONE[4321] = nil; BAG[11951], BAG[11563] = 4, nil; MAP, X, Y = 1449, 0.45, 0.45
  o = read(); check("les quêtes de J.D. Collie : ce qui reste, tout de suite", now(o).text == "Cristal bleu" and now(o).cur == 3, now(o).text)
  C_QuestLog.IsComplete = function() return true end
  ns.QuestTurnIn = function() return { map = 1449, x = 41.9, y = 2.7, name = "J.D. Collie" } end
  t = G.questSteps(4284); check("finie : à qui la rendre", #t == 1 and t[1].text:find("J.D. Collie", 1, true) == nil and t[1].at.y == 2.7 or t[1].text:find("^Rends"), t[1].text)
  C_QuestLog.IsOnQuest, C_QuestLog.GetQuestObjectives, C_QuestLog.IsComplete, ns.QuestObjectiveSpot, ns.QuestTurnIn = isOn, objs, full, spot, turn
  DONE[4321] = true; BAG[11563] = 4
end
-- Une étape choisie sur la page : la flèche y reste, même si une autre est plus près
do
  BAG[11951] = nil; MAP, X, Y = 1448, 0.41, 0.25; o = read()
  local pick; for _, st in ipairs(G.allSteps(o)) do if st.item == 11563 then pick = st end end
  BAG[11563] = 0; o = read(); for _, st in ipairs(G.allSteps(o)) do if st.item == 11563 then pick = st end end
  local go, WP = ns.GoTo, nil
  ns.GoTo = function(m, x, y) ns.GoLabel = { map = m, x = x, y = y }; WP = m; return true end
  C_Map.GetUserWaypoint = function() return ns.GoLabel and { uiMapID = ns.GoLabel.map, position = { x = ns.GoLabel.x / 100, y = ns.GoLabel.y / 100 } } end
  check("la page connaît le cristal", pick and pick.at and pick.at.map == 1449)
  G.go(g, true, nil, pick); G.refresh()
  check("étape choisie : la flèche reste à Un'Goro", WP == 1449 and G.guided() == g, WP)
  G.go(g, true); G.refresh()
  check("clic sur l'objectif : de nouveau la plus proche", WP == 1448, WP)
  ns.GoTo = go; ns.GoLabel = nil; G.guided()
  BAG[11951], BAG[11563] = 4, 4; MAP, X, Y = 1449, 0.45, 0.45
end

BAG[11737] = 1; o = read(); check("tout réuni : chez Mathredis", o.now == #o.steps and o.at.label == "Mathredis Firestar")
BAG[11647] = 1; o, s = read(); check("arcanum obtenu : l'utiliser sur la pièce", now(o).text:find("Utilise-le", 1, true) ~= nil and #o.steps == 2, s); BAG[11647] = nil
-- Tous les autres arcanums : des étapes lisibles, un lieu, et la fin de la quête
BAG, DONE, MAP = {}, {}, 1454
local bad
for _, id in ipairs({ 11642, 11622, 11643, 11644, 11645, 11646, 11648, 11649, 18329, 18330, 18331 }) do
  BEST = { item = id, spell = 0, effect = 2543, stats = {}, name = "x" }
  local oo, ss = read(); print("  " .. id .. " : " .. ss)
  if not (oo.at and oo.now and #oo.steps >= 5) then bad = id end
  for _, st in ipairs(oo.steps) do if not ns.isStr(st.text) or st.text == "" or st.text:find("|c", 1, true) then bad = id end end
end
check("chaque arcanum : étapes, étape en cours et lieu", bad == nil, bad)
-- La fiche une fois suivi
BEST = { item = 11647, spell = 0, effect = 2543, stats = { AGI = 8 }, name = "x" }; G.changed()
p = panel()
check("suivi : « M'y emmener », et « Ne plus suivre »", p.primary.text:GetText() == "M'y emmener" and p.third:IsShown() and p.third.text:GetText() == "Ne plus suivre à l'écran", p.primary.text:GetText())
check("verrouiller reste là", p.secondary:IsShown() and p.secondary.text:GetText():find("errouiller", 1, true) ~= nil)
p.third:GetScript("OnClick")(p.third)
check("plus suivi", not G.has("ench", 1) and hub.detail.primary.text:GetText() == "Suivre à l'écran")
ns:SetConfort("goals", false); p = panel()
check("réglage des objectifs coupé : le bouton d'avant", p.primary.text:GetText() == "Voir les BiS")
if fails > 0 then error(fails .. " échec(s)") end
print("OBJECTIFS, ARCANUMS : OK")
