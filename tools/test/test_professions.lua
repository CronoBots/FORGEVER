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
