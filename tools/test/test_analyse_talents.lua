-- Analyse du 24/12/2026, talents : sorts du planificateur, plan remis en état quand le jeu change ses arbres, build vide,
-- remplacement d'un plan demandé, talents lus en partie, joueur inspecté.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 20, faction = "Horde", name = "Test" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function find(trees, name) for _, e in ipairs(trees.all) do if e.en == name then return e end end end

-- 1) Sorts : ceux des arbres de WoWSims, case par case
local ref, n, bad, zero = {}, 0, nil, nil
for line in io.lines("tools/talent_sources/trees.txt") do
  if line ~= "" and line:sub(1, 1) ~= "#" then
    local f = {}
    for p in (line .. "|"):gmatch("([^|]*)|") do f[#f + 1] = p end
    ref[f[1] .. ":" .. f[2] .. ":" .. (tonumber(f[3]) + 1) .. ":" .. (tonumber(f[4]) + 1)] = { tonumber(f[5]), tonumber(f[7]) }
  end
end
for token, d in pairs(ns.TALENT_CLASSES) do
  for _, t in ipairs(d.t) do
    n = n + 1
    local r = ref[token .. ":" .. t[1] .. ":" .. t[2] .. ":" .. t[3]]
    if t[5] == 0 then zero = t[6] end
    if not r or r[1] ~= t[5] or r[2] ~= t[4] then bad = token .. " " .. t[6] end
  end
end
check("467 talents, aucun sans sort", n == 467 and zero == nil, zero)
check("chaque talent : le sort et les rangs des arbres de référence", bad == nil, bad)
check("« Dreamstate » ne porte plus le sort de « Moonfury »", find(ns.TalentClassTrees("DRUID"), "Dreamstate").spell == 408258)

-- 2) Plan devenu impossible : remis en état, pas bloqué
local W = ns.TalentClassTrees("WARRIOR")
local iw = find(W, "Iron Will")
check("Volonté de fer : 3 rangs", iw and iw.max == 3, iw and iw.max)
-- (plan fait quand elle avait 5 rangs : cinq points dans le premier talent de son arbre, puis 5 dans Volonté de fer)
local first
for _, e in ipairs(W[iw.tab].talents) do if e.tier == 1 and e.max == 5 and not first then first = e end end
local old = {}
for _ = 1, 5 do old[#old + 1] = first.code end
local ok5 = iw.tier <= 2
for _ = 1, 5 do old[#old + 1] = iw.code end
ns.db.talentPlanner = { WARRIOR = { cur = 1, [1] = { order = old } } }
local plan = ns.TalentPlanOf("WARRIOR")
local r = ns.TalentPlanRanks(plan)
check("points au-delà du nouveau maximum retirés, le reste gardé", ok5 and r[iw.code] == 3 and r[first.code] == 5 and #plan.order == 8, #plan.order)
check("la page le dit une fois : 2 points retirés", ns.TalentPlanFixed("WARRIOR") == 2 and ns.TalentPlanFixed("WARRIOR") == nil)
local other
for _, e in ipairs(W[iw.tab].talents) do if e.tier == 1 and e ~= first and not other then other = e end end
check("le plan se modifie de nouveau", ns.TalentPlanAdd("WARRIOR", other.code) == true and ns.TalentPlanRemove("WARRIOR", other.code) == true)
check("son texte de build se relit", ns.TalentParseBuild(ns.TalentPlanCode("WARRIOR")) == "WARRIOR")

-- 3) Cases gardées : les numéros de la liste peuvent bouger, le plan suit
plan = ns.TalentPlanOf("WARRIOR")
check("chaque point gardé avec sa case", type(plan.at) == "table" and #plan.at == #plan.order and plan.at[1] == first.tab .. ":" .. first.tier .. ":" .. first.column, plan.at and plan.at[1])
do
  -- (une mise à jour décale les numéros : simulé en écrivant un plan dont les numéros sont ceux d'avant, décalés d'un)
  local shifted = {}
  for i, k in ipairs(plan.order) do shifted[i] = k + 1 end
  local at = {}
  for i, p in ipairs(plan.at) do at[i] = p end
  ns.db.talentPlanner.WARRIOR[2] = { order = shifted, at = at }
  local p2 = ns.TalentPlanOf("WARRIOR", 2)
  local same = #p2.order == #plan.order
  for i, k in ipairs(plan.order) do if p2.order[i] ~= k then same = false end end
  check("numéros décalés : les cases retrouvent les mêmes talents", same)
end
ns.TalentPlanClear("WARRIOR")
check("plan vidé : cases vidées aussi", #ns.TalentPlanOf("WARRIOR").at == 0)

-- 4) Build vide refusé
local cls, why = ns.TalentParseBuild("FORGEVER2:MAGE:0/0/0:--:")
check("build sans aucun point : refusé", cls == nil and ns.isStr(why), tostring(cls))

-- 5) Remplacer un plan qui a des points : demandé d'abord (le plan de la classe du build, pas de la classe affichée)
do
  local M = ns.TalentClassTrees("MAGE")
  ns.TalentPlanAdd("MAGE", M[1].talents[1].code)
  local code = ns.TalentPlanCode("MAGE") -- (un point)
  ns.TalentPlanAdd("MAGE", M[1].talents[1].code)
  local asks = {}
  local keepAsk = ns.Ask
  ns.Ask = function(o) asks[#asks + 1] = o end
  ns:ShowHub("talents"); RunTimers()
  WFOHubFrame.talTab = "plan"; WFOHubFrame.talClass = "HUNTER"
  ns:ShowHub("talents"); RunTimers()
  local function pickImport()
    local b = WFOHubFrame.toolButtons[4]
    b._scripts.OnClick(b, "LeftButton")
    for _, it in ipairs(WFOChoiceMenu.items) do
      if it._shown and tostring(it.t._text):find("Importer", 1, true) then it._scripts.OnClick(it, "LeftButton") return true end
    end
  end
  check("menu « Build » : Importer un build…", pickImport() == true)
  check("import : la boîte pour coller le build", #asks == 1 and asks[1].edit ~= nil)
  asks[1].onAccept(code); RunTimers()
  check("le plan du mage a déjà des points : question avant de le remplacer", #asks == 2 and asks[2].edit == nil and tostring(asks[2].text):find("2 points", 1, true) ~= nil, asks[2] and asks[2].text)
  check("rien n'est remplacé tant que tu n'as pas dit oui", #ns.TalentPlanOf("MAGE").order == 2)
  asks[2].onAccept(); RunTimers()
  check("après ton oui : le build est importé", #ns.TalentPlanOf("MAGE").order == 1)
  -- plan vide : pas de question
  ns.TalentPlanClear("PRIEST")
  local pc = "FORGEVER2:PRIEST:1/0/0:" .. ("0"):rep(ns.TalentClassTrees("PRIEST")[1].talents[1].column - 1) .. "1--:"
  local okc = ns.TalentParseBuild(pc)
  if okc then
    pickImport(); asks[#asks].onAccept(pc); RunTimers()
    check("plan vide : importé sans question", #ns.TalentPlanOf("PRIEST").order == 1 and #asks == 3, #asks)
  end
  ns.Ask = keepAsk
end

-- 6) Talents lus en partie : rien plutôt que des rangs faux
local H = ns.TalentClassTrees("HUNTER")
local c1 = H[1].talents[1]
local good = { { talents = { { tier = c1.tier, column = c1.column, rank = 2 } } }, { talents = {} }, { talents = {} } }
check("arbre du jeu lisible : rangs rendus", (ns.TalentRanksByCode("HUNTER", good) or {})[c1.code] == 2)
local unknown = { { talents = { { tier = c1.tier, column = c1.column, rank = 2 }, { tier = 9, column = 4, rank = 2 } } }, { talents = {} }, { talents = {} } }
local out, flag = ns.TalentRanksByCode("HUNTER", unknown)
check("des points dans une case inconnue : rien n'est rendu", out == nil and flag == "partial")
local over = { { talents = { { tier = c1.tier, column = c1.column, rank = c1.max + 1 } } }, { talents = {} }, { talents = {} } }
check("plus de rangs que nos arbres n'en connaissent : rien n'est rendu", ns.TalentRanksByCode("HUNTER", over) == nil)
local empty = { { talents = { { tier = 9, column = 4, rank = 0 } } }, { talents = { { tier = c1.tier, column = c1.column, rank = 0 } } }, { talents = {} } }
check("case inconnue sans point : pas un défaut", ns.TalentRanksByCode("HUNTER", empty) ~= nil)
if fails > 0 then print("ÉCHEC : " .. fails) os.exit(1) end
print("TALENTS (ANALYSE) OK")
