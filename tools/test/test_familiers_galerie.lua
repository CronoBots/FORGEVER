-- Familiers : galerie des bêtes, fiche à droite, « Pour toi », apparences, plan de dressage ; traque (bêtes suivies, points
-- sur la carte, dernière fois vue, retour possible, alerte) ; fiche au survol.
dofile("tools/test/wowmock.lua")
PLAYER = { class = "HUNTER", level = 25, faction = "Horde", name = "Drakotan" }
local fails = 0
local function check(label, ok, why) print((ok and "OK     " or "ÉCHEC  ") .. label .. ((not ok and why ~= nil) and (" · " .. tostring(why)) or "")); if not ok then fails = fails + 1 end end
local NOW = 1766400000
GetServerTime = function() return NOW end
C_Spell = C_Spell or {}; C_Spell.GetSpellName = function() return nil end
UNITS = { player = { level = 25 } }
UnitLevel = function(u) return UNITS[u] and UNITS[u].level or 0 end
UnitGUID = function(u) return UNITS[u] and UNITS[u].guid end
UnitName = function(u) if u == "player" then return PLAYER.name end return UNITS[u] and UNITS[u].name end
UnitExists = function(u) return UNITS[u] ~= nil end
UnitIsDead = function(u) return UNITS[u] and UNITS[u].dead or false end
UnitCreatureFamily = function(u) return UNITS[u] and UNITS[u].family end
UnitPlayerControlled = function(u) return UNITS[u] and UNITS[u].tamed or false end
IsInInstance = function() return false end
C_Map.GetBestMapForUnit = function() return 1413 end
C_Map.GetPlayerMapPosition = function() return { x = 0.62, y = 0.33 } end
C_Map.GetMapInfo = function(m) return { name = "Carte " .. m } end
C_PetInfo = C_PetInfo or {}
C_PetInfo.GetPetTrainingPoints = function() return 80, 30 end
-- Carte du monde
local child = CreateFrame("Frame"); child.GetWidth = function() return 1000 end; child.GetHeight = function() return 700 end
WorldMapFrame = CreateFrame("Frame"); WorldMapFrame.ScrollContainer = { Child = child }
local shownMap = 1413
WorldMapFrame.GetMapID = function() return shownMap end; WorldMapFrame.OnMapChanged = function() end; WorldMapFrame.GetCanvasScale = function() return 1 end
WorldMapFrame:Show()
hooksecurefunc = hooksecurefunc or function(t, k, f) local o = t[k]; t[k] = function(...) o(...); f(...) end end
local ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); FireEvent("PLAYER_ENTERING_WORLD"); RunTimers()
ns.TrainerKnown = function() return false end
local pins = {}
ns.GoTo = function(map, x, y, name) pins[#pins + 1] = { map = map, x = x, y = y, name = name }; return true end
local notices = {}
ns.Notice = function(t) notices[#notices + 1] = tostring(t) end

-- Données
local all = ns.PetBeasts()
check("données : près de 700 bêtes", #all > 680, #all)
local bad, looks, speeds, back = nil, {}, 0, 0
for _, b in ipairs(all) do
  if not b.f or b.en == "" or b.hi < b.lo then bad = b.id end
  for _, t in ipairs(b.teach) do
    local a; for _, x in ipairs(ns.PET_ABILITIES) do if x[1] == t.key then a = x end end
    if not (a and a.r[t.rank]) then bad = b.id .. " " .. t.key .. " " .. t.rank end
  end
  for _, p in ipairs(b.places) do for _, s in ipairs(p.pts) do if s[1] < 0 or s[1] > 100 or s[2] < 0 or s[2] > 100 then bad = b.id .. " point" end end end
  looks[b.look] = true
  if b.speed > 0 then speeds = speeds + 1; if b.speed < 0.8 or b.speed > 4 then bad = b.id .. " vitesse" end end
  if b.back then back = back + 1; if b.back[2] < b.back[1] or b.back[1] < 10 then bad = b.id .. " délai " .. b.back[1] end end
end
check("données : cohérentes", bad == nil, bad)
check("données : vitesses et réapparitions", speeds > 550 and back > 450, speeds .. " " .. back)

-- Galerie et fiche
ns:ShowHub("pets"); local hub = WFOHubFrame
local function find(pred) for _, d in ipairs(hub.list) do if pred(d) then return d end end end
-- Accueil de la page (01/01/2027) : les familles, une carte chacune, puis quelques bêtes conseillées
local sheet
local function famCard(f) return find(function(d) return d.key == "fam:" .. f end) end
do
  local n, sum = 0, 0
  for _, d in ipairs(hub.list) do if d.fam then n = n + 1; sum = sum + tonumber(d.count:match("%d+")) end end
  check("la page commence par les familles", ns._PetsView.view == "fam" and hub.list[1].fam and hub.list[1].cell >= 3 and n >= 18, n)
  check("… et leurs nombres font toutes les bêtes", sum == #all, sum)
  local cats = 0; for _, b in ipairs(all) do if b.fam == "Cat" then cats = cats + 1 end end
  check("Félin : le vrai nombre de bêtes", famCard("Cat").count == cats .. " bêtes" and cats > 60, famCard("Cat").count)
  local t = find(function(d) return d.tipBeast ~= nil end)
  check("des bêtes conseillées, un clic ouvre leur famille", t ~= nil)
  t.onClick()
  check("… sur la bonne bête", ns._PetsView.famOpen == t.tipBeast.fam and ns._PetSheet.b.id == t.tipBeast.id, ns._PetSheet.b.en)
  ns._PetHome()
  PickChoice(hub.toolButtons[2], "Défense")
  local wrong; for _, d in ipairs(hub.list) do if d.fam and d.fam[3] ~= "d" then wrong = d.title end end
  check("rôle : que les familles de défense", famCard("Turtle") and not famCard("Cat") and not wrong, wrong)
  PickChoice(hub.toolButtons[2], "Toutes")
  famCard("Cat").onClick()
  sheet = ns._PetSheet
  local looks, band, beasts = 0, find(function(d) return d.key == "band:Cat" end), 0
  for _, d in ipairs(hub.list) do if d.key and d.key:find("^flook:") then looks = looks + 1 end end
  check("Félin : bandeau, apparences en 3D, techniques, fiche", band and looks == #ns._PetFamily("Cat").looks and looks >= 15 and find(function(d) return d.key == "fabi:Prowl" end) and sheet:IsShown()
    and hub.pageTitle._text == "Félin", looks)
  check("la fiche dit qui porte l'apparence et où la trouver", sheet.heads[2]:GetText() == "Qui la porte" and sheet.heads[3]:GetText() == "Où la trouver", sheet.heads[2]:GetText())
  check("« Familles » reste allumée dans la liste", hub.navButtons.pets.subOn == false and hub.navButtons.pets.navName == "Familles")
  PickChoice(hub.toolButtons[2], "Toutes ses bêtes")
  for _, d in ipairs(hub.list) do if d.beast then beasts = beasts + 1; if d.beast.fam ~= "Cat" then beasts = -999 end end end
  check("toutes ses bêtes", beasts == cats, beasts)
  PickChoice(hub.toolButtons[3], "À ta portée")
  local high; for _, d in ipairs(hub.list) do if d.beast and d.beast.lo > 25 then high = d.beast.en end end
  check("à ta portée : rien de trop haut", not high, high)
  PickChoice(hub.toolButtons[3], "Tous les niveaux")
  ns._PetsView.famMode = "look"
  -- Retour : la galerie
  hub.toolButtons[1]._scripts.OnClick(hub.toolButtons[1])
  check("retour aux familles", ns._PetsView.famOpen == nil and famCard("Cat") ~= nil)
  PickChoice(hub.toolButtons[1], "Apparences"); check("les apparences d'un clic", ns._PetsView.view == "look")
end
hub.navButtons["pets:best"]._scripts.OnClick(hub.navButtons["pets:best"], "LeftButton")
do
  local n, high = 0, nil
  for _, d in ipairs(hub.list) do if d.beast then n = n + 1; if d.beast.lo > 25 then high = d.beast.en end end end
  check("meilleure bête : trois listes courtes, à ton niveau", n >= 12 and n <= 26 and not high and hub.list[1].header == "Les plus recherchées", high or n)
  local dmg, _, fast = ns._PetBest()
  check("PvP : la plus rapide d'abord", fast[1].speed <= fast[#fast].speed and #dmg == 6)
end
-- Vues dans la liste de gauche : d'une à l'autre d'un clic, sans retour (22/12/2026)
local function nav(k) local b = hub.navButtons[k]; b._scripts.OnClick(b, "LeftButton") end
check("dans l'onglet de la classe, ses vues sans retrait ; « Familles » s'éteint", hub.subject[1] == "class" and hub.tabButtons.class:IsShown()
  and hub.navButtons["pets:best"].child == false and hub.navButtons.pets.navName == "Familles" and hub.navButtons.pets.subOn == true)
do -- Interrupteur : coupé, l'onglet quitte le menu ; rallumé, il revient
  local r = ns.ConfortRow("addon:FORGEVER_Familiers")
  local function there() local b = hub.navButtons.pets; for _, o in ipairs(hub.topNav.row) do if b and o.b == b then return true end end return false end
  ns.db.hiddenPages = ns.db.hiddenPages or {}
  local was = there()
  ns.db.hiddenPages.pets = true; ns._BuildNav(hub); local off = there()
  ns.db.hiddenPages.pets = nil; ns._BuildNav(hub)
  check("interrupteur du module : ses lignes partent et reviennent", r and was and not off and there())
end
check("sous-menu : huit lignes en plus des familles, celle ouverte allumée", hub.navButtons["pets:best"].active and #ns._PetLines() == 8)
local function about(name) PickChoice(hub.toolButtons[0], name) end -- (01/01/2027 : en haut de « Toutes les bêtes »)
nav("pets:beast"); about("Bêtes rares")
check("bêtes rares : que des rares", #hub.list > 70 and find(function(d) return not (d.beast.rare or d.beast.call) end) == nil and hub.navButtons["pets:beast"].active, #hub.list)
nav("pets"); check("« Familles » : la galerie", ns._PetsView.view == "fam")
nav("pets:beast"); about("Près de moi")
do
  local ok = ns._PetsView.view == "near"
  for _, d in ipairs(hub.list) do if d.beast and not d.beast.places[1] then ok = false end end
  check("près de moi : les bêtes de la zone", ok, #hub.list)
end
ns._PetsView.view = "home"; ns._PetsView.fam = nil; hub.query = "humar"; ns:ShowHub("pets")
check("recherche depuis les familles (et l'ancienne adresse « home ») : toutes les bêtes", find(function(d) return d.beast and d.beast.id == 5828 end) ~= nil and ns._PetsView.view == "fam")
nav("pets:beast")
check("toutes les bêtes : la galerie", ns._PetsView.view == "beast" and #hub.list == #all, #hub.list)
check("fiche montrée", sheet and sheet:IsShown() and sheet.b == hub.list[1].beast)
local humar = find(function(d) return d.beast.id == 5828 end)
humar.onClick()
check("clic : la fiche de Humar", sheet.b.id == 5828 and sheet.cells[1].val:GetText():find("1,3", 1, true), sheet.cells[1].val:GetText())
sheet.go._scripts.OnClick(sheet.go)
check("voir sur la carte : repère", pins[1] and pins[1].map == 1413 and math.abs(pins[1].x - 62.1) < 0.1, pins[1] and pins[1].x)
-- Brèchedent : ses trois lieux, un par ligne ; carte : trois points numérotés
ns._PetsView.pick = 2850; ns:ShowHub("pets")
do
  local n = 0
  for _, l in ipairs(sheet.lines) do if l:IsShown() and (l.name:GetText() or ""):find("· lieu %d") then n = n + 1 end end
  check("Brèchedent : trois lieux dans la fiche", n == 3 and sheet.go.text:GetText():find("3 lieux", 1, true), n)
  local way
  C_Map.GetUserWaypoint = function() return { uiMapID = way[1], position = { x = way[2] / 100, y = way[3] / 100 } } end -- (le repère est posé)
  way = { 1418, 60.4, 30.1 }
  ns.ShowPetArea(2850, 1418, 60.4, 30.1); local a = ns._PetArea()
  check("… et sur la carte, numérotés", a and #a.spots == 3 and a.numbered and #a.polys == 3)
  check("Barnabus : les zones oubliées", #ns.PetSpots(2753, 1418) == 3)
  way = { 1437, 47.3, 59.2 }
  check("bête sans contour : pas d'erreur", ns.ShowPetArea(1112, 1437, 47.3, 59.2) == true and ns._PetArea().map == 1437)
end
-- Rangs : seulement le plus haut possible à ton niveau
do
  local bite; for _, a in ipairs(ns.PET_ABILITIES) do if a[1] == "Bite" then bite = a end end
  UNITS.player.level = 60
  local top = ns.PetTopRank(bite)
  local both = {}
  for i, b in ipairs(ns._PetWantedList()) do both[b.id] = i; print("recherchée", i, b.en, b.lo, b.speed) end
  check("niveau 60 : Brèchedent et Ta'shkal en tête", both[2850] and both[268231] and both[2850] <= 2 and both[268231] <= 2, both[2850])
  local seen
  nav("pets:best"); for _, d in ipairs(hub.list) do if d.beast and d.beast.id == 268231 then seen = d end end
  check("Ta'shkal : parmi les meilleures, avec la façon de l'obtenir", seen and seen.how ~= nil and seen.line ~= nil)
  nav("pets:beast"); about("Bêtes rares"); check("… et parmi les rares", find(function(d) return d.beast.id == 268231 end) ~= nil); nav("pets:beast")
  check("niveau 60 : Morsure 8 conseillée, pas Morsure 3", top == 8 and ns._PetRankWanted("Bite", 8) and not ns._PetRankWanted("Bite", 3), top)
  check("Morsure 3 : un meilleur rang est possible", (ns._PetRankSay("Bite", 3)):find("8", 1, true) ~= nil)
  UNITS.player.level = 25
  check("niveau 25 : un rang de son niveau", ns.PetTopRank(bite) < 8 and ns.PetTopRank(bite) >= 3, ns.PetTopRank(bite))
end
local S = ns._PetsView
for _, k in ipairs({ "hot", "top", "level", "here", "learn", "rare", "elite", "fast", "new" }) do
  S.kind = k; ns:ShowHub("pets")
  check("filtre " .. k .. " : une partie des bêtes", #hub.list > 0 and #hub.list < #all, #hub.list)
end
-- Niveau du chasseur
local ts = ns.PetBeast(268231)
UNITS.player.level = 56; check("niveau : trop haute", ns.PetReady(ts)[1]:find("57", 1, true) ~= nil, ns.PetReady(ts)[1])
UNITS.player.level = 57; check("niveau : au juste, prévenu", ns.PetReady(ts)[1]:find("58", 1, true) ~= nil)
UNITS.player.level = 58; check("niveau : bonne", ns.PetReady(ts)[1] == nil or not ns.PetReady(ts)[1]:find("iveau", 1, true), ns.PetReady(ts)[1])
UNITS.player.level = 25
-- Bêtes à faire venir : données et fiche
local badCall
for id, c in pairs(ns.PET_CALLS) do
  if not ns.PetBeast(id) or #c == 0 then badCall = id end
  for _, t in ipairs(c) do
    if not t[1]:find("|", 1, true) or not t[6]:find("|", 1, true) then badCall = id .. " texte" end
    if t[5] and type(t[5]) ~= "number" then badCall = id .. " objet" end
    if t[2] and not (t[3] > 0 and t[3] < 100 and t[4] > 0 and t[4] < 100) then badCall = id .. " lieu" end
  end
end
check("à faire venir : données cohérentes", badCall == nil, badCall)
local bag = {}
C_Item.GetItemCount = function(i) return bag[i] or 0 end
S.kind = "call"; S.pick = 268231; ns:ShowHub("pets")
local function sheetText() local o = {} for _, l in ipairs(ns._PetSheet.lines) do if l:IsShown() then o[#o + 1] = (l.name:GetText() or "") .. "=" .. (l.right:GetText() or "") end end return table.concat(o, " / ") end
check("Ta'shkal : les étapes", sheetText():find("1. Ramasse la figurine=47, 75", 1, true) and sheetText():find("lanterne", 1, true), sheetText())
bag[276909] = 1; ns:ShowHub("pets")
check("figurine dans le sac : la lanterne ensuite", sheetText():find("dans ton sac", 1, true) and ns._PetNextStep(ts) == 2, sheetText())
bag[276909] = nil
check("quête Horde : prévenu dans l'autre camp", (function() PLAYER.faction = "Alliance"; local t = table.concat(ns.PetReady(ns.PetBeast(10882)), " "); PLAYER.faction = "Horde"; return t:find("Horde", 1, true) end)())
S.kind = "can"; ns:ShowHub("pets")
check("filtre : que des bêtes de ton niveau", #hub.list > 50 and find(function(d) return d.beast.lo > 25 end) == nil)
S.view = "guide"; ns:ShowHub("pets")
check("guide : conseils, bêtes à faire venir, recherchées", find(function(d) return d.key == "guide:level" end) and find(function(d) return d.beast and d.beast.id == 268231 end) and find(function(d) return d.beast and d.beast.id == 5828 end), #hub.list)
find(function(d) return d.key == "guide:call" end).onClick()
check("guide : un clic montre les bêtes à faire venir", S.view == "beast" and S.kind == "call")
S.kind = "hot"; ns:ShowHub("pets")
for _, id in ipairs({ 2850, 5828, 259388 }) do check("recherchées : " .. ns.PetBeast(id).en, find(function(d) return d.beast.id == id end) ~= nil) end
print("recherchées", #hub.list)
S.kind = "all"; S.sort = "speed"; ns:ShowHub("pets")
check("tri par vitesse : la plus rapide en tête", hub.list[1].beast.speed <= hub.list[2].beast.speed and hub.list[1].beast.speed <= 1.2, hub.list[1].beast.speed)
S.sort = "level"; S.kind = "fav"; ns:ShowHub("pets")
check("aucune bête suivie : les plus recherchées, prêtes à suivre", hub.list[1].header == "Les plus recherchées" and hub.list[2].beast and sheet:IsShown())
S.kind = "all"

-- Pour toi
S.view = "zone"; ns:ShowHub("pets")
local goals = ns.PetGoals()
local wrong
for _, g in ipairs(goals) do
  if not g.later and (g.b.lo > 25 or g.a.r[g.rank][1] > 25) then wrong = g.a[1] end
  local ok = false; for _, t in ipairs(g.b.teach) do if t.key == g.a[1] and t.rank == g.rank then ok = true end end
  if not ok then wrong = g.a[1] .. " pas enseignée" end
end
check("pour toi : une bête par technique, à ton niveau", #goals > 10 and not wrong, wrong or #goals)
check("pour toi : rangé par zone", hub.list[1] and hub.list[1].header ~= nil)

-- Apparences
S.view = "look"; ns:ShowHub("pets")
local n = 0; for _, d in ipairs(hub.list) do if d.beast then n = n + 1 end end
check("apparences : une carte chacune", n > 140 and n < 260, n)
find(function(d) return d.beast end).onClick()
check("apparence : les bêtes qui la portent", sheet.lines[1]:IsShown())

-- Plan de dressage
S.view = "plan"; ns:ShowHub("pets")
local function drop() for _ = 1, 12 do local d = find(function(x) return x.key == "plan:Bite" end); if d.right:find("^rang") then d.onRightClick() end end end
check("points : niveau × (loyauté - 1)", ns._PetPlanSum.total == 125, ns._PetPlanSum.total)
local bite = find(function(d) return d.key == "plan:Bite" end)
check("plan montré tout de suite, pas encore le tien", bite.right:find("^rang") and ns._PetPlanSum.spent > 0 and not ns._PetPlanSum.own, bite.right)
local s0 = ns._PetPlanSum.spent
drop()
check("clic droit : Morsure retirée, le plan devient le tien", ns._PetPlanSum.spent < s0 and ns._PetPlanSum.own and not find(function(d) return d.key == "plan:Bite" end).right:find("^rang"), ns._PetPlanSum.spent)
find(function(d) return d.key == "plan:Bite" end).onClick()
check("un clic : rang 1", find(function(d) return d.key == "plan:Bite" end).right:find("^rang 1") ~= nil)
hub.toolButtons[4]._scripts.OnClick(hub.toolButtons[4])
check("retour au plan conseillé", ns._PetPlanSum.spent == s0 and not ns._PetPlanSum.own)
UNITS.pet = { family = "Félin", name = "Griffe", level = 20 }
ns:ShowHub("pets")
check("ton familier : ses vrais points", ns._PetPlanSum.total == 80, ns._PetPlanSum.total)
do -- (son livre, donné par le jeu : ce qu'il a déjà n'est plus à faire)
  local was = ns.PetBook; ns.PetBook = function() return setmetatable({}, { __index = function() return 99 end }) end
  ns:ShowHub("pets")
  check("familier complet : plus rien à faire", #ns._PetPlanSum.steps == 0, #ns._PetPlanSum.steps)
  ns.PetBook = function() return {} end; ns:ShowHub("pets")
  check("familier neuf : chaque rang à enseigner ou à apprendre", #ns._PetPlanSum.steps > 0, #ns._PetPlanSum.steps)
  ns.PetBook = was
end
S.view = "beast"; S.pick = 5828; ns:ShowHub("pets")
check("familier avec toi : à laisser à l'écurie d'abord", sheet.note:GetText():find("Griffe", 1, true), sheet.note:GetText())
UNITS.pet = nil

-- Traque : rien tant que rien n'est suivi
check("rien de suivi : l'addon n'écoute pas", ns._PetTrackOn() == false and #ns._PetDots() == 0)
UNITS.target = { guid = "Creature-0-4440-1-30-5828-0000123456", name = "Humar" }
FireEvent("PLAYER_TARGET_CHANGED")
check("rien de suivi : rien de noté", ns.PetSeen(5828) == nil)
sheet.fav._scripts.OnClick(sheet.fav)
check("suivre : écoute et point sur la carte", ns._PetTrackOn() and #ns._PetDots() >= 1, #ns._PetDots())
do -- (28/12/2026 : son image dans le point, comme les rares)
  local d = ns._PetDots()[1]
  check("… avec l'image de la bête dans un anneau", d.kind == "icon" and d.ring._shown and d.icon._shown and not d.core._shown, tostring(d.kind))
end
FireEvent("PLAYER_TARGET_CHANGED")
local s = ns.PetSeen(5828)
check("vue : heure et lieu", s and s.t == NOW and s.map == 1413 and s.x == 62 and not s.dead, s and s.x)
local card = ns._PetTeachCard()
check("alerte : Humar est près de toi, sans bouton « Ignorer »", card and card:IsShown() and card.title:GetText():find("Humar", 1, true) and not card.ignore:IsShown(), card and card.title:GetText())
check("dernière position : un point de plus", #ns._PetDots() == 2, #ns._PetDots())
NOW = NOW + 600; FireEvent("UNIT_DIED", "Creature-0-4440-1-30-5828-0000123456")
s = ns.PetSeen(5828)
local b = ns.PetBeast(5828)
check("morte : heure notée", s.dead == NOW)
check("retour : une fourchette", ns.PetReturnText(b, s):find("entre", 1, true), ns.PetReturnText(b, s))
NOW = NOW + 9 * 3600
check("retour : possible maintenant", ns.PetReturnText(b, s):find("possible maintenant", 1, true), ns.PetReturnText(b, s))
NOW = NOW + 9 * 3600
check("retour : devrait être revenue", ns.PetReturnText(b, s) == "elle devrait être revenue")
UNITS.target.tamed = true; FireEvent("PLAYER_TARGET_CHANGED")
check("apprivoisée par un joueur : pas notée vivante", ns.PetSeen(5828).dead ~= nil)
UNITS.target.tamed = nil; FireEvent("PLAYER_TARGET_CHANGED")
check("revue vivante : plus de mort", ns.PetSeen(5828).dead == nil and ns.PetReturnText(b, ns.PetSeen(5828)) == nil)
-- Layers : chacun sa bête et son délai
FireEvent("UNIT_DIED", "Creature-0-4440-1-30-5828-0000123456")
check("layer : morte sur le tien", ns.PetLayerText(b, ns.PetSeen(5828)) == "morte sur ton layer" and ns.PetReturnText(b, ns.PetSeen(5828)) ~= nil, ns.PetLayerText(b, ns.PetSeen(5828)))
UNITS.nameplate1 = { guid = "Creature-0-4440-1-31-3000-0000123456", name = "Autre" }; FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
check("autre layer : elle peut y être, pas de délai à attendre", ns.PetLayerText(b, ns.PetSeen(5828)) == "autre layer : elle peut y être" and ns.PetReturnText(b, ns.PetSeen(5828)) == nil, ns.PetLayerText(b, ns.PetSeen(5828)))
card:Hide(); UNITS.target.guid = "Creature-0-4440-1-31-5828-0000123499"; FireEvent("PLAYER_TARGET_CHANGED")
check("vue sur l'autre layer : alerte à nouveau", card:IsShown() and ns.PetLayerText(b, ns.PetSeen(5828)) == "vue vivante sur ton layer")
FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1"); UNITS.nameplate1.guid = "Creature-0-4440-1-30-3000-0000123456"; FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate1")
check("retour au premier layer : son délai est gardé", ns.PetReturnText(b, ns.PetSeen(5828)) ~= nil)
check("délai en clair", ns.PetRespawnText(b) == "8 h à 12 h", ns.PetRespawnText(b))
UNITS.target = { guid = "Creature-0-4440-1-30-2931-0000123456", name = "Zaricotl" }; FireEvent("PLAYER_TARGET_CHANGED")
check("rare pas suivie, traque coupée : rien", ns.PetSeen(2931) == nil)
ns:SetConfort("petTrack", true); FireEvent("PLAYER_TARGET_CHANGED")
check("traque allumée : toutes les rares notées", ns.PetSeen(2931) ~= nil)
ns:SetConfort("petTrack", false)
local before = #ns._PetDots()
ns:SetConfort("petDots", true)
check("toutes les rares sur la carte", #ns._PetDots() > before, #ns._PetDots())
ns:SetConfort("petDots", false); ns.PetFollow(5828, false)
check("plus rien de suivi : plus d'écoute ni de point", not ns._PetTrackOn() and #ns._PetDots() == 0)

-- Fiche au survol
local tip = { lines = {} }
function tip:AddLine(t) self.lines[#self.lines + 1] = t end
function tip:AddDoubleLine(l, r) self.lines[#self.lines + 1] = l .. "|" .. r end
ns._PetBeastTip(tip, { guid = "Creature-0-4440-1-30-118-0000123456" })
check("survol : coupé au départ", #tip.lines == 0)
ns:SetConfort("petTip", true)
ns._PetBeastTip(tip, { guid = "Creature-0-4440-1-30-118-0000123456" })
check("survol : vitesse et rang enseigné", #tip.lines == 2 and tip.lines[1]:find("1,5", 1, true) and tip.lines[2]:find("mieux : rang", 1, true), table.concat(tip.lines, " / "))
-- Près de moi, dans une ville sans bête : les plus proches, de la plus près à la plus loin (24/12/2026 : page vide)
do
  CreateVector2D = function(x, y) return { x = x, y = y, GetXY = function(v) return v.x, v.y end } end
  C_Map.GetWorldPosFromMapPos = function(map, v) return 1, CreateVector2D(v.x * 1000 + (map % 50) * 400, v.y * 1000) end
  C_Map.GetBestMapForUnit = function() return 99999 end
  C_Map.GetPlayerMapPosition = function() return CreateVector2D(0.5, 0.5) end
  hub.query = ""; ns._PetsView.view = "fam"; ns:ShowHub("pets"); RunTimers(); nav("pets:beast"); about("Près de moi"); RunTimers()
  local n, sorted, last, lvl = 0, true, -1, UnitLevel("player")
  local okLevel = true
  for _, d in ipairs(hub.list) do
    if d.beast then
      n = n + 1
      local num = d.line:match("^([%d,%.]+) km") and tonumber((d.line:match("^([%d,%.]+) km"):gsub(",", "."))) * 1000 or tonumber(d.line:match("^(%d+) m"))
      if not num or num < last then sorted = false end
      last = num or last
      if d.beast.lo > lvl then okLevel = false end
    end
  end
  check("ville sans bête : les plus proches à la place d'une page vide", hub.list[1] and hub.list[1].header == "Les plus proches d'ici" and n > 0 and n <= 12, n)
  check("… de la plus près à la plus loin, à ta portée", sorted and okLevel)
  check("… et le sous-titre le dit", tostring(hub.pageSub._text):find("les plus proches", 1, true) ~= nil, hub.pageSub._text)
  hub.query = "zzzz"; ns:ShowHub("pets"); RunTimers()
  check("une recherche sans résultat reste vide", #hub.list == 0, #hub.list)
  hub.query = ""
end
if fails > 0 then error(fails .. " échec(s)") end
