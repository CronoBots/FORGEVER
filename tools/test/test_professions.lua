-- Métiers : recettes à apprendre (données de What's Training?)
dofile("tools/test/test_drakotan.lua")
local function check(c, m) print((c and "ok   " or "ÉCHEC ") .. m) end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
function GetProfessions() return 1, 2 end
function GetProfessionInfo(i) if i == 1 then return "Travail du cuir", "x", 245, 300, 0, 0, 165 else return "Dépeçage", "y", 280, 300, 0, 0, 393 end end
local knownSpells = {}
IsPlayerSpell = function(id) return knownSpells[id] == true end
local profs = ns:MyProfessions()
check(#profs == 2 and profs[1].skillLine == 165, "métiers lus : " .. #profs)
local plan = ns:ProfessionPlan(profs[1], 25)
check(plan.total > 100 and #plan.now > 10, ("travail du cuir 245 : %d recettes, %d à apprendre (%s), %d bientôt, %d ailleurs, %d rang"):format(plan.total, #plan.now, clean(ns.MoneyText(plan.costNow)), #plan.soon, #plan.elsewhere, #plan.ranks))
for _, r in ipairs(plan.now) do knownSpells[r.spell] = true end
local plan2 = ns:ProfessionPlan(profs[1], 25)
check(#plan2.now == 0 and plan2.known >= #plan.now, "recettes connues retirées de la liste")
-- Onglet « À apprendre » de la page Métiers (la page s'ouvre sur « Recettes » : test_craft_book.lua)
pcall(ns.ShowHub, ns, "profs")
WFOHubFrame.profTab = "learn"
local ok = pcall(ns.ShowHub, ns, "profs")
local n = 0
for _, r in ipairs(WFOHubFrame.rows or {}) do if r._shown and not r.isHead then n = n + 1 end end
check(ok and n > 0 and not clean(WFOHubFrame.free._text):find("Erreur"), "page Métiers : " .. n .. " lignes · " .. clean(WFOHubFrame.pageSub._text):sub(1, 90))
-- Secourisme 300 (Horde) : les bandages en tissu runique, sans source avant le 12/12/2026, sont à apprendre chez le
-- docteur de terrain de son camp (Docteur Gregory Victor, 12920), pas chez un maître des premiers soins ordinaire
function GetProfessions() return 1 end
function GetProfessionInfo() return "Secourisme", "z", 300, 300, 0, 0, 129 end
knownSpells = {}
local fa = ns:MyProfessions()[1]
local planFA = ns:ProfessionPlan(fa, 25)
local rune
for _, r in ipairs(planFA.now) do if r.spell == 18629 then rune = r end end
check(rune ~= nil, "bandage en tissu runique à apprendre (Secourisme 300)")
check(rune and rune._teachers and rune._teachers[1] and rune._teachers[1].id == 12920 and #rune._teachers == 1,
  "chez le docteur de terrain de la Horde : " .. tostring(rune and rune._teachers and rune._teachers[1] and rune._teachers[1].name))
-- Recettes que seule une faction peut obtenir (rien que des quêtes ou des marchands de cette faction) : cachées à
-- l'autre, comme dans What's Training (12/12/2026)
local function rec(line, spell) for _, r in ipairs(ns.ProfessionRecipes(line)) do if r.spell == spell then return r end end end
check(rec(165, 8322).onlySide == "A" and rec(165, 5244).onlySide == "H", "quête d'une seule faction : recette de cette faction")
check(rec(185, 2542) and rec(185, 2542).onlySide == "A", "cuisine, quête et marchands de l'Alliance seulement : recette de l'Alliance")
check(rec(129, 7929).onlySide == nil and rec(165, 9070).onlySide == nil, "marchands des deux factions, ou butin : pour tout le monde")
check(rec(165, 4096).side == "H" and rec(165, 4096).onlySide == nil, "recette déjà marquée Horde : inchangée")
local seen8322 = false
for _, k in ipairs({ "now", "ranks", "soon", "elsewhere", "locked" }) do for _, r in ipairs(plan[k]) do if r.spell == 8322 then seen8322 = true end end end
check(not seen8322, "Horde, travail du cuir : la recette de quête de l'Alliance n'apparaît pas")

-- Maîtres et rangs d'un métier ; recettes de faveur par emplacement et leurs marchands (12/12/2026)
do
  function GetProfessions() return 1 end
  function GetProfessionInfo() return "Forge", "z", 120, 150, 0, 0, 164 end
  local H = WFOHubFrame
  local function texts()
    local t = {}
    for i = 1, #(H.list or {}) do local d = H.list[i]; t[#t + 1] = clean(d.header or d.title) .. " | " .. clean(d.sub) end
    return t
  end
  local function has(t, pat) for _, s in ipairs(t) do if s:find(pat, 1, true) then return s end end end
  H.profSel, H.profTab, H.profView = nil, "learn", "trainers"
  local okT = pcall(ns.ShowHub, ns, "profs")
  local t = texts()
  check(okT and has(t, "Rangs du métier") and has(t, "Maîtres de ton camp"), "Maîtres et rangs : les deux parties · " .. #t .. " lignes")
  check(has(t, "Compagnon") and has(t, "Compagnon"):find("appris", 1, true), "Forge 150 : Compagnon appris")
  local ex = has(t, "Expert  jusqu'à 225")
  check(ex and ex:find("compétence 125", 1, true), "Expert : compétence demandée et où · " .. tostring(ex))
  local trainers = ns:ProfTrainers(ns.RecipeLineName(164))
  local alli = 0
  for _, x in ipairs(trainers) do if x.fac == "A" then alli = alli + 1 end end
  check(#trainers > 3 and alli == 0, "maîtres de forge de la Horde seulement : " .. #trainers)
  -- Recettes de faveur
  local belt = rec(164, 1252265)
  check(belt and belt.favor and ns.RecipeSlotIs(belt, "INVTYPE_WAIST") and not ns.RecipeSlotIs(belt, "INVTYPE_FEET") and ns.RecipeSlotIs(belt, nil),
    "ceinture de faveur : emplacement taille")
  local v = ns.RecipeVendorsOf({ belt })
  check(#v == 1 and v[1].name:find("Gor'mak", 1, true) and v[1].x, "Horde : seul le marchand de faveur de la Horde · " .. tostring(v[1] and v[1].name))
  H.profView, H.profSrc, H.profSlot = nil, "favor", "INVTYPE_WAIST"
  local okF = pcall(ns.ShowHub, ns, "profs")
  t = texts()
  local wrong, n, inside = 0, 0, false
  for i = 1, #H.list do
    local d = H.list[i]
    if d.header then inside = clean(d.header):find("Faveur · ", 1, true) ~= nil
    elseif inside and d.key and d.key:match("^rec:") then
      n = n + 1
      local r = rec(164, tonumber(d.key:match("%d+")))
      if not (r and r.favor and ns.RecipeSlotIs(r, "INVTYPE_WAIST")) then wrong = wrong + 1 end
    end
  end
  check(okF and has(t, "Marchands des recettes de faveur") and has(t, "Gor'mak") and n > 0 and wrong == 0, "faveur, taille : marchands et " .. n .. " ceintures seulement · " .. wrong)
  -- Recettes de faveur connues : marquées, sous le titre de leur emplacement ; recherche par nom (lot C2)
  knownSpells[1252265] = true
  H.profSlot = false
  pcall(ns.ShowHub, ns, "profs")
  local beltRow, waist, slots = nil, nil, 0
  for i = 1, #H.list do
    local d = H.list[i]
    if d.header and clean(d.header):find("Faveur · ", 1, true) then slots = slots + 1; if clean(d.header):find("Taille", 1, true) then waist = clean(d.header) end end
    if d.key == "rec:1252265" then beltRow = d end
  end
  check(slots >= 2 and waist and waist:find("1 connue", 1, true), "faveur : un titre par emplacement (" .. slots .. "), « Taille · 1 connue » · " .. tostring(waist))
  check(beltRow and beltRow.right == "connue" and not clean(beltRow.sub):find("Connue", 1, true), "ceinture connue : dit une seule fois, à droite")
  -- (hors jeu, les noms ne sont pas chargés : « Recette 1252265 », le nom entier ne désigne qu'elle)
  ns._FavorFind.q = ns:RecipeName(belt)
  pcall(ns.ShowHub, ns, "profs")
  local found, other = false, 0
  for i = 1, #H.list do
    local d = H.list[i]
    if d.key == "rec:1252265" then found = true elseif d.key and d.key:match("^rec:") then
      local r = rec(164, tonumber(d.key:match("%d+")))
      if r and r.favor and not ns.Fold(ns:RecipeName(r)):find(ns.Fold(ns._FavorFind.q), 1, true) then other = other + 1 end
    end
  end
  local total, under = 0, false
  for i = 1, #H.list do
    local d = H.list[i]
    if d.header then under = clean(d.header):find("Faveur · ", 1, true) ~= nil
    elseif under and d.key and d.key:match("^rec:") then total = total + 1 end
  end
  check(found and other == 0 and total == 1, "recherche « " .. ns._FavorFind.q .. " » : la ceinture, rien qui ne corresponde (" .. total .. " lignes)")
  ns._FavorFind.q = "zzzz"
  pcall(ns.ShowHub, ns, "profs")
  check(has(texts(), "Aucune recette de faveur ne correspond"), "recherche sans résultat : dit")
  ns._FavorFind.q, knownSpells[1252265] = nil, nil
  H.profSrc, H.profSlot, H.profTab = nil, nil, "book"
end

-- Campement, outils, crochetage (12/12/2026)
do
  local H = WFOHubFrame
  function GetProfessions() return 1 end
  function GetProfessionInfo() return "Forge", "z", 120, 150, 0, 0, 164 end
  local camp = ns:CampingObjects()
  local n, forge = 0, nil
  for _, g in ipairs(camp) do n = n + #g.rows; if g.line == 164 then forge = g end end
  check(n >= 36 and camp[1].line == 164 and forge.mine, "campement : " .. n .. " objets, la forge (ton métier) d'abord")
  check(forge.rows[1].spell and forge.rows[1].effect:find("Force", 1, true), "meule : son effet en français · " .. tostring(forge.rows[1].effect))
  H.profSel, H.profTab, H.profView = nil, "learn", "camp"
  local okC = pcall(ns.ShowHub, ns, "profs")
  local rowsC = 0
  for i = 1, #(H.list or {}) do if H.list[i].key and H.list[i].key:match("^camp:") then rowsC = rowsC + 1 end end
  check(okC and rowsC == n, "vue Campement : " .. rowsC .. " lignes")
  H.profView, H.profTab = nil, "book"
  -- Outils et atelier d'une recette
  local txt, missing = ns.RecipeToolsText(2661)
  check(txt and clean(txt):find("près d'une enclume", 1, true) and missing, "outil manquant et enclume · " .. clean(txt))
  check(ns.RecipeToolsText(2657) == "près d'une forge", "fondre du cuivre : près d'une forge")
  check(ns.RecipeToolsText(1) == nil, "sans outil ni atelier : rien")
  -- Crochetage du voleur, lu dans la fenêtre Compétences
  local oldClass = UnitClass
  UnitClass = function() return "Voleur", "ROGUE" end
  C_SkillInfo = { GetNumSkillLines = function() return 2 end, GetSkillLineInfo = function(i)
    return i == 1 and { name = "Compétences secondaires", isHeader = true } or { name = "Crochetage", rank = 175, maxRank = 300 } end }
  ns:UpdateMyRecord()
  local rec = ns:MyChars()[ns.GuildMe()]
  local lp
  for _, p in ipairs(rec and rec.profs or {}) do if p.n == "Crochetage" then lp = p end end
  check(lp and lp.r == 175, "voleur : crochetage dans ses métiers · " .. tostring(lp and lp.r))
  UnitClass, C_SkillInfo = oldClass, nil
end
-- Butin de donjon → recette : l'objet qui apprend une recette mène à elle (12/12/2026)
check(ns.RecipeSpellOfScroll(16112) == 7929 and ns.RecipeSpellOfScroll(2589) == nil, "manuel : sa recette (bandage en soie épais)")
