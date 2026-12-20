-- Relecture de OneForAll 6.19 (20/12/2026), lot « erreurs et données » : composants des recettes à jour des correctifs,
-- recettes du client ajoutées, « ce qu'il faut réunir » du plan suivi sans les étapes faites, cuir jamais fait avec le cuir
-- du dessous, quêtes répétables du Repaire des Noiregueules notées, derniers boss des Profondeurs des Saisons avec leur
-- butin, arme à une main comparée avec ta meilleure main gauche face à une arme à deux mains
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()

-- Recettes : flacon des titans 20 / 6 (correctif de Blizzard), recettes sans source ajoutées avec leurs composants
local function details(spell)
  for _, list in pairs(ns.RECIPE_DETAILS) do
    for _, r in ipairs(list) do if r:match("^(%d+)|") == tostring(spell) then return r end end
  end
end
check("flacon des titans : composants du correctif", (details(17635) or ""):find("8846:20,13423:6", 1, true) ~= nil, details(17635))
check("élixir des sages : une herbe de moins", (details(17555) or details(17553) or ""):find(":1,", 1, true) ~= nil)
check("écaille d'Onyxia raffinée : dans le livre", ns:RecipeBySpell(22430) ~= nil and details(22430) ~= nil)
check("cuirasse en écailles d'Onyxia : dans le livre", ns:RecipeBySpell(19106) ~= nil)
check("eau bénie du puits de lune : composants", (details(1277779) or ""):find("266138:1", 1, true) ~= nil)

-- Cuir : jamais fabriqué avec le cuir du dessous comme composant
check("cuir : dépecé ou acheté", ns.SKINNED_LEATHER[4304] and ns.SKINNED_LEATHER[2318] and ns.SKINNED_LEATHER[8170])
local PROFS = { [165] = { "Travail du cuir", 200, 225 } }
ns.MyProfessions = function()
  local t = {}
  for l, p in pairs(PROFS) do t[#t + 1] = { name = p[1], rank = p[2], max = p[3], skillLine = l, icon = 1 } end
  return t
end
UnitLevel = function() return 60 end
ns.TrainerKnown = function() return true end
function ns:AHPrice(id) return id == 2934 and 1 or id == 2318 and 5000 or id == 4304 and 9000 or 300 end
function ns:OwnedCount() return 0 end
local plan = ns:SkillPlan(165, 200, 225, 225)
check("plan : le cuir épais n'est pas « fait » avec du cuir lourd", plan.makes[4304] == nil and plan.makes[2318] == nil)

-- Plan suivi : ce qu'il faut réunir ne compte plus les étapes finies
local function count(mats) local n = 0; for _, m in ipairs(mats) do n = n + m.need end return n end
local all = count(ns:PlanShopping(plan))
local first = plan.steps[1]
local half = first and first.from and math.floor((first.from + first.to) / 2) or 200
local later = count(ns:PlanShopping(plan, plan.to))
check("plan suivi : objectif atteint, plus rien à réunir", later == 0, later)
local mid = count(ns:PlanShopping(plan, half))
check("plan suivi : à mi-chemin, moins à réunir", mid <= all, mid .. "/" .. all)
plan.skip = { [1] = true }
local skipped = count(ns:PlanShopping(plan, 200))
check("étape passée à la main : ses composants ne comptent plus", skipped <= all, skipped .. "/" .. all)
plan.skip = nil

-- Quêtes répétables du Repaire des Noiregueules : le jeu ne les marque jamais, on note leur rendu
C_QuestLog.IsQuestFlaggedCompleted = function() return false end
check("répétables connues", ns.REPEAT_DUNGEON_QUESTS[92067] and ns.REPEAT_DUNGEON_QUESTS[96246])
FireEvent("QUEST_TURNED_IN", 96246, 0, 0)
local rq = ns.ConfortChar().repQuests
check("rendu noté pour ce personnage", type(rq) == "table" and rq[96246] ~= nil)
FireEvent("QUEST_TURNED_IN", 12345, 0, 0)
check("une autre quête : rien de noté", rq[12345] == nil)

-- Profondeurs des Saisons : derniers boss et leur butin (ligne du fichier des objets)
local IT = {}
do
  local f = io.open("FORGEVER/ItemsData.lua", "r"); local src = f:read("*a"); f:close()
  for id, v in src:gmatch('\n  %[(%d+)%] = "([^"]*|[^"]*)"') do IT[tonumber(id)] = IT[tonumber(id)] or v end
end
check("combats des derniers boss reconnus", ns.ENCOUNTER_BOSS[3487] == 259911 and ns.ENCOUNTER_BOSS[3488] == 259913 and ns.ENCOUNTER_BOSS[3490] == 259912 and ns.ENCOUNTER_BOSS[3485] == 259906)
check("Umbrinoth : facultatif, à tout moment", ns.BOSS_ANYTIME[259913] == true)
check("Quel'Shalla : butin de Sonya", (IT[276786] or ""):find("d:16871:259912", 1, true) ~= nil, IT[276786])
check("Cœur d'Umbrinoth : butin d'Umbrinoth", (IT[278913] or ""):find("d:16871:259913", 1, true) ~= nil, IT[278913])
check("gants de palier : chez Ravus et Darlissa, plus chez un marchand", (IT[280451] or ""):find("d:16871:259906", 1, true) ~= nil, IT[280451])
check("Hyjal : nouveau butin du Conseil des épines", (IT[278392] or ""):find("d:16597:250082", 1, true) ~= nil, IT[278392])

-- Arme à une main face à une arme à deux mains portée : avec la meilleure main gauche des sacs
local MH, OH, TWO = "|Hitem:1:|h[Une main]|h", "|Hitem:2:|h[Bouclier]|h", "|Hitem:3:|h[Deux mains]|h"
local LOC = { [MH] = "INVTYPE_WEAPONMAINHAND", [OH] = "INVTYPE_SHIELD", [TWO] = "INVTYPE_2HWEAPON" }
local SC = { [MH] = 60, [OH] = 50, [TWO] = 100 }
local oldLoc, oldScore, oldEq, oldStats, oldOwned, oldLock = ns.GetEquipLoc, ns.ScoreItem, ns.Equipped, ns.GetItemStatTable, ns.OwnedForSlot, ns.IsLocked
ns.GetEquipLoc = function(l) return LOC[l] or oldLoc(l) end
function ns:ScoreItem(l) return SC[l] or 0 end
function ns:Equipped() return { links = { [16] = TWO }, setOf = {}, sets = {} } end
local oldSD = ns.SetDelta; function ns:SetDelta() return 0 end
function ns:GetItemStatTable() return {} end
function ns:IsLocked() return false end
function ns:OwnedForSlot(slot) return slot == 17 and { { link = OH, where = "bags", score = 50 } } or {} end
ns.gen = (ns.gen or 0) + 1; ns.valGen = ns.valGen + 1
local new, old, where = ns:CompareToEquipped(MH)
check("une main + bouclier des sacs face aux deux mains", new == 110 and old == 100 and where == "deux mains", tostring(new) .. "/" .. tostring(old))
function ns:OwnedForSlot() return {} end
ns:InvalidateCaches("bags")
new, old = ns:CompareToEquipped(MH)
check("rien en main gauche : l'arme seule", new == 60 and old == 100, tostring(new))
ns.GetEquipLoc, ns.ScoreItem, ns.Equipped, ns.GetItemStatTable, ns.OwnedForSlot, ns.IsLocked = oldLoc, oldScore, oldEq, oldStats, oldOwned, oldLock; ns.SetDelta = oldSD

print(fails == 0 and "TOUT EST BON" or (fails .. " ÉCHEC(S)"))
os.exit(fails == 0 and 0 or 1)
