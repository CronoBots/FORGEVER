-- Planificateur de talents de toutes les classes (12/12/2026, étudié dans OneForAll) : arbres de chaque classe, règles du
-- jeu (5 points par rangée, prérequis, 51 points), deux plans par classe, niveau de chaque point, codes de build
-- (talentsforever.com, wowforevertalents.com, texte FORGEVER) et la page Talents › Planifier.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end

-- Données
local n = 0
for _ in pairs(ns.TALENT_CLASSES) do n = n + 1 end
check("neuf classes", n == 9, n)
local cls = ns.TalentPlanClasses()
check("ta classe d'abord", cls[1] == "HUNTER", cls[1])
local W = ns.TalentClassTrees("WARRIOR")
check("guerrier : trois arbres nommés", W[1].name == "Armes" and W[2].name == "Fureur" and #W[1].talents > 10, W[1].name)
local function find(trees, name) for _, e in ipairs(trees.all) do if e.en == name then return e end end end
local ihs, am, tm = find(W, "Improved Heroic Strike"), find(W, "Anger Management"), find(W, "Improved Tactical Mastery")
check("prérequis relié", am and am.pre == tm and am.prereq.tier == tm.tier, am and am.pre and am.pre.en)
check("nom et icône du jeu par le sort", ihs.spell == 12282 and ihs.icon ~= nil)

-- Règles
ns.TalentPlanClear("WARRIOR")
local ok, why = ns.TalentPlanAdd("WARRIOR", am.code)
check("rangée 3 sans 10 points plus haut : refusé", not ok and why and why:find("10 points", 1, true), why)
for _ = 1, 3 do ns.TalentPlanAdd("WARRIOR", ihs.code) end
ok, why = ns.TalentPlanAdd("WARRIOR", ihs.code)
check("au-delà du rang maximum : refusé", not ok, why)
local defl = find(W, "Deflection")
for _ = 1, 5 do ns.TalentPlanAdd("WARRIOR", defl.code) end
for _ = 1, 2 do ns.TalentPlanAdd("WARRIOR", find(W, "Improved Charge").code) end
ok, why = ns.TalentPlanAdd("WARRIOR", am.code)
check("prérequis pas au maximum : refusé", not ok and why and why:find("rang maximum", 1, true), why)
for _ = 1, 3 do ns.TalentPlanAdd("WARRIOR", tm.code) end
ok = ns.TalentPlanAdd("WARRIOR", am.code)
check("10 points et prérequis : accepté", ok)
local plan = ns.TalentPlanOf("WARRIOR")
check("suite des points gardée", #plan.order == 14, #plan.order)
ok, why = ns.TalentPlanRemove("WARRIOR", tm.code)
check("retirer un point dont un autre dépend : refusé", not ok and why, why)
ok = ns.TalentPlanRemove("WARRIOR", am.code)
check("retirer le dernier : accepté", ok and #plan.order == 13)
local lv = ns.TalentPlanLevels("WARRIOR")
check("niveaux : premier point au niveau 10", lv[ihs] and lv[ihs][1] == 10 and lv[ihs][2] == 12, lv[ihs] and table.concat(lv[ihs], "-"))

-- Deux plans par classe
ns.TalentPlanSlot("WARRIOR", 2)
check("plan 2 : vide", #ns.TalentPlanOf("WARRIOR").order == 0)
ns.TalentPlanSlot("WARRIOR", 1)
check("plan 1 : gardé", #ns.TalentPlanOf("WARRIOR").order == 13)

-- Codes de build : le nôtre, aller et retour
local code = ns.TalentPlanCode("WARRIOR")
check("texte FORGEVER", code:match("^FORGEVER1:WARRIOR:13/0/0:") ~= nil, code)
local c2, ranks = ns.TalentParseBuild(code)
check("relu : même classe, mêmes rangs", c2 == "WARRIOR" and ranks[ihs.code] == 3 and ranks[defl.code] == 5 and ranks[tm.code] == 3, c2)
-- Liens des sites
local c3, r3 = ns.TalentParseBuild("https://talentsforever.com/warrior/60/35-0-0-1")
check("lien talentsforever.com", c3 == "WARRIOR" and r3[ihs.code] == 3 and r3[defl.code] == 5, r3)
local c4, r4 = ns.TalentParseBuild("https://wowforevertalents.com/mage/?t=a2-0-05")
check("lien wowforevertalents.com", c4 == "MAGE" and next(r4) ~= nil, r4)
local c5, err = ns.TalentParseBuild("bonjour")
check("texte inconnu : refusé avec une raison", c5 == nil and err, err)
local c6, err6 = ns.TalentParseBuild("https://talentsforever.com/warrior/60/99999-0-0-1")
check("rangs impossibles : refusé", c6 == nil and err6, err6)
-- Importer dans le plan ouvert
ok = ns.TalentPlanSet("MAGE", r4)
check("build importé : plan rempli dans un ordre possible", ok and #ns.TalentPlanOf("MAGE").order > 0)

-- Page : Talents › Planifier, clics
local hub
ns:ShowHub("talents"); RunTimers()
hub = WFOHubFrame
hub.talTab = "plan"; hub.talClass = "WARRIOR"
ns:ShowHub("talents"); RunTimers()
check("page : la grille du plan", hub.talGrid:IsShown() and hub.talGrid.planMode and hub.pageSub._text:find("13 / 51", 1, true) ~= nil, hub.pageSub._text)
local b
for _, x in ipairs(hub.talGrid.buttons) do if x.e == defl then b = x end end
check("case du talent prévu : son rang", b and b.rank._text == "5", b and b.rank._text)
local before = #plan.order
local charge
for _, x in ipairs(hub.talGrid.buttons) do if x.e and x.e.en == "Improved Charge" then charge = x end end
charge._scripts.OnClick(charge, "RightButton"); RunTimers()
check("clic droit : un point de moins", #plan.order == before - 1, #plan.order)
charge._scripts.OnClick(charge, "LeftButton"); RunTimers()
check("clic : un point de plus", #plan.order == before, #plan.order)
-- Sans arbres du jeu (pas encore reçus) : le planificateur, qui n'en a pas besoin
hub.talTab = "trees"; ns:ShowHub("talents"); RunTimers()
check("arbres du jeu pas reçus : le planificateur", hub.talTab == "plan" and hub.talGrid.planMode)
-- Hors du plan : plus de clics sur la grille
local realTrees = ns.TalentTrees
ns.TalentTrees = function() return { { tab = 1, name = "Arbre", spent = 0, talents = { { tab = 1, index = 1, name = "x", tier = 1, column = 1, rank = 0, max = 1 } } } } end
hub.talTab = "trees"; ns:ShowHub("talents"); RunTimers()
ns.TalentTrees = realTrees
check("mes talents : la grille ne planifie pas", not hub.talGrid.onTalentClick)

print(fails == 0 and "PLANIFICATEUR DE TALENTS OK" or (fails .. " échec(s)"))
