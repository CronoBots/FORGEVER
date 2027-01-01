-- Objectifs écrits comme des quêtes (ButsOu.lua, ButsApprendre.lua, ButsFiche.lua, HubQuetesClasse.lua, HubReputations.lua) :
-- chaque matière dit où la prendre et ce qu'elle coûte ; maître de classe, arme, talents, recette, quête de classe ; la page.
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(l, ok, v) print((ok and "OK     " or "ÉCHEC  ") .. l .. (ok and "" or "  → " .. tostring(v))); if not ok then fails = fails + 1 end end
local G = ns.Goals
ns:SetConfort("goals", true)
for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
local MAP, BAG, AH, RANKS, T = 1454, {}, {}, {}, 5000
C_Map.GetBestMapForUnit = function() return MAP end
C_Map.GetMapInfo = function(m) return { name = "Carte " .. tostring(m), mapID = m } end
GetTime = function() return T end
UnitFactionGroup = function() return "Horde" end
ns.OwnedCount = function(_, id) return BAG[id] or 0 end
ns.AHPrice = function(_, id) return AH[id] end
ns.MyProfessionRanks = function() return RANKS end
ns.RecipeKnown = function(_, e) return e.known_ == true end
local function text(o) local t = {}; for i, s in ipairs(o.steps) do t[i] = (o.now == i and "> " or "") .. s.text .. (s.need and (" " .. tostring(s.cur) .. "/" .. s.need) or "") .. (s.where and (" [" .. s.where .. "]") or "") end return table.concat(t, " | ") end
local function goal(kind, id) for _, g in ipairs(G.list()) do if g.kind == kind and g.id == id then return g end end end

-- Une matière
local s = G.mat(14341, 2) -- fil runique : marchand
check("fil runique : chez un marchand, avec sa place", s.how == "shop" and s.at and s.where:find("^Chez : ") and s.need == 2 and not s.done, s.where)
check("… et sans coordonnées dans la ligne", not s.where:find("%(%d"), s.where)
AH[14047] = 1500; G.forgetWhere()
s = G.mat(14047, 20, 5) -- étoffe runique : tombe partout
check("étoffe runique : le marché, et le prix de ce qui manque", s.how == "ah" and s.cost == 15 * 1500 and s.cur == 5, tostring(s.how) .. " " .. tostring(s.cost))
AH[14048] = 9000; G.forgetWhere(); s = G.mat(14048, 8)
check("rouleau d'étoffe (il se fabrique) : pas de monstre cité", s.how == "ah", s.how)
AH[13463] = 800; G.forgetWhere(); s = G.mat(13463, 4) -- feuillerêve
check("herbe, sans l'herboristerie : le marché", s.how == "ah", s.how)
RANKS[182] = 300; G.forgetWhere(); s = G.mat(13463, 4)
check("herboriste : où la récolter, avec un point", s.how == "gather" and s.at and ns.isNum(s.at.x) and s.where:find("À récolter", 1, true), s.where)
s = G.mat(14047, 3, 4); check("assez : rien à chercher", s.done and s.at == nil and s.cost == nil)

-- Ce que tant de monstres laissent, sans prix connu : la meilleure zone, et ses monstres sur la carte
AH[14047] = nil; G.forgetWhere(); s = G.mat(14047, 20)
check("étoffe runique sans prix : la meilleure zone à ton niveau", s.how == "farm" and s.at and s.where:find("^Sur : "), tostring(s.how) .. " " .. tostring(s.where))
if s.at then
  local p = G.spots(14047, s.at.map)
  check("ses monstres sur la carte, avec leur taux", #p >= 1 and p[1].chance and p[1].chance > 0, #p)
end
check("… et aucun sur une carte où il n'y en a pas", #G.spots(14047, 1457) == 0)
local z = ns.GatherZones(13463).zones[1]
check("herboriste : chaque plante de la zone sur la carte", #G.spots(13463, z.map) >= 8, #G.spots(13463, z.map))
RANKS[182] = nil; check("sans le métier : aucune plante", (function() for _, p in ipairs(G.spots(13463, z.map)) do if p.small then return false end end return true end)()); RANKS[182] = 300

-- L'étape en cours : ce qui est dans ta zone d'abord, sans sauter pendant qu'on y va
local st = { { text = "a", any = true, item = 1, at = { map = 1, x = 1, y = 1 } }, { text = "b", any = true, item = 2, at = { map = 1454, x = 1, y = 1 } }, { text = "c" } }
check("la matière de ta zone passe d'abord", G.pick(st) == 2)
st[2].done = true; check("prise : la suivante", G.pick(st) == 1)
st[1].done = true; check("toutes prises : la suite", G.pick(st) == 3)

-- Le maître de classe
local P = { now = {}, pet = {}, cost = 0, petCost = 0, pct = 0, petPct = 0 }
ns.TrainerPlan = function() return P end
check("rien à apprendre : rien à suivre", #G.trainerTodo() == 0 and G.add("cls", "class") == false)
for i, id in ipairs({ 25296, 20190, 13544, 14325, 19801 }) do P.now[i] = { id = id, lvl = 60, cost = 20000 } end
P.cost = 100000
GetMoney = function() return 30000 end
check("sorts à apprendre : on peut les suivre", G.trainerTodo()[1] == "class" and G.add("cls", "class"))
local o = G.steps(goal("cls", "class"))
check("d'abord le maître de ta classe, avec la flèche", o.now == 1 and o.steps[1].text:find("^Va voir ") and o.at and ns.isStr(o.at.label), text(o))
check("l'or qui manque est dit", o.steps[2].text:find("Or qu'il te faut", 1, true) and o.steps[2].tip:find("Il te manque", 1, true))
check("bloc court, liste complète sur la page", #o.steps == 6 and #G.allSteps(o) == 7 and o.steps[6].quiet, #o.steps .. " " .. #G.allSteps(o))
P.now = {}; G.refresh(); check("tout appris : atteint", goal("cls", "class").done)
G.remove("cls", "class")

-- Une maîtrise d'arme
local arm
for _, w in ipairs(ns:WeaponsToLearn(true)) do if not w.known then arm = w end end
check("une maîtrise à apprendre, et son maître", arm and G.add("arme", arm.id) and G.steps(goal("arme", arm.id)).at ~= nil, arm and text(G.steps(goal("arme", arm.id))))
if arm then G.remove("arme", arm.id) end

-- Le plan de talents
local trees = ns.TalentClassTrees("HUNTER")
local code, max
for k, e in pairs(trees.all) do if (e.row or e.y or 1) == 1 and (e.max or 0) >= 5 and not code then code, max = k, e.max end end
ns.TalentPlanOf = function() return { order = { code, code, code } }, 1 end
ns.TalentMineByCode = function() return { [code] = 1 } end
UnitLevel = function() return 11 end
check("plan de talents : suivi", G.add("tal", "plan"))
o = G.steps(goal("tal", "plan"))
check("points placés, puis le point du moment, puis le suivant avec son niveau", o.steps[1].cur == 1 and o.steps[1].need == 3 and o.now == 2 and o.steps[2].text:find("^Place un point : ") and o.steps[3].text:find("^Niveau 12 : "), text(o))
ns.TalentMineByCode = function() return { [code] = 3 } end
G.refresh(); check("plan fini : atteint", goal("tal", "plan").done); G.remove("tal", "plan")
UnitLevel = function() return 60 end

-- Une recette
check("recette suivie", G.add("craft", 18455)) -- sac sans fond
o = G.steps(goal("craft", 18455))
check("ses matières avec leur compte, puis la fabrication", o.steps[1].need and o.steps[#o.steps].text:find("^Fais%-la fabriquer"), text(o))
BAG[14156] = 1; G.refresh(); check("le sac est là : atteint", goal("craft", 18455).done, text(G.steps(goal("craft", 18455)))); G.remove("craft", 18455)

-- La carte : les endroits de tout ce qui manque, l'étape en cours en grand
AH[14048], BAG[14156] = nil, nil
G.add("craft", 18455); o = G.steps(goal("craft", 18455))
local placed = o.at and G.mapSpots(o.at.map) or {}
check("carte : l'étape en cours y est", #placed >= 1, text(o))
local big; for _, d in ipairs(placed) do if d.size >= 22 and d.step == o.steps[o.now] then big = d end end
check("… en grand, avec son objectif", big and big.g == goal("craft", 18455), #placed)
G.remove("craft", 18455); check("rien de suivi : rien sur la carte", not o.at or #G.mapSpots(o.at.map) == 0)

-- Une suite de quêtes de classe : le donneur de ton camp
local DONE, ON = {}, {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return DONE[q] == true end
C_QuestLog.IsOnQuest = function(q) return ON[q] == true end
C_QuestLog.IsComplete = function() return false end
local first
for _, m in ipairs(ns.CLASS_QUESTS.HUNTER) do if m[4]:find("^8151/") then first = 8151 end end
check("suite du temple d'Atal'Hakkar : suivie", first and G.add("cq", first))
o = G.steps(goal("cq", first))
check("Horde : son donneur à Orgrimmar, pas à Hurlevent", o.at and o.at.map == 1454, text(o))
check("combien de quêtes dans la suite", o.steps[2].cur == 0 and o.steps[2].need == 4, text(o))
ON[8151] = true; G.forget(); o = G.steps(goal("cq", first)); check("prise : la faire", o.steps[1].text:find("^Fais « "), text(o))
C_QuestLog.IsComplete = function() return true end
G.forget(); o = G.steps(goal("cq", first)); check("finie : la rendre", o.steps[1].text:find("^Rends « "), text(o))
DONE[8232] = true; G.refresh(); check("dernière rendue : atteint", goal("cq", first).done); G.remove("cq", first)

-- Réputation : les meilleures façons
local best = ns.RepBest(529, 6, 3000, 12000)
check("Aube d'argent : ce qui s'échange et ce qui se tue", #best >= 2 and best[1].need and best[#best].text:find("^Tue : "), #best)
local b1 = best[1]
check("combien il en faut pour le rang suivant", b1 and b1.need > 1 and b1.tip:find("rang suivant", 1, true), b1 and b1.tip)
if b1 then BAG[b1.item] = b1.need; local b = ns.RepBest(529, 6, 3000, 12000)[1]; check("de quoi échanger : là où le rendre", b.item == b1.item and b.at and b.where:find("^À rendre à "), b.where) end
check("Exalté : plus rien", #ns.RepBest(529, 8, 0, 0) == 0)
-- (01/01/2027, « peau de yéti parfaite : 0/202, terminé ? ») Une trouvaille rare n'est pas un moyen de monter : seulement si tu en as une
do
  local function yeti() for _, st in ipairs(ns.RepBest(81, 7, 840, 21000)) do if st.item == 18972 then return st end end end
  local cloth = false
  for _, st in ipairs(ns.RepBest(81, 7, 840, 21000)) do if st.item == 14047 then cloth = true end end
  check("Thunder Bluff : l'étoffe runique, pas la peau de yéti", cloth and not yeti())
  BAG[18972] = 1; check("une peau dans les sacs : à rendre à Jangdor", yeti() and yeti().where:find("Jangdor", 1, true)); BAG[18972] = nil
  local was = C_QuestLog.IsQuestFlaggedCompleted
  C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == 7738 end
  BAG[18972] = 1; check("déjà rendue d'après le jeu : jamais", not yeti()); BAG[18972] = nil
  C_QuestLog.IsQuestFlaggedCompleted = was
end

-- La page
AH[14344], AH[16204], AH[16203] = 50000, 9000, 60000
ns.EnchantAdvice = function() return { { slot = 5, status = "missing", best = { spell = 20025, effect = 1891, stats = { AGI = 4 }, name = "x" } } } end
ns.EnchantPick = function(_, x) return x.best end
ns.EnchantNeeds = function() return { rows = { { id = 14344, n = 4, have = 1 }, { id = 16204, n = 15, have = 0 } } } end
ns.EnchantMakers = function() return {} end
G.forgetWhere(); G.add("ench", 5)
local g = goal("ench", 5)
G.sheet(g)
local W = ns._GoalSheet
check("la page s'ouvre : nom, étapes, récompense", W.win():IsShown() and W.rows[1].text:GetText():find("1/4", 1, true) and W.win().gift:IsShown(), W.rows[1].text:GetText())
check("le coût de ce qui manque", W.win().cost:IsShown() and W.win().cost:GetText():find("^Coût : "), W.win().cost:GetText())
local went
ns.GoTo = function(m, x, y, l) went = l; return true end
W.rows[1]:GetScript("OnClick")(W.rows[1])
check("clic sur une étape : la flèche y va", went ~= nil, went)
W.rows[1]:GetScript("OnEnter")(W.rows[1])
do -- (comme une vraie quête : ne plus suivre la garde, abandonner la retire)
  local w = W.win()
  w.stop:GetScript("OnClick")(w.stop)
  check("« Ne plus suivre » : gardé dans le journal, page ouverte, le bouton propose « Suivre »", not G.has("ench", 5) and G.get("ench", 5) == g and w:IsShown() and w.stop:GetText() == "Suivre", w.stop:GetText())
  w.stop:GetScript("OnClick")(w.stop); check("« Suivre » : il revient", G.has("ench", 5) and w.stop:GetText() == "Ne plus suivre")
  w.drop:GetScript("OnClick")(w.drop); check("« Abandonner » demande d'abord", G.has("ench", 5) and w.drop:GetText() == "Sûr ?", w.drop:GetText())
  RunTimers(); check("sans réponse : la question s'efface", w.drop:GetText() == "Abandonner")
  w.drop:GetScript("OnClick")(w.drop); w.drop:GetScript("OnClick")(w.drop)
  check("deuxième clic : abandonné, page fermée", not G.get("ench", 5) and not w:IsShown())
end
-- Une ligne « où » sous l'étape en cours, à l'écran
G.add("ench", 5); g = goal("ench", 5)
ns._GoalsScreen.redraw()
local function shown() local t = {}; for _, b in ipairs(ns._GoalsScreen.blocks) do if b.btn.goal == g then for _, l in ipairs(b.lines) do if l:IsShown() then t[#t + 1] = l:GetText() end end end end return table.concat(t, "|") end
check("à l'écran : quoi faire, combien et où, sous l'étape en cours", shown():find("Achètes%-en %d+ à l'hôtel des ventes"), shown())
ns:SetConfort("goalsWhere", false); ns._GoalsScreen.redraw()
check("coupé : plus de ligne", not shown():find("hôtel des ventes", 1, true), shown())
ns:SetConfort("goalsWhere", true)
-- Les boutons des pages
check("bouton d'une page : suivre, puis ne plus suivre", G.toggleLabel("ench", 5) == "Ne plus suivre" and G.toggle("ench", 5) == false and not G.has("ench", 5) and G.toggle("ench", 5) == true)
if fails > 0 then error(fails .. " échec(s)") end
print("GUIDE : OK")
