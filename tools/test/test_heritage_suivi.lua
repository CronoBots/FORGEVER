-- Héritage, guide et suivi (01/01/2027 : « il faut aussi un guide et suivi pour récupérer chacun des points
-- d'héritage ») : les étapes de chaque genre de défi, leurs lieux, et le défi suivi sous les quêtes du jeu.
-- Numéros de défis et de critères : ceux du client WoW Forever.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()

-- Le jeu : { nom, texte, obtenu, catégorie, { { texte, genre, fait, quantité, demandé, cible, critère } } }
local A = {
  [736] = { "Exploration de Mulgore", "Explorer Mulgore", false, 14778, { { "Village de Sabot-de-Sang", 43, true, 0, 1, 1, 908 }, { "Camp Narache", 43, false, 0, 1, 2, 903 }, { "Rocher Rouge", 43, false, 0, 1, 3, 912 } } },
  [728] = { "Exploration de Durotar", "Explorer Durotar", false, 14778, { { "Orgrimmar", 43, true, 0, 1, 1, 832 }, { "Tranchecolline", 43, true, 0, 1, 1, 827 }, { "Îles de l'Écho", 43, false, 0, 1, 1, 825 } } },
  [62355] = { "Exploration de Kalimdor", "Découvrir…", false, 15607, { { "Mulgore", 8, false, 0, 1, 736, 1 }, { "Durotar", 8, false, 0, 1, 728, 2 } } },
  [62053] = { "Exploration d'Azeroth", "Découvrir…", false, 15607, { { "Kalimdor", 8, false, 0, 1, 62355, 3 } } },
  [62382] = { "Exploration", "Accomplir…", false, 15596, { { "Exploration", 8, false, 0, 1, 62053, 4 } } },
  [62031] = { "Spéléologue novice", "Terminer les donjons", false, 15593, { { "Gouffre de Ragefeu ou salle des Thanes", 78, true, 1, 1, 0, 19213 }, { "Donjon d'Ombrecroc", 0, false, 0, 1, 4275, 3263 }, { "Les Mortemines", 0, false, 0, 1, 639, 3262 } } },
  [684] = { "Conquête du repaire", "Vaincre Onyxia", false, 15594, { { "Onyxia", 0, false, 0, 1, 10184, 3271 } } },
  [62035] = { "Conquête des profondeurs", "Vaincre…", false, 15594, { { "Froidhurle", 0, false, 0, 1, 1, 116067 }, { "Améthrax", 0, true, 0, 1, 1, 116064 } } },
  [62054] = { "Seigneur Valthalak tué", "Terminer la suite…", false, 15596, { { "", 27, false, 0, 1, 97414, 120121 }, { "", 27, false, 0, 1, 84203, 120118 } } },
  [62043] = { "Rang 10", "Atteindre le rang…", false, 15597, { { "", 261, false, 4, 10, 3473, 116036 } } },
  [62046] = { "Maîtrise de la vallée d'Alterac", "Être exalté…", false, 15598, { { "Loup-de-givre", 46, false, 12000, 42000, 729, 5320 }, { "Foudrepique", 46, false, 0, 42000, 730, 5335 } } },
  [63340] = { "Champ d'honneur : semaine 4", "Terminer la 4e semaine", false, 15620, { { "Semaine 4", 27, false, 0, 1, 96915, 115130 } } },
  [61994] = { "Mage novice", "Atteindre le niveau 25 pour la première fois", false, 15579, { { "", 5, false, 0, 25, 0, 111534 } } },
  [61993] = { "Maître chasseur", "Atteindre le niveau 60", false, 15578, { { "", 5, false, 0, 60, 0, 1 } } },
  [62015] = { "Forgeron (compagnon)", "Atteindre 150 points", false, 15588, { { "150 points", 7, false, 0, 150, 2938, 111541 } } },
  [62026] = { "Artisan travailleur du cuir", "Atteindre 300 points", false, 15591, { { "300 points", 7, false, 0, 300, 2938, 2 } } },
}
function GetAchievementInfo(id) local x = A[id]; if x then return id, x[1], 0, x[3], nil, nil, nil, x[2], 0, 136243, "", false, x[3] end end
function GetAchievementCategory(id) return A[id] and A[id][4] end
function GetAchievementNumCriteria(id) return A[id] and #A[id][5] or 0 end
function GetAchievementCriteriaInfo(id, i) local c = A[id][5][i]; return c[1], c[2], c[3], c[4], c[5], "", 0, c[6], "", c[7], true end
local here = 1412
C_Map.GetBestMapForUnit = function() return here end
local near = { 46, 80 }
ns.DistanceTo = function(map, x, y) if map == here then return math.sqrt((x - near[1]) ^ 2 + (y - near[2]) ^ 2) * 30 end end

-- Données
local n, lieux = 0, 0
for id, raw in pairs(ns.HER_PLACES) do
  n = n + 1
  for x, y in raw:gmatch(":([%d.]+),([%d.]+)") do lieux = lieux + 1; x, y = tonumber(x), tonumber(y); if not (x > 0 and x < 100 and y > 0 and y < 100) then check("lieu hors carte " .. id, false, x .. "," .. y) end end
end
check("43 zones, 549 lieux, tous sur leur carte", n == 43 and lieux == 549, n .. " " .. lieux)
local bad = {}
local function known(z) return ns.INSTANCE_INFO[z] ~= nil and (ns.InstanceEntrance(z) or ns.InstanceEntrance(ns.WingParent(z))) ~= nil end
for c, z in pairs(ns.HER_DUNGEONS) do for _, i in ipairs(type(z) == "table" and z or { z }) do if not known(i) then bad[#bad + 1] = c .. ":" .. i end end end
for c, z in pairs(ns.HER_RAIDS) do if not known(z) then bad[#bad + 1] = c .. ":" .. z end end
check("chaque donjon et chaque raid : connu, avec son entrée", #bad == 0, table.concat(bad, " "))

-- Exploration : le plus proche d'abord, et la flèche ne saute pas
local function texts(id) local t = {}; for _, s in ipairs(ns.HerSteps(id).steps) do t[#t + 1] = s.text .. (s.need and (" " .. tostring(s.cur) .. "/" .. s.need) or "") end return table.concat(t, " | ") end
local e = ns.HerSteps(736)
check("exploration : les lieux qui manquent, le plus proche d'abord", texts(736) == "Découvre Camp Narache | Découvre Rocher Rouge" and e.count == "1/3", texts(736))
check("sa place, sur la bonne carte", e.steps[1].at.map == 1412 and math.abs(e.steps[1].at.x - 46.7) < 0.1 and math.abs(e.steps[1].at.y - 82.9) < 0.1 and e.steps[1].at.label == "Camp Narache")
near = { 58, 30 }
check("en chemin : le lieu visé reste le même", ns.HerSteps(736).steps[1].place == "Camp Narache")
ns._HerForget()
check("repris de zéro : le plus proche de toi maintenant", ns.HerSteps(736).steps[1].place == "Rocher Rouge")

-- Défi fait d'autres défis, sur trois étages
local z = ns.HerSteps(62382)
check("exploration d'Azeroth : la zone où tu es, puis ses lieux", z.steps[1].text == "Mulgore" and z.steps[1].cur == 1 and z.steps[1].need == 3 and z.steps[2].at.map == 1412 and z.zones == 2, texts(62382))
here = 1411
check("tu changes de zone : on finit celle-là", ns.HerSteps(62382).steps[1].text == "Durotar", texts(62382))
here = 1412; A[736][3] = true
check("zone finie : la suivante", ns.HerSteps(62382).steps[1].text == "Durotar", texts(62382)); A[736][3] = false
-- (01/01/2027, vérification) la flèche mène déjà au défi : une zone traversée ne la détourne pas
do
  local guided, was = ns.Goals.guided, here
  here = 1412; ns.HerSteps(62382); here = 1411; ns.HerSteps(62382) -- (visée : Durotar)
  ns.Goals.guided = function() return { kind = "her", id = 62382 } end
  here = 1412; check("guidé : la zone traversée ne change pas le but", ns.HerSteps(62382).steps[1].text == "Durotar", texts(62382))
  ns.Goals.guided = guided
  check("… pas guidé : celle où tu es", ns.HerSteps(62382).steps[1].text == "Mulgore", texts(62382)); here = was
end

-- Donjons, raids
local d = ns.HerSteps(62031)
check("donjons : ceux qui restent, du plus facile au plus dur, avec l'entrée", #d.steps == 3 and d.steps[1].group and d.steps[1].need == 5 and d.steps[2].text:find("^Termine Les Mortemines %(niv%. ") and d.steps[2].at.map == 1436 and d.steps[3].at ~= nil and d.count == "1/3", texts(62031))
check("critère « Ragefeu ou salle des Thanes » : selon ton camp", ns._HerInstance({ id = 19213 }) == 2437)
PLAYER.faction = "Alliance"; check("… côté Alliance", ns._HerInstance({ id = 19213 }) == 16919); PLAYER.faction = "Horde"
check("raid : du monde, l'entrée, puis le boss", texts(684):find("^Rejoins ou forme un raid.*Va à .*raid à .*Vaincs Onyxia") ~= nil and ns.HerSteps(684).steps[1].need == 40 and ns.HerSteps(684).steps[2].at.map == 1445, texts(684))
check("raid commencé : les boss tombés ne sont plus demandés", texts(62035):find("Froidhurle", 1, true) ~= nil and not texts(62035):find("Améthrax", 1, true), texts(62035))

-- Aventure, rang, réputation, saison
check("Valthalak : l'étape de la suite, chez qui, et ce qu'il faut", texts(62054):find("^Prends « Une proposition sérieuse »") ~= nil and ns.HerSteps(62054).steps[1].at.map == 1454 and texts(62054):find("0/15", 1, true) ~= nil and ns.HerSteps(62054).count:find("^0/%d+$") ~= nil, texts(62054))
check("rang : où tu en es", texts(62043):find("^Rang %d+/10") ~= nil, texts(62043))
check("réputation : le total du jeu, celui de ton camp", texts(62046):find("Jusqu'à Exalté 12000/42000", 1, true) ~= nil, texts(62046))
local flagged, onq = {}, {}
C_QuestLog.IsQuestFlaggedCompleted = function(q) return flagged[q] or false end
C_QuestLog.IsOnQuest = function(q) return onq[q] or false end
flagged[96912] = true
check("Champ d'honneur : la semaine à prendre, chez Wizzik", texts(63340):find("^Prends la quête de la semaine 2 ") ~= nil and ns.HerSteps(63340).steps[1].at.map == 1446 and ns.HerSteps(63340).count == "1/4", texts(63340))
onq[96913] = true
check("… prise : à terminer, puis à rendre", texts(63340):find("^Termine la quête de la semaine 2 | Rends%-la") ~= nil, texts(63340))

-- Classes, métiers
check("classe : aucun personnage, à créer", texts(61994):find("^Crée un personnage .* | Monte%-le au niveau 25") ~= nil, texts(61994))
ns:MyChars()["Zelina Hurlesang"] = { class = "MAGE", level = 18 }
check("classe : ton personnage et son niveau", texts(61994):find("^Joue Zelina, ton .* 18/25") ~= nil, texts(61994))
check("ta classe : ton niveau", texts(61993) == "Niveau 60/60", texts(61993))
do
  local L0 = UnitLevel; UnitLevel = function() return 12 end
  ns:MyChars()["Morgane Test"] = { class = "HUNTER", level = 58 }
  check("un autre personnage de ta classe, plus haut : lui", texts(61993):find("58", 1, true) and texts(61993):find("Morgane", 1, true), texts(61993))
  ns:MyChars()["Morgane Test"] = nil
  check("… sinon toi", texts(61993) == "Niveau 12/60", texts(61993)); UnitLevel = L0
end
local PROFS = {}
ns.MyProfessions = function() return PROFS end
check("métier pas appris : le maître le plus proche, avec sa place", texts(62015):find("^Apprends le métier chez ") ~= nil and ns.HerSteps(62015).steps[1].at ~= nil, texts(62015))
PROFS = { { skillLine = 165, rank = 225, max = 225, name = "Travail du cuir" } }
check("métier au plafond : le rang suivant, puis la compétence", texts(62026):find("^Apprends le rang suivant chez .* 225/300") ~= nil and ns.HerSteps(62026).steps[1].at ~= nil, texts(62026))
PROFS[1].rank = 160
check("métier loin du plafond : la compétence seulement", texts(62026):find("^[^|]* 160/300$") ~= nil, texts(62026))

-- Suivi sous les quêtes
local G = ns.Goals
ns:SetConfort("goalsTidy", false) -- (retrait automatique : test_buts_lieu.lua)
check("réglage, sous « Tes objectifs »", ns.ConfortRow("goalsHeritage") ~= nil and ns.ConfortRow("goalsHeritage").parent == "goals" and ns.HerCanFollow())
local said
local notice = ns.Notice; ns.Notice = function(m) said = m end
ns._HerForget(); near = { 46, 80 }
check("suivre : ajouté, et dit par son nom", ns.HerToggle(736) == true and G.has("her", 736) and clean(said):find("Exploration de Mulgore", 1, true) ~= nil, said)
local g
for _, x in ipairs(G.list()) do if x.kind == "her" then g = x end end
check("à l'écran : le nom, l'avancement, les étapes", G.steps(g).title == "Exploration de Mulgore · 1/3" and #G.steps(g).steps == 2 and G.steps(g).at.label == "Camp Narache")
check("bloc affiché", ns._GoalsScreen.shown() == 1)
do -- (sa page dans le journal : l'explication du jeu et les points à gagner)
  local trait, const = C_Traits, Constants
  C_Traits = { GetTraitCurrencyForAchievement = function() return 5 end }
  Constants = { LegacyConsts = { LEGACY_POINTS_TRAIT_CURRENCY_ID = 4225 } }
  A[736][2] = "Explorer Mulgore et révéler ses zones."
  local o = G.again(g)
  check("sa page : l'explication et les points d'héritage", o.story == A[736][2] and o.reward[1] and o.reward[1].text:find("^5 points d'héritage") ~= nil, tostring(o.story) .. " · " .. tostring(o.reward[1] and o.reward[1].text))
  C_Traits, Constants = trait, const
end
-- Lieu découvert : l'étape avance
A[736][5][2][3] = true; FireEvent("CRITERIA_EARNED", 736, "Camp Narache"); RunTimers()
check("lieu découvert : l'étape suivante", G.steps(g).title == "Exploration de Mulgore · 2/3" and G.steps(g).at.label == "Rocher Rouge", G.steps(g).title)
A[736][3] = true; FireEvent("ACHIEVEMENT_EARNED", 736); RunTimers()
check("défi obtenu : l'objectif est atteint", g.done ~= nil and G.steps(g).done == true and G.steps(g).steps[1].text == "Défi obtenu")
check("déjà obtenu : rien à suivre", select(2, G.add("her", 736)) == "have" and (G.remove("her", 736) or true) and select(2, G.add("her", 736)) == "owned")
A[736][3] = false
-- Longue liste : quatre étapes, le reste compté
A[750] = { "Exploration des Tarides", "", false, 14778, {} }
local i = 0
for c in ns.HER_PLACES[750]:gmatch(";(%d+):") do i = i + 1; A[750][5][i] = { "Lieu " .. i, 43, false, 0, 1, i, tonumber(c) } end
G.add("her", 750)
local long = G.steps({ kind = "her", id = 750 })
check("25 lieux : quatre montrés, 21 comptés", #long.steps == 5 and long.steps[5].text == "et 21 autres ensuite", long.steps[5] and long.steps[5].text)
ns.Notice = notice
-- Réglage coupé, ou module décoché : rien à l'écran, et la place est rendue
local room = G.room()
ns:SetConfort("goalsHeritage", false); RunTimers()
check("réglage coupé : plus à l'écran, plus compté", ns._GoalsScreen.shown() == 0 and G.room() == room + 1 and not ns.HerCanFollow())
ns:SetConfort("goalsHeritage", true); RunTimers()
local kind = G.kinds.her; G.kinds.her = nil; G.changed()
check("module décoché : plus à l'écran, sans erreur", ns._GoalsScreen.shown() == 0 and pcall(G.refresh))
G.kinds.her = kind; G.changed()
check("revenu : de nouveau là", ns._GoalsScreen.shown() == 1)
-- Jeu muet : aucune erreur
local keep = GetAchievementInfo; GetAchievementInfo = nil; G.forget()
check("le jeu ne répond pas : une phrase, pas d'erreur", ns.HerSteps(750) == nil and G.steps({ kind = "her", id = 750 }).steps[1].text:find("ne donne pas", 1, true) ~= nil)
GetAchievementInfo = keep

-- Dans le guide : suivre, puis les étapes, et un clic qui y mène
A[750] = nil; G.remove("her", 750)
local CATS = { [14778] = { "Kalimdor", -1 }, [15593] = { "Donjons", -1 } }
local BYCAT = { [14778] = { 736, 728 }, [15593] = { 62031 } }
function GetCategoryList() return { 14778, 15593 } end
function GetCategoryInfo(c) if CATS[c] then return CATS[c][1], CATS[c][2], 0 end end
function GetCategoryNumAchievements(c) return #(BYCAT[c] or {}), 0, 0 end
local one = GetAchievementInfo
function GetAchievementInfo(a, b) if b then a = (BYCAT[a] or {})[b] end return one(a) end
ns.HerUnfold(736); ns.HerUnfold(62031)
ns:ShowHub("her:guide")
local hub = WFOHubFrame
local function row(t, from) for k = from or 1, #hub.list do if clean(hub.list[k].title) == t then return hub.list[k], k end end end
local f = row("Suivre à l'écran, sous tes quêtes")
check("guide : « Suivre à l'écran » sous le défi déplié", f ~= nil)
local s, at = row("Découvre Rocher Rouge")
local went
ns.GoTo = function(m, x, y, l) went = l return true end
if s and s.onClick then s.onClick() end
check("guide : l'étape, et un clic y mène", s ~= nil and s.right2 == "M'y emmener ›" and went == "Rocher Rouge", went)
local dj = nil
for _, r in ipairs(hub.list) do if clean(r.title):find("^Termine Les Mortemines") then dj = r end end
check("guide : un donjon a son entrée, et sa page au clic droit", dj ~= nil and dj.onClick ~= nil and dj.onRightClick ~= nil)
if f then f.onClick() end
check("guide : suivi d'un clic, la ligne change", #G.list() == 1 and row("Ne plus suivre à l'écran") ~= nil)
ns:ShowHub("her:cat:14778")
check("catégorie : même chose", row("Exploration de Mulgore") ~= nil)
G.open(G.list()[1])
check("clic droit sur l'objectif : le guide", hub.secView == "her:guide", hub.secView)
check("tout est traduit", (function()
  ns.LANG = "en"; local t = texts(736) .. texts(62031) .. texts(63340) .. texts(62043); ns.LANG = "fr"
  return t:find("Discover", 1, true) and t:find("Finish", 1, true) and t:find("Complete the week", 1, true) and t:find("Rank", 1, true)
end)() ~= nil)
print(fails == 0 and "OK" or "")
if fails > 0 then error(fails .. " échec(s)") end
