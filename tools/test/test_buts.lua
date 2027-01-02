-- Objectifs suivis comme des quêtes (Buts.lua, ButsEcran.lua — 31/12/2026) : une pièce voulue devient un objectif à
-- étapes sous les quêtes du jeu ; un clic lance la flèche vers l'étape en cours ; l'objectif est atteint quand la pièce
-- est à toi.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Test" }
MockFrame.GetStringHeight = function() return 12 end
local SHIFT = false
IsShiftKeyDown = function() return SHIFT end
IsInInstance = function() return false end
local OWN, QUEST_ON, INSIDE = {}, {}, nil
GetItemCount = function(id) return OWN[id] or 0 end
C_Item = C_Item or {}
C_Item.GetItemCount = function(id) return OWN[id] or 0 end
local WAY
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { uiMapID = m, position = { x = x, y = y } } end }
C_Map.SetUserWaypoint = function(p) WAY = p end
C_Map.GetUserWaypoint = function() return WAY end
C_Map.ClearUserWaypoint = function() WAY = nil end
C_SuperTrack = C_SuperTrack or {}
C_SuperTrack.SetSuperTrackedUserWaypoint = function() end
local SOUNDS = 0
PlaySound = function() SOUNDS = SOUNDS + 1 end
-- La liste de quêtes du jeu : son haut à 700, une partie « Quêtes » qui descend jusqu'à 520
local T = CreateFrame("Frame", "ObjectiveTrackerFrame")
local TB = { left = 1500, top = 700, width = 260, bottom = 520, shown = true }
T.GetLeft = function() return TB.left end; T.GetTop = function() return TB.top end; T.GetWidth = function() return TB.width end
T.GetHeight = function() return 600 end; T.GetEffectiveScale = function() return 1 end; T.IsVisible = function() return TB.shown end
T.IsShown = function() return TB.shown end; T.GetFrameStrata = function() return "LOW" end
local part = CreateFrame("Frame")
part.IsVisible = function() return true end; part.IsShown = function() return true end; part.GetBottom = function() return TB.bottom end
local headT = CreateFrame("Frame")
headT.IsVisible = function() return true end; headT.IsShown = function() return true end; headT.GetBottom = function() return 676 end
T.Header, T.modules = headT, { part }
UIParent.GetEffectiveScale = function() return 1 end; UIParent.GetWidth = function() return 1920 end; UIParent.GetHeight = function() return 1080 end

local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local G, S = ns.Goals, ns._GoalsScreen
local NOTES = {}
local rawNotice = ns.Notice
ns.Notice = function(m) NOTES[#NOTES + 1] = tostring(m) end
local function lastNote() return NOTES[#NOTES] or "" end
ns.InstanceByMap = function() return INSIDE end
C_QuestLog.IsOnQuest = function(q) return QUEST_ON[q] or false end
local function refresh() G.refresh(); RunTimers() end
local function texts(g) local t = {}; for _, s in ipairs(G.steps(g).steps) do t[#t + 1] = (s.done and "[x] " or "[ ] ") .. s.text .. (s.need and (" " .. s.cur .. "/" .. s.need) or "") end return table.concat(t, " | ") end
local function goal(id) for _, g in ipairs(G.list()) do if g.id == id then return g end end end

ns:SetConfort("goalsTidy", false) -- (retrait automatique : test_buts_lieu.lua)
check("le réglage existe, avec ses deux précisions", ns.ConfortRow("goals") ~= nil and ns.ConfortRow("goalsWish").parent == "goals" and ns.ConfortRow("goalsSound").parent == "goals")
check("allumé d'office (rien à l'écran tant que tu ne suis rien)", ns:ConfortOn("goals") and S.shown() == 0 and S.win() == nil)

---------------------------------------------------------------------------
-- 1) Butin de donjon : aller au donjon, tuer le boss
---------------------------------------------------------------------------
local DUNGEON = 647 -- (d:2017:10558:1, Stratholme)
check("suivre une pièce", G.follow("item", DUNGEON) == true and G.has("item", DUNGEON))
check("un mot à l'écran après le clic", lastNote():find("suivi à l'écran", 1, true) ~= nil, lastNote())
local g = goal(DUNGEON)
local o = G.steps(g)
check("donjon : du monde, « Va à », puis « Tue »", #o.steps == 3 and o.steps[1].text == "Forme un groupe" and o.steps[1].need == 5 and o.steps[2].text:find("^Va à ") and o.steps[3].text:find("^Tue ") ~= nil, texts(g))
check("donjon : l'étape en cours est la première, avec l'entrée pour lieu", o.now == 1 and o.at and o.at.map and o.at.x and o.at.label ~= nil, texts(g))
check("pas atteint", not o.done and not g.done)
check("deux fois la même : refusé sans doublon", select(2, G.add("item", DUNGEON)) == "have" and #G.list() == 1)
-- Dans le donjon : la première étape est cochée, la deuxième devient l'étape en cours
INSIDE = ns.WingOf(2017, "d", "10558") or 2017
refresh()
o = G.steps(g)
check("dans le donjon : « Va à » cochée, « Tue » en cours", o.steps[1].done == true and o.steps[2].done == true and o.now == 3, texts(g))
INSIDE = nil; refresh()
o = G.steps(g)

---------------------------------------------------------------------------
-- 2) Le bloc à l'écran : sous la liste de quêtes du jeu
---------------------------------------------------------------------------
check("le bloc est affiché, un objectif", S.shown() == 1 and S.win():IsShown())
local probe = ns.db.goalProbe
check("posé sous la partie la plus basse de la liste du jeu", probe and probe.left == 1500 and probe.top == 510 and probe.how == "parties", probe and (probe.left .. " " .. probe.top .. " " .. tostring(probe.how)))
check("même largeur que la liste du jeu", probe.width == 260)
local left, top = S.spot()
TB.bottom = 300
left, top = S.spot()
check("la liste du jeu grandit : le bloc descend", top == 290, top)
TB.shown = false
left, top = S.spot()
check("liste du jeu cachée : le bloc prend sa place", top == 700 and left == 1500, top)
TB.shown = true; TB.bottom = 520
ObjectiveTrackerFrame = nil
local l2, t2, w2, _, _, how = S.spot()
check("plus de liste du jeu : le dernier coin où elle était", how == "dernier coin" and l2 == 1500 and t2 == 700 and w2 == 260, tostring(how))
ObjectiveTrackerFrame = T
local b = S.blocks[1]
check("le nom de la pièce en titre", b.title:GetText() == o.title and o.title ~= "", b.title:GetText())
check("les étapes comme une quête : « - Va à… »", b.lines[1]:GetText():find("^%- Forme un groupe : 1/5") ~= nil and b.lines[3]:GetText():find("^%- Va à ") ~= nil and b.lines[4]:GetText():find("^%- Tue ") ~= nil, b.lines[1]:GetText())
do -- (01/01/2027 : « Dire où aller » agit au clic)
  local with = b.lines[2]:GetText(); ns:SetConfort("goalsWhere", false)
  check("« Dire où aller » coupé : la ligne part tout de suite", b.lines[2]:GetText():find("^%- Va à ") ~= nil and with:find("^%- ") == nil, b.lines[2]:GetText())
  ns:SetConfort("goalsWhere", true); check("… rallumé : elle revient", b.lines[2]:GetText() == with, b.lines[2]:GetText())
end
check("l'en-tête : le logo et « FORGEVER »", S.head().text:GetText() == "FORGEVER" and S.head().logo:IsShown())

---------------------------------------------------------------------------
-- 3) Le guidage au clic
---------------------------------------------------------------------------
ns:SetConfort("arrow", false)
WAY = nil
S.click(b.btn, "LeftButton")
check("clic : le repère du jeu est posé à l'entrée", WAY ~= nil and WAY.uiMapID == o.at.map and math.abs(WAY.position.x * 100 - o.at.x) < 0.01)
check("clic : la flèche s'allume", ns:ConfortOn("arrow"))
check("clic : « En route »", lastNote():find("En route", 1, true) ~= nil, lastNote())
check("cet objectif est celui que la flèche suit", G.guided() == g)
-- Tu poses un autre repère : l'objectif n'est plus « suivi par la flèche »
ns.GoTo(1411, 10, 10, "Ailleurs", nil, true)
check("autre repère posé : plus d'objectif guidé", G.guided() == nil)
S.click(b.btn, "LeftButton")
-- Clic droit : la fiche ; Maj + clic : ne plus suivre
local opened
local rawOpen = G.open
G.open = function(x) opened = x end
ns:SetConfort("goalsSheet", false); S.click(b.btn, "RightButton")
check("clic droit, page coupée : sa fiche", opened == g)
opened = nil; ns:SetConfort("goalsSheet", true); S.click(b.btn, "RightButton")
check("clic droit : la page de l'objectif", opened == nil and ns._GoalSheet.win():IsShown() and ns._GoalSheet.rows[1]:IsShown())
S.click(b.btn, "RightButton"); check("un deuxième clic droit la referme", not ns._GoalSheet.win():IsShown())
G.open = rawOpen
-- Infobulle : les clics sont dits
local TIP = {}
GameTooltip.AddLine = function(_, t) TIP[#TIP + 1] = tostring(t) end
S.tip(b.btn)
local all = table.concat(TIP, " | ")
check("survol : les trois clics sont dits", all:find("m'y emmener", 1, true) and all:find("Clic droit", 1, true) and all:find("Maj + clic", 1, true) ~= nil, all)

---------------------------------------------------------------------------
-- 4) Objectif atteint : la pièce est à toi
---------------------------------------------------------------------------
SOUNDS = 0
OWN[DUNGEON] = 1
refresh()
o = G.steps(g)
check("pièce dans tes sacs : objectif atteint", o.done == true and g.done ~= nil and o.steps[1].text == "Elle est à toi", texts(g))
check("le son d'une quête terminée, une fois", SOUNDS == 1, SOUNDS)
refresh()
check("pas de son une deuxième fois", SOUNDS == 1, SOUNDS)
check("la flèche ne le suit plus", G.guided() == nil)
check("le titre est coché", S.blocks[1].title:GetText():find("ReadyCheck", 1, true) ~= nil, S.blocks[1].title:GetText())
ns:SetConfort("goalsSound", false)
-- Pièce détruite avant d'avoir rangé l'objectif : il reprend
OWN[DUNGEON] = nil
refresh()
check("pièce perdue : l'objectif reprend", g.done == nil and not G.steps(g).done)
OWN[DUNGEON] = 1
refresh()
check("son coupé : aucun son", SOUNDS == 1, SOUNDS)
S.click(S.blocks[1].btn, "LeftButton")
check("clic sur un objectif atteint : il est rangé, le bloc disparaît", #G.list() == 0 and S.shown() == 0 and not S.win():IsShown())
check("déjà à toi : pas suivi, et c'est dit", select(2, G.follow("item", DUNGEON)) == "owned" and lastNote():find("tu l'as déjà", 1, true) ~= nil, lastNote())
OWN[DUNGEON] = nil

---------------------------------------------------------------------------
-- 5) Les autres sources
---------------------------------------------------------------------------
-- Quête, avec son donneur
ns.QuestGiverAt = function(q) return { name = "Donneur", map = 1411, x = 40, y = 60 } end
ns.QuestTitle = function(q) return "La quête d'essai" end
local rawChain = ns.QuestChain
ns.QuestChain = nil -- (d'abord une quête seule)
G.add("item", 744); g = goal(744) -- (q:40:53)
o = G.steps(g)
check("quête : « Prends la quête », avec le donneur pour lieu", o.steps[1].text == "Prends la quête « La quête d'essai »" and o.at and o.at.map == 1411 and o.at.x == 40, texts(g))
check("quête : puis « Termine-la »", o.steps[2].text:find("^Termine%-la") ~= nil and o.now == 1)
QUEST_ON[53] = true; refresh()
o = G.steps(g)
check("quête prise : première étape cochée, la suite en cours", o.steps[1].done == true and o.now == 2, texts(g))
QUEST_ON[53] = nil
-- Une suite de quêtes : d'abord les quêtes d'avant
ns.QuestChain = function(_, q) return { steps = { { id = 50, state = "done" }, { id = 51, state = "todo" }, { id = 52, state = "todo" }, { id = 53, state = "todo" } }, next = 51, giver = { name = "Premier", map = 1412, x = 10, y = 20 } } end
refresh()
o = G.steps(g)
check("suite de quêtes : la prochaine à prendre, et combien avant", o.steps[1].text:find("^Suite de quêtes") ~= nil and o.steps[1].need == 2 and o.at and o.at.map == 1412, texts(g))
ns.QuestChain = nil
G.remove("item", 744)
-- Marchand avec réputation à atteindre
G.add("item", 19308); g = goal(19308)
o = G.steps(g)
check("marchand et réputation : « Deviens… » puis « Achète-la à… »", #o.steps > 2 and o.steps[1].text:find("^Deviens ") and o.steps[#o.steps].text:find("^Achète%-la à ") ~= nil and o.now > 1 and o.steps[1].done == false, texts(g))
G.remove("item", 19308)
G.add("item", 19083); g = goal(19083)
o = G.steps(g)
check("réputation déjà atteinte : étape cochée, l'achat en cours avec le marchand pour lieu", o.steps[1].done == true and o.now == 2 and o.at ~= nil, texts(g))
G.remove("item", 19083)
-- Fabrication : les matières comptées, puis la fabrication
ns.RecipeSpellOfItem = function() return 9999 end
ns.RecipeReagents = function() return { { id = 2840, n = 8 }, { id = 2880, n = 2 } } end
OWN[2840] = 3; OWN[2880] = 5
G.add("item", 2870); g = goal(2870)
o = G.steps(g)
check("fabrication : une ligne par matière, comptée", #o.steps == 3 and o.steps[1].cur == 3 and o.steps[1].need == 8 and o.steps[1].done == false and o.steps[2].done == true and o.steps[2].cur == 2, texts(g))
check("fabrication : puis « Fais-la fabriquer » (tu ne connais pas la recette)", o.steps[3].text:find("^Fais%-la fabriquer") ~= nil and o.now == 1, texts(g))
S.redraw()
check("à l'écran : « - matière : 3/8 »", S.blocks[1].lines[1]:GetText():find(" : 3/8$") ~= nil, S.blocks[1].lines[1]:GetText())
check("à l'écran : matière réunie cochée, sans compte", S.blocks[1].lines[2]:GetText():find("ReadyCheck", 1, true) ~= nil and not S.blocks[1].lines[2]:GetText():find("/", 13, true), S.blocks[1].lines[2]:GetText())
OWN[2840] = 8; refresh()
check("matières réunies : la fabrication devient l'étape en cours", G.steps(g).now == 3, texts(g))
G.remove("item", 2870)
-- Réputation, JcJ, monde, source inconnue : jamais vide, jamais d'erreur
for _, id in ipairs({ 20041, 272452, 720, 4988, 776, 870, 280450 }) do
  G.add("item", id); g = goal(id)
  o = G.steps(g)
  check("pièce " .. id .. " : des étapes lisibles", #o.steps >= 1 and o.steps[1].text ~= "" and o.title ~= nil, texts(g))
  G.remove("item", id)
end
G.add("item", 280450); g = goal(280450)
check("jeton de raid : le jeton, puis l'échange", texts(g):find("jeton", 1, true) ~= nil and G.steps(g).steps[#G.steps(g).steps].text:find("^Échange") ~= nil, texts(g))
G.remove("item", 280450)
-- Étape sans lieu : le clic le dit, sans rien poser
G.add("item", 720); g = goal(720); WAY = nil
check("étape sans lieu connu : pas de repère, et c'est dit", G.go(g) == false and WAY == nil and lastNote():find("Pas de lieu connu", 1, true) ~= nil, lastNote())
G.remove("item", 720)

---------------------------------------------------------------------------
-- 6) La liste de souhaits : l'étoile suit, la retirer ne suit plus
---------------------------------------------------------------------------
ns:ToggleWish(DUNGEON)
check("étoile posée : la pièce devient un objectif", G.has("item", DUNGEON) and ns:Wishlist()[DUNGEON] == true)
ns:ToggleWish(DUNGEON)
check("étoile retirée : plus suivie", not G.has("item", DUNGEON))
ns:SetConfort("goalsWish", false)
ns:ToggleWish(DUNGEON)
check("réglage coupé : l'étoile ne suit plus rien", not G.has("item", DUNGEON))
ns:ToggleWish(DUNGEON)
ns:SetConfort("goalsWish", true)
ns:ToggleWish(DUNGEON, "Autre Perso-")
check("liste d'un autre personnage : rien n'est suivi ici", not G.has("item", DUNGEON))

---------------------------------------------------------------------------
-- 7) Beaucoup d'objectifs, repli, Maj + clic, réglage coupé
---------------------------------------------------------------------------
local many = { 647, 744, 19308, 19083, 2870, 20041, 272452, 720, 776, 870, 280450, 4988 }
for _, id in ipairs(many) do G.add("item", id) end
check("douze objectifs au plus", #G.list() == 12 and select(2, G.add("item", 1992)) == "full")
G.follow("item", 1992)
check("un de trop : c'est dit", lastNote():find("cesse d'en suivre un", 1, true) ~= nil, lastNote())
TB.bottom = 300 -- (peu de place sous la liste du jeu)
S.redraw()
check("pas la place pour tous : le reste est compté", S.shown() < 12 and S.shown() >= 1 and S.more():IsShown() and S.more():GetText():find("autres? objectifs?") ~= nil, S.shown() .. " · " .. S.more():GetText())
S.head():GetScript("OnClick")()
check("replié : plus aucun objectif, leur nombre sur une ligne", S.shown() == 0 and S.win():IsShown() and S.more():GetText() == "12 objectifs suivis" and ns.db.goalsFolded == true, S.more():GetText())
S.head():GetScript("OnClick")()
check("déplié : ils reviennent", S.shown() >= 1 and ns.db.goalsFolded == nil)
SHIFT = true
local first = S.blocks[1].btn.goal
S.click(S.blocks[1].btn, "LeftButton")
SHIFT = false
check("Maj + clic : plus suivi, gardé dans le journal, et c'est dit", not G.has(first.kind, first.id) and G.get(first.kind, first.id) == first and #G.list() == 12 and lastNote():find("plus à l'écran", 1, true) ~= nil, lastNote())
-- La petite croix, à droite du nom (01/01/2027, « on doit pouvoir ne plus suivre »)
do
  local b = S.blocks[1]
  local g, n = b.btn.goal, #G.list()
  local al; b.x.icon.SetAlpha = function(_, v) al = v end; b.x.icon.GetAlpha = function() return al end; b.btn.paint()
  check("la croix est là, discrète", rawget(b, "x") and b.x.icon:GetAlpha() < 0.5, b.x.icon:GetAlpha())
  b.btn:GetScript("OnEnter")(b.btn); check("souris sur l'objectif : elle se voit bien", b.x.icon:GetAlpha() > 0.8); b.btn:GetScript("OnLeave")(b.btn)
  b.x:GetScript("OnEnter")(b.x); check("souris dessus : pleine", b.x.icon:GetAlpha() == 1); b.x:GetScript("OnLeave")(b.x)
  b.x:GetScript("OnClick")(b.x)
  check("un clic sur la croix : plus suivi, et c'est dit", not G.has(g.kind, g.id) and G.get(g.kind, g.id) == g and #G.list() == n and lastNote():find("plus à l'écran", 1, true) ~= nil, lastNote())
  G.refresh(); check("et il ne revient pas tout seul", not G.has(g.kind, g.id))
  check("le suivre de nouveau : il revient, le même", G.add(g.kind, g.id) == true and G.has(g.kind, g.id) and G.get(g.kind, g.id) == g and g.off == nil)
  -- (journal coupé : ne plus suivre retire pour de bon, comme avant)
  ns:SetConfort("goalsLog", false); b = S.blocks[1]; g = b.btn.goal; b.x:GetScript("OnClick")(b.x)
  check("rubrique du journal coupée : la croix le retire", G.get(g.kind, g.id) == nil and #G.list() == n - 1 and lastNote():find("tu ne le suis plus", 1, true) ~= nil, lastNote())
  ns:SetConfort("goalsLog", true)
end
ns:SetConfort("goals", false)
check("réglage coupé : le bloc part, la liste est gardée", S.shown() == 0 and not S.win():IsShown() and #G.list() == 11)
ns:SetConfort("goals", true)
check("réglage remis : le bloc revient", S.shown() >= 1)
-- Une source qui casse ne casse pas le bloc
local rawItem = G.kinds.item
G.kinds.item = function() error("panne") end
G.changed()
check("une panne dans une source : le bloc reste, sans erreur", S.win():IsShown())
G.kinds.item = rawItem
G.changed()

---------------------------------------------------------------------------
-- 8) La première fois : cinq souhaits deviennent des objectifs ; objectifs atteints rangés à l'arrivée en jeu
---------------------------------------------------------------------------
for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
local w = ns:Wishlist()
for id in pairs(w) do w[id] = nil end
for _, id in ipairs({ 647, 744, 19308, 19083, 2870, 20041, 720 }) do w[id] = true end
w[999999999] = true -- (pas une pièce connue)
OWN[720] = 1 -- (déjà à toi)
ns.db.goalsSeeded = nil
G._retidy()
check("première fois : cinq souhaits suivis, ni ceux déjà à toi ni les inconnus", #G.list() == 5 and not G.has("item", 720) and not G.has("item", 999999999), #G.list())
for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
G._retidy()
check("une seule fois : rien n'est remis ensuite", #G.list() == 0)
G.add("item", 647); G.add("item", 744)
goal(647).done = 12345
G._retidy()
check("arrivée en jeu : l'objectif atteint est rangé, l'autre reste", #G.list() == 1 and G.has("item", 744))

---------------------------------------------------------------------------
-- 9) Enchantements : celui conseillé pour un emplacement, ses matières, puis qui le pose
---------------------------------------------------------------------------
for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
G.changed()
local ADV = { { slot = 16, status = "missing", best = { effect = 1900, name = "Croisé" } }, { slot = 5, status = "ok", cur = { effect = 1, name = "Vie" } },
  { slot = 8, status = "better", best = { effect = 2, name = "Vitesse" } }, { slot = 3, status = "none" } }
ns.EnchantAdvice = function() return ADV end
ns.EnchantPick = function(_, x) return x.best end
ns.EnchantName = function(_, e) return e.name end
local NEEDS = { rows = { { id = 12811, n = 2, have = 0 }, { id = 12808, n = 4, have = 4 } } }
ns.EnchantNeeds = function() return NEEDS end
local HOW, MAKERS = "|cff40ff40Guilde : Alia|r", { { name = "Alia", online = true }, { name = "Bob", online = false } }
ns.EnchantHowTo = function() return HOW, true end
ns.EnchantMakers = function() return MAKERS end
local todoSlots = G.enchTodo()
check("enchantements à poser : seulement ceux qui manquent ou qui ont mieux", #todoSlots == 2 and todoSlots[1] == 16 and todoSlots[2] == 8, table.concat(todoSlots, " "))
check("suivre tous ceux à poser", G.followMany("ench", todoSlots, true) == 2 and G.hasAll("ench", todoSlots))
check("déjà posé : rien à suivre", select(2, G.add("ench", 5)) == "owned")
g = nil
for _, x in ipairs(G.list()) do if x.kind == "ench" and x.id == 16 then g = x end end
o = G.steps(g)
check("titre : l'enchantement et son emplacement", o.title:find("^Croisé · ") ~= nil, o.title)
check("matières comptées, celle réunie cochée", o.steps[1].cur == 0 and o.steps[1].need == 2 and o.steps[2].done == true and o.now == 1, texts(g))
check("puis qui le pose : la guilde, en ligne d'abord", o.steps[3].text == "Demande-le à Alia (en ligne) ou 1 autre de la guilde", o.steps[3].text)
HOW, MAKERS = "|cff40ff40Tu sais le faire.|r", {}
G.changed(); o = G.steps(g)
check("tu sais le faire : « Pose-le sur ta pièce »", o.steps[3].text == "Pose-le sur ta pièce", o.steps[3].text)
HOW = "Enchantement 300 · recette : butin"
G.changed(); o = G.steps(g)
check("personne ne sait : comment avoir la recette", o.steps[3].text:find("recette", 1, true) ~= nil, o.steps[3].text)
S.redraw()
check("à l'écran avec les autres", S.shown() == 2)
SOUNDS = 0; ns:SetConfort("goalsSound", true)
ADV[1].status = "ok"; ADV[1].cur = ADV[1].best
refresh()
check("enchantement posé : objectif atteint, son de quête", g.done ~= nil and G.steps(g).done and SOUNDS == 1, SOUNDS)
check("ne plus suivre ceux de la page", G.followMany("ench", { 16, 8 }, false) == 2 and #G.list() == 0)
G.add("ench", 12); g = G.list()[1]
check("emplacement vide : c'est dit, sans erreur", g and G.steps(g).steps[1].text:find("^Équipe d'abord") ~= nil)
G.remove("ench", 12)

---------------------------------------------------------------------------
-- 10) Métier : le plan que tu suis est un objectif, et l'inverse
---------------------------------------------------------------------------
local PLAN = { line = 164, to = 300, on = true, steps = {} }
local ACT = { title = "12 × Barre de bronze", sub = "jusqu'à 125", mats = { { id = 2840, need = 12, have = 5 }, { id = 3576, need = 12, have = 12 } },
  button = { "M'y emmener", function() end, place = { map = 1411, x = 33, y = 44, label = "Forgeron" } } }
local STOPPED = 0
ns.PlanFollowed = function() return PLAN end
ns._PlanNow = function() return ACT, PLAN, 110, 150 end
ns.RecipeLineLabel = function() return "Forge" end
ns.RecipeLineIcon = function() return "icone" end
ns.PlanGuideStop = function() STOPPED = STOPPED + 1; PLAN.on = nil end
G.sync()
g = G.list()[1]
check("plan suivi : il devient un objectif", #G.list() == 1 and g.kind == "prof" and g.id == 164)
o = G.steps(g)
check("titre : le métier et la compétence visée", o.title == "Forge : 300", o.title)
check("l'étape du moment, avec son lieu", o.steps[1].text == "12 × Barre de bronze · jusqu'à 125" and o.at and o.at.map == 1411 and o.at.label == "Forgeron", texts(g))
check("ce qui manque seulement, compté", #o.steps == 3 and o.steps[2].cur == 5 and o.steps[2].need == 12, texts(g))
check("ta compétence en dernière ligne", o.steps[3].text == "Compétence" and o.steps[3].cur == 110 and o.steps[3].need == 300)
WAY = nil
check("clic : la flèche va au lieu de l'étape", G.go(g) == true and WAY and WAY.uiMapID == 1411)
G.sync(); G.sync()
check("relu plusieurs fois : toujours un seul", #G.list() == 1)
PLAN.line = 171; G.sync()
check("autre plan suivi : l'objectif change de métier", #G.list() == 1 and G.list()[1].id == 171)
PLAN.line = 164; G.sync(); g = G.list()[1]
SHIFT = true; S.redraw(); S.click(S.blocks[1].btn, "LeftButton"); SHIFT = false
check("Maj + clic : plus suivi, mais le plan continue et l'objectif reste au journal", STOPPED == 0 and #G.list() == 1 and G.isOff(G.list()[1]) and S.shown() == 0, STOPPED)
G.sync(); check("… la relecture du plan ne le remet pas à l'écran", #G.list() == 1 and G.isOff(G.list()[1]))
G.drop(G.list()[1])
check("abandonné : le plan s'arrête", STOPPED == 1 and #G.list() == 0, STOPPED)
PLAN.on = true; G.sync()
ACT = { title = "Objectif atteint, bravo !", done = true }
SOUNDS = 0
refresh()
g = G.list()[1]
check("compétence atteinte : objectif atteint", g and g.done ~= nil and G.steps(g).done and SOUNDS == 1)
S.redraw(); S.click(S.blocks[1].btn, "LeftButton")
check("clic sur l'objectif atteint : rangé, et le plan n'est plus suivi", #G.list() == 0 and STOPPED == 2, STOPPED)
ns.PlanFollowed = function() return nil end
G.sync()

---------------------------------------------------------------------------
-- 11) Réputation : celle que tu suis est un objectif
---------------------------------------------------------------------------
local WATCH, REP = 529, { 6, "Aube d'argent", 3200, 12000 }
FACTION_STANDING_LABEL6, FACTION_STANDING_LABEL8 = "Honoré", "Exalté"
ns.RepWatched = function() return WATCH end
ns.RepWatch = function(f) if WATCH == f then WATCH = nil else WATCH = f end; G.sync() end
ns._FactionProgress = function() return REP[1], REP[2], REP[3], REP[4] end
local GIVERS, NG = { [11] = { { 1, 250 } }, [22] = { { 2, 150 } } }, 2
ns.RepWatchGivers = function() return GIVERS, NG end
ns.RepNpc = function(id) return id == 22 and { map = 1423, x = 80, y = 60, fr = "Duc Nicolas" } or { map = 1422, x = 70, y = 73, fr = "Argent Officier" } end
C_Map.GetBestMapForUnit = function() return 1423 end
G.sync()
g = G.list()[1]
check("réputation suivie : elle devient un objectif", #G.list() == 1 and g.kind == "rep" and g.id == 529)
o = G.steps(g)
check("titre : la faction ; première ligne : où tu en es", o.title == "Aube d'argent" and o.steps[1].text == "Honoré" and o.steps[1].cur == 3200 and o.steps[1].need == 12000, texts(g))
check("puis les donneurs, le plus proche dans ta zone pour lieu", o.steps[2].text == "2 donneurs de quêtes ont quelque chose pour toi" and o.at and o.at.map == 1423 and o.at.label == "Duc Nicolas", texts(g))
GIVERS, NG = {}, 0
G.changed(); o = G.steps(g)
check("aucune quête à prendre : c'est dit, sans lieu", o.steps[2].text == "Aucune quête à prendre pour l'instant" and o.steps[2].at == nil)
S.redraw()
check("à l'écran : « - Honoré : 3200/12000 »", S.blocks[1].lines[1]:GetText() == "- Honoré : 3200/12000", S.blocks[1].lines[1]:GetText())
ns:SetConfort("goalsLog", false); SHIFT = true; S.click(S.blocks[1].btn, "LeftButton"); SHIFT = false; ns:SetConfort("goalsLog", true)
check("Maj + clic : la réputation n'est plus suivie", WATCH == nil and #G.list() == 0)
WATCH = 529; REP[1] = 8; G.sync(); refresh()
g = G.list()[1]
check("exalté : objectif atteint", g and g.done ~= nil and G.steps(g).steps[1].text == "Exalté")
G._retidy()
check("à l'arrivée en jeu : rangé, et la réputation n'est plus suivie", #G.list() == 0 and WATCH == nil)
-- Les reflets ne comptent pas dans la limite, et une pièce reste suivie à côté
WATCH, REP[1] = 529, 6
G.sync(); G.add("item", 647)
check("une pièce et une réputation ensemble", #G.list() == 2)

---------------------------------------------------------------------------
-- 12) Rien n'a bougé : rien n'est redessiné ; en combat : relu après
---------------------------------------------------------------------------
local DRAWS = 0
G.onChange(function() DRAWS = DRAWS + 1 end)
refresh()
DRAWS = 0
refresh(); refresh()
check("sacs qui changent sans toucher un objectif : aucun redessin", DRAWS == 0, DRAWS)
REP[3] = 3300
refresh()
check("la réputation a monté : redessiné une fois", DRAWS == 1 and S.blocks[1].lines[1]:GetText() == "- Honoré : 3300/12000", DRAWS)
local realCombat = InCombatLockdown
InCombatLockdown = function() return true end
REP[3] = 3400; DRAWS = 0
G.soon("BAG_UPDATE_DELAYED"); RunTimers()
check("en combat : rien n'est relu", DRAWS == 0 and G.steps(G.list()[1]).steps[1].cur == 3300, DRAWS)
InCombatLockdown = realCombat
G.soon("PLAYER_REGEN_ENABLED"); RunTimers()
check("fin du combat : relu une fois", DRAWS == 1 and G.steps(G.list()[1]).steps[1].cur == 3400, DRAWS)
DRAWS = 0
G.soon("PLAYER_REGEN_ENABLED"); RunTimers()
check("fin d'un combat sans changement : rien", DRAWS == 0, DRAWS)

---------------------------------------------------------------------------
-- 13) Pièce fabriquée : qui la sait ; liste pleine : c'est dit
---------------------------------------------------------------------------
ns.RecipeKnown = function() return false end
ns.RecipeBySpell = function() return { spell = 1 } end
ns.CraftListMakers = function() return { "Alia", "Bob" } end
G.add("item", 2870); g = nil
for _, x in ipairs(G.list()) do if x.id == 2870 then g = x end end
o = G.steps(g)
check("fabriquée par un autre : son nom est donné", o.steps[#o.steps].text:find("^Fais%-la fabriquer par Alia %(") ~= nil and o.steps[#o.steps].text:find("ou 1 autre$") ~= nil, o.steps[#o.steps].text)
ns.CraftListMakers = function() return {} end
G.changed(); o = G.steps(g)
check("personne ne la sait : le métier à chercher", o.steps[#o.steps].text:find("^Fais%-la fabriquer %(") ~= nil, o.steps[#o.steps].text)
for i = #G.list(), 1, -1 do table.remove(G.list(), i) end
WATCH = nil; G.changed()
ADV = {}
for i = 1, 14 do ADV[i] = { slot = i, status = "missing", best = { effect = i, name = "E" .. i } } end
local many = G.enchTodo()
local nOk, nFull = G.followMany("ench", many, true)
check("liste pleine : 12 suivis, 2 refusés et comptés", nOk == 12 and nFull == 2, tostring(nOk) .. " " .. tostring(nFull))
check("le bouton sait qu'ils sont suivis (pour pouvoir les retirer)", G.hasAll("ench", many))
check("tout retirer d'un coup", G.followMany("ench", many, false) == 12 and #G.list() == 0 and not G.hasAll("ench", many))

---------------------------------------------------------------------------
-- 14) Aux limites (seconde vérification) : rang JcJ, réputation, lieu fermé, un seul donneur, un seul artisan
---------------------------------------------------------------------------
do
  local keepDB, keepParse = ns.DBItem, ns.ParseSource
  local SRC
  ns.DBItem = function(id) return { id = id, src = "essai" } end
  ns.ParseSource = function() return SRC[1], SRC[2], SRC[3], SRC[4] end
  local function steps(src) SRC = src; return G.kinds.item({ kind = "item", id = 990001 }).steps end
  local NEED, RANK = 6, 6
  ns.PvPRankRequired = function() return NEED end
  ns.PvPRank = function() return RANK end
  ns.PvPCostShort = function() return "" end
  local s = steps({ "p" })
  check("PvP : rang juste atteint, étape cochée", s[1].text == "Atteins le rang 6" and s[1].done and s[1].cur == 6, s[1].text)
  RANK = 5; s = steps({ "p" })
  check("… un rang en dessous : 5/6, pas cochée", not s[1].done and s[1].cur == 5 and s[1].need == 6)
  NEED = 0; s = steps({ "p" })
  check("… sans rang demandé : pas de « Atteins le rang 0 »", #s == 2 and s[1].text == "Réunis l'honneur demandé", s[1].text)
  local ST = 6
  ns.FactionStanding = function() return ST end ns._FactionProgress = function() return ST end
  ns.SourceText = function() return "Aube d'argent : Honoré" end
  check("réputation : juste au niveau, cochée", steps({ "r", "529", "6" })[1].done == true)
  ST = 5
  check("… un niveau en dessous : non", steps({ "r", "529", "6" })[1].done == false)
  ST = nil
  check("… réputation inconnue : non, sans erreur", steps({ "r", "529", "6" })[1].done == false)
  local OPEN = false
  ns.InstanceOpen = function() return OPEN end
  check("donjon pas encore ouvert : c'est dit", steps({ "d", "2017", "10558" })[2].text:find("(pas encore ouvert)", 1, true) ~= nil)
  OPEN = true
  check("… ouvert : rien de plus", steps({ "d", "2017", "10558" })[1].text:find("ouvert", 1, true) == nil)
  OPEN = nil
  check("… on ne sait pas : rien d'inventé", steps({ "d", "2017", "10558" })[1].text:find("ouvert", 1, true) == nil)
  ns.DBItem, ns.ParseSource = keepDB, keepParse
  -- Un seul donneur de quêtes
  REP = { 6, "Aube d'argent", 3200, 12000 }
  GIVERS, NG = { [22] = { { 2, 150 } } }, 1
  local r = G.kinds.rep({ kind = "rep", id = 529 })
  check("un seul donneur : nommé, avec son lieu", r.steps[2].text == "Duc Nicolas a une quête pour toi" and r.steps[2].at and r.steps[2].at.map == 1423, r.steps[2].text)
  GIVERS = { [11] = {}, [12] = {} }; NG = 2
  local a, b = G.kinds.rep({ id = 529 }).steps[2].at, G.kinds.rep({ id = 529 }).steps[2].at
  check("ailleurs : toujours le même donneur", a and b and a.map == b.map and a.x == b.x and a.map == 1422)
  -- L'enchantement : un seul artisan, puis deux
  ADV = { { slot = 5, status = "missing", best = { effect = 1, name = "E1" } } }
  local keepM, keepH = ns.EnchantMakers, ns.EnchantHowTo
  local MK = { { name = "Alia", online = true } }
  ns.EnchantMakers = function() return MK end
  ns.EnchantHowTo = function() return "Un enchanteur" end
  G.forget()
  local function lastE() local e = G.kinds.ench({ id = 5 }); return e.steps[#e.steps].text end
  check("un seul artisan : pas de « ou 0 autre »", lastE() == "Demande-le à Alia (en ligne)", lastE())
  MK[2] = { name = "Bob" }
  check("deux : « ou 1 autre de la guilde »", lastE() == "Demande-le à Alia (en ligne) ou 1 autre de la guilde", lastE())
  MK[3] = { name = "Cid" }
  check("trois : au pluriel", lastE():find("ou 2 autres de la guilde$") ~= nil, lastE())
  ns.EnchantMakers, ns.EnchantHowTo = keepM, keepH
end

if fails > 0 then error(fails .. " échec(s)") end
print("OBJECTIFS : OK")
