-- Planificateur de talents et page Familier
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
local e1, e3 = trees[1].talents[1], trees[1].talents[3]
check(not ns:CanPlanUp(trees, trees[1], e3), "palier 2 bloqué tant qu'il manque 5 points plus haut")
for _ = 1, 3 do ns:PlanTalent(trees[1], e1, 1) end
trees = ns:TalentTrees()
check(ns:PlannedRank(trees[1].talents[1]) == 5, "plan : Esprit de l'aigle 5/5")
check(ns:CanPlanUp(trees, trees[1], trees[1].talents[3]), "palier 2 ouvert avec prérequis au maximum")
ns:PlanTalent(trees[1], trees[1].talents[1], -1); ns:PlanTalent(trees[1], trees[1].talents[1], -1); ns:PlanTalent(trees[1], trees[1].talents[1], -1)
check(ns:PlannedRank(ns:TalentTrees()[1].talents[1]) == 2, "pas sous le rang appris")
local nxt = ns:TalentNext(ns:TalentTrees())
local ok = pcall(ns.ShowHub, ns, "talents")
check(ok and not clean(WFOHubFrame.free._text):find("Erreur"), "page Talents : " .. clean(WFOHubFrame.pageSub._text):sub(1, 80))
-- Familier
PLAYER.class = "HUNTER"
UnitExists = function(u) return true end
GetPetHappiness = function() return 2, 100, 0 end
GetPetFoodTypes = function() return "Viande", "Poisson" end
GetPetExperience = function() return 500, 2000 end
GetPetTrainingPoints = function() return 200, 150 end
GetPetLoyalty = function() return "Loyauté (niveau 6) : Meilleur ami" end
UnitCreatureFamily = function() return "Félin" end
HasPetSpells = function() return 1 end
GetSpellBookItemName = function() return "Griffe", "Rang 7" end
GetCraftName = function() return "Dressage des bêtes" end
GetNumCrafts = function() return 2 end
GetCraftInfo = function(i) if i == 1 then return "Morsure", "Rang 8", "available", 0, true, 15, 56 else return "Grondement", "Rang 7", "unavailable", 0, true, 20, 60 end end
ns:ReadBeastTraining()
local okP = pcall(ns.ShowHub, ns, "pet")
local n = 0
for _, r in ipairs(WFOHubFrame.rows) do if r._shown and not r.isHead then n = n + 1 end end
check(okP and n >= 6 and not clean(WFOHubFrame.free._text):find("Erreur"), "page Familier : " .. n .. " lignes · " .. clean(WFOHubFrame.pageSub._text))
-- Trésor sur la minimap
C_VignetteInfo = { GetVignettes = function() return { "v1" } end,
  GetVignetteInfo = function() return { name = "Coffre usé", atlasName = "VignetteLoot", objectGUID = "GameObject-0-0-0-0-123-0" } end,
  GetVignettePosition = function() return nil end }
CHAT = {}
ns:CheckVignettes()
local tr = 0
for _ in pairs(ns.db.treasures or {}) do tr = tr + 1 end
check(tr == 1, "trésor noté")
local okR = pcall(ns.ShowHub, ns, "rares")
check(okR and not clean(WFOHubFrame.free._text):find("Erreur"), "page rares et trésors")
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
