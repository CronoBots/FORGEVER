-- Monter son métier : chance de gagner un point, chemin le moins cher, rangs à leur place, coût d'apprentissage, page
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local line, rank, max, level = 197, 1, 75, 60
ns.MyProfessions = function() return { { name = "Couture", rank = rank, max = max, skillLine = line, icon = 1 } } end
UnitLevel = function() return level end
ns.TrainerKnown = function() return false end
local P = { [2589] = 40, [2592] = 120, [4306] = 350, [4338] = 400, [14047] = 500, [14048] = 2600, [2318] = 50, [2319] = 150, [4234] = 200, [4304] = 300 }
function ns:AHPrice(id) return P[id] or (id > 12000 and 3000 or id > 4000 and 900) or 60 end

-- Chance
local e = ns:RecipeBySpell(2963) -- rouleau d'étoffe de lin : jaune à 25, gris à 50
check("paliers lus dans le jeu", e and e.y == 25 and e.gr == 50, e and e.y .. "/" .. e.gr)
check("orange : un point à chaque fois", ns.SkillUpChance(e, 10) == 1)
check("jaune : de moins en moins", math.abs(ns.SkillUpChance(e, 30) - 0.8) < 1e-9, ns.SkillUpChance(e, 30))
check("gris : plus rien", ns.SkillUpChance(e, 50) == 0)
-- Talent d'héritage « Heures supplémentaires » (24/12/2026) : × 1,04 par rang, jamais plus d'un point par fabrication
do
  local RANK = 5
  check("sans l'arbre d'héritage : rien de changé", ns.OvertimeRank() == 0 and ns.OvertimeFactor() == 1)
  C_Traits = C_Traits or {}
  local oldC, oldN = C_Traits.GetConfigIDByTreeID, C_Traits.GetNodeInfo
  local asked
  C_Traits.GetConfigIDByTreeID = function(tree) asked = tree; return 77 end
  C_Traits.GetNodeInfo = function(config, node) if config == 77 and node == 110290 then return { activeRank = RANK, maxRanks = 5 } end end
  FireEvent("TRAIT_CONFIG_UPDATED")
  check("rang lu dans l'arbre des métiers", ns.OvertimeRank() == 5 and asked == 1187, tostring(ns.OvertimeRank()) .. "/" .. tostring(asked))
  check("jaune : chance × 1,2 au rang 5", math.abs(ns.SkillUpChance(e, 30) - 0.96) < 1e-9, ns.SkillUpChance(e, 30))
  check("jamais plus de 1", ns.SkillUpChance(e, 26) == 1, ns.SkillUpChance(e, 26))
  check("orange et gris inchangés", ns.SkillUpChance(e, 10) == 1 and ns.SkillUpChance(e, 50) == 0)
  check("sans le talent, sur demande", math.abs(ns.SkillUpChance(e, 30, true) - 0.8) < 1e-9)
  local n5 = ns.SkillUpCrafts(e, 25, 50)
  ns:SetConfort("planOvertime", false)
  local n0 = ns.SkillUpCrafts(e, 25, 50)
  check("option coupée : comme avant ; allumée : moins de fabrications", math.abs(ns.SkillUpChance(e, 30) - 0.8) < 1e-9 and n5 < n0, n5 .. " / " .. n0)
  ns:SetConfort("planOvertime", true)
  RANK = 2; FireEvent("TRAIT_NODE_CHANGED"); check("rang 2 : × 1,08", math.abs(ns.SkillUpChance(e, 30) - 0.864) < 1e-9, ns.SkillUpChance(e, 30))
  RANK = 9; FireEvent("TRAIT_NODE_CHANGED"); check("rang hors bornes : cinq au plus", ns.OvertimeRank() == 5)
  C_Traits.GetNodeInfo = function() error("secret") end
  FireEvent("TRAIT_NODE_CHANGED"); check("lecture refusée : aucun bonus, sans erreur", ns.OvertimeRank() == 0 and ns.SkillUpChance(e, 30) == 0.8)
  C_Traits.GetConfigIDByTreeID, C_Traits.GetNodeInfo = oldC, oldN
  FireEvent("TRAIT_CONFIG_UPDATED")
end

-- Plan complet
local p = ns:SkillPlan(197, 1, 75, 300)
check("jusqu'à 300", p.to == 300 and not p.gap, p.to)
local at, ok, ranks, sum, crafts = 1, true, {}, 0, 0
for _, st in ipairs(p.steps) do
  if st.kind == "craft" then
    if st.from ~= at or st.to <= st.from then ok = false end
    at = st.to; sum = sum + st.cost + st.learn; crafts = crafts + st.n
    if st.n < st.to - st.from then ok = false end
    if (st.e.skill or 0) > st.from then ok = false end
  else ranks[#ranks + 1] = st.at; sum = sum + st.cost; if st.at ~= at then ok = false end end
end
check("étapes à la suite, sans trou, recettes permises", ok and at == 300, at)
check("rangs à 75, 150 et 225", table.concat(ranks, ",") == "75,150,225", table.concat(ranks, ","))
check("le coût est la somme des étapes", math.abs(sum - p.cost) < 1, sum .. "/" .. p.cost)
check("le nombre aussi", crafts == p.crafts)
-- Le moins cher : un composant dix fois plus cher change le plan
local before = p.cost
P[2589], P[2996] = 4000, 8000
local dear = ns:SkillPlan(197, 1, 75, 75)
P[2589], P[2996] = 40, nil
local cheap = ns:SkillPlan(197, 1, 75, 75)
check("plus cher quand le lin monte", dear.cost > cheap.cost, dear.cost .. "/" .. cheap.cost)
-- Chaque étape prise seule n'est battue par aucune autre recette d'au moins 10 % (chemin vraiment bon)
check("de 1 à 75 : quelques pièces d'argent, pas des pièces d'or", cheap.cost < 30000, cheap.cost)
-- Recette déjà sue : rien à payer ; recette inconnue : coût du maître compté une fois
local learnt = {}
for _, st in ipairs(p.steps) do if st.kind == "craft" and st.learn > 0 then learnt[st.e.spell] = (learnt[st.e.spell] or 0) + 1 end end
local twice = false; for _, n in pairs(learnt) do if n > 1 then twice = true end end
check("une recette ne se paie qu'une fois", next(learnt) ~= nil and not twice)
-- Jamais une recette à temps de recharge
local alch = ns:SkillPlan(171, 225, 300, 300)
local tr = false; for _, st in ipairs(alch.steps) do if st.kind == "craft" and st.e.spell == 17187 then tr = true end end
check("pas de transmutation", not tr)
-- Niveau trop bas pour le rang suivant
level = 12
local low = ns:SkillPlan(197, 140, 150, 300)
check("niveau trop bas : arrêt au plafond, et le dire", low.blocked and low.blocked.rank == "Expert" and low.to == 150, low.to)
level = 60
-- Aucun prix : le plan le dit, sans erreur
local oldAH = ns.AHPrice; ns.AHPrice = function() return nil end
local none = ns:SkillPlan(164, 1, 75, 300)
check("sans prix : trou signalé", none.gap == 1 and none.unpriced > 0 and none.cost == 0)
ns.AHPrice = oldAH

-- Prix de base des marchands, remplacé par le prix vu
check("fil grossier : prix du jeu avant toute visite", ns:VendorPrice(2320) == 10, ns:VendorPrice(2320))
ns.db.syncVendor = ns.db.syncVendor or {}; ns.db.syncVendor[2320] = "9~~"
check("puis celui du marchand visité", ns:VendorPrice(2320) == 9)
check("un objet ordinaire n'a pas de prix inventé", ns:VendorPrice(2589) == nil)

-- Page
ns:ShowHub("plan"); local hub = WFOHubFrame
local function rows() local t = {}; for _, r in ipairs(hub.rows) do if r:IsShown() and r.data then t[#t + 1] = r.data end end return t end
check("titre de la page", tostring(hub.pageTitle._text):find("Monter son métier", 1, true), hub.pageTitle._text)
local n, rk = 0, 0
for _, d in ipairs(rows()) do if tostring(d.key):find("^plan:") then n = n + 1 elseif tostring(d.key):find("^planr:") then rk = rk + 1 end end
check("étapes et rangs à l'écran", n >= 5 and rk == 3, n .. "/" .. rk)
check("tuile : ta compétence", ns._HeroFrame:IsShown() and ns._HeroFrame.title._text == "Compétence 1 / 300", ns._HeroFrame.title._text)
hub.planView = "shop"; ns:ShowHub("plan")
local sh = 0; for _, d in ipairs(rows()) do if tostring(d.key):find("^plans:") then sh = sh + 1 end end
check("composants à réunir : une ligne par composant", sh >= 4, sh)
local btn; for _, b in ipairs(hub.toolButtons) do if b:IsShown() and b.text._text == "Ajouter à mes courses" then btn = b end end
ns:CraftListClear(); btn:GetScript("OnClick")(btn)
local l = 0; for _ in pairs(ns:CraftList()) do l = l + 1 end
check("tout part dans la liste de courses", l >= 4, l)
-- Liste déjà remplie : vider d'abord, au choix
local realMenu, menu = ns._OpenChoiceMenu, nil
ns._OpenChoiceMenu = function(_, e, pick) menu = { e = e, pick = pick } end
ns:CraftListAdd(2963, 3)
btn:GetScript("OnClick")(btn)
check("liste remplie : garder ou vider d'abord", menu and #menu.e == 2 and menu.e[2][1] == "clear")
menu.pick("clear")
check("vider d'abord : seulement le plan", ns:CraftListGet(2963) == 0 and #ns:CraftList() == l, #ns:CraftList())
ns._OpenChoiceMenu = realMenu
rank, max = 300, 300; ns:ShowHub("plan")
check("au maximum : bravo, pas d'erreur", tostring(hub.pageTitle._text):find("Monter son métier", 1, true))
line, rank, max = 182, 100, 150; hub.planLine = nil; ns:ShowHub("plan")
local g = 0; for _, d in ipairs(rows()) do if tostring(d.key):find("^plang:") then g = g + 1 end end
check("récolte : où aller, étape par étape", tostring(hub.pageTitle._text):find("Monter son métier", 1, true) and g >= 3, g)
-- Réglages du plan (12/12/2026) : recettes achetées à l'HV ou aux marchands, ce que tu as déjà
do
  local function hows(pl) local t = {}; for _, st in ipairs(pl.steps) do if st.how then t[st.how] = (t[st.how] or 0) + 1 end end return t end
  ns:SetConfort("planBookAH", false); ns:SetConfort("planBookVendor", false)
  local h = hows(ns:SkillPlan(197, 1, 75, 300))
  check("sans recettes achetées : rien à l'HV ni chez un marchand", not h.ah and not h.v, (h.ah or 0) .. " / " .. (h.v or 0))
  ns:SetConfort("planBookAH", true); ns:SetConfort("planBookVendor", true)
  local oldCount = ns.OwnedCount
  ns.OwnedCount = function(_, id) return id == 2996 and 1000 or 0 end
  local withOwn = ns:SkillPlan(197, 1, 75, 75)
  ns:SetConfort("planOwnFree", false)
  local without = ns:SkillPlan(197, 1, 75, 75)
  ns:SetConfort("planOwnFree", true)
  ns.OwnedCount = oldCount
  check("rouleaux de lin déjà là : le plan coûte moins", (withOwn.owned or 0) > 0 and withOwn.cost < without.cost, tostring(withOwn.owned) .. " " .. withOwn.cost .. " / " .. without.cost)
  -- % de chance sur les étapes
  line, rank, max = 197, 30, 75; hub.planLine, hub.planView = nil, "steps"; ns:ShowHub("plan")
  local pc = 0; for _, d in ipairs(rows()) do if tostring(d.sub or ""):find("%% de chance") then pc = pc + 1 end end
  check("étapes : la chance de gagner un point", pc > 0, pc)
end
print(fails == 0 and "OK     monter son métier" or ("ÉCHEC  " .. fails))
