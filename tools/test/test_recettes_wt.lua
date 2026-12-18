-- Recettes à apprendre : ce que What's Training faisait aussi. Recettes ignorées (clic droit, hors du prix et du rappel),
-- recettes de l'autre camp sur demande, filtres faveur des marchands / sans réputation, donneur des quêtes de recette.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local function clean(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
for _, k in ipairs({ "lmRecipes" }) do ns:SetConfort(k, true) end; RunTimers() -- (nouveautés, coupées au départ)
function GetProfessions() return 1 end
function GetProfessionInfo() return "Travail du cuir", "x", 245, 300, 0, 0, 165 end
IsPlayerSpell = function() return false end
local p = ns:MyProfessions()[1]
local function inList(l, spell) for _, r in ipairs(l) do if r.spell == spell then return r end end end

-- Autre camp : la recette de quête de l'Alliance (8322) est à part, pas dans les listes de la Horde
local plan = ns:ProfessionPlan(p, 300)
local r8322 = inList(plan.otherSide, 8322)
check("autre camp : recette de l'Alliance mise à part", r8322 ~= nil and clean(r8322._why):find("côté Alliance", 1, true) ~= nil, r8322 and r8322._why)
check("autre camp : pas dans « ailleurs »", not inList(plan.elsewhere, 8322))
-- La page : section cachée, puis montrée avec le bouton
pcall(ns.ShowHub, ns, "profs")
WFOHubFrame.profTab = "learn"; WFOHubFrame.profSel = 165
ns:ShowHub("profs")
local function heads()
  local t = {}
  for _, d in ipairs(WFOHubFrame.list or {}) do if d.header then t[#t + 1] = d.header end end
  return table.concat(t, " | ")
end
check("page : l'autre camp caché au départ", not heads():find("autre camp", 1, true), heads())
local b = WFOHubFrame.toolButtons[2]
b._scripts.OnClick(b)
check("bouton « Autre camp » : la section apparaît", heads():find("Côté de l'autre camp", 1, true) ~= nil, heads())
b._scripts.OnClick(b)

-- Ignorer une recette : hors de « maintenant », du prix et du rappel ; section « Ignorées » ; reprise au clic droit
plan = ns:ProfessionPlan(p, 25)
local first = plan.now[1]
local cost0, n0 = plan.costNow, #plan.now
check("des recettes à apprendre chez le maître", first ~= nil, #plan.now)
ns.TrainerToggleIgnore(first.spell)
plan = ns:ProfessionPlan(p, 25)
check("recette ignorée : hors de « maintenant » et du prix", #plan.now == n0 - 1 and plan.costNow == cost0 - (first.cost or 0) and inList(plan.ignored, first.spell) ~= nil,
  #plan.now .. "/" .. n0 .. " · " .. plan.costNow .. "/" .. cost0)
check("rappel de compétence : sans la recette ignorée", #ns:ProfessionPlan(p, 0, true).now == n0 - 1)
ns:ShowHub("profs")
check("page : section « Ignorées »", heads():find("Ignorées", 1, true) ~= nil, heads())
local row
for _, d in ipairs(WFOHubFrame.list) do if d.key == "rec:" .. first.spell then row = d end end
check("ligne ignorée : clic droit pour la reprendre", row and row.onRightClick ~= nil)
row.onRightClick()
check("reprise : de nouveau à apprendre", #ns:ProfessionPlan(p, 25).now == n0)

-- Filtres : faveur des marchands, sans réputation ni faveur
local function rowsOf()
  local out = {}
  for _, d in ipairs(WFOHubFrame.list) do
    local s = tonumber(tostring(d.key or ""):match("^rec:(%d+)$"))
    if s then out[#out + 1] = s end
  end
  return out
end
local all = {}
for _, r in ipairs(ns.ProfessionRecipes(165)) do all[r.spell or 0] = r end
WFOHubFrame.profSrc = "norep"; ns:ShowHub("profs")
local bad = 0
local plan25 = ns:ProfessionPlan(p, 25)
for _, s in ipairs(rowsOf()) do
  local r = all[s]
  if inList(plan25.elsewhere, s) and r and (#(r.rep or {}) > 0 or r.favor) then bad = bad + 1 end
end
check("« sans réputation ni faveur » : aucune recette de réputation dans « ailleurs »", bad == 0 and heads():find("sans réputation ni faveur", 1, true) ~= nil, bad .. " · " .. heads())
WFOHubFrame.profSrc = "favor"; ns:ShowHub("profs")
bad = 0
for _, s in ipairs(rowsOf()) do if inList(plan25.elsewhere, s) and not all[s].favor then bad = bad + 1 end end
check("« faveur des marchands » : seulement ces recettes dans « ailleurs »", bad == 0, bad)
WFOHubFrame.profSrc = false

-- Donneur de la quête d'une recette (Sac en peau de kodo, quête de la Horde) : nom, lieu, repère
local e = ns:RecipeBySpell(5244)
local giver
for _, l in ipairs(e and ns:RecipeSources(e) or {}) do if l[1] == "Donnée par" then giver = l end end
check("quête de recette : qui la donne, avec un repère", giver and giver.way and giver.way.map == 1456 and giver.way.x, giver and giver[2])
-- Toutes les quêtes de recette de la Horde ont leur donneur
local nq, ng = 0, 0
for line in pairs(ns.RECIPES) do
  for _, r in ipairs(ns.ProfessionRecipes(line)) do
    for _, q in ipairs(r.quests) do if not q.fac or q.fac == "H" then nq = nq + 1; if ns.RecipeQuestGiver(q.id) then ng = ng + 1 end end end
  end
end
check("quêtes de recette (Horde) : un donneur pour presque toutes (8 quêtes de raid ou de réputation sans donneur connu)", ng >= nq - 8, ng .. "/" .. nq)

-- Carte : vendeurs, monstres et donneurs de quête des recettes favorites pas encore apprises
ns.db.favRecipes = { [5244] = true }
local pins = {}
ns._RecipePlaces(1456, function(p) pins[#pins + 1] = p end)
check("carte : le donneur du Sac en peau de kodo, aux Pitons-du-Tonnerre", #pins == 1 and pins[1].recipes[1] and pins[1].svc == "recette", #pins)
local all2 = ns._MapServices(1456)
local found = false
for _, p in ipairs(all2) do if p.svc == "recette" then found = true end end
check("carte : avec les autres repères (réglage allumé)", found)
ns:SetConfort("lmRecipes", false)
found = false
for _, p in ipairs(ns._MapServices(1456)) do if p.svc == "recette" then found = true end end
check("réglage éteint : plus de repère de recette", not found)
ns:SetConfort("lmRecipes", true)
IsPlayerSpell = function(id) return id == 5244 end
pins = {}
ns._RecipePlaces(1456, function(p) pins[#pins + 1] = p end)
check("recette apprise : son repère disparaît", #pins == 0, #pins)
ns.db.favRecipes = {}

-- Minicarte (comme What's Training) : le même donneur autour de toi, à sa taille choisie ; rien s'il est loin
IsPlayerSpell = function() return false end
ns.db.favRecipes = { [5244] = true }
pins = {}
ns._RecipePlaces(1456, function(p) pins[#pins + 1] = p end)
local gx, gy = pins[1].x / 100, pins[1].y / 100
local PX, PY = gx + 0.01, gy
CreateVector2D = function(x, y) return { x = x, y = y } end
C_Map.GetBestMapForUnit = function() return 1456 end
C_Map.GetWorldPosFromMapPos = function(_, v) return 1, { x = 3333 - v.y * 3333, y = 5000 - v.x * 5000 } end
UnitPosition = function() return 3333 - PY * 3333, 5000 - PX * 5000, 0, 1 end
C_Minimap = { GetViewRadius = function() return 233 end }
IsInInstance = function() return false, "none" end
Minimap = Minimap or CreateFrame("Frame", "Minimap"); Minimap.GetWidth = function() return 200 end
ns:SetConfort("lmRecipesMini", true); ns:SetConfort("lmRecipesSize", 150); RunTimers()
local RM = ns._RecipeMini

local d = RM.dots[1]
local W; if d then local o = d.SetSize; rawset(d, "SetSize", function(self, w, h) W = w; return o(self, w, h) end); RM.tick(true) end
check("minicarte : le donneur de quête de la recette, à 50 m", d and d:IsShown() and d.p and d.p.recipes[1] ~= nil, d and tostring(d:IsShown()))
check("minicarte : taille 150 %", W == 21, W)
PX = gx + 0.2; RM.tick(true)
check("minicarte : loin de toi, rien", not (d and d:IsShown()))
ns:SetConfort("lmRecipesMini", false); RunTimers()
ns.db.favRecipes = {}
-- Fenêtre « Recettes favorites à trouver » (liste des repères de What's Training) : toutes les cartes, clic, retirer
IsPlayerSpell = function() return false end
ns.db.favRecipes = { [5244] = true }
local fl = ns._RecipeFavList()
check("liste des favoris : le donneur, toutes cartes confondues", #fl >= 1 and fl[1].map == 1456 and fl[1].spells[1] == 5244, #fl)
ns:ShowRecipeFavSources()
local fw = _G["WFOLieux_RecettesFavorites"]
check("fenêtre ouverte avec une ligne", fw and fw:IsShown() and fw.rows[1] and fw.rows[1]:IsShown())
local wp
local oldGo = ns.GoTo
ns.GoTo = function(m, x, y) wp = { m, x, y } end
fw.rows[1]._scripts.OnClick(fw.rows[1])
check("clic : repère posé sur la bonne carte", wp and wp[1] == 1456)
ns.GoTo = oldGo
fw.rows[1].drop._scripts.OnClick(fw.rows[1].drop)
check("« Retirer » : l'étoile est enlevée, la liste se vide", not ns.db.favRecipes[5244] and not fw.rows[1]:IsShown() and fw.empty:IsShown())
ns:ShowRecipeFavSources()
check("second appel : la fenêtre se ferme", not fw:IsShown())
ns.db.favRecipes = {}
print(fails == 0 and "RECETTES WT OK" or ("ÉCHEC : " .. fails .. " contrôle(s)"))
