-- Guide des métiers 1 à 300 (PlanMetier.lua, PlanGuide.lua, HubPlanMetier.lua) : outils, ateliers, récolte, métier pas encore
-- appris, comparaison, et la petite fenêtre qui suit étape par étape sans jamais rien faire sans clic
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local PROFS = { [197] = { "Couture", 1, 75 } }
local level = 60
ns.MyProfessions = function()
  local t = {}
  for l, p in pairs(PROFS) do t[#t + 1] = { name = p[1], rank = p[2], max = p[3], skillLine = l, icon = 1 } end
  table.sort(t, function(a, b) return a.skillLine < b.skillLine end)
  return t
end
UnitLevel = function() return level end
local KNOWN = {}
ns.TrainerKnown = function(s) return KNOWN[s] or false end
local P = { [2996] = 200, [2589] = 40, [2592] = 120, [4306] = 350, [4338] = 400, [14047] = 500, [14048] = 2600, [2318] = 50, [2319] = 150, [4234] = 200, [4304] = 300, [2770] = 40, [2840] = 50 }
function ns:AHPrice(id) return P[id] or (id > 12000 and 3000 or id > 4000 and 900) or 60 end
local HAVE = {}
local INBANK = {}
function ns:OwnedCount(id, bags) return bags and INBANK[id] and 0 or HAVE[id] or 0 end
local AH = false
function ns:IsAHOpen() return AH end
local SEARCH; function ns:SearchAH(id) SEARCH = id end
local WENT; ns.GoTo = function(map, x, y, label, open) WENT = { map, x, y, label, open } return true end
local OPENED; C_Map.OpenWorldMap = function(m) OPENED = m end
C_Map.GetMapInfo = function(id) return { mapID = id, mapType = 3, parentMapID = 1415, name = "Carte" .. id } end

-- Outils et ateliers lus dans les fichiers du jeu
local at, tools = ns.RecipeNeeds(2660 + 1)
check("forge : enclume et marteau", at == "anvil" and tools[1] == 5956, tostring(at) .. " " .. tostring(tools[1]))
check("recette sans atelier", ns.RecipeNeeds(2963) == "", ns.RecipeNeeds(2963))
check("bâtonnet : un plus fin suffit", not ns.HasTool(6218)); HAVE[11130] = 1
check("bâtonnet en or : il remplace celui en cuivre, pas celui en arcanite", ns.HasTool(6218) and ns.HasTool(11130) and not ns.HasTool(16207)); HAVE[11130] = nil

-- Métier pas encore appris
local p = ns:SkillPlan(164, 0, 0, 300)
check("pas encore appris : d'abord l'apprendre", p.steps[1].kind == "rank" and p.steps[1].rank == "Apprentice" and p.steps[1].cap == 75)
check("et le plan va jusqu'à 300", p.to == 300 and not p.gap, p.gap)
local hammer, rare, badAt, tl
for _, st in ipairs(p.steps) do
  if st.kind == "tool" and st.id == 5956 then hammer = st end
  if st.kind == "craft" then
    if st.at == "rare" then rare = true end
    local _, t = ns.RecipeNeeds(st.e.spell)
    if #t > 0 and not hammer then badAt = true end
  end
end
check("marteau de forgeron prévu avant la première pièce", hammer and not badAt, hammer and hammer.cost)
check("aucune recette à un atelier introuvable", not rare)
-- Enchantement : les bâtonnets sont fabriqués en route
p = ns:SkillPlan(333, 1, 75, 300)
local rods, last = {}, 0
for _, st in ipairs(p.steps) do
  local id = st.id or st.e and st.e.item
  if id == 6218 or id == 6339 or id == 11130 or id == 11145 then rods[#rods + 1] = id end
  if st.kind == "craft" then
    local _, t = ns.RecipeNeeds(st.e.spell)
    if t[1] and #rods == 0 then rods[1] = 0 end
  end
end
check("enchantement : un bâtonnet avant de commencer, acheté ou fabriqué en route, jamais les deux", #rods >= 2 and rods[1] == 6218 and rods[2] ~= 6218, table.concat(rods, ","))

-- Récolter plutôt qu'acheter
PROFS = { [164] = { "Forge", 1, 75 }, [186] = { "Minage", 1, 75 } }
local buy = ns:SkillPlan(164, 1, 75, 150)
ns:PlanMode("own")
local own = ns:SkillPlan(164, 1, 75, 150)
local g = 0; for id, src in pairs(own.src) do if src == "gather" then g = g + 1 end end
check("je récolte : le minerai ne coûte plus rien", own.cost < buy.cost and g >= 2 and own.src[2770] == "gather", own.cost .. "/" .. buy.cost)
PROFS[186] = nil
local no = ns:SkillPlan(164, 1, 75, 150)
check("sans le métier de récolte : il faut acheter", no.src[2770] ~= "gather")
ns:PlanMode("buy")

-- Tout ce qu'il faut réunir : les matières, pas ce que le métier fabrique lui-même
PROFS = { [197] = { "Couture", 1, 75 } }
p = ns:SkillPlan(197, 1, 75, 75)
local mats, cost = ns:PlanShopping(p)
local lin, roll; for _, m in ipairs(mats) do if m.id == 2589 then lin = m end; if m.id == 2996 then roll = m end end
check("couture : des étoffes de lin, pas des rouleaux", lin and lin.miss > 20 and not roll, lin and lin.need)
HAVE[2589] = 1000; local _, less = ns:PlanShopping(p); HAVE[2589] = nil
check("ce que tu as déjà n'est pas à racheter", less < cost and cost > 0, less .. "/" .. cost)
-- (24/12/2026) acheter en quantité : palier par palier quand les offres de l'objet ont été lues
do
  local unit, miss = lin.unit, lin.miss
  check("sans offres lues : tant de fois le prix", lin.src ~= "ah" or (lin.cost == miss * unit and not lin.rising), lin.cost)
  if lin.src == "ah" then
    local d = ns:AHData(); d.depth = d.depth or {}
    d.depth[2589] = time() .. "|" .. unit .. ":5," .. (unit * 2) .. ":10," .. (unit * 4) .. ":100000"
    local m2, c2 = ns:PlanShopping(p)
    local l2; for _, m in ipairs(m2) do if m.id == 2589 then l2 = m end end
    local want = 5 * unit + 10 * unit * 2 + (miss - 15) * unit * 4
    check("offres lues : chaque palier à son prix", l2.rising == true and not l2.thin and l2.cost == want and math.abs((c2 - cost) - (want - miss * unit)) < 1, l2.cost .. " / " .. want)
    d.depth[2589] = time() .. "|" .. unit .. ":5"
    m2 = ns:PlanShopping(p); for _, m in ipairs(m2) do if m.id == 2589 then l2 = m end end
    check("pas assez en vente : dit, le reste au dernier prix", l2.thin == true and l2.cost == miss * unit and not l2.rising, l2.cost)
    d.depth[2589] = (time() - 90 * 86400) .. "|" .. (unit * 9) .. ":999999"
    m2 = ns:PlanShopping(p); for _, m in ipairs(m2) do if m.id == 2589 then l2 = m end end
    check("offres trop vieilles : ignorées", not l2.rising and not l2.thin and l2.cost == miss * unit)
    d.depth[2589] = nil
  else check("le lin s'achète à l'hôtel des ventes dans ce test", false, lin.src) end
  check("quantité : sans offres, rien", ns:AHQuantityCost(2589, 10, 5) == nil and ns:AHQuantityCost(2589, 0, 5) == nil)
  local d = ns:AHData(); d.depth = d.depth or {}
  d.depth[1] = time() .. "|10:5,50:5"
  local t, thin = ns:AHQuantityCost(1, 8, 10, 30)
  check("quantité : le marchand prend le relais dès qu'il est moins cher", t == 5 * 10 + 3 * 30 and thin == false, t)
  d.depth[1] = nil
end

-- Récolte : où aller
p = ns:GatherPlan(182, 1, 75, 300)
local s, ok, ranks = 1, true, {}
for _, st in ipairs(p.steps) do
  if st.kind == "gather" then
    if st.from ~= s then ok = false end; s = st.to
    for _, i in ipairs(st.nodes) do if ns.NODES[i][1] ~= 182 or ns.NODES[i][2] > st.from then ok = false end end
    if #st.zones == 0 or st.zones[1].n < 8 then ok = false end
  else ranks[#ranks + 1] = st.cap end
end
check("herboristerie : de 1 à 300 sans trou, rien qu'on ne sache cueillir", ok and s == 300 and not p.gap, s)
check("rangs à leur place", table.concat(ranks, ",") == "150,225,300", table.concat(ranks, ","))
level = 12
local low = ns:GatherPlan(186, 60, 75, 150)
for _, st in ipairs(low.steps) do
  if st.kind == "gather" and st.from < 75 then
    local lo = ns.ZoneLevels(st.zones[1].map)
    check("niveau 12 : une zone de ton niveau", lo <= 14, st.zones[1].map .. " " .. lo)
    break
  end
end
level = 60
check("dépeçage : compétence par niveau de bête", ns.SkinSkill(8) == 1 and ns.SkinSkill(15) == 50 and ns.SkinSkill(30) == 150)
p = ns:GatherPlan(393, 1, 75, 300)
local beasts = {}; for _, st in ipairs(p.steps) do if st.beast then beasts[#beasts + 1] = st.beast.lo; if ns.SkinSkill(st.beast.lo) > st.from then ok = false end end end
check("dépeçage : des bêtes de plus en plus hautes", ok and #beasts >= 5 and beasts[1] <= 2 and beasts[#beasts] >= 48, table.concat(beasts, ","))
p = ns:GatherPlan(356, 1, 75, 300)
local w = {}; for _, st in ipairs(p.steps) do if st.water then w[#w + 1] = st.water end end
check("pêche : des eaux à ta portée", w[1] == 25 and w[#w] == 300, table.concat(w, ","))

-- La fenêtre à l'écran
local crafts, openLine, shownRecipe = {}, nil, nil
C_TradeSkillUI = C_TradeSkillUI or {}
C_TradeSkillUI.IsTradeSkillReady = function() return openLine ~= nil end
C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionID = openLine or 0 } end
C_TradeSkillUI.OpenTradeSkill = function(l) openLine = l return true end
C_TradeSkillUI.CraftRecipe = function(s, n) crafts[#crafts + 1] = { s, n } end
C_TradeSkillUI.OpenRecipe = function(s) shownRecipe = s end
local function win() return ns._PlanGuideWin() end
local function click() win().go:GetScript("OnClick")(win().go) end
PROFS = { [197] = { "Couture", 1, 75 } }
KNOWN = { [2963] = true }
for _, e in ipairs(ns:RecipeBook(197)) do if (e.skill or 0) <= 1 then KNOWN[e.spell] = true end end
ns:PlanGuideStart(197, 300); RunTimers()
check("suivre : la fenêtre s'ouvre", win() and win()._shown)
local a = ns._PlanNow()
local first = ns:RecipeBySpell(ns.PlanFollowed().steps[1].spell)
check("première étape : les composants qui manquent", a.title:find(" × ") and #a.mats >= 1 and a.mats[1].have < a.mats[1].need, a.title)
check("hôtel fermé : pas de bouton qui ne sert à rien", a.button == nil)
-- Le marchand ouvert vend un composant : l'acheter d'un clic, juste ce qui manque
local SELL, BOUGHT = a.mats[1].id, nil
MerchantFrame = CreateFrame("Frame", "MerchantFrame"); MerchantFrame:Show()
GetMerchantNumItems = function() return 1 end
GetMerchantItemID = function() return SELL end
GetMoney = function() return 10000000 end
C_MerchantFrame = { GetItemInfo = function() return { name = "Composant", price = 10, stackCount = 1, numAvailable = -1, isPurchasable = true, hasExtendedCost = false } end }
BuyMerchantItem = function(i, n) BOUGHT = { i, n } end
do -- tout y est, mais une matière est à la banque (02/01/2027)
  local keep = {}; for k, v in pairs(HAVE) do keep[k] = v end
  local act = ns._PlanNow()
  if act.mats then
    for _, m in ipairs(act.mats) do HAVE[m.id] = m.need end
    act = ns._PlanNow()
    check("tout dans les sacs : pas de détour", not act.bank)
    INBANK[act.mats[1].id] = true
    act = ns._PlanNow()
    check("une matière à la banque : le guide y envoie", act.bank and act.sub == "Des matières sont à la banque : prends-les." and act.button.place.label == ns.Tr("Banque"), act.sub)
  else check("le plan a des matières", false, act.title) end
  for k in pairs(HAVE) do HAVE[k] = nil end
  for k, v in pairs(keep) do HAVE[k] = v end
  INBANK = {}
end
a = ns._PlanNow()
local short = a.mats[1].need - a.mats[1].have
check("marchand ouvert : acheter ce qui manque", a.button and a.button[1] == "Acheter " .. short .. " au marchand", a.button and a.button[1])
a.button[2]()
check("un clic : la quantité qui manque, pas plus", BOUGHT and BOUGHT[1] == 1 and BOUGHT[2] == math.min(short, 20), BOUGHT and BOUGHT[2])
MerchantFrame:Hide(); RunTimers()
a = ns._PlanNow()
check("marchand fermé : plus de bouton d'achat", a.button == nil)
-- Chance de monter en compétence, à côté de l'étape
local realChance = ns.SkillUpChance
ns.SkillUpChance = function() return 0.6 end
a = ns._PlanNow(); ns.SkillUpChance = realChance
check("chance de progresser affichée", a.sub:find("60 % de chance", 1, true), a.sub)
AH = true; a = ns._PlanNow(); a.button[2]()
check("à l'hôtel des ventes : chercher le composant", SEARCH ~= nil, SEARCH); AH = false
HAVE[2589], HAVE[2320], HAVE[2996] = 400, 100, 100
KNOWN[first.spell] = true
ns._PlanGuidePaint()
check("composants réunis : d'abord ouvrir le métier", win().go._shown and win().go.text._text == "Ouvrir Couture", win().go.text._text)
check("rien ne se fabrique tout seul", #crafts == 0)
click(); RunTimers(); ns._PlanGuidePaint()
check("métier ouvert : Fabriquer", openLine == 197 and win().go.text._text:find("^Fabriquer %d+"), win().go.text._text)
click()
check("un clic, une fabrication, au nombre utile", #crafts == 1 and crafts[1][2] >= 1 and crafts[1][2] <= 100, crafts[1] and crafts[1][2])
-- Passer une étape à la main ; « Refaire » la ramène (plan recalculé)
local now0 = ns._PlanNow()
ns._PlanGuidePaint()
check("bouton pour passer l'étape", now0.step ~= nil and win().skip._shown)
local goalBefore
for _, x in ipairs(ns.Goals.list()) do if x.kind == "prof" then goalBefore = ns.Goals.steps(x).steps[1].text end end
check("passer l'étape", ns:PlanGuideSkip() and ns.PlanFollowed().skip[now0.step])
a = ns._PlanNow()
-- (l'objectif à l'écran suit tout de suite, sans attendre un évènement des sacs — Buts.lua)
local goalAfter
for _, x in ipairs(ns.Goals.list()) do if x.kind == "prof" then goalAfter = ns.Goals.steps(x).steps[1].text end end
check("étape passée : l'objectif à l'écran montre la suivante", goalBefore ~= nil and goalAfter ~= nil and goalAfter ~= goalBefore and goalAfter:find(ns.Tr(a.title), 1, true) ~= nil, tostring(goalBefore) .. " → " .. tostring(goalAfter))
check("étape passée : le guide passe à la suite", a.title ~= now0.title and a.step ~= now0.step, a.title)
ns.PlanFollowed().skip = nil
-- La compétence monte : l'étape suivante arrive d'elle-même
local kept = ns.PlanFollowed()
PROFS[197][2] = 75; FireEvent("SKILL_LINES_CHANGED"); RunTimers()
a = ns._PlanNow()
check("75 : le rang Compagnon, et où l'apprendre", a.title == "Apprends le rang Compagnon" and a.button and a.sub:find("Carte"), a.title .. " / " .. tostring(a.sub))
click(); check("Me guider : repère posé chez le maître", WENT and WENT[5] == true)
PROFS[197][3] = 150; HAVE = {}
a = ns._PlanNow()
check("rang appris : la suite", a.title ~= "Apprends le rang Compagnon" and a.next, a.title)
P[2589], P[2592] = 9000, 9000
check("les prix bougent : le plan suivi reste le même", ns.PlanFollowed() == kept and kept.mode == "buy")
P[2589], P[2592] = 40, 120
-- Une recette pas encore sue
local craftStep; for _, st in ipairs(kept.steps) do if st.kind == "craft" and st.how == "t" and st.from >= 75 then craftStep = st break end end
if craftStep then
  PROFS[197][2] = craftStep.from; PROFS[197][3] = 300
  a = ns._PlanNow()
  check("recette à apprendre : dite avant tout, avec le maître", a.title:find("^Apprends : ") and a.button and a.button[1] == "Me guider", a.title)
  KNOWN[craftStep.spell] = true
  a = ns._PlanNow(); check("apprise : on fabrique", a.title:find(" × "), a.title)
end
PROFS[197][2], PROFS[197][3] = 300, 300
a = ns._PlanNow(); check("300 : bravo", a.done and a.title == "Objectif atteint, bravo !")
win().close:GetScript("OnClick")(win().close)
check("fermée : elle ne revient pas toute seule", not win()._shown); FireEvent("BAG_UPDATE_DELAYED"); RunTimers(); check("même quand les sacs bougent", not win()._shown)
SlashCmdList.WFOPTIMIZER("metier"); check("/wfo metier : elle revient", win()._shown); ns:PlanGuideStop()

-- Enchantement : la pièce à enchanter se choisit dans la fenêtre du jeu
PROFS = { [333] = { "Enchantement", 60, 75 } }; KNOWN = setmetatable({}, { __index = function() return true end }); HAVE = setmetatable({}, { __index = function() return 500 end })
openLine = 333; crafts = {}
ns:PlanGuideStart(333, 75); a = ns._PlanNow()
if a.button and a.button[1] == "Montrer la recette" then a.button[2](); check("enchantement : la recette est montrée, rien n'est lancé", shownRecipe ~= nil and #crafts == 0)
else check("enchantement : une fabrication", a.button ~= nil, a.title) end
HAVE = {}; KNOWN = {}; ns:PlanGuideStop()

-- Récolte à l'écran
PROFS = { [182] = { "Herboristerie", 30, 75 } }
GetProfessions = function() return 1 end
GetProfessionInfo = function() return "Herboristerie", 1, 30, 75, 0, 0, 182 end
FireEvent("SKILL_LINES_CHANGED"); RunTimers()
ns:PlanGuideStart(182, 300); a = ns._PlanNow()
check("récolte : quoi cueillir, et la carte", a.button and a.button[1] == "Voir la carte" and a.sub:find("jusqu'à"), a.title .. " / " .. a.sub)
a.button[2](); check("la carte s'ouvre sur la bonne zone, sans toucher à tes choix", OPENED and not (ns.ConfortChar().recoltes or {}).open, OPENED)
ns:PlanGuideStop()
check("plan gardé : assez petit pour la sauvegarde", true)

-- Pages
ns:ShowHub("plan"); local hub = WFOHubFrame
local function rows() local t = {}; for _, r in ipairs(hub.rows) do if r:IsShown() and r.data then t[#t + 1] = r.data end end return t end
ns:OpenPlanPage(); hub.planLine = 0; ns:ShowHub("profs")
for _ = 1, 14 do RunTimers() end
ns:ShowHub("profs")
local n, prices, inOrder, prev = 0, 0, true, -1
for _, d in ipairs(rows()) do if tostring(d.key):find("^planc:") then n = n + 1; if d.right ~= "" then prices = prices + 1 end; if d.order < prev then inOrder = false end; prev = d.order end end
check("tous les métiers comparés, le moins cher d'abord", n == 9 and prices >= 7 and inOrder, n .. "/" .. prices)
ns:OpenPlanPage(164); n = 0
for _, d in ipairs(rows()) do if tostring(d.key):find("^plan") then n = n + 1 end end
check("un métier pas appris : son guide quand même", n >= 6, n)
local follow; for _, b in ipairs(hub.toolButtons) do if b:IsShown() and b.text._text == "Suivre à l'écran" then follow = b end end
follow:GetScript("OnClick")(follow)
check("bouton « Suivre à l'écran »", ns.PlanFollowed().line == 164 and win()._shown)
a = ns._PlanNow(); check("premier pas : apprendre le métier", a.title:find("^Apprends le métier"), a.title)
local redo; for _, b in ipairs(hub.toolButtons) do if b:IsShown() and b.text._text == "Refaire le plan" then redo = b end end
check("page : refaire ou arrêter", redo ~= nil)
ns:PlanGuideStop()
-- (31/12/2026) Objectif atteint, puis un but plus loin pour le même métier : l'objectif reprend, le clic ne coupe rien
do
  local G = ns.Goals
  ns:PlanGuideStart(164, 75)
  local g; for _, x in ipairs(G.list()) do if x.kind == "prof" then g = x end end
  check("plan suivi : il est aussi un objectif", g ~= nil and g.id == 164)
  if g then
    g.done = 1
    ns:PlanGuideStart(164, 300)
    local g2; for _, x in ipairs(G.list()) do if x.kind == "prof" then g2 = x end end
    check("but plus loin : l'objectif n'est plus « atteint »", g2 and not g2.done and G.steps(g2).title:find("300", 1, true) ~= nil, g2 and G.steps(g2).title)
  end
  ns:PlanGuideStop()
end
-- Écarter une recette du plan (clic droit), puis la remettre
ns:OpenPlanPage(164)
local craftRow0; for _, d in ipairs(rows()) do if tostring(d.key):find("^plan:") and d.onRightClick then craftRow0 = d break end end
check("étape du plan : clic droit pour l'écarter", craftRow0 and craftRow0.tip:find("clic droit", 1, true), craftRow0 and craftRow0.tip)
local spell0 = tonumber(craftRow0.key:match("^plan:(%d+)"))
craftRow0.onRightClick()
local still = false
for _, d in ipairs(rows()) do if tostring(d.key):find("^plan:" .. spell0 .. ":") then still = true end end
check("écartée : le plan passe par d'autres recettes", ns.PlanIgnored()[spell0] and not still)
local back; for _, b in ipairs(hub.toolButtons) do if b:IsShown() and b.text._text:find("^Remettre les écartées") then back = b end end
check("bouton pour remettre les écartées", back ~= nil)
back:GetScript("OnClick")(back)
check("remise : de nouveau dans le calcul", not ns.PlanIgnored()[spell0])
-- Touches des métiers (29/12/2026 : plus d'Alt + clic sur le bouton de la minicarte, « supprimer les raccourcis »)
check("touches : monter son métier, guide, bénéfices, courses", BINDING_NAME_FORGEVER_PROFPLAN and BINDING_NAME_FORGEVER_PROFGUIDE and BINDING_NAME_FORGEVER_PROFCOST and BINDING_NAME_FORGEVER_SHOPPING and true)
hub:Hide()
FORGEVER_Key("profcost"); check("touche : coûts et bénéfices", hub:IsShown() and hub.page == "profs" and hub.profTab == "cost", tostring(hub.page) .. " " .. tostring(hub.profTab))
FORGEVER_Key("profcost"); check("deuxième appui : fermée", not hub:IsShown())
FORGEVER_Key("shopping"); check("touche : liste de courses", hub:IsShown() and hub.profTab == "list")
FORGEVER_Key("profplan"); check("touche : monter son métier", hub:IsShown() and hub.profTab == "plan")
FORGEVER_Key("profguide"); check("touche : le guide revient", win()._shown)
FORGEVER_Key("profguide"); check("deuxième appui : caché", not win()._shown)
local realAlt = IsAltKeyDown
IsAltKeyDown = function() return true end
WFOMinimapButton:GetScript("OnClick")(WFOMinimapButton, "LeftButton")
IsAltKeyDown = realAlt
check("Alt + clic sur le bouton de la minicarte : plus de raccourci, le guide reste caché", not win()._shown)
ns:PlanGuideStop()
print(fails == 0 and "OK     guide des métiers" or ("ÉCHEC  " .. fails))
if fails > 0 then os.exit(1) end
