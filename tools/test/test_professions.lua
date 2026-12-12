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
