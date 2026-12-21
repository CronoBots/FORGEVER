local ADDON, ns = ...

-- Fenêtre principale : bannière étoilée, menu en haut avec compteurs (une entrée par page), panneau de
-- détail, vue armurerie avec le personnage en 3D, interrupteurs dans les réglages.
-- Textures dessinées par tools/art/make_art.mjs (Media\*.tga) ; police Inter (Media\Fonts, licence OFL).
-- Clic : détail · Maj + clic : lien dans le chat · clic droit : liste de souhaits.

-- Taille de la fenêtre (agrandie le 09/12/2026 : 1000 × 680 auparavant) ; réduite à l'ouverture si l'écran est trop petit
-- Bannière, menu sur toute la largeur (TOPNAV_H), puis la page, qui prend toute la largeur
local W, H = 1200, 760
-- (21/12/2026, « ça ne va pas du tout » : le menu est à gauche, la bande au-dessus de la page ne garde que la hauteur des
-- onglets des sous-pages, 34 au lieu de 60 ; la page gagne cette place)
local HEADER_H, TOPNAV_H, PAD = 58, 34, 20 -- (en-tête resserré, 21/12/2026)
local NAVBTN_H = 56 -- (hauteur d'un bouton du menu, avant sa mise en liste)
local DETAIL_W, DETAIL_GAP = 340, 14
local ROW_H, HEAD_ROW_H = 46, 40 -- (lignes plus hautes, 21/12/2026 : « Liste et détail »)
local LIST_TOP = -60 -- haut des listes, sous le titre (ses boutons à droite) et le sous-titre
local showTiles
local BODY_W = W - 2 * PAD
local BODY_H = H - HEADER_H - TOPNAV_H - 9 - 17 -- (marges au-dessus et au-dessous de la page)
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8x8"
local hub

-- Menu unique, par sujet (21/12/2026 : « regrouper guilde et personnage, mais n'afficher que les modules activés par
-- l'user sinon ça porte à confusion », choix « Fusion par sujet ») : les pages de la guilde (adresses « g: ») sont les
-- onglets du sujet qu'elles concernent, et « Guilde » garde ses membres, sa carte et ses raids. Une page d'un module
-- coupé, ou d'un sujet éteint dans les réglages, n'apparaît nulle part (ns.PageOn).
-- La roue des réglages en bas (pin) ; sep : un trait entre deux groupes.
-- « Mon personnage » (demandé le 10/12/2026 : moins de boutons) : une entrée par sujet. Les pages d'un même sujet sont ses
-- vues ; on passe de l'une à l'autre par le titre de la page (ns._TitleViews), sans barre d'onglets. n[2] : nom court du
-- menu ; title : nom complet, dans l'infobulle et les réglages ; n[4] : adresse à ouvrir, quand ce n'est pas le nom de la
-- page ; badge : la vue dont le compteur s'affiche sur l'icône (sinon le sien) ; views : { adresse, nom, icône }.
-- 21/12/2026, « il faut bien séparer la partie guilde de personnage », choix « Tout dans Guilde » : deux blocs avec leur
-- titre (head), puis trois le même jour (« une catégorie de menu par module d'addon activable », choix « Une ligne par
-- module ») : Personnage, Modules, Guilde. Aucune page de la guilde chez le personnage, et des noms différents d'un bloc à l'autre.
local NAV = {
  { head = "Personnage" },
  { "home", "Accueil", "Interface\\Icons\\INV_Misc_Book_09", title = "Tableau de bord" },
  { "gear", "Équipement", "Interface\\Icons\\INV_Chest_Plate06", views = {
    { "gear", "Équipement", "Interface\\Icons\\INV_Chest_Plate06" },
    { "sets", "Ensembles", "Interface\\Icons\\INV_Chest_Chain_15" } } },
  { "transmog", "Transmo", "Interface\\Icons\\INV_Chest_Cloth_17", title = "Transmogrification" },
  { "talents", "Talents", "Interface\\Icons\\Ability_Marksmanship", badge = "trainer", views = {
    { "talents", "Talents", "Interface\\Icons\\Ability_Marksmanship" },
    { "trainer", "Sorts à apprendre", "Interface\\Icons\\INV_Misc_Book_11" } } },
  { sep = true },
  { "upgrades", "Améliorations", "Interface\\Icons\\Spell_ChargePositive", views = {
    { "upgrades", "Améliorations", "Interface\\Icons\\Spell_ChargePositive" },
    { "best3", "Mes 3 meilleures", "Interface\\Icons\\INV_Misc_Gem_Variety_01" },
    { "wish", "Liste de souhaits", "Interface\\Icons\\INV_Misc_Note_01" },
    { "upcoming", "Objets à venir", "Interface\\Icons\\INV_Misc_PocketWatch_02" },
    { "lookup", "Tous les objets", "Interface\\Icons\\INV_Misc_Spyglass_02" } } },
  { "bags", "Sacs", "Interface\\Icons\\INV_Misc_Bag_08", title = "Sacs et banque" },
  { sep = true },
  { "instances", "Donjons", "Interface\\Icons\\INV_Misc_Key_10", title = "Donjons et raids", views = {
    { "instances", "Donjons et raids", "Interface\\Icons\\INV_Misc_Key_10" },
    { "saves", "Raids de la semaine", "Interface\\Icons\\INV_Misc_Head_Dragon_01" },
    { "reals", "Réaux de Terremine", "Interface\\Icons\\INV_Misc_Coin_04" },
    { "attune", "Harmonisations", "Interface\\Icons\\INV_Misc_Key_03" },
    { "books", "Livres de bibliothèque", "Interface\\Icons\\INV_Misc_Book_09" } } },
  { "profs", "Métiers", "Interface\\Icons\\Trade_BlackSmithing", "recipes", badge = "shop", views = {
    { "recipes", "Recettes", "Interface\\Icons\\Trade_BlackSmithing" },
    { "learn", "Recettes à apprendre", "Interface\\Icons\\INV_Scroll_03" },
    { "plan", "Monter son métier", "Interface\\Icons\\Spell_ChargePositive" },
    { "cost", "Coûts et bénéfices", "Interface\\Icons\\INV_Misc_Coin_01" },
    { "shop", "Liste de courses", "Interface\\Icons\\INV_Crate_01" },
    { "crates", "Caisses et commissions", "Interface\\Icons\\INV_Crate_03" } } },
  { sep = true },
  { "chars", "Persos", "Interface\\Icons\\Achievement_Character_Orc_Male", title = "Mes personnages", views = {
    { "chars", "Mes personnages", "Interface\\Icons\\Achievement_Character_Orc_Male" },
    { "reps", "Réputations", "Interface\\Icons\\INV_Misc_Note_02" } } },
  { head = "Modules" },
  { "ah", "Hôtel des ventes", "Interface\\Icons\\INV_Misc_Coin_02" },
  { "pvp", "JcJ", "Interface\\Icons\\INV_BannerPVP_02" },
  { "cquests", "Quêtes", "Interface\\Icons\\INV_Misc_Book_07", title = "Quêtes de classe" },
  { "pets", "Familiers", "Interface\\Icons\\Ability_Hunter_BeastTaming" },
  { head = "Guilde" },
  { "g:overview", "Membres", "Interface\\Icons\\INV_Shirt_GuildTabard_01", desc = "Qui est là, leur équipement, et ta fiche", views = {
    { "g:overview", "Vue d'ensemble", "Interface\\Icons\\INV_Shirt_GuildTabard_01", desc = "En ligne, prochaine sortie, composition" },
    { "g:members", "Tous les membres", "Interface\\Icons\\Achievement_Character_Orc_Male", desc = "Personnages, rerolls, rôles, iLvl, classes" },
    { "g:gear", "Leur équipement", "Interface\\Icons\\INV_Chest_Plate06", desc = "Niveau d'objet, pièces à enchanter" },
    { "g:showcase", "Aperçu 3D", "Interface\\Icons\\INV_Misc_Statue_02", desc = "Les connectés en 3D, côte à côte" },
    { "g:map", "Carte", "Interface\\Icons\\INV_Misc_Map_01", desc = "Où sont les membres en ligne" },
    { "g:me", "Ma fiche", "Interface\\Icons\\INV_Misc_Note_02", desc = "Ton rôle et ce que la guilde voit de toi" } } },
  { "g:events", "Raids", "Interface\\Icons\\INV_Misc_Head_Dragon_01", desc = "Les sorties, qui est libre, qui a les accès", views = {
    { "g:events", "Prochains raids", "Interface\\Icons\\INV_Misc_Head_Dragon_01", desc = "Inscriptions aux prochaines sorties" },
    { "g:avail", "Disponibilités", "Interface\\Icons\\INV_Misc_PocketWatch_02", desc = "Qui est libre, et quand" },
    { "g:att", "Accès aux raids", "Interface\\Icons\\INV_Misc_Key_03", desc = "Clés et harmonisations de chacun" } } },
  { "g:bank", "Banque", "Interface\\Icons\\INV_Misc_Bag_10_Blue", title = "Banque de guilde", desc = "Contenu, dépôts et retraits" },
  { "g:artisans", "Artisans", "Interface\\Icons\\Trade_Engineering", desc = "Qui fait quoi, et les recharges prêtes" },
  { "g:speed", "Classements", "Interface\\Icons\\INV_BannerPVP_01", desc = "Les meilleurs temps et les classements de la guilde", views = {
    { "g:speed", "Vitesse des donjons", "Interface\\Icons\\INV_Misc_PocketWatch_01", desc = "Les meilleurs temps de la guilde, donjon par donjon" },
    { "g:pvp", "Classement JcJ", "Interface\\Icons\\INV_BannerPVP_01", desc = "Podium, course aux rangs et trophées de la semaine" },
    { "g:ach", "Classement des hauts faits", "Interface\\Icons\\Achievement_Level_60", desc = "Tes hauts faits, la guilde et les joueurs de l'addon croisés" } } },
  { "settings", "Réglages", "Interface\\Icons\\INV_Misc_Gear_01", pin = true },
}
-- Adresses des vues de la page Métiers (HubMetiers.lua) : « learn » → hub.profTab…
ns._PERSO_VIEWS = { recipes = "book", learn = "learn", plan = "plan", cost = "cost", shop = "list" }
-- Description courte de chaque page (infobulles du menu, recherche, Réglages › Menu)
local NAV_DESC = { home = "Résumé, priorités et évolution", gear = "Ton personnage et ses pièces", sets = "Tous les ensembles, et tes pièces", transmog = "Sets à essayer en 3D",
  upgrades = "Les meilleurs objets de chaque emplacement", best3 = "Ce qui t'améliore le plus, par emplacement", upcoming = "Ce qui arrive bientôt",
  talents = "Tes arbres et les builds conseillés", trainer = "Sorts que tu peux apprendre",
  lookup = "Où obtenir chaque objet", wish = "Objets que tu vises", bags = "Ce que tu as sur toi",
  ah = "Prix, bonnes affaires, reventes", instances = "Boss, butin et quêtes", saves = "Ceux déjà faits, et la remise à zéro", reals = "Boss qui en donnent encore, et quoi acheter", attune = "Clés et quêtes d'accès", books = "Les livres à trouver, et les récompenses",
  profs = "Toutes les recettes, et les tiennes", recipes = "Toutes les recettes, et les tiennes", learn = "Recettes à apprendre, et où", plan = "Quoi fabriquer pour dépenser le moins", cost = "Ce que te coûte chaque recette",
  shop = "Composants à réunir", crates = "Laquelle te coûte le moins", pvp = "Rang et récompenses", chars = "Tous tes personnages et leurs recharges",
  reps = "Factions, rangs et récompenses", cquests = "Sorts, montures et objets de classe", pets = "Familles, techniques et bêtes rares",
  settings = "Apparence, aides de jeu, alertes" }
ns._NAV_DESC = NAV_DESC
-- « Guilde seulement » (la partie « Mon personnage » coupée) : ce menu à la place du précédent. Il donne aussi leur titre
-- aux pages de la guilde, partout. Une entrée par vue, rangées par usage (sep : un trait entre deux
-- groupes), la roue des réglages à droite. title : nom complet, en titre de la page. views : les pages du même sujet,
-- depuis le titre, comme pour « Mon personnage ». header : pas dans le menu, l'insigne de la bannière y mène.
local GUILD_NAV = {
  { "g:overview", "Accueil", "Interface\\Icons\\INV_Shirt_GuildTabard_01", desc = "En ligne, prochaine sortie, composition" },
  { sep = true },
  { "g:members", "Membres", "Interface\\Icons\\Achievement_Character_Orc_Male", desc = "Personnages, rerolls, rôles, iLvl, classes" },
  { "g:showcase", "Aperçu", "Interface\\Icons\\INV_Misc_Statue_02", title = "Aperçu 3D", desc = "Les connectés en 3D, côte à côte" },
  { "g:map", "Carte", "Interface\\Icons\\INV_Misc_Map_01", desc = "Où sont les membres en ligne" },
  { "g:me", "Ma fiche", "Interface\\Icons\\INV_Misc_Note_02", desc = "Ton rôle et ce que la guilde voit de toi", header = true },
  { sep = true },
  { "g:events", "Raids", "Interface\\Icons\\INV_Misc_Head_Dragon_01", title = "Prochains raids", desc = "Les sorties, qui est libre, qui a les accès", views = {
    { "g:events", "Prochains raids", "Interface\\Icons\\INV_Misc_Head_Dragon_01", desc = "Inscriptions aux prochaines sorties" },
    { "g:avail", "Disponibilités", "Interface\\Icons\\INV_Misc_PocketWatch_02", desc = "Qui est libre, et quand" },
    { "g:att", "Accès aux raids", "Interface\\Icons\\INV_Misc_Key_03", desc = "Clés et harmonisations de chacun" } } },
  { "g:gear", "Équipement", "Interface\\Icons\\INV_Chest_Plate06", title = "Équipement des membres", desc = "Niveau d'objet, pièces à enchanter" },
  -- Classements : la vitesse des donjons ici ; le JcJ et les hauts faits ajoutés par leur module (ns.AddGuildView)
  { "g:speed", "Classements", "Interface\\Icons\\INV_BannerPVP_01", title = "Vitesse des donjons", desc = "Les meilleurs temps et les classements de la guilde", views = {
    { "g:speed", "Vitesse des donjons", "Interface\\Icons\\INV_Misc_PocketWatch_01", desc = "Les meilleurs temps de la guilde, donjon par donjon" } } },
  { sep = true },
  { "g:crafts", "Recettes", "Interface\\Icons\\Trade_BlackSmithing", desc = "Toutes les recettes, qui les fait, où les trouver" },
  { "g:artisans", "Artisans", "Interface\\Icons\\Trade_Engineering", desc = "Qui fait quoi, et les recharges prêtes" },
  { "g:shop", "Courses", "Interface\\Icons\\INV_Crate_01", title = "Liste de courses", desc = "Composants à réunir" },
  { sep = true },
  { "g:bank", "Banque", "Interface\\Icons\\INV_Misc_Bag_08", title = "Banque de guilde", desc = "Contenu, dépôts et retraits" },
  { "settings", "Réglages", "Interface\\Icons\\INV_Misc_Gear_01", desc = "Utilisation, alertes, icône", pin = true },
}
-- Adresse d'une vue de la guilde → page et vue : { hub.gtab, champ de la vue, valeur } (cds : les cooldowns sont dans
-- la colonne de droite d'« Artisans »)
ns._GUILD_VIEWS = { crafts = { "crafts", "gCraftView", "list" }, fav = { "crafts", "gCraftView", "fav" },
  artisans = { "crafts", "gCraftView", "who" }, cds = { "crafts", "gCraftView", "who" }, shop = { "crafts", "gCraftView", "shop" },
  events = { "events", "gEvView", "list" }, avail = { "events", "gEvView", "avail" },
  bank = { "bank", "gbView", "content" }, banklog = { "bank", "gbView", "log" } }
-- Vue d'un module de FORGEVER (FORGEVER_JcJ, FORGEVER_HautsFaits…) dans un groupe du menu de la guilde : elle n'existe
-- que si son module est chargé. pos : sa place dans le groupe (à la fin sinon)
function ns.AddGuildView(group, view, pos)
  for _, n in ipairs(GUILD_NAV) do
    if n[1] == group and n.views then
      for _, v in ipairs(n.views) do if v[1] == view[1] then return end end
      table.insert(n.views, math.min(pos or (#n.views + 1), #n.views + 1), view)
      if ns._GuildMenuRowsRefresh then ns._GuildMenuRowsRefresh() end
      return true
    end
  end
end
-- Vues sans entrée à elles : celle qui s'allume, et leur titre
local GUILD_SUB = { ["g:classes"] = { "g:members", "Membres par classe" }, ["g:specs"] = { "g:members", "Membres par spécialisation" },
  ["g:fav"] = { "g:crafts", "Recettes favorites" }, ["g:banklog"] = { "g:bank", "Historique de la banque" } }
-- Entrée du menu de la guilde de cette vue, et le titre de la page
function ns._GuildEntry(key)
  local sub = GUILD_SUB[key or ""]
  for _, n in ipairs(GUILD_NAV) do
    for _, v in ipairs(n.views or {}) do if v[1] == key then return n, v[2] end end
    if n[1] and n[1] == (sub and sub[1] or key) then return n, sub and sub[2] or n.title or n[2] end
  end
end
-- Vue de la guilde affichée en ce moment (« g:map », « g:avail »…)
function ns._GuildPageKey()
  local t = tostring(hub.gtab or "overview")
  if t == "crafts" then return "g:" .. (({ fav = "fav", who = "artisans", shop = "shop" })[hub.gCraftView or "list"] or "crafts") end
  if t == "events" and hub.gEvView == "avail" then return "g:avail" end
  if t == "bank" and ns._BankView and ns._BankView() == "log" then return "g:banklog" end
  return "g:" .. t
end
-- Entrée du menu de « Mon personnage » où se trouve cette page (« wish » → Améliorations), et sa vue
function ns._NavView(key)
  for _, n in ipairs(NAV) do
    if n[1] then
      for _, v in ipairs(n.views or {}) do if v[1] == key then return n, v end end
      if n[1] == key then return n end
    end
  end
end
-- Vue affichée en ce moment (« wish », « learn »…), et l'entrée du menu qui s'allume
function ns._PersoView()
  local sec = ns._HubSectionOf(hub.page)
  if sec and sec.inPerso then return hub.secView or hub.page end
  if hub.page ~= "profs" then return hub.page end
  return ({ learn = "learn", plan = "plan", cost = "cost", list = "shop" })[hub.profTab or "book"] or "recipes"
end
function ns._PersoPageKey()
  local n = ns._NavView(ns._PersoView())
  return n and n[1] or hub.page
end
-- Pages de la fenêtre (remplies ici et par les modules Mon personnage et Guilde)
local PAGE_FUNCS = {}
local function guildOnly() return ns.UsageMode and ns:UsageMode() == "guild" end
ns.GuildOnlyMode = guildOnly
-- Côté de la fenêtre : la guilde (bouton « Guilde » de la minimap, /wfo guilde) ou « Mon personnage » (bouton logo).
-- Deux boutons séparés : chaque côté a son menu, son en-tête et sa recherche, sans lien vers l'autre.
-- Les réglages restent du côté d'où on les ouvre. Guilde seulement : toujours la guilde.
local function guildSide() return guildOnly() or (hub ~= nil and hub.side == "guild") end
-- Sections de la fenêtre (demandé le 19/12/2026 : « un seul bouton, les sections des modules activés ») : Personnage,
-- Guilde, et celles qu'un module ajoute (ns.AddHubSection : Hauts faits). Une section ajoutée a sa page, son menu
-- (nav : { adresse, nom, icône }) et ses adresses « préfixe:vue ».
local HX = { sections = {} } -- (sections, nouveautés : une seule variable, le fichier en a déjà beaucoup)
-- inPerso (19/12/2026 : « les hauts faits doivent être intégrés au personnage ») : pas de section à elle, une entrée du
-- menu (à la fin du groupe des donjons et des métiers), ses vues en onglets de la page
function ns.AddHubSection(s)
  HX.sections[#HX.sections + 1] = s
  if not s.inPerso then return end
  for _, n in ipairs(NAV) do if n[1] == s.page then return end end
  local at = #NAV
  for i, n in ipairs(NAV) do if n[1] == "pets" then at = i end end -- (bloc « Modules », avant les familiers)
  table.insert(NAV, at, { s.page, s.label, s.icon, s.first, title = s.label, desc = s.desc, views = s.nav })
  if ns._PersoMenuRowsRefresh then pcall(ns._PersoMenuRowsRefresh) end
end
function HX.sectionOf(page)
  if type(page) ~= "string" then return nil end
  for _, s in ipairs(HX.sections) do
    if page == s.page or page:sub(1, #s.prefix) == s.prefix then return s end
  end
end
ns._HubSectionOf = HX.sectionOf

-- Pages de « Mon personnage » ouvertes par leur nom (menu, tests, inspection)
function ns.NavPageKeys()
  local t = {}
  for _, n in ipairs(NAV) do
    if n.views then for _, v in ipairs(n.views) do if not v[1]:find("^g:") then t[#t + 1] = v[1] end end elseif n[1] then t[#t + 1] = n[1] end
  end
  return t
end
-- La page existe (ou la page dont c'est une vue : « learn » → Métiers)
local function hasPage(key) return (PAGE_FUNCS[key] or (ns._PERSO_VIEWS[key] and PAGE_FUNCS.profs)) and true or false end
-- Vue d'un menu de titre qui s'ouvre vraiment (sa page existe : module coché ; audit du 19/12/2026)
local function viewOk(key)
  if hasPage(key) then return true end
  local s = HX.sectionOf and HX.sectionOf(key)
  if s and PAGE_FUNCS[s.page] then return true end
  -- (page de la guilde : son module chargé, et une guilde ; celle d'un autre module, « g:pvp », ajoutée par lui)
  return type(key) == "string" and key:find("^g:") ~= nil and PAGE_FUNCS.guild ~= nil and ns._GuildEntry(key) ~= nil
    and (guildOnly() or ns.GuildKey() ~= nil)
end
ns._ViewOk = viewOk -- (tests)
-- Pages de la guilde sans onglet à elles : la même page existe déjà dans le menu
HX.ALIAS = { ["g:crafts"] = "recipes", ["g:fav"] = "recipes", ["g:shop"] = "shop", ["g:classes"] = "g:members", ["g:specs"] = "g:members", ["g:banklog"] = "g:bank" }
-- Module d'une page : décoché, elle quitte le menu tout de suite (son code, lui, s'arrête au rechargement)
HX.PAGE_MODULE = { ah = "FORGEVER_HV", pvp = "FORGEVER_JcJ", ["g:pvp"] = "FORGEVER_JcJ", ["g:ach"] = "FORGEVER_HautsFaits", achievements = "FORGEVER_HautsFaits", heritage = "FORGEVER_Heritage", pets = "FORGEVER_Familiers", cquests = "FORGEVER_Quetes" }
function HX.moduleOff(key)
  local m = HX.PAGE_MODULE[key]
  if m then local _, on, loaded = ns.ModuleState(m); if not (on and loaded) then return true end end
  return (key == "achievements" or key == "g:ach") and not (ns.ConfortOn and ns:ConfortOn("achievements"))
end
-- Entrée du menu de cette page, et la page affichée en ce moment
function HX.entryOf(key)
  if guildOnly() then return (ns._GuildEntry(key)) end
  return (ns._NavView(HX.ALIAS[key] or key))
end
function HX.curKey()
  if hub.page == "guild" then return ns._GuildPageKey() end
  return ns._PersoView()
end
-- Page allumée : elle existe, son module aussi, ni elle ni son sujet ne sont éteints dans les réglages
function HX.viewOn(key)
  if not viewOk(key) or HX.moduleOff(key) then return false end
  if key == "ach:rank" and not guildOnly() and viewOk("g:ach") then return false end -- (dans Guilde › Classements)
  return not ((ns.db and ns.db.hiddenPages) or {})[key]
end
-- Familiers : dans le menu d'un chasseur seulement
function HX.forMe(key) return key ~= "pets" or select(2, UnitClass("player")) == "HUNTER" end
function ns.PageOn(key)
  if not guildOnly() then key = HX.ALIAS[key] or key end
  if not HX.viewOn(key) then return false end
  local n = HX.entryOf(key)
  return not n or n[1] == key or HX.viewOn(n[1])
end
local CATEGORIES = {
  { "all", "Tout" }, { "bags", "Sacs" }, { "dungeon", "Donjons" }, { "raid", "Raids" }, { "quest", "Quêtes" },
  { "rep", "Réputation" }, { "craft", "Métiers" }, { "vendor", "Vendeurs" }, { "pvp", "JcJ" }, { "ah", "HV" },
}
local CATEGORY_NAMES = { dungeon = "Donjon", raid = "Raid", quest = "Quête", rep = "Réputation", craft = "Métier",
  vendor = "Vendeur", pvp = "JcJ", world = "Monde extérieur", other = "Autre" }
local QCOLOR = { [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 }, [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 } }
-- Noms d'objets : bleu et violet du jeu éclaircis (contraste de 3,6 sur notre fond, 4,5 au moins pour se lire) ; les
-- contours d'icône gardent les vraies couleurs
ns.QTEXT = { [0] = QCOLOR[0], [1] = QCOLOR[1], [2] = { 0.3, 0.95, 0.25 }, [3] = { 0.31, 0.62, 1 }, [4] = { 0.76, 0.46, 1 }, [5] = QCOLOR[5] }
-- Les mêmes dans un texte à couleurs du jeu (nom d'objet au milieu d'une ligne)
function ns.ReadableText(t)
  if not ns.isStr(t) then return t end
  return (t:gsub("|c[fF][fF]0070[dD][dD]", "|cff4f9eff"):gsub("|c[fF][fF][aA]335[eE][eE]", "|cffc275ff"))
end
-- Les armes n'ont pas d'entrée dans ns.LOC_SLOTS
local WEAPON_LOC_NAMES = { INVTYPE_WEAPON = "Une main", INVTYPE_WEAPONMAINHAND = "Main droite", INVTYPE_2HWEAPON = "Deux mains",
  INVTYPE_WEAPONOFFHAND = "Main gauche", INVTYPE_SHIELD = "Bouclier", INVTYPE_HOLDABLE = "Tenu en main gauche" }
-- Pages qui ont le panneau de détail à droite, et ce qu'il dit tant que rien n'est choisi
local DETAIL_PAGES = {
  gear = "Choisis un emplacement autour de ton personnage.",
  upgrades = "Choisis une amélioration pour voir d'où elle vient et ce qu'elle te rapporte.",
  top = "Choisis un objet pour voir d'où il vient et ce qu'il te rapporte.",
  best3 = "Choisis un objet pour voir d'où il vient et ce qu'il te rapporte.",
  lookup = "Choisis un objet pour voir d'où il vient et ce qu'il te rapporte.",
  ah = "Choisis une offre pour voir son détail.",
  wish = "Choisis un objet de ta liste.",
  instances = "Choisis un objet pour voir ce qu'il te rapporte.",
  upcoming = "Choisis un objet pour voir ce qu'il te rapporte.",
}
local SEARCH_HINTS = { all = "Boss, objet, recette, page…", guildBank = "Rechercher dans la banque", instances = "Rechercher un donjon, un raid", bags = "Rechercher dans tes sacs", lookup = "Rechercher un objet du jeu", settings = "Rechercher un réglage", guild = "Recette ou métier", members = "Rechercher un membre" }

---------------------------------------------------------------------------
-- Thèmes
---------------------------------------------------------------------------
local SKINS = {
  night = { label = "Nuit étoilée", bg = { 0.051, 0.063, 0.106 }, header = { 0.078, 0.098, 0.172 }, side = { 0.043, 0.053, 0.09 },
    panel = { 0.071, 0.088, 0.149 }, row = { 0.082, 0.102, 0.17 }, hover = { 0.115, 0.14, 0.225 }, border = { 0.16, 0.19, 0.29 },
    text = { 0.92, 0.93, 0.97 }, muted = { 0.57, 0.62, 0.74 }, accent = { 0.98, 0.76, 0.34 }, art = { 0.78, 0.85, 1 }, artA = 0.85 },
  gold = { label = "Taverne", bg = { 0.065, 0.058, 0.048 }, header = { 0.135, 0.098, 0.055 }, side = { 0.054, 0.047, 0.038 },
    panel = { 0.088, 0.077, 0.062 }, row = { 0.096, 0.084, 0.067 }, hover = { 0.145, 0.118, 0.082 }, border = { 0.29, 0.225, 0.135 },
    text = { 0.95, 0.91, 0.84 }, muted = { 0.70, 0.64, 0.54 }, accent = { 1, 0.80, 0.40 }, art = { 1, 0.74, 0.4 }, artA = 0.5 },
  emerald = { label = "Émeraude", bg = { 0.035, 0.07, 0.055 }, header = { 0.05, 0.12, 0.09 }, side = { 0.03, 0.058, 0.045 },
    panel = { 0.055, 0.1, 0.078 }, row = { 0.062, 0.11, 0.086 }, hover = { 0.085, 0.15, 0.115 }, border = { 0.14, 0.28, 0.2 },
    text = { 0.9, 0.97, 0.92 }, muted = { 0.58, 0.72, 0.64 }, accent = { 0.36, 1, 0.6 }, art = { 0.7, 1, 0.82 }, artA = 0.6 },
  dark = { label = "Graphite", bg = { 0.05, 0.055, 0.065 }, header = { 0.085, 0.09, 0.105 }, side = { 0.043, 0.047, 0.055 },
    panel = { 0.075, 0.08, 0.095 }, row = { 0.082, 0.088, 0.104 }, hover = { 0.115, 0.122, 0.145 }, border = { 0.18, 0.19, 0.23 },
    text = { 0.9, 0.9, 0.92 }, muted = { 0.6, 0.62, 0.68 }, accent = { 0.3, 0.8, 1 }, art = { 0.85, 0.9, 1 }, artA = 0.35 },
}
-- « Polaire » (défaut) : ardoise neutre, filets d'1 px, aucun décor, un seul accent bleu froid.
-- Inspiré de la mise en page sobre de Polestar et des réglages en cartes de OneForAll.
SKINS.polar = { label = "Polaire", flat = true,
  bg = { 0.102, 0.110, 0.122 }, header = { 0.118, 0.126, 0.140 }, side = { 0.082, 0.088, 0.098 },
  panel = { 0.125, 0.133, 0.148 }, row = { 0.113, 0.121, 0.134 }, hover = { 0.155, 0.166, 0.184 }, border = { 0.195, 0.207, 0.226 },
  text = { 0.965, 0.972, 0.982 }, muted = { 0.620, 0.645, 0.685 }, accent = { 0.36, 0.69, 1.0 }, art = { 1, 1, 1 }, artA = 0 }
-- « Officiel » (19/12/2026 : « j'aime beaucoup le style officiel de la partie hauts faits, mais elle me semble fort
-- foncée ») : les dessins des fenêtres du jeu (cadre métallique ButtonFrameTemplateNoPortrait des NineSliceLayouts de
-- Blizzard, fond de pierre « UI-Background-Rock-Brown »), titres dorés comme le jeu, tons chauds plus clairs que les
-- hauts faits pour lire les longues listes
SKINS.official = { label = "Officiel", official = true, flat = true,
  bg = { 0.1, 0.1, 0.1 }, header = { 0.12, 0.12, 0.12 }, side = { 0.085, 0.085, 0.085 },
  panel = { 0.11, 0.11, 0.11 }, row = { 0.13, 0.13, 0.13 }, hover = { 0.22, 0.19, 0.1 }, border = { 0.32, 0.3, 0.26 },
  text = { 1, 1, 1 }, muted = { 0.62, 0.62, 0.62 }, accent = { 1, 0.82, 0 }, title = { 1, 0.82, 0 }, art = { 1, 1, 1 }, artA = 0 }
local slotMenu -- liste déroulante des emplacements (page Améliorations)
local SKIN_ORDER = { "polar", "official", "night", "gold", "emerald", "dark" }
-- Le seul habillage : la nuit bleue étoilée (21/12/2026 : « j'aimerais bien le thème bleu étoilé comme avant »)
local function skin() return SKINS.night end
-- Couleur de ta classe : demandée au jeu une seule fois (elle ne change jamais ; accent() sert à chaque ligne affichée)
local classAccent
local function accent()
  if ns.db and ns.db.accent == "class" then
    if classAccent then return classAccent end
    local _, class = UnitClass("player")
    local c = (C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
    if c then classAccent = { c.r, c.g, c.b }; return classAccent end
  end
  return skin().accent
end
local function rgb(c, a) return c[1], c[2], c[3], a or 1 end

---------------------------------------------------------------------------
-- Police Inter (repli sur la police du jeu si le fichier n'est pas encore connu du client)
---------------------------------------------------------------------------
local FONT_FILES = { regular = MEDIA .. "Fonts\\Inter-Regular.ttf", medium = MEDIA .. "Fonts\\Inter-Medium.ttf", bold = MEDIA .. "Fonts\\Inter-SemiBold.ttf" }
-- Modèles du jeu (ils gardent leur couleur par défaut) → graisse et taille
local TEMPLATE_FONT = { GameFontNormal = { "medium", 13 }, GameFontHighlight = { "regular", 13 }, GameFontHighlightSmall = { "regular", 11 },
  GameFontNormalLarge = { "bold", 16 }, GameFontNormalHuge = { "bold", 24 }, GameFontDisableSmall = { "regular", 10 } }
local function setFont(obj, kind, size)
  local O = ns._Off -- (thème « Officiel » : la police des fenêtres du jeu)
  local ok, res = pcall(obj.SetFont, obj, (O and O.font) or FONT_FILES[kind] or FONT_FILES.regular, size, "")
  if ok and res ~= false then return end
  local base = _G.GameFontHighlight
  local path, _, flags
  if base then path, _, flags = base:GetFont() end -- (contour gardé : « base and base:GetFont() » le perdait)
  if path then obj:SetFont(path, size, flags) end
end
-- Toutes les chaînes créées, avec leur police : un texte posé pendant que le jeu charge une police
-- personnalisée reste parfois invisible (rien n'est redessiné tant qu'il ne change pas). On les repose
-- quelques instants après l'affichage (voir refreshFonts).
local allTexts = setmetatable({}, { __mode = "k" })
local function text(parent, template, size, kind)
  template = template or "GameFontHighlight"
  local fs = ns.TrFS(parent:CreateFontString(nil, "OVERLAY", template))
  local def = TEMPLATE_FONT[template] or TEMPLATE_FONT.GameFontHighlight
  size = size or def[2]
  if size == 10 or size == 11 then size = size + 1 end -- (21/12/2026 : rien de lu au-dessous de 12, 11 pour une note)
  setFont(fs, kind or def[1], size)
  fs:SetJustifyH("LEFT")
  allTexts[fs] = { kind or def[1], size }
  return fs
end
-- Échelle des textes de la fenêtre (21/12/2026) : cinq tailles, un usage chacune ; rien au-dessous de 12 pour ce qui se lit
ns.UI = { display = { 30, "bold" }, title = { 20, "bold" }, section = { 15, "bold" }, body = { 14, "medium" }, meta = { 12, "regular" } }
function ns.UIText(parent, role) local u = ns.UI[role]; return text(parent, "GameFontHighlight", u[1], u[2]) end
-- ready : polices chargées depuis un moment ; chaque texte reposé est alors marqué (f.ok) et plus jamais refait, sauf
-- fenêtre rouverte ou police changée (entrée recréée dans allTexts)
local function refreshFonts(ready)
  for fs, f in pairs(allTexts) do
    if not f.ok and fs.GetText and fs:IsVisible() then
      local t = fs:GetText()
      setFont(fs, f[1], f[2])
      if t and t ~= "" then ns.SetShownText(fs, " "); ns.SetShownText(fs, t) end
      f.ok = ready or nil
    end
  end
end

---------------------------------------------------------------------------
-- Formes : rectangles arrondis, ombre, dégradés
---------------------------------------------------------------------------
-- Rectangle aux coins arrondis : 4 quarts de disque (Media\circle) + 3 bandes. « inset » : retrait depuis le bord.
-- Rectangle aux coins arrondis, en pièces qui ne se recouvrent pas : la fenêtre devient transparente en déplacement,
-- et deux fonds superposés s'y verraient plus foncés (ligne sombre signalée le 10/12/2026). square : coins laissés à
-- angle droit ({ TOPRIGHT = true, … }) ; ri, bi : pixels laissés libres à droite et en bas, pour un liseré qui ne
-- recouvre pas le fond ; on : cadre dont il prend la place (sinon son propriétaire)
local function roundRect(owner, layer, sub, r, inset, square, ri, bi, on)
  inset, square, ri, bi, on = inset or 0, square or {}, ri or 0, bi or 0, on or owner
  local o = { t = {} }
  local function tex(file)
    local t = owner:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(file)
    o.t[#o.t + 1] = t
    return t
  end
  for _, c in ipairs({ { "TOPLEFT", 0, 0.5, 0, 0.5, 1, -1 }, { "TOPRIGHT", 0.5, 1, 0, 0.5, -1, -1 },
                       { "BOTTOMLEFT", 0, 0.5, 0.5, 1, 1, 1 }, { "BOTTOMRIGHT", 0.5, 1, 0.5, 1, -1, 1 } }) do
    local sq = square[c[1]]
    local t = tex(sq and WHITE or (MEDIA .. "circle"))
    if not sq then t:SetTexCoord(c[2], c[3], c[4], c[5]) end
    t:SetSize(r, r)
    t:SetPoint(c[1], on, c[1], c[6] * inset - (c[6] < 0 and ri or 0), c[7] * inset + (c[7] > 0 and bi or 0))
  end
  local mid = tex(WHITE)
  mid:SetPoint("TOPLEFT", on, "TOPLEFT", inset + r, -inset); mid:SetPoint("BOTTOMRIGHT", on, "BOTTOMRIGHT", -inset - r - ri, inset + bi)
  local left = tex(WHITE)
  left:SetPoint("TOPLEFT", on, "TOPLEFT", inset, -inset - r); left:SetPoint("BOTTOMRIGHT", on, "BOTTOMLEFT", inset + r, inset + r + bi)
  local right = tex(WHITE)
  right:SetPoint("TOPRIGHT", on, "TOPRIGHT", -inset - ri, -inset - r)
  right:SetPoint("BOTTOMLEFT", on, "BOTTOMRIGHT", -inset - r - ri, inset + r + bi)
  function o:SetColor(cr, cg, cb, ca) for _, t in ipairs(self.t) do t:SetVertexColor(cr, cg, cb, ca or 1) end end
  function o:SetShown(v) for _, t in ipairs(self.t) do if v then t:Show() else t:Hide() end end end
  return o
end
-- Cadre arrondi : bordure d'un pixel + fond (on : cadre dont il prend la place ; sub : sous-couche de la bordure)
local function box(owner, layer, r, on, sub)
  sub = sub or 0
  local b = { border = roundRect(owner, layer, sub, r, 0, nil, 0, 0, on), fill = roundRect(owner, layer, sub + 1, r - 1, 1, nil, 0, 0, on), at = on or owner }
  function b:SetColors(fill, border, fa)
    if self.inset then self.fill:SetShown(false); self.border:SetShown(false); return end
    self.fill:SetShown(true)
    self.fill:SetColor(fill[1], fill[2], fill[3], fa or 1)
    if border then self.border:SetShown(true); self.border:SetColor(rgb(border)) else self.border:SetShown(false) end
  end
  function b:SetShown(v) self.border:SetShown(v); self.fill:SetShown(v) end
  -- Thème « Officiel » : la zone intérieure des fenêtres du jeu (fond de marbre et liseré, InsetFrameTemplate)
  function b:Inset(v)
    if v and self.insetF == nil then
      local ok, f = pcall(CreateFrame, "Frame", nil, self.at, "InsetFrameTemplate")
      self.insetF = ok and f or false
      if self.insetF then f:ClearAllPoints(); f:SetAllPoints(self.at) end
    end
    self.inset = (v and self.insetF) and true or false
    if self.insetF then self.insetF:SetShown(self.inset) end
    if self.inset then self.fill:SetShown(false); self.border:SetShown(false) end
  end
  return b
end
-- Dégradé d'un bord vers l'autre : « right » = opaque à gauche ; « down » = opaque en haut ; « up » = opaque en bas
local function fade(owner, layer, sub, dir)
  local t = owner:CreateTexture(nil, layer, nil, sub)
  t:SetTexture(MEDIA .. "fade")
  if dir == "down" then t:SetTexCoord(0, 0, 1, 0, 0, 1, 1, 1)
  elseif dir == "up" then t:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
  elseif dir == "left" then t:SetTexCoord(1, 0, 0, 1) end
  return t
end
-- Treillis discret des zones foncées (Media\motif, 128 × 128, répété sans raccord)
function ns._Motif(owner, layer, sub)
  local t = owner:CreateTexture(nil, layer, nil, sub)
  t:SetTexture(MEDIA .. "motif", "REPEAT", "REPEAT")
  function t:Tile(w, h) if ns.isNum(w) and ns.isNum(h) and w > 0 and h > 0 then self:SetTexCoord(0, w / 96, 0, h / 96) end end
  return t
end
-- Tons de la fenêtre de la guilde, tirés du thème, du plus foncé au plus clair : le tour et le menu (deep), les
-- colonnes et les tuiles (well), la page (card), les lignes (row), la bande des onglets (strip)
function ns._Tones()
  local s = skin()
  if not s.tones then
    local function mix(a, b, k, m) local t = {} for i = 1, 3 do t[i] = (a[i] + (b[i] - a[i]) * k) * (m or 1) end return t end
    s.tones = { deep = mix(s.side, s.side, 0, 0.64), well = mix(s.side, s.side, 0, 0.88), card = mix(s.bg, s.panel, 0.5), strip = mix(s.panel, s.hover, 0.4), label = mix(s.muted, s.text, 0.6) }
    -- plaques des lignes de liste : sur la page, et sur une colonne foncée
    s.tones.row, s.tones.row2 = mix(s.tones.card, s.hover, 0.5), mix(s.tones.well, s.tones.card, 0.95)
  end
  return s.tones
end
-- Ombre portée douce autour de la fenêtre (9 morceaux de Media\shadow)
local function shadow(owner)
  local S, O, F = 30, 22, 0.25
  local function piece(l, r, t, b)
    local x = owner:CreateTexture(nil, "BACKGROUND", nil, -8)
    x:SetTexture(MEDIA .. "shadow"); x:SetTexCoord(l, r, t, b)
    return x
  end
  local tl = piece(0, F, 0, F); tl:SetSize(S, S); tl:SetPoint("TOPLEFT", -O, O)
  local tr = piece(1 - F, 1, 0, F); tr:SetSize(S, S); tr:SetPoint("TOPRIGHT", O, O)
  local bl = piece(0, F, 1 - F, 1); bl:SetSize(S, S); bl:SetPoint("BOTTOMLEFT", -O, -O)
  local br = piece(1 - F, 1, 1 - F, 1); br:SetSize(S, S); br:SetPoint("BOTTOMRIGHT", O, -O)
  local t = piece(F, 1 - F, 0, F); t:SetPoint("TOPLEFT", tl, "TOPRIGHT"); t:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
  local b = piece(F, 1 - F, 1 - F, 1); b:SetPoint("TOPLEFT", bl, "TOPRIGHT"); b:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
  local l = piece(0, F, F, 1 - F); l:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); l:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
  local r = piece(1 - F, 1, F, 1 - F); r:SetPoint("TOPLEFT", tr, "BOTTOMLEFT"); r:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
  local c = piece(F, 1 - F, F, 1 - F); c:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT"); c:SetPoint("BOTTOMRIGHT", br, "TOPLEFT")
  owner.shadowT = { tl, tr, bl, br, t, b, l, r, c }
end

-- Thème partagé avec les petites fenêtres de l'addon (fenêtre du donjon, alerte de boss) : mêmes couleurs,
-- police, cadres arrondis et ombre que la fenêtre principale, et le thème choisi par le joueur
ns.Theme = { skin = function() return skin() end, accent = function() return accent() end, rgb = rgb,
  font = function(fs, kind, size) setFont(fs, kind, size) end, box = box, shadow = shadow, fade = fade, MEDIA = MEDIA, WHITE = WHITE }

---------------------------------------------------------------------------
-- Boutons : « primary » (doré plein), « secondary » (contour), « ghost » (texte seul), « tab » (onglet souligné),
-- « cell » (case de couleur libre, grille des disponibilités)
---------------------------------------------------------------------------
-- Texte sombre sur le doré : sans l'ombre noire du jeu, qui le dédoublait
function HX.ink(fs, dark)
  if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, dark and 0 or 1) end
  if dark then fs:SetTextColor(0.1, 0.08, 0.04) end
end
local function styleButton(b)
  local s, a = skin(), accent()
  local st = b.style
  HX.ink(b.text, st == "primary")
  if ns._GameButton and ns._GameButton(b, s.official and (st == "primary" or st == "secondary")) then return end
  if st == "primary" then
    local k = b.hover and 1 or 0.9
    b.box:SetColors({ a[1] * k, a[2] * k, a[3] * k }, { a[1] * 0.7, a[2] * 0.7, a[3] * 0.7 })
    b.line:Hide()
  elseif st == "tab" then
    if b.hover and not b.active then b.box:SetColors(s.hover, nil, 0.7) else b.box:SetShown(false) end
    b.text:SetTextColor(rgb(b.active and a or (b.hover and s.text or s.muted)))
    b.line:SetVertexColor(rgb(a))
    if b.active then b.line:Show() else b.line:Hide() end
  elseif st == "seg" then
    -- Onglet d'une page regroupée : le choix en cours en pastille pleine, liseré doré
    if b.active then b.box:SetColors(s.hover, a) elseif b.hover then b.box:SetColors(s.hover, nil, 0.6) else b.box:SetShown(false) end
    b.text:SetTextColor(rgb(b.active and a or (b.hover and s.text or s.muted)))
    b.line:Hide()
  elseif st == "ghost" then
    if b.hover then b.box:SetColors(s.hover, nil, 0.8) else b.box:SetShown(false) end
    b.text:SetTextColor(rgb(b.hover and s.text or s.muted))
    b.line:Hide()
  elseif st == "cell" then
    b.box:SetColors(b.cellBg or s.row, b.hover and a or (b.cellBorder or s.border))
    b.text:SetTextColor(rgb(s.text))
    b.line:Hide()
  else
    b.box:SetColors(b.hover and s.hover or s.row, (b.hover or b.active) and a or s.border)
    b.text:SetTextColor(rgb(b.active and a or s.text))
    b.line:Hide()
  end
  b:SetAlpha(b.disabled and 0.45 or 1)
end

local function makeButton(parent, label, w, h, onClick, style)
  local b = CreateFrame("Button", nil, parent)
  h = h or 28
  b:SetSize(w, h)
  b.style, b.hover, b.active, b.disabled, b.tip, b.cellBg, b.cellBorder = style or "secondary", false, false, false, false, false, false
  b.box = box(b, "BACKGROUND", math.min(6, math.floor(h / 2)))
  b.text = text(b, "GameFontHighlight", 12, "medium")
  b.text:SetPoint("CENTER", 0, 0); b.text:SetJustifyH("CENTER")
  -- Texte du bouton ; « … ▾ » à la fin : une petite flèche de liste déroulante (dessinée à part, en petit : ce
  -- caractère n'est pas dans la police de l'addon)
  b.arrow, b.arrowW = false, 0
  function b:SetLabel(l)
    local base, n = (l or ""):gsub(" ▾$", "")
    if n > 0 and not self.arrow then
      self.arrow = text(self, "GameFontHighlightSmall", 7); self.arrow:SetPoint("LEFT", self.text, "RIGHT", 5, 0); self.arrow:SetText("▼")
    end
    if self.arrow then self.arrow:SetShown(n > 0); self.arrow:SetTextColor(rgb(skin().muted)) end
    self.arrowW = n > 0 and 12 or 0
    self.text:SetPoint("CENTER", -self.arrowW / 2, 0)
    self.text:SetText(base)
  end
  b:SetLabel(label)
  b.line = b:CreateTexture(nil, "ARTWORK"); b.line:SetTexture(WHITE); b.line:SetHeight(2)
  b.line:SetPoint("BOTTOMLEFT", 8, -1); b.line:SetPoint("BOTTOMRIGHT", -8, -1); b.line:Hide()
  b:SetScript("OnEnter", function(self)
    self.hover = true; styleButton(self)
    if self.tip then
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      -- (une fonction remplit elle-même l'infobulle : la clé d'un donjon, HubPerso.lua)
      if type(self.tip) == "function" then self.tip(GameTooltip) else ns.TrAdd(GameTooltip, self.tip, 1, 1, 1, true) end
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; styleButton(self); if self.tip then GameTooltip:Hide() end end)
  b:SetScript("OnClick", onClick)
  -- (bouton rouge du jeu : enfoncé au clic, comme le vrai)
  b:SetScript("OnMouseDown", function(self) local r = rawget(self, "red"); if r and r:IsShown() then ns._GameButtonPress(r, true) end end)
  b:SetScript("OnMouseUp", function(self) local r = rawget(self, "red"); if r and r:IsShown() then ns._GameButtonPress(r, false) end end)
  function b:SetActive(on) self.active = on and true or false; styleButton(self) end
  function b:SetUsable(on) self.disabled = not on; if self.SetEnabled then self:SetEnabled(on and true or false) end; styleButton(self) end
  function b:Restyle() styleButton(self) end
  styleButton(b)
  return b
end
-- Recherche d'une page (recettes, transmogrification) : go(texte) après une courte pause dans la frappe. Pendant la
-- pause (wait), une page redessinée ne remet pas l'ancien texte.
function ns._SearchField(parent, w, hint, shown, go)
  local sb = CreateFrame("EditBox", nil, parent)
  sb:SetSize(w, 28); sb:SetAutoFocus(false); sb:SetMaxLetters(60)
  setFont(sb, "regular", 12); sb:SetTextInsets(10, 24, 0, 0); sb:SetJustifyH("LEFT")
  sb.box = box(sb, "BACKGROUND", 7)
  sb.hint = text(sb, "GameFontHighlight", 12); sb.hint:SetPoint("LEFT", 10, 0); sb.hint:SetPoint("RIGHT", -8, 0); sb.hint:SetWordWrap(false)
  sb.hint:SetJustifyH("LEFT"); sb.hint:SetText(hint)
  sb.typed, sb.wait = 0, false
  local function run(q) sb.typed, sb.wait = sb.typed + 1, false; go(q) end
  sb.clear = makeButton(sb, "×", 20, 20, function() sb:SetText(""); sb:ClearFocus(); run("") end, "ghost"); sb.clear:SetPoint("RIGHT", -3, 0)
  function sb.Look()
    sb.box:SetColors(skin().panel, skin().border); sb:SetTextColor(rgb(skin().text)); sb.hint:SetTextColor(rgb(skin().muted))
    if sb:GetText() == "" then sb.hint:Show(); sb.clear:Hide() else sb.hint:Hide(); sb.clear:Show(); sb.clear:Restyle() end
  end
  -- Texte de la page, sans toucher à ce qui est en train d'être tapé
  function sb.Put(q)
    if not sb.wait and sb:GetText() ~= q then sb:SetText(q) end
    sb.Look()
  end
  sb:SetScript("OnEscapePressed", function(self) if self:GetText() ~= "" then self:SetText(""); run("") else self:ClearFocus() end end)
  sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  sb:SetScript("OnTextChanged", function(self, user)
    sb.Look()
    if not user then return end
    self.typed, self.wait = self.typed + 1, true
    local tok, q = self.typed, self:GetText()
    C_Timer.After(0.18, function()
      if sb.typed ~= tok then return end
      sb.wait = false
      if shown() then run(q) end
    end)
  end)
  return sb
end
-- Compatibilité avec le code des pages (grille des disponibilités)
local function flatButton(parent, label, w, h, onClick) return makeButton(parent, label, w, h, onClick, "secondary") end

-- Menu déroulant : refermé par un clic ailleurs (un écran invisible juste dessous prend ce clic) et par Échap.
-- Sans cela, un menu ouvert sans choisir restait affiché, même la fenêtre fermée.
local function closeOnClickAway(menu, name)
  local catcher = CreateFrame("Button", nil, UIParent)
  catcher:SetAllPoints(UIParent); catcher:SetFrameStrata("FULLSCREEN"); catcher:Hide()
  if catcher.RegisterForClicks then catcher:RegisterForClicks("AnyUp") end
  catcher:SetScript("OnClick", function() menu:Hide(); catcher:Hide() end)
  menu:HookScript("OnShow", function() catcher:Show() end)
  menu:HookScript("OnHide", function() catcher:Hide() end)
  menu.catcher = catcher
  if name and UISpecialFrames then _G[name] = menu; tinsert(UISpecialFrames, name) end
end

-- Petite liste déroulante générique : entries = { { valeur, libellé }, … }
local choiceMenu
-- Liste déroulante. entries : { valeur, nom } · { header = "Titre" } · { column = true } : colonne suivante ; cur : la
-- valeur en cours, en doré (on = true sur une entrée : pareil, pour plusieurs choix dans une même liste) ; icon = texture
-- (petite icône devant le nom)
local function openChoiceMenu(anchor, entries, onPick, cur)
  if not choiceMenu then
    choiceMenu = CreateFrame("Frame", nil, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    choiceMenu:SetFrameStrata("FULLSCREEN_DIALOG")
    pcall(choiceMenu.SetBackdrop, choiceMenu, { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    pcall(choiceMenu.SetBackdropColor, choiceMenu, 0.09, 0.1, 0.11, 0.98)
    pcall(choiceMenu.SetBackdropBorderColor, choiceMenu, 0.25, 0.27, 0.3, 1)
    choiceMenu:EnableMouse(true)
    choiceMenu.items = {}
    closeOnClickAway(choiceMenu, "WFOChoiceMenu")
  end
  if choiceMenu:IsShown() and choiceMenu.anchor == anchor then choiceMenu:Hide() return end
  for _, b in ipairs(choiceMenu.items) do b:Hide() end
  -- Largeur de chaque colonne : celle de son plus long choix (« Survie (alternance mêlée / distance) » débordait du menu)
  local cols, col, y, h, n = { 180 }, 1, 0, 0, 0
  for _, e in ipairs(entries) do
    if e.column then col, y = col + 1, 0; cols[col] = 120
    else
      n = n + 1
      local b = choiceMenu.items[n]
      if not b then
        b = CreateFrame("Button", nil, choiceMenu)
        b:SetSize(180, 20)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); pcall(b.hl.SetColorTexture, b.hl, 1, 1, 1, 0.08)
        b.t = text(b, "GameFontHighlight", 13); b.t:SetPoint("LEFT", 8, 0)
        b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(16, 16); b.ic:SetPoint("LEFT", 8, 0)
        choiceMenu.items[n] = b
      end
      if e.icon and not e.header then b.ic:SetTexture(e.icon); b.ic:Show(); b.t:SetPoint("LEFT", 28, 0) else b.ic:Hide(); b.t:SetPoint("LEFT", 8, 0) end
      if e.header and y > 0 then y = y + 6 end
      b.col, b.y = col, y
      b.t:SetText(e.header or e[2])
      local on = not e.header and (e.on or (cur ~= nil and e[1] == cur))
      if e.header then b.t:SetTextColor(0.6, 0.62, 0.66) elseif on then b.t:SetTextColor(1, 0.82, 0) else b.t:SetTextColor(1, 1, 1) end
      b.on, b.header = on and true or false, e.header or false
      b:EnableMouse(not e.header)
      local tw = b.t:GetStringWidth()
      if ns.isNum(tw) and tw + (b.ic:IsShown() and 40 or 20) > cols[col] then cols[col] = math.ceil(tw + (b.ic:IsShown() and 40 or 20)) end
      b:SetScript("OnClick", not e.header and function() choiceMenu:Hide(); onPick(e[1]) end or nil)
      b:Show()
      y = y + 20
      h = math.max(h, y)
    end
  end
  local left, w = {}, 4
  for i, cw in ipairs(cols) do left[i] = w; w = w + cw + (i < #cols and 10 or 0) end
  for i = 1, n do
    local b = choiceMenu.items[i]
    b:SetWidth(cols[b.col]); b:ClearAllPoints(); b:SetPoint("TOPLEFT", left[b.col], -4 - b.y)
  end
  choiceMenu:SetSize(w + 4, 8 + h)
  choiceMenu.anchor = anchor
  choiceMenu:ClearAllPoints(); choiceMenu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  choiceMenu:Show()
end
ns._CloseChoiceMenu = function() if choiceMenu then choiceMenu:Hide() end end
ns._OpenChoiceMenu = openChoiceMenu -- (tri des membres de la guilde, page Métiers)
local function paint(f, bg, border)
  if not f.box then return end
  f.style, f.cellBg, f.cellBorder = "cell", bg, border or false
  styleButton(f)
end

-- Pastille arrondie (étiquettes du détail, version)
local function pill(parent)
  local p = CreateFrame("Frame", nil, parent)
  p:SetHeight(20)
  p.box = roundRect(p, "BACKGROUND", 0, 10)
  p.text = text(p, "GameFontHighlightSmall", 11, "medium")
  p.text:SetPoint("CENTER", 0, 0); p.text:SetJustifyH("CENTER")
  p.text:SetWordWrap(false)
  function p:Set(label, color, maxW)
    self.text:SetWidth(0)
    self.text:SetText(label)
    local tw = self.text:GetStringWidth()
    local w = (ns.isNum(tw) and tw > 0) and math.ceil(tw + 18) or (#label * 6 + 18)
    -- Jamais plus large que le panneau : texte coupé proprement (« … »), le reste dans l'infobulle de la ligne
    if maxW and w > maxW then w = maxW; self.text:SetWidth(maxW - 16) end
    self:SetWidth(w)
    self.box:SetColor(color[1], color[2], color[3], 0.18)
    self.text:SetTextColor(color[1], color[2], color[3])
    self:Show()
  end
  return p
end

---------------------------------------------------------------------------
-- Objets : icône, nom, couleur
---------------------------------------------------------------------------
local function itemIcon(id, link)
  local f = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  if f and id then local ok, ic = pcall(f, id); if ok and ic then return ic end end
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function itemName(id, link)
  local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if GetInfo then
    local ok, name, l, q = pcall(GetInfo, link or id)
    if ok and ns.isStr(name) then return name, q, l end
  end
  if C_Item and C_Item.RequestLoadItemDataByID and id then pcall(C_Item.RequestLoadItemDataByID, id) end
  local d = id and ns.DBItem(id)
  -- En attendant la réponse du serveur : le nom anglais de la base plutôt que « Objet 12345 »
  local en = id and ns.ITEMS_NAME and ns.ITEMS_NAME[id]
  return en or "Objet en chargement…", d and d.q or 2, nil
end

local function categoryOf(d)
  local t, z = ns.ParseSource(d.src)
  if t == "d" then
    local kind = ns.INSTANCES and ns.INSTANCES[tonumber(z) or 0]
    return kind == 2 and "raid" or (kind == 1 and "dungeon" or "world")
  end
  return ({ q = "quest", r = "rep", c = "craft", v = "vendor", p = "pvp" })[t] or "other"
end

local function slotsOf(loc)
  if not loc then return nil end
  if ns.LOC_SLOTS[loc] then return ns.LOC_SLOTS[loc] end
  if loc == "INVTYPE_WEAPON" then return { 16, 17 } end
  if loc == "INVTYPE_WEAPONMAINHAND" or loc == "INVTYPE_2HWEAPON" then return { 16 } end
  if loc == "INVTYPE_WEAPONOFFHAND" or loc == "INVTYPE_SHIELD" or loc == "INVTYPE_HOLDABLE" then return { 17 } end
end

local function linkInChat(link)
  if not link then return end
  if not ns.InsertLink(link) then ns.OpenChat(link) end
end

---------------------------------------------------------------------------
-- Liste de souhaits
---------------------------------------------------------------------------
-- key : un autre de tes personnages (sa liste, vue et modifiée depuis la fenêtre) ; sinon toi
function ns:Wishlist(key)
  self.db.wish = self.db.wish or {}
  key = key or self.charKey
  local w = self.db.wish[key]
  if not w then w = {}; self.db.wish[key] = w end
  return w
end
-- Personnage pour qui tu prépares (« Planifier comme ce personnage », page Personnages) : la liste de souhaits de la
-- fenêtre (étoiles, clic droit) est la sienne ; false : toi
function ns:PlanForKey()
  local k = hub and hub.planFor
  if k and k ~= self.charKey and self.db.chars and self.db.chars[k] then return k end
  return nil
end
function ns:HubWishlist() return self:Wishlist(self:PlanForKey()) end
-- Vider la liste : tout (après une question), ou seulement les objets qui ne t'améliorent plus
function ns:CleanWishlist(all)
  local w = self:Wishlist()
  if all then
    ns.Ask({ text = "Vider toute ta liste de souhaits ?", accept = "Vider", onAccept = function() wipe(w); ns.Notice("Liste de souhaits vidée."); ns:RefreshHub() end })
    return
  end
  local n = 0
  for id in pairs(w) do
    local diff = self:UpgradeGain("wfo:" .. id)
    if ns.isNum(diff) and diff <= 0 then w[id] = nil; n = n + 1 end
  end
  ns.Notice(n > 0 and (n .. (n > 1 and " objets retirés : ils ne t'améliorent plus." or " objet retiré : il ne t'améliore plus.")) or "Tous les objets de ta liste t'améliorent encore.")
  self:RefreshHub()
end
-- key : la liste d'un autre de tes personnages
function ns:ToggleWish(id, key)
  if not id then return end
  local w = self:Wishlist(key)
  w[id] = not w[id] or nil
  local name = itemName(id)
  if key and key ~= self.charKey then
    ns.Notice(string.format(w[id] and ns.FrEn("%s ajouté à la liste de souhaits de %s.", "%s added to %s's wishlist.")
      or ns.FrEn("%s retiré de la liste de souhaits de %s.", "%s removed from %s's wishlist."), name, ns.ShortName(key)))
  else
    ns.Notice(name .. (w[id] and " ajouté à ta liste de souhaits." or " retiré de ta liste de souhaits."))
  end
  self:RefreshHub()
end

---------------------------------------------------------------------------
-- Panneau de détail (à droite des listes)
---------------------------------------------------------------------------
local function buildDetail(f)
  local p = CreateFrame("Frame", nil, f.body)
  p:SetWidth(DETAIL_W)
  p:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", 0, LIST_TOP); p:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, 0)
  p.box = box(p, "BACKGROUND", 8)
  p.art = p:CreateTexture(nil, "BORDER", nil, 0); p.art:SetTexture(MEDIA .. "stars"); p.art:SetTexCoord(0.5, 0.875, 0, 1)
  p.art:SetPoint("TOPLEFT", 1, -1); p.art:SetPoint("TOPRIGHT", -1, -1); p.art:SetHeight(96)
  p.artFade = fade(p, "BORDER", 1, "up"); p.artFade:SetAllPoints(p.art)
  p.iconBorder = p:CreateTexture(nil, "ARTWORK", nil, 1); p.iconBorder:SetTexture(WHITE); p.iconBorder:SetSize(54, 54); p.iconBorder:SetPoint("TOPLEFT", 18, -22)
  p.glow = p:CreateTexture(nil, "ARTWORK", nil, 0); p.glow:SetTexture(MEDIA .. "glow"); p.glow:SetSize(130, 130); p.glow:SetPoint("CENTER", p.iconBorder, "CENTER")
  p.icon = p:CreateTexture(nil, "ARTWORK", nil, 2); p.icon:SetSize(50, 50); p.icon:SetPoint("CENTER", p.iconBorder, "CENTER"); p.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  p.name = text(p, "GameFontNormal", 15, "bold"); p.name:SetPoint("TOPLEFT", p.iconBorder, "TOPRIGHT", 12, -2); p.name:SetWidth(DETAIL_W - 104)
  p.name:SetWordWrap(true)
  if p.name.SetMaxLines then p.name:SetMaxLines(2) end
  p.kind = text(p, "GameFontHighlightSmall", 11); p.kind:SetPoint("TOPLEFT", p.name, "BOTTOMLEFT", 0, -4); p.kind:SetWidth(DETAIL_W - 104)
  p.tags, p.lines = {}, {}
  -- Composants d'un bonus à poser : en-tête, aide des clics, pied (prix), lignes cliquables (créées à la demande)
  p.matRows = {}
  p.matHead = text(p, "GameFontHighlight", 12); p.matHead:Hide()
  p.matHint = text(p, "GameFontHighlightSmall", 10); p.matHint:SetJustifyH("RIGHT"); p.matHint:Hide()
  p.matFoot = text(p, "GameFontHighlightSmall", 11); p.matFoot:SetWidth(DETAIL_W - 36); p.matFoot:SetWordWrap(false); p.matFoot:Hide()
  p.primary = makeButton(p, "", DETAIL_W - 32, 32, nil, "primary"); p.primary:SetPoint("BOTTOM", 0, 54)
  p.secondary = makeButton(p, "", DETAIL_W - 32, 30, nil, "secondary"); p.secondary:SetPoint("BOTTOM", 0, 16)
  p.empty = text(p, "GameFontHighlight", 12); p.empty:SetPoint("CENTER", 0, 20); p.empty:SetWidth(DETAIL_W - 60); p.empty:SetJustifyH("CENTER")
  p:Hide()
  return p
end

-- Composants d'un bonus à poser (« À faire ») : une ligne par objet (icône, combien tu en as) ; clic → recherche dans
-- la fenêtre de l'hôtel des ventes (ouverte), Maj + clic → lien dans la discussion. L'achat reste à toi.
local MAT_H = 20
local LOADING = "Objet en chargement…"
local function matOnEnter(self)
  self.hl:Show()
  local m = self.mat
  if not m then return end
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:SetHyperlink("item:" .. m.id)
  ns.TrAdd(GameTooltip, " ")
  ns.TrAdd(GameTooltip, string.format("Il en faut %d · tu en as %d (sacs et banque)", m.n, ns:OwnedCount(m.id)), 1, 0.82, 0)
  local ah, vend = ns:AHPrice(m.id), ns:VendorPrice(m.id)
  if ah then ns.TrAdd(GameTooltip, "Prix vu à l'hôtel des ventes : " .. ns.MoneyText(ah), 1, 1, 1) end
  if vend then ns.TrAdd(GameTooltip, "Vendu par les marchands : " .. ns.MoneyText(vend), 1, 1, 1) end
  ns.TrAdd(GameTooltip, ns:IsAHOpen() and "Clic : le chercher à l'hôtel des ventes"
    or "Clic, avec l'hôtel des ventes ouvert : l'y chercher", 0.5, 0.5, 0.5)
  ns.TrAdd(GameTooltip, "Maj + clic : lien dans la discussion", 0.5, 0.5, 0.5)
  GameTooltip:Show()
end
local function matOnLeave(self) self.hl:Hide(); GameTooltip:Hide() end
local function matOnClick(self)
  local m = self.mat
  if not m then return end
  if (IsModifiedClick and IsModifiedClick("CHATLINK")) or (IsShiftKeyDown and IsShiftKeyDown()) then
    ns.ShareItem(m.id)
    return
  end
  ns:SearchAH(m.id)
end
local function matRow(p, i)
  local r = p.matRows[i]
  if r then return r end
  r = CreateFrame("Button", nil, p)
  r:SetHeight(MAT_H)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetTexture(WHITE); r.hl:SetAllPoints(r); r.hl:SetVertexColor(1, 1, 1, 0.07); r.hl:Hide()
  r.ib = r:CreateTexture(nil, "ARTWORK", nil, 1); r.ib:SetTexture(WHITE); r.ib:SetSize(18, 18); r.ib:SetPoint("LEFT", r, "LEFT", 4, 0)
  r.ic = r:CreateTexture(nil, "ARTWORK", nil, 2); r.ic:SetSize(16, 16); r.ic:SetPoint("CENTER", r.ib, "CENTER"); r.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.count = text(r, "GameFontHighlight", 12); r.count:SetPoint("RIGHT", r, "RIGHT", -4, 0); r.count:SetJustifyH("RIGHT")
  r.name = text(r, "GameFontHighlight", 12); r.name:SetPoint("LEFT", r.ib, "RIGHT", 6, 0); r.name:SetPoint("RIGHT", r.count, "LEFT", -8, 0)
  r.name:SetWordWrap(false)
  r:SetScript("OnEnter", matOnEnter); r:SetScript("OnLeave", matOnLeave); r:SetScript("OnClick", matOnClick)
  p.matRows[i] = r
  return r
end
local function hideMats(p)
  for _, r in ipairs(p.matRows) do r:Hide(); r.mat = nil end
  p.matHead:Hide(); p.matHint:Hide(); p.matFoot:Hide()
end
-- Dessine les composants sous le texte du bloc ; renvoie la position y sous la dernière ligne montrée.
-- Jamais par-dessus les boutons du bas : le pied (prix) part d'abord, puis les dernières lignes (« … et N autres »)
local function drawMats(p, kv, y, limit)
  local s = skin()
  if limit and y - 18 - MAT_H < limit then return y end
  p.matHead:ClearAllPoints(); p.matHead:SetPoint("TOPLEFT", p, "TOPLEFT", 18, y)
  if kv.matsAll then
    p.matHead:SetText("|cff4dff66Tu as tout|r |cff9a9a9a(sacs et banque)|r")
  else
    p.matHead:SetText("|cffffd100Composants|r")
    p.matHint:ClearAllPoints(); p.matHint:SetPoint("TOPRIGHT", p, "TOPRIGHT", -18, y - 1)
    p.matHint:SetText("clic : chercher à l'HV"); p.matHint:SetTextColor(rgb(s.muted)); p.matHint:Show()
  end
  p.matHead:Show()
  y = y - 18
  local n = #kv.mats
  local fit = limit and math.floor((y - limit) / MAT_H) or n
  local shown = (fit >= n) and n or math.max(0, fit - 1)
  for i = 1, shown do
    local m = kv.mats[i]
    local r = matRow(p, i)
    r.mat = m
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", p, "TOPLEFT", 14, y); r:SetWidth(DETAIL_W - 28)
    local nm, q = itemName(m.id)
    local qc = QCOLOR[(nm ~= LOADING) and q or 1] or QCOLOR[1]
    r.ib:SetVertexColor(qc[1], qc[2], qc[3], 0.9)
    r.ic:SetTexture(itemIcon(m.id))
    r.name:SetText(m.n .. " × " .. nm); r.name:SetTextColor(rgb(s.text))
    r.count:SetText(m.have >= m.n and ("|cff4dff66✓ " .. m.have .. "|r") or string.format("|cffff6060%d / %d|r", m.have, m.n))
    r:Show()
    y = y - MAT_H
  end
  local foot
  if shown < n then
    foot = string.format("… et %d autre%s", n - shown, (n - shown) > 1 and "s" or "")
  elseif kv.matsCost then
    foot = "Il te manque pour " .. ns.MoneyText(kv.matsCost)
      .. (((kv.matsUnknown or 0) > 0) and string.format(" (prix inconnu pour %d)", kv.matsUnknown) or "")
  end
  if foot and (not limit or y - 16 >= limit) then
    p.matFoot:ClearAllPoints(); p.matFoot:SetPoint("TOPLEFT", p, "TOPLEFT", 18, y - 3)
    p.matFoot:SetText(foot); p.matFoot:SetTextColor(rgb(s.muted)); p.matFoot:Show()
    y = y - 18
  end
  return y - 4
end
ns._DrawDetailMats = drawMats

-- info : { icon, name, q, nameColor, kind, tags = { { texte, couleur } }, lines = { { libellé, valeur, couleur, mats = … } }, primary = { texte, fn }, secondary = { … } }
local function setDetail(info)
  local p, s, a = hub.detail, skin(), accent()
  local show = info ~= nil
  for _, x in ipairs({ p.icon, p.iconBorder, p.name, p.kind, p.glow }) do if show then x:Show() else x:Hide() end end
  for _, t in ipairs(p.tags) do t:Hide() end
  for _, l in ipairs(p.lines) do l.k:Hide(); l.v:Hide(); if l.sep then l.sep:Hide(); l.ib:Hide(); l.ic:Hide() end end
  hideMats(p)
  if show and info.primary then p.primary:Show() else p.primary:Hide() end
  if show and info.secondary then p.secondary:Show() else p.secondary:Hide() end
  if not show then
    p.empty:SetText(hub.detailEmpty or ""); p.empty:SetTextColor(rgb(s.muted)); p.empty:Show()
    return
  end
  p.empty:Hide()
  p.icon:SetTexture(info.icon)
  local qc = QCOLOR[info.q or 1] or QCOLOR[1]
  p.iconBorder:SetVertexColor(qc[1], qc[2], qc[3], 1)
  p.glow:SetVertexColor(qc[1], qc[2], qc[3], 0.35)
  local nc = info.nameColor or ns.QTEXT[info.q or 1] or qc
  p.name:SetText(info.name or ""); p.name:SetTextColor(nc[1], nc[2], nc[3])
  p.kind:SetText(info.kind or ""); p.kind:SetTextColor(rgb(s.muted))
  -- Étiquettes, sur une ou plusieurs lignes
  local x, y = 18, -92
  local nh, kh = p.name:GetStringHeight(), p.kind:GetStringHeight()
  if ns.isNum(nh) and ns.isNum(kh) then y = math.min(-92, -(24 + nh + 4 + kh + 12)) end
  for i, tg in ipairs(info.tags or {}) do
    local t = p.tags[i]
    if not t then t = pill(p); p.tags[i] = t end
    t:Set(tg[1], tg[2] or a, DETAIL_W - 36)
    local tw = t:GetWidth()
    tw = (ns.isNum(tw) and tw > 0) and tw or 80
    if x > 18 and x + tw > DETAIL_W - 16 then x, y = 18, y - 26 end
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", p, "TOPLEFT", x, y)
    x = x + tw + 6
  end
  y = y - ((info.tags and #info.tags > 0) and 36 or 4)
  -- Lignes « libellé : valeur »
  -- Place jusqu'aux boutons du bas : au-delà, les lignes sont coupées (jamais par-dessus les boutons)
  local ph = p:GetHeight()
  local limit = (ns.isNum(ph) and ph > 200) and -(ph - ((info.primary and 64 or 0) + (info.secondary and 44 or 0) + 16)) or nil
  for i, kv in ipairs(info.lines or {}) do
    if limit and y < limit + 14 then break end
    local l = p.lines[i]
    if not l then
      l = { k = text(p, "GameFontHighlightSmall", 11), v = text(p, "GameFontHighlight", 12) }
      l.v:SetWidth(DETAIL_W - 120); l.v:SetWordWrap(true); l.v:SetSpacing(2)
      p.lines[i] = l
    end
    -- Bloc pleine largeur : titre de section, puis contenu (avec icône éventuelle) sur toute la largeur
    local blk = kv.block
    local ix = (blk and kv.icon) and 40 or 0
    if not l.sep then
      l.sep = p:CreateTexture(nil, "ARTWORK"); l.sep:SetTexture(WHITE); l.sep:SetHeight(1)
      l.ib = p:CreateTexture(nil, "ARTWORK", nil, 1); l.ib:SetTexture(WHITE); l.ib:SetSize(34, 34)
      l.ic = p:CreateTexture(nil, "ARTWORK", nil, 2); l.ic:SetSize(30, 30); l.ic:SetPoint("CENTER", l.ib, "CENTER"); l.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    l.sep:Hide(); l.ib:Hide(); l.ic:Hide()
    if blk and i > 1 then
      l.sep:ClearAllPoints(); l.sep:SetPoint("TOPLEFT", p, "TOPLEFT", 18, y + 6); l.sep:SetPoint("TOPRIGHT", p, "TOPRIGHT", -18, y + 6)
      l.sep:SetVertexColor(1, 1, 1, 0.07); l.sep:Show()
    end
    l.k:SetText(kv[1]); l.k:SetTextColor(rgb(blk and ns._Tones().label or s.muted)); l.k:ClearAllPoints(); l.k:SetPoint("TOPLEFT", p, "TOPLEFT", 18, y - 1); l.k:Show()
    -- Coupe de l'objet précédent retirée avant d'écrire : la hauteur mesurée plus bas est celle du texte entier
    if l.v.SetMaxLines then l.v:SetMaxLines(0) end
    l.v:SetHeight(0)
    l.v:SetText(kv[2] or ""); l.v:SetTextColor(rgb(kv[3] or s.text)); l.v:ClearAllPoints()
    if blk then
      y = y - 18
      l.v:SetWidth(DETAIL_W - 36 - ix); l.v:SetPoint("TOPLEFT", p, "TOPLEFT", 18 + ix, y)
      if kv.icon then
        local qc = QCOLOR[kv.q or 1] or QCOLOR[1]
        l.ib:ClearAllPoints(); l.ib:SetPoint("TOPLEFT", p, "TOPLEFT", 18, y); l.ib:SetVertexColor(qc[1], qc[2], qc[3], 1); l.ib:Show()
        l.ic:SetTexture(kv.icon); l.ic:Show()
      end
    else
      l.v:SetWidth(DETAIL_W - 120); l.v:SetPoint("TOPLEFT", p, "TOPLEFT", 104, y)
    end
    l.v:Show()
    local hgt = l.v:GetStringHeight()
    hgt = (ns.isNum(hgt) and hgt > 0) and hgt or 14
    if blk then hgt = math.max(hgt, kv.icon and 34 or 0) + 6 end
    local cut = false
    if limit and y - hgt < limit then
      -- Coupe la valeur à la place qui reste
      local room = y - limit
      if room < 14 then l.k:Hide(); l.v:Hide(); break end
      l.v:SetHeight(room); l.v:SetMaxLines(math.max(1, math.floor(room / 14)))
      cut = true
    end
    y = y - math.max(20, hgt + 8)
    -- Composants du bloc (icône, quantité, clic → hôtel des ventes), sous son texte
    if kv.mats and not cut then y = drawMats(p, kv, y + 2, limit) end
  end
  if info.primary then p.primary.text:SetText(info.primary[1]); p.primary:SetScript("OnClick", info.primary[2]); p.primary:Restyle() end
  if info.secondary then p.secondary.text:SetText(info.secondary[1]); p.secondary:SetScript("OnClick", info.secondary[2]); p.secondary:Restyle() end
end

-- Couleur de texte d'une qualité d'objet
local function qhex(q)
  local c = ns.QTEXT[q or 1] or QCOLOR[1]
  return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255))
end
local GREY, GREEN, RED = "|cff9a9a9a", "|cff4dff66", "|cffff6060"

-- Étiquette de rang fixe pour ta spé (« Rang 16 / 82 »), colorée selon la place
local function rankTag(link)
  if not link then return nil end
  local ok, r, t, _, _, pair = pcall(ns.SlotRank, ns, link)
  if not (ok and ns.isNum(r) and ns.isNum(t) and t > 1) then return nil end
  local f = (r - 1) / (t - 1)
  local col = r == 1 and { 1, 0.82, 0.25 } or f <= 0.1 and { 0.3, 1, 0.4 } or f <= 0.35 and { 0.55, 0.85, 1 } or { 0.75, 0.75, 0.75 }
  local why = ns.BisReason and ns:BisReason(ns.GetItemID(link))
  return { (r == 1 and "★ " or "") .. string.format("Rang %d / %d", r, t) .. (pair and " (paire)" or "") .. (why and (" · " .. why) or ""), col }, r, t, pair
end

-- Qui peut fabriquer l'objet : toi, tes personnages (recettes lues), ta guilde (addon)
local function craftersOf(id)
  if not id then return {} end
  local out, seen = {}, {}
  local function add(n)
    n = tostring(n):match("^[^%-]+") or tostring(n)
    if not seen[n] then seen[n] = true; out[#out + 1] = n end
  end
  local c = ns.db and ns.db.crafts and ns.db.crafts[id]
  if c and c.by then for who in pairs(c.by) do if who == ns.charKey then add("toi") else add(ns.FirstName(who)) end end end
  if ns.GuildMembers then
    local ok, members = pcall(ns.GuildMembers, ns)
    local code = "i" .. id
    for n, m in pairs(ok and members or {}) do
      for prof, list in pairs(m.recipes or {}) do
        -- (premier tri sans recopier la liste : la plupart ne contiennent pas l'objet ; vieille liste d'un métier qu'il
        -- n'a pas : ignorée)
        local s = ns:MemberHasProf(n, m, prof) and tostring(list) or ""
        if s:find(code, 1, true) and ("," .. s .. ","):find("," .. code .. ",", 1, true) then
          -- Tes personnages vus dans la guilde : une seule fois (« toi » ou leur prénom, comme tes rerolls)
          if ns.IsMyCharName and ns:IsMyCharName(n, m.class) then
            add(ns.FirstName(n) == ns.FirstName(ns.charKey) and "toi" or ns.FirstName(n))
          else add(n) end
          break
        end
      end
    end
  end
  return out
end
ns.HubCraftersOf = craftersOf

-- Détail d'un objet (amélioration, résultat de recherche, offre de l'HV, souhait, sacs) : en sections
-- « Pour ta spé », « Comment l'obtenir », « Tu portes »
local function itemDetail(d)
  local id = d.id or (d.link and ns.GetItemID(d.link))
  local db = id and ns.DBItem(id)
  local name, q, link = itemName(id, d.link)
  link = d.link or link
  local loc = db and db.loc
  local slots = slotsOf(loc)
  local info = { icon = d.icon or itemIcon(id, link), name = name, q = q, tags = {}, lines = {} }
  local kind = {}
  local where = loc and (WEAPON_LOC_NAMES[loc] or (slots and ns.SLOT_NAMES[slots[1]]))
  if where then kind[#kind + 1] = where end
  if db and db.ilvl and db.ilvl > 0 then kind[#kind + 1] = "iLvl " .. db.ilvl end
  if db and db.req and db.req > 1 then kind[#kind + 1] = "niveau " .. db.req end
  info.kind = table.concat(kind, " · ")
  local okg, diff, pct = pcall(ns.UpgradeGain, ns, link or ("wfo:" .. tostring(id)))
  if not okg then diff, pct = nil, nil end
  local wear = db and ns:CanWear(db)
  if wear then local rt = rankTag(link or ("wfo:" .. tostring(id))); if rt then info.tags[#info.tags + 1] = rt end end
  if db then info.tags[#info.tags + 1] = { CATEGORY_NAMES[categoryOf(db)] or "Autre", accent() } end
  if db and not ns:IsOpen(db) then info.tags[#info.tags + 1] = { "Bientôt", { 1, 0.55, 0.2 } } end
  if db and ns.PvPRankRequired and ns:PvPRankRequired(db) > ns:PvPRank() then
    info.tags[#info.tags + 1] = { string.format("Rang JcJ %d requis", ns:PvPRankRequired(db)), { 1, 0.55, 0.2 } }
  end
  if db and not wear then info.tags[#info.tags + 1] = { "Pas pour toi", { 1, 0.4, 0.4 } } end
  if id and ns:HubWishlist()[id] then info.tags[#info.tags + 1] = { "Liste de souhaits", accent() } end

  -- Pour ta spé
  if ns.isNum(pct) or ns.isNum(diff) then
    local t
    if ns.isNum(pct) and pct > 0.05 then t = GREEN .. string.format("+%.0f %% par rapport à ce que tu portes", pct) .. "|r"
    elseif ns.isNum(pct) and pct < -0.05 then t = RED .. string.format("%.0f %% par rapport à ce que tu portes", pct) .. "|r"
    else t = GREY .. "Équivalent à ce que tu portes|r" end
    if ns.isNum(diff) then t = t .. "\n" .. GREY .. string.format("%+.1f points de score", diff) .. "|r" end
    if db and db.stats and db.stats.INT and ns.ManaFactor then
      local f, n, pm = ns:ManaFactor()
      if n and n >= 5 and f < 0.999 then
        t = t .. "\n" .. GREY .. string.format("Intelligence comptée à %.0f %% (%d combats, %.0f %% finis sous 20 %% de mana)", f * 100, n, (pm or 0) * 100) .. "|r"
      end
    end
    local why = id and ns.UpgradeContext and ns:UpgradeContext(id)
    if why and ns.isNum(pct) and pct > 0.05 then t = t .. "\n|cffffd100" .. why .. "|r" end
    info.lines[#info.lines + 1] = { "Pour ta spé", t, block = true }
  end

  -- Comment l'obtenir : source, conditions, HV, fabrication
  local how = { db and ns:SourceText(db) or (d.sub or "Source inconnue") }
  local rq = id and ns.RepRequirement and ns:RepRequirement(id)
  if rq and not tostring(how[1]):find(rq.name, 1, true) then
    how[#how + 1] = (rq.ok and GREEN .. "✓ " or RED .. "✗ ") .. "Réputation " .. rq.name .. " : " .. rq.needText
      .. (rq.curText and (" (tu es " .. rq.curText .. ")") or "") .. "|r"
  end
  if id and C_TooltipInfo and C_TooltipInfo.GetItemByID then
    local okT, tip = pcall(C_TooltipInfo.GetItemByID, id)
    if okT and type(tip) == "table" and type(tip.lines) == "table" then
      local seen = {}
      for _, l in ipairs(tip.lines) do
        local t = ns.isStr(l.leftText) and l.leftText or ""
        if (t:find("^Requi") or t:find("^Nécessite") or t:find("^Niveau %d+ requis") or t:find("^Rang ")) and not seen[t] then
          seen[t] = true
          local c = l.leftColor
          local red = type(c) == "table" and ns.isNum(c.r) and c.r > 0.9 and ns.isNum(c.g) and c.g < 0.3
          how[#how + 1] = red and (RED .. "✗ " .. t .. "|r") or (GREEN .. "✓ " .. t .. "|r")
        end
      end
    end
  end
  local price = id and ns.AHPrice and ns:AHPrice(id)
  if price then how[#how + 1] = "Hôtel des ventes : " .. ns.MoneyText(price) end
  if id and ns.CraftTooltipLines then
    local okC, cl = pcall(ns.CraftTooltipLines, ns, id)
    if okC and cl then
      for _, x in ipairs(cl) do how[#how + 1] = GREY .. tostring(x[1]) .. " :|r " .. tostring(x[2]) end
      if cl.note then how[#how + 1] = GREY .. cl.note .. "|r" end
    end
  end
  local who = craftersOf(id)
  if #who > 0 then
    local g = {}
    for i = 1, math.min(#who, 4) do g[i] = who[i] end
    how[#how + 1] = GREEN .. "Peut le fabriquer : " .. table.concat(g, ", ") .. (#who > 4 and (" +" .. (#who - 4)) or "") .. "|r"
  end
  info.lines[#info.lines + 1] = { "Comment l'obtenir", table.concat(how, "\n"), block = true }
  -- Récompense de quête : la suite qui y mène (✓ faite, ► dans ton journal), et un repère chez qui donne la prochaine
  local srcT, _, srcQ = ns.ParseSource(db and db.src)
  local okQ, chain = false, nil
  if srcT == "q" and ns.QuestChain then okQ, chain = pcall(ns.QuestChain, ns, srcQ) end
  if okQ and chain and #chain.steps > 1 then
    local t, n = {}, #chain.steps
    for i, st in ipairs(chain.steps) do
      if n <= 8 or i <= 2 or i > n - 5 then
        t[#t + 1] = (st.state == "done" and (GREEN .. "✓ ") or (st.state == "log" and "|cffffd100► ") or (st.id == chain.next and "|cffffffff• ") or (GREY .. "· "))
          .. tostring(st.name) .. "|r"
      elseif i == 3 then t[#t + 1] = GREY .. "…|r" end
    end
    info.lines[#info.lines + 1] = { string.format(ns.FrEn("Suite de quêtes · %d étapes", "Quest chain · %d steps"), n), table.concat(t, "\n"), block = true }
  end
  local giver = okQ and chain and chain.giver

  -- Tu portes : pièce actuelle avec son icône et son rang
  if slots then
    for _, sl in ipairs(slots) do
      local l = ns:Equipped().links[sl]
      if l then
        local cid = ns.GetItemID(l)
        local cn, cq = itemName(cid, l)
        local il = ns.GetItemLevel(l)
        local _, r, t, pr = rankTag(l)
        local sub = {}
        if il then sub[#sub + 1] = "iLvl " .. il end
        if r then sub[#sub + 1] = string.format("rang %d / %d", r, t) .. (pr and " (meilleure paire)" or "") end
        info.lines[#info.lines + 1] = { "Tu portes", qhex(cq) .. cn .. "|r" .. (#sub > 0 and ("\n" .. GREY .. table.concat(sub, " · ") .. "|r") or ""),
          block = true, icon = itemIcon(cid, l), q = cq }
      end
    end
    local any = false
    for _, sl in ipairs(slots) do if ns:Equipped().links[sl] then any = true end end
    if not any then info.lines[#info.lines + 1] = { "Tu portes", GREY .. "Rien à cet emplacement|r", block = true } end
  end
  if id then
    local pk = ns:PlanForKey()
    info.primary = { ns:HubWishlist()[id] and (pk and "Retirer de sa liste de souhaits" or "Retirer de ma liste de souhaits")
      or (pk and "Ajouter à sa liste de souhaits" or "Ajouter à ma liste de souhaits"), function() ns:ToggleWish(id, pk) end }
  end
  if giver and giver.map then
    -- (la suite n'est pas finie : le repère est plus utile que le lien dans le chat)
    info.secondary = { ns.FrEn("Repère : ", "Pin: ") .. tostring(giver.name), function() ns.GoTo(giver.map, giver.x, giver.y, giver.name, true) end }
  elseif link or id then info.secondary = { "Lien dans le chat", function() ns.ShareItem(id, link) end } end
  return info
end

---------------------------------------------------------------------------
-- Lignes des listes (réutilisées)
---------------------------------------------------------------------------
local showDetail -- (définie plus bas : elle dépend de la vue armurerie)

local function rowKey(d) return d and (d.key or (d.id and ("i" .. d.id)) or d.link or d.title) end

-- Thème « Officiel » (20/12/2026, capture de la fiche Personnage : « exactement cela, tout le contenu et présentation
-- compris ») : les lignes sur la bande du jeu (UI-Character-Info-Line-Bounce, plus marquée une ligne sur deux comme les
-- caractéristiques), éclairée au survol ; les titres de section dans le bandeau du jeu (UI-Character-Info-Title, titre
-- blanc centré, comme « Général » et « Armes »). Dessin absent du jeu : la ligne de l'addon.
function ns._OffBand(r, on)
  local b = rawget(r, "band")
  if on and b == nil then
    b = r:CreateTexture(nil, "BACKGROUND", nil, 1)
    if ns.GameArt(b, "UI-Character-Info-Line-Bounce") then
      b:SetAllPoints(r)
      local h = r:CreateTexture(nil, "BACKGROUND", nil, 2)
      ns.GameArt(h, "UI-Character-Info-Line-Bounce"); h:SetAllPoints(r); h:SetBlendMode("ADD"); h:SetAlpha(0.35); h:Hide()
      r.bandHi = h
    else b = false end
    r.band = b
  end
  local use = (on and b) and true or false
  if b then b:SetShown(use); if not use then r.bandHi:Hide() end end
  return use
end
function ns._OffHead(r, on)
  local rb = rawget(r, "ribbon")
  if on and rb == nil then
    rb = r:CreateTexture(nil, "BACKGROUND", nil, 1)
    if not ns.GameArt(rb, "UI-Character-Info-Title") then rb = false end
    r.ribbon = rb
  end
  local use = (on and rb) and true or false
  if rb then rb:SetShown(use) end
  r.head:ClearAllPoints()
  if not use then r.head:SetPoint("BOTTOMLEFT", 10, 8); return false end
  r.headBg:SetShown(false); r.gem:Hide(); r.sep:Hide()
  local tw = r.head:GetStringWidth()
  tw = (ns.isNum(tw) and tw > 0) and tw or 120
  -- (21/12/2026 : bandeau sur toute la largeur de la liste, le nom à gauche en doré, au lieu d'une petite étiquette centrée)
  rb:ClearAllPoints(); rb:SetPoint("BOTTOMLEFT", 0, 0); rb:SetPoint("BOTTOMRIGHT", 0, 0); rb:SetHeight(HEAD_ROW_H + 2)
  r.head:SetPoint("LEFT", rb, "LEFT", 18, 1); r.head:SetTextColor(1, 0.82, 0)
  return true
end
local function paintRow(r)
  local s, a = skin(), accent()
  if r.isHead then r.bg:SetShown(false); r.sel:Hide(); ns._OffBand(r, false); return end
  local sel = r.data and hub.selKey and rowKey(r.data) == hub.selKey
  if ns._OffBand(r, ns._Off.on) then
    r.bg:SetShown(false)
    r.band:SetAlpha((r.at or 1) % 2 == 1 and 0.95 or 0.5)
    r.bandHi:SetShown((sel or r.hover) and true or false)
    r.sel:SetVertexColor(1, 0.82, 0); r.sel:SetShown(sel and true or false)
    return
  end
  -- Plaque seulement sous la ligne choisie ou survolée
  local t = ns._Tones()
  r.bg:SetColor(rgb(sel and s.hover or t.row)); r.bg:SetShown((sel or r.hover) and true or false)
  r.sel:SetVertexColor(rgb(a))
  if sel then r.sel:Show() else r.sel:Hide() end
end

-- Infobulle d'une ligne de liste : à côté du pointeur (et non au bout de la ligne, loin de la souris), sous la
-- ligne si elle est dans le haut de l'écran, au-dessus sinon.
-- « ANCHOR_PRESERVE » : le jeu ne déplace jamais une infobulle ainsi ancrée. Avec « ANCHOR_NONE », quand ses
-- infobulles de comparaison ne tenaient pas à côté (anneaux, bijoux : deux pièces portées), il la faisait glisser
-- en la ré-ancrant « sans ancre » : elle perdait sa place et disparaissait (GameTooltip_AnchorComparisonTooltips).
local function tipNearCursor(owner)
  GameTooltip:SetOwner(owner, "ANCHOR_PRESERVE")
  GameTooltip:ClearAllPoints()
  local sc = owner:GetEffectiveScale() or 1
  if sc <= 0 then sc = 1 end
  local tsc = GameTooltip:GetEffectiveScale() or 1
  if tsc <= 0 then tsc = 1 end
  local cx = (GetCursorPosition()) / sc
  local x = math.max(0, cx - (owner:GetLeft() or 0) + 20) * sc / tsc
  local _, cy = owner:GetCenter()
  local screenH = ((UIParent and UIParent:GetHeight()) or 0) * ((UIParent and UIParent:GetEffectiveScale()) or 1) / sc
  if (cy or 0) > screenH / 2 then
    GameTooltip:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", x, -2)
  else
    GameTooltip:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", x, 2)
  end
end
ns._TipNearCursor = tipNearCursor

-- Ta pièce portée, montrée dans une liste : son emplacement. Une ligne d'objet du jeu (sans lien) vaut ta pièce de
-- même numéro ; un lien précis (suffixe, enchantement) doit être exactement le tien ; jamais la pièce d'un membre.
local function ownSlot(d)
  if d.hyper or not (d.id or d.link) then return nil end
  local ok, e = pcall(ns.Equipped, ns)
  if not ok or type(e) ~= "table" or type(e.links) ~= "table" then return nil end
  for slot, l in pairs(e.links) do
    if (d.link and l == d.link) or (not d.link and ns.GetItemID(l) == d.id) then return slot end
  end
end

local function rowOnEnter(self)
  self.hover = true; paintRow(self)
  local d = self.data
  -- Titre de section avec une action (clic droit) : son aide
  if d and self.isHead and (d.headTip or d.foldMark) then
    tipNearCursor(self)
    GameTooltip:SetText(d.header, 1, 0.82, 0)
    if d.headTip then GameTooltip:AddLine(d.headTip, 0.6, 0.6, 0.6, true) end
    if d.foldMark then GameTooltip:AddLine(ns.Tr(d.foldMark == "+" and "Clic : déplier la section" or "Clic : replier la section"), 0.6, 0.6, 0.6, true) end
    GameTooltip:Show()
    return
  end
  if not d or self.isHead then return end
  -- Objet (ou sort) : sa description et la comparaison seulement au survol de son icône ; le reste de la ligne
  -- est juste surligné
  if (d.link or d.hyper or d.spellID or d.id) and not self.onIcon then return end
  tipNearCursor(self)
  -- Ta pièce portée : infobulle de l'objet porté, que le jeu ne compare pas avec… elle-même (avec un simple lien,
  -- la même pièce s'affichait deux fois)
  local slot, own = ownSlot(d), false
  if slot and GameTooltip.SetInventoryItem then
    local ok, has = pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", slot)
    own = ok and has and true or false
  end
  -- « hyper » : objet avec son enchantement (« item:ID:ENCH »), pour la fiche d'un membre de la guilde
  if own then -- déjà fait
  elseif d.link then GameTooltip:SetHyperlink(d.link)
  elseif d.hyper then GameTooltip:SetHyperlink(d.hyper)
  elseif d.spellID then GameTooltip:SetSpellByID(d.spellID)
  elseif d.id then GameTooltip:SetHyperlink("item:" .. d.id)
  elseif d.tip then ns.TrAdd(GameTooltip, d.tip, 1, 1, 1, true) end
  local extra = type(d.extraTip) == "function" and d.extraTip() or d.extraTip
  if extra then ns.TrAdd(GameTooltip, extra, 0.6, 0.8, 1, true) end
  -- (lignes calculées au survol si la page les donne sous forme de fonction)
  local lines = type(d.tipLines) == "function" and d.tipLines() or d.tipLines
  for _, l in ipairs(lines or {}) do ns.TrAdd(GameTooltip, l, 1, 1, 1, true) end
  if d.id and not d.noWish then
    ns.TrAdd(GameTooltip, (hub.detailOn and "Clic : détail · " or "") .. "clic droit : liste de souhaits", 0.5, 0.5, 0.5)
    ns.TrAdd(GameTooltip, "Maj + clic : lien · Ctrl + clic : essayer · Alt + clic : liens web", 0.5, 0.5, 0.5)
  end
  GameTooltip:Show()
  -- Ta pièce : pas de comparaison, sauf si tu la demandes (Maj)
  local shop = GameTooltip.shoppingTooltips
  if slot and type(shop) == "table" and not (IsModifiedClick and IsModifiedClick("COMPAREITEMS")) then
    for _, t in ipairs(shop) do pcall(t.Hide, t) end
  end
end
local function rowOnLeave(self)
  self.hover = false; paintRow(self)
  GameTooltip:Hide()
end
local function rowOnClick(self, button)
  local d = self.data
  if d and self.isHead and button == "RightButton" and d.onRightClick then d.onRightClick() return end
  if d and self.isHead and button ~= "RightButton" and d.onClick then d.onClick() return end
  if not d or self.isHead then return end
  if button == "RightButton" and d.onRightClick then d.onRightClick() return end
  if button == "RightButton" and d.id and not d.noWish then ns:ToggleWish(d.id, ns:PlanForKey()) return end
  -- Ctrl + clic : essayer l'objet sur ton personnage (cabine d'essayage du jeu), comme partout dans le jeu
  if IsControlKeyDown and IsControlKeyDown() and (d.id or d.link) then
    local _, _, link = itemName(d.id, d.link)
    link = d.link or link or ("item:" .. tostring(d.id))
    local ok = false
    if DressUpItemLink then ok = pcall(DressUpItemLink, link) end
    if not ok and DressUpLink then pcall(DressUpLink, link) end
    -- La cabine d'essayage passe devant cette fenêtre (sinon elle s'ouvre derrière)
    local dr = _G.DressUpFrame
    if dr and dr.IsShown and dr:IsShown() then pcall(dr.SetFrameStrata, dr, "DIALOG"); pcall(dr.Raise, dr) end
    return
  end
  -- Alt + clic : liens Wowhead et JudgeHype à copier
  if IsAltKeyDown and IsAltKeyDown() and (d.id or d.link) then
    ns:ShowItemLinks(d.id or ns.GetItemID(d.link))
    return
  end
  -- Maj + clic sur un sort (Sorts à apprendre) : son lien dans la discussion
  if IsShiftKeyDown and IsShiftKeyDown() and d.spellID and not (d.link or d.id) then
    local ok, link = pcall(function() return C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(d.spellID) end)
    if ok and ns.isStr(link) then linkInChat(link) end
    return
  end
  if IsShiftKeyDown and IsShiftKeyDown() and (d.link or d.id) then
    ns.ShareItem(d.id, d.link)
    return
  end
  if d.onClick then d.onClick() return end
  if hub.detailOn and (d.id or d.link) then
    local relayout = not hub.detailShown
    hub.selKey, hub.selData = rowKey(d), d
    if relayout then ns:ShowHub(hub.page) return end
    showDetail(d)
    for _, r in ipairs(hub.rows) do if r:IsShown() then paintRow(r) end end
  end
end

local function makeRow(parent)
  local r = CreateFrame("Button", nil, parent)
  r:SetHeight(ROW_H - 2)
  r.hover, r.isHead, r.data, r.at = false, false, false, false -- (at : sa place dans la liste affichée)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.bg = roundRect(r, "BACKGROUND", 0, 6); r.bg:SetShown(false)
  r.sep = r:CreateTexture(nil, "BACKGROUND", nil, 1); r.sep:SetTexture(WHITE); r.sep:SetHeight(1)
  r.sep:SetPoint("BOTTOMLEFT", 8, -1); r.sep:SetPoint("BOTTOMRIGHT", -8, -1)
  -- Illustration à droite de la ligne (d.art : écran de chargement d'un champ de bataille…), qui s'efface vers la gauche
  r.artBg = r:CreateTexture(nil, "BACKGROUND", nil, 2); r.artBg:Hide()
  r.sel = r:CreateTexture(nil, "ARTWORK", nil, 2); r.sel:SetTexture(WHITE); r.sel:SetWidth(3)
  r.sel:SetPoint("TOPLEFT", 0, -7); r.sel:SetPoint("BOTTOMLEFT", 0, 7); r.sel:Hide()
  r.iconBorder = r:CreateTexture(nil, "ARTWORK", nil, 0); r.iconBorder:SetTexture(WHITE); r.iconBorder:SetSize(34, 34); r.iconBorder:SetPoint("LEFT", 10, 0)
  r.icon = r:CreateTexture(nil, "ARTWORK", nil, 1); r.icon:SetSize(32, 32); r.icon:SetPoint("CENTER", r.iconBorder, "CENTER"); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- Icône survolée : infobulle de l'objet (rowOnEnter) ; ses clics sont ceux de la ligne
  r.onIcon = false
  r.iconHit = CreateFrame("Button", nil, r)
  r.iconHit:SetAllPoints(r.iconBorder)
  r.iconHit:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.iconHit:SetScript("OnEnter", function() r.onIcon = true; rowOnEnter(r) end)
  r.iconHit:SetScript("OnLeave", function() r.onIcon = false; rowOnLeave(r) end)
  r.iconHit:SetScript("OnClick", function(_, button) rowOnClick(r, button) end)
  r.name = text(r, "GameFontNormal", 14, "medium"); r.name:SetWordWrap(false)
  r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetWordWrap(false)
  r.sub:SetPoint("BOTTOMLEFT", r.iconBorder, "BOTTOMRIGHT", 12, 1); r.sub:SetPoint("RIGHT", r, "RIGHT", -140, 0)
  r.right = text(r, "GameFontHighlight", 14, "bold"); r.right:SetPoint("TOPRIGHT", -12, -5); r.right:SetJustifyH("RIGHT")
  r.right2 = text(r, "GameFontHighlightSmall", 11); r.right2:SetPoint("BOTTOMRIGHT", -14, 6); r.right2:SetJustifyH("RIGHT")
  r.bar = r:CreateTexture(nil, "BORDER"); r.bar:SetTexture(WHITE); r.bar:SetHeight(2)
  r.bar:SetPoint("BOTTOMLEFT", r.iconBorder, "BOTTOMRIGHT", 10, -4)
  r.star = r:CreateTexture(nil, "OVERLAY"); r.star:SetTexture(MEDIA .. "circle"); r.star:SetSize(9, 9)
  r.star:SetPoint("TOPLEFT", r.iconBorder, "TOPLEFT", -3, 3); r.star:Hide()
  -- Signe juste après le nom (« mark » : ex. logo de l'addon à côté d'un membre qui l'a)
  r.mark = r:CreateTexture(nil, "OVERLAY"); r.mark:SetSize(14, 14); r.mark:Hide()
  -- Deuxième signe, juste après (« mark2 » : ex. addon à mettre à jour)
  r.mark2 = r:CreateTexture(nil, "OVERLAY"); r.mark2:SetSize(14, 14); r.mark2:Hide()
  -- Pastille « en ligne » : point vert cerclé de sombre, en bas à droite de l'icône
  r.dotRing = r:CreateTexture(nil, "OVERLAY", nil, 1); r.dotRing:SetTexture("Interface\\COMMON\\Indicator-Gray"); r.dotRing:SetSize(16, 16)
  r.dotRing:SetPoint("CENTER", r.iconBorder, "BOTTOMRIGHT", -2, 2); r.dotRing:SetVertexColor(0, 0, 0, 0.9); r.dotRing:Hide()
  r.dot = r:CreateTexture(nil, "OVERLAY", nil, 2); r.dot:SetTexture("Interface\\COMMON\\Indicator-Green"); r.dot:SetSize(13, 13)
  r.dot:SetPoint("CENTER", r.dotRing, "CENTER"); r.dot:Hide()
  -- Titre de section : losange et nom de la couleur du thème, sur une lueur qui s'efface vers la droite
  r.headBg = fade(r, "BACKGROUND", 0, "right"); r.headBg:SetPoint("TOPLEFT", 2, -3); r.headBg:SetPoint("BOTTOMRIGHT", r, "BOTTOM", 60, 0); r.headBg:Hide()
  r.gem = r:CreateTexture(nil, "ARTWORK"); r.gem:SetTexture(MEDIA .. "losange"); r.gem:SetSize(9, 9); r.gem:SetPoint("BOTTOMLEFT", 9, 8); r.gem:Hide()
  r.head = text(r, "GameFontNormal", 15, "bold"); r.head:SetPoint("BOTTOMLEFT", 10, 8)
  r.headCount = text(r, "GameFontHighlightSmall", 11, "medium"); r.headCount:SetPoint("BOTTOMRIGHT", -10, 7); r.headCount:SetJustifyH("RIGHT")
  -- Interrupteur (réglages seulement : dessiné au premier usage, voir setSwitch)
  local sw = CreateFrame("Frame", nil, r)
  sw:SetSize(38, 20); sw:SetPoint("RIGHT", -12, 0)
  sw.track, sw.knob = false, false
  sw:Hide()
  r.switch = sw
  r:SetScript("OnEnter", rowOnEnter)
  r:SetScript("OnLeave", rowOnLeave)
  r:SetScript("OnClick", rowOnClick)
  return r
end

local function setSwitch(sw, on)
  if sw.track == false then
    sw.track = roundRect(sw, "ARTWORK", 0, 10)
    sw.knob = sw:CreateTexture(nil, "ARTWORK", nil, 3); sw.knob:SetTexture(MEDIA .. "circle"); sw.knob:SetSize(14, 14)
  end
  local s, a = skin(), accent()
  if on then sw.track:SetColor(rgb(a)) else sw.track:SetColor(rgb(s.border)) end
  sw.knob:ClearAllPoints()
  if on then sw.knob:SetPoint("RIGHT", sw, "RIGHT", -3, 0); sw.knob:SetVertexColor(1, 1, 1)
  else sw.knob:SetPoint("LEFT", sw, "LEFT", 3, 0); sw.knob:SetVertexColor(0.72, 0.75, 0.82) end
  sw:Show()
end

-- Colonnes d'un tableau (ex. temps de recharge : une par fabrication), à droite de la ligne, de même largeur ;
-- sur une ligne de titre, leurs intitulés. cols = { { text, color, pill, icon } ou "texte", … } : « pill » = pastille
-- de couleur derrière le texte (ex. « Prêt »), « icon » = petite icône devant (titres). Rend la place prise.
local function setCols(r, cols, w, head)
  if type(r.colFS) ~= "table" then r.colFS, r.colCell = {}, {} end
  local n = type(cols) == "table" and #cols or 0
  local cw = n > 0 and math.floor(math.min(170, (w * 0.6) / n)) or 0
  for i = 1, math.max(n, #r.colFS) do
    local fs, cell = r.colFS[i], r.colCell[i]
    if i <= n then
      if not fs then
        cell = CreateFrame("Frame", nil, r); cell:SetSize(80, 22)
        cell.pill = roundRect(cell, "BACKGROUND", 2, 8)
        cell.icon = cell:CreateTexture(nil, "ARTWORK"); cell.icon:SetSize(14, 14); cell.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        fs = text(cell, "GameFontHighlight", 12, "medium"); fs:SetWordWrap(false); fs:SetPoint("CENTER")
        r.colFS[i], r.colCell[i] = fs, cell
      end
      local kind, size = head and "bold" or "medium", head and 11 or 12
      if not allTexts[fs] or allTexts[fs][1] ~= kind or allTexts[fs][2] ~= size then setFont(fs, kind, size); allTexts[fs] = { kind, size } end
      fs:SetJustifyH("CENTER")
      cell:ClearAllPoints()
      local x = -12 - (n - i) * cw - math.floor(cw / 2)
      if head then cell:SetPoint("BOTTOM", r, "BOTTOMRIGHT", x, 3) else cell:SetPoint("CENTER", r, "RIGHT", x, 0) end
      cell:SetSize(cw - 10, 22)
      fs:SetWidth(cw - 16)
      local c = cols[i]
      local t = type(c) == "table" and (c.text or "") or tostring(c or "")
      fs:SetText(t)
      local col = type(c) == "table" and c.color
      if col then fs:SetTextColor(col[1], col[2], col[3]) elseif head then fs:SetTextColor(rgb(skin().muted)) else fs:SetTextColor(rgb(skin().text)) end
      -- Pastille : juste la largeur du texte, centrée dans la case
      local pill = type(c) == "table" and c.pill
      if pill and t ~= "" then
        local sw = fs:GetStringWidth()
        sw = (ns.isNum(sw) and sw > 0) and sw or 36
        local pw = math.min(cw - 10, math.floor(sw + 22))
        cell:SetWidth(pw)
        cell.pill:SetColor(pill[1], pill[2], pill[3], pill[4] or 0.16); cell.pill:SetShown(true)
      else
        cell.pill:SetShown(false)
      end
      local icon = type(c) == "table" and c.icon
      if icon then
        local sw = fs:GetStringWidth()
        sw = (ns.isNum(sw) and sw > 0) and math.min(sw, cw - 16) or 60
        cell.icon:SetTexture(icon); cell.icon:ClearAllPoints()
        cell.icon:SetPoint("RIGHT", cell, "CENTER", -math.floor(sw / 2) - 5, 0); cell.icon:Show()
      else
        cell.icon:Hide()
      end
      cell:Show(); fs:Show()
    elseif fs then
      fs:Hide(); if cell then cell:Hide() end
    end
  end
  return n > 0 and (12 + n * cw) or nil
end

-- data : { id, link, icon, title, quality, sub, right, rightColor, right2, pct, onClick, tip, toggle, cols }
-- ou { header, count, cols }
local function fillRow(r, d)
  r.data = d
  local rw = r:GetWidth()
  rw = (ns.isNum(rw) and rw > 0) and rw or (BODY_W - 20)
  -- Retrait des lignes enfants (listes dépliantes) : l'icône et les textes se décalent
  r.iconBorder:ClearAllPoints(); r.iconBorder:SetPoint("LEFT", 10 + (d.indent or 0), 0)
  if r.dot then r.dot:SetShown(d.online and true or false); r.dotRing:SetShown(d.online and true or false); r.icon:SetDesaturated(d.offline and true or false); r.icon:SetAlpha(d.offline and 0.55 or 1) end
  -- Nom d'objet pas encore chargé par le jeu : recalculé à chaque affichage (arrive quelques instants après)
  if d.titleItem then d.title = (d.titlePrefix or "") .. ns:ItemLinkOrName(d.titleItem) end
  local s = skin()
  local isHead = d.header ~= nil
  r.isHead = isHead
  for _, x in ipairs({ r.icon, r.iconBorder, r.iconHit, r.name, r.sub, r.right, r.right2 }) do if isHead then x:Hide() else x:Show() end end
  r.sep:SetVertexColor(rgb(s.border, isHead and 1 or 0.5))
  -- (21/12/2026 : un titre blanc et un filet ; entre deux lignes, un filet plus pâle, sans plaque : l'œil suit la liste)
  r.headBg:SetShown(false); r.gem:SetShown(false); r.sep:SetShown(true)
  if d.art and not isHead then
    local w, h = math.floor(rw * 0.6), ROW_H - 4
    local g = d.artFmt or { 0.02, 0.98, 0, 1, 1.28 } -- (écran de chargement classique : 4:3)
    local l, rr, t, b, A = g[1], g[2], g[3], g[4], g[5]
    local vh = (b - t) * A / (w / h)
    local top = math.max(t, math.min(b - vh, t + (b - t) * 0.45 - vh / 2))
    r.artBg:SetTexture(d.art); r.artBg:ClearAllPoints()
    r.artBg:SetPoint("TOPRIGHT", -1, -1); r.artBg:SetPoint("BOTTOMRIGHT", -1, 1); r.artBg:SetWidth(w)
    pcall(r.artBg.SetTexCoord, r.artBg, l, rr, top, top + vh)
    if CreateColor then pcall(r.artBg.SetGradient, r.artBg, "HORIZONTAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.55)) else r.artBg:SetAlpha(0.4) end
    r.artBg:Show()
  else r.artBg:Hide() end
  if isHead then
    r.head:SetText(d.foldMark and (d.foldMark .. " " .. d.header) or d.header); r.head:SetTextColor(rgb(s.text)); r.head:Show()
    r.headCount:SetText(d.count and tostring(d.count) or ""); r.headCount:SetTextColor(rgb(s.muted)); r.headCount:Show()
    -- Titres de colonnes : le nombre passe juste après le titre de la section
    local colsW = setCols(r, d.cols, rw, true)
    r.headCount:ClearAllPoints()
    if ns._OffHead(r, ns._Off.on) then
      r.headCount:SetPoint("LEFT", r.ribbon, "RIGHT", 8, 0)
    elseif colsW then r.headCount:SetPoint("LEFT", r.head, "RIGHT", 8, 0) else r.headCount:SetPoint("BOTTOMLEFT", r.head, "BOTTOMRIGHT", 8, 1) end
    r.bar:Hide(); r.star:Hide(); r.switch:Hide(); if r.mark then r.mark:Hide() end; if r.mark2 then r.mark2:Hide() end
    r:EnableMouse(d.onRightClick ~= nil or d.onClick ~= nil)
    paintRow(r)
    r:Show()
    return
  end
  r.head:Hide(); r.headCount:Hide()
  if rawget(r, "ribbon") then r.ribbon:Hide() end
  r:EnableMouse(true)
  local name, q
  if d.title then name, q = d.title, d.quality or 1 else name, q = itemName(d.id, d.link) end
  -- badge : insigne d'un rang JcJ (dessin du jeu, sans rognage)
  if d.badge then ns.PvPBadge(r.icon, d.badge, d.horde)
  else r.icon:SetTexture(d.icon or itemIcon(d.id, d.link)); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
  -- (nom de joueur : jamais traduit mot à mot, « Lune » reste « Lune » en anglais ; audit du 19/12/2026)
  if d.rawTitle then ns.SetShownText(r.name, name or "") else r.name:SetText(name or "") end
  local c = d.titleColor or ns.QTEXT[q or 1] or QCOLOR[1]
  r.name:SetTextColor(c[1], c[2], c[3])
  local plain = d.title and not d.id
  local qc = plain and s.border or (QCOLOR[q or 1] or QCOLOR[1])
  r.iconBorder:SetVertexColor(qc[1], qc[2], qc[3], 1)
  local sub = ns.ReadableText(ns.CapFirst(d.sub or ""))
  r.sub:SetText(sub); r.sub:SetTextColor(rgb(s.muted))
  -- Sans sous-titre, le nom est centré verticalement
  r.name:ClearAllPoints()
  if sub == "" then r.name:SetPoint("LEFT", r.iconBorder, "RIGHT", 12, 0) else r.name:SetPoint("TOPLEFT", r.iconBorder, "TOPRIGHT", 12, -1) end
  if d.toggle ~= nil then
    r.right:SetText(""); r.right2:SetText("")
    setSwitch(r.switch, d.toggle)
  else
    r.switch:Hide()
    r.right:SetText(d.right or "")
    if d.rightColor == "accent" then r.right:SetTextColor(rgb(accent()))
    elseif d.rightColor then r.right:SetTextColor(unpack(d.rightColor)) else r.right:SetTextColor(rgb(s.text)) end
    r.right2:SetText(ns.CapFirst((type(d.right2) == "function" and d.right2() or d.right2) or ""))
    -- Deuxième valeur mise en avant (ex. : grade de guilde) : texte clair et plus gras au lieu du gris
    local kind2 = d.right2Strong and "medium" or "regular"
    if allTexts[r.right2] and allTexts[r.right2][1] ~= kind2 then setFont(r.right2, kind2, 12); allTexts[r.right2] = { kind2, 12 } end
    r.right2:SetTextColor(rgb(d.right2Strong and s.text or s.muted))
    r.right:ClearAllPoints()
    if (r.right2:GetText() or "") == "" then r.right:SetPoint("RIGHT", -14, 0) else r.right:SetPoint("TOPRIGHT", r, "RIGHT", -14, 16) end
  end
  local w = r:GetWidth()
  w = (ns.isNum(w) and w > 0) and w or (BODY_W - 20)
  -- Le nom va jusqu'à la valeur de droite de sa ligne, la ligne du dessous jusqu'à la sienne : la place réservée
  -- est la largeur réelle de ces valeurs (140 px fixes coupaient les noms longs à côté d'un simple « 4 / 8 »)
  local function inset(fs)
    if d.toggle ~= nil then return 70 end
    local t = fs:GetText()
    if not t or t == "" then return 14 end
    local tw = fs:GetStringWidth()
    if not (ns.isNum(tw) and tw > 0) then return 140 end
    return math.min(tw + 26, math.floor(w * 0.6))
  end
  r.name:SetPoint("RIGHT", r, "RIGHT", -inset(r.right), 0)
  -- (valeur seule : centrée en hauteur, elle descend sur la deuxième ligne, qui s'arrête avant elle)
  r.sub:SetPoint("RIGHT", r, "RIGHT", -inset((r.right2:GetText() or "") == "" and r.right or r.right2), 0)
  local colsW = setCols(r, d.cols, w, false)
  if colsW then r.name:SetPoint("RIGHT", r, "RIGHT", -(colsW + 8), 0); r.sub:SetPoint("RIGHT", r, "RIGHT", -(colsW + 8), 0) end
  if r.mark then
    local nw, maxW = r.name:GetStringWidth(), r.name:GetWidth()
    nw = ns.isNum(nw) and nw or 0
    if ns.isNum(maxW) and maxW > 0 then nw = math.min(nw, maxW) end
    -- Signes à la suite du nom : logo de l'addon, puis avis éventuel
    local x = nw + 6
    for _, m in ipairs({ { r.mark, d.mark }, { r.mark2, d.mark2 } }) do
      local tex, file = m[1], m[2]
      if tex then
        if file then
          tex:SetTexture(file); tex:ClearAllPoints(); tex:SetPoint("LEFT", r.name, "LEFT", x, 0); tex:Show()
          x = x + 17
        else tex:Hide() end
      end
    end
  end
  if d.pct and d.pct > 0 and not d.id then -- (objet : son gain est déjà écrit à droite)
    r.bar:SetWidth(math.max(2, math.min(1, d.pct / 100) * math.max(10, w - 190)))
    local bc = d.barColor
    if bc then r.bar:SetVertexColor(bc[1], bc[2], bc[3], 0.75) else r.bar:SetVertexColor(0.12, 1, 0.2, 0.55) end
    r.bar:Show()
  else
    r.bar:Hide()
  end
  if d.id and ns:HubWishlist()[d.id] then r.star:SetVertexColor(rgb(accent())); r.star:Show() else r.star:Hide() end
  paintRow(r)
  r:Show()
end

---------------------------------------------------------------------------
-- Vue armurerie (page Équipement) : le personnage en 3D, ses emplacements autour
---------------------------------------------------------------------------
local ARMORY_LEFT = { 1, 2, 3, 15, 5, 4, 19, 9 }
local ARMORY_RIGHT = { 10, 6, 7, 8, 11, 12, 13, 14 }
local ARMORY_BOTTOM = { 16, 17, 18 }
local SLOT_FRAME = { [1] = "HeadSlot", [2] = "NeckSlot", [3] = "ShoulderSlot", [4] = "ShirtSlot", [5] = "ChestSlot", [6] = "WaistSlot",
  [7] = "LegsSlot", [8] = "FeetSlot", [9] = "WristSlot", [10] = "HandsSlot", [11] = "Finger0Slot", [12] = "Finger1Slot", [13] = "Trinket0Slot",
  [14] = "Trinket1Slot", [15] = "BackSlot", [16] = "MainHandSlot", [17] = "SecondaryHandSlot", [18] = "RangedSlot", [19] = "TabardSlot" }
local EXTRA_SLOT_NAMES = { [4] = "Chemise", [19] = "Tabard" }
local function slotLabel(slot) return ns.SLOT_NAMES[slot] or EXTRA_SLOT_NAMES[slot] or "" end
local function slotLink(slot) return ns:Equipped().links[slot] or (GetInventoryItemLink and GetInventoryItemLink("player", slot)) end

local function makeSlot(parent, slot, side)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(40, 40)
  b.slot = slot
  b.glow = b:CreateTexture(nil, "BACKGROUND"); b.glow:SetTexture(MEDIA .. "glow"); b.glow:SetSize(76, 76); b.glow:SetPoint("CENTER"); b.glow:Hide()
  b.border = b:CreateTexture(nil, "BORDER"); b.border:SetTexture(WHITE); b.border:SetAllPoints()
  b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("TOPLEFT", 1, -1); b.icon:SetPoint("BOTTOMRIGHT", -1, 1); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.ilvl = text(b, "GameFontHighlightSmall", 10, "bold"); b.ilvl:SetPoint("TOPRIGHT", -2, -2); b.ilvl:SetJustifyH("RIGHT")
  b.dot = b:CreateTexture(nil, "OVERLAY"); b.dot:SetTexture(MEDIA .. "circle"); b.dot:SetSize(10, 10); b.dot:SetPoint("TOPLEFT", -3, 3)
  b.dot:SetVertexColor(1, 0.25, 0.25); b.dot:Hide()
  -- Gain possible, du côté du personnage
  -- Case d'enchantement à côté de la pièce (icône de l'enchantement, « + » s'il manque), comme une armurerie
  local e = CreateFrame("Button", nil, parent.over or parent)
  e:SetSize(19, 19)
  -- Contour fin (couche du dessous, 1 px plus grande) puis fond sombre par-dessus : une case, pas un carré plein
  e.edge = e:CreateTexture(nil, "BACKGROUND", nil, 0); e.edge:SetPoint("TOPLEFT", -1, 1); e.edge:SetPoint("BOTTOMRIGHT", 1, -1); e.edge:SetTexture(WHITE)
  e.bg = e:CreateTexture(nil, "BACKGROUND", nil, 1); e.bg:SetAllPoints(); e.bg:SetTexture(WHITE); e.bg:SetVertexColor(0.06, 0.07, 0.09, 0.95)
  e.icon = e:CreateTexture(nil, "ARTWORK"); e.icon:SetAllPoints(); e.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  e.plus = text(e, "GameFontHighlight", 11, "bold"); e.plus:SetPoint("CENTER", 0, 1); e.plus:SetText("+")
  if side == "left" then e:SetPoint("LEFT", b, "RIGHT", 5, 0)
  elseif side == "right" then e:SetPoint("RIGHT", b, "LEFT", -5, 0)
  else e:SetPoint("BOTTOM", b, "TOP", 0, 5) end
  e:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ns.TrAdd(GameTooltip, self.title or "", 1, 1, 1)
    if self.sub then ns.TrAdd(GameTooltip, self.sub, 0.7, 0.7, 0.7, true) end
    ns.TrAdd(GameTooltip, "Clic : détail de l'emplacement · clic droit : tous les enchantements", 0.5, 0.5, 0.5)
    GameTooltip:Show()
  end)
  e:SetScript("OnLeave", function() GameTooltip:Hide() end)
  e:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  e:SetScript("OnClick", function(_, button)
    if button == "RightButton" and ns.ShowEnchantList then ns:ShowEnchantList(slot) return end
    hub.selKey = "slot:" .. slot; ns:ShowHub("gear")
  end)
  e:Hide()
  b.ench = e
  -- Sur un calque au-dessus du personnage 3D (son arme passait par-dessus les pourcentages)
  -- Gain possible : petit, en bas de la pièce (comme la fiche du jeu), pour laisser la place au personnage
  b.gainBg = b:CreateTexture(nil, "OVERLAY", nil, 1); b.gainBg:SetTexture(WHITE); b.gainBg:SetVertexColor(0, 0, 0, 0.7)
  b.gainBg:SetPoint("BOTTOMLEFT", 1, 1); b.gainBg:SetPoint("BOTTOMRIGHT", -1, 1); b.gainBg:SetHeight(12); b.gainBg:Hide()
  b.gain = text(b, "GameFontHighlightSmall", 10, "bold")
  b.gain:SetPoint("BOTTOM", b, "BOTTOM", 0, 2); b.gain:SetJustifyH("CENTER")
  -- Étoile : pièce au meilleur pour ta spé (même règle que la fiche du personnage du jeu)
  b.star = b:CreateTexture(nil, "OVERLAY", nil, 3); b.star:SetSize(16, 16)
  b.star:SetPoint("CENTER", b, "TOPRIGHT", -3, -3)
  if not (b.star.SetAtlas and pcall(b.star.SetAtlas, b.star, "PetJournal-FavoritesIcon")) then b.star:SetTexture("Interface\\Common\\FavoritesIcon") end
  b.star:Hide()
  local ok, _, tex = pcall(GetInventorySlotInfo, SLOT_FRAME[slot])
  b.emptyTex = (ok and tex) or "Interface\\Icons\\INV_Misc_QuestionMark"
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnEnter", function(self)
    local l = slotLink(self.slot)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    -- Pièce portée : infobulle de l'objet porté (pas de comparaison automatique avec… lui-même)
    local shown = false
    if l and GameTooltip.SetInventoryItem then shown = pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", self.slot) end
    if l and not shown then GameTooltip:SetHyperlink(l) elseif not l then ns.TrAdd(GameTooltip, slotLabel(self.slot) .. " — vide", 1, 1, 1) end
    ns.TrAdd(GameTooltip, "Clic : détail · Alt + clic droit : verrouiller · Maj + clic : lien", 0.5, 0.5, 0.5)
    GameTooltip:Show()
    local shop = GameTooltip.shoppingTooltips
    if l and type(shop) == "table" and not (IsModifiedClick and IsModifiedClick("COMPAREITEMS")) then
      for _, t in ipairs(shop) do pcall(t.Hide, t) end
    end
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self, button)
    if button == "RightButton" and IsAltKeyDown and IsAltKeyDown() and ns.SLOT_NAMES[self.slot] then ns:ToggleLock(self.slot); ns:RefreshHub() return end
    if IsShiftKeyDown and IsShiftKeyDown() then linkInChat(slotLink(self.slot)) return end
    hub.selKey = "slot:" .. self.slot
    ns:ShowHub("gear")
  end)
  return b
end

-- Arbres de talents dessinés comme dans le jeu : trois colonnes, icônes placées par palier et colonne,
-- flèches des prérequis, tes rangs appris (ou comparés au build conseillé). Lecture seule : aucun clic ne
-- change de talent, tu les apprends dans la fenêtre du jeu.
local TREE_TINT = { { 0.10, 0.16, 0.30 }, { 0.22, 0.17, 0.30 }, { 0.10, 0.24, 0.22 } }
local function buildTalentGrid(f)
  local g = CreateFrame("Frame", nil, f.body)
  g:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, LIST_TOP)
  g:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, 0)
  g.panels, g.buttons, g.lines = {}, {}, {}
  g.buildRole, g.treePts, g.treeRank = false, {}, {}
  -- Ordre des points du plan (planificateur), sous les arbres
  g.orderList, g.whyClass = false, false
  local bar = CreateFrame("Frame", nil, g); bar.icons = {}
  bar.empty = text(bar, "GameFontDisableSmall", 11); bar.empty:SetPoint("LEFT", 4, 0)
  bar.label = text(bar, "GameFontNormalSmall", 11); bar.label:SetPoint("LEFT", 4, 0)
  bar:Hide()
  g.orderBar = bar
  for i = 1, 3 do
    local p = CreateFrame("Frame", nil, g)
    p.bg = p:CreateTexture(nil, "BACKGROUND")
    p.bg:SetAllPoints()
    p.icon = p:CreateTexture(nil, "ARTWORK")
    p.icon:SetSize(26, 26); p.icon:SetPoint("TOPLEFT", 8, -6)
    p.title = text(p, "GameFontNormal", 13, "medium"); p.title:SetPoint("LEFT", p.icon, "RIGHT", 8, 0)
    p.count = text(p, "GameFontHighlightSmall", 11); p.count:SetPoint("TOPRIGHT", -8, -12)
    g.panels[i] = p
  end
  g:Hide()
  return g
end

-- Explication d'un talent selon le build choisi : pris ou non, pour quel usage, et sa place dans l'arbre.
-- Les « étiquettes » viennent du texte de chaque talent (JcJ, contrôle, survie, tank, soin, mana, confort, montée…).
local ROLE_LABEL = { group = "les dégâts en groupe et en raid", heal = "les soins en groupe", tank = "le rôle de tank", level = "la montée de niveau", pvp = "le JcJ" }
local ROLE_IN = { group = "en groupe et en raid", heal = "pour un soigneur", tank = "pour un tank", level = "en montée de niveau", pvp = "en JcJ" }
local function talentTags(why)
  local w = (why or ""):lower()
  local t = {}
  local function has(...) for _, k in ipairs({ ... }) do if w:find(k, 1, true) then return true end end end
  t.pvp = has("jcj")
  t.cc = has("contrôle", "étourdi", "immobilis", "silence", "neutralise", "désoriente", "ralenti", "assommer", "cécité", "interrupt")
  t.surv = has("survie", "esquive", "parade", "armure", "moins de dégâts reçus", "vie maximale", "+10 % de vie", "endurance")
  t.tank = has("tank", "défense", "blocage", "avec un bouclier", "plus de menace", "beaucoup de menace", "l'aggro", "garder la menace") and not has("moins de menace") and not has("familier")
  t.heal = has("soign", "soins")
  t.mana = has("mana", "moins cher", "coûte moins", "endurance du soigneur", "économie")
  t.comfort = has("confort", "déplacement", "portée", "plus rapide en félin", "vitesse de déplacement", "mobilité")
  t.level = has("montée de niveau", "solo", "victime")
  t.dps = has("gain direct", "dégâts", "critique", "hâte", "vitesse d'attaque", "puissance d'attaque", "toucher", "agilité", "force")
  t.capstone = has("talent ultime")
  t.group = has("groupe", "raid")
  return t
end
function ns.TalentWhyContext(why, role, want, max, treePts, treeRank, isLast)
  local tags = talentTags(why)
  local usage = ROLE_LABEL[role or ""] or "cet usage"
  local inUse = ROLE_IN[role or ""] or "pour cet usage"
  local ptsTxt = treePts .. (treePts > 1 and " points" or " point")
  local tree = (treeRank == 1 and treePts > 0) and ("Arbre principal du build (" .. ptsTxt .. ").")
    or (treePts > 0 and ("Arbre d'appoint du build (" .. ptsTxt .. ").") or "")
  if want and want > 0 then
    local head
    if tags.capstone or isLast then
      head = "Talent ultime de cet arbre : c'est pour lui que le build y met " .. treePts .. " points."
      tree = ""
    elseif (role == "pvp" and (tags.pvp or tags.cc or tags.surv or tags.dps)) or (role == "tank" and (tags.tank or tags.surv))
      or (role == "heal" and (tags.heal or tags.mana)) or (role == "level" and (tags.level or tags.mana or tags.dps or tags.surv))
      or (role == "group" and (tags.dps or tags.group or tags.mana)) then
      head = "Pris pour " .. usage .. "."
    elseif tags.comfort or tags.pvp or tags.cc then
      head = "Pris surtout pour débloquer la rangée suivante (5 points par rangée) : son effet compte peu " .. inUse .. "."
    else
      head = "Pris pour " .. usage .. "."
    end
    if max and want < max then head = head .. " " .. want .. "/" .. max .. " seulement : les autres points rapportent plus ailleurs." end
    return head .. (tree ~= "" and (" " .. tree) or "")
  end
  if (treePts or 0) == 0 then return "Pas pris : ce build ne met aucun point dans cet arbre." end
  local why2
  if tags.pvp and role ~= "pvp" then why2 = "surtout utile en JcJ"
  elseif tags.tank and role ~= "tank" then why2 = "sert surtout au tank"
  elseif tags.heal and role ~= "heal" and not tags.dps then why2 = "sert surtout au soigneur"
  elseif tags.level and role ~= "level" then why2 = "utile surtout en montée de niveau"
  elseif tags.comfort then why2 = "confort, sans gain " .. inUse
  elseif tags.cc and role ~= "pvp" then why2 = "contrôle, peu utile " .. inUse
  else why2 = "les points vont à des talents plus rentables " .. inUse end
  return "Pas pris : " .. why2 .. "."
end

local function talentButton(g, i)
  local b = g.buttons[i]
  if b then return b end
  b = CreateFrame("Button", nil, g)
  b.grid = g
  b.border = b:CreateTexture(nil, "BACKGROUND"); b.border:SetPoint("TOPLEFT", -2, 2); b.border:SetPoint("BOTTOMRIGHT", 2, -2)
  b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints(); pcall(b.tex.SetTexCoord, b.tex, 0.08, 0.92, 0.08, 0.92)
  b.rankBg = b:CreateTexture(nil, "OVERLAY"); b.rankBg:SetSize(22, 14); b.rankBg:SetPoint("BOTTOMRIGHT", 4, -4)
  b.rank = text(b, "GameFontHighlightSmall", 11, "medium"); b.rank:SetPoint("CENTER", b.rankBg, "CENTER", 0, 0)
  -- Planificateur : clic +1, clic droit -1 (g.onTalentClick, posé par la page)
  pcall(b.RegisterForClicks, b, "LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", function(self, button)
    local fn = self.grid.onTalentClick
    if fn and self.e then GameTooltip:Hide(); fn(self.e, button) end
  end)
  b:SetScript("OnEnter", function(self)
    local e = self.e
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local shown = false
    if e.spell and GameTooltip.SetSpellByID then shown = pcall(GameTooltip.SetSpellByID, GameTooltip, e.spell) end
    if not shown then ns.TrAdd(GameTooltip, e.name, 1, 1, 1) end
    -- Rang suivant : son texte, tel que le jeu le donne (à partir du rang montré : appris, ou prévu dans le plan)
    local nextText = ns.TalentNextRankText and ns.TalentNextRankText(self.grid.whyClass or nil, e, e.rank)
    if nextText then
      ns.TrAdd(GameTooltip, " ")
      ns.TrAdd(GameTooltip, string.format(ns.FrEn("Rang suivant (%d/%d) :", "Next rank (%d/%d):"), e.rank + 1, e.max), 0.65, 0.85, 1)
      GameTooltip:AddLine(nextText, 0.75, 0.82, 0.92, true)
    end
    ns.TrAdd(GameTooltip, " ")
    if self.whyTalent then
      ns.TrAdd(GameTooltip, "À quoi il sert : " .. self.whyTalent, 0.55, 0.85, 1, true)
      ns.TrAdd(GameTooltip, " ")
    end
    local cmp = self.grid.cmp
    if cmp then
      local want = cmp[e] or 0
      ns.TrAdd(GameTooltip, string.format("Toi : %d/%d · build : %d/%d", e.rank, e.max, want, e.max), 1, 0.82, 0)
      local g2 = self.grid
      local lastTier = 0
      for _, o in ipairs(self.tree and self.tree.talents or {}) do if o.tier > lastTier then lastTier = o.tier end end
      local ctx = ns.TalentWhyContext(self.whyTalent, g2.buildRole, want, e.max, (g2.treePts and g2.treePts[self.treeIndex]) or 0,
        (g2.treeRank and g2.treeRank[self.treeIndex]) or 3, e.tier == lastTier)
      ns.TrAdd(GameTooltip, ctx, want > 0 and 0.3 or 0.75, want > 0 and 1 or 0.75, want > 0 and 0.45 or 0.75, true)
      if want > e.rank then ns.TrAdd(GameTooltip, "À prendre : " .. ns.N(want - e.rank, "point", "points"), 0.3, 1, 0.4)
      elseif e.rank > want then ns.TrAdd(GameTooltip, "En trop par rapport au build : " .. ns.N(e.rank - want, "point", "points"), 1, 0.4, 0.4) end
      -- Ordre des points du build : niveaux où il prend ce talent
      local o = g2.order and g2.order[e]
      if o then
        ns.TrAdd(GameTooltip, o[1] == o[2] and string.format("Pris au niveau %d", o[1]) or string.format(ns.FrEn("Pris aux niveaux %d à %d", "Taken at levels %d to %d"), o[1], o[2]), 0.6, 0.6, 0.6)
      end
      -- Consensus : combien de guides prennent ce talent (au rang du build, ou au moins un point s'il n'est pas pris)
      local v = g2.votes and e.spell and (g2.votes[e.spell] or 0)
      if v and g2.voteN and (want > 0 or v > 0) then
        local who = string.format(v > 1 and "%d guides sur %d le prennent" or "%d guide sur %d le prend", v, g2.voteN)
        ns.TrAdd(GameTooltip, want > 0 and (who .. ".") or (who .. " : pas assez pour ce build."), 0.6, 0.6, 0.6)
      end
    elseif self.grid.planMode then
      ns.TrAdd(GameTooltip, string.format(ns.FrEn("Prévu %d/%d", "Planned %d/%d"), e.rank, e.max), 1, 0.82, 0)
      if e.learned then ns.TrAdd(GameTooltip, string.format("Appris %d/%d", e.learned, e.max), 0.6, 0.6, 0.6) end
      local o = self.grid.order and self.grid.order[e]
      if o then
        ns.TrAdd(GameTooltip, o[1] == o[2] and string.format("Pris au niveau %d", o[1]) or string.format(ns.FrEn("Pris aux niveaux %d à %d", "Taken at levels %d to %d"), o[1], o[2]), 0.6, 0.6, 0.6)
      end
      ns.TrAdd(GameTooltip, ns.FrEn("Clic : un point de plus · clic droit : un de moins", "Click: one more point · right-click: one less"), 0.3, 1, 0.4)
    else
      ns.TrAdd(GameTooltip, string.format("Appris %d/%d", e.rank, e.max), 1, 0.82, 0)
    end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  g.buttons[i] = b
  return b
end

-- Ordre des points du plan : une petite icône par point, du niveau 10 au niveau 60, sous les arbres
local ORDER_STEP, ORDER_H = 14, 22
local function orderTip(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  if self.level then
    ns.TrAdd(GameTooltip, string.format(ns.FrEn("Niveau %d", "Level %d"), self.level), 1, 0.82, 0)
    GameTooltip:AddLine(string.format("%s  %d/%d", self.tname or "?", self.rank or 1, self.max or 1), 1, 1, 1)
  end
  ns.TrAdd(GameTooltip, "Le talent à prendre à chaque niveau, dans l'ordre où tu as cliqué. Gardé avec le plan.", 0.7, 0.7, 0.7, true)
  GameTooltip:Show()
end
local function drawTalentOrder(g, H)
  local bar = g.orderBar
  local list = g.orderList
  if not list then bar:Hide() return end
  bar:ClearAllPoints(); bar:SetPoint("TOPLEFT", g, "TOPLEFT", 0, -(H + 4)); bar:SetPoint("TOPRIGHT", g, "TOPRIGHT", 0, -(H + 4)); bar:SetHeight(ORDER_H - 4)
  bar:Show()
  bar.label:SetText(#list > 0 and ns.Tr("Ordre des points") or "")
  bar.empty:SetText(#list == 0 and ns.Tr("Clique les talents dans l'ordre où tu veux mettre les points : leurs icônes s'alignent ici.") or "")
  local x0 = (bar.label.GetStringWidth and bar.label:GetStringWidth() or 90) + 14
  local seen = {}
  for i, e in ipairs(list) do
    local b = bar.icons[i]
    if not b then
      b = CreateFrame("Frame", nil, bar); b:SetSize(ORDER_STEP - 1, ORDER_STEP - 1)
      pcall(b.EnableMouse, b, true)
      b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetPoint("TOPLEFT", -1, 1); b.bg:SetPoint("BOTTOMRIGHT", 1, -1)
      pcall(b.bg.SetColorTexture, b.bg, 0, 0, 0, 0.85)
      b.tex = b:CreateTexture(nil, "ARTWORK"); b.tex:SetAllPoints(); pcall(b.tex.SetTexCoord, b.tex, 0.08, 0.92, 0.08, 0.92)
      b:SetScript("OnEnter", orderTip); b:SetScript("OnLeave", function() GameTooltip:Hide() end)
      bar.icons[i] = b
    end
    seen[e] = (seen[e] or 0) + 1
    b.level, b.tname, b.rank, b.max = i + 9, e.name, seen[e], e.max
    b.tex:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    b:ClearAllPoints(); b:SetPoint("LEFT", bar, "LEFT", x0 + (i - 1) * ORDER_STEP, 0)
    b:Show()
  end
  for i = #list + 1, #bar.icons do bar.icons[i]:Hide() end
end

local function talentLine(g, i)
  local l = g.lines[i]
  if not l then l = g:CreateTexture(nil, "BORDER"); g.lines[i] = l end
  return l
end

-- cmp (facultatif) : rang visé par talent (build conseillé) ; l'arbre montre alors tes rangs face au build
local function drawTalentGrid(g, trees, cmp)
  g.cmp = cmp or false
  -- Points du build par arbre, et ordre des arbres (1 = principal)
  g.treePts, g.treeRank = {}, {}
  if cmp then
    for ti2, t2 in ipairs(trees) do
      local n2 = 0
      for _, e2 in ipairs(t2.talents) do n2 = n2 + (cmp[e2] or 0) end
      g.treePts[ti2] = n2
    end
    for ti2 in ipairs(trees) do
      local r2 = 1
      for tj, n3 in pairs(g.treePts) do if tj ~= ti2 and n3 > g.treePts[ti2] then r2 = r2 + 1 end end
      g.treeRank[ti2] = r2
    end
  end
  for _, b in ipairs(g.buttons) do b:Hide() end
  for _, l in ipairs(g.lines) do l:Hide() end
  local W = g:GetWidth(); if not (ns.isNum(W) and W > 100) then W = BODY_W - 16 end
  local H = g:GetHeight(); if not (ns.isNum(H) and H > 100) then H = 420 end
  if g.orderList then H = H - ORDER_H end -- (la place de l'ordre des points, sous les arbres)
  drawTalentOrder(g, H)
  local gap = 8
  local pw = (W - gap * 2) / 3
  local maxTier = 1
  for _, t in ipairs(trees) do for _, e in ipairs(t.talents) do if e.tier > maxTier then maxTier = e.tier end end end
  local top = 40
  local cell = math.floor(math.min((pw - 16) / 4, (H - top - 8) / maxTier))
  local size = math.max(18, math.floor(cell * 0.70))
  local nb, nl = 0, 0
  local gold, green, grey = { 1, 0.82, 0 }, { 0.3, 1, 0.4 }, { 0.35, 0.35, 0.35 }
  for ti = 1, 3 do
    local p, t = g.panels[ti], trees[ti]
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", g, "TOPLEFT", (ti - 1) * (pw + gap), 0)
    p:SetSize(pw, H)
    if t then
      p:Show()
      local c = TREE_TINT[ti]
      pcall(p.bg.SetColorTexture, p.bg, c[1], c[2], c[3], 0.55)
      p.icon:SetTexture(t.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      p.title:SetText(t.name); p.title:SetTextColor(1, 1, 1)
      if cmp then
        local planned = 0
        for _, e in ipairs(t.talents) do planned = planned + (cmp[e] or 0) end
        p.count:SetText(t.spent .. " / " .. (planned == t.spent and "|cff40ff40" or "|cffffd100") .. planned .. "|r")
      else
        p.count:SetText(tostring(t.spent))
      end
      local x0 = (ti - 1) * (pw + gap) + (pw - cell * 4) / 2
      local function pos(tier, col)
        local cx = x0 + (col - 1) * cell + cell / 2
        local cy = top + (tier - 1) * cell + cell / 2
        return cx, cy
      end
      -- Flèches des prérequis (sous les icônes)
      for _, e in ipairs(t.talents) do
        local pres = e.prereqs or (e.prereq and { e.prereq }) or {}
        for _, pq in ipairs(pres) do
          local sx, sy = pos(pq.tier, pq.column)
          local ex, ey = pos(e.tier, e.column)
          local src
          for _, o in ipairs(t.talents) do if o.tier == pq.tier and o.column == pq.column then src = o end end
          local col = (src and math.max(src.rank, cmp and (cmp[src] or 0) or 0) >= src.max) and gold or grey
          if sx ~= ex then
            nl = nl + 1
            local l = talentLine(g, nl)
            l:ClearAllPoints()
            l:SetPoint("TOPLEFT", g, "TOPLEFT", math.min(sx, ex), -(sy - 1))
            l:SetSize(math.abs(ex - sx), 3)
            pcall(l.SetColorTexture, l, col[1], col[2], col[3], 0.9); l:Show()
          end
          if sy ~= ey then
            nl = nl + 1
            local l = talentLine(g, nl)
            l:ClearAllPoints()
            l:SetPoint("TOPLEFT", g, "TOPLEFT", ex - 1, -sy)
            l:SetSize(3, ey - sy)
            pcall(l.SetColorTexture, l, col[1], col[2], col[3], 0.9); l:Show()
          end
        end
      end
      -- Icônes
      for _, e in ipairs(t.talents) do
        nb = nb + 1
        local b = talentButton(g, nb)
        b.e, b.tree, b.treeIndex = e, t, ti
        -- « Pourquoi » de ce talent : sa place dans l'arbre (rangée puis colonne), comme les builds conseillés
        if not t._order then
          local sorted = {}
          for _, o in ipairs(t.talents) do sorted[#sorted + 1] = o end
          table.sort(sorted, function(a2, b2) if a2.tier ~= b2.tier then return a2.tier < b2.tier end return a2.column < b2.column end)
          t._order = {}
          local sig = {}
          for k, o in ipairs(sorted) do t._order[o] = k; sig[k] = tostring(o.max or 0) end
          t._maxSig = table.concat(sig)
        end
        local myCls = g.whyClass or select(2, UnitClass("player"))
        local W = ns.TALENT_WHY and ns.TALENT_WHY[myCls or ""]
        local MX = ns.TALENT_WHY_MAX and ns.TALENT_WHY_MAX[myCls or ""]
        -- Seulement si l'arbre du jeu a exactement les mêmes talents (rangs max, dans le même ordre) que nos textes :
        -- sinon, aucune explication plutôt qu'une explication sur le mauvais talent
        b.whyTalent = W and W[ti] and MX and MX[ti] == t._maxSig and W[ti][t._order[e]] or false
        local cx, cy = pos(e.tier, e.column)
        b:ClearAllPoints()
        b:SetSize(size, size)
        b:SetPoint("CENTER", g, "TOPLEFT", cx, -cy)
        b.tex:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        if cmp then
          local want = cmp[e] or 0
          local red = { 1, 0.35, 0.35 }
          local active = e.rank > 0 or want > 0
          pcall(b.tex.SetDesaturated, b.tex, not active)
          local bc = (want > e.rank and green) or (e.rank > want and red) or (active and gold) or grey
          pcall(b.border.SetColorTexture, b.border, bc[1], bc[2], bc[3], 1)
          pcall(b.rankBg.SetColorTexture, b.rankBg, 0, 0, 0, 0.85)
          local hex = (want > e.rank and "40ff40") or (e.rank > want and "ff5959") or "ffd100"
          b.rankBg:SetWidth(want ~= e.rank and 30 or 22)
          b.rank:SetText(want ~= e.rank and string.format("|cff%s%d/%d|r", hex, e.rank, want) or tostring(e.rank))
          b.rankBg:SetShown(active); b.rank:SetShown(active)
          b:Show()
        else
        -- Tes talents tels qu'appris : doré au rang maximum, vert en cours, gris sinon (comme la fenêtre du jeu)
        local active = e.rank > 0
        pcall(b.tex.SetDesaturated, b.tex, not active)
        local bc = (e.rank >= e.max and gold) or (active and green) or grey
        pcall(b.border.SetColorTexture, b.border, bc[1], bc[2], bc[3], 1)
        pcall(b.rankBg.SetColorTexture, b.rankBg, 0, 0, 0, 0.85)
        b.rank:SetText(tostring(e.rank))
        b.rank:SetTextColor(bc[1], bc[2], bc[3])
        b.rankBg:SetWidth(22)
        b.rankBg:SetShown(active)
        b.rank:SetShown(active)
        b:Show()
        end
      end
    else
      p:Hide()
    end
  end
end

-- Fond de la cabine d'essayage du jeu (image 318×383 en quatre morceaux), à la hauteur du cadre, centré et rogné
local DRESS_PIECES = { { 0, 0, 256, 255, 1, 255 / 256 }, { 256, 0, 62, 255, 62 / 64, 255 / 256 },
  { 0, -255, 256, 128, 1, 1 }, { 256, -255, 62, 128, 62 / 64, 1 } }
local DRESS_ALT = { Gnome = "Dwarf", Troll = "Orc", Goblin = "Orc", Worgen = "Human", Skyborne = "NightElf" }
local PANEL_RGB = { 0.045, 0.045, 0.055 }
local function raceBackdrop(parent, H, forRace)
  local clip = CreateFrame("Frame", nil, parent)
  clip:SetPoint("TOPLEFT", 3, -3); clip:SetPoint("BOTTOMRIGHT", -3, 3)
  clip:SetFrameLevel((parent:GetFrameLevel() or 1) + 1)
  if clip.SetClipsChildren then pcall(clip.SetClipsChildren, clip, true) end
  local h = math.max(1, H - 6)
  local sc = h / 383
  local pic = CreateFrame("Frame", nil, clip); pic:SetSize(318 * sc, h); pic:SetPoint("CENTER")
  local tex = {}
  local function load(name)
    local ok = true
    for k, pp in ipairs(DRESS_PIECES) do
      local t = tex[k] or pic:CreateTexture(nil, "BACKGROUND"); tex[k] = t
      if t:SetTexture("Interface\\DressUpFrame\\DressUpBackground-" .. name .. k) == false then ok = false end
      t:SetSize(pp[3] * sc, pp[4] * sc); t:SetPoint("TOPLEFT", pp[1] * sc, pp[2] * sc); t:SetTexCoord(0, pp[5], 0, pp[6])
    end
    return ok
  end
  local race = forRace or (UnitRace and select(2, UnitRace("player"))) or "Human"
  local loaded = race or "Human"
  if not load(loaded) then loaded = DRESS_ALT[race] or "Human"; load(loaded) end
  -- Autre race (vitrine des membres) : même cadre, autre décor
  clip.setRace = function(r2)
    r2 = r2 or "Human"
    if r2 == clip.race then return end
    clip.race = r2; loaded = r2
    if not load(loaded) then loaded = DRESS_ALT[r2] or "Human"; load(loaded) end
  end
  clip.race = race
  -- Décor à la taille du cadre : en vue armurerie (cadre large), il couvre toute la largeur comme sur l'armurerie
  -- de Blizzard (agrandi en gardant ses proportions, le haut et le bas débordent et sont coupés)
  clip.fit = function(w)
    local hh = h
    local s2 = math.max(hh / 383, (math.max(1, (w or 0) - 6)) / 318)
    sc = s2
    pic:SetSize(318 * sc, 383 * sc); pic:ClearAllPoints(); pic:SetPoint("CENTER")
    load(loaded)
  end
  -- Assombri, fondu en bas et en haut dans le fond du cadre (nom lisible, pas de bord net)
  local ov = CreateFrame("Frame", nil, clip); ov:SetAllPoints(); ov:SetFrameLevel(pic:GetFrameLevel() + 1)
  local shade = ov:CreateTexture(nil, "BACKGROUND"); shade:SetAllPoints(); pcall(shade.SetColorTexture, shade, 0, 0, 0, 0.42)
  local r, g, b = PANEL_RGB[1], PANEL_RGB[2], PANEL_RGB[3]
  local fade = ov:CreateTexture(nil, "ARTWORK"); fade:SetPoint("BOTTOMLEFT"); fade:SetPoint("BOTTOMRIGHT"); fade:SetHeight(h * 0.38)
  pcall(fade.SetColorTexture, fade, 1, 1, 1, 1)
  if not (CreateColor and pcall(fade.SetGradient, fade, "VERTICAL", CreateColor(r, g, b, 1), CreateColor(r, g, b, 0))) then fade:Hide() end
  local STOPS = { { 0, 0.92 }, { 18, 0.85 }, { 38, 0.6 }, { 62, 0.25 }, { 90, 0 } }
  for k = 1, #STOPS - 1 do
    local y1, a1, y2, a2 = STOPS[k][1], STOPS[k][2], STOPS[k + 1][1], STOPS[k + 1][2]
    local t = ov:CreateTexture(nil, "ARTWORK"); pcall(t.SetColorTexture, t, 1, 1, 1, 1)
    t:SetPoint("TOPLEFT", 0, -y1); t:SetPoint("TOPRIGHT", 0, -y1); t:SetHeight(y2 - y1)
    if not (CreateColor and pcall(t.SetGradient, t, "VERTICAL", CreateColor(r, g, b, a2), CreateColor(r, g, b, a1))) then pcall(t.SetColorTexture, t, r, g, b, (a1 + a2) / 2) end
  end
  return clip
end

-- Personnages en 3D (Transmogrification, vitrine de la guilde) : la scène de la cabine d'essayage de Forever
-- (interface de Blizzard pour Forever, DressUpFrames.lua : DRESS_UP_FRAME_MODEL_SCENE_ID = 596). Ton personnage
-- peut y prendre une autre race, comme l'aperçu de changement de race de la boutique du jeu
-- (Blizzard_CatalogShop_SharedUtil.lua : SetModelByUnit("player", …, customRaceID)), vérifié en jeu pour les 8 races.
-- Le sexe, la peau, le visage et les cheveux ne se changent pas : aucune fonction du jeu (/wfo verif en jeu le
-- 09/12/2026 : rien sur le sexe ni l'apparence, ni sur le modèle ni sur le personnage de la scène). Seul un vrai
-- joueur proche les donne : le jeu le dessine tel qu'il est (SetModelByUnit de sa cible, de son groupe, d'un joueur
-- dont le nom est affiché), comme le font les addons d'essayage (Dresser, Dressing Room Functions).
local MODEL_SCENE = 596
local RACE_IDS = { Human = 1, Orc = 2, Dwarf = 3, NightElf = 4, Scourge = 5, Tauren = 6, Gnome = 7, Troll = 8 }
-- Célestins (Skyborne), race de WoW Forever : deux races du client au même modèle, une par camp (tables du client sur
-- wago.tools, version 71346 : ChrRaces 95 « High Order Skyborne », Alliance ; 96 « Windshaper Skyborne », Horde ;
-- ChrRaceXChrModel : modèles 218 et 219 pour les deux). Celle de ton camp.
function ns.RaceIDOf(file)
  if file == "Skyborne" then return (UnitFactionGroup and UnitFactionGroup("player") == "Alliance") and 95 or 96 end
  return RACE_IDS[file or ""]
end
-- Joueurs que le jeu peut dessiner : ta cible, ta focalisation, le joueur sous la souris, ton groupe ou ton raid,
-- les joueurs dont le nom est affiché au-dessus de la tête (barres d'info)
local LOOK_UNITS = { "target", "focus", "mouseover" }
for i = 1, 4 do LOOK_UNITS[#LOOK_UNITS + 1] = "party" .. i end
for i = 1, 40 do LOOK_UNITS[#LOOK_UNITS + 1] = "raid" .. i end
for i = 1, 40 do LOOK_UNITS[#LOOK_UNITS + 1] = "nameplate" .. i end
-- Premier joueur proche (toi exclu) pour lequel test(unit) est vrai
function ns.LookUnit(test)
  if not (UnitExists and UnitIsPlayer) then return nil end
  for _, u in ipairs(LOOK_UNITS) do
    local ok, yes = pcall(function()
      return UnitExists(u) and UnitIsPlayer(u) and not ns.IsMe(u)
        and (not UnitIsVisible or UnitIsVisible(u)) and test(u)
    end)
    if ok and yes then return u end
  end
end
-- Un joueur proche de cette race et de ce sexe (2 homme, 3 femme)
function ns.LookAlike(raceID, sex)
  return ns.LookUnit(function(u) return select(3, UnitRace(u)) == raceID and UnitSex(u) == sex end)
end
-- Nom complet (celui de la guilde, « Prénom Nom ») d'un joueur dessinable ; Forever : UnitName rend aussi le nom
-- de famille (warcraft.wiki.gg, API UnitName)
function ns.LookUnitOf(fullName)
  if not ns.isStr(fullName) or not ns.GuildFullName then return nil end
  return ns.LookUnit(function(u)
    local nm, sur = UnitName(u)
    return ns.isStr(nm) and ns.GuildFullName((ns.isStr(sur) and sur ~= "") and (nm .. " " .. sur) or nm) == fullName
  end)
end
-- Scène de la cabine d'essayage, à la place d'un cadre ; elle tourne (glisser) et zoome (molette) d'elle-même.
-- onClick : clic sans glisser ; onDouble : double-clic
function ns.NewModelScene(parent, onClick, onDouble)
  local okS, ms = pcall(CreateFrame, "ModelScene", nil, parent, "ModelSceneMixinTemplate")
  if not okS or type(ms) ~= "table" then return nil end
  ms.normalIntensity, ms.highlightIntensity = 0.75, 1.2
  ms.fov0 = false -- angle d'origine de la caméra (ns.WidenScene)
  pcall(ms.HookScript, ms, "OnMouseDown", function() ms.downX = GetCursorPosition and GetCursorPosition() or 0 end)
  pcall(ms.HookScript, ms, "OnMouseUp", function()
    local x = GetCursorPosition and GetCursorPosition() or 0
    local moved = ms.downX and math.abs(x - ms.downX) > 4
    local t = GetTime and GetTime() or 0
    if onDouble and ms.lastUp and t - ms.lastUp < 0.35 then ms.lastUp = nil; onDouble(); return end
    ms.lastUp = t
    if onClick and not moved then onClick() end
  end)
  return ms
end
-- Sans zoom (vitrine de la guilde) : la molette ne fait rien, comme les scènes « NoZoom » du jeu
-- (NoZoomModelSceneMixin, ModelSceneMixin.lua de Forever)
function ns.NoSceneZoom(ms)
  if not ms then return end
  ms.OnMouseWheel = function() end
  pcall(ms.EnableMouseWheel, ms, false)
end
-- Scène élargie sans changer la taille de ce qu'elle montre : la caméra voit k fois plus large (son angle) et le cadre est
-- k fois plus grand. Les épaulières et les armes ne sont plus coupées au bord du cadre. Renvoie k, ou 1 si le jeu ne
-- sait pas changer l'angle de la caméra.
function ns.WidenScene(ms, k)
  if not (ms and ms.GetCameraFieldOfView and ms.SetCameraFieldOfView) then return 1 end
  if not ms.fov0 then
    local ok, fov = pcall(ms.GetCameraFieldOfView, ms)
    if not (ok and ns.isNum(fov) and fov > 0.01 and fov < 2.5) then return 1 end
    ms.fov0 = fov
  end
  local want = 2 * math.atan(k * math.tan(ms.fov0 / 2))
  pcall(ms.SetCameraFieldOfView, ms, want)
  local ok, now = pcall(ms.GetCameraFieldOfView, ms)
  return ok and ns.isNum(now) and math.abs(now - want) < 0.01 and k or 1
end
-- Familier dans une scène, comme la fenêtre de l'écurie de Forever (StablePetModelSceneMixin:UpdatePetModel,
-- Blizzard_StableUI) : scène du familier (718 par défaut), son personnage « pet », dessiné par son numéro
-- d'affichage (SetModelByCreatureDisplayID) ou, s'il est près de toi, tel qu'il est (SetModelByUnit)
local PET_SCENE = 718
function ns.SetScenePet(ms, unit, displayID, sceneID)
  if not ms then return nil end
  pcall(ms.ClearScene, ms); pcall(ms.ReleaseAllActors, ms)
  if not pcall(ms.TransitionToModelSceneID, ms, sceneID or PET_SCENE, CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD, true) then return nil end
  local okA, actor = pcall(ms.GetActorByTag, ms, "pet")
  if not okA or type(actor) ~= "table" then return nil end
  local ok, res
  if unit then ok, res = pcall(actor.SetModelByUnit, actor, unit)
  elseif ns.isNum(displayID) then ok, res = pcall(actor.SetModelByCreatureDisplayID, actor, displayID)
  else return nil end
  if not ok or res == false then return nil end
  return ns.Fade3D(actor, ms)
end
-- Personnage de la scène : unit dessinée telle qu'elle est (raceID : ton personnage dans cette race), au cadrage de
-- la cabine d'essayage pour sa race et son sexe ; onLoaded(actor) quand le jeu a fini de le charger. bare : silhouette
-- sans l'équipement de unit (autoDress à faux) ; sinon le jeu le lui remet de lui-même, armes comprises.
function ns.SetSceneActor(ms, unit, file, sex, raceID, onLoaded, bare)
  if not ms then return nil end
  pcall(ms.ClearScene, ms); pcall(ms.ReleaseAllActors, ms)
  if not pcall(ms.TransitionToModelSceneID, ms, MODEL_SCENE, CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD, true) then return nil end
  local okA, actor = pcall(ms.GetPlayerActor, ms, nil, nil, file, sex)
  if not okA or type(actor) ~= "table" then return nil end
  if onLoaded and actor.SetOnModelLoadedCallback then
    pcall(actor.SetOnModelLoadedCallback, actor, function() onLoaded(actor) end)
  end
  local okM, res = pcall(actor.SetModelByUnit, actor, unit, false, not bare, false, true, false, raceID)
  if not okM or res == false then return nil end
  return ns.Fade3D(actor, ms)
end

-- Personnage sans joueur derrière : un modèle du jeu de cette race et de ce sexe, sans équipement (ns.STUDIO_BARE,
-- CharacterStudio.lua), au même cadrage. Pour une fiche de l'autre sexe que le tien, quand personne de pareil n'est proche.
function ns.SetSceneFigure(ms, file, sex, raceID, onLoaded)
  local id = raceID and ns.STUDIO_BARE and ns.STUDIO_BARE[raceID] and ns.STUDIO_BARE[raceID][sex == 3 and 2 or 1]
  if not (ms and id) then return nil end
  pcall(ms.ClearScene, ms); pcall(ms.ReleaseAllActors, ms)
  if not pcall(ms.TransitionToModelSceneID, ms, MODEL_SCENE, CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD, true) then return nil end
  local okA, actor = pcall(ms.GetPlayerActor, ms, nil, nil, file, sex)
  if not okA or type(actor) ~= "table" or not actor.SetModelByCreatureDisplayID then return nil end
  if onLoaded and actor.SetOnModelLoadedCallback then
    pcall(actor.SetOnModelLoadedCallback, actor, function() onLoaded(actor) end)
  end
  local okM, res = pcall(actor.SetModelByCreatureDisplayID, actor, id, false)
  if not okM or res == false then return nil end
  return ns.Fade3D(actor, ms)
end

-- Cadre sur toute la largeur à gauche du panneau de détail (mêmes marges que le reste de la page) : les pièces à
-- gauche et à droite, écartées du personnage ; le personnage garde une zone de 342 px de large (la caméra du jeu
-- règle sa taille sur la largeur : plus large, il serait coupé en haut et en bas)
local ARMORY_W, ARMORY_MODEL_W = BODY_W - DETAIL_W - DETAIL_GAP, 342
ns._ARMORY_W, ns._ARMORY_MODEL_W = ARMORY_W, ARMORY_MODEL_W
local function buildArmory(f)
  local a = CreateFrame("Frame", nil, f.body)
  a:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, LIST_TOP)
  a:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", -(DETAIL_W + DETAIL_GAP), 0)
  -- Cadre du personnage, jusqu'à la ligne iLvl en bas : décor de la race sur tout le cadre, personnage,
  -- pièces de 38 px en deux colonnes, armes en bas, case d'enchantement de 19 px à côté de chaque pièce
  local H = a:GetHeight()
  if not (ns.isNum(H) and H > 200) then H = BODY_H + LIST_TOP end
  -- Place pour la ligne iLvl (22 px) sous le cadre : le bas de la ligne tombe au bas du panneau de détail
  H = math.min(520, H - 22)
  local box = CreateFrame("Frame", nil, a)
  box:SetSize(ARMORY_W, H); box:SetPoint("TOPLEFT", a, "TOPLEFT", 0, 0)
  a.box = box
  a.panel = box:CreateTexture(nil, "BACKGROUND", nil, -4); a.panel:SetAllPoints(); a.panel:SetTexture(WHITE)
  a.panel:SetVertexColor(PANEL_RGB[1], PANEL_RGB[2], PANEL_RGB[3], 0.97)
  a.panelEdge = {}
  for k, pt in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 }, { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
    local t = box:CreateTexture(nil, "BORDER"); t:SetTexture(WHITE); t:SetPoint(pt[1]); t:SetPoint(pt[2])
    if pt[3] then t:SetWidth(pt[3]) else t:SetHeight(pt[4]) end
    a.panelEdge[k] = t
  end
  a.bg = raceBackdrop(box, H)
  local top = CreateFrame("Frame", nil, box); top:SetAllPoints(); top:SetFrameLevel(a.bg:GetFrameLevel() + 4)
  a.header = text(top, "GameFontNormal", 13, "medium"); a.header:SetPoint("TOP", 0, -10); a.header:SetJustifyH("CENTER")
  local m = CreateFrame("DressUpModel", nil, box)
  ns.Fade3D(m)
  -- Personnage au centre du cadre, dans une zone de largeur fixe : il y tient en entier, tête et pieds compris
  m:SetPoint("TOP", box, "TOP", 0, -40); m:SetPoint("BOTTOM", box, "BOTTOM", 0, 60); m:SetWidth(ARMORY_MODEL_W)
  m:SetFrameLevel(a.bg:GetFrameLevel() + 4)
  m:EnableMouse(true); pcall(m.EnableMouseWheel, m, true)
  m.facing, m.zoom = 0, 0
  -- Glisser pour tourner le personnage, molette pour zoomer
  m:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
  m:SetScript("OnMouseUp", function(self)
    self.dragX = nil
    -- Double-clic : vue de départ (de face, sans zoom)
    local t = GetTime and GetTime() or 0
    if self.lastUp and t - self.lastUp < 0.35 then
      self.zoom, self.facing = 0, 0; pcall(self.SetUnit, self, "player")
      if self.RefreshCamera then pcall(self.RefreshCamera, self) end
      pcall(self.SetFacing, self, 0)
    end
    self.lastUp = t
  end)
  m:SetScript("OnHide", function(self) self.dragX = nil end)
  -- Double-clic : vue de départ
  m:SetScript("OnMouseWheel", function(self, delta)
    self.zoom = math.max(0, math.min(0.7, (self.zoom or 0) + delta * 0.1))
    -- Revenu à 0 : vue de départ (caméra d'origine, personnage en entier)
    if self.zoom <= 0 then
      pcall(self.SetUnit, self, "player")
      if self.RefreshCamera then pcall(self.RefreshCamera, self) end
      pcall(self.SetFacing, self, self.facing or 0)
    else pcall(self.SetPortraitZoom, self, self.zoom) end
  end)
  m:SetScript("OnUpdate", function(self)
    if not self.dragX then return end
    local x = GetCursorPosition()
    self.facing = self.facing + (x - self.dragX) * 0.012
    self.dragX = x
    pcall(self.SetFacing, self, self.facing)
  end)
  a.model = m
  -- Sous le personnage : une ligne iLvl, part du meilleur possible et pièces au meilleur
  a.summary = text(a, "GameFontHighlightSmall", 11, "medium"); a.summary:SetPoint("TOP", box, "BOTTOM", 0, -8); a.summary:SetJustifyH("CENTER")
  a.halo = box:CreateTexture(nil, "BACKGROUND"); a.halo:Hide()
  a.floor = box:CreateTexture(nil, "BACKGROUND"); a.floor:Hide()
  a.backdrop = box:CreateTexture(nil, "BACKGROUND"); a.backdrop:Hide()
  a.slots = {}
  box.over = CreateFrame("Frame", nil, box)
  box.over:SetAllPoints(box)
  box.over:SetFrameLevel((m:GetFrameLevel() or 1) + 5)
  a.over = box.over
  for _, slot in ipairs(ARMORY_LEFT) do a.slots[slot] = makeSlot(box, slot, "left") end
  for _, slot in ipairs(ARMORY_RIGHT) do a.slots[slot] = makeSlot(box, slot, "right") end
  for _, slot in ipairs(ARMORY_BOTTOM) do a.slots[slot] = makeSlot(box, slot, "bottom") end
  -- Colonnes sur toute la hauteur du cadre : la dernière pièce de chaque colonne sur la même ligne que les armes
  local step = math.min(62, math.max(40, (H - 40 - 38 - 14) / 7))
  for i, slot in ipairs(ARMORY_LEFT) do
    local b = a.slots[slot]; b:SetSize(38, 38); b:SetFrameLevel(box.over:GetFrameLevel()); b:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -40 - (i - 1) * step)
  end
  for i, slot in ipairs(ARMORY_RIGHT) do
    local b = a.slots[slot]; b:SetSize(38, 38); b:SetFrameLevel(box.over:GetFrameLevel()); b:SetPoint("TOPRIGHT", box, "TOPRIGHT", -12, -40 - (i - 1) * step)
  end
  for i, slot in ipairs(ARMORY_BOTTOM) do
    local b = a.slots[slot]; b:SetSize(38, 38); b:SetFrameLevel(box.over:GetFrameLevel()); b:SetPoint("BOTTOM", box, "BOTTOM", (i - 2) * 46, 14)
  end
  -- Mise en page : cadre du personnage, panneau de détail de la pièce choisie à droite (seule vue de la page)
  a.layout = function()
    a:ClearAllPoints()
    a:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, LIST_TOP)
    a:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", -(DETAIL_W + DETAIL_GAP), 0)
    box:SetWidth(ARMORY_W)
    if a.bg and a.bg.fit then pcall(a.bg.fit, ARMORY_W) end
    -- Le panneau de détail à la même hauteur que le cadre
    f.detail:ClearAllPoints()
    f.detail:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", 0, LIST_TOP); f.detail:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, 0)
  end
  a:Hide()
  return a
end

-- Meilleure amélioration de chaque emplacement, et emplacements que BestInGame ne compare pas (verrouillé, main gauche
-- avec une arme à deux mains)
local function bestBySlot()
  local best, skipped = {}, {}
  local ok, list = pcall(ns.BestInGame, ns, 1)
  for _, r in ipairs(ok and list or {}) do
    for _, sl in ipairs(r.group.slots) do best[sl] = r.list[1]; if r.skipped then skipped[sl] = true end end
  end
  return best, skipped
end

-- keepModel : noms d'objets reçus du serveur, le personnage déjà affiché ne change pas (le recharger le fait clignoter)
local function updateArmory(keepModel)
  local a, s, acc = hub.armory, skin(), accent()
  local best, skipped = bestBySlot()
  local advice = {}
  local okA, adv = pcall(ns.EnchantAdvice, ns)
  for _, x in ipairs(okA and adv or {}) do advice[x.slot] = x end
  local nStar = 0
  for slot, b in pairs(a.slots) do
    local link = slotLink(slot)
    if link then
      local id = ns.GetItemID(link)
      local _, q = itemName(id, link)
      local qc = QCOLOR[q or 1] or QCOLOR[1]
      b.icon:SetTexture(itemIcon(id, link)); b.border:SetVertexColor(qc[1], qc[2], qc[3], 1)
      b.ilvl:SetText("") -- niveau d'objet dans l'infobulle (présentation épurée, comme une armurerie)
    else
      b.icon:SetTexture(b.emptyTex); b.border:SetVertexColor(rgb(s.border)); b.ilvl:SetText("")
    end
    local locked = ns.SLOT_NAMES[slot] and ns:IsLocked(slot)
    b.icon:SetDesaturated(locked and true or false)
    local x = advice[slot]
    b.dot:Hide() -- la case « + » à côté de la pièce le dit déjà
    -- Case d'enchantement : l'enchantement posé, ou « + » quand quelque chose d'utile manque
    local e = b.ench
    local box = e and link and ns:EnchantBoxInfo(slot, link, x)
    if box then
      -- Contour à la couleur de l'état (vert : le meilleur, or : mieux possible, rouge : il en manque un) ; ce qu'il
      -- faudrait poser est montré en gris
      if box.icon then e.icon:SetTexture(box.icon); e.icon:SetDesaturated(box.state == "missing"); e.icon:SetAlpha(box.state == "missing" and 0.55 or 1); e.icon:Show() else e.icon:Hide() end
      if box.icon then e.plus:Hide() else e.plus:Show(); e.plus:SetTextColor(0.95, 0.45, 0.4) end
      local c = ns.ENCH_BOX_COLORS[box.state] or ns.ENCH_BOX_COLORS.best
      e.edge:SetVertexColor(c[1], c[2], c[3], 1)
      e.title, e.sub = box.title, box.sub
      e:Show()
    elseif e then
      e:Hide()
    end
    local up = best[slot]
    if locked then b.gain:SetText("verr."); b.gain:SetTextColor(rgb(s.muted)); b.gainBg:Show()
    elseif up then b.gain:SetText(string.format("+%.0f%%", up.pct)); b.gain:SetTextColor(0.3, 1, 0.4); b.gainBg:Show()
    else b.gain:SetText(""); b.gainBg:Hide() end
    -- Étoile comme sur la fiche du jeu : 1er de son emplacement pour ta spé, ou rien de mieux à obtenir (si on a comparé)
    local rank1 = false
    if link then local okR, rr = pcall(ns.SlotRank, ns, link); rank1 = okR and rr == 1 end
    local starred = link and ns.SLOT_NAMES[slot] and (rank1 or (not up and not locked and not skipped[slot])) and true or false
    b.star:SetShown(starred)
    if starred then nStar = nStar + 1 end
    if hub.selKey == "slot:" .. slot then b.glow:SetVertexColor(acc[1], acc[2], acc[3], 0.55); b.glow:Show() else b.glow:Hide() end
  end
  for _, t in ipairs(a.panelEdge or {}) do t:SetVertexColor(rgb(s.border)) end
  local spec = (ns:GetProfile() or {}).name or ""
  local dash = spec:find(" – ", 1, true)
  if dash then spec = spec:sub(dash + #" – ") end
  a.header:SetText(string.format("|cffffd100%s|r  |cffb0b0b0Niveau %d  ·  %s|r", ns:PlayerFullName() or "", UnitLevel("player") or 0, spec))
  if not keepModel then
    -- Page rouverte : personnage de face, sans zoom (un coup de molette en faisant défiler la page le zoomait),
    -- remis à zéro AVANT de poser la caméra (sinon le gros plan d'avant restait)
    if hub.armoryReset then
      hub.armoryReset = false
      a.model.zoom, a.model.facing = 0, 0
    end
    pcall(a.model.SetUnit, a.model, "player")
    -- Sans zoom : caméra d'origine du jeu (personnage en entier) ; zoom seulement s'il a été demandé (molette) :
    -- SetPortraitZoom passe la caméra en gros plan, même à 0
    if (a.model.zoom or 0) <= 0 then
      if a.model.RefreshCamera then pcall(a.model.RefreshCamera, a.model) end
    else
      pcall(a.model.SetPortraitZoom, a.model, a.model.zoom)
    end
    pcall(a.model.SetFacing, a.model, a.model.facing or 0)
  end
  local okP, p = pcall(ns.Progress, ns)
  if okP and p then
    local gs = ns.GearScoreOn() and ns:MyGearScore()
    a.summary:SetText(string.format("iLvl %.1f  ·  %.0f %% du meilleur possible", p.ilvl or 0, p.pct or 0)
      .. (gs and ("  ·  " .. ns.GearScoreText(gs)) or "")
      .. (nStar > 0 and string.format("  ·  |cffffd100★ %d au meilleur|r", nStar) or ""))
    a.summary:SetTextColor(rgb(s.muted))
  end
end

local function OK_GAIN(pct)
  return string.format("|cff4dff66+%.0f %% pour ta spé|r", pct or 0)
end
local function slotDetail(slot)
  local link = slotLink(slot)
  local id = link and ns.GetItemID(link)
  local name, q = nil, 0
  if link then name, q = itemName(id, link) end
  local ilvl = link and ns.GetItemLevel(link)
  local info = { icon = link and itemIcon(id, link) or hub.armory.slots[slot].emptyTex, name = name or (slotLabel(slot) .. " — vide"), q = q,
    kind = slotLabel(slot) .. (ilvl and (" · iLvl " .. ilvl) or ""), tags = {}, lines = {} }
  if not ns.SLOT_NAMES[slot] then
    info.lines[1] = { "Emplacement", "Sans effet sur les caractéristiques : l'addon ne le compare pas." }
    if link then info.secondary = { "Lien dans le chat", function() linkInChat(link) end } end
    setDetail(info)
    return
  end
  local okA, adv = pcall(ns.EnchantAdvice, ns)
  local x
  for _, e in ipairs(okA and adv or {}) do if e.slot == slot then x = e end end
  -- Classement fixe de la pièce portée pour ta spé
  local rt = rankTag(link)
  if rt then info.tags[#info.tags + 1] = rt end
  if x then
    local G, OK = "|cff9a9a9a", "|cff4dff66"
    -- Nom (couleur), effet en clair, nature si elle n'est pas déjà dans le titre, et comment l'avoir
    local function ench(e, color, showKind)
      local st = ns:EnchantStatsText(e)
      local kind = ns:EnchantKind(e)
      local nm = ns:EnchantName(e)
      local t = (color or "") .. nm .. (color and "|r" or "")
      -- Effet en clair seulement s'il dit autre chose que le nom (« Agilité +15 » / « +15 Agilité » : une fois)
      local same = st ~= ""
      for w in tostring(st):gsub("[%+%%]", ""):gmatch("[^%s,]+") do
        if not tostring(nm):lower():find(w:lower(), 1, true) then same = false end
      end
      if st ~= "" and not same then t = t .. "\n" .. G .. st .. "|r" end
      if showKind and kind ~= "Enchantement" then t = t .. "\n" .. G .. kind .. "|r" end
      return t
    end
    local function how(e)
      local ok, h = pcall(ns.EnchantHowTo, ns, e)
      return ok and h and ("\n" .. G .. h .. "|r") or ""
    end
    local word, label = ns:EnchantSlotWord(slot, link)
    local generic = not label:find("^Lunette") and not label:find("^Renfort") and not label:find("^Pièce")
    if x.status == "missing" or x.status == "better" then
      if x.status == "missing" then
        info.tags[#info.tags + 1] = { "Sans " .. word, { 1, 0.35, 0.35 } }
        info.lines[#info.lines + 1] = { label .. " actuel", "|cffff6060Aucun|r", block = true }
      else
        -- (court : « Meilleur possible : enchantement / renfort d'armure » était coupé dans l'étiquette)
        info.tags[#info.tags + 1] = { "Bonus à améliorer", accent() }
        info.lines[#info.lines + 1] = { label .. " actuel", ench(x.cur, nil, generic), block = true }
      end
      -- Un seul conseil : le meilleur si quelqu'un chez toi peut le faire (ou recette simple), sinon le plus facile
      local pick = ns:EnchantPick(x)
      local v = ench(pick, OK, generic) .. how(pick)
      -- Ce qu'il faut : composants (ou l'objet à appliquer) et combien tu en as dans tes sacs et ta banque
      local mats = {}
      local okR, reag = pcall(ns.RecipeReagents, ns, pick.spell, pick.item)
      if okR and reag then
        for _, r in ipairs(reag) do mats[#mats + 1] = r end
      elseif pick.item then
        mats[1] = { id = pick.item, n = 1 }
      end
      -- Composants : une ligne par objet (icône, combien tu en as), clic → recherche à l'hôtel des ventes
      local rows, all, cost, unknown = {}, true, 0, 0
      for _, r in ipairs(mats) do
        local have = ns:OwnedCount(r.id)
        if have < r.n then
          all = false
          local unit = ns:AHPrice(r.id) or ns:VendorPrice(r.id)
          if unit then cost = cost + unit * (r.n - have) else unknown = unknown + 1 end
        end
        rows[#rows + 1] = { id = r.id, n = r.n, have = have }
      end
      info.lines[#info.lines + 1] = { "À faire", v, block = true, mats = #rows > 0 and rows or nil, matsAll = all,
        matsCost = (not all and cost > 0) and cost or nil, matsUnknown = unknown }
    elseif (x.curId or 0) > 0 then
      -- Bonus réellement posé sur la pièce (nom inconnu de la base : « Bonus appliqué »)
      local v = x.cur and ench(x.cur, OK, generic) or (OK .. "Bonus appliqué|r")
      info.lines[#info.lines + 1] = { label, v .. "\n" .. OK .. "✓ Déjà le meilleur que tu puisses avoir|r", block = true }
    end
    -- Rien de posé et rien d'utile à poser (« none ») : on ne parle pas de bonus pour cette pièce
  end
  if ns:IsLocked(slot) then info.tags[#info.tags + 1] = { "Verrouillé", skin().muted } end
  local up = bestBySlot()[slot]
  if up then
    local uid = up.d.id
    local un, uq = itemName(uid)
    local qc = ns.QTEXT[uq or 1] or QCOLOR[1]
    local hex = string.format("|cff%02x%02x%02x", math.floor(qc[1] * 255), math.floor(qc[2] * 255), math.floor(qc[3] * 255))
    local db = ns.DBItem(uid)
    local il = db and db.ilvl
    local v = hex .. un .. "|r\n" .. OK_GAIN(up.pct) .. (il and ("  |cff9a9a9a· iLvl " .. il .. "|r") or "") .. "\n|cff9a9a9a" .. ns:SourceText(up.d) .. "|r"
    -- Objet fabriqué : coût en achetant les composants
    local okC, cl = pcall(ns.CraftTooltipLines, ns, uid)
    if okC and type(cl) == "table" and cl[1] then v = v .. "\n|cff9a9a9a" .. tostring(cl[1][1]) .. " : " .. tostring(cl[1][2]) .. "|r" end
    local price = ns.AHPrice and ns:AHPrice(uid)
    if price then v = v .. "\n|cff9a9a9aÀ l'HV : " .. ns.MoneyText(price) .. "|r" end
    local who = craftersOf(uid)
    if #who > 0 then v = v .. "\n|cff4dff66Peut la fabriquer : " .. table.concat(who, ", ", 1, math.min(#who, 4)) .. "|r" end
    info.lines[#info.lines + 1] = { "Meilleure amélioration", v, block = true, icon = itemIcon(uid), q = uq }
  else
    info.lines[#info.lines + 1] = { "Amélioration", "|cff4dff66✓ Tu portes déjà la meilleure pièce disponible.|r", block = true }
  end
  -- Ce que tu as d'autre pour cet emplacement (sacs, banque vue à ta dernière visite), comparé à la pièce portée
  local okO, own = pcall(ns.OwnedForSlot, ns, slot)
  if okO and type(own) == "table" and #own > 0 then
    local worn = link and (ns:ScoreItem(link, { slot = slot, intrinsic = true }) or 0) or 0
    local t = {}
    for i = 1, math.min(5, #own) do
      local o = own[i]
      local nm, oq = itemName(ns.GetItemID(o.link), o.link)
      local qc = ns.QTEXT[oq or 1] or QCOLOR[1]
      local d = worn > 0 and (o.score - worn) / worn * 100 or nil
      local cmp = (not link and "|cff4dff66+|r ") or (d and d >= 0.5 and string.format("|cff4dff66+%.0f %%|r ", d))
        or (d and d <= -0.5 and string.format("|cffff8080%.0f %%|r ", d)) or ""
      t[#t + 1] = string.format("|cff%02x%02x%02x%s|r  %s|cff9a9a9a· %s|r", math.floor(qc[1] * 255), math.floor(qc[2] * 255), math.floor(qc[3] * 255),
        nm or "?", cmp, ns.Tr(o.where == "bank" and "banque" or "sacs"))
    end
    if #own > 5 then t[#t + 1] = "|cff9a9a9a" .. string.format(ns.FrEn("et %d autres", "and %d more"), #own - 5) .. "|r" end
    info.lines[#info.lines + 1] = { "Tu as aussi", table.concat(t, "\n"), block = true }
  end
  info.primary = { "Voir les BiS", function() hub.filterSlot = slot; ns:ShowHub("upgrades") end }
  info.secondary = { ns:IsLocked(slot) and "Libérer l'emplacement" or "Verrouiller l'emplacement", function() ns:ToggleLock(slot); ns:RefreshHub() end }
  setDetail(info)
end

showDetail = function(d)
  if not d then return setDetail(nil) end
  setDetail(itemDetail(d))
end
ns._HubItemDetail = itemDetail -- (tests)

---------------------------------------------------------------------------
-- Recherche de l'en-tête : la page qui la reçoit
---------------------------------------------------------------------------
local resetScroll
local function searchTarget()
  if hub.page == "settings" or hub.page == "lookup" or hub.page == "bags" or (hub.page == "instances" and not hub.instSel) then return hub.page end
  -- Côté guilde : la recherche reste dans la guilde (membres, ou l'onglet qui sait chercher)
  if hub.page == "guild" then return "guild" end
  -- Sans « Mon personnage », pas de page de recherche d'objets : la recherche va aux membres de la guilde
  if not PAGE_FUNCS.lookup then return "guild" end
  return "lookup"
end
-- Frappe en cours dans la recherche (seule la dernière lance la recherche) ; toute recherche lancée (Échap, croix) et
-- tout changement de page périment celle qui attend
local searchTyped = 0
local function onSearch(q)
  searchTyped = searchTyped + 1
  hub.searchBox.wait = false
  -- Recherche unique (Recherche.lua) : la liste sous la barre. Une page qui ne filtre rien elle-même reste affichée
  hub.find = false
  if ns._FindShow then
    if not ns._FindOwn() then
      hub.find, hub.query = q ~= "" and q or false, nil
      hub.searchBox.count:SetText("")
      return ns._FindShow(q)
    end
    ns._FindShow(q)
  end
  local target = searchTarget()
  if target == "guild" and not (hub.gtab == "crafts" or hub.gtab == "bank" or hub.gtab == "members" or hub.gtab == "gear") then
    hub.gtab, hub.gMember = "members", false
  end
  -- Recherche tapée sur la fiche d'un membre : retour à la liste filtrée
  if target == "guild" and hub.gtab == "members" and q ~= "" then hub.gMember = false end
  if target ~= hub.page then hub.selKey = false end
  hub.page = target -- (sans passer par le changement de page, qui viderait la recherche)
  hub.query = q
  resetScroll()
  ns:ShowHub(target)
end
-- Thème « Officiel » : le champ de saisie du jeu (InputBoxTemplate : Common-Input-Border en trois morceaux), comme la
-- recherche des Talents et du Grimoire
function ns._OffSearch(sb, on)
  local e = rawget(sb, "gameEdge")
  if on and e == nil then
    e = {}
    for i, c in ipairs({ { 0, 0.0625 }, { 0.0625, 0.9375 }, { 0.9375, 1 } }) do
      local t = sb:CreateTexture(nil, "BACKGROUND", nil, 3)
      t:SetTexture("Interface\\Common\\Common-Input-Border"); t:SetTexCoord(c[1], c[2], 0, 0.625); t:SetHeight(22)
      e[i] = t
    end
    e[1]:SetWidth(8); e[1]:SetPoint("LEFT", sb, "LEFT", 0, 0)
    e[3]:SetWidth(8); e[3]:SetPoint("RIGHT", sb, "RIGHT", 0, 0)
    e[2]:SetPoint("LEFT", e[1], "RIGHT"); e[2]:SetPoint("RIGHT", e[3], "LEFT")
    sb.gameEdge = e
  end
  for _, t in ipairs(e or {}) do t:SetShown(on and true or false) end
  return (on and e) and true or false
end
local function styleSearch(sb)
  local s, a = skin(), accent()
  sb.box:SetColors(s.panel, sb.focus and a or s.border)
  if ns._OffSearch(sb, ns._Off and ns._Off.on) then sb.box:SetShown(false) end
  sb:SetTextColor(rgb(s.text))
  sb.hint:SetTextColor(rgb(s.muted))
  -- Invite estompée pendant la saisie (le curseur ne la recouvre plus), compteur de résultats à droite
  sb.hint:SetAlpha(sb.focus and 0.45 or 1)
  local empty = sb:GetText() == ""
  if empty then sb.hint:Show(); sb.clear:Hide(); sb.count:Hide() else sb.hint:Hide(); sb.clear:Show(); sb.count:Show() end
  sb.count:SetTextColor(rgb(s.muted))
  sb.icon:SetVertexColor(rgb(sb.focus and a or s.muted))
end

---------------------------------------------------------------------------
-- Construction de la fenêtre
---------------------------------------------------------------------------
-- Menu : une barre foncée sous la bannière, le même des deux côtés. Icône encadrée, nom dessous, compteur sur le coin de
-- l'icône ; un trait entre deux groupes ; la roue des réglages, à droite. La page ouverte est une languette de la couleur
-- de la page, posée dessus, avec un trait et un losange de la couleur du thème. Au survol : le nom complet, ce qu'on y
-- trouve, les autres pages du même sujet, et ce qu'il y a à y faire (ns._GuildNavInfo, ns._PersoNavInfo).
local buildNav
local function topButton(bar, n)
  local b = CreateFrame("Button", nil, bar)
  local flatB = { BOTTOMLEFT = true, BOTTOMRIGHT = true }
  b:SetSize(n.pin and 50 or 72, NAVBTN_H)
  b.pinned, b.key, b.hover, b.navRowH, b.title, b.iconTex = n.pin or false, n[1], false, NAVBTN_H, n.title or n[2], n[3]
  b.navName = n[2] -- (nom dans la liste de gauche, la roue comprise)
  -- Languette : ouverte en bas, elle recouvre le liseré de la page
  b.edge = roundRect(b, "BACKGROUND", 0, 8, 0, flatB); b.bg = roundRect(b, "BACKGROUND", 1, 7, 1, flatB, 0, -2)
  b.glow = b:CreateTexture(nil, "BORDER"); b.glow:SetTexture(MEDIA .. "glow"); b.glow:SetSize(72, 72)
  b.bar = b:CreateTexture(nil, "ARTWORK"); b.bar:SetTexture(WHITE); b.bar:SetHeight(2)
  b.bar:SetPoint("TOPLEFT", 7, 0); b.bar:SetPoint("TOPRIGHT", -7, 0); b.bar:Hide()
  b.gem = b:CreateTexture(nil, "ARTWORK", nil, 1); b.gem:SetTexture(MEDIA .. "losange"); b.gem:SetSize(11, 11); b.gem:SetPoint("CENTER", b, "TOP", 0, -1)
  b.frame = b:CreateTexture(nil, "ARTWORK", nil, 1); b.frame:SetTexture(WHITE); b.frame:SetSize(28, 28)
  b.frame:SetPoint("TOP", 0, n.pin and -14 or -8)
  b.icon = b:CreateTexture(nil, "ARTWORK", nil, 2); b.icon:SetSize(26, 26); b.icon:SetTexture(n[3]); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.icon:SetPoint("CENTER", b.frame, "CENTER"); b.glow:SetPoint("CENTER", b.frame, "CENTER")
  b.label = text(b, "GameFontHighlight", 12, "medium"); b.label:SetWordWrap(false); b.label:SetText(n.pin and "" or n[2])
  b.label:SetPoint("BOTTOM", 0, 5); b.label:SetJustifyH("CENTER")
  b.badge = CreateFrame("Frame", nil, b); b.badge:SetSize(18, 16); b.badge:SetPoint("CENTER", b.frame, "TOPRIGHT", 3, -2)
  b.badge.box = roundRect(b.badge, "ARTWORK", 0, 7)
  b.badge.text = text(b.badge, "GameFontHighlightSmall", 10, "bold"); b.badge.text:SetPoint("CENTER", 0, 0); b.badge.text:SetJustifyH("CENTER")
  b.badge:Hide()
  b:SetScript("OnClick", function() ns:ShowHub(n[4] or n[1]) end)
  b:SetScript("OnEnter", function(self)
    self.hover = true; ns.StyleNavButton(self)
    if not GameTooltip then return end
    -- Menu déplié : le nom est écrit et les sous-pages sont en onglets sur la page, l'infobulle les cachait (21/12/2026)
    if not (ns.db and ns.db.navCollapsed) then return end
    local st = rawget(self, "sideTab") -- (onglet sur le côté : son nom à droite, comme dans les fenêtres du jeu)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT") -- (liste à gauche : l'infobulle à droite)
    ns.TrAdd(GameTooltip, self.title, 1, 0.82, 0)
    local d = n.desc or NAV_DESC[n[1]]
    if d then ns.TrAdd(GameTooltip, d, 1, 1, 1, true) end
    -- Les autres pages du même sujet : le titre de la page y mène
    for i, v in ipairs(n.views or {}) do
      if v[1] ~= n[1] and HX.viewOn(v[1]) then GameTooltip:AddLine("|T" .. v[3] .. ":16:16:0:0:64:64:5:59:5:59|t  " .. ns.Tr(v[2]), 0.78, 0.82, 0.88) end
    end
    local okI, info = pcall((n[1]:find("^g:") and ns._GuildNavInfo or ns._PersoNavInfo) or function() return {} end)
    if okI and info[n[1]] then ns.TrAdd(GameTooltip, info[n[1]], 0.55, 0.9, 0.55, true) end
    if n.pin then ns.TrAdd(GameTooltip, "Version " .. ns._Version(), 0.6, 0.6, 0.6) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; ns.StyleNavButton(self); if GameTooltip then GameTooltip:Hide() end end)
  return b
end
-- Ce que disent les compteurs du menu de « Mon personnage »
function ns._PersoNavInfo()
  local c = hub.pageCounts or {}
  local function say(n, one, many) return n and (n .. " " .. (n > 1 and many or one)) or nil end
  return { home = say(c.home, "pièce de tes sacs à équiper", "pièces de tes sacs à équiper"), talents = say(c.trainer, "sort à apprendre", "sorts à apprendre"),
    upgrades = say(c.upgrades, "pièce portée hors des 5 meilleures", "pièces portées hors des 5 meilleures"), ah = say(c.ah, "amélioration en vente", "améliorations en vente"),
    profs = say(c.shop, "fabrication dans ta liste de courses", "fabrications dans ta liste de courses") }
end
-- Menu de la fenêtre (rebâti quand une page est éteinte ou rallumée dans les réglages, ou quand la guilde change) ; ses
-- boutons sont gardés. Une seule liste à gauche, par sujet, la roue des réglages en bas : seulement ce qui est allumé.
buildNav = function(f)
  local bar = f.topNav
  bar.sides.all = bar.sides.all or { buttons = {}, seps = {} }
  local side = bar.sides.all
  for _, b in pairs(side.buttons) do b:Hide() end
  for _, l in ipairs(side.seps) do l:Hide() end
  f.navMenu, f.navButtons, f.navSeps = "all", {}, {}
  bar.row, bar.gear = {}, false
  local gap = false
  -- (titres des blocs : seulement si deux au moins ont une page)
  local blocks, at, head = {}, 0, nil
  local list = ns.NavOrdered(guildOnly())
  for _, n in ipairs(list) do
    if n.head then at = at + 1 elseif n[1] and not n.pin and at > 0 and HX.viewOn(n[1]) and HX.forMe(n[1]) then blocks[at] = true end
  end
  local many = 0
  for _ in pairs(blocks) do many = many + 1 end
  local heads = many > 1
  bar.heads = rawget(bar, "heads") or {}
  for _, h in pairs(bar.heads) do h:Hide() end
  for _, n in ipairs(list) do
    -- (sep : un petit espace avec un trait fin entre deux groupes, jamais en tête ni deux de suite)
    if n.head then head, gap = heads and n.head or nil, false
    elseif n.sep then gap = #bar.row > 0 and not heads -- (des blocs : un trait entre eux, pas dedans)
    elseif n[1] and not n.header and HX.viewOn(n[1]) and HX.forMe(n[1]) then
      if not n.pin and head then
        local h = bar.heads[head]
        if not h then
          h = CreateFrame("Frame", nil, bar)
          h.line = h:CreateTexture(nil, "ARTWORK"); h.line:SetTexture(WHITE); h.line:SetHeight(1)
          h.line:SetPoint("TOPLEFT", 0, 0); h.line:SetPoint("TOPRIGHT", 0, 0)
          h.label = text(h, "GameFontHighlight", 13, "bold"); h.label:SetPoint("BOTTOMLEFT", 9, 6); h.label:SetText(head)
          bar.heads[head] = h
        end
        h.line:SetVertexColor(rgb(skin().border, 1)); h.line:SetShown(#bar.row > 0)
        h.label:SetTextColor(rgb(skin().text)); h:Show()
        bar.row[#bar.row + 1] = { head = h }; head, gap = nil, false
      end
      if not n.pin and gap then
        local i = #f.navSeps + 1
        local l = side.seps[i]
        if not l then l = bar:CreateTexture(nil, "ARTWORK"); l:SetTexture(WHITE); l:SetSize(1, 1); side.seps[i] = l end
        l:SetVertexColor(rgb(skin().border, 0.8)); l:Show()
        f.navSeps[i] = l; bar.row[#bar.row + 1] = { sep = l }
      end
      local b = side.buttons[n[1]]
      if not b then b = topButton(bar, n); side.buttons[n[1]] = b end
      b:Show(); f.navButtons[n[1]] = b
      if n.pin then bar.gear = b else gap = false; bar.row[#bar.row + 1] = { b = b } end
    end
  end
  ns._FitTopNav(bar)
  if hub == f then for _, b in pairs(f.navButtons) do ns.StyleNavButton(b) end end
end
ns._BuildNav = buildNav

-- Nouveautés pas encore ouvertes : un point doré sur leur section ou leur bouton du menu, jusqu'à la première visite
-- (clé de section, de page, ou de vue « préfixe:vue »). Ajouter ici les clés de chaque version.
ns.NEW_MARKS = { achievements = true, heritage = true }
function HX.marksSeen() ns.db.marksSeen = type(ns.db.marksSeen) == "table" and ns.db.marksSeen or {}; return ns.db.marksSeen end
function ns.IsNewMark(key) return ns.NEW_MARKS[key] == true and not HX.marksSeen()[key] end
function HX.seeMark(key) if key and ns.NEW_MARKS[key] then HX.marksSeen()[key] = true end end
function HX.dotOn(b)
  if not rawget(b, "newDot") then
    b.newDot = b:CreateTexture(nil, "OVERLAY", nil, 7); b.newDot:SetTexture(MEDIA .. "circle"); b.newDot:SetSize(8, 8)
    b.newDot:SetPoint("CENTER", b, "TOPRIGHT", -4, -4)
  end
  b.newDot:SetVertexColor(1, 0.82, 0.2)
  return b.newDot
end

-- Sections dans l'en-tête : Personnage, Guilde, puis celles des modules (seulement si au moins deux sont là)
function HX.sectionList()
  local out = {}
  -- (le nom du personnage : « Personnage » ne disait rien, 19/12/2026 ; icônes : la classe du personnage, le tabard
  -- blanc de la guilde, demandé le 19/12/2026)
  local me = UnitName and UnitName("player")
  if PAGE_FUNCS.home and not guildOnly() then out[#out + 1] = { key = "perso", label = ns.isStr(me) and me ~= "" and me or "Personnage", icon = ns.ClassIcon and ns.ClassIcon() or ns.LOGO, open = function() return hub.lastPerso or "home" end } end
  if PAGE_FUNCS.guild then out[#out + 1] = { key = "guild", label = "Guilde", icon = ns.GUILD_ICON, open = function() return "guild" end } end
  for _, s in ipairs(HX.sections) do
    if PAGE_FUNCS[s.page] and not s.inPerso and (not s.ok or s.ok()) then out[#out + 1] = { key = s.key, label = s.label, icon = s.icon, open = function() return hub.secView and HX.sectionOf(hub.secView) == s and hub.secView or s.page end } end
  end
  return out
end
ns._HubSections = HX.sectionList
function ns._DrawSections()
  local hd, list = hub.searchBox:GetParent(), HX.sectionList()
  for _, b in pairs(hub.sections) do b:Hide() end
  -- (21/12/2026 : personnage et guilde sont dans le même menu à gauche, plus de bascule dans l'en-tête)
  if hub.navMenu == "all" or #list < 2 then return end
  local cur = hub.side or "perso"
  local prev
  for i = #list, 1, -1 do
    local s = list[i]
    local b = hub.sections[s.key]
    if not b then
      b = makeButton(hd, s.label, 100, 30, function() ns:ShowHub(s.open()) end, "seg")
      b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(18, 18); b.ic:SetPoint("LEFT", 10, 0); b.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      hub.sections[s.key] = b
    end
    b.ic:SetTexture(s.icon)
    if s.icon == ns.LOGO then b.ic:SetTexCoord(0, 1, 0, 1); b.ic:SetSize(22, 22) else b.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92); b.ic:SetSize(18, 18) end
    b.text:ClearAllPoints(); b.text:SetPoint("LEFT", b.ic, "RIGHT", 6, 0)
    local tw = b.text:GetStringWidth()
    b:SetWidth(math.ceil((ns.isNum(tw) and tw > 0 and tw or 70) + 46))
    b:ClearAllPoints()
    if prev then b:SetPoint("RIGHT", prev, "LEFT", -4, 0) else b:SetPoint("RIGHT", hub.searchBox, "LEFT", -14, 0) end
    b:SetActive(cur == s.key)
    HX.dotOn(b):SetShown(ns.IsNewMark(s.key))
    b:Show()
    prev = b
  end
end
-- Ordre des boutons du menu : celui de départ (avec ses traits entre les groupes), ou celui choisi par le joueur
-- (ns.db.navOrder.perso | guild = { clés }, Réglages › Menu) ; alors sans traits, les pages nouvelles à la fin
local NAV_FIXED = { [false] = "home", [true] = "g:overview" } -- (l'accueil de chaque menu)
function ns.NavOrdered(guildMenu)
  if type(guildMenu) == "string" then
    -- (menu fait à l'ouverture : catégories des hauts faits lues dans le jeu)
    for _, s in ipairs(HX.sections) do if s.key == guildMenu then if s.refresh then pcall(s.refresh) end return s.nav end end
    return {}
  end
  local nav = guildMenu and GUILD_NAV or NAV
  local saved = ns.db and ns.db.navOrder and ns.db.navOrder[guildMenu and "guild" or "perso"]
  if type(saved) ~= "table" or #saved == 0 then return nav end
  -- (chaque bloc a son ordre : une page de la guilde ne passe jamais chez le personnage)
  local pos, list, out, block = {}, {}, {}, 0
  for i, k in ipairs(saved) do pos[k] = i end
  for i, n in ipairs(nav) do
    if n.head then block = block + 1; list[#list + 1] = { n = n, i = i, block = block, top = true }
    elseif n.pin or n[1] == NAV_FIXED[guildMenu and true or false] then out[#out + 1] = n -- (l'accueil reste en tête, la roue à droite)
    elseif not n.sep then list[#list + 1] = { n = n, i = i, block = block } end
  end
  table.sort(list, function(a, b)
    if a.block ~= b.block then return a.block < b.block end
    if a.top or b.top then return a.top == true and b.top ~= true end
    local pa, pb = pos[a.n[1]] or (1000 + a.i), pos[b.n[1]] or (1000 + b.i)
    return pa < pb
  end)
  for _, x in ipairs(list) do out[#out + 1] = x.n end
  -- (l'accueil sous le titre de son bloc)
  if out[1] and not out[1].head then for i, n in ipairs(out) do if n.head then table.insert(out, 1, table.remove(out, i)) break end end end
  return out
end
-- Met une page en premier dans le menu (nil : ordre de départ)
function ns.NavMoveFirst(guildMenu, key)
  ns.db.navOrder = ns.db.navOrder or {}
  local side = guildMenu and "guild" or "perso"
  if not key then ns.db.navOrder[side] = nil return end
  local list = {}
  for _, n in ipairs(ns.NavOrdered(guildMenu)) do if n[1] and not n.pin and n[1] ~= NAV_FIXED[guildMenu and true or false] and n[1] ~= key then list[#list + 1] = n[1] end end
  table.insert(list, 1, key)
  ns.db.navOrder[side] = list
end
-- Largeurs : chaque entrée à la taille de son nom, la place qui reste partagée entre toutes
-- Thème « Officiel » (20/12/2026, captures Métiers et Personnage : « exactement cela, tout le contenu et présentation
-- compris ») : le menu en onglets du jeu, debout le long du bord droit de la fenêtre (LargeSideTabButtonTemplate de
-- Blizzard_SharedXML : languette common-sidetab, icône masquée, cadre doré common-sidetab-selected), la roue des
-- réglages seule en bas, comme l'onglet à part de la fenêtre Métiers. Onglet absent du jeu : le menu reste en haut.
function ns._SideTab(b, on)
  local t = rawget(b, "sideTab")
  if not rawget(b, "frame") or (t == nil and not on) then return false end -- (jamais passé en onglet : rien à remettre)
  if on and t == nil then
    local ok, x = pcall(CreateFrame, "Frame", nil, b, "LargeSideTabButtonTemplate")
    t = (ok and x and type(x.Icon) == "table" and type(x.SelectedTexture) == "table") and x or false
    if t then
      if t.EnableMouse then t:EnableMouse(false) end
      t:ClearAllPoints(); t:SetPoint("TOPLEFT")
      t.Icon:SetTexture(b.iconTex)
      t.hov = t:CreateTexture(nil, "OVERLAY", nil, 1)
      if not pcall(t.hov.SetAtlas, t.hov, "common-sidetab-hover", true) then t.hov:SetTexture(nil) end
      t.hov:SetPoint("CENTER")
      local w, h = t:GetSize()
      t.w, t.h = (ns.isNum(w) and w > 10) and w or 60, (ns.isNum(h) and h > 10) and h or 52
    elseif ok and x then x:Hide() end
    b.sideTab = t
  end
  local use = (on and t) and true or false
  if t then t:SetShown(use) end
  b.frame:ClearAllPoints()
  if use then
    b:SetSize(t.w, t.h)
    b.frame:SetPoint("CENTER", t.Icon, "CENTER") -- (la pastille du compteur suit l'icône de l'onglet)
  else
    b:SetHeight(b.navRowH); if b.pinned then b:SetWidth(50) end
    b.frame:SetPoint("TOP", 0, b.pinned and -14 or -8)
  end
  return use
end
-- (20/12/2026, « il n'y a plus aucun menu ? » puis choix « Rangée en haut » : les onglets sur le côté ne sont plus
-- utilisés, le menu reste en haut avec ses noms dans tous les thèmes ; ceux déjà faits sont remis dans la rangée)
function ns._FitSideTabs(bar)
  local off = false
  local any = false
  for _, o in ipairs(bar.row) do if o.b and ns._SideTab(o.b, off) then any = true end end
  if bar.gear then ns._SideTab(bar.gear, off and any) end
  if not any then return false end
  local y = 34
  for _, o in ipairs(bar.row) do
    local e = o.b or o.sep
    e:ClearAllPoints()
    if o.b then
      e:SetPoint("TOPLEFT", hub, "TOPRIGHT", -1, -y); y = y + o.b.sideTab.h + 1
    else e:Hide(); y = y + 10 end
  end
  if bar.gear then bar.gear:ClearAllPoints(); bar.gear:SetPoint("BOTTOMLEFT", hub, "BOTTOMRIGHT", -1, 14) end
  return true
end
-- Menu en liste à gauche (20/12/2026 : « un menu sur la gauche sous forme de liste et sous menu dans la partie de
-- droite dans le haut avec des boutons » ; choix : les deux fenêtres, icône + nom, repliable). La page garde sa largeur
-- (BODY_W) : la fenêtre s'élargit de la liste. Ses entrées : les pages des modules activés (hasPage). Repliée : une
-- colonne d'icônes, le nom au survol (ns.db.navCollapsed).
HX.NAV_OPEN, HX.NAV_SHUT = 184, 52
function HX.navW() return (ns.db and ns.db.navCollapsed) and HX.NAV_SHUT or HX.NAV_OPEN end
ns._NavWidth = HX.navW
-- Place de la fenêtre, de la liste, de la page et de son décor selon la largeur de la liste
function HX.placeNav(f)
  f = f or hub
  if not (f and f.topNav and f.body) then return end
  local nw, bar = HX.navW(), f.topNav
  -- (page sans onglets : pas de bande vide au-dessus d'elle, elle commence sous l'en-tête ; 21/12/2026)
  local th = f.noTabs and 0 or TOPNAV_H
  f:SetWidth(W + nw)
  bar:ClearAllPoints(); bar:SetPoint("TOPLEFT", 1, -HEADER_H - 1); bar:SetPoint("BOTTOMLEFT", 1, 6); bar:SetWidth(nw - 1)
  if bar.motif and bar.motif.Tile then bar.motif:Tile(nw - 1, H - HEADER_H) end
  if bar.shade then bar.shade:ClearAllPoints(); bar.shade:SetPoint("TOPLEFT"); bar.shade:SetPoint("TOPRIGHT"); bar.shade:SetHeight(12) end
  f.body:ClearAllPoints(); f.body:SetPoint("TOPLEFT", nw + PAD, -(HEADER_H + th + (f.noTabs and 18 or 9))); f.body:SetPoint("BOTTOMRIGHT", -PAD, 17)
  local p = f.decor and f.decor.page
  if p then p:ClearAllPoints(); p:SetPoint("TOPLEFT", nw + 8, -(HEADER_H + th + (f.noTabs and 10 or 1))); p:SetPoint("BOTTOMRIGHT", -8, 6) end
end
-- Autres pages du même sujet, en onglets au-dessus de la page (pas sur une fiche, qui a « ← Retour ») ; une seule vue
-- possible, les autres coupées avec leur module ou masquées : pas d'onglets
function HX.tabEntry()
  if hub.toolFirst or hub.page == "settings" then return nil end
  local entry = HX.entryOf(HX.curKey())
  if not (entry and entry.views) then return nil end
  local n = 0
  for i in ipairs(entry.views) do if HX.tabOn(entry, i) then n = n + 1 end end
  return n >= 2 and entry or nil
end
-- Onglet montré : sa page est allumée, ou c'est celle où l'on est (ouverte par une commande)
function HX.tabOn(entry, i)
  local k = entry.views[i][1]
  local cur = HX.curKey()
  return HX.viewOn(k) or (viewOk(k) and (k == cur or k == HX.ALIAS[cur]))
end
function HX.fitTabs()
  local none = HX.tabEntry() == nil and hub.page ~= "settings" -- (Réglages : ses cinq onglets, HubConfort.lua)
  if none ~= (hub.noTabs or false) then hub.noTabs = none; HX.placeNav(hub) end
end
ns._PlaceNav = HX.placeNav
-- Bouton qui replie ou déplie la liste, en bas
function HX.navToggle(bar)
  local t = rawget(bar, "toggle")
  if not t then
    t = CreateFrame("Button", nil, bar); t:SetSize(26, 22)
    t.text = text(t, "GameFontHighlight", 14, "bold"); t.text:SetPoint("CENTER")
    t:SetScript("OnClick", function()
      ns.db.navCollapsed = not ns.db.navCollapsed or nil
      HX.placeNav(); ns._FitTopNav(bar)
      if hub and hub.IsShown and hub:IsShown() and ns.RefreshHub then pcall(ns.RefreshHub, ns) end
    end)
    t:SetScript("OnEnter", function(self)
      self.text:SetTextColor(rgb(accent()))
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); ns.TrAdd(GameTooltip, ns.db.navCollapsed and "Déplier le menu" or "Replier le menu", 1, 0.82, 0); GameTooltip:Show()
    end)
    t:SetScript("OnLeave", function(self) self.text:SetTextColor(rgb(skin().muted)); GameTooltip:Hide() end)
    bar.toggle = t
  end
  t.text:SetText(ns.db.navCollapsed and "»" or "«"); t.text:SetTextColor(rgb(skin().muted))
  return t
end
function ns._FitTopNav(bar)
  if ns._FitSideTabs(bar) then return end
  local open = not (ns.db and ns.db.navCollapsed)
  local nw = HX.navW()
  -- Hauteur d'une ligne : 32 au plus, moins s'il le faut pour que tout tienne (tous les sujets allumés)
  local nB, nS = 0, 0
  local HEADH = open and 30 or 8 -- (titre d'un bloc ; menu replié : son trait seul)
  for _, o in ipairs(bar.row) do if o.b then nB = nB + 1 else nS = nS + (o.head and HEADH + 4 or 10) end end
  local room = H - HEADER_H - 8 - (open and 44 or 70) - nS -- (déplié : la roue et la flèche sur la même ligne)
  local ROW = math.max(22, math.min(open and 32 or 36, math.floor(room / math.max(1, nB)) - 2))
  ROW = ROW - ROW % 2 -- (paire : la pastille du compteur reste nette)
  local IC = ROW >= 28 and 22 or ROW >= 24 and 20 or 18
  local function shape(b)
    b:SetSize(nw - 10, ROW)
    b.frame:ClearAllPoints(); b.frame:SetSize(IC + 2, IC + 2); b.icon:SetSize(IC, IC)
    if open then b.frame:SetPoint("LEFT", 8, 0) else b.frame:SetPoint("CENTER", 0, 0) end
    b.label:ClearAllPoints(); b.label:SetJustifyH("LEFT")
    b.label:SetPoint("LEFT", b.frame, "RIGHT", 9, 0); b.label:SetPoint("RIGHT", b, "RIGHT", -6, 0)
    b.label:SetText(open and ns.Tr(b.navName or "") or ""); b.label:SetShown(open)
    b.bar:ClearAllPoints(); b.bar:SetPoint("TOPLEFT", 0, -5); b.bar:SetPoint("BOTTOMLEFT", 0, 5); b.bar:SetWidth(3)
    b.gem:SetShown(false); b.gem.SetShown = function() end -- (pas de losange dans la liste)
    b.glow:SetSize(56, 56)
    -- Compteur et point de nouveauté au bout de la ligne (sur l'icône, ils couvraient le nom) ; menu replié : à son coin
    b.badge:ClearAllPoints()
    if open then b.badge:SetPoint("RIGHT", b, "RIGHT", -8, 0) else b.badge:SetPoint("CENTER", b.frame, "TOPRIGHT", 2, -3) end
    local dot = rawget(b, "newDot")
    if dot then
      dot:ClearAllPoints()
      if not open then dot:SetPoint("CENTER", b.frame, "TOPRIGHT", 0, -2)
      elseif b.badge:IsShown() then dot:SetPoint("RIGHT", b.badge, "LEFT", -6, 0) else dot:SetPoint("RIGHT", b, "RIGHT", -12, 0) end
    end
  end
  local y = 8
  for _, o in ipairs(bar.row) do
    if o.b then
      shape(o.b); o.b:ClearAllPoints(); o.b:SetPoint("TOPLEFT", 5, -y); y = y + ROW + 2
    elseif o.head then
      local first = y == 8
      local hh = (first and (open and 28 or 0)) or HEADH
      o.head:ClearAllPoints(); o.head:SetSize(nw - 10, math.max(1, hh)); o.head:SetPoint("TOPLEFT", 5, first and -2 or -(y + 4))
      o.head.label:SetShown(open); y = first and (open and 32 or y) or y + hh + 4
    else
      o.sep:ClearAllPoints(); o.sep:SetSize(nw - 28, 1); o.sep:SetPoint("TOPLEFT", 14, -(y + 4)); o.sep:Show(); y = y + 10
    end
  end
  local t = HX.navToggle(bar)
  t:ClearAllPoints()
  if bar.gear then
    shape(bar.gear); bar.gear:ClearAllPoints(); bar.gear:SetPoint("BOTTOMLEFT", 5, open and 8 or 32)
    if open then bar.gear:SetWidth(nw - 46) end
  end
  if open then t:SetPoint("BOTTOMRIGHT", -8, 8 + (ROW - 22) / 2) else t:SetPoint("BOTTOM", 0, 6) end
  t:Show()
end

function ns._Version()
  return (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or ""
end
-- Côté guilde : l'insigne et ton nom, dans la bannière, ouvrent ta fiche (une étiquette le dit, au bout de ton nom)
function ns._SheetButton(f, hd)
  local b = CreateFrame("Button", nil, hd)
  b:SetPoint("TOPLEFT", hd.medal, "TOPLEFT"); b:SetSize(300, 56)
  b.hover, b.on = false, false
  local c = CreateFrame("Frame", nil, b); c:SetSize(70, 18); c:SetPoint("LEFT", hd.tagline, "RIGHT", 8, 0)
  c.box = box(c, "BACKGROUND", 6)
  c.text = text(c, "GameFontHighlightSmall", 11, "medium"); c.text:SetPoint("LEFT", 9, 0); c.text:SetWordWrap(false); c.text:SetText("Ma fiche")
  b.chip = c
  function b:Restyle()
    local s, a = skin(), accent()
    local lit = self.hover or self.on
    c.box:SetColors(lit and s.hover or s.row, lit and a or s.border)
    c.text:SetTextColor(rgb(self.on and a or s.text))
    hd.medal:SetVertexColor(1, 1, 1); hd.glow:SetVertexColor(a[1], a[2], a[3], lit and 0.4 or (s.flat and 0 or 0.22))
    hd.tagline:SetTextColor(rgb(lit and s.text or s.muted))
  end
  -- Largeur : jusqu'au bout de l'étiquette (le nom de la guilde, au-dessus, en fait partie)
  function b:Update(shown)
    self.on = hub.page == "guild" and ns._GuildPageKey() == "g:me"
    self:SetShown(shown and true or false)
    if not shown then return end
    local w1, w2 = hd.tagline:GetStringWidth(), c.text:GetStringWidth()
    w1, w2 = ns.isNum(w1) and w1 or 130, ns.isNum(w2) and w2 or 50
    c:SetWidth(math.ceil(w2 + 18))
    self:SetWidth(math.ceil(56 + 15 + w1 + 8 + w2 + 18))
    self:Restyle()
  end
  b:SetScript("OnClick", function() ns:ShowHub("g:me") end)
  b:SetScript("OnEnter", function(self)
    self.hover = true; self:Restyle()
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    local n = ns._GuildEntry("g:me")
    ns.TrAdd(GameTooltip, n[2], 1, 0.82, 0); ns.TrAdd(GameTooltip, n.desc, 1, 1, 1, true); GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Restyle(); GameTooltip:Hide() end)
  -- La fenêtre se déplace toujours en tirant la bannière, ici aussi
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function() hd:GetScript("OnDragStart")(hd) end)
  b:SetScript("OnDragStop", function() hd:GetScript("OnDragStop")(hd) end)
  b:Hide()
  f.sheetButton = b
end
-- Décor : le tour et le menu foncés, la page en carte claire posée dessus, la bande de son titre un ton au-dessus ; dans
-- la page, une colonne foncée (ns._Well). Tout est peint sur la fenêtre, sous les pages.
function ns._BuildDecor(f)
  local p = CreateFrame("Frame", nil, f)
  p:SetPoint("TOPLEFT", 8, -(HEADER_H + TOPNAV_H + 1)); p:SetPoint("BOTTOMRIGHT", -8, 6)
  local st = CreateFrame("Frame", nil, p)
  st:SetPoint("TOPLEFT", 1, -1); st:SetPoint("TOPRIGHT", -1, -1); st:SetHeight(43)
  local w = CreateFrame("Frame", nil, p); w:SetPoint("TOPLEFT"); w:SetSize(10, 10)
  local d = { page = p, strip = st, well = w, stripOn = false, wellOn = false, k = 1 }
  d.card = box(f, "BACKGROUND", 9, p, 2)
  d.band = roundRect(f, "BACKGROUND", 4, 8, 0, { BOTTOMLEFT = true, BOTTOMRIGHT = true }, 0, 0, st)
  d.line = f:CreateTexture(nil, "BACKGROUND", nil, 5); d.line:SetTexture(WHITE); d.line:SetHeight(1)
  d.line:SetPoint("BOTTOMLEFT", st, "BOTTOMLEFT"); d.line:SetPoint("BOTTOMRIGHT", st, "BOTTOMRIGHT")
  d.wellBox = box(f, "BACKGROUND", 8, w, 5)
  d.wellMotif = ns._Motif(f, "BACKGROUND", 7); d.wellMotif:SetPoint("TOPLEFT", w, "TOPLEFT", 3, -3); d.wellMotif:SetPoint("BOTTOMRIGHT", w, "BOTTOMRIGHT", -3, 3)
  f.decor = d
end
-- Couleurs du décor. d.k (1 : pleine) : sa force ; la fenêtre transparente en déplacement l'efface, pour voir le jeu au
-- travers (des fonds empilés la rendaient presque opaque)
function ns._PaintDecor()
  local d, s, a = hub.decor, skin(), accent()
  local t = ns._Tones()
  local k, well = d.k, d.wellOn
  if s.official then
    -- Thème « Officiel » : la page et sa colonne en zones intérieures du jeu, sans bande ni treillis
    d.card:Inset(true); d.wellBox:Inset(well and true or false)
    d.band:SetShown(false); d.line:SetShown(false); d.wellMotif:SetShown(false)
    if not well then d.wellBox.border:SetShown(false); d.wellBox.fill:SetShown(false) end
    return
  end
  d.card:Inset(false); d.wellBox:Inset(false)
  for _, x in ipairs({ { d.card.border, true, s.border }, { d.card.fill, true, t.card }, { d.band, d.stripOn, t.strip },
                       { d.wellBox.border, well, s.border }, { d.wellBox.fill, well, t.well } }) do
    x[1]:SetShown(x[2] and true or false)
    if x[2] then x[1]:SetColor(rgb(x[3], k)) end
  end
  d.line:SetShown(d.stripOn); d.line:SetVertexColor(rgb(s.border, k))
  d.wellMotif:SetShown(well); d.wellMotif:SetVertexColor(a[1], a[2], a[3], 0.045 * k)
end
-- Colonne foncée de la page, posée autour d'un cadre ; sans cadre : pas de colonne
function ns._Well(rel, l, t, r, b)
  local d = hub.decor
  d.wellOn = rel and true or false
  if rel then
    d.well:ClearAllPoints()
    d.well:SetPoint("TOPLEFT", rel, "TOPLEFT", l, t); d.well:SetPoint("BOTTOMRIGHT", rel, "BOTTOMRIGHT", r, b)
    d.wellMotif:Tile(d.well:GetWidth(), d.well:GetHeight())
  end
  ns._PaintDecor()
end
-- Entrée du menu : la page ouverte en languette claire, plus discrète au survol
function ns.StyleNavButton(b)
  local cur = HX.entryOf(HX.curKey())
  local on = cur ~= nil and cur[1] == b.key
  local s, a, t = skin(), accent(), ns._Tones()
  local lit = on or b.hover
  local st = rawget(b, "sideTab")
  local side = st and st:IsShown()
  for _, x in ipairs({ b.frame, b.icon, b.label }) do x:SetShown(not side) end
  if side then -- (onglet du jeu : cadre doré sur l'onglet ouvert, lueur au survol)
    for _, x in ipairs({ b.bg, b.edge, b.bar, b.glow, b.gem }) do x:SetShown(false) end
    st.SelectedTexture:SetShown(on and true or false); st.hov:SetShown(b.hover and not on)
    st.Icon:SetDesaturated(false); st.Icon:SetAlpha(1)
    b.badge.box:SetColor(rgb(a)); b.badge.text:SetTextColor(0.1, 0.08, 0.04)
    return
  end
  if on then b.bg:SetColor(rgb(hub.decor.stripOn and t.strip or t.card)); b.edge:SetColor(rgb(s.border))
  elseif b.hover then b.bg:SetColor(rgb(t.well)); b.edge:SetColor(rgb(s.border, 0.55)) end
  b.bg:SetShown(lit); b.edge:SetShown(lit)
  -- (21/12/2026 : ligne sobre ; trait doré à gauche et fond léger pour la page ouverte, fond plus léger au survol, ni
  -- lueur ni cadre autour de l'icône)
  b.bar:SetVertexColor(rgb(a)); b.bar:SetShown(on); b.glow:SetShown(false)
  b.gem:SetShown(false)
  b.frame:SetVertexColor(0, 0, 0, 0)
  b.icon:SetAlpha(lit and 1 or 0.78)
  b.label:SetTextColor(rgb(on and a or (b.hover and s.text or t.label)))
  b.badge.box:SetColor(rgb(a)); HX.ink(b.badge.text, true)
end
-- Fenêtre transparente quand ton personnage se déplace (demandé le 10/12/2026), pour suivre le jeu derrière : à pied,
-- à monture, à la nage. Même principe que l'option de la carte du monde du jeu qui s'efface en mouvement
-- (PlayerMovementFrameFader de Blizzard). La souris dessus ne la remet pas pleine tant que tu bouges (demandé le
-- 10/12/2026). Pleine en vol de taxi (UnitOnTaxi) et sur un zeppelin ou un bateau (IsPlayerMoving ne compte que tes
-- propres pas), pour s'en servir pendant le voyage.
local MOVE_ALPHA, FADE_SPEED = 0.35, 4 -- opacité en déplacement ; passage en un quart de seconde
-- Personnages en 3D : la transparence de la fenêtre ne leur parvient pas (capture du 11/12/2026 : fenêtre pâle,
-- personnages pleins). Chacun reçoit la sienne : ModelSceneActor:SetAlpha et Model:SetModelAlpha (API de Forever,
-- FrameAPIModelSceneFrameActorBaseDocumentation.lua et SimpleModelAPIDocumentation.lua).
local models3D = setmetatable({}, { __mode = "k" })
local function alpha3D(obj, a)
  if obj.SetModelAlpha then pcall(obj.SetModelAlpha, obj, a) elseif obj.SetAlpha then pcall(obj.SetAlpha, obj, a) end
end
-- obj : un personnage de scène (frame : sa scène) ou un cadre de modèle, suivi seulement s'il est dans la fenêtre ; renvoie obj
function ns.Fade3D(obj, frame)
  local top = _G.WFOHubFrame
  if type(obj) ~= "table" or not top then return obj end
  local p = frame or obj
  for _ = 1, 40 do
    if type(p) ~= "table" then break end
    if p == top then models3D[obj] = true; alpha3D(obj, top.moveA or 1); return obj end
    local ok, up = pcall(p.GetParent, p)
    p = ok and up or nil
  end
  return obj
end
local function fade3D(a) for obj in pairs(models3D) do alpha3D(obj, a) end end
local function moving() return IsPlayerMoving and IsPlayerMoving() and not (UnitOnTaxi and UnitOnTaxi("player")) or false end
-- Réglages › Apparence : opacité choisie pour la fenêtre (100 % par défaut)
local function baseAlpha()
  local v = ns.Confort and tonumber(ns:Confort("hubAlpha")) or 100
  return math.max(0.5, math.min(1, (v or 100) / 100))
end
ns._HubBaseAlpha = baseAlpha
local function moveAlpha(f)
  local base = baseAlpha()
  if ns.opts and ns.opts.fadeMoving == false then return base end
  if not moving() then return base end
  return math.min(base, MOVE_ALPHA)
end
local function setupMoveFade(f)
  -- Cadre enfant : son OnUpdate ne tourne que fenêtre ouverte, et seulement pendant un déplacement ou un fondu
  local m = CreateFrame("Frame", nil, f)
  local function step(self, elapsed)
    local want, cur = moveAlpha(f), f.moveA or 1
    local d = (tonumber(elapsed) or 0) * FADE_SPEED
    if cur < want then cur = math.min(want, cur + d) elseif cur > want then cur = math.max(want, cur - d) end
    if cur ~= f.moveA then
      f.moveA = cur; f:SetAlpha(cur); fade3D(cur)
      f.decor.k = math.max(0, (cur - MOVE_ALPHA) / (1 - MOVE_ALPHA))
      if hub then ns._PaintDecor() end
    end
    if cur == want and not moving() then self:SetScript("OnUpdate", nil) end
  end
  m:SetScript("OnEvent", function(self) self:SetScript("OnUpdate", step) end)
  m:RegisterEvent("PLAYER_STARTED_MOVING"); m:RegisterEvent("PLAYER_STOPPED_MOVING")
  f:HookScript("OnShow", function() m:SetScript("OnUpdate", step) end)
  f.RefreshAlpha = function() m:SetScript("OnUpdate", step) end
  f:HookScript("OnHide", function() f.moveA = 1; if f.decor then f.decor.k = 1 end; f:SetAlpha(1); fade3D(1); m:SetScript("OnUpdate", nil) end)
  f.moveA, f.moveFader = 1, m
end

local function build()
  local f = CreateFrame("Frame", "WFOHubFrame", UIParent)
  f:SetSize(W, H)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  if f.SetToplevel then f:SetToplevel(true) end
  f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
  f:Hide()
  tinsert(UISpecialFrames, "WFOHubFrame")
  setupMoveFade(f)
  -- Fenêtre fermée : ses menus déroulants aussi (emplacement, choix, spé)
  f:HookScript("OnHide", function()
    if slotMenu then slotMenu:Hide() end
    if ns._CloseChoiceMenu then ns._CloseChoiceMenu() end
    if ns._specMenu then ns._specMenu:Hide() end
  end)
  -- Champs lus avant d'être remplis (false plutôt que nil)
  f.selKey, f.selData, f.detailOn, f.detailEmpty, f.thumb = false, false, false, false, false
  f.detailShown = false
  f.moving = false -- (déplacée dès l'appui : Réglages › Fenêtres FORGEVER)
  f.attOpen = {} -- harmonisations : chaînes dépliées
  f.availWeek = 0 -- disponibilités : semaine affichée (0 = celle-ci)
  -- Donjons (instance choisie, filtre), objets à venir, banque de guilde (vue)
  f.instSel, f.instMine, f.instFilter, f.upMine, f.gbView = false, false, "level", true, "content"
  f.armoryReset = true
  f.showcase, f.gShowPage, f.showRank = false, 1, false -- aperçu 3D de la guilde (cadre, page, ordre de la rangée)
  f.gmap, f.gMapID = false, false -- carte de la guilde (cadre, carte affichée)
  f.gpvp = false -- classement JcJ de la guilde (HubGuildePvp.lua)
  f.instTab, f.instBoss, f.instReveal = "boss", false, false -- (instReveal : quête demandée par la recherche, à montrer)
  f.profSel, f.talTab, f.fontPending, f.fontsReady = false, nil, false, false
  f.profTab, f.costOpen, f.profSrc = false, false, false -- métiers : onglet, coûts dépliés, source des recettes
  f.profView, f.profSlot, f.costSel, f.costSkill, f.costUnknown = false, false, false, false, false -- maîtres/campement, faveur, coûts
  f.ahFor = false -- HV : améliorations pour un autre de tes personnages
  f.settingsView, f.kept = false, false -- page Réglages (HubConfort.lua) ; cadre à zone de texte de la page affichée
  f.find = false -- mot cherché dans toute l'addon (Recherche.lua), quand la page affichée ne filtre rien elle-même
  f.tmogQuery, f.tmogQuality = false, false -- page Transmogrification : recherche, qualité
  f.craftView, f.cbQuery, f.lineIcon = false, false, false -- page Métiers (HubMetiers.lua) : cadre, recherche, icône du titre
  f.homeView, f.homeHere, f.noTabs = false, false, false -- accueil (HubAccueil.lua) ; page sans onglets
  f.craftViews, f.bankGrids = {}, {} -- page Métiers et quadrillage de banque : un cadre par côté de la fenêtre
  f.toolFirst, f.titleX = false, 0 -- premier bouton à gauche du titre (« ← Retour »), place de l'icône du titre
  f.gAllLevels, f.gEvView, f.gCraftView, f.gGearAll, f.gRecipes, f.gOpenT, f.gSpecAll, f.gRole = false, false, false, false, false, {}, false, false
  f.gResAll, f.gResView, f.gResId = false, false, false
  f.crateView, f.writMine = false, false
  f.instView, f.instOff, f.bossOff, f.lootOff, f._portraitRedraw, f.instQuest = false, 0, 0, 0, false, false
  f.instSort, f.instFold, f.instOrder = false, false, false
  f.ahVendor, f.board, f.ahSlot, f.ahType, f.bankGrid, f.gbTab, f.gbWho = false, false, false, false, false, 1, false
  -- Sacs et banque : vue (personnages, banque en quadrillage ou en liste, historique), personnage et onglet de sa banque
  f.bagView, f.pbWho, f.pbTab, f.bankGridSrc, f.typeGrid = false, false, 1, false, false
  f.talBuild = false
  f.trainerAt, f.trainerN, f.pageCounts = false, 0, false -- compteurs du menu (sorts à apprendre gardés 5 s)
  f.auditToken, f.shots, f.lastShot, f.lastShotT = 0, 0, false, 0
  f.gFilter, f.gSort, f.gMember, f.gMaxOnly = false, "ilvl", false, false -- guilde : filtre, tri, fiche ouverte
  shadow(f)
  f.frameBox = box(f, "BACKGROUND", 10)
  ns._BuildDecor(f)

  -- Bannière : ciel étoilé, médaillon, nom, recherche et boutons
  local hd = CreateFrame("Frame", nil, f)
  hd:SetPoint("TOPLEFT", 1, -1); hd:SetPoint("TOPRIGHT", -1, -1); hd:SetHeight(HEADER_H)
  hd:EnableMouse(true); hd:RegisterForDrag("LeftButton")
  hd:SetScript("OnDragStart", function() if not f.moving then f:StartMoving() end end)
  hd:SetScript("OnDragStop", function()
    f.moving = false
    f:StopMovingOrSizing()
    local p, _, rp, x, y = f:GetPoint()
    ns.db.hubPos = { p, rp, x, y }
  end)
  -- Réglages › Fenêtres FORGEVER : la fenêtre suit la souris dès l'appui
  hd:SetScript("OnMouseDown", function(_, btn) if btn == "LeftButton" and ns:ConfortOn("dragInstant") then f.moving = true; f:StartMoving() end end)
  hd:SetScript("OnMouseUp", function() if f.moving then hd:GetScript("OnDragStop")(hd) end end)
  f.header = hd
  -- Un seul fond : coins du haut arrondis, bas droit ; sa dernière ligne reste au liseré (rien ne se superpose)
  hd.base = roundRect(hd, "BACKGROUND", 2, 9, 0, { BOTTOMLEFT = true, BOTTOMRIGHT = true }, 0, 1)
  hd.art = hd:CreateTexture(nil, "BACKGROUND", nil, 3); hd.art:SetTexture(MEDIA .. "stars")
  hd.art:SetPoint("TOPLEFT", 0, 0); hd.art:SetPoint("BOTTOMRIGHT", 0, 0)
  hd.art:SetTexCoord(0, 1, 0, HEADER_H / ((W - 2) * 128 / 1024))
  hd.fadeL = fade(hd, "BACKGROUND", 4, "right"); hd.fadeL:SetPoint("TOPLEFT"); hd.fadeL:SetPoint("BOTTOMLEFT"); hd.fadeL:SetWidth(440)
  -- Côté guilde : une lueur de la couleur de son tabard, et son emblème en filigrane
  hd.tint = fade(hd, "BACKGROUND", 5, "right"); hd.tint:SetPoint("TOPLEFT", 8, 0); hd.tint:SetPoint("BOTTOMLEFT", 8, 1); hd.tint:SetWidth(560)
  hd.ghost = hd:CreateTexture(nil, "BACKGROUND", nil, 6); hd.ghost:SetSize(126, 75); hd.ghost:SetPoint("CENTER", hd, "LEFT", 440, 0); hd.ghost:Hide()
  hd.fadeB = fade(hd, "BACKGROUND", 7, "up"); hd.fadeB:SetPoint("BOTTOMLEFT"); hd.fadeB:SetPoint("BOTTOMRIGHT"); hd.fadeB:SetHeight(28)
  hd.line = hd:CreateTexture(nil, "ARTWORK"); hd.line:SetTexture(WHITE); hd.line:SetHeight(1)
  hd.line:SetPoint("BOTTOMLEFT", 0, 0); hd.line:SetPoint("BOTTOMRIGHT", 0, 0)
  hd.glow = hd:CreateTexture(nil, "ARTWORK", nil, 0); hd.glow:SetTexture(MEDIA .. "glow"); hd.glow:SetSize(90, 90); hd.glow:SetPoint("CENTER", hd, "LEFT", 36, 0)
  hd.medal = hd:CreateTexture(nil, "ARTWORK", nil, 1); hd.medal:SetTexture(MEDIA .. "medallion"); hd.medal:SetSize(40, 40); hd.medal:SetPoint("CENTER", hd, "LEFT", 36, 0)
  -- Côté « Mon personnage » : le médaillon FORGEVER (Media\logo_big.tga, 128 × 128) à la place du cadre
  hd.logo = hd:CreateTexture(nil, "ARTWORK", nil, 2); hd.logo:SetTexture(MEDIA .. "logo_big"); hd.logo:SetSize(46, 46)
  hd.logo:SetPoint("CENTER", hd.medal, "CENTER")
  -- Côté guilde : le tabard de la guilde à la place du logo (fond rond à sa couleur, emblème par-dessus)
  hd.tabBg = hd:CreateTexture(nil, "ARTWORK", nil, 2); hd.tabBg:SetTexture(MEDIA .. "circle"); hd.tabBg:SetSize(42, 42)
  hd.tabBg:SetPoint("CENTER", hd.medal, "CENTER"); hd.tabBg:Hide()
  hd.emblem = hd:CreateTexture(nil, "ARTWORK", nil, 3); hd.emblem:SetSize(32, 32); hd.emblem:SetPoint("CENTER", hd.medal, "CENTER")
  hd.emblem:Hide()
  hd.brand = text(hd, "GameFontNormal", 17, "bold"); hd.brand:SetPoint("LEFT", hd.medal, "RIGHT", 12, 8); hd.brand:SetText("FORGEVER")
  hd.tagline = text(hd, "GameFontHighlightSmall", 11); hd.tagline:SetPoint("TOPLEFT", hd.brand, "BOTTOMLEFT", 1, -4)
  f.title, f.subtitle = hd.brand, hd.tagline
  ns._SheetButton(f, hd)
  -- Numéro de version, à côté de « FORGEVER » : clic, les nouveautés de cette version (WhatsNew.lua)
  f.version = text(hd, "GameFontHighlightSmall", 11); f.version:SetPoint("BOTTOMLEFT", hd.brand, "BOTTOMRIGHT", 9, 2)
  f.version:SetText("Version " .. ns._Version())
  f.versionButton = CreateFrame("Button", nil, hd); f.versionButton:SetAllPoints(f.version)
  f.versionButton:SetScript("OnClick", function() if ns.ShowUpdateNotes then ns:ShowUpdateNotes() end end)
  f.versionButton:SetScript("OnEnter", function(b)
    f.version:SetTextColor(rgb(accent()))
    GameTooltip:SetOwner(b, "ANCHOR_BOTTOM"); ns.TrAdd(GameTooltip, "Nouveautés de cette version"); GameTooltip:Show()
  end)
  f.versionButton:SetScript("OnLeave", function() f.version:SetTextColor(rgb(skin().muted)); GameTooltip:Hide() end)
  -- Côté guilde, à la place du numéro de version : le nom de la guilde (tel quel, jamais traduit)
  hd.guild = hd:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  setFont(hd.guild, "medium", 15); hd.guild:SetJustifyH("LEFT"); hd.guild:SetWordWrap(false); hd.guild:SetWidth(330)
  allTexts[hd.guild] = { "medium", 15 }
  hd.guild:SetPoint("BOTTOMLEFT", hd.brand, "BOTTOMRIGHT", 12, 1); hd.guild:Hide()
  -- Spé du personnage, bien en vue à côté de son nom : clic → menu des spés (« Automatique » en tête)
  local sp = CreateFrame("Button", nil, hd)
  sp:SetSize(140, 18)
  sp:SetPoint("LEFT", hd.tagline, "RIGHT", 8, 0)
  sp.box = box(sp, "BACKGROUND", 6)
  sp.text = text(sp, "GameFontHighlightSmall", 11, "medium"); sp.text:SetPoint("LEFT", 9, 0); sp.text:SetWordWrap(false)
  sp.tag = text(sp, "GameFontHighlightSmall", 10); sp.tag:SetPoint("LEFT", sp.text, "RIGHT", 6, 0); sp.tag:SetWordWrap(false)
  sp.arrow = text(sp, "GameFontHighlightSmall", 7); sp.arrow:SetPoint("RIGHT", -8, 0); sp.arrow:SetText("▼")
  function sp:Restyle()
    local s, a = skin(), accent()
    self.box:SetColors(self.hover and s.hover or s.row, a)
    self.text:SetTextColor(rgb(s.text))
    self.tag:SetTextColor(rgb(self.auto and s.muted or a))
    self.arrow:SetTextColor(rgb(self.hover and a or s.muted))
  end
  function sp:Update(st)
    self.st, self.auto = st, st.auto
    self.text:SetText(st.short)
    self.tag:SetText(st.auto and "auto" or "choisie")
    local w1, w2 = self.text:GetStringWidth(), self.tag:GetStringWidth()
    w1, w2 = ns.isNum(w1) and w1 or 90, ns.isNum(w2) and w2 or 30
    self:SetWidth(math.ceil(9 + w1 + 6 + w2 + 22))
    self:Restyle()
  end
  sp:SetScript("OnEnter", function(self)
    self.hover = true; self:Restyle()
    local st = self.st
    if not st then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    ns.TrAdd(GameTooltip, "Ta spécialisation : " .. st.name, 1, 0.82, 0)
    if st.auto then
      ns.TrAdd(GameTooltip, st.byWeapon and "Détectée automatiquement d'après tes talents et ton arme."
        or (st.split and ("Détectée automatiquement d'après tes talents (" .. st.split .. ").") or "Détectée automatiquement."), 0.55, 0.9, 0.55, true)
    else
      ns.TrAdd(GameTooltip, "Choisie par toi. « Automatique » la fait de nouveau suivre tes talents.", 1, 0.82, 0.4, true)
    end
    ns.TrAdd(GameTooltip, "Elle décide des statistiques, de l'équipement et des talents conseillés.", 0.75, 0.75, 0.75, true)
    ns.TrAdd(GameTooltip, "Clic : changer de spé", 0.5, 0.5, 0.5)
    GameTooltip:Show()
  end)
  sp:SetScript("OnLeave", function(self) self.hover = false; self:Restyle(); GameTooltip:Hide() end)
  sp:SetScript("OnClick", function(self) ns:OpenSpecMenu(self) end)
  hd.spec, f.specButton = sp, sp

  -- Boutons de droite : taille, fermer (le thème est dans les réglages)
  -- Jamais plus grand que l'écran (sinon le bas ou le côté de la fenêtre sort de l'écran)
  local function fit(v)
    local maxS = 1.5
    local uh = UIParent and UIParent.GetHeight and UIParent:GetHeight()
    local uw = UIParent and UIParent.GetWidth and UIParent:GetWidth()
    if ns.isNum(uh) and uh > 0 then maxS = math.min(maxS, (uh - 20) / H) end
    if ns.isNum(uw) and uw > 0 then maxS = math.min(maxS, (uw - 20) / (W + HX.navW())) end
    return math.max(0.6, math.min(maxS, v))
  end
  f.fitScale = fit
  local function setScale(v)
    ns.db.hubScale = fit(v)
    f:SetScale(ns.db.hubScale)
    f.scaleText:SetText(string.format("%d %%", math.floor(ns.db.hubScale * 100 + 0.5)))
  end
  local close = makeButton(hd, "×", 30, 30, function() f:Hide() end, "ghost"); close:SetPoint("RIGHT", -14, 0)
  f.closeX = close
  setFont(close.text, "regular", 20); allTexts[close.text] = { "regular", 20 }; close.tip = "Fermer (Échap)"
  local plus = makeButton(hd, "+", 28, 30, function() setScale((ns.db.hubScale or 1) + 0.05) end, "ghost"); plus:SetPoint("RIGHT", close, "LEFT", -10, 0)
  plus.tip = "Agrandir la fenêtre"
  f.scaleText = text(hd, "GameFontHighlightSmall", 11, "medium"); f.scaleText:SetWidth(42); f.scaleText:SetJustifyH("CENTER")
  f.scaleText:SetPoint("RIGHT", plus, "LEFT", 0, 0)
  -- Clic sur le pourcentage : retour à 100 %
  local reset = CreateFrame("Button", nil, hd)
  reset:SetAllPoints(f.scaleText)
  reset:SetScript("OnClick", function() setScale(1) end)
  reset:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); ns.TrAdd(GameTooltip, "Clic : revenir à 100 %", 1, 1, 1); GameTooltip:Show() end)
  reset:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local minus = makeButton(hd, "−", 28, 30, function() setScale((ns.db.hubScale or 1) - 0.05) end, "ghost"); minus:SetPoint("RIGHT", f.scaleText, "LEFT", 0, 0)
  minus.tip = "Réduire la fenêtre"
  f.headerButtons = { close, plus, minus }

  -- Recherche (objets du jeu, réglages, recettes de la guilde)
  local sb = CreateFrame("EditBox", "WFOHubSearch", hd)
  sb:SetSize(230, 32); sb:SetPoint("RIGHT", minus, "LEFT", -12, 0)
  sb:SetAutoFocus(false); sb:SetMaxLetters(60)
  setFont(sb, "regular", 13)
  sb:SetTextInsets(30, 96, 0, 0)
  sb.focus, sb.wait = false, false
  sb.box = box(sb, "BACKGROUND", 8)
  sb.icon = sb:CreateTexture(nil, "ARTWORK"); sb.icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon"); sb.icon:SetSize(14, 14); sb.icon:SetPoint("LEFT", 10, -1)
  sb.hint = text(sb, "GameFontHighlight", 12); sb.hint:SetPoint("LEFT", 32, 0); sb.hint:SetPoint("RIGHT", -10, 0)
  sb.hint:SetJustifyH("LEFT"); sb.hint:SetWordWrap(false)
  sb.clear = makeButton(sb, "×", 22, 22, function() sb:SetText(""); sb:ClearFocus(); onSearch("") end, "ghost"); sb.clear:SetPoint("RIGHT", -4, 0)
  sb.clear.tip = "Effacer la recherche (Échap)"
  sb.count = text(sb, "GameFontHighlightSmall", 11); sb.count:SetPoint("RIGHT", sb.clear, "LEFT", -4, 0); sb.count:SetJustifyH("RIGHT")
  -- Échap : efface d'abord le texte, puis quitte la saisie ; Entrée : garde la recherche et quitte la saisie
  sb:SetScript("OnEscapePressed", function(self)
    if self:GetText() ~= "" then self:SetText(""); onSearch(""); styleSearch(self) else self:ClearFocus() end
  end)
  sb:SetScript("OnEnterPressed", function(self)
    -- (Entrée avant la fin de la pause : la recherche part tout de suite)
    local q = self:GetText()
    if ns._FindShow and q ~= (hub.query or hub.find or "") then onSearch(q) end
    if not (ns._FindEnter and ns._FindEnter()) then if ns._FindHide then ns._FindHide() end; self:ClearFocus() end
  end)
  sb:SetScript("OnEditFocusGained", function(self)
    self.focus = true; styleSearch(self)
    if ns._FindShow and self:GetText() ~= "" then ns._FindShow(self:GetText()) end
  end)
  sb:SetScript("OnEditFocusLost", function(self) self.focus = false; styleSearch(self) end)
  -- Résultats mis à jour pendant la frappe, après une courte pause (pas de recalcul à chaque lettre)
  sb:SetScript("OnTextChanged", function(self, user)
    styleSearch(self)
    if not user then return end
    searchTyped = searchTyped + 1
    local tok, q = searchTyped, self:GetText()
    if C_Timer and C_Timer.After then
      self.wait = true -- (page redessinée pendant cette pause : le texte tapé reste)
      C_Timer.After(0.18, function()
        if searchTyped ~= tok then return end
        self.wait = false
        if f:IsShown() then onSearch(q) end
      end)
    else onSearch(q) end
  end)
  f.searchBox = sb

  -- Sections (Personnage, Guilde, Hauts faits…) : à gauche de la recherche, seulement celles des modules activés, et
  -- seulement s'il y en a au moins deux
  f.sections = {}

  -- Menu : barre sous la bannière, sur toute la largeur
  local top = CreateFrame("Frame", nil, f)
  top:SetPoint("TOPLEFT", 1, -HEADER_H - 1); top:SetPoint("TOPRIGHT", -1, -HEADER_H - 1); top:SetHeight(TOPNAV_H)
  top.motif = ns._Motif(top, "BACKGROUND", 0); top.motif:SetAllPoints(top); top.motif:Tile(W - 2, TOPNAV_H)
  -- (la bannière fait de l'ombre sur le menu)
  top.shade = fade(top, "BACKGROUND", 1, "down"); top.shade:SetPoint("TOPLEFT"); top.shade:SetPoint("TOPRIGHT"); top.shade:SetHeight(12)
  top.sides = { perso = { buttons = {}, seps = {} }, guild = { buttons = {}, seps = {} } }
  f.topNav = top
  buildNav(f, guildOnly())

  -- Contenu : titre et ses boutons, sous-titre, liste
  local body = CreateFrame("Frame", nil, f)
  body:SetPoint("TOPLEFT", PAD, -(HEADER_H + TOPNAV_H + 9)); body:SetPoint("BOTTOMRIGHT", -PAD, 17)
  f.body = body
  HX.placeNav(f)
  f.pageTitle = text(body, "GameFontNormalLarge", 22, "bold"); f.pageTitle:SetPoint("TOPLEFT", 2, -2)
  f.pageSub = text(body, "GameFontHighlightSmall", 12); f.pageSub:SetPoint("TOPLEFT", 2, -41); f.pageSub:SetPoint("RIGHT", body, "RIGHT", 0, 0)
  f.pageSub:SetWordWrap(false)
  f.pageTitle:SetWordWrap(false); f.pageTitle:SetWidth(BODY_W)
  -- Boutons de la page : sur la ligne du titre, à droite (fitToolbar)
  f.toolbar = CreateFrame("Frame", nil, body)
  f.toolbar:SetPoint("TOPLEFT", 0, 0); f.toolbar:SetPoint("TOPRIGHT", 0, 0); f.toolbar:SetHeight(30)
  f.toolButtons = {}
  -- Page qui en a d'autres du même sujet (Améliorations, Donjons…) : son titre dans un cadre, avec une flèche ; un clic
  -- montre les autres. Le fond est peint sur la page, sous le titre (placeTitle dans fitToolbar).
  local tv = CreateFrame("Button", nil, body)
  tv:SetPoint("TOPLEFT", 0, 2); tv:SetSize(200, 32); tv:Hide()
  tv.box = box(body, "BACKGROUND", 8, tv)
  tv.arrow = text(tv, "GameFontHighlightSmall", 9); tv.arrow:SetPoint("RIGHT", -13, -1); tv.arrow:SetText("▼")
  tv.hover, tv.entry = false, false
  function tv:Restyle()
    local s = skin()
    self.box:SetColors(self.hover and s.hover or s.row, self.hover and accent() or s.border)
    self.arrow:SetTextColor(rgb(accent()))
  end
  tv:SetScript("OnEnter", function(self)
    self.hover = true; self:Restyle()
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT", 0, -4); ns.TrAdd(GameTooltip, "Clic : les autres pages de « " .. self.entry[2] .. " »", 1, 1, 1); GameTooltip:Show()
  end)
  tv:SetScript("OnLeave", function(self) self.hover = false; self:Restyle(); GameTooltip:Hide() end)
  tv:SetScript("OnClick", function(self)
    GameTooltip:Hide()
    local c, list = hub.pageCounts or {}, {}
    for i, v in ipairs(self.entry.views) do
      -- (pages masquées dans Réglages › Menu : plus dans ce menu ; la page principale reste)
      if HX.tabOn(self.entry, i) then list[#list + 1] = { v[1], "|T" .. v[3] .. ":18:18:0:0:64:64:5:59:5:59|t  " .. ns.Tr(v[2]) .. (c[v[1]] and v[1] ~= self.entry[1] and ("   |cff8a94a6" .. c[v[1]] .. "|r") or "") }
      end
    end
    openChoiceMenu(self, list, function(k) ns:ShowHub(k) end, HX.curKey())
  end)
  f.titleViews = tv

  -- Tuiles de l'accueil
  f.cards = {}
  for i = 1, 4 do
    local c = CreateFrame("Frame", nil, body)
    c:SetSize((BODY_W - 36) / 4, 76)
    c.box = box(c, "BACKGROUND", 8)
    c.glow = c:CreateTexture(nil, "BORDER"); c.glow:SetTexture(MEDIA .. "glow"); c.glow:SetSize(100, 74)
    c.glow:SetPoint("TOPRIGHT", -1, -1); c.glow:SetTexCoord(0, 0.72, 0.25, 0.78)
    c.iconBorder = c:CreateTexture(nil, "ARTWORK", nil, 0); c.iconBorder:SetTexture(WHITE); c.iconBorder:SetSize(34, 34); c.iconBorder:SetPoint("TOPRIGHT", -13, -12)
    c.icon = c:CreateTexture(nil, "ARTWORK", nil, 1); c.icon:SetSize(32, 32); c.icon:SetPoint("CENTER", c.iconBorder, "CENTER"); c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.value = text(c, "GameFontNormalHuge", 24, "bold"); c.value:SetPoint("TOPLEFT", 14, -11)
    c.label = text(c, "GameFontHighlightSmall", 11); c.label:SetPoint("BOTTOMLEFT", 14, 12); c.label:SetPoint("RIGHT", c, "RIGHT", -10, 0)
    c.label:SetWordWrap(false)
    c.bar = c:CreateTexture(nil, "ARTWORK"); c.bar:SetTexture(WHITE); c.bar:SetHeight(3); c.bar:SetPoint("BOTTOMLEFT", 8, 4)
    c:Hide()
    f.cards[i] = c
  end

  -- Liste défilante (barre de défilement fine)
  local sf = CreateFrame("ScrollFrame", "WFOHubScroll", body, "UIPanelScrollFrameTemplate")
  local content = CreateFrame("Frame", nil, sf)
  content:SetSize(BODY_W - 20, 10)
  sf:SetScrollChild(content)
  f.scroll, f.content, f.rows, f.bar = sf, content, {}, false
  local bar = (type(sf.ScrollBar) == "table" and sf.ScrollBar) or _G["WFOHubScrollScrollBar"]
  if type(bar) == "table" then
    f.bar = bar
    local bname = bar.GetName and bar:GetName()
    for _, k in ipairs({ "ScrollUpButton", "ScrollDownButton" }) do
      local btn = (type(bar[k]) == "table" and bar[k]) or (bname and _G[bname .. k])
      if btn then btn:SetAlpha(0); btn:EnableMouse(false) end
    end
    local thumb = bar.GetThumbTexture and bar:GetThumbTexture()
    for _, rg in ipairs({ bar:GetRegions() }) do if rg ~= thumb and rg.SetAlpha then rg:SetAlpha(0) end end
    if thumb then thumb:SetTexture(WHITE); thumb:SetWidth(4); f.thumb = thumb end
    bar:ClearAllPoints() -- (dans la marge de la page : les listes vont jusqu'au bord)
    bar:SetPoint("TOPLEFT", sf, "TOPRIGHT", -2, -16); bar:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", -2, 16)
  end
  -- Barre fine visible seulement quand la liste dépasse (sinon un trait restait en haut à droite)
  sf:HookScript("OnScrollRangeChanged", function(_, _, yr)
    if f.thumb then f.thumb:SetAlpha((ns.isNum(yr) and yr > 1) and 1 or 0) end
  end)
  -- (une longue liste n'a que ses lignes à l'écran : voir ns._DrawRows)
  f.list, f.spare = false, {}
  sf:HookScript("OnVerticalScroll", function() ns._DrawRows() end)
  sf:HookScript("OnSizeChanged", function() ns._DrawRows() end)
  f.free = text(content, "GameFontHighlight", 13)
  f.free:SetPoint("TOPLEFT", 4, -4)
  f.free:SetWidth(BODY_W - 40)
  f.free:SetJustifyV("TOP")
  if f.free.SetSpacing then f.free:SetSpacing(4) end
  -- Liste vide : le message passe au milieu de la page, sous une icône discrète (au lieu d'une ligne perdue en haut)
  f.emptyIcon = content:CreateTexture(nil, "ARTWORK")
  f.emptyIcon:SetSize(40, 40); f.emptyIcon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
  if f.emptyIcon.SetDesaturated then f.emptyIcon:SetDesaturated(true) end
  f.emptyIcon:SetAlpha(0.45); f.emptyIcon:Hide()

  f.detail = buildDetail(f)
  f.armory = buildArmory(f)
  f.talGrid = buildTalentGrid(f)

  if ns.db.hubPos then
    local p = ns.db.hubPos
    f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  -- Réglages › Apparence › « Remettre » : au centre, à 100 %
  function ns:ResetHubPlace()
    ns.db.hubPos, ns.db.hubScale = nil, nil
    f:ClearAllPoints(); f:SetPoint("CENTER")
    local s = fit(1)
    f:SetScale(s); f.scaleText:SetText(string.format("%d %%", math.floor(s * 100 + 0.5)))
    ns.Notice("Fenêtre remise au centre, à sa taille d'origine.")
  end
  -- (petit écran : la fenêtre est réduite pour tenir, sans changer le réglage enregistré)
  local sc = fit(ns.db.hubScale or 1)
  f:SetScale(sc)
  f.scaleText:SetText(string.format("%d %%", math.floor(sc * 100 + 0.5)))
  return f
end

---------------------------------------------------------------------------
-- Couleurs du thème sur toute la fenêtre
---------------------------------------------------------------------------
-- En-tête : côté guilde, « FORGEVER GUILDE », le nom de la guilde à côté et son tabard ; sinon « FORGEVER » et le logo.
-- (« Le nom de guilde doit apparaître dans la bannière », mais le titre reste celui de l'addon : demandé le 11/12/2026)
function ns._UpdateBrand()
  local hd = hub and hub.header
  if not hd then return end
  local gname = guildSide() and IsInGuild and IsInGuild() and GetGuildInfo and GetGuildInfo("player")
  if not (ns.isStr(gname) and gname ~= "") then gname = nil end
  -- (21/12/2026 : un seul en-tête des deux côtés : FORGEVER et sa version ; la guilde est nommée dans le menu)
  hd.brand:SetText("FORGEVER")
  hd.guild:SetText(""); hd.guild:Hide()
  hub.version:Show(); hub.versionButton:Show()
  -- Tabard (C_GuildInfo.GetGuildTabardInfo) : couleur du fond, emblème et sa couleur ; guilde sans tabard : tabard du jeu
  local tab
  if gname and C_GuildInfo and C_GuildInfo.GetGuildTabardInfo then
    local ok, t = pcall(C_GuildInfo.GetGuildTabardInfo, "player")
    if ok and type(t) == "table" then tab = t end
  end
  local s2, a = skin(), accent()
  hd.ghost:Hide(); hd.tint:Hide()
  if gname and hd.emblem then
    local okE = false
    if tab and tab.emblemFileID then
      okE = pcall(function()
        -- Emblème entier : la grande planche du jeu (16 par ligne), comme SetLargeGuildTabardTextures de Blizzard ; le
        -- fichier emblemFileID n'en est qu'une moitié, il ne sert que sans numéro d'emblème
        local n = tonumber(tab.emblemStyle)
        local sheet = n and n >= 0
        local x, y, z = sheet and (n % 16) / 16 or 0, sheet and math.floor(n / 16) / 16 or 0, sheet and 1 / 16 or 1
        local file = sheet and "Interface\\GuildFrame\\GuildEmblemsLG_01" or tab.emblemFileID
        local r, g, b = tab.backgroundColor:GetRGB()
        hd.tabBg:SetVertexColor(r, g, b); hd.tint:SetVertexColor(r, g, b, 0.42)
        r, g, b = tab.emblemColor:GetRGB()
        hd.emblem:SetTexture(file); hd.emblem:SetTexCoord(x, x + z, y, y + z); hd.emblem:SetVertexColor(r, g, b)
        hd.emblem:SetSize(sheet and 30 or 32, sheet and 34 or 32)
        hd.ghost:SetTexture(file); hd.ghost:SetTexCoord(x, x + z, y + z * 0.24, y + z * 0.76); hd.ghost:SetVertexColor(r, g, b, 0.14)
      end)
    end
    if not okE then
      hd.tabBg:SetVertexColor(0.2245, 0.2088, 0.1794)
      hd.emblem:SetTexture("Interface\\Icons\\INV_Shirt_GuildTabard_01"); hd.emblem:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      hd.emblem:SetSize(32, 32)
      hd.emblem:SetVertexColor(1, 1, 1)
    end
    -- (le logo de FORGEVER des deux côtés, 19/12/2026 ; le tabard de la guilde reste en filigrane)
    hd.medal:Hide(); hd.tabBg:Hide(); hd.emblem:Hide(); hd.logo:Show()
  elseif hd.emblem then
    hd.medal:Hide(); hd.tabBg:Hide(); hd.emblem:Hide(); hd.logo:Show()
  end
  ns._OffHeader()
end
-- Thème « Officiel » : le logo passe dans le portrait rond du jeu et le nom dans sa barre de titre ; la bannière garde ta
-- classe, ta spé et la version sur une ligne ; le menu passe en onglets sur le côté (ns._FitSideTabs), sa bande disparaît
-- et la page remonte d'autant (fenêtre moins haute de TOPNAV_H, la page garde sa hauteur)
function ns._OffHeader()
  local hd, O = hub and hub.header, ns._Off
  if not hd then return end
  local off = O.on and true or false
  if O.title then O.title:SetText(hd.brand:GetText() or "FORGEVER") end
  if off then hd.logo:Hide(); hd.medal:Hide(); hd.ghost:Hide(); hd.tint:Hide() end
  hd.brand:SetShown(not off)
  hd.tagline:ClearAllPoints(); hub.version:ClearAllPoints(); hd.guild:ClearAllPoints()
  if off then
    hd.tagline:SetPoint("LEFT", hd, "LEFT", 66, 0)
    hub.version:SetPoint("LEFT", hd.spec, "RIGHT", 12, 0); hd.guild:SetPoint("LEFT", hd.spec, "RIGHT", 12, 0)
  else
    hd.tagline:SetPoint("TOPLEFT", hd.brand, "BOTTOMLEFT", 1, -6)
    hub.version:SetPoint("BOTTOMLEFT", hd.brand, "BOTTOMRIGHT", 9, 2); hd.guild:SetPoint("BOTTOMLEFT", hd.brand, "BOTTOMRIGHT", 12, 1)
  end
end
function ns._OffLayout(off)
  local f = hub
  f:SetHeight(H)
  HX.placeNav(f) -- (liste à gauche, page à droite, dans tous les thèmes)
  ns._FitTopNav(f.topNav)
end
-- Thème « Officiel » (20/12/2026 : « regarde les fenêtres officielles du jeu, le thème officiel doit être exactement le
-- même ») : les pièces des fenêtres du jeu, posées comme dans ButtonFrameTemplate (Blizzard_SharedXML,
-- SharedUIPanelTemplates.xml, branche forever) : cadre métallique PortraitFrameTemplate (portrait rond : le logo) et sa barre de titre
-- au-dessus de la fenêtre, fond UI-Background-Rock en mosaïque et ses traînées du haut, titre doré centré, croix rouge du
-- jeu (UIPanelCloseButtonDefaultAnchors) ; la page en zone intérieure (InsetFrameTemplate), boutons rouges du jeu, police
-- du jeu. Faits au premier passage sur ce thème, cachés sur les autres ; un morceau absent du jeu : le thème sans lui.
ns._Off = ns._Off or {} -- (une seule fenêtre)
function ns._OfficialArt(f, on)
  local O = ns._Off
  if on and O.frame == nil then
    O.frame = false
    local fr = CreateFrame("Frame", nil, f)
    fr:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 21) -- (barre de titre du jeu : 21 px au-dessus); fr:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    fr:SetFrameLevel(f:GetFrameLevel() + 60)
    if fr.EnableMouse then fr:EnableMouse(false) end
    local ok, edge = pcall(CreateFrame, "Frame", nil, fr, "NineSlicePanelTemplate")
    -- (20/12/2026, captures Métiers, Talents, Personnage : le cadre à portrait rond en haut à gauche, PortraitFrameTemplate)
    if ok and edge and NineSliceUtil and NineSliceUtil.ApplyLayoutByName
      and (pcall(NineSliceUtil.ApplyLayoutByName, edge, "PortraitFrameTemplate")
        or pcall(NineSliceUtil.ApplyLayoutByName, edge, "ButtonFrameTemplateNoPortrait")) then
      edge:ClearAllPoints(); edge:SetAllPoints(fr); edge:SetFrameLevel(fr:GetFrameLevel())
      if edge.EnableMouse then edge:EnableMouse(false) end
      O.frame, O.metal = fr, edge
    else
      if ok and edge then edge:Hide() end
      fr:Hide()
    end
    if O.frame then
      -- Fond : la pierre du jeu en mosaïque, sous la barre de titre, et ses traînées du haut
      O.rock = f:CreateTexture(nil, "BACKGROUND", nil, -6)
      O.rock:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT")
      if O.rock.SetHorizTile then O.rock:SetHorizTile(true); O.rock:SetVertTile(true) end
      O.rock:SetPoint("TOPLEFT", 2, 0); O.rock:SetPoint("BOTTOMRIGHT", -2, 2)
      local okS, st = pcall(f.CreateTexture, f, nil, "BORDER", "_UI-Frame-TopTileStreaks")
      if okS and st then st:SetPoint("TOPLEFT", 6, 0); st:SetPoint("TOPRIGHT", -2, 0); O.streaks = st end
      -- Barre de titre : titre doré centré, et la fenêtre se tire par elle
      local bar = CreateFrame("Frame", nil, fr)
      bar:SetPoint("TOPLEFT", fr, "TOPLEFT", 58, -1); bar:SetPoint("TOPRIGHT", fr, "TOPRIGHT", -24, -1); bar:SetHeight(20) -- (TitleContainer du jeu)
      bar:SetFrameLevel(fr:GetFrameLevel() + 10)
      bar:EnableMouse(true); bar:RegisterForDrag("LeftButton")
      bar:SetScript("OnDragStart", function() local h = f.header:GetScript("OnDragStart"); if h then h(f.header) end end)
      bar:SetScript("OnDragStop", function() local h = f.header:GetScript("OnDragStop"); if h then h(f.header) end end)
      O.title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      O.title:SetPoint("TOP", 0, -5); O.title:SetPoint("LEFT"); O.title:SetPoint("RIGHT"); O.title:SetText("FORGEVER")
      O.bar = bar
      -- Portrait rond du jeu (PortraitFrameBaseTemplate : 62 px en -5,7, masque TempPortraitAlphaMask) : le logo
      local pc = CreateFrame("Frame", nil, fr); pc:SetSize(1, 1); pc:SetPoint("TOPLEFT")
      pc:SetFrameLevel(fr:GetFrameLevel() + 5)
      O.portrait = pc:CreateTexture(nil, "OVERLAY"); O.portrait:SetSize(62, 62); O.portrait:SetPoint("TOPLEFT", fr, "TOPLEFT", -5, 7)
      O.portrait:SetTexture(ns.LOGO_GLOBE or (MEDIA .. "logo_globe"))
      if pc.CreateMaskTexture and O.portrait.AddMaskTexture then
        pcall(function()
          local m = pc:CreateMaskTexture()
          m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
          m:SetPoint("TOPLEFT", O.portrait, "TOPLEFT", 2, 0); m:SetPoint("BOTTOMRIGHT", O.portrait, "BOTTOMRIGHT", -2, 4)
          O.portrait:AddMaskTexture(m)
        end)
      end
      -- Croix rouge du jeu (en haut à droite du cadre, comme les fenêtres de Forever)
      local okC, cb = pcall(CreateFrame, "Button", nil, fr, "UIPanelCloseButtonDefaultAnchors")
      if not (okC and cb) then
        okC, cb = pcall(CreateFrame, "Button", nil, fr, "UIPanelCloseButton")
        if okC and cb then cb:SetSize(28, 28); cb:ClearAllPoints(); cb:SetPoint("TOPRIGHT", 0, 3) end
      end
      if okC and cb then
        cb:SetFrameLevel(fr:GetFrameLevel() + 12)
        cb:SetScript("OnClick", function() f:Hide() end)
        O.close = cb
      end
    end
  end
  local show = (on and O.frame) and true or false
  O.on = show
  if O.frame then O.frame:SetShown(show) end
  if O.rock then O.rock:SetShown(show) end
  if O.streaks then O.streaks:SetShown(show) end
  -- Police du jeu (celle de ses fenêtres), reposée sur tous les textes au changement
  local font = show and _G.GameFontNormal and select(1, _G.GameFontNormal:GetFont()) or nil
  if font ~= O.font then O.font = font; O.refont = true end
  return show
end
ns._HubOfficialArt = function() return ns._Off.rock, ns._Off.metal, ns._Off.title, ns._Off.close end -- (tests)
-- Bouton rouge du jeu (UIPanelButtonTemplate) sous un bouton de l'addon : son dessin, enfoncé au clic, éteint s'il est
-- inutilisable, éclairé au survol ; le texte de l'addon passe dessus. on : thème officiel et bouton plein ou à contour.
-- Vrai : le bouton est dessiné.
function ns._GameButton(b, on)
  local r = rawget(b, "red")
  if on and r == nil then
    local ok, x = pcall(CreateFrame, "Button", nil, b, "UIPanelButtonTemplate")
    r = ok and x or false
    if r then
      r:SetAllPoints(b); r:SetFrameLevel(b:GetFrameLevel()); if r.EnableMouse then r:EnableMouse(false) end
      if r.SetText then r:SetText("") end
    end
    b.red = r
  end
  local use = (on and r) and true or false
  if r then r:SetShown(use) end
  -- (le texte sur le bouton rouge, ou revenu sur celui de l'addon)
  local holder = use and r or b
  if b.text:GetParent() ~= holder then b.text:SetParent(holder) end
  if rawget(b, "arrow") and b.arrow:GetParent() ~= holder then b.arrow:SetParent(holder) end
  if not use then return false end
  b.box:SetShown(false); b.line:Hide()
  if r.SetEnabled then r:SetEnabled(not b.disabled) end
  if b.hover or b.active then r:LockHighlight() else r:UnlockHighlight() end
  if b.disabled then b.text:SetTextColor(0.5, 0.5, 0.5)
  elseif b.hover or b.active then b.text:SetTextColor(1, 1, 1)
  else b.text:SetTextColor(1, 0.82, 0) end
  b:SetAlpha(1)
  return true
end
function ns._GameButtonPress(r, down)
  if not (r.IsEnabled and r:IsEnabled()) then return end
  local fn = r:GetScript(down and "OnMouseDown" or "OnMouseUp")
  if fn then pcall(fn, r, "LeftButton") end
end
local function applySkin()
  local s, a = skin(), accent()
  local off = ns._OfficialArt(hub, s.official)
  local O = ns._Off
  ns._OffLayout(off)
  if O.refont then
    O.refont = false
    for fs, f in pairs(allTexts) do setFont(fs, f[1], f[2]); f.ok = nil end
  end
  hub.frameBox:SetColors(ns._Tones().deep, s.border)
  -- Thème « Officiel » : le cadre, l'ombre, le fond de la bannière et du menu de l'addon laissent place à ceux du jeu
  hub.frameBox:SetShown(not off)
  for _, x in ipairs(hub.shadowT or {}) do x:SetShown(not off) end
  if hub.closeX then hub.closeX:SetShown(not off) end
  ns._PaintDecor()
  local hd = hub.header
  hd.base:SetColor(rgb(s.header))
  hd.art:SetVertexColor(s.art[1], s.art[2], s.art[3], s.artA)
  hd.fadeL:SetVertexColor(rgb(s.header)); hd.fadeB:SetVertexColor(rgb(ns._Tones().deep))
  hd.line:SetVertexColor(a[1], a[2], a[3], 0.3)
  hd.glow:SetVertexColor(a[1], a[2], a[3], s.flat and 0 or 0.22)
  if s.flat then hd.line:SetVertexColor(rgb(s.border)) end
  ns._UpdateBrand()
  hd.brand:SetTextColor(rgb(a)); hd.tagline:SetTextColor(rgb(s.muted)); hub.version:SetTextColor(rgb(s.muted))
  hd.spec:Restyle()
  for _, b in ipairs(hub.headerButtons) do b:Restyle() end
  hub.scaleText:SetTextColor(rgb(s.muted))
  styleSearch(hub.searchBox)
  hub.searchBox.clear:Restyle()
  hub.topNav.motif:SetVertexColor(a[1], a[2], a[3], 0.07); hub.topNav.shade:SetVertexColor(0, 0, 0, 0.45)
  hub.topNav.motif:SetShown(not off); hub.topNav.shade:SetShown(not off)
  hd.base:SetShown(not off)
  for _, x in ipairs({ hd.art, hd.fadeL, hd.fadeB, hd.glow, hd.line }) do x:SetShown(not off) end
  for _, l in ipairs(hub.navSeps) do l:SetVertexColor(rgb(s.border, 0.8)) end
  for _, h in pairs(rawget(hub.topNav, "heads") or {}) do h.line:SetVertexColor(rgb(s.border, 1)); h.label:SetTextColor(rgb(s.text)) end
  for _, b in pairs(hub.navButtons) do ns.StyleNavButton(b) end
  hub.pageTitle:SetTextColor(rgb(s.title or s.text)); hub.pageSub:SetTextColor(rgb(s.muted))
  for _, b in ipairs(hub.toolButtons) do b:Restyle() end
  for _, c in ipairs(hub.cards) do c.box:Inset(off); c.box:SetColors(ns._Tones().well, s.border) end
  local p = hub.detail
  p.box:Inset(off)
  p.box:SetColors(s.panel, s.border)
  p.art:SetVertexColor(s.art[1], s.art[2], s.art[3], s.artA * 0.8)
  p.artFade:SetVertexColor(rgb(s.panel))
  p.primary:Restyle(); p.secondary:Restyle()
  if hub.thumb then hub.thumb:SetVertexColor(a[1], a[2], a[3], 0.55) end
  hub.free:SetTextColor(rgb(s.text))
end

-- Améliorations en vente (pastille « Hôtel des ventes ») : compte gardé tant que l'équipement, la spé, les poids (valGen)
-- et les prix (scan, guilde) n'ont pas bougé, 30 s au plus (prix de guilde périmé, technique apprise). Un gros relevé se
-- calcule un peu à chaque image (ns:AHUpgrades, soon) : le dernier compte reste affiché en attendant.
local ahBadge = { n = 0 }
local function ahBadgeCount()
  local d = ns:AHData()
  if ns:IsScanning() then return ahBadge.data == d and ahBadge.n or 0 end -- prix vidés pendant le scan : dernier compte
  local now, gen, t, sync = (GetTime and GetTime()) or 0, ns.valGen, d.t or 0, d.ahSyncT or 0
  if not (ahBadge.data == d and ahBadge.gen == gen and ahBadge.t == t and ahBadge.sync == sync
    and now >= ahBadge.at and now - ahBadge.at < 30) then
    local ok, ah, _, busy = pcall(ns.AHUpgrades, ns, { soon = true })
    if not (ok and busy) then ahBadge.data, ahBadge.gen, ahBadge.t, ahBadge.sync, ahBadge.at = d, gen, t, sync, now end
    if not ok then ahBadge.n = 0 elseif type(ah) == "table" and (#ah > 0 or not busy) then ahBadge.n = #ah end
  end
  return ahBadge.n
end

-- Compteurs de la navigation (calculs déjà en cache)
local function updateBadges()
  local counts = {}
  -- (« Guilde seulement » : aucune de ces pages, rien à compter)
  if not guildOnly() then
    -- Améliorations : tes pièces portées hors des 5 BiS de leur emplacement (classement gardé en cache)
    local ok, out = pcall(function()
      local n = 0
      for _, l in pairs(ns:Equipped().links or {}) do
        local r = ns:SlotRank(l)
        if ns.isNum(r) and r > 5 then n = n + 1 end
      end
      return n
    end)
    if ok and ns.isNum(out) and out > 0 then counts.upgrades = out end
    local ok2, set = pcall(ns.ComputeBestSet, ns)
    if ok2 and type(set) == "table" and set.changes and #set.changes > 0 then counts.home = #set.changes end
    local n = 0
    for _ in pairs(ns:Wishlist()) do n = n + 1 end
    if n > 0 then counts.wish = n end
    if ns.AHUpgrades then
      local ok3, c = pcall(ahBadgeCount)
      if ok3 and c > 0 then counts.ah = c end
    end
    -- Sorts à apprendre chez le maître (calcul gardé 5 s : chaque clic du menu repasse ici)
    if ns.TrainerList then
      local now = (GetTime and GetTime()) or 0
      if not hub.trainerAt or now - hub.trainerAt > 5 or now < hub.trainerAt then
        local ok4, list = pcall(ns.TrainerList, ns, 6)
        hub.trainerN, hub.trainerAt = (ok4 and type(list) == "table") and #list or 0, now
      end
      if hub.trainerN > 0 then counts.trainer = hub.trainerN end
    end
  end
  -- Cooldowns prêts des artisans avec l'addon (transmutations, étoffes, tamis…) sur « Artisans » : recomptés sur une page
  -- de la guilde ou des métiers ; ailleurs, le compte gardé une minute (21/12/2026 : la pastille disparaissait d'une page
  -- à l'autre)
  local now, there = GetTime and GetTime() or 0, hub.page == "guild" or hub.page == "profs" or hub.page == "crates"
  local kept = HX.cdBadge
  if not there and kept and now >= kept.t and now - kept.t < 60 then counts["g:artisans"] = kept.n
  elseif ns.PageOn("g:artisans") and ns.AllCooldowns and ns.CooldownText then
    local ok5, all = pcall(ns.AllCooldowns, ns)
    local ready = 0
    if ok5 and type(all) == "table" then
      for _, r in ipairs(all) do
        local okT, _, isReady = pcall(ns.CooldownText, ns, r.e)
        if okT and isReady then ready = ready + 1 end
      end
    end
    if ready > 0 then counts["g:artisans"] = ready end
    HX.cdBadge = { t = now, n = counts["g:artisans"] }
  end
  -- Fabrications de la liste de courses
  local shop = ns.CraftList and #ns:CraftList() or 0
  if shop > 0 then counts[guildOnly() and "g:shop" or "shop"] = shop end
  hub.pageCounts = counts
  for key, b in pairs(hub.navButtons) do
    local n = not guildOnly() and ns._NavView(key)
    local c = counts[n and n.badge or key]
    if c then
      b.badge.text:SetText(""); b.badge.text:SetText(c > 99 and "99+" or tostring(c))
      local tw = b.badge.text:GetStringWidth()
      b.badge:SetWidth(math.max(17, math.ceil((ns.isNum(tw) and tw > 0) and tw or 14) + 8))
      b.badge:Show()
    else
      b.badge:Hide()
    end
    -- (nouveauté pas encore ouverte : point doré)
    if rawget(b, "newDot") or ns.IsNewMark(key) then HX.dotOn(b):SetShown(ns.IsNewMark(key)) end
  end
  ns._FitTopNav(hub.topNav)
end

-- Améliorations en vente recalculées (un peu à chaque image, Auction.lua) : page « HV » refaite si elle est affichée
-- (jamais en combat), sinon la pastille seulement
function ns._AHUpgradesReady()
  if not (hub and hub:IsShown()) then return end
  if hub.page == "ah" then ns:RefreshHubSoon("ah") else pcall(updateBadges) end
end

-- Place du titre et du sous-titre, bande claire derrière le titre. Accueil de la guilde : pas de titre ; dans la bande, le
-- message du jour (pas de message : pas de bande).
local function placeHead()
  HX.fitTabs()
  local home = hub.page == "home" or (hub.page == "guild" and ns._GuildPageKey() == "g:overview" and ns.GuildKey() ~= nil)
  local msg = home and hub.pageSub:GetText() or ""
  hub.pageTitle:SetShown(not home); hub.pageSub:SetShown(not home or msg ~= "")
  hub.pageSub:ClearAllPoints(); hub.pageSub:SetPoint("TOPLEFT", home and 4 or hub.subX or 2, home and -8 or -41); hub.pageSub:SetPoint("RIGHT", hub.body, "RIGHT", 0, 0)
  hub.decor.stripOn = not home or msg ~= ""
  ns._PaintDecor()
  for _, b in pairs(hub.navButtons) do ns.StyleNavButton(b) end
end

---------------------------------------------------------------------------
-- Remplissage des pages
---------------------------------------------------------------------------
local function clearToolbar()
  for _, b in pairs(hub.toolButtons) do b:Hide() end
end
-- Nouvelle liste (page, catégorie, onglet, recherche) : on repart du haut
resetScroll = function()
  if hub.scroll.SetVerticalScroll then hub.scroll:SetVerticalScroll(0) end
end
-- Bouton n° i de la barre, créé caché (avec ceux d'avant qui manquent) s'il n'existe pas encore. Une page qui
-- remplit sa barre dans le désordre (n° 4 avant les n° 2 et 3) ou saute un numéro trouvait un bouton précédent
-- absent (erreur « attempt to index local 'prevB' ») ; le bouton créé ici garde la chaîne des ancrages, et la
-- page le reprend quand elle le remplit.
local function toolSlot(i)
  local b = hub.toolButtons[i]
  if b then return b end
  b = makeButton(hub.toolbar, "", 10, 28, nil, "secondary")
  hub.toolButtons[i] = b
  if i <= 1 then b:SetPoint("LEFT", 0, 0) else b:SetPoint("LEFT", toolSlot(i - 1), "RIGHT", 6, 0) end
  b:Hide()
  return b
end
-- « active » booléen : onglet ou bascule (souligné) ; nil : bouton d'action (contour)
-- style « secondary » avec « active » : choix encadré (contour doré sur le choix en cours)
local function toolButton(i, label, w, onClick, active, style)
  local b = hub.toolButtons[i]
  if not b then b = makeButton(hub.toolbar, label, w, 28, onClick, "secondary"); hub.toolButtons[i] = b end
  b.style = style or ((active == nil) and "secondary" or "tab")
  if rawget(b, "segs") then -- (bouton partagé : ses boutons de choix d'une autre page cachés)
    for _, x in ipairs(b.segs) do x:Hide() end
    b.segLabel:Hide(); b.segW = nil; b.text:Show()
    if b.box and b.box.SetShown then b.box:SetShown(true) end
  end
  b:SetLabel(label)
  -- Largeur mesurée sur le texte affiché
  local tw = b.text.GetStringWidth and b.text:GetStringWidth()
  b:SetWidth((ns.isNum(tw) and tw > 0) and math.ceil(tw + b.arrowW + (b.style == "tab" and 22 or 28)) or w)
  b:SetScript("OnClick", onClick)
  b.hover = false
  -- Les boutons sont partagés entre les pages : celui que la page HV désactive doit revivre ailleurs
  b:SetUsable(true)
  b.tip, b.checked = false, false
  b:ClearAllPoints()
  if i == 1 then b:SetPoint("LEFT", 0, 0)
  else
    local prevB = toolSlot(i - 1)
    b:SetPoint("LEFT", prevB, "RIGHT", (b.style ~= prevB.style) and 14 or (b.style == "tab" and 2 or 6), 0)
  end
  b:SetActive(active and true or false)
  b:Show()
  return b
end

-- Choix en boutons (20/12/2026, choix « Tout en boutons ») : jusqu'à 5 choix, un bouton chacun, celui en cours allumé,
-- le nom du choix en petit devant ; au-delà, la liste déroulante (une rangée de 9 classes ne tiendrait pas).
HX.SEG_MAX = 5
function HX.segChoice(i, label, choices, cur, onPick)
  local name = ""
  for _, c in ipairs(choices) do if c[1] == cur then name = c[3] or c[2] end end
  -- (le texte de l'ancienne liste reste sur le bouton, caché : lu par les autres parties ; un clic entre deux choix
  -- ouvre la liste)
  local b = toolButton(i, "", 140, function(self) openChoiceMenu(self, choices, function(v) onPick(v) end, cur) end, nil, "ghost")
  b.text:SetText((label ~= "" and label .. " : " or "") .. name); b.text:Hide()
  if b.arrow then b.arrow:Hide() end
  if b.box and b.box.SetShown then b.box:SetShown(false) end
  if not rawget(b, "segs") then
    b.segs = {}
    b.segLabel = text(b, "GameFontHighlightSmall", 11, "medium")
  end
  local x = 0
  b.segLabel:ClearAllPoints(); b.segLabel:SetPoint("LEFT", 0, 0)
  if label ~= "" then
    b.segLabel:SetText(label); b.segLabel:SetTextColor(rgb(skin().muted)); b.segLabel:Show()
    local lw = b.segLabel:GetStringWidth()
    x = math.ceil((ns.isNum(lw) and lw > 0) and lw or 40) + 8
  else b.segLabel:Hide() end
  for k, c in ipairs(choices) do
    local sb = b.segs[k]
    if not sb then sb = makeButton(b, "", 60, 26, nil, "seg"); b.segs[k] = sb end
    sb.text:SetText(c[2])
    local tw = sb.text:GetStringWidth()
    local w = math.ceil((ns.isNum(tw) and tw > 0) and tw or 50) + 20
    sb:SetWidth(w); sb:ClearAllPoints(); sb:SetPoint("LEFT", b, "LEFT", x, 0)
    sb:SetScript("OnClick", function() if c[1] ~= cur then onPick(c[1]) end end)
    sb:SetActive(c[1] == cur); sb:Show()
    x = x + w + 2
  end
  for k = #choices + 1, #b.segs do b.segs[k]:Hide() end
  b.segW = x - 2
  b:SetWidth(b.segW)
  return b
end
-- Choix dans une liste déroulante : « Trier : iLvl ▾ ». choices : { { valeur, nom }, … } ; cur : celle en cours
function ns._ToolChoice(i, label, choices, cur, onPick)
  if #choices >= 2 and #choices <= HX.SEG_MAX then return HX.segChoice(i, label, choices, cur, onPick) end
  local name = ""
  for _, c in ipairs(choices) do if c[1] == cur then name = c[3] or c[2] end end
  return toolButton(i, (label ~= "" and label .. " : " or "") .. name .. " ▾", 140, function(self)
    openChoiceMenu(self, choices, function(v) onPick(v) end, cur)
  end, nil, "secondary")
end
-- Bouton à liste libre (colonnes, titres, plusieurs choix allumés : entrées d'openChoiceMenu), texte donné par la page
function ns._ToolMenu(i, label, entries, onPick)
  return toolButton(i, label .. " ▾", 140, function(self) openChoiceMenu(self, entries, function(v) onPick(v) end) end, nil, "secondary")
end
-- Case à cocher, dans la barre des boutons
function ns._CheckBox(on)
  return on and "|TInterface\\Buttons\\UI-CheckBox-Check:18:18:0:0|t " or "|TInterface\\Buttons\\UI-CheckBox-Up:18:18:0:0|t "
end
function ns._ToolCheck(i, label, on, onClick)
  local b = toolButton(i, ns._CheckBox(on) .. label, 140, onClick, nil, "ghost")
  b.checked = on and true or false
  return b
end

-- Appel aux armes, à droite du titre des deux pages JcJ (la tienne et celle de la guilde) : le champ de bataille de la
-- semaine et le temps qu'il lui reste. page : le cadre de la page, qui l'affiche et le cache avec lui.
ns._Calls = {}
function ns._CallToArms(page)
  local b, s, a = ns._Calls[page], skin(), accent()
  if not b then
    b = CreateFrame("Frame", nil, page)
    ns._Calls[page] = b
    b:SetHeight(36); b:SetPoint("TOPRIGHT", hub.body, "TOPRIGHT", 0, 4); b:EnableMouse(true)
    b.box = box(b, "BACKGROUND", 8)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(26, 26); b.icon:SetPoint("LEFT", 6, 0); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.over = text(b, "GameFontHighlightSmall", 10, "medium"); b.over:SetPoint("TOPLEFT", 40, -4)
    b.name = text(b, "GameFontHighlight", 13, "bold"); b.name:SetPoint("BOTTOMLEFT", 40, 3)
    b.left = text(b, "GameFontHighlightSmall", 12, "medium"); b.left:SetPoint("RIGHT", -12, 0); b.left:SetJustifyH("RIGHT")
    b:SetScript("OnEnter", function(self)
      local c = self.c
      tipNearCursor(self)
      ns.TrAdd(GameTooltip, "Appel aux armes", 1, 0.82, 0.3)
      ns.TrAdd(GameTooltip, "Le champ de bataille à l'honneur cette semaine.", 0.75, 0.75, 0.8, true)
      GameTooltip:AddDoubleLine(c.name, self.left._plain or "", 1, 1, 1, 0.35, 1, 0.45)
      for i, x in ipairs(c.next) do
        local d = c.left and math.max(1, math.floor(c.left / 86400 + 0.5)) + (i - 1) * 7
        GameTooltip:AddDoubleLine(x.name, d and ns.FrEn("dans " .. d .. (d > 1 and " jours" or " jour"), "in " .. d .. (d > 1 and " days" or " day")) or "", 0.75, 0.75, 0.8, 0.6, 0.6, 0.65)
      end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  -- (un bandeau de côté : s'il ne peut pas se remplir, il reste caché et la page s'affiche quand même)
  local ok, c = pcall(ns.CallToArms, ns)
  if not ok and ns.LogError then pcall(ns.LogError, ns, c) end
  b:SetShown(ok)
  if not ok then return end
  b.c = c
  local l, t = b.c.left, ""
  if l then
    local d, h = math.floor(l / 86400), math.max(1, math.floor(l / 3600))
    t = d >= 1 and ns.FrEn("encore " .. d .. (d > 1 and " jours" or " jour"), d .. (d > 1 and " days left" or " day left")) or ns.FrEn("encore " .. h .. " h", h .. " h left")
  end
  b.box:SetColors(s.row, s.border)
  b.icon:SetTexture(b.c.icon)
  b.over:SetText("Appel aux armes"); b.over:SetTextColor(rgb(s.muted))
  b.name:SetText(b.c.name); b.name:SetTextColor(rgb(s.text))
  b.left:SetText(t); b.left:SetTextColor(rgb(s.muted)); b.left._plain = t
  local function wide(f) local w = f:GetStringWidth(); return ns.isNum(w) and w or 0 end
  b:SetWidth(math.ceil(40 + math.max(wide(b.over), wide(b.name)) + (t ~= "" and 22 + wide(b.left) or 0) + 12))
end

-- Boutons de la page, à droite du titre (le premier à sa gauche s'il ramène en arrière : hub.toolFirst). Trop longs
-- pour la place : marges et écarts réduits, puis texte un peu plus petit.
-- Onglets du haut du jeu (PanelTopTabButtonTemplate, comme « Principale / Secondaire » des Talents) : une page par
-- onglet, celle ouverte en onglet actif. Rend leur largeur ; nil (autre thème, pas d'autres pages, dessin absent) : rien.
-- Sous-pages en boutons, en haut de la partie droite, au-dessus de la page (20/12/2026 : « sous menu dans la partie de
-- droite dans le haut avec des boutons ») : une par vue du sujet ouvert, celle affichée allumée ; thème « Officiel » :
-- les onglets du haut du jeu (PanelTopTabButtonTemplate). Rend leur largeur, nil s'il n'y en a pas.
function ns._OffViewTabs(entry, x0)
  local official = ns._Off.on and _G.PanelTemplates_SelectTab and _G.PanelTemplates_DeselectTab and true or false
  local key = official and "viewTabs" or "viewButtons"
  for _, k in ipairs({ "viewTabs", "viewButtons" }) do -- (l'autre jeu caché : changement de thème)
    if k ~= key then for _, b in ipairs(rawget(hub, k) or {}) do if b then b:Hide() end end end
  end
  local T = rawget(hub, key) or {}
  hub[key] = T
  local n, x = 0, 0
  if entry then
    local cur = HX.curKey()
    if not guildOnly() then cur = HX.ALIAS[cur] or cur end
    local c = hub.pageCounts or {}
    for i, v in ipairs(entry.views) do
      if HX.tabOn(entry, i) then
        n = n + 1
        local b = T[n]
        if b == nil then
          if official then
            local ok, nb = pcall(CreateFrame, "Button", nil, hub.body, "PanelTopTabButtonTemplate")
            b = (ok and nb and type(nb.Left) == "table") and nb or false
            if ok and nb and not b then nb:Hide() end
          else
            b = makeButton(hub.body, "", 120, 30, nil, "tab") -- (onglets soulignés, 21/12/2026)
            b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(18, 18); b.ic:SetPoint("LEFT", 9, 0); b.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
          end
          if b then
            b:SetScript("OnClick", function(self)
              if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
              ns:ShowHub(self.key)
            end)
          end
          T[n] = b
        end
        if not b then n = n - 1; break end
        b.key = v[1]
        local label = ns.Tr(v[2]) .. (c[v[1]] and v[1] ~= entry[1] and ("  |cff8a94a6" .. c[v[1]] .. "|r") or "")
        if official then
          b:SetText(label)
          if _G.PanelTemplates_TabResize then pcall(_G.PanelTemplates_TabResize, b, 0) end
          if v[1] == cur then _G.PanelTemplates_SelectTab(b) else _G.PanelTemplates_DeselectTab(b) end
        else
          b.text:SetText(label); b.ic:SetTexture(v[3])
          b.text:ClearAllPoints(); b.text:SetPoint("LEFT", b.ic, "RIGHT", 6, 0)
          local tw = b.text:GetStringWidth()
          b:SetWidth(math.ceil((ns.isNum(tw) and tw > 0 and tw or 70) + 42))
          b:SetActive(v[1] == cur)
        end
        b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", hub.body, "TOPLEFT", x, official and 0 or 9); b:Show()
        local w = b:GetWidth()
        x = x + ((ns.isNum(w) and w > 20) and w or 110) + (official and 2 or 6)
      end
    end
  end
  for i = n + 1, #T do if T[i] then T[i]:Hide() end end
  if n == 0 then return nil end
  -- Trop d'onglets pour la largeur (hauts faits : 13) : sans icônes et resserrés, puis en plus petit
  if not official then
    local tight = x > BODY_W + 6
    local size, sum = 12, 0
    if tight then
      for i = 1, n do local tw = T[i].text:GetStringWidth(); sum = sum + ((ns.isNum(tw) and tw > 0) and tw or 70) end
      size = math.max(10, math.min(12, math.floor(12 * (BODY_W - 14 * n) / math.max(sum, 1))))
    end
    x = 0
    for i = 1, n do
      local b = T[i]
      b.ic:SetShown(not tight)
      if tight or rawget(b, "tight") then
        setFont(b.text, "medium", tight and size or 12); b.tight = tight
        b.text:ClearAllPoints()
        if tight then b.text:SetPoint("CENTER", 0, 0) else b.text:SetPoint("LEFT", b.ic, "RIGHT", 6, 0) end
        local tw = b.text:GetStringWidth()
        b:SetWidth(math.ceil(((ns.isNum(tw) and tw > 0) and tw or 70) + (tight and 12 or 42)))
      end
      b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", hub.body, "TOPLEFT", x, 9)
      local w = b:GetWidth()
      x = x + ((ns.isNum(w) and w > 20) and w or 110) + (tight and 2 or 6)
    end
  end
  return x
end
function HX.titleFits(shown, x0)
  local w = 0
  for i, b in ipairs(shown) do
    local tw = rawget(b, "segW") or b.text:GetStringWidth()
    w = w + (ns.isNum(tw) and tw or 60) + (rawget(b, "segW") and 0 or 28 + b.arrowW) + (i > 1 and 12 or 0)
  end
  local t = hub.pageTitle.GetUnboundedStringWidth and hub.pageTitle:GetUnboundedStringWidth() or hub.pageTitle:GetStringWidth()
  return x0 + (ns.isNum(t) and t or 160) + 64 + w <= BODY_W
end
local function fitToolbar()
  local shown = {}
  for _, b in ipairs(hub.toolButtons) do
    if b:IsShown() then shown[#shown + 1] = b end
    if b.text.SetScale then b.text:SetScale(1) end
  end
  local function num(v, d) return (ns.isNum(v) and v > 0) and v or d end
  local tt, tb, x0 = hub.pageTitle, hub.toolbar, hub.titleX or 0
  local y = -2
  if x0 == 0 then x0 = 2 end
  -- Autres pages du même sujet : le titre dans son cadre (pas sur une fiche, qui a « ← Retour »)
  local tv, entry = hub.titleViews, HX.tabEntry()
  tv.entry = entry or false
  -- Thème « Officiel » : les autres pages du même sujet en onglets du haut du jeu, à la place du titre (ns._OffViewTabs)
  -- (sous-pages en boutons au-dessus de la page : le titre reste le titre, sans flèche ni cadre)
  local tabsX = ns._OffViewTabs(entry, x0)
  local tabsW = nil
  tt:SetAlpha(1)
  -- Sous-pages en onglets : l'onglet allumé dit déjà la page, la ligne du titre est laissée aux boutons (jamais coupés)
  -- (21/12/2026 : le titre revient dès qu'il tient en entier, à la même place sur toutes les pages)
  local byTabs = tabsX ~= nil and #shown > 0 and not HX.titleFits(shown, x0)
  tt:SetShown(not byTabs and tt:IsShown())
  tv:SetShown(false); tv.box:SetShown(false)
  local frame = 0
  if hub.toolFirst and shown[1] then
    local b = table.remove(shown, 1)
    b:ClearAllPoints(); b:SetPoint("LEFT", tb, "LEFT", 0, 0)
    x0 = num(b:GetWidth(), 90) + 14
  end
  tt:ClearAllPoints(); tt:SetPoint("TOPLEFT", x0, y)
  local function gapOf(a, b) return (b.style ~= a.style) and 12 or (b.style == "tab" and 2 or 6) end
  local function total(pad, gapMul)
    local w = 0
    for i, b in ipairs(shown) do
      local tw = rawget(b, "segW") or num(b.text:GetStringWidth(), 60) * (b.text.GetScale and num(b.text:GetScale(), 1) or 1)
      w = w + math.ceil(tw + (rawget(b, "segW") and 0 or pad(b)))
      if i > 1 then w = w + math.floor(gapOf(shown[i - 1], b) * gapMul) end
    end
    return w
  end
  local normal = function(b) return (b.style == "tab" and 22 or (b.style == "ghost" and 16 or 28)) + b.arrowW end
  local tight = function(b) return (b.style == "tab" and 12 or (b.style == "ghost" and 8 or 16)) + b.arrowW end
  -- Le titre garde sa place (320 au plus : le nom d'un donjon), les boutons ont le reste
  local avail = BODY_W - x0 - (byTabs and 0 or (tabsW or math.min(320, num(tt.GetUnboundedStringWidth and tt:GetUnboundedStringWidth(), num(tt:GetStringWidth(), 160))))) - 24 - frame - (ns.PageSettingsKey() and 30 or 0)
  local pad, mul, scale = normal, 1, 1
  if total(pad, mul) > avail then
    pad, mul = tight, 0.5
    if total(pad, mul) > avail then
      scale = 0.88
      for _, b in ipairs(shown) do if b.text.SetScale then b.text:SetScale(scale) end end
    end
  end
  local w = total(pad, mul)
  local x = math.max(0, BODY_W - w)
  for i, b in ipairs(shown) do
    local tw = rawget(b, "segW") or num(b.text:GetStringWidth(), 60) * (b.text.GetScale and num(b.text:GetScale(), 1) or 1)
    local bw = math.ceil(tw + (rawget(b, "segW") and 0 or pad(b)))
    if i > 1 then x = x + math.floor(gapOf(shown[i - 1], b) * mul) end
    b:SetWidth(bw); b:ClearAllPoints(); b:SetPoint("LEFT", tb, "LEFT", x, 0)
    x = x + bw
  end
  -- Petite roue après le titre : les réglages de cette page (19/12/2026 : « réglages peu visibles »)
  local setKey = ns.PageSettingsKey()
  local gearW = setKey and 30 or 0
  local tw = math.max(140, BODY_W - x0 - w - (w > 0 and 16 or 0) - frame - gearW)
  tt:SetWidth(tw)
  local titleW = byTabs and -8 or (tabsW or math.min(tw, math.ceil(num(tt.GetUnboundedStringWidth and tt:GetUnboundedStringWidth(), num(tt:GetStringWidth(), 160)))))
  local g = rawget(hub, "pageGear")
  if not g then
    g = CreateFrame("Button", nil, hub.body); g:SetSize(22, 22)
    g.ic = g:CreateTexture(nil, "ARTWORK"); g.ic:SetAllPoints(); g.ic:SetTexture("Interface\\Icons\\INV_Misc_Gear_01"); g.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    g:SetScript("OnEnter", function(self) self.ic:SetAlpha(1); GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); ns.TrAdd(GameTooltip, "Réglages de cette page", 1, 0.82, 0); GameTooltip:Show() end)
    g:SetScript("OnLeave", function(self) self.ic:SetAlpha(0.7); GameTooltip:Hide() end)
    g:SetScript("OnClick", function(self) if self.key then ns:ShowSettings(self.key) end end)
    hub.pageGear = g
  end
  g.key = setKey
  g:ClearAllPoints()
  -- (titre caché : la roue, seule à gauche, ne disait rien ; au bout de la rangée d'onglets)
  if byTabs then g:SetPoint("RIGHT", hub.body, "TOPRIGHT", 0, 26) else g:SetPoint("LEFT", hub.body, "TOPLEFT", x0 + titleW + frame + 8, y - 15) end
  g.ic:SetAlpha(0.7)
  g:SetShown(setKey ~= nil and hub.decor.stripOn) -- (accueil de la guilde sans bande : la roue tombait sur une case)
end
-- Réglages qui vont avec la page ouverte : un sujet des Réglages, ou une option (affichée encadrée)
HX.pageSettings = { home = "general", gear = "equip", sets = "equip", transmog = "equip", upgrades = "equip", wish = "equip", upcoming = "equip",
  lookup = "equip", talents = "classe", trainer = "classe", bags = "sacs", ah = "hv", instances = "donjons", saves = "donjons", reals = "donjons",
  attune = "donjons", books = "donjons", pvp = "jcj", profs = "metiers", chars = "general", reps = "general", cquests = "classe", pets = "classe",
  guild = "guilde", achievements = "hautsfaits" }
function ns.PageSettingsKey()
  if not hub or hub.page == "settings" or hub.page == "home" or hub.toolFirst then return nil end
  local k = HX.pageSettings[hub.page]
  if not k then return nil end
  for _, c in ipairs(ns.CONFORT_CATS or {}) do
    if c.key == k then
      -- (sujet sans réglage visible pour ce personnage, comme Chasseur pour une autre classe : pas de roue)
      if ns.ConfortCatHasRows and not ns.ConfortCatHasRows(k) then return nil end
      return k
    end
  end
  local r = ns.ConfortRow and ns.ConfortRow(k)
  return r and k or nil
end

-- (left : page avec une colonne à gauche, la liste commence à sa droite)
local function placeList(top, left)
  hub.scroll:ClearAllPoints()
  hub.scroll:SetPoint("TOPLEFT", hub.body, "TOPLEFT", left or 0, top or LIST_TOP)
  -- (la liste va jusqu'au bord : la barre de défilement est dans la marge de la page)
  hub.scroll:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", hub.detailShown and -(DETAIL_W + DETAIL_GAP + 4) or 0, 0)
end

-- Longue liste (319 sets de transmo, tous les objets…) : seules les lignes à l'écran existent, avec une marge au-dessus et
-- au-dessous ; celles qui sortent servent à celles qui arrivent. La page s'ouvre aussi vite avec 20 lignes qu'avec 500.
local ROWS_MARGIN = 150
function ns._HideRows()
  hub.list = false
  hub.spare = {}
  for i = #hub.rows, 1, -1 do
    local r = hub.rows[i]
    r.at = false; r:Hide()
    hub.spare[#hub.spare + 1] = r
  end
end
function ns._DrawRows()
  local L = hub and hub.list
  if not L then return end
  local from, to = nil, nil
  local h, off = hub.scroll:GetHeight(), hub.scroll:GetVerticalScroll()
  -- (hauteur pas encore connue : toute la liste)
  if ns.isNum(h) and h > 0 then
    off = ns.isNum(off) and off or 0
    from, to = off - ROWS_MARGIN, off + h + ROWS_MARGIN
  end
  local function inView(i) return not from or (L.y[i] + L.h[i] > from and L.y[i] < to) end
  for _, r in ipairs(hub.rows) do
    if r.at and not inView(r.at) then
      L.row[r.at] = nil
      r.at = false; r:Hide()
      hub.spare[#hub.spare + 1] = r
    end
  end
  for i, d in ipairs(L) do
    if not L.row[i] and inView(i) then
      local r = table.remove(hub.spare)
      if not r then r = makeRow(hub.content); hub.rows[#hub.rows + 1] = r end
      L.row[i], r.at = r, i
      local right = d.col == 2
      r:SetHeight(L.h[i] - 2)
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", right and L.w1 + L.gap or 0, -L.y[i])
      if d.late then d.late(d); d.late = nil end -- (textes longs à préparer : seulement pour les lignes montrées)
      if L.two and not right then r:SetWidth(L.w1) else r:SetPoint("RIGHT", hub.content, "RIGHT", right and -10 or 0, 0) end
      fillRow(r, d)
    end
  end
end

-- Sections repliables (« fold » sur le titre) : clic sur le titre, état gardé par personnage ; une section repliée ne
-- montre que son titre et son nombre
local function foldDB()
  if not (ns.db and ns.ConfortChar) then return {} end
  local c = ns.ConfortChar()
  c.folds = c.folds or {}
  return c.folds
end
function ns.HubFolded(key) return key ~= nil and foldDB()[key] == true end
local function applyFolds(list)
  local out, skip = {}, false
  for _, d in ipairs(list) do
    if d.header then
      skip = d.fold ~= nil and ns.HubFolded(d.fold)
      if d.fold then
        local key = d.fold
        -- (signe et aide ajoutés à l'affichage : le titre lui-même ne change pas)
        d.foldMark = skip and "+" or "–"
        d.onClick = d.onClick or function() foldDB()[key] = (not ns.HubFolded(key)) or nil; if ns.RefreshHub then ns:RefreshHub() end end
      end
      out[#out + 1] = d
    elseif not skip then out[#out + 1] = d end
  end
  return out
end

local function showRows(list, emptyText)
  list = applyFolds(list)
  local content = hub.content
  ns._HideRows()
  hub.free:SetText("")
  local width = hub.scroll:GetWidth()
  if not (ns.isNum(width) and width > 0) then width = BODY_W - (hub.detailShown and (DETAIL_W + DETAIL_GAP + 4) or 0) end
  content:SetWidth(width)
  hub.free:SetWidth(math.max(200, width - 20)) -- (page avec une colonne de métiers : le texte ne sort plus à droite)
  -- « col = 2 » : la ligne va dans la colonne de droite (accueil de la guilde, réglages)
  local two = false
  for _, d in ipairs(list) do if d.col == 2 then two = true break end end
  local GAP = 24
  local w1 = two and math.floor((width - GAP) * 0.54) or width
  if two then ns._Well(hub.scroll, w1 + 14, 6, 0, -5) end
  local y1, y2 = 0, 0
  hub.selData = false
  local L = { two = two, w1 = w1, gap = GAP, y = {}, h = {}, row = {} }
  for i, d in ipairs(list) do
    local h = d.header and HEAD_ROW_H or ROW_H
    local right = d.col == 2
    L[i], L.y[i], L.h[i] = d, right and y2 or y1, h
    if hub.selKey and not d.header and rowKey(d) == hub.selKey then hub.selData = d end
    if right then y2 = y2 + h else y1 = y1 + h end
  end
  ns._FreeEmpty(#list == 0 and emptyText)
  if #list == 0 and emptyText then hub.free:SetText(emptyText); hub.free:SetTextColor(rgb(skin().muted)) end
  -- Compteur de la barre de recherche : lignes trouvées (sans les titres de section)
  local sb = hub.searchBox
  if sb and sb.count then
    local n = 0
    for _, d in ipairs(list) do if not d.header then n = n + 1 end end
    sb.count:SetText((hub.query or "") ~= "" and (n == 0 and "aucun résultat" or (n .. " résultat" .. (n > 1 and "s" or ""))) or "")
  end
  content:SetHeight(math.max(10, y1, y2))
  hub.list = L
  ns._DrawRows()
end

-- Texte libre : en haut à gauche (texte d'une page), ou au milieu sous une icône (liste vide)
function ns._FreeEmpty(empty)
  local fr, ic = hub.free, hub.emptyIcon
  fr:ClearAllPoints()
  if empty then
    local h = hub.scroll:GetHeight()
    local top = math.floor(((ns.isNum(h) and h > 0) and h or 400) * 0.28)
    ic:ClearAllPoints(); ic:SetPoint("TOP", hub.content, "TOP", 0, -top); ic:Show()
    fr:SetPoint("TOP", ic, "BOTTOM", 0, -12); fr:SetJustifyH("CENTER")
    fr:SetWidth(math.min(460, math.max(200, (hub.content:GetWidth() or 460) - 40)))
  else
    ic:Hide()
    fr:SetPoint("TOPLEFT", 4, -4); fr:SetJustifyH("LEFT")
  end
end

local function showText(str)
  ns._HideRows()
  ns._FreeEmpty(false)
  hub.free:SetText(str)
  hub.free:SetTextColor(rgb(skin().text))
  hub.content:SetHeight(hub.free:GetStringHeight() + 20)
end

local function gainRight(x)
  return string.format("+%.1f", x.gain), { 0.12, 1, 0.2 }, string.format("+%.0f %%", x.pct)
end


-- Quatre cases de chiffres clés en haut de page : { valeur, libellé, icône, pourcentage (barre) }
-- (top : leur place, sinon le haut des listes ; left : largeur prise par une colonne à gauche)
showTiles = function(tiles, top, left)
  local s, a = skin(), accent()
  local x0 = left or 0
  local cw = (BODY_W - x0 - 36) / 4
  for i, c in ipairs(hub.cards) do
    local t = tiles[i]
    if t then
      c:ClearAllPoints()
      c:SetSize(cw, 76)
      c:SetPoint("TOPLEFT", hub.body, "TOPLEFT", x0 + (i - 1) * (cw + 12), top or LIST_TOP)
      c.value:SetText(""); c.value:SetText(t[1]); c.value:SetTextColor(rgb(t[5] or s.text))
      c.label:SetText(t[2]); c.label:SetTextColor(rgb(s.muted))
      c.icon:SetTexture(t[3]); c.iconBorder:SetVertexColor(rgb(s.border)); c.glow:SetVertexColor(a[1], a[2], a[3], 0.16)
      c.box:SetColors(ns._Tones().well, s.border)
      if t[4] then
        c.bar:SetWidth(math.max(2, math.min(1, t[4] / 100) * (cw - 16)))
        c.bar:SetVertexColor(rgb(a)); c.bar:Show()
      else
        c.bar:Hide()
      end
      c:Show()
    else
      c:Hide()
    end
  end
end


local ATT_ICONS = { mc = "Interface\\Icons\\Spell_Fire_Fire", bwl = "Interface\\Icons\\INV_Misc_Head_Dragon_Black",
  naxx = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01", set05 = "Interface\\Icons\\INV_Chest_Plate10" }
local STEP_ICONS = { done = "Interface\\RaidFrame\\ReadyCheck-Ready", log = "Interface\\GossipFrame\\ActiveQuestIcon",
  todo = "Interface\\GossipFrame\\AvailableQuestIcon" }
local function attIcon(a) return ATT_ICONS[a.key] or (a.items and itemIcon(a.items[1])) or "Interface\\Icons\\INV_Misc_Key_03" end

-- Guilde
---------------------------------------------------------------------------
local STATUS = { Y = "|cff00ff00Présent|r", M = "|cffffd100Peut-être|r", N = "|cffff4040Absent|r" }
local NEXT_STATUS = { Y = "M", M = "N", N = "Y" }

local function classColor(class)
  local c = (C_ClassColor and C_ClassColor.GetClassColor and class and C_ClassColor.GetClassColor(class)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class or ""])
  -- (bleu sombre du chaman éclairci : illisible sur notre fond, capture du 21/12/2026)
  if c and class == "SHAMAN" then return { 0.31, 0.62, 1 } end
  return c and { c.r, c.g, c.b } or { 1, 1, 1 }
end
-- Nom court d'un membre dans la couleur de sa classe (disponibilités : { name, class })
function ns.AvailName(w)
  local c = classColor(w and w.class)
  return string.format("|cff%02x%02x%02x%s|r", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255),
    ns.ShortName(w and w.name or "?"))
end
local function classIcon(class)
  if not class or class == "" then return "Interface\\Icons\\INV_Misc_QuestionMark" end
  return "Interface\\Icons\\ClassIcon_" .. class:sub(1, 1) .. class:sub(2):lower()
end
local function className(class)
  return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class or ""]) or class or "?"
end

-- Temps de recharge en tableau : une ligne par personnage (les tiens d'abord, puis ceux qui ont le plus de prêts),
-- une colonne par fabrication : arcanite, étoffe lunaire, tamis à sel, puis les autres recettes à temps de
-- recharge vues (rares). Case : « Prêt », le temps restant, ou « — » (pas de temps connu pour ce personnage).
local CD_COLS = { { key = "tr", label = "Arcanite", icon = "Interface\\Icons\\Trade_Alchemy" },
  { key = "moon", label = "Étoffe lunaire", icon = "Interface\\Icons\\Trade_Tailoring" },
  { key = "salt", label = "Tamis à sel", icon = "Interface\\Icons\\Trade_LeatherWorking" } }
-- Couleurs : prêt (pastille verte), bientôt prêt (moins de 12 h, en or), plus tard (gris clair, l'œil passe dessus)
local READY_C, SOON_C, WAIT_C, NONE_C = { 0.35, 1, 0.44 }, { 1, 0.82, 0 }, { 0.74, 0.76, 0.82 }, { 0.42, 0.44, 0.5 }
local SOON = 12 * 3600
-- Temps restant court : « 2 j 17 h », « 2 j », « 5 h 14 min », « 12 min » (anglais : « 2 d 17 h »)
local function shortWait(e)
  local rem = math.max(0, (e or 0) - time())
  local d, h, m = math.floor(rem / 86400), math.floor(rem % 86400 / 3600), math.floor(rem % 3600 / 60)
  if d > 0 and h == 0 then return string.format(ns.LANG == "en" and "%d d" or "%d j", d) end
  if d > 0 then return string.format(ns.LANG == "en" and "%d d %d h" or "%d j %d h", d, h) end
  if h > 0 then return string.format("%d h %02d min", h, m) end
  return string.format("%d min", math.max(1, m))
end
function ns:CooldownTable()
  if self.ReadCooldowns then pcall(self.ReadCooldowns, self) end
  local cols, colOf = {}, {}
  for i, c in ipairs(CD_COLS) do cols[i] = { key = c.key, label = c.label, icon = c.icon }; colOf[c.key] = i end
  local by, order, ready, total = {}, {}, 0, 0
  for _, r in ipairs(self:AllCooldowns()) do
    if not colOf[r.key] then
      -- Nom propre d'une autre recette : texte du lien sans crochets ni couleurs
      local lb = tostring(r.label or r.key):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")
      -- (icône : celle du sort de la recette)
      local sid = tonumber(tostring(r.key):match("^s(%d+)$"))
      local ic
      if sid then
        local get = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
        local okT, t = false, nil
        if get then okT, t = pcall(get, sid) end
        ic = okT and (ns.isNum(t) or ns.isStr(t)) and t or nil
      end
      cols[#cols + 1] = { key = r.key, label = lb:match("%[(.-)%]") or lb, icon = ic }; colOf[r.key] = #cols
    end
    local p = by[r.who]
    if not p then
      p = { who = r.who, mine = r.mine, class = r.class, profs = r.profs, rec = r.rec, e = {}, ready = 0, next = math.huge }
      by[r.who] = p; order[#order + 1] = p
    end
    p.class, p.profs, p.rec = p.class or r.class, p.profs or r.profs, p.rec or r.rec
    p.e[r.key] = r.e
    local _, ok = self:CooldownText(r.e)
    total = total + 1
    if ok then ready = ready + 1; p.ready = p.ready + 1 else p.next = math.min(p.next, r.e) end
  end
  -- Prochain prêt de toute la guilde (sous-titre de la page)
  local soonest
  for _, p in ipairs(order) do if p.next < math.huge and (not soonest or p.next < soonest) then soonest = p.next end end
  table.sort(order, function(a, b)
    if (a.mine and true or false) ~= (b.mine and true or false) then return a.mine and true or false end
    if a.ready ~= b.ready then return a.ready > b.ready end
    if a.next ~= b.next then return a.next < b.next end
    return a.who < b.who
  end)
  local heads = {}
  for i, c in ipairs(cols) do heads[i] = { text = c.label, icon = c.icon } end
  local list = {}
  if #order > 0 then list[1] = { header = "Artisans", count = #order, cols = heads } end
  local roster = self.GuildRoster and self:GuildRoster() or {}
  -- Rerolls : chaque personnage garde sa ligne (ses cooldowns sont les siens), avec le nom de son principal dessous
  -- (même règle que la liste des membres : un principal inconnu de la guilde n'est pas cité)
  local mainOf = {}
  local recs = (self.GuildMembersAndMe and self:GuildMembersAndMe()) or (self.GuildMembers and self:GuildMembers()) or {}
  for name, m in pairs(recs) do
    local main = type(m) == "table" and m.main
    if ns.isStr(main) and main ~= "" and main ~= name and recs[main] then mainOf[ns.ShortName(name)] = ns.ShortName(main) end
  end
  for _, p in ipairs(order) do
    local cells, tips = {}, {}
    local mainName = mainOf[p.who]
    if mainName and mainName ~= p.who then tips[1] = "Reroll de " .. mainName else mainName = nil end
    for i, c in ipairs(cols) do
      local e = p.e[c.key]
      if e then
        local _, ok = self:CooldownText(e)
        cells[i] = ok and { text = "Prêt", color = READY_C, pill = READY_C, at = 0 }
          or { text = shortWait(e), color = (e - time() <= SOON) and SOON_C or WAIT_C, at = e }
        tips[#tips + 1] = c.label .. " : " .. (ok and "|cff59ff70prêt|r" or ("prêt le " .. date("%d/%m à %H:%M", e)))
      elseif ns.CooldownFits and ns.CooldownFits(c.key, p.profs, p.rec) then
        -- A le métier (ou métiers inconnus) : pas encore de temps connu
        cells[i] = { text = "—", color = NONE_C }
      else
        cells[i] = { text = "" }
      end
    end
    -- En ligne : point vert sur l'icône, et sa zone en dessous du nom
    local full = ns.GuildFullName and ns.GuildFullName(p.who) or p.who
    local rr = roster[full] or roster[p.who]
    local online = (rr and rr.online) or (p.mine and ns.GuildMe and ns.GuildMe() == full) or false
    local zone = rr and rr.online and ns.isStr(rr.zone) and rr.zone ~= "" and rr.zone or nil
    local subParts = {}
    if p.mine then subParts[#subParts + 1] = "ton personnage" end
    if mainName then subParts[#subParts + 1] = "reroll de " .. mainName end
    if zone and not p.mine then subParts[#subParts + 1] = zone end
    list[#list + 1] = { rawTitle = true, title = ns.ShortName(p.who), titleColor = classColor(p.class), icon = classIcon(p.class), quality = 1,
      noWish = true, online = online and true or false, sub = #subParts > 0 and table.concat(subParts, " · ") or nil, cols = cells,
      tipLines = tips, main = mainName, mine = p.mine and true or false }
  end
  return list, ready, total, soonest
end
-- Les mêmes en lignes, rangés par fabrication : qui est prêt d'abord, puis le temps qui reste aux autres.
-- col : colonne de la page ; mine : seulement tes personnages
function ns:CooldownRows(col, mine)
  local list, ready, total, soonest = self:CooldownTable()
  local out = {}
  for i, h in ipairs(list[1] and list[1].cols or {}) do
    local rows, n = {}, 0
    for k = 2, #list do
      local r = list[k]
      local c = r.cols[i]
      if c and c.at and (r.mine or not mine) then
        if c.at == 0 then n = n + 1 end
        rows[#rows + 1] = { col = col, key = "cd:" .. i .. ":" .. r.title, title = r.title, titleColor = r.titleColor, icon = r.icon, quality = 1, noWish = true,
          online = r.online, sub = r.sub, right = c.text, rightColor = c.color, tipLines = r.tipLines, _at = c.at }
      end
    end
    if #rows > 0 then
      table.sort(rows, function(a, b) if a._at ~= b._at then return a._at < b._at end return a.title < b.title end)
      out[#out + 1] = { col = col, header = h.text, count = n > 0 and (n .. (n > 1 and " prêts" or " prêt")) or nil }
      for _, r in ipairs(rows) do out[#out + 1] = r end
    end
  end
  return out, ready, total, soonest
end
ns.CooldownShortWait = shortWait


-- Grille des disponibilités (7 jours × 6 créneaux de 3 h) : nombre de joueurs et rôles ; clic = ta disponibilité
local GRID_ROW = 38
ns.AVAIL_GRID_H = 20 + 6 * GRID_ROW
local function buildGrid()
  local g = CreateFrame("Frame", nil, hub.body)
  g:SetPoint("TOPLEFT", 0, LIST_TOP); g:SetPoint("RIGHT", hub.body, "RIGHT", 0, 0); g:SetHeight(ns.AVAIL_GRID_H)
  g.cells, g.heads = {}, {}
  local colW = (BODY_W - 90) / 7
  for dIdx, day in ipairs(ns.DAYS) do
    local h = text(g, "GameFontNormal"); h:SetPoint("TOPLEFT", 90 + (dIdx - 1) * colW, 0); h:SetWidth(colW); h:SetJustifyH("CENTER"); h:SetText(day)
    g.heads[dIdx] = h
  end
  local NS = #ns.SLOTS
  for sIdx, slot in ipairs(ns.SLOTS) do
    local y = -18 - (sIdx - 1) * GRID_ROW
    local l = text(g, "GameFontHighlightSmall"); l:SetPoint("LEFT", g, "TOPLEFT", 0, y - (GRID_ROW - 3) / 2)
    l:SetText(slot .. "\n|cff999999" .. ns.SLOT_HOURS[sIdx] .. "|r")
    for dIdx = 1, 7 do
      local i = (dIdx - 1) * NS + sIdx
      local c = flatButton(g, "", colW - 4, GRID_ROW - 3, function() ns:ToggleAvail(i, ns.WeekKey(hub.availWeek or 0)) end)
      c:SetPoint("TOPLEFT", 90 + (dIdx - 1) * colW + 2, y)
      -- Une ligne : nombre de membres à gauche, rôles à droite
      c.sub = text(c, "GameFontHighlightSmall"); c.sub:SetPoint("RIGHT", -5, 0)
      c.text:ClearAllPoints(); c.text:SetPoint("LEFT", 7, 0)
      c:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        ns.TrAdd(GameTooltip, ns.DAYS[dIdx] .. " " .. date("%d/%m", ns.WeekStart(hub.availWeek or 0) + (dIdx - 1) * 86400) .. " · " .. slot .. " (" .. ns.SLOT_HOURS[sIdx] .. ")")
        if sIdx == NS then ns.TrAdd(GameTooltip, "Après minuit, dans la nuit qui suit ce jour", 0.6, 0.6, 0.6, true) end
        ns.TrAdd(GameTooltip, self.names or "Personne", 1, 1, 1, true)
        ns.TrAdd(GameTooltip, "Clic : ajouter / retirer ta disponibilité", 0.5, 0.5, 0.5)
        GameTooltip:Show()
      end)
      c:SetScript("OnLeave", function() GameTooltip:Hide() end)
      g.cells[i] = c
    end
  end
  return g
end

local function showGrid()
  if not hub.grid then hub.grid = buildGrid() end
  local off = hub.availWeek or 0
  local key = ns.WeekKey(off)
  local res = ns:GuildAvailability(key)
  local rec = ns:MyChars()[ns.GuildMe()]
  local mine = ns.AvailOf(rec, key)
  -- En-têtes avec la date de chaque jour ; jours passés de la semaine en cours grisés
  local start, today = ns.WeekStart(off), date("%Y-%m-%d")
  for dIdx = 1, 7 do
    local dt = start + (dIdx - 1) * 86400
    local past = date("%Y-%m-%d", dt) < today
    hub.grid.heads[dIdx]:SetText((past and "|cff6f6f6f" or (date("%Y-%m-%d", dt) == today and "|cffffd100" or "")) .. ns.DAYS[dIdx] .. " " .. date("%d/%m", dt) .. ((past or date("%Y-%m-%d", dt) == today) and "|r" or ""))
  end
  local max = 1
  for i = 1, ns.AVAIL_N do max = math.max(max, res[i].n) end
  local a = accent()
  for i = 1, ns.AVAIL_N do
    local r, c = res[i], hub.grid.cells[i]
    local k = r.n / max
    paint(c, { 0.1 + 0.05 * k, 0.12 + 0.45 * k, 0.12 + 0.15 * k, 1 }, mine:sub(i, i) == "1" and a or skin().border)
    c.text:SetText(r.n > 0 and tostring(r.n) or "–")
    c.sub:SetText(r.n > 0 and string.format("%s%d %s%d %s%d", ns.RoleIcon("T", 11), r.T, ns.RoleIcon("H", 11), r.H, ns.RoleIcon("D", 11), r.D) or "")
    -- Infobulle : chaque membre avec son rôle, en couleur de classe
    local t = {}
    for _, w in ipairs(r.who or {}) do t[#t + 1] = ns.RoleIcon(w.role, 12) .. " " .. ns.AvailName(w) end
    c.names = #t > 0 and table.concat(t, "\n") or nil
  end
  hub.grid:Show()
  return res
end

-- Tableau de cartes : un groupe par carte (métier, classe, spécialisation…), avec les personnages en dessous.
-- groups = { { title, sub, icon, color, count, names = { { text, color, right, rightColor, onClick, tip } } } }
local BOARD_COLS, BOARD_GAP, LINE_H = 3, 12, 17
local function buildBoard()
  local b = CreateFrame("ScrollFrame", nil, hub.body)
  b:SetPoint("TOPLEFT", 0, LIST_TOP); b:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", -16, 0)
  if b.SetClipsChildren then b:SetClipsChildren(true) end
  local child = CreateFrame("Frame", nil, b)
  child:SetSize(BODY_W - 16, 10)
  b:SetScrollChild(child)
  b.child, b.cards, b.off = child, {}, 0
  b.empty = text(b, "GameFontHighlight", 12); b.empty:SetPoint("TOPLEFT", 4, -8); b.empty:SetWidth(BODY_W - 40)
  b:EnableMouseWheel(true)
  b:SetScript("OnMouseWheel", function(self, d)
    local over = math.max(0, (self.child:GetHeight() or 0) - (self:GetHeight() or 0))
    self.off = math.max(0, math.min(over, (self.off or 0) - d * 40))
    self:SetVerticalScroll(self.off)
  end)
  return b
end
local function boardCard(b, i)
  local c = b.cards[i]
  if c then return c end
  c = CreateFrame("Frame", nil, b.child)
  c.box = box(c, "BACKGROUND", 8)
  c.icon = c:CreateTexture(nil, "ARTWORK"); c.icon:SetSize(24, 24); c.icon:SetPoint("TOPLEFT", 10, -10); c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  c.title = text(c, "GameFontNormal", 13, "bold"); c.title:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 8, 1)
  c.sub = text(c, "GameFontHighlightSmall", 10); c.sub:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -2)
  c.count = pill(c); c.count:SetPoint("TOPRIGHT", -8, -10)
  c.line = c:CreateTexture(nil, "ARTWORK"); c.line:SetTexture(WHITE); c.line:SetHeight(1)
  c.line:SetPoint("TOPLEFT", 10, -42); c.line:SetPoint("TOPRIGHT", -10, -42)
  c.rows = {}
  b.cards[i] = c
  return c
end
local function boardRow(c, j)
  local r = c.rows[j]
  if r then return r end
  r = CreateFrame("Button", nil, c)
  r:SetHeight(LINE_H)
  r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetTexture(WHITE); r.hl:SetAllPoints(); r.hl:Hide()
  r.left = text(r, "GameFontHighlight", 12); r.left:SetPoint("LEFT", 4, 0); r.left:SetWordWrap(false)
  r.right = text(r, "GameFontHighlightSmall", 11); r.right:SetPoint("RIGHT", -4, 0); r.right:SetJustifyH("RIGHT"); r.right:SetWordWrap(false)
  r:SetScript("OnEnter", function(self)
    if self.d and (self.d.onClick or self.d.tip) then self.hl:SetVertexColor(1, 1, 1, 0.06); self.hl:Show() end
    if self.d and self.d.tip then
      tipNearCursor(self)
      for k, l in ipairs(type(self.d.tip) == "table" and self.d.tip or { self.d.tip }) do
        if k == 1 then ns.TrAdd(GameTooltip, l, 1, 1, 1) else ns.TrAdd(GameTooltip, l, 0.75, 0.75, 0.75, true) end
      end
      GameTooltip:Show()
    end
  end)
  r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
  r:SetScript("OnClick", function(self) if self.d and self.d.onClick then self.d.onClick() end end)
  c.rows[j] = r
  return r
end
local function showBoard(groups, emptyText, top)
  if not hub.board then hub.board = buildBoard() end
  local b, s, a = hub.board, skin(), accent()
  ns._HideRows()
  hub.free:SetText(""); hub.scroll:Hide()
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", hub.body, "TOPLEFT", 0, top or LIST_TOP); b:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", -16, 0)
  for _, c in ipairs(b.cards) do c:Hide() end
  local cw = (BODY_W - 16 - (BOARD_COLS - 1) * BOARD_GAP) / BOARD_COLS
  local colY = {}
  for k = 1, BOARD_COLS do colY[k] = 0 end
  for i, g in ipairs(groups) do
    local c = boardCard(b, i)
    c:SetWidth(cw)
    c.box:SetColors(s.panel, s.border)
    c.icon:SetTexture(g.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    c.title:SetText(g.title or ""); c.title:SetTextColor(rgb(g.color or s.text)); c.title:SetWidth(cw - 90)
    c.sub:SetText(ns.CapFirst(g.sub or "")); c.sub:SetTextColor(rgb(s.muted)); c.sub:SetWidth(cw - 50)
    c.count:Set(tostring(g.count or #(g.names or {})), g.color or a)
    c.line:SetVertexColor(1, 1, 1, 0.07)
    for _, r in ipairs(c.rows) do r:Hide() end
    local names = g.names or {}
    for j, d in ipairs(names) do
      local r = boardRow(c, j)
      r.d = d
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6, -48 - (j - 1) * LINE_H); r:SetPoint("RIGHT", c, "RIGHT", -6, 0)
      r.left:SetText(d.text or ""); r.left:SetTextColor(rgb(d.color or s.text)); r.left:SetWidth(cw - 24 - (d.right and 70 or 0))
      r.right:SetText(d.right or ""); r.right:SetTextColor(rgb(d.rightColor or s.muted))
      r:Show()
    end
    local h = 54 + math.max(1, #names) * LINE_H
    if #names == 0 then
      local r = boardRow(c, 1); r.d = nil
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6, -48); r:SetPoint("RIGHT", c, "RIGHT", -6, 0)
      r.left:SetText(g.emptyLine or "Personne"); r.left:SetTextColor(rgb(s.muted)); r.right:SetText(""); r:Show()
    end
    c:SetHeight(h)
    -- Colonne la moins haute (cartes rangées en quinconce)
    local k = 1
    for kk = 2, BOARD_COLS do if colY[kk] < colY[k] then k = kk end end
    c:ClearAllPoints(); c:SetPoint("TOPLEFT", b.child, "TOPLEFT", (k - 1) * (cw + BOARD_GAP), -colY[k])
    colY[k] = colY[k] + h + BOARD_GAP
    c:Show()
  end
  local H = 10
  for k = 1, BOARD_COLS do H = math.max(H, colY[k]) end
  b.child:SetWidth(BODY_W - 16); b.child:SetHeight(H)
  b.off = 0; b:SetVerticalScroll(0)
  b.empty:SetText(#groups == 0 and (emptyText or "") or ""); b.empty:SetTextColor(rgb(s.muted))
  b:Show()
end

local function editPopup(key, label, onAccept)
  ns.Ask({ text = label, edit = "", accept = ACCEPT or "OK", cancel = CANCEL or "Annuler", onAccept = function(t) onAccept(t or "") end })
end



-- Auto-inspection de l'affichage : après chaque page affichée, les textes coupés, débordant de la fenêtre
-- ou posés sans largeur sont notés dans WFO_DB.uiAudit (lu hors du jeu pour corriger la mise en page)
local function pageKey()
  local k = hub.page or "?"
  if hub.page == "guild" then k = k .. ":" .. tostring(hub.gtab) .. (hub.gtab == "bank" and (":" .. tostring(hub.gbView)) or "")
  elseif hub.page == "instances" then k = k .. (hub.instSel and (":" .. tostring(hub.instSel) .. ":" .. tostring(hub.instTab)) or ":liste")
  elseif hub.page == "talents" then k = k .. ":" .. tostring(hub.talTab)
  elseif hub.page == "profs" then k = k .. ":" .. tostring(hub.profSel) end
  return k
end
local function auditLayout(err)
  if not (ns.db and hub and hub:IsShown()) then return end
  local L, R, T, B = hub:GetLeft(), hub:GetRight(), hub:GetTop(), hub:GetBottom()
  if not (L and R) then return end
  local issues, n = {}, 0
  for fs in pairs(allTexts) do
    if fs.IsVisible and fs:IsVisible() then
      local t = fs:GetText()
      if type(t) == "string" and t ~= "" and t ~= " " then
        n = n + 1
        local plain = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "¤")
        local need, w = fs:GetStringWidth() or 0, fs:GetWidth() or 0
        local okT, trunc = pcall(function() return fs:IsTruncated() end)
        local kind
        if okT and trunc then kind = "coupé"
        elseif w > 0 and need > w + 2 and (fs.GetNumLines and fs:GetNumLines() or 1) <= 1 then kind = "coupé" end
        local fl, fr, ft, fb = fs:GetLeft(), fs:GetRight(), fs:GetTop(), fs:GetBottom()
        -- Lignes de liste défilées hors de vue : rognées par le défilement, pas un défaut
        local offscreen = ft and (fb > T or ft < B)
        if offscreen then kind = nil
        elseif not kind and fl and (fl < L - 1 or fr > R + 1) then kind = "hors fenêtre" end
        if kind and #issues < 60 then
          issues[#issues + 1] = string.format("%s | %s | besoin %.0f / place %.0f | x=%.0f y=%.0f",
            kind, plain:sub(1, 90), need, w, (fl or 0) - L, T - (ft or 0))
        end
      end
    end
  end
  local db = ns.db
  db.uiAudit = db.uiAudit or {}
  db.uiAudit[pageKey()] = { t = time(), texts = n, issues = issues, err = err and tostring(err) or nil,
    size = string.format("%.0fx%.0f", R - L, T - B) }
end
-- Toute erreur de l'inspection est gardée aussi (sinon un rapport absent ne dit rien)
local function safeAudit(e)
  local ok, why = pcall(auditLayout, e)
  if ns.db then ns.db.uiAuditErr = (not ok) and tostring(why) or nil; ns.db.uiAuditRun = (ns.db.uiAuditRun or 0) + 1 end
end
ns.HubAudit = function() safeAudit() end
ns._auditLayout = auditLayout

---------------------------------------------------------------------------
-- Ouverture
---------------------------------------------------------------------------
-- FORGEVER ouvert sur la page Équipement, pièce choisie (case d'enchantement de la fiche du personnage du jeu)
function ns:ShowHubSlot(slot)
  self:ShowHub("gear")
  hub.selKey = "slot:" .. slot
  self:ShowHub("gear")
end

-- Les cadres des pages : cachés avant de dessiner une page, et après une page qui n'a pas pu s'afficher
function HX.pickFirst()
  hub.selKey = false
  for _, d in ipairs(hub.list or {}) do
    if not d.header and (d.id or d.link) then
      hub.selKey, hub.selData = rowKey(d), d
      for _, r in ipairs(hub.rows) do if r:IsShown() then paintRow(r) end end
      return
    end
  end
end
function ns._HideViews()
  for _, c in ipairs(hub.cards) do c:Hide() end
  if ns._PvpHide then ns._PvpHide() end
  for _, k in ipairs({ "grid", "showcase", "gmap", "gpvp", "board", "bankGrid", "typeGrid", "armory", "talGrid", "instView", "homeView" }) do
    if hub[k] then hub[k]:Hide() end
  end
  -- (cadres des pages ajoutées par un module : la fenêtre des hauts faits d'origine)
  for _, v in pairs(ns._EXTRA_VIEWS or {}) do if v.Hide then v:Hide() end end
end
function ns:ShowHub(page)
  if not hub then
    hub = build()
    -- Première ouverture : polices personnalisées pas encore prêtes, textes reposés ensuite
    if C_Timer then for _, d in ipairs({ 0.2, 1, 3 }) do C_Timer.After(d, function()
      pcall(refreshFonts)
      if d == 3 then hub.fontsReady = true end
      -- (menu et boutons ajustés à leurs textes, dont la largeur vient de changer)
      if hub:IsShown() then pcall(updateBadges); pcall(placeHead); pcall(fitToolbar) end
    end) end end
  end
  -- Même page (déplier une ligne, cocher un filtre…) : la liste garde sa position de défilement
  local keepScroll = (page == nil or page == hub.page) and hub.scroll and hub.scroll.GetVerticalScroll and hub.scroll:GetVerticalScroll() or 0
  if page == "progress" then page = "home" end -- (ancienne page Progression, réunie au tableau de bord)
  if page == "confort" then page = "settings:perso" end -- (ancienne page Confort, réunie aux réglages)
  -- Autre page : recherche, choix et défilement repartent de zéro ; en quittant Améliorations, plus de filtre d'emplacement
  if page and page ~= hub.page then
    searchTyped = searchTyped + 1; hub.searchBox.wait = false
    if hub.page == "upgrades" then hub.filterSlot = false end
    hub.query = nil; hub.cbQuery, hub.tmogQuery = false, false; hub.selKey = false; hub.armoryReset = true; resetScroll(); keepScroll = 0
    hub.find = false; if ns._FindHide then ns._FindHide() end
  end
  if not hub:IsShown() then hub.armoryReset = true end
  -- Vue de la page Métiers (« learn », « cost »…)
  if ns._PERSO_VIEWS[page or ""] then hub.profTab, page = ns._PERSO_VIEWS[page], "profs" end
  if type(page) == "string" and page:sub(1, 2) == "g:" then
    local t = page:sub(3)
    local v = ns._GUILD_VIEWS[t]
    if v then hub[v[2]] = v[3]; t = v[1] end
    hub.gtab, hub.query, hub.cbQuery, hub.gMember, hub.gRecipes, hub.find = t, nil, false, false, false, false
    if ns._FindHide then ns._FindHide() end
    if t == "showcase" then hub.gShowPage, hub.showRank = 1, false end -- (l'aperçu s'ouvre sur toi)
    page = "guild"
  end
  -- Section ajoutée par un module (Hauts faits) : « préfixe:vue » ouvre sa page sur cette vue
  local sec = HX.sectionOf(page)
  if sec then
    if page ~= sec.page then hub.secView = page elseif not hub.secView or not HX.sectionOf(hub.secView) or HX.sectionOf(hub.secView) ~= sec then hub.secView = sec.nav[1] and sec.nav[1][1] end
    page = sec.page
  end
  -- Réglages d'une partie (clic droit sur son bouton de la minimap) : la fenêtre passe de ce côté
  if page == "settings:guild" or page == "settings:perso" then
    local side = page:sub(10)
    if side == "guild" and not PAGE_FUNCS.guild then side = "perso" end
    if side == "perso" and not PAGE_FUNCS.home then side = "guild" end
    if hub.page ~= "settings" or hub.side ~= side then hub.query = nil; hub.selKey = false; resetScroll(); keepScroll = 0 end
    hub.side, page = side, "settings"
  end
  -- Guilde seulement : seules la guilde et les réglages existent (une page demandée qui n'y est pas : on le dit, audit
  -- du 19/12/2026)
  local asked = page
  if guildOnly() and page ~= nil and page ~= "guild" and page ~= "settings" and not HX.sectionOf(page) then page = "guild" end
  if type(asked) == "string" and asked ~= "home" and (asked ~= page or not PAGE_FUNCS[asked]) and ns.Notice then
    ns.Notice(ns.FrEn("Cette page n'est pas dans ce que tu utilises : Réglages › Ce que tu utilises.", "This page isn't part of what you use: Settings › What you use."))
  end
  -- Réglages › Apparence : rouvrir sur la dernière page de la session précédente
  local last = not hub.page and ns.ConfortOn and ns:ConfortOn("hubLastPage") and ns.db.hubLastPage or nil
  hub.page = page or hub.page or last or (guildOnly() and "guild" or "home")
  if guildOnly() and hub.page ~= "guild" and hub.page ~= "settings" and not HX.sectionOf(hub.page) then hub.page = "guild" end
  -- Page d'une partie non chargée (Mon personnage ou Guilde désactivé) : première page disponible
  if not PAGE_FUNCS[hub.page] then
    hub.page = (PAGE_FUNCS.home and "home") or (PAGE_FUNCS.guild and "guild") or "settings"
  end
  -- Onglet de la guilde fixé avant de peindre le menu (sinon rien n'y est surligné à la première ouverture)
  if hub.page == "guild" then hub.gtab = hub.gtab or "overview" end
  -- Côté de la fenêtre : la guilde ou « Mon personnage » (les réglages restent du côté d'où on vient)
  local secNow = HX.sectionOf(hub.page)
  if hub.page == "guild" then hub.side = "guild"
  elseif secNow and not secNow.inPerso then hub.side = secNow.key
  elseif hub.page ~= "settings" then hub.side = "perso"; hub.lastPerso = hub.page end
  if hub.page ~= "settings" then ns.db.hubLastPage = hub.page end
  -- Menu unique (21/12/2026), rebâti seulement à la première ouverture ou quand ce qu'il montre change ; navGuild dit
  -- seulement si la page ouverte est une page de la guilde
  hub.navGuild = guildSide()
  local stamp = tostring(GetGuildInfo and GetGuildInfo("player")) .. tostring(guildOnly()) .. tostring(ns.GuildKey and ns.GuildKey()) .. tostring(HX.moduleOff("achievements"))
  if hub.navMenu ~= "all" or hub.navStamp ~= stamp then hub.navStamp = stamp; buildNav(hub) end
  hub.toolFirst, hub.titleX = false, 0
  hub.detailOn = DETAIL_PAGES[hub.page] ~= nil
  -- Liste des instances : pas de panneau de détail (il sert au butin d'une instance)
  if hub.page == "instances" and (not hub.instSel or (hub.instTab or "boss") ~= "loot") then hub.detailOn = false end
  hub.detailEmpty = DETAIL_PAGES[hub.page] or false
  ns._HideViews()
  -- (page réaffichée : le personnage 3D reste, le cacher le rechargerait)
  if hub.tmogView and hub.page ~= "transmog" then hub.tmogView:Hide() end
  -- Panneau de détail à sa place habituelle (la page Équipement le déplace)
  hub.detail:ClearAllPoints()
  hub.detail:SetPoint("TOPRIGHT", hub.body, "TOPRIGHT", 0, LIST_TOP); hub.detail:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", 0, 0)
  hub.subX = false
  ns._Well(false)
  -- Cadres qui ont une zone de texte (Métiers, Réglages) : laissés affichés pendant que leur page se redessine. Cacher
  -- une zone de texte lui retire le clavier, et la lettre suivante partait dans les raccourcis du jeu. La page qui s'en
  -- sert les garde (hub.kept) ; les autres les cachent une fois dessinées.
  hub.kept = false
  if hub.craftView then ns._CraftTitle(false) end
  if slotMenu then slotMenu:Hide() end
  if ns._CloseChoiceMenu then ns._CloseChoiceMenu() end
  if ns._specMenu then ns._specMenu:Hide() end
  hub.scroll:Show()
  hub.detailShown = hub.detailOn and true or false -- (toujours là, 21/12/2026 : « Liste et détail »)
  if hub.detailShown then hub.detail:Show() else hub.detail:Hide() end
  placeList(LIST_TOP)
  if guildOnly() then
    local gname, rankName = nil, nil
    if GetGuildInfo then gname, rankName = GetGuildInfo("player") end
    local who = self:PlayerFullName() or ""
    if not gname then who = who .. "  ·  sans guilde"
    elseif ns.isStr(rankName) and rankName ~= "" then who = who .. "  ·  " .. rankName end
    hub.subtitle:SetText(who)
    hub.specButton:Hide()
  else
    hub.subtitle:SetText(self:PlayerFullName() or "")
    hub.specButton:Update(self:SpecState())
    hub.specButton:Show()
  end
  -- Recherche de l'en-tête : texte de la page et invite adaptée
  local sb = hub.searchBox
  local typed = hub.query or hub.find or ""
  if sb:GetText() ~= typed and not sb.wait then sb:SetText(typed) end
  sb.hint:SetText((ns._FindOwn and not ns._FindOwn() and SEARCH_HINTS.all) or ((hub.page == "guild" and hub.gtab == "bank") and SEARCH_HINTS.guildBank)
    or ((searchTarget() == "guild" and hub.gtab ~= "crafts") and SEARCH_HINTS.members)
    or SEARCH_HINTS[searchTarget()] or SEARCH_HINTS.lookup)
  applySkin()
  HX.seeMark(hub.side); HX.seeMark(hub.page); HX.seeMark(hub.secView)
  pcall(ns._DrawSections)
  hub.sheetButton:Update(guildOnly() and ns.GuildKey() ~= nil) -- (sinon : l'onglet « Ma fiche » de « Guilde »)
  updateBadges()
  if not hub:IsShown() then
    for _, f in pairs(allTexts) do f.ok = nil end -- fenêtre rouverte : tous les textes sont reposés une fois
    hub:Show(); if hub.Raise then hub:Raise() end
  end
  pcall(HX.fitTabs) -- (avant la page : elle se dessine à sa hauteur)
  local ok, err = pcall(PAGE_FUNCS[hub.page])
  -- Ligne choisie disparue de la liste : panneau refermé, liste reposée en pleine largeur
  -- (rien de choisi, ou plus dans la liste : la première ligne ; liste vide : elle prend toute la largeur)
  if ok and hub.detailShown and hub.page ~= "gear" and not hub.selData then HX.pickFirst() end
  if ok and hub.detailShown and hub.page ~= "gear" and not hub.selData then
    hub.selKey, hub.detailShown = false, false
    hub.detail:Hide(); placeList(LIST_TOP)
    ok, err = pcall(PAGE_FUNCS[hub.page])
  end
  if not ok then hub.kept = false end
  for _, v in pairs(hub.craftViews) do if v ~= hub.kept then v:Hide() end end
  if hub.settingsView and hub.settingsView ~= hub.kept then hub.settingsView:Hide() end
  if not ok then
    if ns.LogError then pcall(ns.LogError, ns, err) end
    -- Page à moitié dessinée (des cadres blancs) : cachée, sinon elle couvre le message
    ns._HideViews()
    if hub.tmogView then hub.tmogView:Hide() end
    hub.scroll:Show()
    showText("Cette page n'a pas pu s'afficher. Tape /reload ; si ça recommence, tape /wfo erreurs et envoie le message.\n\n|cff808080" .. tostring(err) .. "|r")
  end
  pcall(placeHead)
  pcall(fitToolbar)
  -- Auto-inspection après pose des polices (la largeur des textes n'est juste qu'une fois affichés)
  if C_Timer then
    hub.auditToken = (hub.auditToken or 0) + 1
    local tok, e = hub.auditToken, (not ok) and err or nil
    -- Auto-inspection de la mise en page : seulement en mode développeur, jamais pour les joueurs
    if ns.db and ns.db.opts and ns.db.opts.devAudit then
      C_Timer.After(0.5, function() if hub.auditToken == tok then safeAudit(e) end end)
    end
  end
  -- Textes reposés juste après l'affichage (chiffres invisibles si la police n'était pas prête)
  if C_Timer and not hub.fontPending then
    hub.fontPending = true
    C_Timer.After(0.15, function() hub.fontPending = false; pcall(refreshFonts, hub.fontsReady == true) end)
  end
  -- Détail : la ligne choisie si elle est toujours dans la liste (la page Équipement gère le sien)
  if hub.detailShown and hub.page ~= "gear" then
    if hub.selData then showDetail(hub.selData) else setDetail(nil) end
  end
  -- Position de défilement reprise (le jeu la remet à zéro quand la liste est redessinée), aussi juste après
  -- l'affichage, quand la hauteur de la liste est connue
  if ns.isNum(keepScroll) and keepScroll > 0 and hub.scroll.SetVerticalScroll then
    local function restore()
      local maxS = hub.scroll.GetVerticalScrollRange and hub.scroll:GetVerticalScrollRange() or keepScroll
      if ns.isNum(maxS) then hub.scroll:SetVerticalScroll(math.min(keepScroll, math.max(0, maxS))) end
    end
    pcall(restore)
    if C_Timer then C_Timer.After(0, function() pcall(restore) end) end
  end
end

function ns:ToggleHub()
  if hub and hub:IsShown() then hub:Hide() else self:ShowHub() end
end

function ns:IsHubShown() return hub and hub:IsShown() end

-- Mise à jour de la page affichée (seulement si la fenêtre est ouverte ; « only » = cette page seulement)
-- Menu des spés (bouton de l'en-tête, Tableau de bord) : « Automatique » (d'après tes talents) en tête, puis les
-- spés de la classe arbre par arbre, variantes comprises ; « tes talents » : celles de l'arbre où sont tes points
function ns:OpenSpecMenu(anchor)
  local m = ns._specMenu
  if m and m:IsShown() and m.anchor == anchor then m:Hide() return end
  if not m then
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent); catcher:SetFrameStrata("FULLSCREEN"); catcher:Hide()
    m = CreateFrame("Frame", "WFOSpecMenu", UIParent)
    m:SetFrameStrata("FULLSCREEN_DIALOG"); m:EnableMouse(true)
    m.box = box(m, "BACKGROUND", 8)
    m.title = text(m, "GameFontNormal", 12, "bold"); m.title:SetPoint("TOPLEFT", 12, -10)
    m.note = text(m, "GameFontHighlightSmall", 10); m.note:SetPoint("TOPLEFT", m.title, "BOTTOMLEFT", 0, -3)
    m.rows, m.lines = {}, {}
    catcher:SetScript("OnClick", function() m:Hide() end)
    m:SetScript("OnShow", function() catcher:Show() end)
    m:SetScript("OnHide", function() catcher:Hide() end)
    if UISpecialFrames then tinsert(UISpecialFrames, "WFOSpecMenu") end
    ns._specMenu = m
  end
  local s, a = skin(), accent()
  m.box:SetColors(s.panel, s.border)
  m.title:SetText("Ta spécialisation"); m.title:SetTextColor(rgb(s.text))
  m.note:SetText("Elle décide des statistiques, de l'équipement et des talents conseillés."); m.note:SetTextColor(rgb(s.muted))
  local entries, st = self:SpecChoices()
  for _, r in ipairs(m.rows) do r:Hide() end
  for _, l in ipairs(m.lines) do l:Hide() end
  local y, width, nl = -46, math.max(260, math.ceil((m.note:GetStringWidth() or 0) + 24)), 0
  for i, e in ipairs(entries) do
    if e.gap or i == 2 then
      nl = nl + 1
      local l = m.lines[nl]
      if not l then l = m:CreateTexture(nil, "ARTWORK"); l:SetTexture(WHITE); l:SetHeight(1); m.lines[nl] = l end
      l:ClearAllPoints(); l:SetPoint("TOPLEFT", 10, y - 3); l:SetPoint("TOPRIGHT", -10, y - 3); l:SetVertexColor(rgb(s.border)); l:Show()
      y = y - 7
    end
    local r = m.rows[i]
    if not r then
      r = CreateFrame("Button", nil, m)
      r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(); r.hl:SetTexture(WHITE); r.hl:SetVertexColor(1, 1, 1, 0.07)
      r.check = text(r, "GameFontHighlight", 12, "bold"); r.check:SetPoint("LEFT", 10, 0)
      r.label = text(r, "GameFontHighlight", 12, "medium"); r.label:SetPoint("LEFT", 28, 0); r.label:SetWordWrap(false)
      r.sub = text(r, "GameFontHighlightSmall", 10); r.sub:SetWordWrap(false)
      r.tag = text(r, "GameFontHighlightSmall", 10); r.tag:SetPoint("RIGHT", -10, 0); r.tag:SetJustifyH("RIGHT")
      m.rows[i] = r
    end
    local auto = e.key == "AUTO"
    local h = auto and 36 or 22
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 4, y); r:SetPoint("TOPRIGHT", -4, y); r:SetHeight(h)
    r.check:SetText(e.checked and "✓" or ""); r.check:SetTextColor(rgb(a))
    r.label:SetText(e.label); r.label:SetTextColor(rgb(e.checked and a or s.text))
    r.label:ClearAllPoints()
    if auto then
      r.label:SetPoint("TOPLEFT", 28, -4)
      r.sub:ClearAllPoints(); r.sub:SetPoint("TOPLEFT", r.label, "BOTTOMLEFT", 0, -3)
      local det = ns.SpecShortName(st.detected or st.key)
      r.sub:SetText(st.split and ("D'après tes talents (" .. st.split .. ") : " .. det) or ("Détectée : " .. det))
      r.sub:SetTextColor(rgb(s.muted)); r.sub:Show()
      r.tag:SetText("")
    else
      r.label:SetPoint("LEFT", 28, 0)
      r.sub:Hide()
      r.tag:SetText(e.mine and "tes talents" or ""); r.tag:SetTextColor(rgb(s.muted))
    end
    local need = 28 + (r.label:GetStringWidth() or 0) + 16 + (r.tag:GetStringWidth() or 0) + 14
    if auto then need = math.max(need, 28 + (r.sub:GetStringWidth() or 0) + 14) end
    width = math.max(width, math.ceil(need))
    local key = e.key
    r:SetScript("OnClick", function() m:Hide(); ns:PickSpec(key) end)
    r:Show()
    y = y - h
  end
  m:SetSize(width + 8, -y + 8)
  m.anchor = anchor
  m:ClearAllPoints(); m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
  m:Show()
end

function ns:RefreshHub(only)
  if not (hub and hub:IsShown()) then return end
  if only and hub.page ~= only then return end
  self:ShowHub(hub.page)
end

-- Pages qui ne montrent rien des sacs : un objet ramassé ne les reconstruit pas (audit du 19/12/2026)
local NO_BAGS = { settings = true, talents = true, achievements = true, heritage = true, guild = true }
function ns.PageIgnoresBags() return hub ~= nil and hub:IsShown() and NO_BAGS[hub.page] == true end
-- Rafraîchissement regroupé (messages de la guilde en rafale) : une seule reconstruction toutes les 0,3 s,
-- et jamais en combat (fait à la sortie du combat)
local soonPending, soonOnly = false, nil
function ns:RefreshHubSoon(only)
  if not (hub and hub:IsShown()) then return end
  if only and hub.page ~= only then return end
  -- Déjà en attente pour une autre page (tout un combat parfois) : la demande vaut alors pour la page affichée
  if soonPending then if soonOnly ~= only then soonOnly = nil end return end
  soonPending, soonOnly = true, only
  local function run()
    if InCombatLockdown and InCombatLockdown() then C_Timer.After(1, run) return end
    soonPending = false
    ns:RefreshHub(soonOnly)
  end
  if C_Timer and C_Timer.After then C_Timer.After(0.3, run) else soonPending = false; ns:RefreshHub(only) end
end

-- Changement de thème : la fenêtre existante est repeinte (la recréer laissait l'ancienne en mémoire, WoW ne
-- détruisant jamais un cadre) ; page, filtres et onglets sont gardés
function ns:RebuildHub()
  self:ShowHub(hub and hub.page)
end

-- Noms d'objets reçus du serveur : on remplit à nouveau ce qui est affiché, sans recalculer la page
function ns:RefreshHubItems()
  if not (hub and hub:IsShown()) then return end
  for _, r in ipairs(hub.rows) do
    if r:IsShown() and r.data then fillRow(r, r.data) end
  end
  if ns.RefreshCraftBook then ns:RefreshCraftBook() end
  if ns._HomeRefill then ns._HomeRefill() end
  -- Recherche d'une recette : le nom manquant d'un objet de la guilde est arrivé, la liste est refaite
  if hub.page == "guild" and hub.gtab == "crafts" and (hub.cbQuery or hub.query or "") ~= "" and C_Item and C_Item.IsItemDataCachedByID then
    for _, id in ipairs(ns._craftersMissing or {}) do
      local ok, v = pcall(C_Item.IsItemDataCachedByID, id)
      if ok and v then ns:RefreshHubSoon("guild") break end
    end
  end
  if hub.page == "gear" then
    -- Page Équipement : le panneau de droite aussi (noms des composants, des améliorations)
    updateArmory(true)
    local slot = type(hub.selKey) == "string" and tonumber(hub.selKey:match("^slot:(%d+)$"))
    if slot then slotDetail(slot) elseif ns._GearSummary then ns._GearSummary() end
  elseif hub.detailShown and hub.selData then showDetail(hub.selData) end
  -- Banque de guilde en quadrillage : liserés de qualité et recherche, une fois les objets chargés
  if hub.bankGrid and hub.bankGrid:IsShown() and ns._RefreshBankGrid then ns._RefreshBankGrid() end
  -- Banque par type : noms et qualités arrivés, groupes et tri refaits
  if hub.typeGrid and hub.typeGrid:IsShown() and hub.page == "bags" then ns:ShowHub("bags") end
end


---------------------------------------------------------------------------
-- Pages des modules (Mon personnage, Guilde) : elles sont chargées par leurs propres dossiers et lisent les
-- variables de cette fenêtre (à jour, même réaffectées) par un environnement partagé
---------------------------------------------------------------------------
do
  local GET, SET = {}, {}
  GET.ADDON = function() return ADDON end; SET.ADDON = function(v) ADDON = v end
  GET.ns = function() return ns end; SET.ns = function(v) ns = v end
  GET.W = function() return W end; SET.W = function(v) W = v end
  GET.H = function() return H end; SET.H = function(v) H = v end
  GET.HEADER_H = function() return HEADER_H end; SET.HEADER_H = function(v) HEADER_H = v end
  GET.BODY_H = function() return BODY_H end; SET.BODY_H = function(v) BODY_H = v end
  GET.PAD = function() return PAD end; SET.PAD = function(v) PAD = v end
  GET.DETAIL_W = function() return DETAIL_W end; SET.DETAIL_W = function(v) DETAIL_W = v end
  GET.DETAIL_GAP = function() return DETAIL_GAP end; SET.DETAIL_GAP = function(v) DETAIL_GAP = v end
  GET.ROW_H = function() return ROW_H end; SET.ROW_H = function(v) ROW_H = v end
  GET.HEAD_ROW_H = function() return HEAD_ROW_H end; SET.HEAD_ROW_H = function(v) HEAD_ROW_H = v end
  GET.LIST_TOP = function() return LIST_TOP end; SET.LIST_TOP = function(v) LIST_TOP = v end
  GET.showTiles = function() return showTiles end; SET.showTiles = function(v) showTiles = v end
  GET.BODY_W = function() return BODY_W end; SET.BODY_W = function(v) BODY_W = v end
  GET.MEDIA = function() return MEDIA end; SET.MEDIA = function(v) MEDIA = v end
  GET.WHITE = function() return WHITE end; SET.WHITE = function(v) WHITE = v end
  GET.hub = function() return hub end; SET.hub = function(v) hub = v end
  GET.showBoard = function() return showBoard end; SET.showBoard = function(v) showBoard = v end
  GET.HX = function() return HX end
  GET.NAV = function() return NAV end; SET.NAV = function(v) NAV = v end
  GET.GUILD_NAV = function() return GUILD_NAV end; SET.GUILD_NAV = function(v) GUILD_NAV = v end
  GET.guildOnly = function() return guildOnly end; SET.guildOnly = function(v) guildOnly = v end
  GET.CATEGORIES = function() return CATEGORIES end; SET.CATEGORIES = function(v) CATEGORIES = v end
  GET.CATEGORY_NAMES = function() return CATEGORY_NAMES end; SET.CATEGORY_NAMES = function(v) CATEGORY_NAMES = v end
  GET.QCOLOR = function() return QCOLOR end; SET.QCOLOR = function(v) QCOLOR = v end
  GET.WEAPON_LOC_NAMES = function() return WEAPON_LOC_NAMES end; SET.WEAPON_LOC_NAMES = function(v) WEAPON_LOC_NAMES = v end
  GET.DETAIL_PAGES = function() return DETAIL_PAGES end; SET.DETAIL_PAGES = function(v) DETAIL_PAGES = v end
  GET.SEARCH_HINTS = function() return SEARCH_HINTS end; SET.SEARCH_HINTS = function(v) SEARCH_HINTS = v end
  GET.SKINS = function() return SKINS end; SET.SKINS = function(v) SKINS = v end
  GET.slotMenu = function() return slotMenu end; SET.slotMenu = function(v) slotMenu = v end
  GET.SKIN_ORDER = function() return SKIN_ORDER end; SET.SKIN_ORDER = function(v) SKIN_ORDER = v end
  GET.skin = function() return skin end; SET.skin = function(v) skin = v end
  GET.accent = function() return accent end; SET.accent = function(v) accent = v end
  GET.rgb = function() return rgb end; SET.rgb = function(v) rgb = v end
  GET.FONT_FILES = function() return FONT_FILES end; SET.FONT_FILES = function(v) FONT_FILES = v end
  GET.TEMPLATE_FONT = function() return TEMPLATE_FONT end; SET.TEMPLATE_FONT = function(v) TEMPLATE_FONT = v end
  GET.setFont = function() return setFont end; SET.setFont = function(v) setFont = v end
  GET.allTexts = function() return allTexts end; SET.allTexts = function(v) allTexts = v end
  GET.text = function() return text end; SET.text = function(v) text = v end
  GET.refreshFonts = function() return refreshFonts end; SET.refreshFonts = function(v) refreshFonts = v end
  GET.tipNearCursor = function() return tipNearCursor end; SET.tipNearCursor = function(v) tipNearCursor = v end
  GET.roundRect = function() return roundRect end; SET.roundRect = function(v) roundRect = v end
  GET.box = function() return box end; SET.box = function(v) box = v end
  GET.fade = function() return fade end; SET.fade = function(v) fade = v end
  GET.shadow = function() return shadow end; SET.shadow = function(v) shadow = v end
  GET.styleButton = function() return styleButton end; SET.styleButton = function(v) styleButton = v end
  GET.makeButton = function() return makeButton end; SET.makeButton = function(v) makeButton = v end
  GET.closeOnClickAway = function() return closeOnClickAway end; SET.closeOnClickAway = function(v) closeOnClickAway = v end
  GET.openChoiceMenu = function() return openChoiceMenu end; SET.openChoiceMenu = function(v) openChoiceMenu = v end
  GET.flatButton = function() return flatButton end; SET.flatButton = function(v) flatButton = v end
  GET.paint = function() return paint end; SET.paint = function(v) paint = v end
  GET.pill = function() return pill end; SET.pill = function(v) pill = v end
  GET.itemIcon = function() return itemIcon end; SET.itemIcon = function(v) itemIcon = v end
  GET.itemName = function() return itemName end; SET.itemName = function(v) itemName = v end
  GET.categoryOf = function() return categoryOf end; SET.categoryOf = function(v) categoryOf = v end
  GET.slotsOf = function() return slotsOf end; SET.slotsOf = function(v) slotsOf = v end
  GET.linkInChat = function() return linkInChat end; SET.linkInChat = function(v) linkInChat = v end
  GET.buildDetail = function() return buildDetail end; SET.buildDetail = function(v) buildDetail = v end
  GET.setDetail = function() return setDetail end; SET.setDetail = function(v) setDetail = v end
  GET.qhex = function() return qhex end; SET.qhex = function(v) qhex = v end
  GET.GREY = function() return GREY end; SET.GREY = function(v) GREY = v end
  GET.GREEN = function() return GREEN end; SET.GREEN = function(v) GREEN = v end
  GET.RED = function() return RED end; SET.RED = function(v) RED = v end
  GET.rankTag = function() return rankTag end; SET.rankTag = function(v) rankTag = v end
  GET.craftersOf = function() return craftersOf end; SET.craftersOf = function(v) craftersOf = v end
  GET.itemDetail = function() return itemDetail end; SET.itemDetail = function(v) itemDetail = v end
  GET.showDetail = function() return showDetail end; SET.showDetail = function(v) showDetail = v end
  GET.rowKey = function() return rowKey end; SET.rowKey = function(v) rowKey = v end
  GET.paintRow = function() return paintRow end; SET.paintRow = function(v) paintRow = v end
  GET.rowOnEnter = function() return rowOnEnter end; SET.rowOnEnter = function(v) rowOnEnter = v end
  GET.rowOnLeave = function() return rowOnLeave end; SET.rowOnLeave = function(v) rowOnLeave = v end
  GET.rowOnClick = function() return rowOnClick end; SET.rowOnClick = function(v) rowOnClick = v end
  GET.makeRow = function() return makeRow end; SET.makeRow = function(v) makeRow = v end
  GET.setSwitch = function() return setSwitch end; SET.setSwitch = function(v) setSwitch = v end
  GET.fillRow = function() return fillRow end; SET.fillRow = function(v) fillRow = v end
  GET.ARMORY_LEFT = function() return ARMORY_LEFT end; SET.ARMORY_LEFT = function(v) ARMORY_LEFT = v end
  GET.ARMORY_RIGHT = function() return ARMORY_RIGHT end; SET.ARMORY_RIGHT = function(v) ARMORY_RIGHT = v end
  GET.ARMORY_BOTTOM = function() return ARMORY_BOTTOM end; SET.ARMORY_BOTTOM = function(v) ARMORY_BOTTOM = v end
  GET.SLOT_FRAME = function() return SLOT_FRAME end; SET.SLOT_FRAME = function(v) SLOT_FRAME = v end
  GET.EXTRA_SLOT_NAMES = function() return EXTRA_SLOT_NAMES end; SET.EXTRA_SLOT_NAMES = function(v) EXTRA_SLOT_NAMES = v end
  GET.slotLabel = function() return slotLabel end; SET.slotLabel = function(v) slotLabel = v end
  GET.slotLink = function() return slotLink end; SET.slotLink = function(v) slotLink = v end
  GET.makeSlot = function() return makeSlot end; SET.makeSlot = function(v) makeSlot = v end
  GET.TREE_TINT = function() return TREE_TINT end; SET.TREE_TINT = function(v) TREE_TINT = v end
  GET.buildTalentGrid = function() return buildTalentGrid end; SET.buildTalentGrid = function(v) buildTalentGrid = v end
  GET.talentButton = function() return talentButton end; SET.talentButton = function(v) talentButton = v end
  GET.talentLine = function() return talentLine end; SET.talentLine = function(v) talentLine = v end
  GET.drawTalentGrid = function() return drawTalentGrid end; SET.drawTalentGrid = function(v) drawTalentGrid = v end
  GET.DRESS_PIECES = function() return DRESS_PIECES end; SET.DRESS_PIECES = function(v) DRESS_PIECES = v end
  GET.DRESS_ALT = function() return DRESS_ALT end; SET.DRESS_ALT = function(v) DRESS_ALT = v end
  GET.PANEL_RGB = function() return PANEL_RGB end; SET.PANEL_RGB = function(v) PANEL_RGB = v end
  GET.raceBackdrop = function() return raceBackdrop end; SET.raceBackdrop = function(v) raceBackdrop = v end
  GET.buildArmory = function() return buildArmory end; SET.buildArmory = function(v) buildArmory = v end
  GET.bestBySlot = function() return bestBySlot end; SET.bestBySlot = function(v) bestBySlot = v end
  GET.updateArmory = function() return updateArmory end; SET.updateArmory = function(v) updateArmory = v end
  GET.OK_GAIN = function() return OK_GAIN end; SET.OK_GAIN = function(v) OK_GAIN = v end
  GET.slotDetail = function() return slotDetail end; SET.slotDetail = function(v) slotDetail = v end
  GET.resetScroll = function() return resetScroll end; SET.resetScroll = function(v) resetScroll = v end
  GET.searchTarget = function() return searchTarget end; SET.searchTarget = function(v) searchTarget = v end
  GET.onSearch = function() return onSearch end; SET.onSearch = function(v) onSearch = v end
  GET.styleSearch = function() return styleSearch end; SET.styleSearch = function(v) styleSearch = v end
  GET.build = function() return build end; SET.build = function(v) build = v end
  GET.applySkin = function() return applySkin end; SET.applySkin = function(v) applySkin = v end
  GET.updateBadges = function() return updateBadges end; SET.updateBadges = function(v) updateBadges = v end
  GET.clearToolbar = function() return clearToolbar end; SET.clearToolbar = function(v) clearToolbar = v end
  GET.toolSlot = function() return toolSlot end; SET.toolSlot = function(v) toolSlot = v end
  GET.toolButton = function() return toolButton end; SET.toolButton = function(v) toolButton = v end
  GET.fitToolbar = function() return fitToolbar end; SET.fitToolbar = function(v) fitToolbar = v end
  GET.placeList = function() return placeList end; SET.placeList = function(v) placeList = v end
  GET.showRows = function() return showRows end; SET.showRows = function(v) showRows = v end
  GET.showText = function() return showText end; SET.showText = function(v) showText = v end
  GET.gainRight = function() return gainRight end; SET.gainRight = function(v) gainRight = v end
  GET.PAGE_FUNCS = function() return PAGE_FUNCS end; SET.PAGE_FUNCS = function(v) PAGE_FUNCS = v end
  GET.ATT_ICONS = function() return ATT_ICONS end; SET.ATT_ICONS = function(v) ATT_ICONS = v end
  GET.STEP_ICONS = function() return STEP_ICONS end; SET.STEP_ICONS = function(v) STEP_ICONS = v end
  GET.attIcon = function() return attIcon end; SET.attIcon = function(v) attIcon = v end
  GET.STATUS = function() return STATUS end; SET.STATUS = function(v) STATUS = v end
  GET.NEXT_STATUS = function() return NEXT_STATUS end; SET.NEXT_STATUS = function(v) NEXT_STATUS = v end
  GET.classColor = function() return classColor end; SET.classColor = function(v) classColor = v end
  GET.classIcon = function() return classIcon end; SET.classIcon = function(v) classIcon = v end
  GET.className = function() return className end; SET.className = function(v) className = v end
  GET.buildGrid = function() return buildGrid end; SET.buildGrid = function(v) buildGrid = v end
  GET.showGrid = function() return showGrid end; SET.showGrid = function(v) showGrid = v end
  GET.editPopup = function() return editPopup end; SET.editPopup = function(v) editPopup = v end
  GET.pageKey = function() return pageKey end; SET.pageKey = function(v) pageKey = v end
  GET.auditLayout = function() return auditLayout end; SET.auditLayout = function(v) auditLayout = v end
  GET.safeAudit = function() return safeAudit end; SET.safeAudit = function(v) safeAudit = v end
  local G = _G
  local CACHE = { string = true, math = true, table = true, pairs = true, ipairs = true, type = true, tostring = true, tonumber = true,
    select = true, pcall = true, next = true, unpack = true, format = true, wipe = true, tinsert = true, max = true, min = true, floor = true }
  ns.HubEnv = setmetatable({}, {
    __index = function(t, k)
      local g = GET[k]
      if g then return g() end
      local v = G[k]
      if v ~= nil and CACHE[k] then rawset(t, k, v) end
      return v
    end,
    __newindex = function(t, k, v)
      local s = SET[k]
      if s then s(v) else rawset(t, k, v) end
    end,
  })
end

---------------------------------------------------------------------------
-- Manette (18/12/2026, ce que What's Training permettait dans ses fenêtres) : seulement si le réglage est allumé et
-- qu'une manette est active, hors combat. Croix haut/bas : ligne ; A : ouvrir ; X : clic droit ; B : fermer ;
-- gâchettes hautes : onglet ; gâchettes basses : vue de l'onglet. Les autres boutons restent au jeu.
---------------------------------------------------------------------------
local function padSetup() -- (dans sa propre fonction : le fichier est au plafond de variables locales)
local padIdx, padRow = 0, nil
local padMarks = setmetatable({}, { __mode = "k" })
local function padOn()
  if not ns:ConfortOn("hubPad") or InCombatLockdown() then return false end
  local ok, on = pcall(function() return C_GamePad and C_GamePad.IsEnabled and C_GamePad.IsEnabled() end)
  return ok and on == true
end
local function padPick(row)
  if padRow and padRow ~= row then pcall(rowOnLeave, padRow); if padMarks[padRow] then padMarks[padRow]:Hide() end end
  padRow = row
  if not row then return end
  local m = padMarks[row]
  if not m then
    m = row:CreateTexture(nil, "OVERLAY"); m:SetAllPoints(); m:SetColorTexture(1, 0.82, 0, 0.12)
    padMarks[row] = m
  end
  m:Show()
  pcall(rowOnEnter, row)
end
local function padUsable(d) return d and (not d.header or d.onClick ~= nil) end
local function padMove(step)
  local L = hub and hub.list
  if not L or #L == 0 then return end
  local i = padIdx
  repeat i = i + step until i < 1 or i > #L or padUsable(L[i])
  if i < 1 or i > #L then return end
  padIdx = i
  -- La ligne choisie reste visible : la liste défile jusqu'à elle
  local h, off = hub.scroll:GetHeight(), hub.scroll:GetVerticalScroll()
  if ns.isNum(h) and ns.isNum(off) and ns.isNum(L.y[i]) then
    local top, bottom = L.y[i], L.y[i] + (L.h[i] or 0)
    if top < off then hub.scroll:SetVerticalScroll(top)
    elseif bottom > off + h then hub.scroll:SetVerticalScroll(bottom - h) end
    ns._DrawRows()
  end
  padPick(L.row and L.row[i])
end
-- Onglets du haut (sans les séparateurs), et vues de l'onglet affiché
local function padTabs()
  local out, cur = {}, nil
  for _, e in ipairs(NAV) do
    if not e.sep and e[1] then
      out[#out + 1] = e
      if e[1] == hub.page then cur = #out end
      for _, v in ipairs(e.views or {}) do if v[1] == hub.page then cur = #out end end
    end
  end
  return out, cur
end
function ns._HubPadButton(button)
  if not (hub and hub:IsShown()) or not padOn() then return false end
  if button == "PADDUP" or button == "PADDDOWN" then padMove(button == "PADDUP" and -1 or 1); return true end
  if button == "PAD1" or button == "PAD3" then
    if padRow and padRow:IsShown() then
      local b = button == "PAD1" and "LeftButton" or "RightButton"
      local h = padRow:GetScript("OnClick") or rowOnClick
      pcall(h, padRow, b)
    end
    return true
  end
  if button == "PAD2" then hub:Hide(); return true end
  if button == "PADLSHOULDER" or button == "PADRSHOULDER" then
    local tabs, cur = padTabs()
    if #tabs == 0 then return true end
    local n = ((cur or 1) - 1 + (button == "PADRSHOULDER" and 1 or -1)) % #tabs + 1
    padIdx = 0; padPick(nil)
    ns:ShowHub(tabs[n][1])
    return true
  end
  if button == "PADLTRIGGER" or button == "PADRTRIGGER" then
    local tabs, cur = padTabs()
    local views = cur and tabs[cur].views
    if not views then return true end
    local at = 1
    for i, v in ipairs(views) do if v[1] == hub.page then at = i end end
    local n = (at - 1 + (button == "PADRTRIGGER" and 1 or -1)) % #views + 1
    padIdx = 0; padPick(nil)
    ns:ShowHub(views[n][1])
    return true
  end
  return false
end
ns._HubPad = { pick = function() return padRow, padIdx end } -- (tests)
local padHooked = false
local function padCapture()
  if not hub or InCombatLockdown() then return end
  local on = hub:IsShown() and padOn()
  if hub.EnableGamePadButton then pcall(hub.EnableGamePadButton, hub, on) end
  if not padHooked then
    padHooked = true
    hub:SetScript("OnGamePadButtonDown", function(self, button)
      local used = ns._HubPadButton(button)
      if self.SetPropagateKeyboardInput and not InCombatLockdown() then pcall(self.SetPropagateKeyboardInput, self, not used) end
    end)
    hub:HookScript("OnShow", function() padIdx = 0; padRow = nil; padCapture() end)
    hub:HookScript("OnHide", function() padPick(nil); padIdx = 0; padCapture() end)
  end
end
ns.ConfortWhen("hubPad", function() padCapture() end)
ns.ConfortEvent("hubPad", { "GAME_PAD_ACTIVE_CHANGED", "GAME_PAD_CONNECTED", "GAME_PAD_DISCONNECTED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }, function(event)
  -- Combat qui commence : la manette revient tout de suite au jeu (ses sorts), même fenêtre ouverte
  if event == "PLAYER_REGEN_DISABLED" then
    if hub and hub.EnableGamePadButton then pcall(hub.EnableGamePadButton, hub, false) end
    padPick(nil)
    return
  end
  padCapture()
end)
-- (fenêtre construite à la première ouverture : la manette s'y branche à ce moment-là)
local showHub = ns.ShowHub
function ns:ShowHub(...)
  local r = showHub(self, ...)
  if ns:ConfortOn("hubPad") then padCapture() end
  return r
end
end
padSetup()
