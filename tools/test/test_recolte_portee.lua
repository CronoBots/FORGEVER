-- Récolte : ce que ta compétence permet aujourd'hui (dépecer jusqu'au niveau N, l'herbe ou le filon le plus haut), sur la
-- page du plan
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()

-- Dépeçage : l'inverse de la compétence demandée par niveau de bête
local ok = true
for lvl = 1, 63 do if ns.SkinSkill(lvl) <= 300 and ns.SkinLevel(ns.SkinSkill(lvl)) < lvl then ok = false end end
check("dépeçage : le niveau trouvé est bien à ta portée", ok)
check("dépeçage : 1 → 10, 50 → 15, 100 → 20, 300 → 60", ns.SkinLevel(1) == 10 and ns.SkinLevel(50) == 15 and ns.SkinLevel(100) == 20 and ns.SkinLevel(300) == 60)
check("phrase : jusqu'au niveau", ns.GatherReach(393, 150) == "Tu peux dépecer les bêtes jusqu'au niveau 30.", ns.GatherReach(393, 150))
check("herboristerie : la plus haute, puis la suivante", ns.GatherReach(182, 130) == "Tu peux cueillir jusqu'à : Sang-royal · ensuite Vietérule à 150.", ns.GatherReach(182, 130))
check("minage : le filon le plus haut", (ns.GatherReach(186, 180) or ""):find("Gisement de mithril", 1, true), ns.GatherReach(186, 180))
check("au sommet : rien d'ensuite", ns.GatherReach(182, 300) == "Tu peux cueillir jusqu'à : Lotus noir.", ns.GatherReach(182, 300))
check("pas un métier de récolte : rien", ns.GatherReach(197, 100) == nil and ns.GatherReach(393, 0) == nil)

-- Page du plan
ns.MyProfessions = function() return { { name = "Dépeçage", rank = 120, max = 150, skillLine = 393, icon = 1 } } end
UnitLevel = function() return 40 end
ns:ShowHub("plan"); local hub = WFOHubFrame
hub.profTab, hub.planLine = "plan", 393
ns:ShowHub("profs")
local seen
for _, r in ipairs(hub.rows) do if r:IsShown() and r.data and r.data.key == "planreach" then seen = r.data.title end end
check("page du plan : jusqu'au niveau 24", seen == "Tu peux dépecer les bêtes jusqu'au niveau 24.", seen)
print(fails == 0 and "OK     récolte, ta portée" or ("ÉCHEC  " .. fails))
if fails > 0 then os.exit(1) end
