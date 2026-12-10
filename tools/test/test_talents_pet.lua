-- Page Talents (lecture seule) ; page Familier retirée
dofile("tools/test/test_drakotan.lua")
local function check(c, m) print((c and "ok   " or "ÉCHEC ") .. m) end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- Deux arbres de 3 talents : palier 1 (2 talents 5 rangs), palier 2 (1 talent qui requiert le premier)
local T = {
  { { "Esprit de l'aigle", 1, 1, 2, 5 }, { "Œil de faucon", 1, 2, 0, 5 }, { "Frénésie", 2, 1, 0, 3, pre = { 1, 1 } } },
  { { "Visée", 1, 1, 0, 5 }, { "Précision", 1, 2, 0, 5 }, { "Tir", 2, 2, 0, 1 } },
}
function GetNumTalentTabs() return 2 end
function GetTalentTabInfo(tab) return tab == 1 and "Maîtrise des bêtes" or "Précision", "x", tab == 1 and 2 or 0, "bg" end
function GetNumTalents(tab) return #T[tab] end
function GetTalentInfo(tab, i) local t = T[tab][i]; return t[1], "icon", t[2], t[3], t[4], t[5] end
function GetTalentPrereqs(tab, i) local p = T[tab][i].pre; if p then return p[1], p[2], true end end
local trees = ns:TalentTrees()
check(#trees == 2 and #trees[1].talents == 3, "arbres lus")
-- Plus de plan rempli à la main : les fonctions de clic +1 / −1 n'existent plus
check(ns.PlanTalent == nil and ns.CanPlanUp == nil and ns.ResetTalentPlan == nil, "arbres en lecture seule (pas de plan à la main)")
local ok = pcall(ns.ShowHub, ns, "talents")
check(ok and not clean(WFOHubFrame.free._text):find("Erreur"), "page Talents : " .. clean(WFOHubFrame.pageSub._text):sub(1, 80))
-- Familier
PLAYER.class = "HUNTER"
UnitExists = function(u) return true end
-- Page Familier retirée (demandé le 09/12/2026 : elle ne servait à rien) : plus dans le menu, /wfo pet ne l'ouvre plus
local okP = pcall(ns.ShowHub, ns, "pet")
check(okP and WFOHubFrame.page ~= "pet", "page Familier retirée : « " .. tostring(WFOHubFrame.page) .. " » à la place")
-- Intelligence ajustée : 10 combats sans jamais passer sous 20 % de mana → intelligence comptée à 25 %
ns:SetOverride("HUNTER_BM")
local log = ns:ManaLog()
for i = 1, 10 do log[i] = 0.6 end
local f = ns:ManaFactor()
check(math.abs(f - 0.25) < 0.001, "intelligence comptée à " .. math.floor(f * 100) .. " % (jamais à sec)")
local w = ns:GetWeights("HUNTER_BM")
check(math.abs(w.INT - ns.PROFILES.HUNTER_BM.w.INT * 0.25) < 0.001, "poids de l'intelligence ajusté")
for i = 1, 10 do log[i] = (i % 2 == 0) and 0.1 or 0.5 end
check(ns:ManaFactor() == 1, "à sec un combat sur deux : pleine valeur")
