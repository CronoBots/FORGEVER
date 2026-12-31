-- Menu de la fenêtre (21/12/2026, « j'aime bcp ce style de menu [...] c'est plus intuitif », choix « Onglets + pages à gauche ») :
-- un onglet en haut par grand sujet, ses pages à gauche, plus aucun onglet dans les pages.
dofile("tools/test/wowmock.lua")
MockFrame.SetWidth = function(self, w) rawset(self, "_w", w) end
MockFrame.SetPoint = function(self, ...) rawset(self, "_lastPoint", { ... }) end
PLAYER = { class = "HUNTER", level = 60, faction = "Horde", name = "Drakotan" }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local fails = 0
local function check(label, ok, info)
  print((ok and "OK     " or "ÉCHEC  ") .. label .. (info ~= nil and (" · " .. tostring(info)) or "")); if not ok then fails = fails + 1 end
end
local function clean(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

ns:SetConfort("achievements", true) -- (coupés au départ : la page n'est là qu'une fois allumés)
ns:ShowHub("home")
local hub = WFOHubFrame
local function lit()
  local t = {}
  for k, b in pairs(hub.navButtons) do if b.bar:IsShown() then t[#t + 1] = k end end
  table.sort(t)
  return table.concat(t, " ")
end
-- La liste de gauche, « | » entre deux groupes ; les onglets du haut ; l'onglet allumé
local function row()
  local t = {}
  -- (« #Titre » : un petit titre de groupe, « | » : un trait)
  for _, o in ipairs(hub.topNav.row) do t[#t + 1] = o.b and clean(o.b.label._text) or o.title and ("#" .. o.title) or "|" end
  return table.concat(t, " ")
end
local function tabs() local t = {}; for _, b in ipairs(hub.tabRow) do t[#t + 1] = b.subject[2] end return table.concat(t, " ") end
local function onTab() local t = {}; for _, b in ipairs(hub.tabRow) do if b.active then t[#t + 1] = b.subject[1] end end return table.concat(t, " ") end
local function tab(k) local b = hub.tabButtons[k]; b._scripts.OnClick(b, "LeftButton"); RunTimers() end
local function shownNav() local n = 0; for _, b in pairs(hub.navButtons) do if b:IsShown() then n = n + 1 end end return n end

-- 1) Neuf onglets (Familiers : chasseur), et les pages de chacun
-- (31/12/2026 : dans l'ordre où on joue — toi, ton équipement, où aller le chercher, comment le payer, le monde, la guilde)
local TABS = "Accueil Personnage Équipement Familiers Donjons JcJ Métiers HV Monde Guilde"
check("dix onglets en haut", tabs() == TABS, tabs())
local PAGES = {
  { "home", "Drakotan | Améliorations Talents Sacs et banque Réputations Hauts faits", { "home" } }, -- (d'autres pages à voir : HX.homeLines)
  -- (30/12/2026 : ce que le personnage accumule est chez lui — harmonisations, livres, montures, caisses, réaux ; l'HV a son onglet)
  -- (31/12/2026 : des petits titres de groupe dans Personnage et Guilde ; Monde reçoit les monstres à marquer et « Où trouver »)
  { "char", "#Ta classe Talents Sorts à apprendre Quêtes de classe #Progression Réputations Harmonisations Hauts faits Héritage #Collections Montures et mascottes Livres Caisses Réaux de Terremine #Sacs et personnages Sacs et banque Mes persos",
    { "talents", "trainer", "cquests", "reps", "attune", "achievements", "heritage", "collection", "books", "crates", "reals", "bags", "chars" } },
  { "gear", "Équipement Améliorations Liste de souhaits | Mes enchantements Ensembles De raid De donjon JcJ Fabriqués Du monde | Tous les objets Transmo", { "gear", "upgrades", "wish", "enchants", "sets", "lookup", "transmog" } },
  { "pets", "Vue d'ensemble Rangs à apprendre Meilleures bêtes Belles apparences Près de moi | Bêtes rares Bêtes suivies Toutes les bêtes Familles Techniques et rangs | Bien apprivoiser Plan de dressage Maîtres des familiers", { "pets" } },
  { "dungeons", "Donjons et raids Raids de la semaine | Vitesse des donjons", { "instances", "saves", "g:speed" } },
  { "pvp", "Mon JcJ Champs de bataille Mes parties | Récompenses À réunir Armures Armes et boucliers Sceaux Autres objets | Classement JcJ", { "pvp", "pvpshop", "g:pvp" } },
  { "crafts", "Vue d'ensemble | Cuisine Secourisme Pêche | Alchimie Forge Enchantement Ingénierie Travail du cuir Couture Minage Herboristerie Dépeçage | À apprendre Monter son métier | Liste de courses Coûts et bénéfices", -- (30/12/2026 : chaque métier en ligne principale ; 31/12/2026 : un trait entre les groupes, les métiers secondaires ensemble)
    { "craftsum", "learn", "plan", "shop", "cost" } },
  { "auction", "Hôtel des ventes", { "ah" } },
  { "world", "Rares et coffres Monstres à marquer Où trouver", { "rares", "skull", "find" } },
  { "guild", "Vue d'ensemble #Membres Membres Carte Ma fiche #Raids Prochains raids Accès aux raids Équipement #Métiers et banque Banque Artisans #Classements Hauts faits",
    { "g:overview", "g:members", "g:map", "g:me", "g:events", "g:att", "g:gear", "g:bank", "g:artisans", "g:ach" } } }
local TITLES = { gear = "Équipement", transmog = "Transmogrification", talents = "Talents", trainer = "Sorts à apprendre",
  upgrades = "Améliorations", wish = "Liste de souhaits", upcoming = "Objets à venir", lookup = "Tous les objets", bags = "Sacs et banque",
  ah = "Hôtel des ventes", instances = "Donjons et raids", saves = "Raids de la semaine", reals = "Réaux de Terremine", attune = "Harmonisations", books = "Livres de bibliothèque", pvp = "JcJ", pvpshop = "Récompenses JcJ", learn = "Recettes à apprendre", plan = "Monter son métier",
  cost = "Coûts et bénéfices", shop = "Liste de courses", chars = "Mes personnages" }
local all = 0
for _, s in ipairs(PAGES) do
  local key, list, pages = s[1], s[2], s[3]
  tab(key)
  check("onglet " .. key .. " : ses pages à gauche, la première ouverte", row():gsub(" Guide d'évolution", "") == list and onTab() == key and lit() == pages[1], row() .. " · " .. lit())
  for _, k in ipairs(pages) do
    all = all + 1
    hub.navButtons[k]._scripts.OnClick(hub.navButtons[k], "LeftButton"); RunTimers()
    local title = clean(hub.pageTitle._text)
    check(k .. " : sa page, sa ligne et son onglet allumés", lit() == k and onTab() == key and (not TITLES[k] or title:find(TITLES[k], 1, true) == 1)
      and not clean(hub.free._text):find("pas pu s'afficher", 1, true), lit() .. " · " .. title)
    -- Quatre boutons au plus, sur la ligne du titre (les choix sont dans des listes)
    local n = 0
    for _, b in pairs(hub.toolButtons) do if b:IsShown() then n = n + 1 end end -- (« Voir » compris)
    check(k .. " : 4 boutons au plus", n <= 4, n)
  end
end
check("toutes les pages ont une ligne", all >= 38 and not rawget(hub, "viewButtons") and not rawget(hub, "titleViews"), all)

-- 2) Places : une ligne sous l'autre, la page garde sa largeur, la fenêtre s'élargit de la liste ; repliée, des icônes
ns:ShowHub("g:overview")
local ys, down = {}, true
for _, o in ipairs(hub.topNav.row) do if o.b then local pt = rawget(o.b, "_lastPoint"); ys[#ys + 1] = pt and pt[3] or 0 end end
for i = 2, #ys do if not (ys[i] < ys[i - 1]) then down = false end end
check("la plus longue liste : une ligne sous l'autre, dans la fenêtre", down and #ys == 10 and ys[#ys] > -(760 - 82 - 40 - 34), table.concat(ys, ","))
check("page : même largeur ; fenêtre élargie de la liste", ns.HubEnv.BODY_W == 1160 and rawget(hub, "_w") == 1200 + 216, rawget(hub, "_w"))
ns:ShowHub("gear")
check("seules les pages du sujet ouvert sont à gauche", shownNav() == 12, shownNav())
ns.db.navCollapsed = true; ns._PlaceNav(); ns._FitTopNav(hub.topNav)
check("repliée : des icônes, sans nom ; fenêtre plus étroite ; onglets inchangés", clean(hub.navButtons.gear.label._text) == "" and rawget(hub, "_w") == 1200 + 52 and tabs() == TABS)
ns.db.navCollapsed = nil; ns._PlaceNav(); ns._FitTopNav(hub.topNav)
check("dépliée de nouveau", clean(hub.navButtons.gear.label._text) == "Équipement" and rawget(hub, "_w") == 1200 + 216)

-- 3) Un onglet rouvre la dernière page qu'on y a vue ; cliqué une deuxième fois, sa première page
ns:ShowHub("wish"); tab("dungeons"); tab("gear")
check("retour sur l'onglet : la page d'avant", hub.page == "wish" and lit() == "wish", hub.page)
tab("gear"); check("deuxième clic : la première page", hub.page == "gear", hub.page)
-- Réglages : aucun onglet allumé, leurs parties à gauche, la roue allumée
ns:ShowHub("settings")
check("Réglages : leurs cinq parties à gauche", row() == "Général Combat Objets Monde Social" and onTab() == "" and hub.gearButton.active and shownNav() == 0, row())
ns:ShowHub("gear"); check("et les pages reviennent", shownNav() == 12 and not hub.gearButton.active)
ns:ShowHub("instances"); hub.instSel = 1584; ns:ShowHub("instances")
check("fiche d'un donjon : « ← Retour », sa ligne allumée", hub.toolFirst and lit() == "instances")
hub.instSel = false

-- 4) Anciennes adresses (commandes, liens) : toujours bonnes
ns:ShowHub("progress"); check("« Progression » : l'accueil, avec l'évolution", hub.page == "home" and lit() == "home")
ns:ShowHub("recipes"); check("« recettes » : toutes les recettes, sans ligne à elles à gauche", hub.page == "profs" and (hub.profTab or "book") == "book" and not hub.navButtons.recipes._shown)
ns:ShowHub("shop"); check("« Liste de courses »", hub.page == "profs" and hub.profTab == "list" and lit() == "shop")
hub.profTab = "unknown"; ns:ShowHub("profs")
check("ancienne vue des métiers inconnue : les recettes", lit() == "recipes" and hub.craftView.mid:IsShown())
ns:ShowHub("confort"); check("« Confort » : dans les réglages", hub.page == "settings")
ns:ShowHub("g:crafts"); check("« Recettes » de la guilde : dans Métiers", lit() == "recipes" and onTab() == "crafts", lit())

-- 5) Compteurs : sur la page, et leur somme sur son onglet
ns:ToggleWish(19019); ns:ShowHub("trainer")
local c = hub.pageCounts
local n = c and c.trainer
check("pastille sur « Sorts à apprendre »", type(n) == "number" and n > 0 and hub.navButtons.trainer.badge:IsShown() and clean(hub.navButtons.trainer.badge.text._text) == (n > 99 and "99+" or tostring(n)), n)
check("et sur l'onglet Personnage", hub.tabButtons.char.badge:IsShown() and not hub.tabButtons.dungeons.badge:IsShown())
check("la liste de souhaits compte sur sa ligne, pas sur Améliorations", c.wish == 1 and clean(hub.navButtons.wish.badge.text._text) == "1" and hub.navButtons.upgrades.badge:IsShown() == (c.upgrades ~= nil))

-- 6) Réglages › Ce que tu utilises : un interrupteur par petit sujet, celui de son module s'il en a un
local SWITCH = { ah = "addon:FORGEVER_HV", pvp = "addon:FORGEVER_JcJ", achievements = "addon:FORGEVER_HautsFaits", heritage = "addon:FORGEVER_Heritage", cquests = "addon:FORGEVER_Quetes", pets = "addon:FORGEVER_Familiers", bis = "addon:FORGEVER_Bis", rares = "addon:FORGEVER_Rares" }
local miss = {}
for _, k in ipairs({ "gear", "transmog", "talents", "upgrades", "bags", "instances", "profs", "chars", "ah", "pvp", "cquests", "bis", "rares", "achievements", "heritage", "pets", "g:overview", "g:events", "g:bank", "g:artisans", "g:speed" }) do
  local r = ns.ConfortRow(SWITCH[k] or "page:" .. k)
  if not (r and r.get() == true and r.parent == (k:find("^g:") and "module:guild" or "module:perso")) then miss[#miss + 1] = k end
end
check("un interrupteur par sujet, sauf l'accueil", #miss == 0 and not ns.ConfortRow("page:home") and not ns.ConfortRow("page:settings"), table.concat(miss, " "))
ns:ShowHub("gear")
ns:SetConfort("page:upgrades", false)
check("sujet éteint : ses pages partent, pas deux traits de suite", row() == "Équipement | Mes enchantements Ensembles De raid De donjon JcJ Fabriqués Du monde | Transmo" and not ns.PageOn("wish") and not ns.PageOn("lookup") and tabs() == TABS, row())
ns:ShowHub("upcoming")
check("ouverte quand même par commande, dans son onglet", hub.page == "upcoming" and clean(hub.pageTitle._text) == "Objets à venir" and lit() == "" and onTab() == "gear")
ns:ShowHub("home")
local function upTile() for _, d in ipairs(ns._HomeStats()) do if d.key == "stat:upgrades" then return true end end return false end
check("accueil sans la case « Améliorations »", not upTile())
ns:SetConfort("page:upgrades", true); ns:ShowHub("home")
check("de retour sur l'accueil", upTile() and hub.navButtons.upgrades ~= nil)
ns:SetConfort("page:wish", false); ns:ShowHub("gear")
check("une seule page éteinte : les autres restent", hub.navButtons.wish == nil and hub.navButtons.lookup ~= nil, row())
ns:SetConfort("page:wish", true)
-- Métiers (31/12/2026, « avoir des séparations là où c'est nécessaire et inclure les métiers secondaires ») : tes
-- métiers principaux d'abord, puis les trois secondaires (appris ou non), puis les autres ; un trait avant chaque groupe
do
  local keep = ns.MyProfessions
  ns.MyProfessions = function() return { { skillLine = 165 }, { skillLine = 393 }, { skillLine = 185 } } end
  tab("crafts")
  check("métiers : les tiens, les secondaires, les autres, puis les outils, chacun après un trait",
    row() == "Vue d'ensemble | Travail du cuir Dépeçage | Cuisine Secourisme Pêche | Alchimie Forge Enchantement Ingénierie Couture Minage Herboristerie | À apprendre Monter son métier | Liste de courses Coûts et bénéfices", row())
  local g = {}
  for _, l in ipairs(ns._CraftLines()) do g[l.key] = l.group end
  check("un métier secondaire appris reste avec les secondaires", g["185"] == 2 and g["129"] == 2 and g["356"] == 2 and g["165"] == 1 and g["171"] == 3)
  ns.MyProfessions = keep
  tab("crafts")
  check("aucun métier principal : pas de trait en double", not row():find("| |", 1, true), row())
  tab("gear")
end
-- Pages réunies (22/12/2026) : une ligne, un choix « Voir » en tête, chaque adresse d'avant ouvre toujours sa page
do
  local function views() local b, t = hub.toolButtons[0], {}; if not (b and b:IsShown()) then return "" end
    for _, x in ipairs(b.segs) do if x._shown then t[#t + 1] = (x.active and "*" or "") .. clean(x.text._text) end end return table.concat(t, " ") end
  for _, v in ipairs({ { "upgrades", "upgrades", "*Mes 3 meilleures Ensemble complet À venir" }, { "best3", "upgrades", "*Mes 3 meilleures Ensemble complet À venir" }, { "upcoming", "upgrades", "Mes 3 meilleures Ensemble complet *À venir" },
    { "learn", "learn", "*Recettes Maîtres Faveur des marchands Campement" }, { "masters", "learn", "Recettes *Maîtres Faveur des marchands Campement" }, { "favor", "learn", "Recettes Maîtres *Faveur des marchands Campement" },
    { "camp", "learn", "Recettes Maîtres Faveur des marchands *Campement" }, { "g:members", "g:members", "*Portraits Liste Aperçu 3D Gestion" }, { "g:showcase", "g:members", "Portraits Liste *Aperçu 3D Gestion" },
    { "g:events", "g:events", "*Sorties Disponibilités Comptes rendus" }, { "g:avail", "g:events", "Sorties *Disponibilités Comptes rendus" },
    { "g:report", "g:events", "Sorties Disponibilités *Comptes rendus" },
    { "g:journal", "g:overview", "Tableau de bord *Journal Records pour rire" }, { "g:fun", "g:overview", "Tableau de bord Journal *Records pour rire" } }) do
    ns:ShowHub(v[1]); check(v[1] .. " : la ligne " .. v[2] .. " allumée, son choix aussi", lit() == v[2] and views() == v[3], lit() .. " · " .. views())
  end
  ns:ShowHub("gear"); check("page seule : pas de « Voir »", views() == "")
  ns:ShowHub("upgrades"); PickChoice(hub.toolButtons[0], "Ensemble complet"); check("un clic : la page", hub.page == "fullset")
  tab("dungeons"); tab("gear"); check("retour sur l'onglet : la même vue", hub.page == "fullset", hub.page)
  ns:ShowHub("g:members"); PickChoice(hub.toolButtons[0], "Liste"); check("membres en liste", ns.db.gMembersList == true and views() == "Portraits *Liste Aperçu 3D Gestion", views())
  PickChoice(hub.toolButtons[0], "Portraits"); check("et en portraits", not ns.db.gMembersList)
  ns:SetConfort("page:fullset", false); ns:ShowHub("upgrades"); check("vue éteinte dans les réglages : plus de choix", views() == "*Mes 3 meilleures À venir", views())
  ns:SetConfort("page:fullset", true)
  check("plus d'interrupteur pour l'ancienne vue « Mes 3 meilleures » : c'est la page Améliorations", ns.ConfortRow("page:best3") == nil)
  -- « Réinitialiser » : seulement si un filtre cache des lignes
  local function reset() for _, b in ipairs(hub.toolButtons) do if b:IsShown() and clean(b.text._text):find("Réinitialiser", 1, true) then return b end end end
  for _, k in ipairs({ "upgrades", "lookup", "sets", "transmog", "learn", "favor" }) do ns:ShowHub(k); check(k .. " : rien à réinitialiser au départ", not reset()) end
  -- (31/12/2026 : les icônes de classes et de spés sont celles de l'onglet « Liste BiS » de la page Équipement)
  ns:ShowHub("bislist")
  local WHO = ns._PlanFrame.who
  local function pick(list, name) for _, b in ipairs(WHO[list]) do if b:IsShown() and (b.name:find(name, 1, true) or b.pick:find("^" .. name:upper() .. ":")) then b._scripts.OnClick(b) return b end end end
  local seen, dup = {}, nil
  for _, c in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
    seen = {}; for _, k in ipairs(ns._ClassBisKeys(c)) do local i = ns._KeyIcon(k); if seen[i] or i:find("ClassIcon", 1, true) then dup = k end; seen[i] = true end
  end
  check("chaque spé a son icône à elle", not dup, dup)
  check("icônes : ta classe en premier, allumée, avec les neuf", #WHO.classes == 9 and WHO.classes[1].on and WHO.classes[1].own ~= nil)
  pick("classes", "Mage"); check("clic sur une classe : sa première spé", hub.topClass == "MAGE" and WHO:IsShown() and WHO.specs[1].on, hub.topClass)
  pick("specs", "Givre"); check("puis une de ses spés d'un clic", hub.topClass == "MAGE" and tostring(hub.topSpec):find("FROST") and (function() for _, b in ipairs(WHO.specs) do if b.on and b:IsShown() then return b.label:IsShown() and b.label:GetText():find("Givre", 1, true) ~= nil end end end)() and reset() ~= nil, hub.topSpec)
  do -- Chaque spé porte son nom ; fenêtre trop étroite : seule la choisie le garde, et rien ne dépasse
    local F = WHO
    local function named() local n, all = 0, 0; for _, b in ipairs(F.specs) do if b:IsShown() then all = all + 1; if b.label:IsShown() then n = n + 1 end end end return n, all end
    local keep = F.right
    F.right = { GetWidth = function() return 5000 end }; F.Fill("MAGE", hub.topSpec); local n, all = named()
    check("spés : toutes nommées quand il y a la place", all > 1 and n == all, n .. "/" .. all)
    F.right = { GetWidth = function() return 120 end }; F.Fill("MAGE", hub.topSpec); n, all = named()
    check("spés : la choisie seule nommée quand c'est étroit", all > 1 and n == 1, n .. "/" .. all)
    F.right = keep; F.Fill("MAGE", hub.topSpec)
  end
  ns:ShowHub("upgrades"); check("autre page : les icônes partent", not ns._PlanFrame:IsShown()); ns:ShowHub("bislist"); pick("classes", "Mage")
  reset()._scripts.OnClick(reset()); check("« Réinitialiser » : ta spé, et le bouton part", not hub.topClass and not hub.topSpec and not reset())
  ns:ShowHub("lookup"); ns._LookFilters.slot = "head"; ns:ShowHub("lookup"); check("un emplacement choisi : le bouton est là", reset() ~= nil)
  reset()._scripts.OnClick(reset()); check("remis à zéro", ns._LookFilters.slot == false and not reset())
  -- Choix d'affichage gardés pour le personnage
  ns:ShowHub("upcoming"); hub.upMine = false; ns:ShowHub("upcoming"); hub.instFilter = "all"; ns:ShowHub("instances")
  local kept = ns.db.hubKeep[ns.charKey]
  check("choix d'affichage gardés, eux seuls", kept.upMine == false and kept.instFilter == "all" and kept.topSpec == nil)
  hub.upMine, hub.instFilter = true, "level"; ns:ShowHub("instances"); check("retour au départ : plus rien de gardé", ns.db.hubKeep[ns.charKey] == nil)
end
ns:SetConfort("addon:FORGEVER_JcJ", false)
check("module JcJ coupé : l'onglet part tout de suite", not tabs():find("JcJ", 1, true) and hub.navButtons.pvp == nil and not ns.PageOn("g:pvp"), tabs())
ns:SetConfort("addon:FORGEVER_JcJ", true)
check("rallumé : il revient à sa place", tabs() == TABS and ns.PageOn("g:pvp"))
ns:SetConfort("achievements", false); ns:ShowHub("cquests")
check("hauts faits coupés dans leurs réglages : pas de ligne, interrupteur éteint", hub.navButtons.achievements == nil and ns.ConfortRow("addon:FORGEVER_HautsFaits").get() == false)
ns:SetConfort("addon:FORGEVER_HautsFaits", true)
check("leur interrupteur les rallume", hub.navButtons.achievements ~= nil and ns:Confort("achievements") == true)
ns:SetConfort("page:g:bank", false); check("page de la guilde éteinte : elle part", hub.navButtons["g:bank"] == nil and not ns.PageOn("g:bank"))
ns:SetConfort("page:g:bank", true); check("rallumée", hub.navButtons["g:bank"] ~= nil)
ns:ShowHub("ach:summary"); check("hauts faits : le classement est chez la guilde", not ns.PageOn("ach:rank") and ns.PageOn("g:ach"))
local G = GetGuildInfo
GetGuildInfo = function() return nil end
ns:ShowHub("pvp")
check("sans guilde : pas d'onglet Guilde, mais les classements de tous les joueurs", tabs() == "Accueil Personnage Équipement Familiers Donjons JcJ Métiers HV Monde" and row() == "Mon JcJ Champs de bataille Mes parties | Récompenses À réunir Armures Armes et boucliers Sceaux Autres objets | Classement JcJ" and not ns.PageOn("g:gear") and ns.PageOn("g:speed"), tabs() .. " · " .. row())
GetGuildInfo = G; ns:ShowHub("home"); check("avec une guilde : le revoilà", tabs() == TABS)
do -- familiers : chasseurs seulement
  local U = UnitClass
  UnitClass = function() return "Mage", "MAGE", 8 end; ns._BuildNav(hub)
  check("mage : pas de « Familiers »", hub.navButtons.pets == nil and hub.navButtons.cquests ~= nil)
  UnitClass = U; ns._BuildNav(hub)
  check("chasseur : le revoilà", hub.navButtons.pets ~= nil)
  -- Raids de la semaine : à partir du niveau 60, le tien ou celui d'un autre de tes personnages
  local L, C = UnitLevel, ns.db.chars
  UnitLevel = function() return 32 end; ns.db.chars = { a = { level = 41 } }; ns._BuildNav(hub)
  check("aucun niveau 60 : pas de « Raids de la semaine »", hub.navButtons.saves == nil and hub.navButtons.instances ~= nil)
  ns.db.chars = { a = { level = 60 } }; ns._BuildNav(hub); check("un autre personnage au 60 : la page est là", hub.navButtons.saves ~= nil)
  UnitLevel, ns.db.chars = L, C; ns._BuildNav(hub)
end

-- 7) Ordre des onglets choisi par le joueur (Réglages › Menu)
do
  local menu
  local oldMenu = ns._OpenChoiceMenu
  ns._OpenChoiceMenu = function(_, e, pick) menu = { e = e, pick = pick } end
  ns.ConfortRow("navOrderPerso").run(CreateFrame("Button"))
  check("« Ordre de départ », puis les sujets sans l'accueil", menu.e[1][1] == "_reset" and menu.e[2][1] == "char" and #menu.e == 10, #menu.e)
  menu.pick("guild")
  check("Guilde en premier, juste après l'accueil", tabs() == "Accueil Guilde Personnage Équipement Familiers Donjons JcJ Métiers HV Monde", tabs())
  menu.pick("crafts")
  check("puis Métiers ; la liste reste ouverte, dans le nouvel ordre", tabs():find("^Accueil Métiers Guilde") and menu.e[2][1] == "crafts", tabs())
  menu.pick("_reset")
  check("ordre de départ", tabs() == TABS and ns.db.navOrder.tabs == nil, tabs())
  ns._OpenChoiceMenu = oldMenu
end
-- Infobulle d'une ligne : seulement menu replié
local lines = {}
GameTooltip.AddLine = function(_, t) lines[#lines + 1] = clean(t) end
hub.navButtons.recipes._scripts.OnEnter(hub.navButtons.recipes); check("menu déplié : pas d'infobulle sur la page", #lines == 0)
ns.db.navCollapsed = true
hub.navButtons.recipes._scripts.OnEnter(hub.navButtons.recipes); ns.db.navCollapsed = nil
check("replié : nom et description", lines[1] == "Recettes" and (lines[2] or "") ~= "", table.concat(lines, " / "))
hub.navButtons.recipes._scripts.OnLeave(hub.navButtons.recipes)
-- Manette : gâchettes hautes, d'un onglet à l'autre ; gâchettes basses, d'une page à l'autre
if ns._HubPadButton then
  ns:SetConfort("hubPad", true); C_GamePad = { IsEnabled = function() return true end }
  ns:ShowHub("gear"); ns._HubPadButton("PADRTRIGGER"); check("manette : page suivante", hub.page == "upgrades", hub.page)
  ns._HubPadButton("PADRSHOULDER"); check("manette : onglet suivant", onTab() == "pets", onTab())
  ns:SetConfort("hubPad", false)
end

-- 8) Flèche des listes déroulantes : un caractère que la police de l'addon contient, jamais « ▾ »
ns:ShowHub("bags")
local b = hub.toolButtons[1]
-- (20/12/2026, « Tout en boutons » : 5 choix au plus, un bouton chacun, celui en cours allumé, sans flèche)
local segs, on = 0, 0
for _, x in ipairs(rawget(b, "segs") or {}) do if x._shown then segs = segs + 1; if x.active then on = on + 1 end end end
check("« Afficher » : un bouton par choix, celui en cours allumé, sans flèche", segs >= 2 and on == 1 and not b.arrow:IsShown()
  and not b.text._shown and not b.text._text:find("▾", 1, true), segs .. " " .. on)
ns:ShowHub("home")
check("bouton ordinaire : pas de flèche", not b.arrow:IsShown() and b.arrowW == 0)

-- Boutons répartis sur toute la largeur, sujet ouvert en tête de la liste (21/12/2026)
do
  -- (largeurs suivies ici : le jeu simulé ne les garde pas)
  local ws = {}
  for i, b in ipairs(hub.tabRow) do b.SetSize = function(_, w) ws[i] = w end end
  tab("pvp")
  local sum = 0
  for _, w in ipairs(ws) do sum = sum + w end
  check("onglets du haut : à la suite, sans déborder", #ws == #hub.tabRow and sum + #ws * 6 <= 1200, sum)
  check("en majuscules, accents compris", hub.tabButtons.gear.text._text == "ÉQUIPEMENT" and hub.tabButtons.crafts.text._text == "MÉTIERS", hub.tabButtons.gear.text._text)
  tab("gear"); check("recherche en tête de la liste", hub.topNav.find:IsShown() and hub.searchBox._parent == hub.topNav.find and not hub.topNav.loupe:IsShown())
  ns:ShowHub("home"); RunTimers(); check("accueil : dans la page, plus dans la liste", not hub.topNav.find:IsShown() and hub.searchBox.slot ~= false)
  tab("gear"); ns.db.navCollapsed = true; ns._PlaceNav(); ns._FitTopNav(hub.topNav)
  check("liste repliée : une loupe", hub.topNav.loupe:IsShown() and not hub.topNav.find:IsShown())
  hub.topNav.loupe._scripts.OnClick(hub.topNav.loupe); RunTimers()
  check("clic sur la loupe : liste dépliée, recherche là", not ns.db.navCollapsed and hub.topNav.find:IsShown())
  ns:ShowHub("settings"); RunTimers(); check("réglages : version et taille en bas de la liste", hub.sizeBar:IsShown())
end

-- 9) Joueur qui avait masqué des pages dans l'ancien menu (une entrée par page) : un sujet ne part que si toutes ses pages
-- l'étaient
EVENT_FRAMES, WFO_DB = {}, { hiddenPages = { wish = true, upcoming = true, saves = true, pvp = true, profs = true, learn = true, cost = true, shop = true } }
ns = LoadAddon("FORGEVER")
FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers()
local h = ns.db.hiddenPages
-- Guilde : « Dispos » et « Accès » ont rejoint « Raids »
local function guilde(t) EVENT_FRAMES, WFO_DB = {}, { hiddenPages = t, hiddenPagesV2 = true }; ns = LoadAddon("FORGEVER"); FireEvent("ADDON_LOADED", "FORGEVER"); FireEvent("PLAYER_LOGIN"); RunTimers(); return ns.db.hiddenPages end
local g = guilde({ ["g:events"] = true, ["g:me"] = true, ["g:bank"] = true })
check("« Raids » masquée, pas les deux autres : elle revient ; la banque reste masquée", not g["g:events"] and not g["g:me"] and g["g:bank"])
g = guilde({ ["g:events"] = true, ["g:avail"] = true, ["g:att"] = true })
check("les trois masquées : « Raids » reste masquée", g["g:events"] and not g["g:avail"] and not g["g:att"])
check("anciennes pages masquées reprises", not h.upgrades and not h.wish and not h.upcoming and not h.instances and h.pvp and h.profs)

if fails > 0 then print("LUA ERROR " .. fails .. " échec(s)") os.exit(1) end
print("MENU OK")
