-- Maîtres de métier : un maître d'un rang élevé te renvoie tant que ta compétence est trop basse (TrainerMinData.lua),
-- et les potions décolorées ne s'apprennent que chez l'Enfant bizarre ou l'apothicaire Renferrel, après leurs quêtes
dofile("tools/test/test_drakotan.lua")
local fails = 0
local function check(label, ok, extra) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and extra ~= nil) and (" : " .. tostring(extra)) or "")); if not ok then fails = fails + 1 end end
FireEvent("PLAYER_LOGIN"); RunTimers(); RunTimers()
local SKILL = 115
ns.MyProfessions = function() return { { name = "Travail du cuir", rank = SKILL, max = 150, skillLine = 165, icon = 1 }, { name = "Alchimie", rank = 90, max = 150, skillLine = 171, icon = 1 } } end
UnitFactionGroup = function() return "Horde", "Horde" end
ns.db.trainerOffers = {}

-- Données : les seuils de quelques maîtres connus
check("Una : dès 125", ns.TrainerMinSkill({ id = 3007, prof = "Travail du cuir", cap = 225 }) == 125)
check("Tarn : dès 50", ns.TrainerMinSkill({ id = 11084, prof = "Travail du cuir", cap = 150 }) == 50)
check("Mak : dès le début", ns.TrainerMinSkill({ id = 3008, prof = "Travail du cuir", cap = 75 }) == 0)
check("Timothy Worthington : dès 200", ns.TrainerMinSkill({ id = 11052, prof = "Couture", cap = 300 }) == 200)
check("maître d'Artisan inconnu des données : dès 200", ns.TrainerMinSkill({ id = 1, prof = "Forge", cap = 300 }) == 200)
check("maître de récolte : jamais de seuil", ns.TrainerMinSkill({ id = 5513, prof = "Minage", cap = 300 }) == 0)

-- Une recette de cuir à 115 : Una (Thunder Bluff, rang Expert) n'est pas proposée tant que tu n'as pas 125
local r = { spell = 999001, skill = 115 }
local function has(list, id) for _, t in ipairs(list) do if t.id == id then return true end end return false end
local list = ns:RecipeTeachers(r, "Travail du cuir", nil)
check("à 115 : Una n'est pas proposée", not has(list, 3007))
check("à 115 : un autre maître l'est", #list > 0)
SKILL = 130
list = ns:RecipeTeachers(r, "Travail du cuir", nil)
check("à 130 : Una peut l'être", has(list, 3007))
-- Visitée et la recette dans sa fenêtre : toujours elle, quel que soit le seuil
SKILL = 115
ns.db.trainerOffers = { [3007] = { t = 1, s = { [999001] = "available" } } }
local sure
list, sure = ns:RecipeTeachers(r, "Travail du cuir", nil)
check("Una vue avec la recette : proposée", sure and has(list, 3007))
ns.db.trainerOffers = {}

-- Rangs : Compagnon jamais chez un maître qui te renverrait avant 200
local t = ns:RankTeacher(165, 150)
check("Compagnon : chez un maître qui ouvre dès 50", t == nil or ns.TrainerMinSkill(t) <= 50, t and t.name)

-- Potions décolorées : seulement l'apothicaire Renferrel pour la Horde, jamais un maître d'alchimie ordinaire
local pot = { spell = 1244645, skill = 85 }
list = ns:RecipeTeachers(pot, "Alchimie", nil)
check("potion décolorée (Horde) : Renferrel seul", #list == 1 and list[1].id == 1937, list[1] and list[1].name)
check("Renferrel placé à Silverpine", list[1] and list[1].map == 1421 and list[1].x)
UnitFactionGroup = function() return "Alliance", "Alliance" end
list = ns:RecipeTeachers(pot, "Alchimie", nil)
check("potion décolorée (Alliance) : l'Enfant bizarre seul", #list == 1 and list[1].id == 249713, list[1] and list[1].name)
for _, sp in ipairs({ 1244646, 1244647, 1244648, 1231583 }) do
  list = ns:RecipeTeachers({ spell = sp, skill = 200 }, "Alchimie", nil)
  check("recette " .. sp .. " : l'Enfant bizarre", #list == 1 and list[1].id == 249713)
end

-- Le guide dit les quêtes qu'il reste à faire avant qu'il l'apprenne
local DONE = { [92109] = true }
C_QuestLog.IsQuestFlaggedCompleted = function(q) return DONE[q] or false end
ns.TrainerKnown = function() return false end
local e = ns:RecipeBySpell(1244645)
local a = ns._PlanCraftAction and ns._PlanCraftAction({}, { spell = 1244645, how = "t", from = 85, to = 100 }, 85)
check("étape du guide : chez l'Enfant bizarre", a and a.sub and a.sub:find("Odd Child", 1, true) or (a and a.sub and a.sub:find("Enfant", 1, true)), a and a.sub)
check("étape du guide : sa quête restante nommée", a and a.sub and a.sub:find("après ses quêtes", 1, true) and not a.sub:find("92109", 1, true), a and a.sub)
DONE[92110] = true
a = ns._PlanCraftAction({}, { spell = 1244645, how = "t", from = 85, to = 100 }, 85)
check("quêtes faites : plus rien à dire", a and a.sub and not a.sub:find("après ses quêtes", 1, true), a and a.sub)
check("recette trouvée", e ~= nil)

-- Transmutation de Légionite (une fois par jour) : jamais une étape de montée
do
  local plan = ns:SkillPlan(171, 270, 300, 300)
  local leg = false
  for _, st in ipairs(plan and plan.steps or {}) do if st.kind == "craft" and st.spell == 1317279 then leg = true end end
  check("Légionite jamais choisie pour monter", not leg)
end
print(fails == 0 and "TOUT OK" or (fails .. " ÉCHEC(S)"))
if fails > 0 then os.exit(1) end
