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
check("texte FORGEVER", code:match("^FORGEVER2:WARRIOR:13/0/0:") ~= nil, code)
local c2, ranks = ns.TalentParseBuild(code)
check("relu : même classe, mêmes rangs", c2 == "WARRIOR" and ranks[ihs.code] == 3 and ranks[defl.code] == 5 and ranks[tm.code] == 3, c2)
-- (24/12/2026) l'ordre des points fait l'aller et retour
do
  local _, rk, order = ns.TalentParseBuild(code)
  local plan = ns.TalentPlanOf("WARRIOR").order
  local same = type(order) == "table" and #order == #plan
  for i = 1, #plan do same = same and order[i] == plan[i] end
  check("relu : le même ordre des points", same, order and #order)
  -- un ordre qui n'est pas « arbre par arbre » : le dernier talent pris au milieu
  local mixed = {}; for i, c in ipairs(plan) do mixed[i] = c end
  local keep = { table.unpack(plan) }
  ns.TalentPlanOf("WARRIOR").order = mixed
  local c1 = ns.TalentPlanCode("WARRIOR")
  local short = c1:gsub("^FORGEVER2:", "FORGEVER1:"):gsub(":[%w]*$", "")
  local tk, r1, o1 = ns.TalentParseBuild(short)
  check("ancien texte sans ordre : toujours lu", tk == "WARRIOR" and r1[ihs.code] == 3 and o1 == nil, short)
  local _, _, bad = ns.TalentParseBuild(c1:sub(1, -3))
  check("ordre incomplet : ignoré, les rangs restent", bad == nil and select(2, ns.TalentParseBuild(c1:sub(1, -3)))[ihs.code] == 3)
  local _, _, odd = ns.TalentParseBuild((c1:gsub(":[%w]*$", ":1z1z")))
  check("ordre qui ne dit pas ces rangs : ignoré", odd == nil)
  ns.TalentPlanSlot("WARRIOR", 2)
  local okS = ns.TalentPlanSet("WARRIOR", rk, order)
  local got = ns.TalentPlanOf("WARRIOR").order
  local kept = okS and #got == #order
  for i = 1, #order do kept = kept and got[i] == order[i] end
  check("import : l'ordre du build est gardé", kept)
  local rev = {}; for i = #order, 1, -1 do rev[#rev + 1] = order[i] end
  okS = ns.TalentPlanSet("WARRIOR", rk, rev)
  check("ordre interdit par les règles : refait arbre par arbre", okS and #ns.TalentPlanOf("WARRIOR").order == #order and ns.TalentPlanOf("WARRIOR").order[1] ~= rev[1])
  ns.TalentPlanClear("WARRIOR"); ns.TalentPlanSlot("WARRIOR", 1)
  ns.TalentPlanOf("WARRIOR").order = keep
  -- Lien Wowhead (calculateur) : chiffres par arbre
  local digits = code:match("^FORGEVER2:WARRIOR:[%d/]+:([%d%-]*):")
  local cw, rw = ns.TalentParseBuild("https://www.wowhead.com/forever/talent-calc/warrior/" .. digits)
  check("lien Wowhead : même classe, mêmes rangs", cw == "WARRIOR" and rw[ihs.code] == 3 and rw[defl.code] == 5 and rw[tm.code] == 3, cw)
  local cf = ns.TalentParseBuild("https://www.wowhead.com/forever/fr/talent-calc/mage/05-2")
  check("lien Wowhead en français", cf == "MAGE", cf)
  local cn, en = ns.TalentParseBuild("https://www.wowhead.com/forever/talent-calc/warrior")
  check("lien Wowhead sans talents : refusé avec une raison", cn == nil and en ~= nil)
  -- Talents d'un joueur inspecté
  check("personne d'inspecté : rien", ns.InspectedTalents() == nil)
  local trees = ns.TalentClassTrees("MAGE")
  local client, want, n = {}, {}, 0
  for ti = 1, 3 do
    client[ti] = { tab = ti, talents = {} }
    for _, e in ipairs(trees[ti].talents) do
      local rank = (ti == 1 and e.tier == 1) and e.max or 0
      if rank > 0 then want[e.code] = rank; n = n + 1 end
      client[ti].talents[#client[ti].talents + 1] = { tier = e.tier, column = e.column, rank = rank }
    end
  end
  C_Traits = C_Traits or {}
  local oldValid, oldTT = C_Traits.HasValidInspectData, ns.TraitTrees
  C_Traits.HasValidInspectData = function() return false end
  ns.TraitTrees = function() return client end
  check("le jeu ne donne pas ses talents : rien de gardé", ns.InspectTalentsKeep("target", "MAGE", "Jaina") == nil and ns.InspectedTalents() == nil)
  C_Traits.HasValidInspectData = function() return true end
  local seen = ns.InspectTalentsKeep("target", "MAGE", "Jaina")
  local okR = seen ~= nil and seen.token == "MAGE" and seen.name == "Jaina" and n > 0
  for c, r in pairs(want) do okR = okR and seen.ranks[c] == r end
  for c in pairs(seen and seen.ranks or {}) do okR = okR and want[c] ~= nil end
  check("joueur inspecté : ses talents rangés comme un plan", okR and ns.InspectedTalents() == seen, n)
  check("ses talents entrent dans un plan", ns.TalentPlanSet("MAGE", seen.ranks) == true)
  ns.TalentPlanClear("MAGE")
  ns.TraitTrees = function() return {} end
  check("inspection vide : le dernier joueur lu reste", ns.InspectTalentsKeep("target", "MAGE", "Autre") == nil and ns.InspectedTalents().name == "Jaina")
  C_Traits.HasValidInspectData, ns.TraitTrees = oldValid, oldTT
end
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

-- Prochain point de ton plan (24/12/2026)
do
  local H = ns.TalentClassTrees("HUNTER")
  local a, b2
  for _, e in ipairs(H.all) do if e.tier == 1 and e.max >= 3 then if not a then a = e elseif e.tab == a.tab and not b2 then b2 = e end end end
  ns.TalentPlanClear("HUNTER")
  check("sans plan : rien", ns.TalentPlanNext("HUNTER", {}) == nil)
  ns.TalentPlanAdd("HUNTER", a.code); ns.TalentPlanAdd("HUNTER", a.code); ns.TalentPlanAdd("HUNTER", b2.code); ns.TalentPlanAdd("HUNTER", a.code)
  local e, lvl, tree = ns.TalentPlanNext("HUNTER", {})
  check("rien d'appris : le premier point, niveau 10, avec son arbre", e == a and lvl == 10 and tree == H[a.tab].name, tostring(lvl) .. "/" .. tostring(tree))
  e, lvl = ns.TalentPlanNext("HUNTER", { [a.code] = 2 })
  check("deux rangs appris : le point suivant de l'ordre", e == b2 and lvl == 12, tostring(lvl))
  e, lvl = ns.TalentPlanNext("HUNTER", { [a.code] = 1, [b2.code] = 1 })
  check("appris dans un autre ordre : le premier point qui manque", e == a and lvl == 11, tostring(lvl))
  check("plan fini : rien", ns.TalentPlanNext("HUNTER", { [a.code] = 3, [b2.code] = 1 }) == nil)
  check("plus de rangs que le plan : rien", ns.TalentPlanNext("HUNTER", { [a.code] = 5, [b2.code] = 2 }) == nil)
  check("classe inconnue, arbre illisible : rien, sans erreur", ns.TalentPlanNext("MONK") == nil and ns.TalentPlanNext(nil) == nil)
  -- Le mot à chaque niveau : seulement option allumée, jamais avant le niveau 10
  local said = {}
  local oldNotice, oldMine = ns.Notice, ns.TalentMineByCode
  ns.Notice = function(m) if tostring(m):find("plan de talents", 1, true) then said[#said + 1] = m end end -- (les autres mots du niveau : pas ici)
  ns.TalentMineByCode = function() return { [a.code] = 2 } end
  FireEvent("PLAYER_LEVEL_UP", 12); RunTimers()
  check("option coupée d'office : pas un mot", #said == 0 and ns:ConfortOn("talentPlanNext") == false, said[1])
  ns:SetConfort("talentPlanNext", true)
  FireEvent("PLAYER_LEVEL_UP", 12); RunTimers()
  check("option allumée : le talent et son arbre", #said == 1 and said[1]:find(b2.name or b2.en, 1, true) and said[1]:find(H[b2.tab].name, 1, true), said[1])
  FireEvent("PLAYER_LEVEL_UP", 5); RunTimers(); check("avant le niveau 10 : rien", #said == 1)
  ns.TalentMineByCode = function() return { [a.code] = 3, [b2.code] = 1 } end
  FireEvent("PLAYER_LEVEL_UP", 14); RunTimers(); check("plan fini : rien", #said == 1)
  ns.TalentMineByCode = function() return nil end
  FireEvent("PLAYER_LEVEL_UP", 15); RunTimers(); check("arbre du jeu illisible : rien", #said == 1)
  ns:SetConfort("talentPlanNext", false); ns.Notice = oldNotice
  -- Talent à prendre (30/12/2026) : sans plan, le build suivi ; un seul calcul pour la page et pour le mot à l'écran
  do
    local realPlanNext = ns.TalentPlanNext
    ns.TalentPlanNext = function() return nil end -- (sans plan : le build suivi)
    local e1 = { tab = 1, index = 1, name = "Premier", tier = 1, column = 1, rank = 1, max = 2 }
    local e2 = { tab = 1, index = 2, name = "Second", tier = 1, column = 2, rank = 0, max = 1 }
    local T = { { tab = 1, name = "Arbre", spent = 1, talents = { e1, e2 } } }
    local seq = { { e = e1, t = T[1], rank = 1 }, { e = e1, t = T[1], rank = 2 }, { e = e2, t = T[1], rank = 1 } }
    local cur = { key = "essai", name = "Essai" }
    local adv = ns:NextTalentAdvice(T, cur, seq, 3)
    check("build suivi : le premier rang qui manque, avec son arbre", adv and adv.name == "Premier" and adv.tree == "Arbre" and adv.build == cur and not adv.plan, adv and adv.name)
    e1.rank = 2
    adv = ns:NextTalentAdvice(T, cur, seq, 3)
    check("rang pris : le talent suivant du build", adv and adv.name == "Second", adv and adv.name)
    check("pas plus loin que tes points : rien au-delà du budget", ns:NextTalentAdvice(T, cur, seq, 2) == nil)
    T[1].spent = 3
    check("aucun point à placer : rien", ns:NextTalentAdvice(T, cur, seq, 3) == nil)
    adv = ns:NextTalentAdvice(T, cur, seq, 3, true)
    check("point tout juste gagné : conseillé sans attendre les compteurs du jeu", adv and adv.name == "Second")
    T[1].spent = 1
    ns.TalentPlanNext = realPlanNext
    ns.TalentMineByCode = function() return {} end
    adv = ns:NextTalentAdvice(T, cur, seq, 3)
    check("ton plan passe devant le build", adv and adv.plan == true and adv.name == (a.name or a.en), adv and adv.name)
    ns.TalentPlanNext = function() return nil end
    check("arbres illisibles, sans plan : rien, sans erreur", ns:NextTalentAdvice({}, nil, nil, 3) == nil)
    -- Le mot à l'écran : à chaque point gagné, une seule fois, jamais en combat
    local words, realAdvice, realCombat = {}, ns.NextTalentAdvice, InCombatLockdown
    ns.Notice = function(m) if tostring(m):find("^Talent") then words[#words + 1] = tostring(m) end end -- (les autres mots du niveau : pas ici)
    ns.NextTalentAdvice = function(_, _, _, _, _, gained) return gained and { name = "Second", tree = "Arbre", build = cur } or nil end
    FireEvent("CHARACTER_POINTS_CHANGED", 1); RunTimers()
    check("option coupée : pas un mot", #words == 0, words[1])
    ns:SetConfort("talentPlanNext", true)
    FireEvent("CHARACTER_POINTS_CHANGED", 1); RunTimers()
    check("point gagné : « Talent à prendre », le talent et son arbre", #words == 1 and words[1] == "Talent à prendre : Second (Arbre).", words[1])
    FireEvent("CHARACTER_POINTS_CHANGED", -1); RunTimers()
    check("point placé : pas de mot", #words == 1)
    FireEvent("PLAYER_LEVEL_UP", 20); FireEvent("CHARACTER_POINTS_CHANGED", 1); RunTimers()
    check("niveau gagné, deux événements : un seul mot", #words == 2, #words)
    InCombatLockdown = function() return true end
    FireEvent("CHARACTER_POINTS_CHANGED", 1); RunTimers()
    check("en combat : rien, le mot attend", #words == 2 and ns._TalentAdviceWaiting() == true)
    FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
    check("toujours en combat à la fin annoncée : il attend encore", #words == 2 and ns._TalentAdviceWaiting() == true)
    InCombatLockdown = function() return false end
    FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
    check("combat fini : le mot arrive", #words == 3 and ns._TalentAdviceWaiting() == false, #words)
    FireEvent("PLAYER_REGEN_ENABLED"); RunTimers()
    check("fin d'un autre combat : rien de plus", #words == 3)
    ns.NextTalentAdvice = function() return nil end
    FireEvent("CHARACTER_POINTS_CHANGED", 1); RunTimers()
    check("plan et build finis : pas de mot", #words == 3)
    ns.NextTalentAdvice = function() error("arbre cassé") end
    FireEvent("CHARACTER_POINTS_CHANGED", 1); RunTimers()
    check("calcul en erreur : pas de mot, pas d'erreur", #words == 3)
    ns.LANG = "en"
    ns.NextTalentAdvice = function() return { name = "Second", tree = "Tree", build = cur } end
    FireEvent("CHARACTER_POINTS_CHANGED", 1); RunTimers()
    check("en anglais : « Talent to take »", words[4] == "Talent to take: Second (Tree).", words[4])
    ns.LANG = "fr"
    ns:SetConfort("talentPlanNext", false)
    ns.NextTalentAdvice, InCombatLockdown, ns.Notice, ns.TalentPlanNext, ns.TalentMineByCode = realAdvice, realCombat, oldNotice, realPlanNext, oldMine
  end
  -- La page « Mes talents » : ton plan passe devant le build suivi, tant qu'il te reste des points à placer
  local realT = ns.TalentTrees
  ns.TalentTrees = function() return { { tab = 1, name = "Arbre", spent = 0, talents = { { tab = 1, index = 1, name = "x", tier = 1, column = 1, rank = 0, max = 1 } } } } end
  ns.TalentMineByCode = function() return { [a.code] = 2 } end
  hub.talTab = "trees"; ns:ShowHub("talents"); RunTimers()
  local sub = hub.pageSub:GetText() or ""
  check("page : « Prochain point de ton plan », avec le talent et son arbre", sub:find("Prochain point de ton plan : " .. (b2.name or b2.en), 1, true) ~= nil and sub:find("(" .. H[b2.tab].name .. ")", 1, true) ~= nil, sub)
  ns.TalentMineByCode = function() return { [a.code] = 3, [b2.code] = 1 } end
  ns:ShowHub("talents"); RunTimers()
  check("plan fini : la ligne s'en va", not (hub.pageSub:GetText() or ""):find("de ton plan", 1, true), hub.pageSub:GetText())
  ns.TalentTrees, ns.TalentMineByCode = realT, oldMine
  ns.TalentPlanClear("HUNTER")
end

print(fails == 0 and "PLANIFICATEUR DE TALENTS OK" or (fails .. " échec(s)"))
