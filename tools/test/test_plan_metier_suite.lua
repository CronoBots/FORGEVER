-- Monter son métier, suite : marge « 9 fois sur 10 », composants de tes autres personnages, fabriquer ou acheter tout fait,
-- patron déjà à toi, prix du maître et stock des marchands appris en jeu, objectif gardé, étape marquée faite, « Fabriquer »
-- qui s'arrête à la fin de l'étape
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local PROFS = { [197] = { "Couture", 1, 75 } }
ns.MyProfessions = function()
  local t = {}
  for l, p in pairs(PROFS) do t[#t + 1] = { name = p[1], rank = p[2], max = p[3], skillLine = l, icon = 1 } end
  return t
end
UnitLevel = function() return 60 end
local KNOWN = { [2963] = true } -- (rouleau d'étoffe de lin : su dès le début)
ns.TrainerKnown = function(s) return KNOWN[s] or false end
local P = { [2996] = 200, [2589] = 40, [2592] = 120, [4306] = 350, [4338] = 400, [14047] = 500, [14048] = 2600, [2318] = 50, [2319] = 150, [4234] = 200, [4304] = 300 }
function ns:AHPrice(id) return P[id] or (id > 12000 and 3000 or id > 4000 and 900) or 60 end
local HAVE = {}
function ns:OwnedCount(id) return HAVE[id] or 0 end
local ALTS = {}
function ns:ItemCounts(id) return ALTS[id] and { { who = "Autre-Royaume", bags = ALTS[id], bank = 0, worn = 0, ah = 0, mail = 0 } } or {} end

-- Marge : assez 9 fois sur 10, plus que la moyenne ; sans le réglage, la moyenne
local p = ns:SkillPlan(197, 1, 75, 300)
local more, avg, n = false, 0, 0
for _, st in ipairs(p.steps) do
  if st.kind == "craft" and not st.tool then
    avg, n = avg + st.avg, n + st.n
    if st.n > st.avg then more = true end
    if st.n < st.avg then more = false; break end
  end
end
check("marge : plus de fabrications prévues que la moyenne", more and n > avg, n .. "/" .. avg)
local e = ns:RecipeBySpell(2963)
local a1, v1 = ns.SkillUpCrafts(e, 1, 25)
local a2, v2 = ns.SkillUpCrafts(e, 30, 45)
check("orange : pas de hasard, jaune : de la variance", a1 == 24 and v1 == 0 and a2 > 15 and v2 > 0, a1 .. " " .. v1 .. " " .. a2 .. " " .. v2)
ns:SetConfort("planMargin", false)
local q = ns:SkillPlan(197, 1, 75, 300)
local same = true
for _, st in ipairs(q.steps) do if st.kind == "craft" and not st.tool and st.n ~= st.avg then same = false end end
check("sans la marge : le nombre moyen", same and q.crafts < p.crafts, q.crafts .. "/" .. p.crafts)
ns:SetConfort("planMargin", true)

-- Composants de tes autres personnages : comptés, sauf si tu ne le veux pas
local mats = ns:PlanShopping(ns:SkillPlan(197, 1, 75, 75))
local lin; for _, m in ipairs(mats) do if m.id == 2589 then lin = m end end
ALTS[2589] = 30
local mats2 = ns:PlanShopping(ns:SkillPlan(197, 1, 75, 75))
local lin2; for _, m in ipairs(mats2) do if m.id == 2589 then lin2 = m end end
check("autres personnages : leurs étoffes comptent", lin2 and lin2.have == 30 and lin2.others == 30 and lin2.miss == math.max(0, lin.miss - 30), lin2 and lin2.have)
ns:SetConfort("planAlts", false)
local total = ns:PlanOwned(2589)
check("réglage coupé : seulement ce personnage", total == 0, total)
ns:SetConfort("planAlts", true); ALTS = {}

-- Fabriquer ou acheter tout fait : au moins cher, ou à ton choix
P[2996] = 10 -- (rouleau d'étoffe de lin presque donné à l'HV)
p = ns:SkillPlan(197, 1, 75, 150)
local c = p.choice[2996]
check("rouleau de lin moins cher tout fait : acheté", c and not c.made and p.src[2996] ~= "made", c and tostring(c.made))
ns.PlanPrep()[2996] = "craft"
p = ns:SkillPlan(197, 1, 75, 150)
check("à ton choix : fabriqué quand même", p.src[2996] == "made" and p.choice[2996].want == "craft", p.src[2996])
ns.PlanPrep()[2996] = nil; P[2996] = 200
p = ns:SkillPlan(197, 1, 75, 150)
check("plus cher tout fait : fabriqué", p.src[2996] == "made")
ns.PlanPrep()[2996] = "buy"
p = ns:SkillPlan(197, 1, 75, 150)
check("à ton choix : acheté tout fait", p.src[2996] ~= "made")
ns.PlanPrep()[2996] = nil

-- Patron déjà à toi : gratuit
local book
for _, x in ipairs(ns:RecipeBook(197)) do
  if x.r and x.r.teach and x.r.src:find("v", 1, true) and (x.skill or 0) < 200 and not x.r.rank then book = x break end
end
if book then
  P[book.r.teach] = 50000
  local function learnOf(pl) for _, st in ipairs(pl.steps) do if st.e == book then return st end end end
  HAVE[book.r.teach] = 1
  local withBook = ns:SkillPlan(197, math.max(1, book.skill), 300, 300)
  local st = learnOf(withBook)
  check("patron dans tes sacs : il ne coûte rien", not st or (st.learn == 0 and (not st.new or st.how == "bag")), st and (st.learn .. " " .. tostring(st.how)))
  HAVE[book.r.teach] = nil; P[book.r.teach] = nil
else check("patron dans tes sacs : une recette à patron pour essayer", false) end

-- Prix du maître lu chez lui : il remplace celui des données
local tspell
for _, x in ipairs(ns:RecipeBook(197)) do if x.r and x.r.src:find("t", 1, true) and (x.r.cost or 0) > 0 and (x.skill or 0) > 1 then tspell = x break end end
ns.db.trainerCost = { [tspell.spell] = 7 }
check("prix vu chez le maître", ns.TrainerCostSeen(tspell.spell) == 7)
ns.db.trainerCost = nil
-- Lu dans la fenêtre du maître : GetTrainerServiceCost
do
  local t = ns:ProfTrainers("Couture")[1]
  local realGUID = UnitGUID
  UnitGUID = function(u) if u == "npc" then return "Creature-0-0-0-0-" .. t.id .. "-0" end return realGUID(u) end
  GetNumTrainerServices = function() return 1 end
  GetTrainerServiceInfo = function() return "Rouleau", "available", 1, 0, "" end
  GetTrainerServiceCost = function() return 95 end
  C_TooltipInfo = C_TooltipInfo or {}
  local realTip = C_TooltipInfo.GetTrainerService
  C_TooltipInfo.GetTrainerService = function() return { id = tspell.spell, lines = {} } end
  ns:ReadProfessionTrainer()
  check("fenêtre du maître : son prix est noté", ns.db.trainerCost and ns.db.trainerCost[tspell.spell] == 95, t and t.id)
  local pl = ns:SkillPlan(197, math.max(1, tspell.skill), 300, 300)
  local seen; for _, st in ipairs(pl.steps) do if st.e == tspell and st.learn > 0 then seen = st.learn end end
  check("et le plan le reprend", seen == nil or seen == 95, seen)
  UnitGUID = realGUID; C_TooltipInfo.GetTrainerService = realTip; ns.db.trainerCost = nil
end

-- Stock limité vu chez le marchand
ns.db.vendorLimited = nil
GetMerchantNumItems = function() return 2 end
GetMerchantItemLink = function(i) return i == 1 and "|Hitem:2320|h" or "|Hitem:2604|h" end
GetMerchantItemCostInfo = function() return 0 end
C_MerchantFrame = { GetItemInfo = function(i) return { price = 10, stackCount = 1, numAvailable = i == 1 and -1 or 5 } end }
ns:ScanMerchant()
check("stock du marchand : limité ou non", ns.VendorLimited(2604) == true and ns.VendorLimited(2320) == false)
C_MerchantFrame = { GetItemInfo = function() return { price = 10, stackCount = 1, numAvailable = -1 } end }
ns:ScanMerchant()
check("un marchand sans limite l'emporte", ns.VendorLimited(2604) == false)

-- Page : objectif libre gardé, étape marquée faite
ns:ShowHub("plan"); local hub = WFOHubFrame
local function rows() local t = {}; for _, r in ipairs(hub.rows) do if r:IsShown() and r.data then t[#t + 1] = r.data end end return t end
ns:OpenPlanPage(197)
local realAsk, asked = ns.Ask, nil
ns.Ask = function(o) asked = o end
local realChoice, picked = ns._ToolChoice, nil
ns._ToolChoice = function(i, label, choices, cur, onPick) if label == "Jusqu'à" then picked = { choices = choices, cur = cur, pick = onPick } end return realChoice(i, label, choices, cur, onPick) end
ns:ShowHub("profs")
check("jusqu'à : un choix « Autre… »", picked and picked.choices[#picked.choices][1] == "other", picked and #picked.choices)
picked.pick("other")
check("autre : la compétence se tape", asked and asked.edit ~= nil)
asked.onAccept("265")
check("objectif libre gardé pour ce métier", ns.PlanTargets()[197] == 265 and picked.cur == 265, ns.PlanTargets()[197])
ns.Ask = realAsk
ns:ShowHub("profs")
check("toujours là en revenant", picked.cur == 265)
-- Vue « ce qu'il faut réunir » : fabriquer ou acheter
hub.planView = "shop"; ns:ShowHub("profs")
local choice; for _, d in ipairs(rows()) do if tostring(d.key):find("^planp:") then choice = d end end
check("composants fabriqués : fabriquer ou acheter, au choix", choice and choice.onClick and choice.right, choice and choice.title)
if choice then
  local id = tonumber(choice.key:match("planp:(%d+)"))
  local before = choice.right
  choice.onClick()
  local after; for _, d in ipairs(rows()) do if d.key == "planp:" .. id then after = d end end
  check("un clic : l'autre façon", after and after.right ~= before and ns.PlanPrep()[id] ~= nil, after and after.right)
  ns.PlanPrep()[id] = nil
end
hub.planView = "steps"
-- Suivre, puis marquer une étape faite d'un clic droit
ns:PlanGuideStart(197, 265); ns:ShowHub("profs")
local mark; for _, d in ipairs(rows()) do if tostring(d.key):find("^plan:") and d.onRightClick then mark = d break end end
check("plan suivi : clic droit pour marquer une étape faite", mark and mark.tip:find("faite", 1, true), mark and mark.tip)
local before = ns._PlanNow()
mark.onRightClick()
local skip = ns.PlanFollowed().skip
local any = false; for _ in pairs(skip or {}) do any = true end
check("étape marquée : le guide la passe", any and ns._PlanNow().step ~= before.step, before.step)
local again; for _, d in ipairs(rows()) do if d.key == mark.key then again = d end end
check("marquée : « fait », et à refaire d'un clic droit", again and again.right == "fait" and again.tip:find("remettre à faire", 1, true), again and again.right)
again.onRightClick()
check("remise à faire", ns._PlanNow().step == before.step)

-- « Fabriquer » s'arrête à la fin de l'étape
local openLine, crafts, stopped = 197, {}, 0
C_TradeSkillUI = C_TradeSkillUI or {}
C_TradeSkillUI.IsTradeSkillReady = function() return true end
C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionID = openLine } end
C_TradeSkillUI.CraftRecipe = function(s, n2) crafts[#crafts + 1] = { s, n2 } end
C_TradeSkillUI.StopRecipeRepeat = function() stopped = stopped + 1 end
C_TradeSkillUI.GetRemainingRecasts = function() return 5 end
local st1 = ns.PlanFollowed().steps[1].kind == "rank" and ns.PlanFollowed().steps[2] or ns.PlanFollowed().steps[1]
local r1 = ns:RecipeBySpell(st1.spell)
KNOWN[r1.spell] = true
for i = 1, #r1.reag, 2 do HAVE[r1.reag[i]] = 999 end
ns.RecipeCraftable = function() return 99 end
PROFS[197][2] = st1.from
local a = ns._PlanNow()
check("Fabriquer : toute l'étape d'un clic", a.button and a.button[1]:find("^Fabriquer") and a.button[3], a.button and a.button[1])
a.button[2]()
check("une série lancée", #crafts == 1 and crafts[1][2] > 1, crafts[1] and crafts[1][2])
PROFS[197][2] = st1.to - 1; FireEvent("SKILL_LINES_CHANGED")
check("pas encore au bout : elle continue", stopped == 0)
PROFS[197][2] = st1.to; FireEvent("SKILL_LINES_CHANGED")
check("fin de l'étape : la série s'arrête", stopped == 1)
FireEvent("SKILL_LINES_CHANGED")
check("une seule fois", stopped == 1)
ns:PlanGuideStop()
print(fails == 0 and "OK     monter son métier, suite" or ("ÉCHEC  " .. fails))
if fails > 0 then os.exit(1) end
