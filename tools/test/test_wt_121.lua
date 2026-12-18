-- What's Training 12.1.0 repris (18/12/2026) : compétence Poisons du voleur, recettes placées seulement par les fiches
-- « où la trouver », recettes d'un seul camp, spécialisations fixes, sources « vol à la tire » et « fabriquée »,
-- recettes des Gardiens d'Hyjal, pas de réduction JcJ chez le maître.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "ROGUE", level = 60, faction = "Horde", name = "Test" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
IsPlayerSpell = function() return false end
IsSpellKnown = function() return false end

-- Poisons : « Poison instantané » (8681… rang 1 au niveau 20, Poisons 1) bloqué tant que la compétence manque
local POISON = 2842
C_Spell = C_Spell or {}
local getName = C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) if id == POISON then return "Poisons" end return getName and getName(id) end
local RANK = 0
C_SkillInfo = { GetNumSkillLines = function() return 2 end, GetSkillLineInfo = function(i)
  if i == 1 then return { name = "Compétences secondaires", isHeader = true } end
  return { name = "Poisons", rank = RANK, maxRank = 300 } end }
local function poisonRows(list) local n = 0; for _, e in ipairs(list) do if e.skill == 40 then n = n + 1 end end; return n end
local P = ns:TrainerPlan(6)
check("poisons : demandent la compétence Poisons (données)", poisonRows(ns.TrainerEntries("ROGUE")) >= 20, poisonRows(ns.TrainerEntries("ROGUE")))
check("poisons : bloqués à Poisons 0", poisonRows(P.now) == 0 and poisonRows(P.blocked) > 0, poisonRows(P.now) .. "/" .. poisonRows(P.blocked))
local b
for _, e in ipairs(P.blocked) do if e.skill == 40 then b = e; break end end
check("poisons : motif « compétence »", b and b._why and b._why[1] == "skill" and b._why[2] == 40)
RANK = 300
P = ns:TrainerPlan(6)
check("poisons : à apprendre à Poisons 300", poisonRows(P.now) > 0 and poisonRows(P.blocked) == 0, poisonRows(P.now) .. "/" .. poisonRows(P.blocked))
pcall(ns.ShowHub, ns, "trainer")
RANK = 0
ns:ShowHub("trainer")
local seen = false
for _, d in ipairs(WFOHubFrame.list or {}) do for _, v in pairs(d) do if type(v) == "string" and v:find("il te faut Poisons", 1, true) then seen = true end end end
check("page : « il te faut Poisons N »", seen)

-- Pas de réduction JcJ (grade 3) chez le maître sur Forever
ns.PvPRank = function() return 5 end
check("grade 5 en JcJ : pas de réduction", ns:TrainerPlan(6).pct == 0, ns:TrainerPlan(6).pct)

-- Recettes : un seul camp, spécialisation fixe, sources nouvelles
local function rec(skill, spell) for _, r in ipairs(ns.ProfessionRecipes and ns:ProfessionRecipes(skill) or {}) do if r.spell == spell then return r end end end
local raw = {}
for _, row in ipairs(ns.RECIPES[197]) do raw[tonumber(row:match("^(%d+)"))] = row end
check("couture 1229504 : Horde seulement", raw[1229504] and raw[1229504]:match("^[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|(%a)") == "H")
check("couture 1263425 : Alliance seulement", raw[1263425] and raw[1263425]:match("^[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|[^|]*|(%a)") == "A")
local nspec = 0
for _ in pairs(ns.RECIPE_SPEC or {}) do nspec = nspec + 1 end
check("118 spécialisations fixes", nspec == 118, nspec)
ns.db.recipeSpecReq = {}
C_TooltipInfo = nil
check("spécialisation lue sans infobulle (9954 : Fabricant d'armures)", ns:RecipeSpec(9954, "Forge") == "Fabricant d'armures", ns:RecipeSpec(9954, "Forge"))
check("source « vol à la tire » nommée", ns.PROF_SOURCE_FR.p == "vol à la tire" and ns.PROF_SOURCE_FR.x == "fabriquée")
local hyjal = 0
for _, rows in pairs(ns.RECIPES) do for _, row in ipairs(rows) do if row:find("|2765:5|", 1, true) then hyjal = hyjal + 1 end end end
check("recettes des Gardiens d'Hyjal (28, dont 20 nouvelles)", hyjal >= 28 and ns.RECIPE_FACTIONS[2765] == "Gardiens d'Hyjal", hyjal)
check("donneurs des quêtes 7493 et 96404", ns.RecipeQuestGiver(7493) ~= nil and ns.RecipeQuestGiver(96404) ~= nil)

-- Recette sans source chez What's Training mais placée par les fiches (quête 5518 : 22815, Travail du cuir 285)
function GetProfessions() return 1 end
function GetProfessionInfo() return "Travail du cuir", "x", 280, 300, 0, 0, 165 end
local p = ns:MyProfessions()[1]
local plan = ns:ProfessionPlan(p, 300)
local found = false
for _, r in ipairs(plan.elsewhere) do if r.spell == 22815 then found = true end end
check("22815 (quête 5518) dans « ailleurs »", found)
-- Quêtes à finir avant : la recette de quête (22815 demande-t-elle une quête préalable ?) et la vente après une quête
local DONE = {}
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsQuestFlaggedCompleted = function(id) return DONE[id] == true end
local function lines(spell)
  local t = {}
  for _, x in ipairs(ns:RecipeSources(ns:RecipeBySpell(spell))) do t[#t + 1] = x[1] .. " " .. x[2] end
  return table.concat(t, " / ")
end
check("1292945 : vendue après « Friendly Advice »", lines(1292945):find("Avant « Friendly Advice »", 1, true) ~= nil, lines(1292945))
DONE[96344] = true
check("quête faite : plus de ligne « Avant »", not lines(1292945):find("Avant", 1, true), lines(1292945))
local req = ns.RECIPE_QUEST_REQ[38]
check("quête 38 demande la 36 (données)", req == "o:36", req)
-- Recherche de l'addon : les sorts du maître (« Embuscade » du voleur)
local nm = C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) if id == 8676 then return "Embuscade" end return nm(id) end
pcall(ns.ShowHub, ns, "trainer")
ns._FindShow("embus")
local hit
for _, x in ipairs(ns._FindPanel and ns._FindPanel.list or {}) do if x.name == "Embuscade" then hit = x end end
check("recherche : « Embuscade » trouvée parmi les sorts", hit ~= nil)
if hit then hit.open() end
check("recherche : le clic ouvre Sorts à apprendre sur le sort", WFOHubFrame.page == "trainer" and WFOHubFrame.selKey == "sort:8676", tostring(WFOHubFrame.selKey))
-- Sections repliables : clic sur le titre « Bloqués », ses lignes disparaissent ; recliquer les remet
RANK = 0
ns:ShowHub("trainer")
local function count(prefix)
  local inSec, n, h = false, 0, nil
  for _, d in ipairs(WFOHubFrame.list or {}) do
    if d.header then inSec = d.header:find(prefix, 1, true) ~= nil; if inSec then h = d end
    elseif inSec then n = n + 1 end
  end
  return n, h
end
local n0, h = count("Bloqués")
check("section « Bloqués » montrée", n0 > 0 and h and h.onClick ~= nil, n0)
if h then h.onClick() end
ns:ShowHub("trainer")
local n1, h1 = count("Bloqués")
check("repliée : seul le titre reste", n1 == 0 and h1 ~= nil and h1.foldMark == "+", n1)
if h1 then h1.onClick() end
ns:ShowHub("trainer")
check("dépliée à nouveau", (count("Bloqués")) == n0)
-- Chasseur : rappel tant que le dresseur de familiers n'a jamais été ouvert
PLAYER.class = "HUNTER"
ns:ShowHub("trainer")
local remind = false
for _, d in ipairs(WFOHubFrame.list or {}) do if d.key == "pettrainer" then remind = true end end
check("chasseur : rappel d'ouvrir la fenêtre de dressage", remind or ns:PetTrainerSeen())
PLAYER.class = "ROGUE"
-- Manette : rien sans le réglage ; avec, la croix choisit une ligne, les gâchettes changent d'onglet, B ferme
C_GamePad = { IsEnabled = function() return true end }
ns:ShowHub("trainer")
check("manette : rien tant que le réglage est coupé", ns._HubPadButton("PADDDOWN") == false)
ns:SetConfort("hubPad", true); RunTimers()
ns:ShowHub("trainer")
check("manette : croix bas, une ligne choisie", ns._HubPadButton("PADDDOWN") == true and ns._HubPad.pick() ~= nil)
local _, i1 = ns._HubPad.pick()
ns._HubPadButton("PADDDOWN"); local _, i2 = ns._HubPad.pick()
check("manette : la ligne suivante", i2 > i1, tostring(i1) .. " " .. tostring(i2))
ns._HubPadButton("PADLTRIGGER")
check("manette : gâchette basse, autre vue de l'onglet (Talents)", WFOHubFrame.page == "talents", WFOHubFrame.page)
ns._HubPadButton("PADRSHOULDER")
check("manette : gâchette haute, onglet suivant", WFOHubFrame.page ~= "talents" and WFOHubFrame.page ~= "trainer", WFOHubFrame.page)
ns._HubPadButton("PAD2")
check("manette : B ferme la fenêtre", not WFOHubFrame:IsShown())
ns:SetConfort("hubPad", false)
if fails > 0 then error(fails .. " échec(s)") end
print("OK What's Training 12.1.0")
