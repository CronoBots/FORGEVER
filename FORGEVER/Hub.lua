local ADDON, ns = ...

-- Fenêtre principale : bannière étoilée, menu en haut avec compteurs (une entrée par page), panneau de
-- détail, vue armurerie avec le personnage en 3D, interrupteurs dans les réglages.
-- Textures dessinées par tools/art/make_art.mjs (Media\*.tga) ; police Inter (Media\Fonts, licence OFL).
-- Clic : détail · Maj + clic : lien dans le chat · clic droit : liste de souhaits.

-- Taille de la fenêtre (agrandie le 09/12/2026 : 1000 × 680 auparavant) ; réduite à l'ouverture si l'écran est trop petit
-- (21/12/2026, « j'aime bcp ce style de menu », choix « Onglets + pages à gauche ») : puis « Menu dans le style battlenet ») : HEADER_H = TOPNAV_H :
-- une seule ligne en haut (logo et spé, un onglet par sujet, roue, croix) ; dessous, à gauche, la recherche et les pages du sujet
local W, H = 1200, 774
local HEADER_H, TOPNAV_H, PAD = 56, 56, 20
local NAVBTN_H = 56 -- (hauteur d'un bouton du menu, avant sa mise en liste)
local DETAIL_W, DETAIL_GAP = 340, 14
local ROW_H, HEAD_ROW_H = 46, 40 -- (lignes plus hautes, 21/12/2026 : « Liste et détail »)
local LIST_TOP = -60 -- haut des listes, sous le titre (ses boutons à droite) et le sous-titre
local showTiles
local BODY_W = W - 2 * PAD
local BODY_H = H - TOPNAV_H - 9 - 17 -- (marges au-dessus et au-dessous de la page)
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8x8"
local hub

-- Les pages, rangées par petit sujet : ce sont eux qu'on allume et qu'on éteint dans les réglages (Ce que tu utilises), et
-- la recherche les lit. Un sujet éteint emporte toutes ses pages (ns.PageOn). Le menu, lui, suit HX.SUBJECTS plus bas : un
-- onglet en haut par grand sujet, ses pages à gauche. n[2] : nom court ; title : nom complet ; n[4] : adresse à ouvrir,
-- quand ce n'est pas le nom de la page ; views : { adresse, nom, icône }. Les pages de la guilde ont une adresse « g: ».
local NAV = {
  { "home", "Accueil", "Interface\\Icons\\INV_Misc_Rune_01", title = "Tableau de bord" },
  { "gear", "Équipement", "Interface\\Icons\\INV_Chest_Plate06", views = {
    { "gear", "Équipement", "Interface\\Icons\\INV_Chest_Plate06" },
    { "enchants", "Mes enchantements", "Interface\\Icons\\Trade_Engraving" },
    { "sets", "Ensembles", "Interface\\Icons\\INV_Chest_Chain_15" } } },
  { "transmog", "Transmo", "Interface\\Icons\\INV_Chest_Cloth_17", title = "Transmogrification" },
  { "talents", "Talents", "Interface\\Icons\\Ability_Marksmanship", views = {
    { "talents", "Talents", "Interface\\Icons\\Ability_Marksmanship" },
    { "trainer", "Sorts à apprendre", "Interface\\Icons\\INV_Misc_Book_11" } } },
  { "pets", "Familiers", "Interface\\Icons\\Ability_Hunter_BeastTaming" },
  { "upgrades", "Améliorations", "Interface\\Icons\\Spell_ChargePositive", views = {
    { "upgrades", "Améliorations", "Interface\\Icons\\Spell_ChargePositive" },
    { "fullset", "Ensemble complet", "Interface\\Icons\\INV_Chest_Chain_15" },
    { "wish", "Liste de souhaits", "Interface\\Icons\\INV_Misc_Note_01" },
    { "upcoming", "Objets à venir", "Interface\\Icons\\INV_Misc_PocketWatch_02" },
    { "lookup", "Tous les objets", "Interface\\Icons\\INV_Misc_Spyglass_02" } } },
  { sep = true },
  { "instances", "Donjons", "Interface\\Icons\\INV_Misc_Key_10", title = "Donjons et raids", views = {
    { "instances", "Donjons et raids", "Interface\\Icons\\INV_Misc_Key_10" },
    { "saves", "Raids de la semaine", "Interface\\Icons\\INV_Misc_Head_Dragon_01" },
    { "reals", "Réaux de Terremine", "Interface\\Icons\\INV_Misc_Coin_04" },
    { "attune", "Harmonisations", "Interface\\Icons\\INV_Misc_Key_03" },
    { "books", "Livres de bibliothèque", "Interface\\Icons\\INV_Misc_Book_09" } } },
  { "pvp", "PvP", "Interface\\Icons\\" .. ns.PVP_ICON, views = {
    { "pvp", "Mon PvP", "Interface\\Icons\\" .. ns.PVP_ICON },
    { "pvpshop", "Récompenses", "Interface\\Icons\\INV_Misc_Coin_02", desc = "Ce qui s'achète avec ton honneur et tes marques" },
    { "g:pvp", "Classement PvP", "Interface\\Icons\\INV_BannerPVP_01", desc = "Podium, course aux rangs et trophées de la semaine" } } },
  { "cquests", "Quêtes", "Interface\\Icons\\INV_Misc_Book_07", title = "Quêtes de classe" },
  { "rares", "Rares et coffres", "Interface\\Icons\\Ability_Hunter_MarkedForDeath" },
  { "skull", "Monstres à marquer", "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01" },
  { "find", "Où trouver", "Interface\\Icons\\INV_Misc_Spyglass_02", desc = "Où récupérer un ingrédient le plus facilement" },
  -- (27/12/2026, « tout mais 100 % pro et complet » : celles qui te manquent, et d'où elles viennent — Collection.lua)
  { "collection", "Montures et mascottes", "Interface\\Icons\\Ability_Mount_RidingHorse" },
  -- (01/01/2027 : une seule page au lieu de deux, Hauts faits et Héritage — HubStatistiques.lua)
  { "stats", "Statistiques", "Interface\\Icons\\INV_Misc_Spyglass_02" },
  { sep = true },
  { "bags", "Sacs", "Interface\\Icons\\INV_Misc_Bag_08", title = "Sacs et banque" },
  { "ah", "Hôtel des ventes", "Interface\\Icons\\INV_Misc_Coin_02" },
  { "profs", "Métiers", "Interface\\Icons\\Trade_BlackSmithing", "craftsum", views = {
    { "craftsum", "Vue d'ensemble", "Interface\\Icons\\INV_Misc_Note_02" },
    { "recipes", "Recettes", "Interface\\Icons\\Trade_BlackSmithing" },
    { "learn", "Recettes à apprendre", "Interface\\Icons\\INV_Scroll_03" },
    { "plan", "Monter son métier", "Interface\\Icons\\Spell_ChargePositive" },
    { "cost", "Coûts et bénéfices", "Interface\\Icons\\INV_Misc_Coin_01" },
    { "shop", "Liste de courses", "Interface\\Icons\\INV_Crate_01" },
    { "crates", "Caisses et commissions", "Interface\\Icons\\INV_Crate_03" },
    { "masters", "Maîtres et rangs", "Interface\\Icons\\INV_Misc_Book_11" },
    { "camp", "Bonus de campement", "Interface\\Icons\\Spell_Fire_Fire" },
    { "favor", "Faveur des marchands", "Interface\\Icons\\INV_Misc_Coin_17" } } },
  { "chars", "Persos", "Interface\\Icons\\Achievement_Character_Orc_Male", title = "Mes personnages", views = {
    { "chars", "Mes personnages", "Interface\\Icons\\Achievement_Character_Orc_Male" },
    { "reps", "Réputations", "Interface\\Icons\\INV_Misc_Note_02" } } },
  { "g:overview", "Membres", "Interface\\Icons\\INV_Shirt_GuildTabard_01", desc = "Qui est là, leur équipement, et ta fiche", views = {
    { "g:overview", "Vue d'ensemble", "Interface\\Icons\\INV_Shirt_GuildTabard_01", desc = "En ligne, prochaine sortie, composition" },
    { "g:members", "Membres", "Interface\\Icons\\Achievement_Character_Orc_Male", desc = "Personnages, rerolls, rôles, iLvl, classes" },
    { "g:gear", "Équipement", "Interface\\Icons\\INV_Chest_Plate06", desc = "Niveau d'objet, pièces à enchanter" },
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
    { "g:speed", "Vitesse des donjons", "Interface\\Icons\\INV_Misc_PocketWatch_01", desc = "Les meilleurs temps de la guilde ou de tous les joueurs, donjon par donjon" },
    { "g:ach", "Hauts faits", "Interface\\Icons\\Achievement_Level_60", desc = "Tes hauts faits, la guilde et les joueurs de l'addon croisés" } } },
  { "settings", "Réglages", "Interface\\Icons\\INV_Misc_Gear_01", pin = true },
}
-- Adresses des vues de la page Métiers (HubMetiers.lua) : « learn » → hub.profTab…
ns._PERSO_VIEWS = { craftsum = "sum", masters = "learn", camp = "learn", favor = "learn", recipes = "book", learn = "learn", plan = "plan", cost = "cost", shop = "list" }
-- Description courte de chaque page (infobulles du menu, recherche, Réglages › Menu)
local NAV_DESC = { home = "Résumé, priorités et évolution", gear = "Ton personnage et ses pièces", sets = "Tous les ensembles, et tes pièces", enchants = "Le meilleur pour chaque pièce, et ses composants", transmog = "Sets à essayer en 3D",
  upgrades = "Ce qui t'améliore le plus, par emplacement", fullset = "Les pièces qui vont le mieux ensemble", upcoming = "Ce qui arrive bientôt",
  talents = "Tes arbres et les builds conseillés", trainer = "Sorts que tu peux apprendre",
  lookup = "Où obtenir chaque objet", wish = "Objets que tu vises", bags = "Ce que tu as sur toi",
  ah = "Prix, bonnes affaires, reventes", instances = "Boss, butin et quêtes", saves = "Ceux déjà faits, et la remise à zéro", reals = "Boss qui en donnent encore, et quoi acheter", attune = "Clés et quêtes d'accès", books = "Les livres à trouver, et les récompenses",
  profs = "Toutes les recettes, et les tiennes", recipes = "Toutes les recettes, et les tiennes", learn = "Recettes à apprendre, et où", plan = "Quoi fabriquer pour dépenser le moins", cost = "Ce que te coûte chaque recette",
  craftsum = "Tes métiers, tous les autres, et les maîtres près de toi", masters = "Les rangs de tes métiers et tous les maîtres de ton camp", camp = "Les objets de campement et leur effet", favor = "Les recettes achetées avec la faveur",
  shop = "Composants à réunir", crates = "Laquelle te coûte le moins", pvp = "Rang et récompenses", chars = "Tous tes personnages et leurs recharges",
  reps = "Factions, rangs et récompenses", cquests = "Sorts, montures et objets de classe", pets = "Familles, techniques et bêtes rares", rares = "Les rares de chaque zone, leur butin, et les coffres", skull = "La macro qui cible un monstre et lui met un crâne", collection = "Celles qui te manquent, et d'où elles viennent", stats = "Ce que le jeu compte pour toi, et celles de ton accueil",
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
  { "g:gear", "Équipement", "Interface\\Icons\\INV_Chest_Plate06", desc = "Niveau d'objet, pièces à enchanter" },
  -- Classements : la vitesse des donjons ici ; le JcJ et les hauts faits ajoutés par leur module (ns.AddGuildView)
  { "g:speed", "Classements", "Interface\\Icons\\INV_BannerPVP_01", title = "Vitesse des donjons", desc = "Les meilleurs temps et les classements de la guilde", views = {
    { "g:speed", "Vitesse des donjons", "Interface\\Icons\\INV_Misc_PocketWatch_01", desc = "Les meilleurs temps de la guilde ou de tous les joueurs, donjon par donjon" } } },
  { sep = true },
  { "g:crafts", "Recettes", "Interface\\Icons\\Trade_BlackSmithing", desc = "Toutes les recettes, qui les fait, où les trouver" },
  { "g:artisans", "Artisans", "Interface\\Icons\\Trade_Engineering", desc = "Qui fait quoi, et les recharges prêtes" },
  { "g:shop", "Courses", "Interface\\Icons\\INV_Crate_01", title = "Liste de courses", desc = "Composants à réunir" },
  { sep = true },
  { "g:bank", "Banque", "Interface\\Icons\\INV_Misc_Bag_08", title = "Banque de guilde", desc = "Contenu, dépôts et retraits" },
  { "settings", "Réglages", "Interface\\Icons\\INV_Misc_Gear_01", desc = "Utilisation, alertes, icône", pin = true },
}
-- Le menu (21/12/2026, « j'aime bcp ce style de menu [...] c'est plus intuitif », choix « Onglets + pages à gauche ») : un
-- onglet en haut par grand sujet, ses pages à gauche, plus aucun onglet dans les pages. { clé, nom, icône, { pages } }, « - » :
-- un trait fin. Une page éteinte, d'un module coupé ou qui n'est pas pour ce personnage n'est pas là ; un sujet vide non plus.
ns._SUBJECTS = { perso = {
  -- (30/12/2026, « réorganiser aussi le sens des boutons horizontaux et le sens du contenu des menus verticaux [...] le plus
  -- logique et le plus intuitif possible », choix « Par sujet, strict ») : chaque page dans le sujet où on la cherche.
  -- De gauche à droite : toi (personnage, équipement, listes, familier), ce que tu fais (métiers, donjons, JcJ, monde),
  -- puis ta guilde. Plus d'onglet Progression : ses pages sont chez le personnage, dans les donjons ou dans le monde.
  -- (31/12/2026, « regarde le menu horizontal/vertical de chaque onglet », choix « les cinq points », « sans rien perdre
  -- mais en optimisant tout ») : en haut, dans l'ordre où on joue — toi, ton équipement, où aller le chercher (donjons,
  -- JcJ), comment le payer (métiers, HV), le monde, la guilde. À gauche, « #Titre » : un petit titre de groupe à la place
  -- d'un trait, là où la liste est longue (Personnage, Guilde). Aucune page retirée : test_menu_cinq_points.lua.
  -- (01/01/2027, « oui tu peux construire tout ce que l'on vient de décider ensemble ») : huit onglets. Le premier porte le
  -- prénom du personnage et s'ouvre sur l'accueil ; le troisième, le nom de sa classe (talents, sorts, quêtes de classe, et
  -- les familiers du chasseur). Donjons et Monde sont réunis dans PvE. Chaque page à un seul endroit, aucune perdue.
  { "home", "Personnage", "INV_Misc_Rune_01", { "home", "#Progression", "reps", "achievements", "stats", "heritage", "#Collections", "collection", "books", "#Mes affaires", "bags", "chars" } },
  { "gear", "Équipement", "INV_Chest_Plate06", { "gear", "upgrades", "wish", "enchants", "sets", "#Catalogue", "lookup", "transmog" } },
  { "class", "Classe", "Ability_Marksmanship", { "#Ta classe", "talents", "trainer", "cquests", "#Familiers", "pets" } },
  { "dungeons", "PvE", "INV_Misc_Key_10", { "#Donjons et raids", "instances", "saves", "attune", "reals", "g:speed", "#Monde", "rares", "skull" } },
  { "pvp", "PvP", ns.PVP_ICON, { "pvp", "#Récompenses", "pvpshop", "#Comparer", "g:pvp" } },
  { "crafts", "Métiers", "Trade_BlackSmithing", { "#Mes métiers", "craftsum", "recipes", "learn", "plan", "cost", "shop", "find", "crates" } },
  { "auction", "HV", "INV_Misc_Coin_02", { "ah" } },
  { "guild", "Guilde", "INV_Shirt_GuildTabard_01", { "g:overview", "#Membres", "g:members", "g:map", "g:me", "#Raids", "g:events", "g:att", "g:gear",
    "#En commun", "g:bank", "g:artisans", "g:ach" } },
}, guild = { -- (« Guilde seulement »)
  { "home", "Accueil", "INV_Shirt_GuildTabard_01", { "g:overview" } },
  { "members", "Membres", "Achievement_Character_Orc_Male", { "g:members", "g:gear", "g:map", "g:me" } },
  { "raids", "Raids", "INV_Misc_Head_Dragon_01", { "g:events", "g:att" } },
  { "crafts", "Métiers", "Trade_BlackSmithing", { "g:crafts", "g:artisans", "g:shop" } },
  { "bank", "Banque", "INV_Misc_Bag_08", { "g:bank" } },
  { "ranks", "Classements", "INV_BannerPVP_01", { "g:speed", "g:pvp", "g:ach" } },
} }
-- Nom d'une page dans la liste de gauche, quand il diffère du sien (l'onglet dit déjà le sujet)
ns._LEFT_NAMES = { home = "Vue d'ensemble", pets = "Familles", gear = "Mon équipement", enchants = "Enchantements", attune = "Accès aux raids", collection = "Montures, mascottes", ["g:att"] = "Accès de tous", ["g:gear"] = "Équipement de tous", learn = "À apprendre", crates = "Caisses", books = "Livres", chars = "Mes persos", bags = "Sacs et banque",
  transmog = "Transmo", cquests = "Quêtes de classe", ["g:overview"] = "Vue d'ensemble", ["g:bank"] = "Banque" }
-- Adresse d'une vue de la guilde → page et vue : { hub.gtab, champ de la vue, valeur } (cds : les cooldowns sont dans
-- la colonne de droite d'« Artisans »)
ns._GUILD_VIEWS = { crafts = { "crafts", "gCraftView", "list" }, fav = { "crafts", "gCraftView", "fav" },
  artisans = { "crafts", "gCraftView", "who" }, cds = { "crafts", "gCraftView", "who" }, shop = { "crafts", "gCraftView", "shop" },
  events = { "events", "gEvView", "list" }, avail = { "events", "gEvView", "avail" }, report = { "events", "gEvView", "report" },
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
  ["g:manage"] = { "g:members", "Gestion de la guilde" }, ["g:journal"] = { "g:overview", "Journal de la guilde" }, ["g:fun"] = { "g:overview", "Records pour rire" }, ["g:report"] = { "g:events", "Comptes rendus de raid" },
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
  if t == "events" and hub.gEvView == "report" then return "g:report" end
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
  if hub.profTab == "learn" then
    if hub.profView == "trainers" then return ns.PageOn("masters") and "masters" or "learn" end
    if hub.profView == "camp" then return ns.PageOn("camp") and "camp" or "learn" end
    if hub.profSrc == "favor" and not hub.profView then return ns.PageOn("favor") and "favor" or "learn" end
  end
  return ({ sum = "craftsum", learn = "learn", plan = "plan", cost = "cost", list = "shop" })[hub.profTab or "book"] or "recipes"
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
  for i, n in ipairs(NAV) do if n[1] == "bags" then at = i - 1 end end -- (à la fin du groupe des donjons, avant son trait)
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
-- Pages d'avant, réunies à d'autres : épingles, dernière page gardée
ns._OLD_PAGES = { bis = "gear", bislist = "gear", top = "gear", best3 = "upgrades", progress = "home", ["ach:stats"] = "stats", ["her:stats"] = "stats" }
-- Vue d'un menu de titre qui s'ouvre vraiment (sa page existe : module coché ; audit du 19/12/2026)
local function viewOk(key)
  if hasPage(key) then return true end
  local s = HX.sectionOf and HX.sectionOf(key)
  if s and PAGE_FUNCS[s.page] then return true end
  -- (page de la guilde : son module chargé, et une guilde ; celle d'un autre module, « g:pvp », ajoutée par lui)
  return type(key) == "string" and key:find("^g:") ~= nil and PAGE_FUNCS.guild ~= nil and ns._GuildEntry(key) ~= nil
    and (guildOnly() or ns.GuildKey() ~= nil or key == "g:speed" or key == "g:pvp") -- (classements : aussi tous les joueurs)
end
ns._ViewOk = viewOk -- (tests)
-- Pages de la guilde sans onglet à elles : la même page existe déjà dans le menu
HX.ALIAS = { ["g:crafts"] = "recipes", ["g:fav"] = "recipes", ["g:shop"] = "shop", ["g:classes"] = "g:members", ["g:specs"] = "g:members", ["g:manage"] = "g:members", ["g:journal"] = "g:overview", ["g:fun"] = "g:overview", ["g:report"] = "g:events", ["g:banklog"] = "g:bank" }
-- Pages réunies sur une seule ligne du menu (22/12/2026, « tout doit être intuitif, sans devoir chercher dans tous les
-- onglets ») : la ligne ouvre la première, un choix « Voir » en tête de la page mène aux autres. Chacune garde son adresse
-- (commandes, recherche, liens) et son interrupteur. { adresse, nom du choix, on = choisi ?, set = avant d'ouvrir }
HX.VIEWS = {
  upgrades = { { "upgrades", "Mes 3 meilleures" }, { "fullset", "Ensemble complet" }, { "upcoming", "À venir" } },
  learn = { { "learn", "Recettes" }, { "masters", "Maîtres" }, { "favor", "Faveur des marchands" }, { "camp", "Campement" } },
  ["g:members"] = { { "g:members", "Portraits", on = function() return not ns.db.gMembersList end, set = function() ns.db.gMembersList = nil end },
    { "g:members", "Liste", on = function() return ns.db.gMembersList and true or false end, set = function() ns.db.gMembersList = true end }, { "g:showcase", "Aperçu 3D" },
    { "g:manage", "Gestion" } },
  ["g:events"] = { { "g:events", "Sorties" }, { "g:avail", "Disponibilités" }, { "g:report", "Comptes rendus" } },
  ["g:overview"] = { { "g:overview", "Tableau de bord" }, { "g:journal", "Journal" }, { "g:fun", "Records pour rire" } },
}
HX.HOST = {} -- page réunie → la ligne du menu où elle est
for host, l in pairs(HX.VIEWS) do for _, v in ipairs(l) do if v[1] ~= host then HX.HOST[v[1]] = host end end end
-- Le choix « Voir » de la page ouverte, avant ses autres boutons (n° 0) ; une page seule n'en a pas. when : la page en a un
-- maintenant (boutique PvP)
function HX.putViews()
  local key = HX.curKey()
  local l = hub.page ~= "settings" and not hub.toolFirst and HX.VIEWS[HX.HOST[key] or key]
  if l and l.when and not l.when() then l = nil end
  local choices, cur = {}, nil
  for i, v in ipairs(l or {}) do
    if v[1] == key or ns.PageOn(v[1]) then
      choices[#choices + 1] = { i, v[2] }
      if v[1] == key and (not v.on or v.on()) then cur = i end
    end
  end
  if #choices < 2 then if hub.toolButtons[0] then hub.toolButtons[0]:Hide() end return end
  HX.segChoice(0, "Voir", choices, cur, function(i)
    if l[i].set then l[i].set() end
    HX.resetScroll(); ns:ShowHub(l[i][1])
  end)
end
-- Filtres d'une page qui cachent des lignes : { hub = { champ = départ }, t = table de la page, def = { champ = départ } }.
-- Un seul filtre changé : « Réinitialiser » au bout des boutons, pour qu'une liste courte s'explique d'un coup d'œil
HX.FILTERS = { gear = { hub = { topSpec = false, topClass = false }, when = function() return hub.planTab == "bis" end }, -- (liste BiS d'une autre classe ou spé)
  transmog = { hub = { tmogFilter = "all", tmogType = false, tmogQuality = false } },
  learn = { hub = { profSrc = false, profSlot = false } }, favor = { hub = { profSlot = false } } }
-- (départ : une valeur, ou une fonction qui la donne)
function HX.eachFilter(f, fn)
  for k, d in pairs(f.hub or {}) do fn(hub, k, d) end
  for k, d in pairs(f.def or {}) do if type(d) == "function" then d = d() end; fn(f.t, k, d) end
end
function HX.putReset()
  local f = hub.page ~= "settings" and not hub.toolFirst and HX.FILTERS[HX.curKey()]
  if not f or (f.when and not f.when()) then return end
  local on = false
  HX.eachFilter(f, function(t, k, d) if (t[k] or false) ~= d then on = true end end)
  if not on then return end
  local n = 0
  for i, b in ipairs(hub.toolButtons) do if b:IsShown() then n = i end end
  ns._ToolButton(n + 1, "× Réinitialiser", 110, function()
    HX.eachFilter(f, function(t, k, d) t[k] = d end)
    if f.after then f.after() end
    HX.resetScroll(); ns:ShowHub(hub.page)
  end).tip = "Enlève tous les filtres de cette page"
end
-- Choix d'affichage gardés pour chaque personnage, d'une session à l'autre (une recherche ponctuelle, un emplacement ou une
-- autre classe, repart de zéro)
HX.KEEP = { instFilter = "level", instSort = false, instMine = false, upMine = true, realAll = false, tmogFilter = "all", profOther = false, gGearAll = false }
function HX.keepFilters()
  if not ns.db or not ns.charKey then return end
  local mine
  for k, d in pairs(HX.KEEP) do
    local v = hub[k] or false
    if v ~= d and (type(v) == "string" or type(v) == "boolean") then mine = mine or {}; mine[k] = v end
  end
  if mine or ns.db.hubKeep then ns.db.hubKeep = ns.db.hubKeep or {}; ns.db.hubKeep[ns.charKey] = mine end
end
function HX.restoreFilters()
  local mine = ns.db and type(ns.db.hubKeep) == "table" and ns.db.hubKeep[ns.charKey or ""]
  for k in pairs(HX.KEEP) do if type(mine) == "table" and mine[k] ~= nil then hub[k] = mine[k] end end
end
-- Où se trouve une page : « Équipement › Améliorations » (recherche)
function HX.pathOf(key)
  local s, left = HX.subjectOf(key), HX.leftKey(key)
  local e = s and left and HX.leftEntry(left)
  if not e or left == "home" then return nil end -- (le tableau de bord lui-même ; ses autres pages : « Accueil › Réputations »)
  local a, b = HX.tabName(s), ns.Tr(e[2])
  return a == b and a or a .. " › " .. b
end
-- Module d'une page : décoché, elle quitte le menu tout de suite (son code, lui, s'arrête au rechargement)
HX.PAGE_MODULE = { ah = "FORGEVER_HV", pvp = "FORGEVER_JcJ", pvpshop = "FORGEVER_JcJ", ["g:pvp"] = "FORGEVER_JcJ", ["g:ach"] = "FORGEVER_HautsFaits", achievements = "FORGEVER_HautsFaits", heritage = "FORGEVER_Heritage", rares = "FORGEVER_Rares", skull = "FORGEVER_Monstres", find = "FORGEVER_Monstres", pets = "FORGEVER_Familiers", cquests = "FORGEVER_Quetes",
  reps = "FORGEVER_Quetes" } -- (réputations : rangées avec les quêtes le 26/12/2026, « il faut grouper le module quête et réputation »)
function HX.moduleOff(key)
  local m = HX.PAGE_MODULE[key]
  if m then local _, on, loaded = ns.ModuleState(m); if not (on and loaded) then return true end end
  return (key == "achievements" or key == "g:ach") and not (ns.ConfortOn and ns:ConfortOn("achievements"))
end
-- Petit sujet de cette page (celui de son interrupteur), et la page affichée en ce moment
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
-- Familiers : dans le menu d'un chasseur seulement ; Raids de la semaine : dès qu'un de tes personnages est au niveau 60
-- (la page n'a rien à montrer avant)
function HX.forMe(key)
  if key == "pets" then return select(2, UnitClass("player")) == "HUNTER" end
  if key ~= "saves" then return true end
  if (UnitLevel("player") or 0) >= 60 then return true end
  for _, c in pairs(ns.db and ns.db.chars or {}) do if type(c) == "table" and (tonumber(c.level) or 0) >= 60 then return true end end
  return false
end
function ns.PageOn(key)
  if not guildOnly() then key = HX.ALIAS[key] or key end
  if not HX.viewOn(key) or (HX.HOST[key] and not HX.viewOn(HX.HOST[key])) then return false end
  local n = HX.entryOf(key)
  return not n or n[1] == key or HX.viewOn(n[1])
end
-- Grands sujets, dans l'ordre choisi par le joueur (ns.db.navOrder.tabs, guildTabs ; Réglages › Menu) : l'accueil reste en tête
function ns.NavOrdered(guildMenu)
  local all = ns._SUBJECTS[guildMenu and "guild" or "perso"]
  local saved = ns.db and ns.db.navOrder and ns.db.navOrder[guildMenu and "guildTabs" or "tabs"]
  if type(saved) ~= "table" or #saved == 0 then return all end
  local pos, list = {}, {}
  for i, k in ipairs(saved) do pos[k] = i end
  -- (ordre choisi avant le 01/01/2027 : « Personnage » et « Familiers » sont dans l'onglet de la classe, « Monde » dans PvE)
  pos.class, pos.dungeons = pos.class or pos.char or pos.pets, pos.dungeons or pos.world
  for i, s in ipairs(all) do list[i] = { s = s, at = s[1] == "home" and 0 or pos[s[1]] or (1000 + i) } end
  table.sort(list, function(a, b) return a.at < b.at end)
  for i, x in ipairs(list) do list[i] = x.s end
  return list
end
-- Met un sujet en premier, juste après l'accueil (nil : ordre de départ)
function ns.NavMoveFirst(guildMenu, key)
  ns.db.navOrder = ns.db.navOrder or {}
  local side = guildMenu and "guildTabs" or "tabs"
  if not key then ns.db.navOrder[side] = nil return end
  local list = { key }
  for _, s in ipairs(ns.NavOrdered(guildMenu)) do if s[1] ~= "home" and s[1] ~= key then list[#list + 1] = s[1] end end
  ns.db.navOrder[side] = list
end
-- Nom d'un onglet : le prénom du personnage, le nom de sa classe, sinon le sien
function HX.tabName(s)
  if s[1] == "home" and not guildOnly() then
    local me = (ns:PlayerFullName() or ""):match("^%S+")
    if me then return me end
  elseif s[1] == "class" then
    local ok, name = pcall(UnitClass, "player")
    if ok and ns.isStr(name) and name ~= "" then return name end
  end
  return ns.Tr(s[2])
end
ns._TabName = HX.tabName
-- Pages d'un sujet qui sont allumées ; « - » : un trait, jamais en tête, à la fin ni deux de suite
-- « - » : un trait ; « #Titre » : un petit titre de groupe (ni l'un ni l'autre n'est une page)
function HX.isMark(k) return k == "-" or (type(k) == "string" and k:sub(1, 1) == "#") end
function HX.pagesOf(s)
  local out, sep, n, head = {}, false, 0, nil
  for _, k in ipairs(s[4]) do
    if k == "-" then sep = n > 0
    elseif HX.isMark(k) then head, sep = k, false -- (un titre remplace le trait ; il n'est posé que si son groupe a une page)
    elseif ns.PageOn(k) and HX.forMe(k) then
      if head then out[#out + 1] = head; head = nil
      elseif sep then out[#out + 1] = "-" end
      sep = false
      out[#out + 1] = k; n = n + 1
    end
  end
  return out, n
end
-- Sujets qui ont au moins une page
function HX.subjects()
  local out = {}
  for _, s in ipairs(ns.NavOrdered(guildOnly())) do if select(2, HX.pagesOf(s)) > 0 then out[#out + 1] = s end end
  return out
end
-- Ligne de gauche d'une page : la page elle-même, ou celle qui la contient (une catégorie de la fenêtre des hauts faits)
function HX.leftKey(k)
  if type(k) ~= "string" then return nil end
  if not guildOnly() then k = HX.ALIAS[k] or k end
  local sub = GUILD_SUB[k]
  if sub then k = sub[1] end
  k = HX.HOST[k] or k
  local sec = HX.sectionOf(k)
  if sec and (sec.column or k == sec.first) then k = sec.page end
  return k
end
-- Sujet qui contient cette page
function HX.subjectOf(k)
  k = HX.leftKey(k)
  local sec = HX.sectionOf(k)
  if sec then k = sec.page end
  for _, s in ipairs(ns._SUBJECTS[guildOnly() and "guild" or "perso"]) do for _, p in ipairs(s[4]) do if p == k then return s end end end
end
-- Ce qu'il faut pour écrire la ligne d'une page : { adresse, nom, icône, description, nom complet }
function HX.leftEntry(k)
  for _, n in ipairs(guildOnly() and GUILD_NAV or NAV) do
    for _, v in ipairs(n.views or {}) do
      if v[1] == k then return { k, ns._LEFT_NAMES[k] or v[2], v[3], v.desc or NAV_DESC[k] or (n[1] == k and n.desc) or "", v.title or v[2] } end
    end
    if n[1] == k then return { k, ns._LEFT_NAMES[k] or n.title or n[2], n[3], n.desc or NAV_DESC[k] or "", n.title or n[2] } end
  end
end
local CATEGORIES = {
  { "all", "Tout" }, { "bags", "Sacs" }, { "dungeon", "Donjons" }, { "raid", "Raids" }, { "quest", "Quêtes" },
  { "rep", "Réputation" }, { "craft", "Métiers" }, { "vendor", "Vendeurs" }, { "pvp", "PvP" }, { "ah", "HV" },
}
local CATEGORY_NAMES = { dungeon = "Donjon", raid = "Raid", quest = "Quête", rep = "Réputation", craft = "Métier",
  vendor = "Vendeur", pvp = "PvP", world = "Monde extérieur", other = "Autre" }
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
  fullset = "Choisis un objet pour voir d'où il vient et ce qu'il te rapporte.",
  lookup = "Choisis un objet pour voir d'où il vient et ce qu'il te rapporte.",
  ah = "Choisis une offre pour voir son détail.",
  wish = "Choisis un objet de ta liste.",
  instances = "Choisis un objet pour voir ce qu'il te rapporte.",
  upcoming = "Choisis un objet pour voir ce qu'il te rapporte.",
}
local SEARCH_HINTS = { all = "Boss, objet, recette, page…", guildBank = "Dans la banque", instances = "Donjon, raid, boss…", bags = "Dans tes sacs", lookup = "Chercher un objet", settings = "Rechercher un réglage", guild = "Recette ou métier", members = "Rechercher un membre" }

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
-- « Battle.net » (21/12/2026 : « Il faut modifier tout l'addon pour avoir le style battlenet ») : les tons de l'application
-- Battle.net, gris bleuté très foncé, surfaces plates sans décor, un seul accent bleu vif ; les boutons principaux en bleu
-- plein, texte blanc (lightInk)
-- 22/12/2026 (« remettre les couleurs que nous avions mises tout au début, avec le bleu étoilé […] juste reprendre les
-- couleurs, pas changer les cadres ») : la présentation reste celle-ci, les teintes sont celles de la nuit étoilée
SKINS.bnet = { label = "Nuit étoilée", flat = true, lightInk = true, art = { 1, 1, 1 }, artA = 0 }
for _, k in ipairs({ "bg", "header", "side", "panel", "row", "hover", "border", "text", "muted", "accent" }) do SKINS.bnet[k] = SKINS.night[k] end
local slotMenu -- liste déroulante des emplacements (page Améliorations)
local SKIN_ORDER = { "polar", "official", "night", "gold", "emerald", "dark" }
-- Le seul habillage : la mise en page Battle.net (21/12/2026) aux couleurs de la nuit étoilée (22/12/2026)
local function skin() return SKINS.bnet end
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
-- Majuscules avec les accents du français (string.upper ne touche qu'à l'ASCII) : titres de section façon Battle.net
local UPPER_ACC = { ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["ë"] = "Ë", ["à"] = "À", ["â"] = "Â", ["ä"] = "Ä", ["î"] = "Î", ["ï"] = "Ï",
  ["ô"] = "Ô", ["ö"] = "Ö", ["ù"] = "Ù", ["û"] = "Û", ["ü"] = "Ü", ["ç"] = "Ç", ["œ"] = "Œ", ["æ"] = "Æ", ["ÿ"] = "Ÿ" }
function ns.UpperFR(t)
  if type(t) ~= "string" then return t end
  -- (codes de couleur |cffxxxxxx et |r gardés tels quels ; images |T…|t et |A…|a aussi : pièces d'or d'un titre de liste)
  local keep = {}
  t = t:gsub("|T.-|t", function(c) keep[#keep + 1] = c; return "\4" .. #keep .. "\5" end):gsub("|A.-|a", function(c) keep[#keep + 1] = c; return "\4" .. #keep .. "\5" end)
  local out = t:gsub("(|c%x%x%x%x%x%x%x%x)", function(c) return "\1" .. c:sub(3) .. "\2" end):gsub("|r", "\3")
  out = out:upper():gsub("[\195\197][\128-\191]", function(ch) return UPPER_ACC[ch] or ch end)
  return (out:gsub("\1(%x+)\2", function(h) return "|c" .. h:lower() end):gsub("\3", "|r"):gsub("\4(%d+)\5", function(i) return keep[tonumber(i)] end))
end

---------------------------------------------------------------------------
-- Police Inter (repli sur la police du jeu si le fichier n'est pas encore connu du client)
---------------------------------------------------------------------------
local FONT_FILES = { regular = MEDIA .. "Fonts\\Inter-Regular.ttf", medium = MEDIA .. "Fonts\\Inter-Medium.ttf", bold = MEDIA .. "Fonts\\Inter-SemiBold.ttf" }
-- Modèles du jeu (ils gardent leur couleur par défaut) → graisse et taille
local TEMPLATE_FONT = { GameFontNormal = { "medium", 13 }, GameFontHighlight = { "regular", 13 }, GameFontHighlightSmall = { "regular", 11 },
  GameFontNormalLarge = { "bold", 16 }, GameFontNormalHuge = { "bold", 24 }, GameFontDisableSmall = { "regular", 10 } }
-- Toutes les chaînes créées, avec leur police : un texte posé pendant que le jeu charge une police
-- personnalisée reste parfois invisible (rien n'est redessiné tant qu'il ne change pas). On les repose
-- quelques instants après l'affichage (voir refreshFonts).
local allTexts = setmetatable({}, { __mode = "k" })
-- Réglages › Apparence › Taille du texte : un ou deux points de plus pour ce qui se lit (les grands titres ne bougent pas)
HX.textUp = 0
function HX.textSize(size) return size >= 10 and size <= 16 and size + HX.textUp or size end
local function setFont(obj, kind, size)
  -- (police changée après la création : retenue, sinon refreshFonts remettait celle du départ et les titres de section
  -- changeaient de taille à l'ouverture, 22/12/2026)
  local reg = allTexts[obj]
  if reg and (reg[1] ~= kind or reg[2] ~= size) then reg[1], reg[2], reg.ok = kind, size, nil end
  if reg then size = HX.textSize(size) end
  local O = ns._Off -- (thème « Officiel » : la police des fenêtres du jeu)
  local ok, res = pcall(obj.SetFont, obj, (O and O.font) or FONT_FILES[kind] or FONT_FILES.regular, size, "")
  if ok and res ~= false then return end
  local base = _G.GameFontHighlight
  local path, _, flags
  if base then path, _, flags = base:GetFont() end -- (contour gardé : « base and base:GetFont() » le perdait)
  if path then obj:SetFont(path, size, flags) end
end
local function text(parent, template, size, kind)
  template = template or "GameFontHighlight"
  local fs = ns.TrFS(parent:CreateFontString(nil, "OVERLAY", template))
  local def = TEMPLATE_FONT[template] or TEMPLATE_FONT.GameFontHighlight
  size = size or def[2]
  if size == 10 or size == 11 then size = size + 1 end -- (21/12/2026 : rien de lu au-dessous de 12, 11 pour une note)
  allTexts[fs] = { kind or def[1], size }
  setFont(fs, kind or def[1], size)
  fs:SetJustifyH("LEFT")
  return fs
end
-- Taille changée : tous les textes déjà créés la prennent
function HX.setTextUp(n)
  if n == HX.textUp then return end
  HX.textUp = n
  for fs, f in pairs(allTexts) do f.ok = nil; setFont(fs, f[1], f[2]) end
end
-- Réglages › Apparence › Signes en plus des couleurs : ▲ devant un gain, ▼ devant une perte
HX.signs = false
-- Nombre à virgule (captures du 29/12/2026 : « +42.7 » à droite des lignes, à côté de « 4,4 km » et « ~1,2 marques ») :
-- en français, un nombre seul s'écrit avec une virgule ; un texte plus long (version du jeu, phrase) n'est pas touché
function HX.dec(t)
  if type(t) ~= "string" or ns.LANG == "en" then return t end
  local a, b = t:match("^([%+%-]?%d+)%.(%d+)$")
  if a then return a .. "," .. b end
  -- (01/01/2027, aperçu : « iLvl 61.4 », « 1.5 s » ; une mesure avec son unité s'écrit de la même façon)
  local p, c, d, u = t:match("^(iLvl )(%d+)%.(%d+)()$")
  if p then return p .. c .. "," .. d end
  c, d, u = t:match("^([%+%-]?%d+)%.(%d+)( [%a%%]+)$")
  return c and (c .. "," .. d .. u) or t
end
ns._HubDec = HX.dec -- (tests)
function HX.signed(t)
  if not HX.signs or type(t) ~= "string" then return t end
  if t:find("^%+%d") then return "▲ " .. t elseif t:find("^%-%d") then return "▼ " .. t end
  return t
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
-- Fondu en bas d'une liste qui défile (29/12/2026, captures : la dernière ligne coupée net sur une quarantaine de pages ;
-- choix « Fondu ») : la liste s'efface vers le fond de la page tant qu'il reste des lignes dessous, et plus du tout une
-- fois en bas. Ne prend pas la souris : la molette et les clics passent.
function HX.scrollFade(sf, h)
  local fr = CreateFrame("Frame", nil, sf:GetParent())
  fr:SetPoint("BOTTOMLEFT", sf, "BOTTOMLEFT", 0, 0); fr:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", 0, 0); fr:SetHeight(h or 34)
  pcall(fr.SetFrameLevel, fr, (tonumber(sf:GetFrameLevel()) or 1) + 50)
  fr.t = fade(fr, "OVERLAY", 0, "up"); fr.t:SetAllPoints()
  function fr.sync()
    local range, at = sf:GetVerticalScrollRange(), sf:GetVerticalScroll()
    fr.more = ns.isNum(range) and ns.isNum(at) and range - at > 2 and sf:IsShown() and true or false
    fr:SetShown(fr.more)
    local c = ns._Tones and ns._Tones().card
    if c then fr.t:SetVertexColor(c[1], c[2], c[3], 1) end
  end
  for _, e in ipairs({ "OnVerticalScroll", "OnScrollRangeChanged", "OnShow" }) do sf:HookScript(e, fr.sync) end
  -- (la page a ses propres cadres, la liste est cachée : rien à estomper — accueil et recettes, captures du 01/01/2027)
  sf:HookScript("OnHide", function() fr:Hide() end)
  fr:Hide()
  HX.fades = HX.fades or {}
  HX.fades[#HX.fades + 1] = fr
  return fr
end
ns._ScrollFade = HX.scrollFade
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

-- Style Battle.net pour les fenêtres faites avec les modèles du jeu (21/12/2026, « modifier tout l'addon pour avoir le
-- style battlenet ») : surfaces plates, filet d'un pixel, pas de cadre de pierre ni de bordure d'infobulle.
-- Panneau sur TooltipBackdropTemplate ou BackdropTemplate : fond et filet unis (fill, line : couleurs voulues, sinon
-- celles du thème). Le code qui teinte ensuite le cadre (SetBackdropColor…) continue de fonctionner.
-- TooltipBackdropTemplate n'a pas SetBackdrop en jeu (capture du 21/12/2026 : la fenêtre de vol gardait le cadre des
-- infobulles) : le fond et les quatre filets sont alors dessinés ici.
function ns.Theme.flat(f)
  if rawget(f, "bnetBg") then return end
  local bg = f:CreateTexture(nil, "BACKGROUND", nil, -8); bg:SetTexture(WHITE); bg:SetAllPoints(); f.bnetBg = bg
  local e = {}
  for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = f:CreateTexture(nil, "BORDER"); t:SetTexture(WHITE); t:SetPoint(p[1]); t:SetPoint(p[2])
    if i < 3 then t:SetHeight(1) else t:SetWidth(1) end
    e[i] = t
  end
  f.bnetLines = e
  function f:SetBackdropColor(r, g, b, a) self.bnetBg:SetVertexColor(r, g, b, a or 1) end
  function f:SetBackdropBorderColor(r, g, b, a) for _, t in ipairs(self.bnetLines) do t:SetVertexColor(r, g, b, a or 1) end end
end
function ns.Theme.panel(f, fill, line, alpha)
  if not f then return f end
  local sk = skin()
  local nine = rawget(f, "NineSlice")
  if type(nine) == "table" and nine.Hide then nine:Hide() end
  if type(f.SetBackdrop) == "function" then
    pcall(f.SetBackdrop, f, { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
  else ns.Theme.flat(f) end
  local c, b = fill or ns._Tones().card, line or sk.border
  if f.SetBackdropColor then f:SetBackdropColor(c[1], c[2], c[3], alpha or 0.97) end
  if f.SetBackdropBorderColor then f:SetBackdropBorderColor(b[1], b[2], b[3], 1) end
  return f
end
-- Fenêtre faite avec BasicFrameTemplateWithInset : le dessin du jeu (pierre, titre, liseré) caché, à la place un fond
-- foncé arrondi, son ombre et le titre en blanc ; la croix du jeu reste, en texte gris
function ns.Theme.window(f, title)
  if not f or rawget(f, "bnet") then return f end
  f.bnet = true
  if f.GetRegions then for _, r in ipairs({ f:GetRegions() }) do if type(r) == "table" and r.GetObjectType and r:GetObjectType() == "Texture" then r:Hide() end end end
  for _, k in ipairs({ "NineSlice", "Inset", "TitleBg", "Bg", "TopTileStreaks" }) do local x = rawget(f, k); if x and x.Hide then x:Hide() end end
  f.bnetBox = box(f, "BACKGROUND", 8, nil, -7)
  f.bnetBox:SetColors(ns._Tones().deep, skin().border)
  shadow(f)
  f.bnetHead = f:CreateTexture(nil, "BACKGROUND", nil, -5); f.bnetHead:SetTexture(WHITE)
  f.bnetHead:SetPoint("TOPLEFT", 1, -24); f.bnetHead:SetPoint("TOPRIGHT", -1, -24); f.bnetHead:SetHeight(1)
  f.bnetHead:SetVertexColor(rgb(skin().border))
  -- (bande du titre plus claire, titre à gauche comme les pages ; ouverture en fondu : 22/12/2026)
  f.bnetBand = f:CreateTexture(nil, "BACKGROUND", nil, -5); f.bnetBand:SetTexture(WHITE); f.bnetBand:SetPoint("TOPLEFT", 6, -1); f.bnetBand:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -6, -24)
  f.bnetBand:SetVertexColor(rgb(ns._Tones().card))
  local t = title or rawget(f, "TitleText") or rawget(f, "title")
  if t and t.SetTextColor then
    setFont(t, "bold", 13); t:SetTextColor(rgb(skin().text))
    t:ClearAllPoints(); t:SetPoint("LEFT", f, "TOPLEFT", 14, -13); t:SetJustifyH("LEFT")
  end
  f:HookScript("OnShow", function() ns.Motion.Fade(f, 0.1, 0.16) end)
  local x = rawget(f, "CloseButton")
  if x and x.GetRegions then
    for _, r in ipairs({ x:GetRegions() }) do if type(r) == "table" and r.GetObjectType and r:GetObjectType() == "Texture" then r:SetAlpha(0) end end
    if not rawget(x, "bnetX") then
      x.bnetX = text(x, "GameFontHighlight", 16, "medium"); x.bnetX:SetPoint("CENTER", 0, 1); x.bnetX:SetText("×")
      x.bnetX:SetTextColor(rgb(skin().muted))
      x:HookScript("OnEnter", function(self) self.bnetX:SetTextColor(rgb(skin().text)) end)
      x:HookScript("OnLeave", function(self) self.bnetX:SetTextColor(rgb(skin().muted)) end)
    end
  end
  return f
end
-- Barre de défilement du jeu (UIPanelScrollFrameTemplate) : ses flèches et son rail cachés, un trait fin, montré seulement
-- quand le texte dépasse, comme dans la grande fenêtre
function ns.Theme.scroll(sf)
  local bar = rawget(sf, "ScrollBar")
  if type(bar) ~= "table" or not bar.GetRegions or rawget(bar, "bnet") then return sf end
  bar.bnet = true
  for _, k in ipairs({ "ScrollUpButton", "ScrollDownButton" }) do
    local b = rawget(bar, k)
    if type(b) == "table" then b:SetAlpha(0); b:EnableMouse(false) end
  end
  local thumb = bar.GetThumbTexture and bar:GetThumbTexture()
  for _, r in ipairs({ bar:GetRegions() }) do if r ~= thumb and type(r) == "table" and r.SetAlpha then r:SetAlpha(0) end end
  if type(thumb) == "table" then
    thumb:SetTexture(WHITE); thumb:SetWidth(4); thumb:SetVertexColor(rgb(skin().muted, 0.45))
    sf:HookScript("OnScrollRangeChanged", function(_, _, y) thumb:SetAlpha((ns.isNum(y) and y > 1) and 1 or 0) end)
  end
  return sf
end
-- Onglet d'une petite fenêtre : du texte seul, souligné de bleu quand il est ouvert (LockHighlight), comme en haut de la grande
function ns.Theme.tab(b)
  if not b or rawget(b, "bnet") then return b end
  b.bnet = true
  for _, k in ipairs({ "Left", "Middle", "Right" }) do local x = rawget(b, k); if x and x.SetAlpha then x:SetAlpha(0) end end
  for _, g in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
    local tx = b[g] and b[g](b); if type(tx) == "table" and tx.SetAlpha then tx:SetAlpha(0) end
  end
  local line = b:CreateTexture(nil, "ARTWORK"); line:SetTexture(WHITE); line:SetHeight(2); line:SetPoint("BOTTOMLEFT", 4, 0); line:SetPoint("BOTTOMRIGHT", -4, 0)
  line:SetVertexColor(rgb(HX.BLUE)); line:Hide(); b.bnetLine = line
  local fs = b.GetFontString and b:GetFontString()
  fs = type(fs) == "table" and fs or nil
  if fs then setFont(fs, "medium", 12) end
  local open = false
  local function paintT(hover) if fs then fs:SetTextColor(rgb((open or hover) and skin().text or ns._Tones().label)) end; line:SetShown(open) end
  b:HookScript("OnEnter", function() paintT(true) end); b:HookScript("OnLeave", function() paintT(false) end)
  function b:SetOpen(v) open = v and true or false; paintT(false) end
  paintT(false)
  return b
end
-- Petite fenêtre posée sur le jeu : le même fond, plus léger, et un filet qui s'efface
function ns.Theme.hud(f)
  ns.Theme.panel(f, ns._Tones().deep, nil, 0.84)
  local b = skin().border
  if f.SetBackdropBorderColor then f:SetBackdropBorderColor(b[1], b[2], b[3], 0.5) end
  return f
end
-- Boutons d'une petite fenêtre (croix, flèches, coin) : montrés seulement quand la souris est dessus
function ns.Theme.onHover(f, parts)
  local over, wait = false, 0
  for _, p in ipairs(parts) do p:SetAlpha(0) end
  local w = CreateFrame("Frame", nil, f)
  w:SetScript("OnUpdate", function(_, dt)
    wait = wait + (tonumber(dt) or 0)
    if wait < 0.12 then return end
    wait = 0
    local now = f:IsMouseOver() == true
    if now == over then return end
    over = now
    local a, b = parts[1]:GetAlpha(), now and 1 or 0
    a = ns.isNum(a) and a or 1 - b
    ns.Motion.Run(parts, 0.15, function(k) for _, p in ipairs(parts) do p:SetAlpha(a + (b - a) * k) end end)
  end)
end
-- Bouton UIPanelButtonTemplate (le bouton rouge du jeu) : plat, comme ceux de la fenêtre ; primary : bleu plein
function ns.Theme.button(b, primary)
  if not b or rawget(b, "bnet") then return b end
  b.bnet = true
  for _, k in ipairs({ "Left", "Middle", "Right" }) do local x = rawget(b, k); if x and x.SetAlpha then x:SetAlpha(0) end end
  for _, g in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
    local tx = b[g] and b[g](b); if type(tx) == "table" and tx.SetAlpha then tx:SetAlpha(0) end
  end
  local _, h = b:GetSize(); h = ns.isNum(h) and h > 0 and h or 22
  b.bnetBox = box(b, "BACKGROUND", math.min(5, math.floor(h / 2)))
  local fs = b.GetFontString and b:GetFontString()
  if type(fs) ~= "table" then fs = nil end
  local function paintB(hover)
    hover = hover or rawget(b, "bnetLocked") -- (bouton enfoncé par le code : l'onglet ouvert, le choix en cours)
    local sk, a = skin(), accent()
    local on = not (b.IsEnabled and not b:IsEnabled())
    if primary then
      local k = hover and 1 or 0.88
      b.bnetBox:SetColors({ a[1] * k, a[2] * k, a[3] * k }, nil)
    else
      b.bnetBox:SetColors(hover and sk.hover or sk.row, hover and a or sk.border)
    end
    if fs and fs.SetTextColor then if on and primary then HX.ink(fs, HX.darkInk()); if not HX.darkInk() then fs:SetTextColor(1, 1, 1) end elseif on then fs:SetTextColor(1, 1, 1) else fs:SetTextColor(rgb(sk.muted)) end end
    b:SetAlpha(on and 1 or 0.5)
  end
  if fs then setFont(fs, "medium", 12) end
  b:HookScript("OnEnter", function() paintB(true) end)
  b:HookScript("OnLeave", function() paintB(false) end)
  b:HookScript("OnShow", function() paintB(false) end)
  if b.HookScript then pcall(b.HookScript, b, "OnEnable", function() paintB(false) end); pcall(b.HookScript, b, "OnDisable", function() paintB(false) end) end
  if hooksecurefunc then
    pcall(hooksecurefunc, b, "LockHighlight", function() b.bnetLocked = true; paintB(false) end)
    pcall(hooksecurefunc, b, "UnlockHighlight", function() b.bnetLocked = false; paintB(false) end)
  end
  paintB(false)
  return b
end

---------------------------------------------------------------------------
-- Boutons : « primary » (doré plein), « secondary » (contour), « ghost » (texte seul), « tab » (onglet souligné),
-- « cell » (case de couleur libre, grille des disponibilités)
---------------------------------------------------------------------------
-- Texte sombre sur le doré : sans l'ombre noire du jeu, qui le dédoublait
HX.BLUE = { 0.078, 0.557, 1.0 } -- (le bleu du menu : page ouverte, compteurs des onglets ; celui de Battle.net)
function HX.ink(fs, dark)
  if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, dark and 0 or 1) end
  if dark then fs:SetTextColor(0.1, 0.08, 0.04) end
end
-- Bouton plein : texte blanc sur un accent soutenu (le bleu), sombre sur un accent clair (couleur de classe : le vert
-- du chasseur, le jaune du voleur…), où le blanc ne se lisait pas
function HX.darkInk() local a = accent(); return not skin().lightInk or (0.3 * a[1] + 0.59 * a[2] + 0.11 * a[3]) > 0.58 end
local function styleButton(b)
  local s, a = skin(), accent()
  local st = b.style
  local dark = HX.darkInk()
  HX.ink(b.text, st == "primary" and dark)
  if st == "primary" and not dark then b.text:SetTextColor(1, 1, 1) end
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
  elseif st == "nav" then
    -- Onglet du haut (21/12/2026, « Menu dans le style battlenet ») : du texte seul ; le sujet ouvert en blanc, souligné de bleu
    b.box:SetShown(false)
    b.text:SetTextColor(rgb((b.active or b.hover) and s.text or ns._Tones().label))
    b.line:SetVertexColor(rgb(HX.BLUE)); b.line:SetShown(b.active and not rawget(b, "gliding"))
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
  elseif s.flat and not s.official then
    -- Battle.net : bouton plein gris, sans contour ; plus clair au survol, filet bleu s'il est actif
    local t = ns._Tones()
    b.box:SetColors(b.hover and s.hover or t.strip, b.active and a or nil)
    b.text:SetTextColor(rgb(b.active and a or s.text))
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
      if e.header then b.t:SetTextColor(0.6, 0.62, 0.66) elseif on then b.t:SetTextColor(rgb(accent())) else b.t:SetTextColor(1, 1, 1) end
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
  choiceMenu:ClearAllPoints()
  -- Jamais hors de l'écran : trop large pour partir de la gauche du bouton, la liste s'aligne sur sa droite
  local x0, sw, s1, s2 = anchor.GetLeft and anchor:GetLeft(), UIParent:GetWidth(), anchor.GetEffectiveScale and anchor:GetEffectiveScale(), UIParent:GetEffectiveScale()
  local right = ns.isNum(x0) and ns.isNum(sw) and ns.isNum(s1) and ns.isNum(s2) and s2 > 0 and x0 * s1 / s2 + w + 4 > sw
  if right then choiceMenu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2) else choiceMenu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2) end
  if choiceMenu.SetClampedToScreen then choiceMenu:SetClampedToScreen(true) end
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
  id = id or ns.isStr(link) and ns.GetItemID(link) or nil -- (ligne donnée par son seul lien : les ensembles)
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
  local en = id and ns.KeptItemName(id)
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
-- Les objectifs à l'écran suivent la liste de souhaits (Buts.lua) ; rend combien n'ont pas pu être suivis, liste pleine
-- (sur ns, pas en variable locale : ce fichier est à la limite des 200 du langage ; aussi pour HubPerso.lua)
function ns._WishGoals(ids)
  local G, full = ns.Goals, 0
  if not (G and G.wish) then return 0 end
  for _, id in ipairs(ids) do
    local ok, done, why = pcall(G.wish, id)
    if ok and not done and why == "full" then full = full + 1 end
  end
  return full
end
-- Vider la liste : tout (après une question), ou seulement les objets qui ne t'améliorent plus
function ns:CleanWishlist(all)
  local w = self:Wishlist()
  if all then
    ns.Ask({ text = "Vider toute ta liste de souhaits ?", accept = "Vider", onAccept = function()
      local ids = {}
      for id in pairs(w) do ids[#ids + 1] = id end
      wipe(w)
      ns._WishGoals(ids) -- (Buts.lua : ces pièces ne sont plus suivies à l'écran)
      ns.Notice("Liste de souhaits vidée."); ns:RefreshHub()
    end })
    return
  end
  local n, gone = 0, {}
  for id in pairs(w) do
    local diff = self:UpgradeGain("wfo:" .. id)
    if ns.isNum(diff) and diff <= 0 then gone[#gone + 1] = id; n = n + 1 end
  end
  for _, id in ipairs(gone) do w[id] = nil end
  ns._WishGoals(gone)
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
    -- (Buts.lua : un souhait se suit à l'écran comme une quête ; liste d'objectifs pleine : c'est dit)
    if ns._WishGoals({ id }) > 0 then ns.Notice(ns.Goals.fullText()) end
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
  -- Artisans de la guilde qui savent poser le bonus : lignes cliquables (message privé prêt), créées à la demande
  p.whoRows = {}
  p.whoHead = text(p, "GameFontHighlight", 12); p.whoHead:Hide()
  p.whoHint = text(p, "GameFontHighlightSmall", 10); p.whoHint:SetJustifyH("RIGHT"); p.whoHint:Hide()
  p.matHead = text(p, "GameFontHighlight", 12); p.matHead:Hide()
  p.matHint = text(p, "GameFontHighlightSmall", 10); p.matHint:SetJustifyH("RIGHT"); p.matHint:Hide()
  p.matFoot = text(p, "GameFontHighlightSmall", 11); p.matFoot:SetWidth(DETAIL_W - 36); p.matFoot:SetWordWrap(false); p.matFoot:Hide()
  p.primary = makeButton(p, "", DETAIL_W - 32, 32, nil, "primary"); p.primary:SetPoint("BOTTOM", 0, 54)
  p.secondary = makeButton(p, "", DETAIL_W - 32, 30, nil, "secondary"); p.secondary:SetPoint("BOTTOM", 0, 16)
  p.third = makeButton(p, "", DETAIL_W - 32, 24, nil, "ghost"); p.third:SetPoint("BOTTOM", 0, 92) -- (troisième action, discrète)
  p.track = makeButton(p, "", DETAIL_W - 32, 24, nil, "ghost"); p.track:SetPoint("BOTTOM", 0, 120) -- (suivre comme une quête)
  p.empty = text(p, "GameFontHighlight", 12); p.empty:SetPoint("CENTER", 0, 20); p.empty:SetWidth(DETAIL_W - 60); p.empty:SetJustifyH("CENTER")
  p:Hide()
  return p
end

-- Largeur du panneau (nil : la sienne) : la page Équipement l'étale sur sa moitié droite
function HX.detailWide(w)
  w = w or 340
  if w == DETAIL_W then return end
  DETAIL_W = w
  local p = hub and hub.detail
  if not p then return end
  p:SetWidth(w)
  p.name:SetWidth(w - 104); p.kind:SetWidth(w - 104); p.matFoot:SetWidth(w - 36); p.empty:SetWidth(w - 60)
  p.primary:SetWidth(math.min(w - 32, 420)); p.secondary:SetWidth(math.min(w - 32, 420)); p.third:SetWidth(math.min(w - 32, 420)); p.track:SetWidth(math.min(w - 32, 420))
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
  -- (objet d'une quête de libram : comment l'avoir, en clair)
  if ns.isStr(m.how) then GameTooltip:AddLine(m.how, 0.9, 0.91, 0.94, true) end
  local ah, vend = ns:AHPrice(m.id), ns:VendorPrice(m.id)
  if ah then ns.TrAdd(GameTooltip, "Prix vu à l'hôtel des ventes : " .. ns.MoneyText(ah), 1, 1, 1) end
  if vend then ns.TrAdd(GameTooltip, "Vendu par les marchands : " .. ns.MoneyText(vend), 1, 1, 1) end
  if not m.bound then
    ns.TrAdd(GameTooltip, ns:IsAHOpen() and "Clic : le chercher à l'hôtel des ventes"
      or "Clic, avec l'hôtel des ventes ouvert : l'y chercher", 0.5, 0.5, 0.5)
  end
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
  -- (lié quand ramassé : il ne se vend pas, inutile de le chercher à l'hôtel des ventes)
  if m.bound then return end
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
-- Objets proposés dans le panneau (« best ») : icône, nom, provenance et gain ; clic : sa fiche complète, à la même place
function HX.bestRows(p, list, y, limit)
  p.bestRows = rawget(p, "bestRows") or {}
  local shown = 0
  for i, x in ipairs(list) do
    if limit and y - 42 < limit then break end
    local r = p.bestRows[i]
    if not r then
      r = CreateFrame("Button", nil, p); r:SetHeight(40); p.bestRows[i] = r
      r.x = false
      r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetTexture(WHITE); r.hl:SetAllPoints(); r.hl:SetVertexColor(1, 1, 1, 0.07); r.hl:Hide()
      r.ib = r:CreateTexture(nil, "ARTWORK", nil, 1); r.ib:SetTexture(WHITE); r.ib:SetSize(34, 34); r.ib:SetPoint("LEFT", 4, 0)
      r.ic = r:CreateTexture(nil, "ARTWORK", nil, 2); r.ic:SetSize(32, 32); r.ic:SetPoint("CENTER", r.ib, "CENTER"); r.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      r.gain = text(r, "GameFontHighlight", 13, "bold"); r.gain:SetPoint("TOPRIGHT", -4, -4); r.gain:SetTextColor(0.3, 1, 0.4)
      r.name = text(r, "GameFontHighlight", 12, "medium"); r.name:SetPoint("TOPLEFT", r.ib, "TOPRIGHT", 9, -2); r.name:SetWordWrap(false)
      r.sub = text(r, "GameFontHighlightSmall", 11); r.sub:SetPoint("BOTTOMLEFT", r.ib, "BOTTOMRIGHT", 9, 2); r.sub:SetWidth(DETAIL_W - 82); r.sub:SetWordWrap(false)
      r:SetScript("OnEnter", function(self)
        self.hl:Show()
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetHyperlink("item:" .. self.x.d.id)
        ns.TrAdd(GameTooltip, "Clic : tout sur cet objet · Maj + clic : lien", 0.5, 0.5, 0.5); GameTooltip:Show()
      end)
      r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
      r:SetScript("OnClick", function(self)
        if IsShiftKeyDown and IsShiftKeyDown() then ns.ShareItem(self.x.d.id) return end
        HX.showDetail({ id = self.x.d.id })
      end)
    end
    r.x = x
    local nm, q = itemName(x.d.id)
    local qc = QCOLOR[(nm ~= LOADING) and q or 1] or QCOLOR[1]
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", p, "TOPLEFT", 14, y); r:SetWidth(DETAIL_W - 28); if rawget(r, "sub") then r.sub:SetWidth(DETAIL_W - 82) end
    r.ib:SetVertexColor(qc[1], qc[2], qc[3], 1); r.ic:SetTexture(itemIcon(x.d.id))
    r.gain:SetText(string.format("+%.0f %%", x.pct or 0))
    local gw = r.gain:GetStringWidth()
    r.name:SetWidth(DETAIL_W - 90 - ((ns.isNum(gw) and gw > 0) and gw or 46))
    ns.SetShownText(r.name, nm); r.name:SetTextColor(rgb(ns.QTEXT[q or 1] or qc))
    r.sub:SetText((x.slot and (ns.Tr(x.slot) .. " · ") or "") .. (ns:SourceText(x.d) or "")); r.sub:SetTextColor(rgb(skin().muted))
    r:Show(); y = y - 42; shown = i
  end
  for i = shown + 1, #p.bestRows do p.bestRows[i]:Hide() end
  return y - 6
end
local function hideMats(p)
  for _, r in ipairs(rawget(p, "bestRows") or {}) do r:Hide() end
  for _, r in ipairs(p.whoRows) do r:Hide(); r.who = nil end
  p.whoHead:Hide(); p.whoHint:Hide()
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
    p.matHead:SetText(kv.matsQuest and ("|cffffd100" .. ns.FrEn("À apporter pour la quête", "To bring for the quest") .. "|r") or "|cffffd100Composants|r")
    p.matHint:ClearAllPoints(); p.matHint:SetPoint("TOPRIGHT", p, "TOPRIGHT", -18, y - 1)
    p.matHint:SetText(kv.matsQuest and ns.FrEn("survole : où le trouver", "hover: where to find it") or "clic : chercher à l'HV"); p.matHint:SetTextColor(rgb(s.muted)); p.matHint:Show()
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
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", p, "TOPLEFT", 14, y); r:SetWidth(DETAIL_W - 28); if rawget(r, "sub") then r.sub:SetWidth(DETAIL_W - 82) end
    local nm, q = itemName(m.id)
    local qc = QCOLOR[(nm ~= LOADING) and q or 1] or QCOLOR[1]
    r.ib:SetVertexColor(qc[1], qc[2], qc[3], 0.9)
    r.ic:SetTexture(itemIcon(m.id))
    r.name:SetText(m.n .. " × " .. nm); r.name:SetTextColor(rgb(s.text))
    r.count:SetText(m.have >= m.n and ("|cff4dff66✓ " .. m.have .. "|r") or string.format("|cffff6060%d / %d|r", m.have, m.n))
    -- (lié quand ramassé : dit sur la ligne, il ne se cherche pas à l'hôtel des ventes)
    if m.bound and m.have < m.n then r.count:SetText("|cffffa64d" .. ns.FrEn("à trouver", "to find") .. "|r  " .. r.count:GetText()) end
    r:Show()
    y = y - MAT_H
  end
  local foot
  if shown < n then
    foot = string.format("… et %d autre%s", n - shown, (n - shown) > 1 and "s" or "")
  elseif kv.matsCost then
    foot = "Il te manque pour " .. ns.MoneyText(kv.matsCost)
      .. (((kv.matsUnknown or 0) > 0) and string.format(" (prix inconnu pour %d)", kv.matsUnknown) or "")
    -- (quête de libram : l'or que prend le PNJ est compté dedans)
    if (kv.matsQuest or 0) > 0 then foot = foot .. string.format(ns.FrEn(" · dont %s pour la quête", " · %s of it for the quest"), ns.MoneyText(kv.matsQuest)) end
  end
  if foot and (not limit or y - 16 >= limit) then
    p.matFoot:ClearAllPoints(); p.matFoot:SetPoint("TOPLEFT", p, "TOPLEFT", 18, y - 3)
    p.matFoot:SetText(foot); p.matFoot:SetTextColor(rgb(s.muted)); p.matFoot:Show()
    y = y - 18
  end
  return y - 4
end
ns._DrawDetailMats = drawMats
-- Artisans de la guilde : en ligne d'abord (point vert), un clic prépare le message privé. kv.people = { list, text }
-- (dans un bloc : le fichier est à la limite des 200 variables locales de Lua)
do
local WHO_MAX = 4
local function whoOnEnter(self)
  self.hl:Show()
  local w = self.who
  if not w then return end
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:SetText(w.name, 1, 1, 1)
  ns.TrAdd(GameTooltip, w.online and ns.FrEn("En ligne", "Online") or ns.FrEn("Hors ligne : il lira ton message à son retour seulement s'il est connecté", "Offline: a private message only reaches a connected player"), w.online and 0.3 or 0.6, w.online and 1 or 0.6, w.online and 0.4 or 0.6)
  ns.TrAdd(GameTooltip, ns.FrEn("Clic : préparer un message privé. Rien ne part sans Entrée.", "Click: prepare a private message. Nothing is sent until you press Enter."), 0.5, 0.5, 0.5)
  GameTooltip:Show()
end
local function whoOnLeave(self) self.hl:Hide(); GameTooltip:Hide() end
local function whoOnClick(self)
  local w = self.who
  -- (texte fait au clic : les noms des composants sont chargés, ce qui n'est pas sûr quand le panneau se dessine)
  local ask = self.ask
  if type(ask) == "function" then local ok, t = pcall(ask); ask = ok and t or "" end
  if w and ns.WhisperReady then ns.WhisperReady(w.raw or w.name, ask or "") end
end
function HX.people(p, kv, y, limit)
  local s = skin()
  local list = kv.people.list
  if #list == 0 or (limit and y - 18 - MAT_H < limit) then return y end
  p.whoHead:ClearAllPoints(); p.whoHead:SetPoint("TOPLEFT", p, "TOPLEFT", 18, y)
  p.whoHead:SetText("|cffffd100" .. ns.FrEn("Dans ta guilde, sait le poser", "In your guild, can do it") .. "|r"); p.whoHead:Show()
  p.whoHint:ClearAllPoints(); p.whoHint:SetPoint("TOPRIGHT", p, "TOPRIGHT", -18, y - 1)
  p.whoHint:SetText(ns.FrEn("clic : lui écrire", "click: write to them")); p.whoHint:SetTextColor(rgb(s.muted)); p.whoHint:Show()
  y = y - 18
  local n = math.min(#list, WHO_MAX)
  local fit = limit and math.floor((y - limit) / MAT_H) or n
  local shown = math.min(n, math.max(0, fit))
  for i = 1, shown do
    local w = list[i]
    local r = p.whoRows[i]
    if not r then
      r = CreateFrame("Button", nil, p)
      r:SetHeight(MAT_H)
      r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetTexture(WHITE); r.hl:SetAllPoints(r); r.hl:SetVertexColor(1, 1, 1, 0.07); r.hl:Hide()
      r.count = text(r, "GameFontHighlight", 11); r.count:SetPoint("RIGHT", r, "RIGHT", -4, 0); r.count:SetJustifyH("RIGHT")
      r.name = text(r, "GameFontHighlight", 12); r.name:SetPoint("LEFT", r, "LEFT", 6, 0); r.name:SetPoint("RIGHT", r.count, "LEFT", -8, 0)
      r.name:SetWordWrap(false)
      r:SetScript("OnEnter", whoOnEnter); r:SetScript("OnLeave", whoOnLeave); r:SetScript("OnClick", whoOnClick)
      p.whoRows[i] = r
    end
    r.who, r.ask = w, kv.people.text
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", p, "TOPLEFT", 14, y); r:SetWidth(DETAIL_W - 28)
    -- (un nom de joueur ne se traduit pas : « Lune » restait « Moon » en anglais)
    ns.SetShownText(r.name, (w.online and "|cff4dff66●|r " or "|cff707070●|r ") .. w.name); r.name:SetTextColor(rgb(w.online and s.text or s.muted))
    r.count:SetText(w.online and ("|cff4dff66" .. ns.FrEn("en ligne", "online") .. "|r") or ns.FrEn("hors ligne", "offline")); r.count:SetTextColor(rgb(s.muted))
    r:Show()
    y = y - MAT_H
  end
  if #list > shown then
    -- (les autres : même métier, pas plus utiles à lister ; le nombre suffit)
    p.whoHint:SetText(string.format(ns.FrEn("et %d autres · clic : lui écrire", "and %d more · click: write to them"), #list - shown))
  end
  return y - 4
end
end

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
  if show and info.third then p.third:Show() else p.third:Hide() end
  p.track:SetShown(show and info.track ~= nil)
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
  local limit = (ns.isNum(ph) and ph > 200) and -(ph - ((info.primary and 64 or 0) + (info.secondary and 44 or 0) + (info.third and 30 or 0) + (info.track and 30 or 0) + 16)) or nil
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
    if kv.best and not cut then y = HX.bestRows(p, kv.best, y + hgt + 4, limit) end
    if kv.people and not cut then y = HX.people(p, kv, y + 2, limit) end
    if kv.mats and not cut then y = drawMats(p, kv, y + 2, limit) end
  end
  if info.primary then p.primary.text:SetText(info.primary[1]); p.primary:SetScript("OnClick", info.primary[2]); p.primary:Restyle() end
  if info.secondary then p.secondary.text:SetText(info.secondary[1]); p.secondary:SetScript("OnClick", info.secondary[2]); p.secondary:Restyle() end
  if info.third then
    p.third.text:SetText(info.third[1]); p.third:SetScript("OnClick", info.third[2]); p.third:Restyle()
    p.third:ClearAllPoints(); p.third:SetPoint("BOTTOM", 0, (info.primary and 92 or 54) - (info.secondary and 0 or 38))
  end
  if info.track then
    p.track.text:SetText(info.track[1]); p.track:SetScript("OnClick", info.track[2]); p.track:Restyle()
    p.track:ClearAllPoints(); p.track:SetPoint("BOTTOM", 0, (info.primary and 92 or 54) - (info.secondary and 0 or 38) + (info.third and 28 or 0))
  end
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
  local where = loc and (WEAPON_LOC_NAMES[loc] or (slots and (loc == "INVTYPE_FINGER" and ns.FrEn("Anneau", "Ring") or loc == "INVTYPE_TRINKET" and ns.FrEn("Bijou", "Trinket") or ns.SLOT_NAMES[slots[1]])))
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
    info.tags[#info.tags + 1] = { string.format("Rang PvP %d requis", ns:PvPRankRequired(db)), { 1, 0.55, 0.2 } }
  end
  if db and not wear then info.tags[#info.tags + 1] = { "Pas pour toi", { 1, 0.4, 0.4 } } end
  if id and ns:HubWishlist()[id] then info.tags[#info.tags + 1] = { "Liste de souhaits", accent() } end

  -- Pour ta spé (capture du 29/12/2026 : « -122 % par rapport à ce que tu portes » sur une pièce d'une autre classe ;
  -- une pièce que ta classe ne porte pas n'est plus comparée)
  if (ns.isNum(pct) or ns.isNum(diff)) and (wear or not db) then
    local t
    if ns.isNum(pct) and pct > 0.05 then t = GREEN .. HX.signed(string.format("+%.0f %% par rapport à ce que tu portes", pct)) .. "|r"
    elseif ns.isNum(pct) and pct < -0.05 then t = RED .. HX.signed(string.format("%.0f %% par rapport à ce que tu portes", pct)) .. "|r"
    else t = GREY .. "Équivalent à ce que tu portes|r" end
    if ns.isNum(diff) then t = t .. "\n" .. GREY .. HX.dec(string.format("%+.1f", diff)) .. " " .. ns.Tr("points de score") .. "|r" end
    if db and db.stats and db.stats.INT and ns.ManaFactor then
      local f, n, pm = ns:ManaFactor()
      if n and n >= 5 and f < 0.999 then
        t = t .. "\n" .. GREY .. string.format("Intelligence comptée à %.0f %% (%d combats, %.0f %% finis sous 20 %% de mana)", f * 100, n, (pm or 0) * 100) .. "|r"
      end
    end
    local why = id and ns.UpgradeContext and ns:UpgradeContext(id)
    if why and ns.isNum(pct) and pct > 0.05 then t = t .. "\n|cffffd100" .. why .. "|r" end
    local okY, because = pcall(ns.WhyText, id)
    if okY and because then t = t .. "\n" .. because end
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
  local price = d.ahPrice or id and ns.AHPrice and ns:AHPrice(id) -- (pièce « du Tigre » : le prix de celle-là)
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
  -- Récompense JcJ : l'honneur et les marques à réunir (PrixJcJ.lua)
  local farm = db and ns.PvPCostLines and ns.PvPCostLines(db, ns:PlanForKey() and true or false)
  if farm then info.lines[#info.lines + 1] = { ns.FrEn("À farmer", "To farm"), table.concat(farm, "\n"), block = true } end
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
  -- « Unique - Équipé » d'une même famille : le jeu refuse de porter les deux (une pièce au même emplacement est remplacée)
  if id and slots and ns.ItemClash then
    for sl, l in pairs(ns:Equipped().links) do
      local cid = ns.GetItemID(l)
      if ns.ItemClash(id, cid) and not (#slots == 1 and sl == slots[1]) then
        info.lines[#info.lines + 1] = { ns.FrEn("Pas ensemble", "Not together"), string.format(ns.FrEn("Ne se porte pas avec %s (Unique - Équipé)", "Cannot be worn with %s (Unique-Equipped)"), (itemName(cid, l))),
          { 1, 0.55, 0.2 }, block = true }
        break
      end
    end
  end
  -- (avant les listes « En tête… », longues : placée en dernier, la preuve était la première coupée)
  local okP, proof = pcall(ns.ProofText, id)
  if okP and proof then info.lines[#info.lines + 1] = { "D'où vient l'info", GREY .. proof .. "|r", block = true } end
  -- (24/12/2026, « comment savoir pour quelle classe c'est un BiS ? ») les classes et spés qui mettent l'objet dans
  -- leurs cinq premiers, d'après les guides : avant raid, puis avec le butin de raid. Toutes les classes, ici.
  if db and id and ns.BisSpecs then
    local any = false
    for _, which in ipairs({ "pre", "raid" }) do
      local okB, rows = pcall(ns.BisSpecs, ns, id, which)
      if okB and type(rows) == "table" and #rows > 0 then
        local groups, at = {}, {}
        for _, x in ipairs(rows) do
          local k = x.class .. x.rank
          local g = at[k]
          if not g then g = { class = x.class, rank = x.rank, specs = {} }; at[k] = g; groups[#groups + 1] = g end
          if x.spec then g.specs[#g.specs + 1] = x.spec end
        end
        local out = {}
        for _, g in ipairs(groups) do
          local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[g.class]
          local hex = c and string.format("%02x%02x%02x", math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5)) or "ffffff"
          local cls = g.class
          for _, p in pairs(ns.PROFILES) do if p.class == g.class then cls = ns.Tr(p.name):match("^(.-)%s*–") or cls break end end
          out[#out + 1] = "|cff" .. hex .. cls .. (#g.specs > 0 and (" · " .. table.concat(g.specs, ", ")) or "") .. "|r " .. GREY
            .. (g.rank == 1 and ns.FrEn("(le meilleur)", "(the best)") or string.format(ns.FrEn("(%de)", "(#%d)"), g.rank)) .. "|r"
        end
        info.lines[#info.lines + 1] = { which == "raid" and "En tête avec le raid" or "En tête avant raid", table.concat(out, "\n"), block = true }
        any = true
      end
    end
    if not any then info.lines[#info.lines + 1] = { "En tête pour", GREY .. ns.Tr("Aucune spé ne le met dans ses cinq premiers, avant raid ni en raid.") .. "|r", block = true } end
  end
  -- (24/12/2026) effet chiffré : dit ce qui est compté dans la note, pour la spé suivie
  local fxv = db and db.stats and db.stats.PROC
  if ns.isNum(fxv) and fxv > 0 then
    local pk0 = ns:GetProfileKey()
    local okW, wt = pcall(ns.ProcWeight, ns, ns.PROFILES[pk0], ns:GetWeights(pk0), loc)
    if okW and ns.isNum(wt) and wt > 0 then
      info.lines[#info.lines + 1] = { "Effet compté", GREY .. string.format(ns.Tr("Environ %s dégâts par seconde, dans la note."), (string.format("%.1f", fxv):gsub("%.0$", ""))) .. "|r", block = true }
    end
  end
  if id then
    local pk = ns:PlanForKey()
    info.primary = { ns:HubWishlist()[id] and (pk and "Retirer de sa liste de souhaits" or "Retirer de ma liste de souhaits")
      or (pk and "Ajouter à sa liste de souhaits" or "Ajouter à ma liste de souhaits"), function() ns:ToggleWish(id, pk) end }
  end
  -- (01/01/2027, « décider si on le veut ou pas ») la suivre comme une quête, sans passer par la liste de souhaits
  local G = ns.Goals
  if id and not ns:PlanForKey() and G and G.on() and ns.DBItem and ns.DBItem(id) and (G.has("item", id) or not G.owned(id)) then
    info.track = { G.toggleLabel("item", id), function() G.toggle("item", id); ns:RefreshHub() end }
  end
  -- (24/12/2026) écarter l'objet de tes conseils, ou le remettre : seulement pour une pièce d'équipement, pour toi
  if id and not ns:PlanForKey() and ns.DBItem and ns.DBItem(id) then
    local off = ns:IsBlocked(id)
    info.third = { off and "Me le conseiller de nouveau" or "Ne plus me le conseiller", function()
      ns:SetBlocked(id, not off)
      ns.Notice(string.format(off and ns.FrEn("%s est de nouveau conseillé.", "%s is advised again.") or ns.FrEn("%s n'est plus conseillé.", "%s is no longer advised."), (itemName(id))))
      ns:RefreshHub()
    end }
    if off then info.lines[#info.lines + 1] = { "Écarté", GREY .. "Tu as choisi de ne plus te le faire conseiller.|r", block = true } end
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
  r.head:SetPoint("LEFT", rb, "LEFT", 18, 1); r.head:SetTextColor(rgb(ns._Tones().label)) -- (Battle.net : titres de groupe en gris clair)
  return true
end
local function paintRow(r)
  local s, a = skin(), accent()
  if r.isHead then r.bg:SetShown(false); r.sel:Hide(); ns._OffBand(r, false); return end
  local sel = r.data and hub.selKey and rowKey(r.data) == hub.selKey
  if r.data and r.data.cell then ns._PaintCard(r, sel) return end
  if ns._OffBand(r, ns._Off.on) then
    r.bg:SetShown(false)
    r.band:SetAlpha((r.at or 1) % 2 == 1 and 0.95 or 0.5)
    r.bandHi:SetShown((sel or r.hover) and true or false)
    r.sel:SetVertexColor(rgb(accent())); r.sel:SetShown(sel and true or false)
    return
  end
  -- Plaque seulement sous la ligne choisie ou survolée
  local t = ns._Tones()
  ns.Motion.Soft(r.bg, (sel or r.hover) and true or false, rgb(sel and s.hover or t.row))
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
    GameTooltip:SetText(ns.Tr(d.header), 1, 0.82, 0)
    if d.headTip then GameTooltip:AddLine(ns.Tr(d.headTip), 0.6, 0.6, 0.6, true) end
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
  elseif d.id then
    -- La variante retenue pour toi, sinon l'objet nu (lien refusé par le jeu, ou infobulle restée vide)
    local okV = d._vlink and pcall(GameTooltip.SetHyperlink, GameTooltip, d._vlink)
    if okV then
      local okN, n = pcall(GameTooltip.NumLines, GameTooltip)
      okV = okN and ns.isNum(n) and n > 0
    end
    if not okV then GameTooltip:SetHyperlink("item:" .. d.id) end
    if d._vlink then
      ns.TrAdd(GameTooltip, ns.FrEn("Enchantement au hasard : gain compté avec la meilleure variante pour toi", "Random enchantment: gain counted with the best variant for you")
        .. (d._vcount and d._vcount > 1 and ns.FrEn(" (une sur ", " (one of ") .. d._vcount .. ")" or "") .. ".", 0.6, 0.8, 1, true)
    end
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
  -- Barre d'avancement : une piste pâle sur toute sa longueur, sinon elle a l'air d'un texte souligné (23/12/2026)
  r.track = r:CreateTexture(nil, "BORDER", nil, 0); r.track:SetTexture(WHITE); r.track:SetHeight(3); r.track:Hide()
  r.track:SetPoint("BOTTOMLEFT", r.iconBorder, "BOTTOMRIGHT", 12, -5)
  r.bar = r:CreateTexture(nil, "BORDER", nil, 1); r.bar:SetTexture(WHITE); r.bar:SetHeight(3)
  r.bar:SetPoint("LEFT", r.track, "LEFT", 0, 0)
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
  if d.titleItem then d.title = (d.titlePrefix or "") .. ns.PlainItemName(ns:ItemLinkOrName(d.titleItem)) end
  if d.right2Item then d.right2 = itemName(d.right2Item) end
  local s = skin()
  local isHead = d.header ~= nil
  r.isHead = isHead
  for _, x in ipairs({ r.icon, r.iconBorder, r.iconHit, r.name, r.sub, r.right, r.right2 }) do if isHead then x:Hide() else x:Show() end end
  r.sep:SetVertexColor(rgb(s.border, isHead and 1 or 0.5))
  -- (21/12/2026 : un titre blanc et un filet ; entre deux lignes, un filet plus pâle, sans plaque : l'œil suit la liste)
  -- Battle.net (même jour) : ni filet ni plaque, les lignes respirent ; seul le survol et la ligne choisie se voient
  r.headBg:SetShown(false); r.gem:SetShown(false); r.sep:SetShown(not s.flat)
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
    local hd = d.header
    if s.flat then
      -- Battle.net : « EN LIGNE — 3 », petites majuscules grises
      setFont(r.head, "bold", 12); hd = ns.UpperFR(ns.Tr and ns.Tr(hd) or hd)
      r.head:SetText(d.foldMark and (d.foldMark .. " " .. hd) or hd); r.head:SetTextColor(rgb(ns._Tones().label)); r.head:Show()
      r.headCount:SetText(d.count and ("— " .. tostring(d.count)) or ""); r.headCount:SetTextColor(rgb(s.muted)); r.headCount:Show()
    else
      setFont(r.head, "bold", 15)
      r.head:SetText(d.foldMark and (d.foldMark .. " " .. hd) or hd); r.head:SetTextColor(rgb(s.text)); r.head:Show()
      r.headCount:SetText(d.count and tostring(d.count) or ""); r.headCount:SetTextColor(rgb(s.muted)); r.headCount:Show()
    end
    -- Titres de colonnes : le nombre passe juste après le titre de la section
    local colsW = setCols(r, d.cols, rw, true)
    r.headCount:ClearAllPoints()
    if ns._OffHead(r, ns._Off.on) then
      r.headCount:SetPoint("LEFT", r.ribbon, "RIGHT", 8, 0)
    elseif colsW then r.headCount:SetPoint("LEFT", r.head, "RIGHT", 8, 0) else r.headCount:SetPoint("BOTTOMLEFT", r.head, "BOTTOMRIGHT", 8, 1) end
    r.bar:Hide(); r.track:Hide(); r.star:Hide(); r.switch:Hide(); if r.mark then r.mark:Hide() end; if r.mark2 then r.mark2:Hide() end
    r:EnableMouse(d.onRightClick ~= nil or d.onClick ~= nil)
    if ns._RowPlan then ns._RowPlan(r, d) end
    if ns._Card then ns._Card(r, d) end
    paintRow(r)
    r:Show()
    return
  end
  r.head:Hide(); r.headCount:Hide()
  if rawget(r, "ribbon") then r.ribbon:Hide() end
  r:EnableMouse(true)
  local name, q
  if d.title then name, q = d.title, d.quality or 1
  else
    -- Objet à enchantement aléatoire de la base : sa meilleure variante pour toi (ou pour la spé de la ligne, d.vkey), nommée
    -- comme en jeu (« … de la chouette ») ; le survol montre cette variante-là
    local vlink, vsuf, vb
    if d.id and not d.link and ns.VariantRow then vlink, vsuf, vb = ns:VariantRow(d.id, d.vkey) end
    d._vlink, d._vcount = vlink, vb and vb.count or nil
    name, q = itemName(d.id, d.link or vlink)
    -- (le jeu écrit l'apostrophe courbe, les données la droite : comparer sans elle)
    if vsuf and ns.isStr(name) and not name:gsub("’", "'"):find(vsuf, 1, true) then name = name .. " " .. vsuf end
  end
  -- badge : insigne d'un rang JcJ (dessin du jeu, sans rognage)
  -- face : portrait d'une créature par son apparence (« avoir les images des monstres et rares ? », 26/12/2026) ;
  -- le jeu ne la connaît pas : l'icône de la ligne
  if d.badge then ns.PvPBadge(r.icon, d.badge, d.horde)
  elseif ns.isNum(d.face) and d.face > 0 and SetPortraitTextureFromCreatureDisplayID
    and pcall(SetPortraitTextureFromCreatureDisplayID, r.icon, d.face) then r.icon:SetTexCoord(0, 1, 0, 1)
  else r.icon:SetTexture(d.icon or itemIcon(d.id, d.link)); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
  -- (nom de joueur : jamais traduit mot à mot, « Lune » reste « Lune » en anglais ; audit du 19/12/2026)
  -- (nom d'un objet : déjà dans la bonne langue ; retraduit, « The Unstoppable Force » devenait « The Unstoppable Strength »)
  if d.rawTitle or (not d.title and name ~= "Objet en chargement…") then ns.SetShownText(r.name, name or "") else r.name:SetText(name or "") end
  local c = d.titleColor or ns.QTEXT[q or 1] or QCOLOR[1]
  r.name:SetTextColor(c[1], c[2], c[3])
  local plain = d.title and not d.id
  local qc = plain and s.border or (QCOLOR[q or 1] or QCOLOR[1])
  r.iconBorder:SetVertexColor(qc[1], qc[2], qc[3], 1)
  local sub = ns.ReadableText(ns.CapFirst(d.sub or ""))
  if d.rawSub then ns.SetShownText(r.sub, sub) else r.sub:SetText(sub) end -- (nom de joueur : jamais traduit)
  r.sub:SetTextColor(rgb(s.muted))
  -- Sans sous-titre, le nom est centré verticalement
  r.name:ClearAllPoints()
  if sub == "" then r.name:SetPoint("LEFT", r.iconBorder, "RIGHT", 12, 0) else r.name:SetPoint("TOPLEFT", r.iconBorder, "TOPRIGHT", 12, -1) end
  if d.toggle ~= nil then
    r.right:SetText(""); r.right2:SetText("")
    setSwitch(r.switch, d.toggle)
  else
    r.switch:Hide()
    r.right:SetText(HX.signed(HX.dec(d.right)) or "")
    if d.rightColor == "accent" then r.right:SetTextColor(rgb(accent()))
    elseif d.rightColor then r.right:SetTextColor(unpack(d.rightColor)) else r.right:SetTextColor(rgb(s.text)) end
    r.right2:SetText(ns.CapFirst((type(d.right2) == "function" and d.right2() or d.right2) or ""))
    -- (ligne d'un seul texte avec ce mot seul : à la hauteur du titre, pas en dessous)
    r.right2:ClearAllPoints()
    if sub == "" and (r.right:GetText() or "") == "" then r.right2:SetPoint("RIGHT", -14, 0) else r.right2:SetPoint("BOTTOMRIGHT", -14, 6) end
    -- Deuxième valeur mise en avant (ex. : grade de guilde) : texte clair et plus gras au lieu du gris
    local kind2 = d.right2Strong and "medium" or "regular"
    if allTexts[r.right2] and allTexts[r.right2][1] ~= kind2 then setFont(r.right2, kind2, 12); allTexts[r.right2] = { kind2, 12 } end
    -- (capture du 29/12/2026 : en gris sur l'illustration d'un champ de bataille, « 105 points/h » ne se lisait pas)
    r.right2:SetTextColor(rgb((d.right2Strong or (d.art and not isHead)) and s.text or s.muted))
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
  r.name:SetPoint("RIGHT", r, "RIGHT", -inset(sub == "" and (r.right:GetText() or "") == "" and r.right2 or r.right), 0)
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
    local long = math.max(10, w - 190 - (d.indent or 0))
    ns.Motion.Width(r.bar, math.max(2, math.min(1, d.pct / 100) * long))
    r.track:SetWidth(long); r.track:SetVertexColor(1, 1, 1, 0.08); r.track:Show()
    local bc = d.barColor
    if bc then r.bar:SetVertexColor(bc[1], bc[2], bc[3], 0.75) else r.bar:SetVertexColor(0.12, 1, 0.2, 0.55) end
    r.bar:Show()
  else
    r.bar:Hide(); r.track:Hide()
  end
  if d.id and ns:HubWishlist()[d.id] then r.star:SetVertexColor(rgb(accent())); r.star:Show() else r.star:Hide() end
  if ns._RowPlan then ns._RowPlan(r, d) end
  if ns._Card then ns._Card(r, d) end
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
-- Dessin du jeu pour un emplacement vide
function ns._SlotArt(slot)
  local ok, _, tex = pcall(GetInventorySlotInfo, SLOT_FRAME[slot])
  return ok and tex or "Interface\\Icons\\INV_Misc_QuestionMark"
end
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
    hub.planTab = "detail"; hub.selKey = "slot:" .. slot; ns:ShowHub("gear")
  end)
  e.star = e:CreateTexture(nil, "OVERLAY", nil, 4); e.star:SetSize(12, 12); e.star:SetPoint("CENTER", e, "TOPRIGHT", -1, -1)
  if not (e.star.SetAtlas and pcall(e.star.SetAtlas, e.star, "PetJournal-FavoritesIcon")) then e.star:SetTexture("Interface\\Common\\FavoritesIcon") end
  e.star:Hide(); e:Hide()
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
  b.emptyTex = ns._SlotArt(slot)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnEnter", function(self)
    local l = slotLink(self.slot)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    -- Pièce essayée (HubPlan.lua) : la sienne, que le jeu compare à la tienne
    local try = ns._PlanOf and ns._PlanOf(self.slot)
    if try then
      GameTooltip:SetHyperlink("item:" .. try)
      ns.TrAdd(GameTooltip, "Clic droit : ne plus l'essayer", 0.5, 0.5, 0.5); GameTooltip:Show()
      return
    end
    -- Pièce portée : infobulle de l'objet porté (pas de comparaison automatique avec… lui-même)
    local shown = false
    if l and GameTooltip.SetInventoryItem then shown = pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", self.slot) end
    if l and not shown then GameTooltip:SetHyperlink(l) elseif not l then ns.TrAdd(GameTooltip, slotLabel(self.slot) .. " — vide", 1, 1, 1) end
    ns.TrAdd(GameTooltip, "Clic : ce qui est mieux · Alt + clic droit : verrouiller · Maj + clic : lien", 0.5, 0.5, 0.5)
    GameTooltip:Show()
    local shop = GameTooltip.shoppingTooltips
    if l and type(shop) == "table" and not (IsModifiedClick and IsModifiedClick("COMPAREITEMS")) then
      for _, t in ipairs(shop) do pcall(t.Hide, t) end
    end
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self, button)
    if button == "RightButton" and IsAltKeyDown and IsAltKeyDown() and ns.SLOT_NAMES[self.slot] then ns:ToggleLock(self.slot); ns:RefreshHub() return end
    if button == "RightButton" and ns._PlanDrop and ns._PlanDrop(self.slot) then return end
    if IsShiftKeyDown and IsShiftKeyDown() then linkInChat(slotLink(self.slot)) return end
    if ns._PlanPick then ns._PlanPick(self.slot) return end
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
local ROLE_LABEL = { group = "les dégâts en groupe et en raid", heal = "les soins en groupe", tank = "le rôle de tank", level = "la montée de niveau", pvp = "le PvP" }
local ROLE_IN = { group = "en groupe et en raid", heal = "pour un soigneur", tank = "pour un tank", level = "en montée de niveau", pvp = "en PvP" }
local function talentTags(why)
  local w = (why or ""):lower()
  local t = {}
  local function has(...) for _, k in ipairs({ ... }) do if w:find(k, 1, true) then return true end end end
  t.pvp = has("pvp", "jcj")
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
function ns.TalentWhyText(fr, en)
  if not fr or fr == "" then return nil end
  if ns.LANG ~= "en" then return fr end
  return type(en) == "string" and en ~= "" and en or nil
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
  if tags.pvp and role ~= "pvp" then why2 = "surtout utile en PvP"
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
    -- En anglais : la phrase écrite en anglais (TalentWhyEN.lua), jamais la phrase française passée mot à mot dans
    -- la traduction (« +10% de health: survival in all les cas », 24/12/2026) ; sans elle, pas de ligne.
    local whyShown = ns.TalentWhyText(self.whyTalent, self.whyTalentEN)
    if whyShown then
      GameTooltip:AddLine(ns.FrEn("À quoi il sert : ", "What it does: ") .. whyShown, 0.55, 0.85, 1, true)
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
        local WE = ns.TALENT_WHY_EN and ns.TALENT_WHY_EN[myCls or ""]
        b.whyTalentEN = b.whyTalent and WE and WE[ti] and WE[ti][t._order[e]] or nil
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
local PANEL_RGB = { 0.039, 0.048, 0.082 }
local function raceBackdrop(parent, H, forRace)
  local clip = CreateFrame("Frame", nil, parent)
  clip:SetPoint("TOPLEFT", 3, -3); clip:SetPoint("BOTTOMRIGHT", -3, 3)
  clip:SetFrameLevel((parent:GetFrameLevel() or 1) + 1)
  if clip.SetClipsChildren then pcall(clip.SetClipsChildren, clip, true) end
  local h = math.max(1, H - 6)
  local sc = h / 383
  local wide -- (largeur couverte, clip.fit)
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
    wide = w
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
  -- Fenêtre plus haute ou plus basse
  clip.setH = function(H2)
    H2 = math.max(1, H2 - 6)
    if H2 == h then return end
    h = H2; fade:SetHeight(h * 0.38)
    if wide then clip.fit(wide) else sc = h / 383; pic:SetSize(318 * sc, h); load(loaded) end
  end
  -- (s'efface avec la fenêtre : fadeBack)
  HX.backs = HX.backs or {}
  HX.backs[#HX.backs + 1] = clip
  local dk = rawget(_G.WFOHubFrame or {}, "decor"); clip:SetAlpha(type(dk) == "table" and ns.isNum(dk.k) and dk.k or 1)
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
-- Blizzard_StableUI) : scène du familier (7 par défaut), son personnage « pet », dessiné par son numéro
-- d'affichage (SetModelByCreatureDisplayID) ou, s'il est près de toi, tel qu'il est (SetModelByUnit)
-- (23/12/2026 : la 718 du jeu moderne n'existe pas dans Forever, table UiModelScene ; la 7 est sa scène de familier)
local PET_SCENE = 7
ns.PET_SCENE = PET_SCENE -- (tests)
function ns.SetScenePet(ms, unit, displayID, sceneID, onLoaded)
  if not ms then return nil end
  pcall(ms.ClearScene, ms); pcall(ms.ReleaseAllActors, ms)
  if not pcall(ms.TransitionToModelSceneID, ms, sceneID or PET_SCENE, CAMERA_TRANSITION_TYPE_IMMEDIATE, CAMERA_MODIFICATION_TYPE_DISCARD, true) then return nil end
  local okA, actor = pcall(ms.GetActorByTag, ms, "pet")
  if not okA or type(actor) ~= "table" then return nil end
  if onLoaded and actor.SetOnModelLoadedCallback then pcall(actor.SetOnModelLoadedCallback, actor, function() onLoaded(actor) end) end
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

-- Moitié gauche de la page (la liste à onglets de HubPlan.lua est à droite, 21/12/2026) : les pièces à gauche et à
-- droite ; le personnage garde une zone de 342 px de large (la caméra du jeu
-- règle sa taille sur la largeur : plus large, il serait coupé en haut et en bas)
local ARMORY_W, ARMORY_MODEL_W = 500, 342
ns._ARMORY_W, ns._ARMORY_MODEL_W = ARMORY_W, ARMORY_MODEL_W
-- Place du personnage sur la page Équipement (largeur, hauteur) : l'accueil prend la même, pour la même silhouette
function ns._ArmoryModelSize() return ARMORY_MODEL_W, math.min(740, BODY_H + LIST_TOP - 22 - 56) - 128 end
local function buildArmory(f)
  local a = CreateFrame("Frame", nil, f.body)
  a:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, LIST_TOP)
  a:SetPoint("BOTTOMLEFT", f.body, "BOTTOMLEFT", 0, 0); a:SetWidth(ARMORY_W)
  -- Cadre du personnage, jusqu'à la ligne iLvl en bas : décor de la race sur tout le cadre, personnage,
  -- pièces de 44 px en deux colonnes, armes en bas, case d'enchantement de 19 px à côté de chaque pièce
  -- Dessous : les caractéristiques (48 px) et la ligne iLvl (22 px)
  local function boxH() return math.min(740, BODY_H + LIST_TOP - 22 - 56) end
  local H = boxH()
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
  HX.backs[#HX.backs + 1] = a.panel
  local top = CreateFrame("Frame", nil, box); top:SetAllPoints(); top:SetFrameLevel(a.bg:GetFrameLevel() + 4)
  -- En tête : ton portrait, ton nom, ton niveau, ta classe et ta spé
  a.face = top:CreateTexture(nil, "ARTWORK", nil, 1); a.face:SetSize(56, 56); a.face:SetPoint("TOPLEFT", 90, -10)
  a.ring = top:CreateTexture(nil, "ARTWORK", nil, 0); a.ring:SetTexture(MEDIA .. "circle"); a.ring:SetSize(60, 60); a.ring:SetPoint("CENTER", a.face, "CENTER")
  a.name = text(top, "GameFontNormal", 17, "bold"); a.name:SetPoint("TOPLEFT", a.face, "TOPRIGHT", 12, -1); a.name:SetWidth(250); a.name:SetJustifyH("LEFT"); a.name:SetWordWrap(false)
  a.header = text(top, "GameFontNormal", 13, "medium"); a.header:SetPoint("TOPLEFT", a.name, "BOTTOMLEFT", 0, -3); a.header:SetWidth(250); a.header:SetJustifyH("LEFT"); a.header:SetWordWrap(false)
  local sb = CreateFrame("Button", nil, top); a.spec = sb
  sb:SetSize(200, 18); sb:SetPoint("TOPLEFT", a.header, "BOTTOMLEFT", 0, -1); sb:SetFrameLevel(top:GetFrameLevel() + 12)
  sb.text = text(sb, "GameFontHighlight", 13); sb.text:SetPoint("LEFT")
  function sb:Look(on) self.text:SetTextColor(rgb(on and accent() or skin().text)) end
  sb:SetScript("OnEnter", function(self) self:Look(true); if hub.specButton then hub.specButton.Tip(self, ns:SpecState()) end end) -- (d'où vient ta spé, à quoi elle sert)
  sb:SetScript("OnLeave", function(self) self:Look(false); GameTooltip:Hide() end)
  sb:SetScript("OnClick", function(self) GameTooltip:Hide(); ns:OpenSpecMenu(self, true) end)
  for _, t in ipairs({ a.name, a.header, sb.text }) do pcall(t.SetShadowOffset, t, 1, -1); pcall(t.SetShadowColor, t, 0, 0, 0, 1) end
  local m = CreateFrame("DressUpModel", nil, box)
  ns.Fade3D(m)
  -- Personnage au centre du cadre, dans une zone de largeur fixe : il y tient en entier, tête et pieds compris
  m:SetPoint("TOP", box, "TOP", 0, -64); m:SetPoint("BOTTOM", box, "BOTTOM", 0, 64); m:SetWidth(ARMORY_MODEL_W)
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
  -- Sous le personnage : ses caractéristiques (remplies par HubPlan.lua), puis une ligne iLvl, part du meilleur possible
  -- et pièces au meilleur
  local st = CreateFrame("Frame", nil, a); st:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -8); st:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 0, -8); st:SetHeight(48)
  a.statBox, a.stats = ns.Theme.box(st, "BACKGROUND", 8), {}
  for i = 1, 5 do
    local c = { name = text(st, "GameFontHighlightSmall", 11), val = text(st, "GameFontHighlight", 14, "bold") }
    c.name:SetPoint("TOP", st, "TOPLEFT", (i - 0.5) * ARMORY_W / 5, -8); c.val:SetPoint("BOTTOM", st, "BOTTOMLEFT", (i - 0.5) * ARMORY_W / 5, 7)
    a.stats[i] = c
  end
  a.summary = text(a, "GameFontHighlightSmall", 11, "medium"); a.summary:SetPoint("TOP", st, "BOTTOM", 0, -8); a.summary:SetJustifyH("CENTER")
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
  -- Des pièces à l'essai : tout remettre
  a.undo = makeButton(box.over, "Réinitialiser", 104, 26, function() if ns._PlanReset then ns._PlanReset() end end)
  a.undo.tip = "Retire tous les objets à l'essai."; a.undo:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 64, 20); a.undo:Hide()
  -- Colonnes sur toute la hauteur du cadre : la dernière pièce de chaque colonne sur la même ligne que les armes
  local function put()
    H = boxH()
    box:SetHeight(H)
    if a.bg.setH then a.bg.setH(H) end
    local step = math.max(46, (H - 14 - 44 - 14) / 7)
    for i, slot in ipairs(ARMORY_LEFT) do a.slots[slot]:SetPoint("TOPLEFT", box, "TOPLEFT", 12, -14 - (i - 1) * step) end
    for i, slot in ipairs(ARMORY_RIGHT) do a.slots[slot]:SetPoint("TOPRIGHT", box, "TOPRIGHT", -12, -14 - (i - 1) * step) end
  end
  for _, b in pairs(a.slots) do b:SetSize(44, 44); b:SetFrameLevel(box.over:GetFrameLevel()) end
  for i, slot in ipairs(ARMORY_BOTTOM) do a.slots[slot]:SetPoint("BOTTOM", box, "BOTTOM", (i - 2) * 56, 14) end
  put()
  -- Mise en page : cadre du personnage, panneau de détail de la pièce choisie à droite (seule vue de la page)
  a.layout = function()
    a:ClearAllPoints()
    a:SetPoint("TOPLEFT", f.body, "TOPLEFT", 0, LIST_TOP)
    a:SetPoint("BOTTOMLEFT", f.body, "BOTTOMLEFT", 0, 0); a:SetWidth(ARMORY_W)
    box:SetWidth(ARMORY_W); put()
    if a.bg and a.bg.fit then pcall(a.bg.fit, ARMORY_W) end
    -- Le panneau de détail (onglet « Détail ») sur toute la moitié droite, sous les onglets
    HX.detailWide(BODY_W - ARMORY_W - 14)
    f.detail:ClearAllPoints()
    f.detail:SetPoint("TOPRIGHT", f.body, "TOPRIGHT", 0, LIST_TOP - 42); f.detail:SetPoint("BOTTOMRIGHT", f.body, "BOTTOMRIGHT", 0, 0)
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
    -- (pièce essayée, HubPlan.lua : la sienne à la place de la tienne, cadre de la couleur du thème)
    local try = ns._PlanOf and ns._PlanOf(slot)
    local link = try and ("item:" .. try) or slotLink(slot)
    if link then
      local id = ns.GetItemID(link)
      local _, q = itemName(id, link)
      local qc = QCOLOR[q or 1] or QCOLOR[1]
      b.icon:SetTexture(itemIcon(id, link)); b.border:SetVertexColor(qc[1], qc[2], qc[3], 1)
      b.ilvl:SetText("") -- niveau d'objet dans l'infobulle (présentation épurée, comme une armurerie)
    else
      b.icon:SetTexture(b.emptyTex); b.border:SetVertexColor(rgb(s.border)); b.ilvl:SetText("")
    end
    if try then b.border:SetVertexColor(acc[1], acc[2], acc[3], 1) end
    local locked = not try and ns.SLOT_NAMES[slot] and ns:IsLocked(slot)
    b.icon:SetDesaturated(locked and true or false)
    local x = advice[slot]
    b.dot:Hide() -- la case « + » à côté de la pièce le dit déjà
    -- Case d'enchantement : l'enchantement posé, ou « + » quand quelque chose d'utile manque
    local e = b.ench
    local box = e and link and not try and ns:EnchantBoxInfo(slot, link, x)
    if box then
      -- Contour à la couleur de l'état (vert : le meilleur, or : mieux possible, rouge : il en manque un) ; ce qu'il
      -- faudrait poser est montré en gris
      if box.icon then e.icon:SetTexture(box.icon); e.icon:SetDesaturated(box.state == "missing"); e.icon:SetAlpha(box.state == "missing" and 0.55 or 1); e.icon:Show() else e.icon:Hide() end
      if box.icon then e.plus:Hide() else e.plus:Show(); e.plus:SetTextColor(0.95, 0.45, 0.4) end
      local c = ns.ENCH_BOX_COLORS[box.state] or ns.ENCH_BOX_COLORS.best
      e.edge:SetVertexColor(c[1], c[2], c[3], 1)
      e.title, e.sub = box.title, box.sub
      e.star:SetShown(box.top and true or false) -- (le meilleur enchantement pour ta spé et ton objectif)
      e:Show()
    elseif e then
      e:Hide()
    end
    local up = best[slot]
    if try then local _, pct = ns:UpgradeGain("wfo:" .. try); up = pct and pct > 0 and { pct = pct } or nil end
    if locked then b.gain:SetText("verr."); b.gain:SetTextColor(rgb(s.muted)); b.gainBg:Show()
    elseif up then b.gain:SetText(string.format("+%.0f%%", up.pct)); b.gain:SetTextColor(0.3, 1, 0.4); b.gainBg:Show()
    else b.gain:SetText(""); b.gainBg:Hide() end
    -- Étoile comme sur la fiche du jeu : 1er de son emplacement pour ta spé, ou rien de mieux à obtenir (si on a comparé)
    local rank1 = false
    if link then local okR, rr = pcall(ns.SlotRank, ns, link); rank1 = okR and rr == 1 end
    local starred = link and not try and ns.SLOT_NAMES[slot] and (rank1 or (not up and not locked and not skipped[slot])) and true or false
    b.star:SetShown(starred)
    if starred then nStar = nStar + 1 end
    if hub.selKey == "slot:" .. slot then b.glow:SetVertexColor(acc[1], acc[2], acc[3], 0.55); b.glow:Show() else b.glow:Hide() end
  end
  for _, t in ipairs(a.panelEdge or {}) do t:SetVertexColor(rgb(s.border)) end
  local spec = (ns:GetProfile() or {}).name or ""
  local dash = spec:find(" – ", 1, true)
  if dash then spec = spec:sub(dash + #" – ") end
  local cls, tok = UnitClass("player")
  local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[tok or ""]
  if SetPortraitTexture then pcall(SetPortraitTexture, a.face, "player") end
  a.ring:SetVertexColor(rgb(acc))
  ns.SetShownText(a.name, ns:PlayerFullName() or ""); a.name:SetTextColor(rgb(acc))
  a.header:SetText(string.format("Niveau %d", UnitLevel("player") or 0) .. "  " .. (cc and string.format("|cff%02x%02x%02x%s|r", math.floor(cc.r * 255), math.floor(cc.g * 255), math.floor(cc.b * 255), cls or "") or cls or ""))
  a.spec.text:SetText(spec ~= "" and (ns.Tr(spec) .. " · " .. ns.Tr(ns.GearModeName()) .. "  ▼") or ""); a.spec:Look(false); a.spec:SetShown(spec ~= "")
  if not keepModel then
    -- Page rouverte : personnage de face, sans zoom (un coup de molette en faisant défiler la page le zoomait),
    -- remis à zéro AVANT de poser la caméra (sinon le gros plan d'avant restait)
    if hub.armoryReset then
      hub.armoryReset = false
      a.model.sameKey = false -- (page rouverte : personnage reposé)
      a.model.zoom, a.model.facing = 0, 0
    end
    local same = ns._ModelSame(a.model, tostring(a.model.zoom or 0))
    if not same then pcall(a.model.SetUnit, a.model, "player") end
    -- Sans zoom : caméra d'origine du jeu (personnage en entier) ; zoom seulement s'il a été demandé (molette) :
    -- SetPortraitZoom passe la caméra en gros plan, même à 0
    if same then -- (déjà posé)
    elseif (a.model.zoom or 0) <= 0 then
      if a.model.RefreshCamera then pcall(a.model.RefreshCamera, a.model) end
    else
      pcall(a.model.SetPortraitZoom, a.model, a.model.zoom)
    end
    pcall(a.model.SetFacing, a.model, a.model.facing or 0)
    if ns._PlanDress then pcall(ns._PlanDress) end
  end
  local okP, p = pcall(ns.Progress, ns)
  if okP and p then
    local gs = ns.GearScoreOn() and ns:MyGearScore()
    a.summary:SetText(string.format("%s  ·  %.0f %% du meilleur possible", HX.dec(string.format("iLvl %.1f", p.ilvl or 0)), p.pct or 0)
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
      -- Artisans de la guilde : une ligne cliquable chacun (plus bas), à la place de la phrase « Guilde : … »
      local okM, makers = pcall(ns.EnchantMakers, ns, pick)
      makers = okM and type(makers) == "table" and makers or {}
      local v = ench(pick, OK, generic) .. (#makers > 0 and "" or how(pick))
      -- Ce qu'il faut : composants (ou l'objet à appliquer, ou la quête du libram), ce que tu en as, ce qui manque coûte
      -- (ns:EnchantNeeds, Enchants.lua : le même calcul que la page « Mes enchantements »)
      local need = ns:EnchantNeeds(pick)
      local rows, all, cost, unknown, gather, quest = need.rows, need.all, need.cost, need.unknown, need.gather, need.quest
      -- Message privé prêt pour l'artisan : ce qu'il te manque encore, ou « j'ai les composants »
      local function ask()
        local lacking, unnamed = {}, false
        for _, r in ipairs(rows) do
          if r.have < r.n then
            local nm = itemName(r.id)
            if nm and nm ~= LOADING then lacking[#lacking + 1] = (r.n - r.have) .. " × " .. tostring(nm) else unnamed = true end
          end
        end
        -- (aucun nom encore chargé : « des composants », plutôt que « j'ai les composants » qui serait faux)
        if unnamed and #lacking == 0 then lacking[1] = ns.FrEn("des composants", "some materials") end
        return ns:EnchantAskText(pick, lacking)
      end
      info.lines[#info.lines + 1] = { "À faire", v, block = true, mats = #rows > 0 and rows or nil, matsAll = all,
        matsCost = (not all and cost > 0) and cost or nil, matsUnknown = unknown,
        matsQuest = quest and quest.gold or nil, matsGather = gather > 0 and gather or nil,
        people = #makers > 0 and { list = makers, text = ask } or nil }
      -- Liste de courses : l'y mettre ; déjà dedans, l'ouvrir (à l'hôtel des ventes s'il est ouvert, pour acheter)
      local okS, spell = pcall(ns.EnchantRecipeSpell, ns, pick)
      if okS and spell and #rows > 0 then
        if ns:CraftListGet(spell) > 0 then
          if ns:IsAHOpen() and ns.AHShowCraftList then
            -- (onglet de l'hôtel des ventes éteint : rien ne s'y ouvre, la liste s'ouvre alors dans la fenêtre)
            info.third = { ns.FrEn("Acheter mes courses à l'HV", "Buy my shopping list at the AH"), function() if not ns.AHShowCraftList() then ns:OpenCraftList() end end }
          else
            info.third = { ns.FrEn("Voir mes courses", "See my shopping list"), function() ns:OpenCraftList() end }
          end
        elseif not all then
          info.third = { ns.FrEn("Ajouter à mes courses", "Add to my shopping list"), function()
            ns:CraftListAdd(spell, 1)
            ns.Notice(ns:EnchantName(pick) .. ns.FrEn(" : ajouté à ta liste de courses.", ": added to your shopping list."))
            ns:RefreshHub()
          end }
        end
      end
    elseif (x.curId or 0) > 0 then
      -- Bonus réellement posé sur la pièce (nom inconnu de la base : « Bonus appliqué »)
      local v = x.cur and ench(x.cur, OK, generic) or (OK .. "Bonus appliqué|r")
      info.lines[#info.lines + 1] = { label, v .. "\n" .. OK .. "✓ Déjà le meilleur que tu puisses avoir|r" .. (x.later and ("\n" .. ns:EnchantLaterLines(x)[2]) or ""), block = true }
    end
    -- Rien de posé et rien d'utile à poser (« none ») : on ne parle pas de bonus pour cette pièce
  end
  if ns:IsLocked(slot) then info.tags[#info.tags + 1] = { "Verrouillé", skin().muted } end
  -- Tes trois meilleures pour cet emplacement, à cliquer
  local top = {}
  local okB, all = pcall(ns.BestInGame, ns, 3)
  for _, r in ipairs(okB and all or {}) do
    for _, sl in ipairs(r.group.slots) do if sl == slot then top = r.list end end
  end
  if #top > 0 then
    info.lines[#info.lines + 1] = { #top > 1 and string.format(ns.FrEn("Tes %d meilleures améliorations", "Your %d best upgrades"), math.min(3, #top)) or "Meilleure amélioration", "", block = true,
      best = { top[1], top[2], top[3] } }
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
  info.primary = { "Voir les BiS", function() ns:ShowHub("bislist") end } -- (l'onglet « Liste BiS », pour cet emplacement)
  -- (01/01/2027) Un bonus à poser : le suivre comme une quête, d'ici. L'onglet « Liste BiS » reste juste au-dessus.
  local goals = ns.Goals
  if x and (x.status == "missing" or x.status == "better") and goals and goals.kinds.ench and goals.on() then
    if not goals.has("ench", slot) then
      info.primary = { ns.FrEn("Suivre", "Track"), function() goals.follow("ench", slot); ns:RefreshHub() end }
    else
      local g, stop = nil, { ns.FrEn("Ne plus suivre", "Stop tracking"), function() goals.remove("ench", slot); ns:RefreshHub() end }
      for _, e in ipairs(goals.list()) do if e.kind == "ench" and e.id == slot then g = e end end
      if goals.steps(g).at and goals.guided() ~= g then
        info.primary = { ns.FrEn("M'y emmener", "Take me there"), function() goals.go(g); ns:RefreshHub() end }
        info.third = info.third or stop -- (place déjà prise par les courses : une fois en route, le bouton devient « Ne plus suivre »)
      else info.primary = stop end
    end
  end
  info.secondary = { ns:IsLocked(slot) and "Libérer l'emplacement" or "Verrouiller l'emplacement", function() ns:ToggleLock(slot); ns:RefreshHub() end }
  setDetail(info)
end

function HX.showDetail(d) showDetail(d) end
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
  if hub.page == "settings" or hub.page == "lookup" or hub.page == "bags" or hub.page == "find" or hub.page == "collection" or hub.page == "stats" or (hub.page == "instances" and not hub.instSel) then return hub.page end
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
-- Place de la recherche : en tête de la liste de gauche, ou dans le cadre donné (l'accueil la met en grand, à côté de ses cartes)
function ns._PlaceSearch(slot)
  local sb = hub and hub.searchBox
  if not sb or rawget(sb, "slot") == (slot or false) then return end
  sb.slot = slot or false
  sb:ClearAllPoints()
  local at = slot or hub.topNav.find
  sb:SetParent(at); sb:SetPoint("TOPLEFT", at); sb:SetPoint("BOTTOMRIGHT", at)
  sb:SetTextInsets(slot and 30 or 28, slot and 96 or 24, 0, 0)
end
local function styleSearch(sb)
  local s, a = skin(), accent()
  if s.flat then sb.box:SetColors(ns._Tones().strip, sb.focus and a or nil) else sb.box:SetColors(s.panel, sb.focus and a or s.border) end
  if ns._OffSearch(sb, ns._Off and ns._Off.on) then sb.box:SetShown(false) end
  sb:SetTextColor(rgb(s.text))
  sb.hint:SetTextColor(rgb(s.muted))
  -- Invite estompée pendant la saisie (le curseur ne la recouvre plus), compteur de résultats à droite
  sb.hint:SetAlpha(sb.focus and 0.45 or 1)
  local empty = sb:GetText() == ""
  if empty then sb.hint:Show(); sb.clear:Hide(); sb.count:Hide() else sb.hint:Hide(); sb.clear:Show(); sb.count:SetShown(rawget(sb, "slot") and true or false) end -- (liste de gauche : trop étroite pour le compteur)
  sb.count:SetTextColor(rgb(s.muted))
  sb.icon:SetVertexColor(rgb(sb.focus and a or s.muted))
end

---------------------------------------------------------------------------
-- Construction de la fenêtre
---------------------------------------------------------------------------
-- Menu : une rangée d'onglets en haut (un par sujet), et à gauche une ligne par page du sujet ouvert (icône, nom, compteur).
-- La page ouverte : une plaque claire et un trait de la couleur du thème. Menu replié : l'icône seule, le nom au survol.
local buildNav
local function topButton(bar, n)
  local b = CreateFrame("Button", nil, bar)
  local flatB = { TOPLEFT = true, BOTTOMLEFT = true }
  b:SetSize(72, NAVBTN_H)
  b.key, b.hover, b.navName, b.subOn = n[1], false, n[2], false -- (subOn : une de ses vues est ouverte, elle ne s'allume plus)
  -- Fond de la ligne, droit du côté du trait bleu
  b.edge = roundRect(b, "BACKGROUND", 0, 8, 0, flatB); b.bg = roundRect(b, "BACKGROUND", 1, 6, 0, flatB, 0, 0)
  b.bar = b:CreateTexture(nil, "ARTWORK"); b.bar:SetTexture(WHITE); b.bar:SetHeight(2)
  b.bar:SetPoint("TOPLEFT", 7, 0); b.bar:SetPoint("TOPRIGHT", -7, 0); b.bar:Hide()
  b.frame = b:CreateTexture(nil, "ARTWORK", nil, 1); b.frame:SetTexture(WHITE); b.frame:SetSize(28, 28)
  b.icon = b:CreateTexture(nil, "ARTWORK", nil, 2); b.icon:SetSize(26, 26); b.icon:SetTexture(n[3]); b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.icon:SetPoint("CENTER", b.frame, "CENTER")
  b.label = text(b, "GameFontHighlight", 13, "medium"); b.label:SetWordWrap(false); b.label:SetText(n[2])
  b.note = text(b, "GameFontHighlightSmall", 12, "medium"); b.note:SetPoint("RIGHT", -10, 0); b.note:SetJustifyH("RIGHT"); b.note:Hide() -- (au bout de la ligne : niveau du métier, « + » d'un groupe replié)
  b.badge = CreateFrame("Frame", nil, b); b.badge:SetSize(18, 16); b.badge:SetPoint("CENTER", b.frame, "TOPRIGHT", 3, -2)
  b.badge.box = roundRect(b.badge, "ARTWORK", 0, 7)
  b.badge.text = text(b.badge, "GameFontHighlightSmall", 10, "bold"); b.badge.text:SetPoint("CENTER", 0, 0); b.badge.text:SetJustifyH("CENTER")
  b.badge:Hide()
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnClick", n.click or function(_, btn)
    if btn == "RightButton" then if HX.togglePin then HX.togglePin(n[1]) end return end -- (Navigation.lua)
    if n[1] == "recipes" and ns._CraftAll then ns._CraftAll() return end -- (toutes les recettes)
    if n[1] == "sets" and ns._SetsHome then ns._SetsHome() return end -- (toutes les origines)
    if n[1] == "pvp" and ns._PvpHome then ns._PvpHome() return end -- (JcJ : clic sur la page, sa première vue, sans filtre)
    if n[1] == "pvpshop" and ns._ShopHome then ns._ShopHome() return end
    if n[1] == "pets" and ns._PetHome then ns._PetHome() return end -- (Familles)
    ns:ShowHub(n[1])
  end)
  b:SetScript("OnEnter", function(self)
    self.hover = true; ns.StyleNavButton(self)
    if not GameTooltip then return end
    -- (menu déplié : le nom est écrit, l'infobulle cachait la page ; 21/12/2026)
    if not (ns.db and ns.db.navCollapsed) then
      -- … sauf un nom abrégé ou coupé : son nom entier, seul (24/12/2026)
      local full = ns.isStr(rawget(self, "fullName")) and self.fullName or self.navName or n[2]
      local okT, cut = pcall(self.label.IsTruncated, self.label)
      if ns.Tr(full) ~= self.label:GetText() or (okT and cut == true) then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); ns.TrAdd(GameTooltip, full, 1, 0.82, 0); GameTooltip:Show()
      end
      return
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ns.TrAdd(GameTooltip, n[5] or n[2], 1, 0.82, 0)
    if (n[4] or "") ~= "" then ns.TrAdd(GameTooltip, n[4], 1, 1, 1, true) end
    local okI, info = pcall((n[1]:find("^g:") and ns._GuildNavInfo or ns._PersoNavInfo) or function() return {} end)
    if okI and info[n[1]] then ns.TrAdd(GameTooltip, info[n[1]], 0.55, 0.9, 0.55, true) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; ns.StyleNavButton(self); if GameTooltip then GameTooltip:Hide() end end)
  return b
end
-- Ligne de gauche d'une partie des Réglages (HubConfort.lua) : elle dit elle-même si elle est ouverte
function ns._PartButton(key, name, icon, click)
  local b = topButton(hub.topNav, { key, name, icon, "", click = click })
  b.part, b.active, b.text = true, false, b.label
  hub.topNav.buttons[key] = b
  return b
end
-- Ce que disent les compteurs du menu de « Mon personnage »
function ns._PersoNavInfo()
  local c = hub.pageCounts or {}
  local function say(n, one, many) return n and (n .. " " .. (n > 1 and many or one)) or nil end
  return { home = say(c.home, "pièce de tes sacs à équiper", "pièces de tes sacs à équiper"), trainer = say(c.trainer, "sort à apprendre", "sorts à apprendre"),
    upgrades = say(c.upgrades, "pièce portée hors des 5 meilleures", "pièces portées hors des 5 meilleures"), ah = say(c.ah, "amélioration en vente", "améliorations en vente"),
    shop = say(c.shop, "fabrication dans ta liste de courses", "fabrications dans ta liste de courses") }
end
-- Menu de la fenêtre (rebâti quand une page est éteinte ou rallumée dans les réglages, ou quand la guilde change) ; ses
-- boutons sont gardés. f.navButtons : la ligne de chaque page allumée, celles du sujet ouvert seules visibles (HX.fillNav) ;
-- f.tabButtons : les onglets du haut.
buildNav = function(f)
  local bar = f.topNav
  for _, b in pairs(bar.buttons) do b:Hide() end
  f.navMenu, f.navButtons = "all", {}
  local list = HX.subjects()
  for _, s in ipairs(list) do
    for _, k in ipairs((HX.pagesOf(s))) do
      local e = not HX.isMark(k) and HX.leftEntry(k)
      if e then
        bar.buttons[k] = bar.buttons[k] or topButton(bar, e)
        f.navButtons[k] = bar.buttons[k]
      end
    end
  end
  for _, b in pairs(f.tabButtons) do b:Hide() end
  f.tabRow = {}
  for _, s in ipairs(list) do
    local b = f.tabButtons[s[1]]
    if not b then
      b = makeButton(f.strip, "", 120, HX.TAB_H, function(self) HX.openSubject(self.subject) end, "nav")
      b.line:SetHeight(3)
      setFont(b.text, "bold", 14); allTexts[b.text] = { "bold", 14 }
      b.text:ClearAllPoints(); b.text:SetPoint("LEFT", 0, 0)
      b.badge = CreateFrame("Frame", nil, b); b.badge:SetSize(18, 16); b.badge:SetPoint("LEFT", b.text, "RIGHT", 7, 0)
      b.badge.box = roundRect(b.badge, "ARTWORK", 0, 7)
      b.badge.text = text(b.badge, "GameFontHighlightSmall", 10, "bold"); b.badge.text:SetPoint("CENTER", 0, 0); b.badge.text:SetJustifyH("CENTER")
      b.badge:Hide()
      f.tabButtons[s[1]] = b
    end
    ns.SetShownText(b.text, HX.upper(HX.tabName(s)))
    b.subject = s; b:Show(); f.tabRow[#f.tabRow + 1] = b
  end
  HX.fillNav(f)
end
ns._BuildNav = function(f) buildNav(f or hub) end
-- Onglet cliqué : la dernière page ouverte dans ce sujet ; déjà ouvert, sa première page. Ton prénom : toujours l'accueil
function HX.openSubject(s)
  if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
  local pages, last = HX.pagesOf(s), HX.lastPage[s[1]]
  local here = hub.page ~= "settings" and HX.subjectOf(HX.curKey()) == s
  if last and not here and s[1] ~= "home" then for _, k in ipairs(pages) do if k == last or (k == HX.HOST[last] and ns.PageOn(last)) then ns:ShowHub(last) return end end end
  for _, k in ipairs(pages) do if not HX.isMark(k) then ns:ShowHub(k) return end end
end
HX.lastPage = {} -- sujet → sa dernière page ouverte
-- Liste de gauche : les pages du sujet ouvert ; sous une page faite de catégories (Héritage), ses catégories, en retrait.
-- Réglages : leurs parties (ns._SettingsRow, HubConfort.lua).
function HX.fillNav(f)
  local bar = f.topNav
  for _, b in pairs(bar.buttons) do b:Hide() end
  for _, l in ipairs(bar.seps) do l:Hide() end
  for _, l in ipairs(rawget(bar, "heads") or {}) do l:Hide() end
  for _, k in ipairs(bar.kids) do f.navButtons[k] = nil end
  bar.row, bar.kids = {}, {}
  for _, k in ipairs({ "pvp", "pvpshop", "pets", "ah" }) do if f.navButtons[k] then f.navButtons[k].subOn = false end end
  if f.page == "settings" then
    f.subject = false
    if ns._SettingsRow then for _, b in ipairs(ns._SettingsRow()) do b:Show(); bar.row[#bar.row + 1] = { b = b } end end
    return
  end
  local cur = hub == f and HX.curKey() or "home"
  local s = HX.subjectOf(cur) or f.subject or HX.subjects()[1]
  if not s then return end
  f.subject = s
  local left, nSep = HX.leftKey(cur), 0
  if f.navButtons[left] then HX.lastPage[s[1]] = HX.HOST[cur] and cur or left end
  local function addSep()
    nSep = nSep + 1
    local l = bar.seps[nSep]
    if not l then l = bar:CreateTexture(nil, "ARTWORK"); l:SetTexture(WHITE); l:SetSize(1, 1); bar.seps[nSep] = l end
    l:SetVertexColor(rgb(skin().border, 0.7)); l:Show(); bar.row[#bar.row + 1] = { sep = l }
  end
  local function addHead(title)
    bar.heads = rawget(bar, "heads") or {}
    local i = 1
    while bar.heads[i] and bar.heads[i]:IsShown() do i = i + 1 end
    local h = bar.heads[i]
    if not h then h = text(bar, "GameFontHighlightSmall", 11, "medium"); bar.heads[i] = h end
    ns.SetShownText(h, ns.Tr(title)); h:SetTextColor(rgb(skin().muted)); h:Show()
    -- (menu replié : le titre ne tient pas, un trait fin tient sa place)
    nSep = nSep + 1
    local l = bar.seps[nSep]
    if not l then l = bar:CreateTexture(nil, "ARTWORK"); l:SetTexture(WHITE); l:SetSize(1, 1); bar.seps[nSep] = l end
    l:SetVertexColor(rgb(skin().border, 0.7)); l:Hide()
    bar.row[#bar.row + 1] = { head = h, title = title, line = l }
  end
  for _, k in ipairs((HX.pagesOf(s))) do
    local b = f.navButtons[k]
    if k == "-" then addSep()
    elseif HX.isMark(k) then addHead(k:sub(2))
    elseif b then
      -- Pages faites de vues : pas de ligne à elles, chaque vue est une ligne principale (30/12/2026, « tous les métiers en
      -- titre principal de la liste » ; 01/01/2027 : la boutique PvP et l'hôtel des ventes de même)
      local flat = k == "recipes" and ns._CraftLines or k == "pvpshop" and ns._ShopLines or k == "ah" and ns._AHLines or false
      if flat then b:Hide() else b:Show(); bar.row[#bar.row + 1] = { b = b } end
      local parts = flat or k == "pets" and ns._PetLines or k == "pvp" and ns._PvpLines
      if parts then
        local own = k == "pets"
        for _, g in ipairs(parts()) do
          if g.head then addHead(g.head) elseif g.cut then addSep() end -- (un titre ou un trait avant chaque groupe de lignes)
          if (own or g.solo) and g.on then b.subOn = true end -- (solo : seule la vue ouverte s'allume, pas sa page)
          local key = k .. ":" .. g.key
          local c = bar.buttons[key]
          if not c then c = topButton(bar, { key, g.name, g.icon, "", click = function(self, btn)
            if btn == "RightButton" and self.pinKey then HX.togglePin(self.pinKey) return end -- (page faite de ces lignes : l'épingler)
            self.go()
          end }); c.child, c.part = false, true; bar.buttons[key] = c end
          c.pinKey = flat and k or false
          c.go, c.navName = g.click, g.name
          c.fullName = g.full or false -- (nom entier, montré au survol quand la ligne l'abrège ou le coupe)
          c.noteText = g.note or false
          c.active = g.on; c:Show(); f.navButtons[key] = c
          bar.kids[#bar.kids + 1] = key; bar.row[#bar.row + 1] = { b = c }
        end
      end
      local sec = f.page == k and HX.sectionOf(k)
      if sec and not sec.column then
        if sec.refresh then pcall(sec.refresh) end
        for _, v in ipairs(sec.nav) do
          if v[1] ~= sec.first then
            local c = bar.buttons[v[1]]
            if not c then c = topButton(bar, { v[1], v[2], v[3], "" }); c.child = true; bar.buttons[v[1]] = c end
            c.navName = v[2]; c:Show(); f.navButtons[v[1]] = c
            bar.kids[#bar.kids + 1] = v[1]; bar.row[#bar.row + 1] = { b = c }
          end
        end
      end
    end
  end
end
-- Majuscules, accents compris (string.upper ne connaît que l'ASCII)
function HX.upper(s)
  return (s:gsub("\195([\160-\182\184-\190])", function(c) return "\195" .. string.char(c:byte() - 32) end):upper())
end
-- Onglets du haut, à la suite : la taille de leur nom et de leur compteur, et un écart égal entre eux (moins large si la
-- place manque)
HX.TAB_H = 56
-- Ton portrait devant ton prénom, l'icône de ta classe devant son nom (01/01/2027, « avoir le cercle avec la tête de notre
-- personnage à côté ») ; les autres onglets restent en texte. Rend la place prise à gauche du nom.
function HX.tabPic(b)
  local key = not guildOnly() and ns:ConfortOn("tabIcons") and b.subject[1]
  if key ~= "home" and key ~= "class" then key = false end
  local p = rawget(b, "pic")
  if key and not p then
    p = CreateFrame("Frame", nil, b); p:SetSize(26, 26); p:SetPoint("LEFT", 0, 0); b.pic = p
    p.ring = p:CreateTexture(nil, "BACKGROUND"); p.ring:SetTexture(MEDIA .. "circle"); p.ring:SetAllPoints(); p.ring:SetVertexColor(0.79, 0.64, 0.29)
    p.face = p:CreateTexture(nil, "ARTWORK"); p.face:SetPoint("TOPLEFT", 1.5, -1.5); p.face:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    if key == "home" then
      -- (casque, coiffure ou forme changés : le portrait suit, seulement fenêtre ouverte)
      p:SetScript("OnEvent", function(self) if self:IsVisible() then HX.tabPic(b) end end)
      if p.RegisterUnitEvent then pcall(p.RegisterUnitEvent, p, "UNIT_PORTRAIT_UPDATE", "player") end
    else pcall(p.face.SetMask, p.face, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
  end
  if p then p:SetShown(key and true or false) end
  if key == "class" then
    p.face:SetTexture(ns.ClassIcon and ns.ClassIcon() or ns.LOGO) -- (arrondie : le jeu refuse de la recadrer)
  elseif key and not (SetPortraitTexture and pcall(SetPortraitTexture, p.face, "player")) then
    p.face:SetTexture(ns.LOGO)
  end
  b.text:ClearAllPoints(); b.text:SetPoint("LEFT", key and 33 or 0, 0)
  return key and 33 or 0
end
function HX.fitTabRow(f)
  local W0, sum, ws = f.strip:GetWidth(), 0, {}
  W0 = ns.isNum(W0) and W0 > 400 and W0 or W + HX.navW() - HX.BRAND_W - 86
  for i, b in ipairs(f.tabRow) do
    local n, new = 0, false
    for _, k in ipairs(b.subject[4]) do if not HX.isMark(k) then n = n + ((f.pageCounts or {})[k] or 0); new = new or (ns.IsNewMark(k) and ns.PageOn(k)) end end
    b.badge:SetShown(n > 0)
    if n > 0 then
      b.badge.text:SetText(n > 99 and "99+" or tostring(n)); b.badge.text:SetTextColor(1, 1, 1); b.badge.box:SetColor(0.16, 0.38, 0.78)
      local bw = b.badge.text:GetStringWidth()
      b.badge:SetWidth(math.max(17, math.ceil((ns.isNum(bw) and bw > 0) and bw or 7) + 8))
    end
    if new or rawget(b, "newDot") then HX.dotOn(b):SetShown(new); b.newDot:ClearAllPoints(); b.newDot:SetPoint("CENTER", b.text, "TOPRIGHT", 5, 1) end
    local tw, pic = b.text:GetStringWidth(), HX.tabPic(b)
    ws[i] = pic + math.ceil((ns.isNum(tw) and tw > 0) and tw or 80) + (n > 0 and 7 + b.badge:GetWidth() or 0)
    sum = sum + ws[i]
  end
  local n = #f.tabRow
  if n == 0 then return end
  -- « + » au bout : ajouter une fonction coupée (Fonctions.lua) ; rien quand tout est allumé
  local more = not guildOnly() and ns:ConfortOn("addTab") and ns.FeaturesLeft and ns.FeaturesLeft() > 0
  if more and not f.addTab then
    f.addTab = makeButton(f.strip, "+", 26, 26, function() ns:ShowWelcome() end, "secondary")
    f.addTab.tip = "Ajouter des fonctions"
  end
  if f.addTab then f.addTab:SetShown(more and true or false); f.addTab:Restyle() end
  if more then W0 = W0 - 34 end
  -- (répartis sur toute la largeur, un écart égal entre deux noms)
  local gap = math.max(6, math.min(96, math.floor((W0 - sum) / n)))
  local x = 0
  for i, b in ipairs(f.tabRow) do
    b:SetSize(ws[i], HX.TAB_H); b:ClearAllPoints(); b:SetPoint("TOPLEFT", f.strip, "TOPLEFT", x, 0)
    b:SetHitRectInsets(-math.floor(gap / 2), -math.floor(gap / 2), 0, 0)
    b.line:ClearAllPoints(); b.line:SetPoint("BOTTOMLEFT", 0, 6); b.line:SetPoint("BOTTOMRIGHT", 0, 6)
    b:SetActive(f.subject == b.subject)
    if b.active then HX.glide(f, b, x, ws[i]) end
    x = x + ws[i] + gap
  end
  if more then f.addTab:ClearAllPoints(); f.addTab:SetPoint("LEFT", f.strip, "TOPLEFT", x - gap + math.min(gap, 16), -HX.TAB_H / 2) end
  if not f.subject then f.glideOn = false end -- (Réglages : aucun onglet ouvert)
end
-- Le trait bleu glisse de l'onglet quitté à l'onglet ouvert
function HX.glide(f, b, x, w)
  local from = f.glideOn
  local same = from and from.b == b
  f.glideOn = { b = b, x = x, w = w }
  if same or not from or not f:IsShown() or not ns.Motion.On() then return end
  local g = f.glideT
  if not g then
    g = f.strip:CreateTexture(nil, "OVERLAY"); g:SetTexture(WHITE); g:SetHeight(3); g:Hide(); f.glideT = g
  end
  if rawget(from.b, "gliding") then from.b.gliding = nil end
  local x0, w0 = from.x, from.w
  if ns.Motion.Goal(g) then x0, w0 = f.glideX or x0, f.glideW or w0 end -- (deux clics rapprochés : il repart d'où il est)
  g:SetVertexColor(rgb(HX.BLUE))
  b.gliding = true; b.line:Hide(); g:Show()
  ns.Motion.Run(g, 0.22, function(p)
    local to = f.glideOn or from
    f.glideX, f.glideW = x0 + (to.x - x0) * p, w0 + (to.w - w0) * p
    g:ClearAllPoints(); g:SetPoint("BOTTOMLEFT", f.strip, "TOPLEFT", f.glideX, 6 - HX.TAB_H); g:SetWidth(math.max(1, f.glideW))
  end, function() g:Hide(); b.gliding = nil; b:Restyle() end, b)
end

-- Nouveautés pas encore ouvertes : un point doré sur leur section ou leur bouton du menu, jusqu'à la première visite
-- (clé de section, de page, ou de vue « préfixe:vue »). Ajouter ici les clés de chaque version.
ns.NEW_MARKS = { achievements = true, heritage = true, rares = true, skull = true, collection = true, stats = true }
function HX.marksSeen() ns.db.marksSeen = type(ns.db.marksSeen) == "table" and ns.db.marksSeen or {}; return ns.db.marksSeen end
function ns.IsNewMark(key) return ns.NEW_MARKS[key] == true and not HX.marksSeen()[key] end
function HX.seeMark(key) if key and ns.NEW_MARKS[key] then HX.marksSeen()[key] = true end end
function HX.dotOn(b)
  if not rawget(b, "newDot") then
    b.newDot = b:CreateTexture(nil, "OVERLAY", nil, 7); b.newDot:SetTexture(MEDIA .. "circle"); b.newDot:SetSize(8, 8)
    b.newDot:SetPoint("CENTER", b, "TOPRIGHT", -4, -4)
  end
  b.newDot:SetVertexColor(rgb(accent()))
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
-- La liste de gauche : icône et nom, repliable (une colonne d'icônes, ns.db.navCollapsed). La page garde sa largeur (BODY_W) :
-- la fenêtre s'élargit de la liste.
HX.NAV_OPEN, HX.NAV_SHUT, HX.BRAND_W = 216, 52, 196 -- (BRAND_W : logo, nom et spé, avant les onglets)
function HX.navW() return (ns.db and ns.db.navCollapsed) and HX.NAV_SHUT or HX.NAV_OPEN end
ns._NavWidth = HX.navW
-- L'accueil n'a pas de liste à gauche (01/01/2027, « sur l'accueil besoin d'un menu ? ») : la fenêtre garde sa taille, la
-- page prend la place. Sa largeur : ns._HomeWidth.
function HX.noList(f) return f.page == "home" and not guildOnly() end
function ns._HomeWidth() return BODY_W + HX.navW() end
-- Place de la fenêtre, de la liste, de la page et de son décor selon la largeur de la liste
function HX.placeNav(f)
  f = f or hub
  if not (f and f.topNav and f.body) then return end
  local nw, bar = HX.navW(), f.topNav
  f:SetWidth(W + nw)
  -- Un seul cadre sous les onglets (01/01/2027, « le cadre avec le contenu a l'air complètement détaché ») : la liste et la
  -- page sont dedans, un trait fin entre les deux
  local bare = HX.noList(f)
  f.bareNav = bare
  bar:ClearAllPoints(); bar:SetPoint("TOPLEFT", 8, -TOPNAV_H - 2); bar:SetPoint("BOTTOMLEFT", 8, 8); bar:SetWidth(nw - 4)
  bar:SetShown(not bare)
  if bar.motif and bar.motif.Tile then bar.motif:Tile(nw - 4, H - TOPNAV_H) end
  f.body:ClearAllPoints(); f.body:SetPoint("TOPLEFT", (bare and 0 or nw) + PAD, -(TOPNAV_H + 9)); f.body:SetPoint("BOTTOMRIGHT", -PAD, 17)
  local d = f.decor
  if d then
    d.page:ClearAllPoints(); d.page:SetPoint("TOPLEFT", 8, -(TOPNAV_H + 1)); d.page:SetPoint("BOTTOMRIGHT", -8, 6)
    d.strip:ClearAllPoints(); d.strip:SetPoint("TOPLEFT", d.page, "TOPLEFT", bare and 1 or nw, -1); d.strip:SetPoint("TOPRIGHT", d.page, "TOPRIGHT", -1, -1); d.strip:SetHeight(43)
    d.split:ClearAllPoints(); d.split:SetPoint("TOPLEFT", d.page, "TOPLEFT", nw, -14); d.split:SetPoint("BOTTOMLEFT", d.page, "BOTTOMLEFT", nw, 14)
    d.split:SetShown(not bare)
  end
  -- Le ciel étoilé (dessin de 1024 × 128, à la même échelle dans les deux sens) : derrière la ligne du haut,
  -- puis couché dans la hauteur de la liste
  local hd = f.header
  hd.art:ClearAllPoints(); hd.art:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1); hd.art:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1); hd.art:SetHeight(TOPNAV_H)
  hd.art:SetTexCoord(0, 1, 0, math.min(1, TOPNAV_H * 8 / (W + nw - 2)))
  hd.side:ClearAllPoints(); hd.side:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -TOPNAV_H - 1); hd.side:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1); hd.side:SetWidth(nw + 7)
  local v = nw / HX.NAV_OPEN
  if v > 1 then v = 1 end
  local u = math.min(1, (H - TOPNAV_H) * 128 * v / (nw + 7) / 1024)
  hd.side:SetTexCoord(0, 0, u, 0, 0, v, u, v)
end
ns._PlaceNav = HX.placeNav
-- Taille à la souris (21/12/2026, « redimensionnement hauteur en coin ») : le coin en bas à droite règle la taille et la
-- hauteur, la poignée du milieu la hauteur seule ; un double-clic remet la taille de départ. Les listes suivent pendant le
-- geste, le reste de la page est redessiné au lâcher.
HX.BASE_H, HX.MIN_H, HX.MAX_H = H, 680, 1200
-- (01/01/2027, « que le 90 % actuel devienne le 100 % » : la fenêtre s'ouvre à cette échelle, affichée « 100 % » ;
-- ns.db.hubScale garde l'échelle vraie, une taille déjà choisie ne bouge donc pas)
HX.SCALE = 0.9
function HX.pct(s) return string.format("%d %%", math.floor(s / HX.SCALE * 100 + 0.5)) end
function HX.applyH(f, h)
  h = math.floor(h + 0.5)
  if h == H then return end
  H = h; BODY_H = H - TOPNAV_H - 9 - 17
  f:SetHeight(H); HX.placeNav(f); ns._FitTopNav(f.topNav)
end
function HX.fitH(h, scale)
  local uh, top = UIParent and UIParent.GetHeight and UIParent:GetHeight(), HX.MAX_H
  if ns.isNum(uh) and uh > 0 then top = math.min(top, (uh - 20) / scale) end
  return math.max(HX.MIN_H, math.min(top, tonumber(h) or HX.BASE_H))
end
ns._HubSize = function() return H, BODY_H end -- (tests)
function HX.sizers(f)
  local drag = CreateFrame("Frame", nil, f); drag:Hide()
  drag.s, drag.h, drag.both = 1, H, false
  local function cursor()
    local x, y = GetCursorPosition()
    local e = UIParent:GetEffectiveScale()
    if not (ns.isNum(x) and ns.isNum(y) and ns.isNum(e) and e > 0) then return nil end
    return x / e, y / e
  end
  local function start(both)
    local s, l, t, cx, cy = f:GetScale(), f:GetLeft(), f:GetTop(), cursor()
    if not (ns.isNum(s) and ns.isNum(l) and ns.isNum(t) and cx) then return end
    -- (le coin en haut à gauche ne bouge pas ; la prise reste sous la souris)
    drag.l, drag.t, drag.w, drag.both = l * s, t * s, W + HX.navW(), both
    drag.gx, drag.gy = cx - (l * s + drag.w * s), cy - (t - H) * s
    drag.s, drag.h = s, H
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
    drag:Show()
  end
  local function step()
    local cx, cy = cursor()
    if not cx then return end
    local s, h = drag.s, nil
    ns.db.hubHeight = ns.db.hubHeight or H -- (la hauteur est choisie : elle peut céder)
    if drag.both then s = f.fitScale(math.floor((cx - drag.gx - drag.l) / drag.w * 100 + 0.5) / 100) end
    h = math.floor(HX.fitH((drag.t - (cy - drag.gy)) / s, s) + 0.5)
    if s == drag.s and h == drag.h then return end
    if s ~= drag.s then f:SetScale(s); f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", drag.l / s, drag.t / s) end
    drag.s, drag.h = s, h
    HX.applyH(f, h)
    ns.db.hubScale, ns.db.hubHeight = s, h
    f.scaleText:SetText(HX.pct(s))
  end
  local function stop()
    if not drag:IsShown() then return end
    drag:Hide()
    ns.db.hubPos = { "TOPLEFT", "BOTTOMLEFT", drag.l / drag.s, drag.t / drag.s }
    if f:IsShown() then ns:ShowHub() end
  end
  ns._HubDrag, ns._HubSetH = step, function(h) HX.applyH(f, HX.fitH(h, f:GetScale())) end -- (tests)
  drag:SetScript("OnUpdate", step); f:HookScript("OnHide", function() drag:Hide() end)
  local function handle(w, h, both, tip)
    local b = CreateFrame("Button", nil, f); b:SetSize(w, h); b:SetFrameLevel((f:GetFrameLevel() or 1) + 70)
    b.at = 0
    b:SetScript("OnMouseDown", function(_, btn) if btn == "LeftButton" then start(both) end end)
    b:SetScript("OnMouseUp", function(self)
      stop()
      local t = GetTime and GetTime() or 0
      if t - self.at < 0.35 then
        ns.db.hubHeight = nil
        if both then ns.db.hubScale = nil end
        local s = f.fitScale(ns.db.hubScale or HX.SCALE)
        f:SetScale(s); f.scaleText:SetText(HX.pct(s))
        if ns.db.hubPos and drag.l then f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", drag.l / s, drag.t / s); ns.db.hubPos = { "TOPLEFT", "BOTTOMLEFT", drag.l / s, drag.t / s } end
        HX.applyH(f, HX.BASE_H); ns:ShowHub()
        t = 0
      end
      self.at = t
    end)
    b:SetScript("OnEnter", function(self)
      self:Look(true)
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); ns.TrAdd(GameTooltip, tip, 1, 0.82, 0); ns.TrAdd(GameTooltip, "Double-clic : taille de départ", 0.6, 0.6, 0.6); GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self:Look(false); GameTooltip:Hide() end)
    return b
  end
  local g = handle(22, 22, true, "Glisse pour changer la taille et la hauteur"); g:SetPoint("BOTTOMRIGHT", -1, 1)
  g.tex = g:CreateTexture(nil, "OVERLAY"); g.tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); g.tex:SetSize(16, 16); g.tex:SetPoint("BOTTOMRIGHT", -3, 3)
  pcall(g.tex.SetDesaturated, g.tex, true)
  function g:Look(on) self.tex:SetVertexColor(rgb(accent())); self.tex:SetAlpha(on and 1 or 0.65) end
  local v = handle(120, 12, false, "Glisse pour changer la hauteur"); v:SetPoint("BOTTOM", 0, -4)
  v.tex = v:CreateTexture(nil, "OVERLAY"); v.tex:SetTexture(WHITE); v.tex:SetSize(80, 3); v.tex:SetPoint("CENTER", 0, -1)
  function v:Look(on) self.tex:SetVertexColor(rgb(accent())); self.tex:SetAlpha(on and 1 or 0.5) end
  g:Look(false); v:Look(false)
  f.grips = { g, v }
end
-- Bouton qui replie ou déplie la liste, en bas
function HX.navToggle(bar)
  local t = rawget(bar, "toggle")
  if not t then
    t = CreateFrame("Button", nil, bar); t:SetSize(26, 22)
    t.text = text(t, "GameFontHighlight", 14, "bold"); t.text:SetPoint("CENTER")
    t:SetScript("OnClick", function()
      hub.foldAfter = false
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
  t.text:SetText(ns.db.navCollapsed and "›" or "‹"); t.text:SetTextColor(rgb(skin().muted))
  return t
end
-- Recherche lancée d'ailleurs (30/12/2026, « /wfo quelques mots ») : la fenêtre s'ouvre, les mots sont dans la case de
-- recherche et les résultats dessous, comme si tu les avais tapés. Rend true si la recherche est partie.
function ns:SearchFor(words)
  words = ns.isStr(words) and strtrim(words) or ""
  if #words < 2 then return false end
  local folded = ns.db.navCollapsed
  ns.db.navCollapsed = nil
  ns:ShowHub()
  if not (hub and hub.searchBox) then ns.db.navCollapsed = folded return false end
  if folded then
    hub.foldAfter = true -- (son choix est rendu à la page suivante, ou à la fermeture)
    if not rawget(hub, "foldHook") then
      hub.foldHook = true
      hub:HookScript("OnHide", function() if hub.foldAfter == true then hub.foldAfter = false; ns.db.navCollapsed = true; if HX.placeNav then pcall(HX.placeNav) end end end)
    end
  end
  if HX.placeNav then HX.placeNav() end
  hub.searchBox:SetText(words)
  if hub.searchBox:IsVisible() then hub.searchBox:SetFocus() end
  onSearch(words)
  return true
end
-- En tête de la liste : la recherche ; liste repliée, une loupe qui la déplie ; sur l'accueil, rien (elle est dans la page)
function HX.navHead(bar, open)
  local h, home = rawget(bar, "loupe"), hub and hub.page == "home"
  if not h then
    h = makeButton(bar, "", 34, 32, function()
      ns.db.navCollapsed = nil
      HX.placeNav(); ns:ShowHub()
      if hub.searchBox:IsVisible() then hub.searchBox:SetFocus() end
    end, "ghost")
    h.ic = h:CreateTexture(nil, "ARTWORK"); h.ic:SetTexture("Interface\\Common\\UI-Searchbox-Icon"); h.ic:SetSize(16, 16); h.ic:SetPoint("CENTER", 0, -1)
    h.tip = "Rechercher"
    h:SetPoint("TOP", 0, -10); bar.loupe = h
  end
  h:SetShown(not open and not home); bar.find:SetShown(open and not home)
  return home and 10 or 54
end
function ns._FitTopNav(bar)
  local open = not (ns.db and ns.db.navCollapsed)
  local nw = HX.navW()
  -- Hauteur d'une ligne : 38 au plus, moins s'il le faut pour que tout tienne
  local nB, nS = 0, 0
  for _, o in ipairs(bar.row) do if o.b then nB = nB + 1 else nS = nS + (o.head and (open or not o.line) and 30 or 13) end end
  local head = HX.navHead(bar, open)
  local ROW = math.max(18, math.min(36, math.floor((H - TOPNAV_H - head - 38 - nS) / math.max(1, nB)) - 2))
  ROW = ROW - ROW % 2 -- (paire : la pastille du compteur reste nette)
  local y = head
  for _, o in ipairs(bar.row) do
    local b = o.b
    if b then
      local kid = rawget(b, "child") and open
      local IC = kid and 18 or open and math.min(22, ROW - 6) or ROW >= 32 and 24 or ROW >= 28 and 22 or ROW >= 24 and 20 or ROW >= 22 and 18 or 16
      b:SetSize(nw - 14, ROW); b:ClearAllPoints(); b:SetPoint("TOPLEFT", 5, -y); y = y + ROW + 2
      b.frame:ClearAllPoints(); b.frame:SetSize(IC + 2, IC + 2); b.icon:SetSize(IC, IC)
      -- Liste dépliée : l'icône puis le nom (22/12/2026, « que les icônes soient là aussi quand on déplie ») ; les sous-lignes
      -- (métiers, origines des ensembles) un peu en retrait
      if open then b.frame:SetPoint("LEFT", kid and 30 or 12, 0) else b.frame:SetPoint("CENTER", 0, 0) end
      b.frame:Show(); b.icon:Show()
      b.label:ClearAllPoints(); b.label:SetJustifyH("LEFT")
      b.label:SetPoint("LEFT", kid and 58 or 44, 0); local note = open and ns.isStr(rawget(b, "noteText")) and b.noteText or nil
      b.note:SetShown(note ~= nil); if note then ns.SetShownText(b.note, note); b.note:SetTextColor(rgb(skin().muted)) end
      b.label:SetPoint("RIGHT", b, "RIGHT", (b.badge:IsShown() or note) and -38 or -6, 0)
      b.label:SetText(open and ns.Tr(b.navName or "") or ""); b.label:SetShown(open)
      b.bar:ClearAllPoints(); b.bar:SetPoint("TOPLEFT", 0, 0); b.bar:SetPoint("BOTTOMLEFT", 0, 0); b.bar:SetWidth(3)
      -- Compteur et point de nouveauté au bout de la ligne ; menu replié : à son coin
      b.badge:ClearAllPoints()
      if open then b.badge:SetPoint("RIGHT", b, "RIGHT", -8, 0) else b.badge:SetPoint("CENTER", b.frame, "TOPRIGHT", 2, -3) end
      local dot = rawget(b, "newDot")
      if dot then
        dot:ClearAllPoints()
        if not open then dot:SetPoint("CENTER", b.frame, "TOPRIGHT", 0, -2)
        elseif b.badge:IsShown() then dot:SetPoint("RIGHT", b.badge, "LEFT", -6, 0) else dot:SetPoint("RIGHT", b, "RIGHT", -12, 0) end
      end
    elseif o.head and o.line and not open then
      -- (titre de groupe, menu replié : son trait)
      o.head:Hide(); o.line:ClearAllPoints(); o.line:SetSize(nw - 32, 1); o.line:SetPoint("TOPLEFT", 14, -(y + 5)); o.line:Show(); y = y + 13
    elseif o.head then
      if o.line then o.line:Hide() end
      -- (accueil, menu replié : l'espace seul)
      o.head:ClearAllPoints(); o.head:SetPoint("TOPLEFT", 18, -(y + 12)); o.head:SetWidth(nw - 30); o.head:SetWordWrap(false); o.head:SetShown(open); y = y + 30
    else
      o.sep:ClearAllPoints(); o.sep:SetSize(nw - 32, 1); o.sep:SetPoint("TOPLEFT", 14, -(y + 5)); o.sep:Show(); y = y + 13
    end
  end
  local t = HX.navToggle(bar)
  t:ClearAllPoints(); if open then t:SetPoint("BOTTOMRIGHT", -8, 8) else t:SetPoint("BOTTOM", 0, 8) end
  t:Show()
  if hub and bar == hub.topNav then HX.fitTabRow(hub) end
end

function ns._Version()
  return (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or (GetAddOnMetadata and GetAddOnMetadata(ADDON, "Version")) or ""
end
-- Guilde seulement : le logo et ton nom, en haut, ouvrent ta fiche
function ns._SheetButton(f, hd)
  local b = CreateFrame("Button", nil, hd)
  b:SetPoint("TOPLEFT"); b:SetPoint("BOTTOMLEFT"); b:SetWidth(HX.BRAND_W - 6)
  b.hover, b.on = false, false
  function b:Restyle() hd.tagline:SetTextColor(rgb((self.hover or self.on) and skin().text or skin().muted)) end
  function b:Update(shown)
    self.on = hub.page == "guild" and ns._GuildPageKey() == "g:me"
    self:SetShown(shown and true or false)
    if shown then self:Restyle() end
  end
  b:SetScript("OnClick", function() ns:ShowHub("g:me") end)
  b:SetScript("OnEnter", function(self)
    self.hover = true; self:Restyle()
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    local n = ns._GuildEntry("g:me")
    ns.TrAdd(GameTooltip, n[2], 1, 0.82, 0); ns.TrAdd(GameTooltip, n.desc, 1, 1, 1, true); GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self.hover = false; self:Restyle(); GameTooltip:Hide() end)
  -- La fenêtre se déplace en tirant le haut, ici aussi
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
  p:SetPoint("TOPLEFT", 8, -(TOPNAV_H + 1)); p:SetPoint("BOTTOMRIGHT", -8, 6)
  local st = CreateFrame("Frame", nil, p)
  st:SetPoint("TOPLEFT", 1, -1); st:SetPoint("TOPRIGHT", -1, -1); st:SetHeight(43)
  local w = CreateFrame("Frame", nil, p); w:SetPoint("TOPLEFT"); w:SetSize(10, 10)
  local d = { page = p, strip = st, well = w, stripOn = false, wellOn = false, k = 1 }
  d.card = box(f, "BACKGROUND", 9, p, 2)
  d.band = roundRect(f, "BACKGROUND", 4, 8, 0, { BOTTOMLEFT = true, BOTTOMRIGHT = true }, 0, 0, st)
  d.line = f:CreateTexture(nil, "BACKGROUND", nil, 5); d.line:SetTexture(WHITE); d.line:SetHeight(1)
  d.line:SetPoint("BOTTOMLEFT", st, "BOTTOMLEFT"); d.line:SetPoint("BOTTOMRIGHT", st, "BOTTOMRIGHT")
  d.split = f:CreateTexture(nil, "BACKGROUND", nil, 6); d.split:SetTexture(WHITE); d.split:SetWidth(1)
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
  d.split:SetVertexColor(rgb(s.border, 0.8 * k))
  if s.official then
    -- Thème « Officiel » : la page et sa colonne en zones intérieures du jeu, sans bande ni treillis
    d.card:Inset(true); d.wellBox:Inset(well and true or false)
    d.band:SetShown(false); d.line:SetShown(false); d.wellMotif:SetShown(false)
    if not well then d.wellBox.border:SetShown(false); d.wellBox.fill:SetShown(false) end
    return
  end
  d.card:Inset(false); d.wellBox:Inset(false)
  for _, x in ipairs({ { d.card.border, true, s.border }, { d.card.fill, true, t.card }, { d.band, false, t.strip },
                       { d.wellBox.border, well, s.border }, { d.wellBox.fill, well, t.well } }) do
    x[1]:SetShown(x[2] and true or false)
    if x[2] then x[1]:SetColor(rgb(x[3], k)) end
  end
  d.line:SetShown(false); d.line:SetVertexColor(rgb(s.border, k))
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
  local on
  if rawget(b, "part") then on = b.active else on = hub.page ~= "settings" and HX.leftKey(HX.curKey()) == b.key and not b.subOn end
  local s, t = skin(), ns._Tones()
  local lit = on or b.hover
  ns.Motion.Soft(b.bg, lit and true or false, rgb(on and s.hover or t.strip)); b.edge:SetShown(false)
  -- (21/12/2026 : ligne sobre ; trait bleu à gauche et fond clair pour la page ouverte, fond plus léger au survol, ni
  -- lueur ni cadre autour de l'icône)
  b.bar:SetVertexColor(rgb(HX.BLUE)); b.bar:SetShown(on)
  b.frame:SetVertexColor(0, 0, 0, 0)
  b.icon:SetAlpha(lit and 1 or 0.78)
  b.label:SetTextColor(rgb(lit and s.text or t.label))
  b.badge.box:SetColor(rgb(on and t.card or s.hover)); b.badge.text:SetTextColor(rgb(s.text))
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
-- (modèle : ses pièces d'armure se dessinent l'une sur l'autre et le laissaient bien plus visible que la page : un peu plus effacé)
local function alpha3D(obj, a)
  if obj.SetModelAlpha then pcall(obj.SetModelAlpha, obj, a ^ 1.5) elseif obj.SetAlpha then pcall(obj.SetAlpha, obj, a) end
end
-- obj : un personnage de scène (frame : sa scène) ou un cadre de modèle, suivi seulement s'il est dans la fenêtre ; renvoie obj
function ns.Fade3D(obj, frame)
  local top = _G.WFOHubFrame
  if type(obj) ~= "table" or not top then return obj end
  local p = frame or obj
  for _ = 1, 40 do
    if type(p) ~= "table" then break end
    if p == top then
      -- (personnage rechargé, un objet essayé par exemple : le jeu le remet plein)
      if not models3D[obj] and obj.SetModelAlpha and obj.HookScript then pcall(obj.HookScript, obj, "OnModelLoaded", function(self) alpha3D(self, top.moveA or 1) end) end
      models3D[obj] = true; alpha3D(obj, top.moveA or 1); return obj
    end
    local ok, up = pcall(p.GetParent, p)
    p = ok and up or nil
  end
  return obj
end
-- Ton personnage est-il déjà posé, tel quel, sur ce cadre ? Un objet ramassé redessine la page : reposer le personnage
-- relançait son animation (25/12/2026). Reposé si l'équipement, l'apparence ou « key » (taille, zoom) a changé, après un
-- écran de chargement, et à chaque réouverture.
do
  local lookGen, f = 0, CreateFrame("Frame")
  pcall(f.RegisterEvent, f, "PLAYER_ENTERING_WORLD")
  pcall(f.RegisterUnitEvent, f, "UNIT_MODEL_CHANGED", "player")
  f:SetScript("OnEvent", function() lookGen = lookGen + 1 end)
function ns._ModelSame(m, key)
  if not rawget(m, "sameHook") then m.sameHook = true; m:HookScript("OnHide", function(self) self.sameKey = false end) end
  local t = { key, lookGen }
  for slot = 1, 19 do
    local ok, l = pcall(GetInventoryItemLink, "player", slot)
    t[#t + 1] = ok and ns.isStr(l) and l or "-"
  end
  local k = table.concat(t, "|")
  if m.sameKey == k then return true end
  m.sameKey = m:IsVisible() and k or false
  return false
end
end
local function fade3D(a) for obj in pairs(models3D) do alpha3D(obj, a) end end
-- Décor derrière un personnage (22/12/2026, « l'opacité ne fonctionne pas bien sur la partie avec le personnage ») : fond,
-- image, ombre et dégradé l'un sur l'autre restaient presque pleins ; ils s'effacent ensemble, comme les fonds de la page
function HX.fadeBack(k) for _, t in ipairs(HX.backs or {}) do t:SetAlpha(k) end end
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
  m.again, m.odd = 0, false
  local function step(self, elapsed)
    local want, cur = moveAlpha(f), f.moveA or 1
    local d = (tonumber(elapsed) or 0) * FADE_SPEED
    if cur < want then cur = math.min(want, cur + d) elseif cur > want then cur = math.max(want, cur - d) end
    if cur ~= f.moveA then
      f.moveA = cur; f:SetAlpha(cur); fade3D(cur)
      f.decor.k = math.max(0, (cur - MOVE_ALPHA) / (1 - MOVE_ALPHA))
      HX.fadeBack(f.decor.k)
      if hub then ns._PaintDecor() end
    end
    -- (le jeu remet un personnage plein quand il recharge son modèle, une pièce changée par exemple, sans toujours le dire :
    -- capture du 22/12/2026 ; tant que la fenêtre est pâle, sa transparence est redonnée dix fois par seconde, d'un cheveu
    -- différente à chaque fois pour que le jeu ne l'ignore pas)
    self.again = self.again + (tonumber(elapsed) or 0)
    if cur < 1 and self.again >= 0.1 then self.again, self.odd = 0, not self.odd; fade3D(cur - (self.odd and 0.002 or 0)) end
    if cur == want and not moving() then fade3D(cur); self:SetScript("OnUpdate", nil) end
  end
  m:SetScript("OnEvent", function(self) self:SetScript("OnUpdate", step) end)
  m:RegisterEvent("PLAYER_STARTED_MOVING"); m:RegisterEvent("PLAYER_STOPPED_MOVING")
  -- (ouverture en fondu, personnages 3D compris : le même fondu que celui du déplacement)
  f:HookScript("OnShow", function()
    if ns.Motion.On() then f.moveA = 0.25; f:SetAlpha(0.25); fade3D(0.25) end
    m:SetScript("OnUpdate", step)
  end)
  f.RefreshAlpha = function() m:SetScript("OnUpdate", step) end
  f:HookScript("OnHide", function() f.moveA = 1; if f.decor then f.decor.k = 1 end; f:SetAlpha(1); fade3D(1); HX.fadeBack(1); m:SetScript("OnUpdate", nil) end)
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
    ns._HubHidden()
    if slotMenu then slotMenu:Hide() end
    if ns._CloseChoiceMenu then ns._CloseChoiceMenu() end
    if ns._specMenu then ns._specMenu:Hide() end
  end)
  -- Champs lus avant d'être remplis (false plutôt que nil)
  f.selKey, f.selData, f.detailOn, f.detailEmpty, f.thumb = false, false, false, false, false
  f.detailShown = false
  f.moving = false -- (déplacée dès l'appui : Réglages › Fenêtres FORGEVER)
  f.attView, f.attAsked = "tree", false -- étapes, reste à faire, personnages, groupe
  f.attKey, f.attFold = false, { hidden = true } -- accès aux raids : celui qu'on regarde, groupes repliés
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
  f.homeView, f.homeHere = false, false -- accueil (HubAccueil.lua)
  f.planTab = false -- Équipement : onglet de la moitié droite (HubPlan.lua)
  f.glideOn, f.glideT, f.glideX, f.glideW, f.shownKey = false, false, false, false, false -- (mouvements : trait des onglets, page montrée)
  f.subject, f.tabButtons, f.tabRow, f.prevPage, f.addTab = false, {}, {}, false, false -- menu : sujet ouvert, onglets du haut ; page d'avant les Réglages
  f.craftViews, f.bankGrids = {}, {} -- page Métiers et quadrillage de banque : un cadre par côté de la fenêtre
  f.toolFirst, f.titleX = false, 0 -- premier bouton à gauche du titre (« ← Retour »), place de l'icône du titre
  f.gAllLevels, f.gEvView, f.gCraftView, f.gGearAll, f.gRecipes, f.gOpenT, f.gSpecAll, f.gRole = false, false, false, false, false, {}, false, false
  f.gResAll, f.gResView, f.gResId = false, false, false
  f.crateView, f.writMine = false, false
  f.instView, f.instOff, f.bossOff, f.lootOff, f._portraitRedraw, f.instQuest = false, 0, 0, 0, false, false
  f.instSort, f.instFold, f.instOrder = false, false, false
  f.topSpec, f.topClass, f.profOther, f.gGearAll, f.realAll = false, false, false, false, false
  f.ahWallet = false
  f.ahVendor, f.ahTrend, f.board, f.ahSlot, f.ahType, f.bankGrid, f.gbTab, f.gbWho = false, false, false, false, false, false, 1, false
  -- Sacs et banque : vue (personnages, banque en quadrillage ou en liste, historique), personnage et onglet de sa banque
  f.bagView, f.pbWho, f.pbTab, f.bankGridSrc, f.typeGrid = false, false, 1, false, false
  f.talBuild = false
  f.trainerAt, f.trainerN, f.pageCounts = false, 0, false -- compteurs du menu (sorts à apprendre gardés 5 s)
  f.auditToken, f.shots, f.lastShot, f.lastShotT = 0, 0, false, 0
  f.gFilter, f.gSort, f.gMember, f.gMaxOnly = false, "ilvl", false, false -- guilde : filtre, tri, fiche ouverte
  shadow(f)
  f.frameBox = box(f, "BACKGROUND", 10)
  ns._BuildDecor(f)

  -- Ligne du haut : logo, nom, spé, puis recherche, roue et croix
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
  -- À droite du logo, les onglets ; la fenêtre se déplace en la tirant aussi
  local strip = CreateFrame("Frame", nil, f)
  strip:SetPoint("TOPLEFT", hd, "TOPLEFT", HX.BRAND_W, 0); strip:SetPoint("BOTTOMRIGHT", hd, "BOTTOMRIGHT", -86, 0)
  strip:EnableMouse(true); strip:RegisterForDrag("LeftButton")
  for _, e in ipairs({ "OnDragStart", "OnDragStop", "OnMouseDown", "OnMouseUp" }) do strip:SetScript(e, hd:GetScript(e)) end
  f.strip = strip
  -- (peint sur la fenêtre, sous le menu)
  hd.art = f:CreateTexture(nil, "BACKGROUND", nil, 3); hd.art:SetTexture(MEDIA .. "stars")
  hd.side = f:CreateTexture(nil, "BACKGROUND", nil, 3); hd.side:SetTexture(MEDIA .. "stars")
  hd.logo = hd:CreateTexture(nil, "ARTWORK", nil, 2); hd.logo:SetTexture(MEDIA .. "logo_big"); hd.logo:SetSize(38, 38); hd.logo:SetPoint("LEFT", 10, 0)
  -- Au survol du logo : la version et le créateur
  hd.who = CreateFrame("Frame", nil, hd); hd.who:SetAllPoints(hd.logo); hd.who:EnableMouse(true)
  hd.who:SetScript("OnEnter", function(o)
    GameTooltip:SetOwner(o, "ANCHOR_BOTTOM"); ns.TrAdd(GameTooltip, "FORGEVER " .. ns._Version(), 1, 0.82, 0)
    ns.TrAdd(GameTooltip, ns.AuthorText(), 1, 1, 1); GameTooltip:Show()
  end)
  hd.who:SetScript("OnLeave", function() GameTooltip:Hide() end)
  for _, e in ipairs({ "OnDragStart", "OnDragStop", "OnMouseDown", "OnMouseUp" }) do hd.who:SetScript(e, hd:GetScript(e)) end
  hd.who:RegisterForDrag("LeftButton")
  hd.brand = text(hd, "GameFontNormal", 17, "bold"); hd.brand:SetPoint("LEFT", 56, 0); hd.brand:SetText("FORGEVER")
  hd.low = CreateFrame("Frame", nil, hd); hd.low:SetPoint("TOPLEFT", 55, -29); hd.low:SetSize(HX.BRAND_W - 62, 18)
  -- (sans pages de personnage : ton nom à la place de la spé)
  hd.tagline = text(hd.low, "GameFontHighlightSmall", 11); hd.tagline:SetPoint("LEFT", 1, 0); hd.tagline:SetPoint("RIGHT"); hd.tagline:SetJustifyH("LEFT"); hd.tagline:SetWordWrap(false)
  f.title, f.subtitle = hd.brand, hd.tagline
  ns._SheetButton(f, hd)
  -- Version et taille de la fenêtre : page Réglages seulement, en bas de la liste
  local sz = CreateFrame("Frame", nil, f); sz:SetSize(HX.NAV_OPEN - 24, 50); sz:Hide()
  f.sizeBar = sz
  -- Numéro de version : clic, les nouveautés de cette version (WhatsNew.lua)
  f.version = text(sz, "GameFontHighlightSmall", 11); f.version:SetPoint("TOPLEFT", 0, -2)
  f.version:SetText("Version " .. ns._Version())
  f.versionButton = CreateFrame("Button", nil, sz); f.versionButton:SetAllPoints(f.version)
  f.versionButton:SetScript("OnClick", function() if ns.ShowUpdateNotes then ns:ShowUpdateNotes() end end)
  f.versionButton:SetScript("OnEnter", function(b)
    f.version:SetTextColor(rgb(accent()))
    GameTooltip:SetOwner(b, "ANCHOR_BOTTOM"); ns.TrAdd(GameTooltip, "Nouveautés de cette version"); GameTooltip:Show()
  end)
  f.versionButton:SetScript("OnLeave", function() f.version:SetTextColor(rgb(skin().muted)); GameTooltip:Hide() end)
  -- Spé du personnage, à droite du nom de l'addon : clic → menu des spés (« Automatique » en tête)
  local sp = CreateFrame("Button", nil, hd.low)
  sp:SetSize(120, 18); sp:SetPoint("LEFT")
  sp.box = box(sp, "BACKGROUND", 6)
  sp.text = text(sp, "GameFontHighlightSmall", 12, "medium"); sp.text:SetPoint("LEFT", 1, 0); sp.text:SetWordWrap(false); sp.text:SetJustifyH("LEFT")
  sp.arrow = text(sp, "GameFontHighlightSmall", 7); sp.arrow:SetPoint("RIGHT", -3, 0); sp.arrow:SetText("▼")
  function sp:Restyle()
    local s = skin()
    self.box:SetShown(false)
    self.text:SetTextColor(rgb(self.hover and s.text or accent()))
    self.arrow:SetTextColor(rgb(self.hover and s.text or s.muted))
  end
  function sp:Update(st)
    self.st, self.auto = st, st.auto
    self.text:SetText(st.short)
    -- (automatique ou choisie : dit par l'infobulle ; nom trop long : coupé)
    local w = self.text.GetUnboundedStringWidth and self.text:GetUnboundedStringWidth()
    w = math.min(ns.isNum(w) and w or 95, HX.BRAND_W - 82)
    self.text:SetWidth(math.ceil(w) + 1); self:SetWidth(math.ceil(w) + 18)
    self:Restyle()
  end
  -- (la même infobulle sert à la ligne de spé de la page Équipement)
  function sp.Tip(owner, st)
    if not st then return end
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMLEFT")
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
  end
  sp:SetScript("OnEnter", function(self) self.hover = true; self:Restyle(); sp.Tip(self, self.st) end)
  sp:SetScript("OnLeave", function(self) self.hover = false; self:Restyle(); GameTooltip:Hide() end)
  sp:SetScript("OnClick", function(self) ns:OpenSpecMenu(self) end)
  hd.spec, f.specButton = sp, sp

  -- Boutons de droite : taille, fermer (le thème est dans les réglages)
  -- Jamais plus grand que l'écran (sinon le bas ou le côté de la fenêtre sort de l'écran)
  local function fit(v)
    local maxS = 1.5 * HX.SCALE
    local uh = UIParent and UIParent.GetHeight and UIParent:GetHeight()
    local uw = UIParent and UIParent.GetWidth and UIParent:GetWidth()
    -- (hauteur choisie à la souris : c'est elle qui cède, jusqu'à sa plus petite)
    if ns.isNum(uh) and uh > 0 then maxS = math.min(maxS, (uh - 20) / (ns.db.hubHeight and HX.MIN_H or HX.BASE_H)) end
    if ns.isNum(uw) and uw > 0 then maxS = math.min(maxS, (uw - 20) / (W + HX.navW())) end
    return math.max(0.54, math.min(maxS, v))
  end
  f.fitScale = fit
  local function setScale(v)
    ns.db.hubScale = fit(v)
    f:SetScale(ns.db.hubScale)
    if ns.db.hubHeight then HX.applyH(f, HX.fitH(ns.db.hubHeight, ns.db.hubScale)); if hub and hub:IsShown() then ns:ShowHub() end end
    f.scaleText:SetText(HX.pct(ns.db.hubScale))
  end
  local close = makeButton(hd, "×", 30, 30, function() f:Hide() end, "ghost"); close:SetPoint("RIGHT", -7, 0)
  f.closeX = close
  setFont(close.text, "regular", 20); allTexts[close.text] = { "regular", 20 }; close.tip = "Fermer (Échap)"
  local plus = makeButton(sz, "+", 28, 28, function() setScale((ns.db.hubScale or HX.SCALE) + 0.05 * HX.SCALE) end, "ghost"); plus:SetPoint("BOTTOMRIGHT", 0, 0)
  plus.tip = "Agrandir la fenêtre"
  f.scaleText = text(sz, "GameFontHighlightSmall", 11, "medium"); f.scaleText:SetWidth(42); f.scaleText:SetJustifyH("CENTER")
  f.scaleText:SetPoint("RIGHT", plus, "LEFT", 0, 0)
  -- Clic sur le pourcentage : retour à 100 %
  local reset = CreateFrame("Button", nil, sz)
  reset:SetAllPoints(f.scaleText)
  reset:SetScript("OnClick", function() setScale(HX.SCALE) end)
  reset:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); ns.TrAdd(GameTooltip, "Clic : revenir à 100 %", 1, 1, 1); GameTooltip:Show() end)
  reset:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local minus = makeButton(sz, "−", 28, 28, function() setScale((ns.db.hubScale or HX.SCALE) - 0.05 * HX.SCALE) end, "ghost"); minus:SetPoint("RIGHT", f.scaleText, "LEFT", 0, 0)
  minus.tip = "Réduire la fenêtre"
  -- Roue : les réglages de la page ouverte s'il y en a, sinon le début (« réglages peu visibles », 19/12/2026) ; déjà dans
  -- les Réglages : retour à la page d'avant
  local gear = makeButton(hd, "", 30, 30, function()
    if hub.page == "settings" then ns:ShowHub(hub.prevPage or "home"); return end
    local k = ns.PageSettingsKey()
    if k then ns:ShowSettings(k) else ns:ShowHub("settings") end
  end, "tab")
  gear:SetPoint("RIGHT", close, "LEFT", -4, 0)
  gear.ic = gear:CreateTexture(nil, "ARTWORK"); gear.ic:SetSize(20, 20); gear.ic:SetPoint("CENTER"); gear.ic:SetTexture("Interface\\Icons\\INV_Misc_Gear_01"); gear.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  gear.tip = function(tip)
    if hub.page == "settings" then ns.TrAdd(tip, "Revenir à la page d'avant", 1, 0.82, 0); return end
    ns.TrAdd(tip, "Réglages", 1, 0.82, 0)
    if ns.PageSettingsKey() then ns.TrAdd(tip, "Ouverts sur ceux de cette page.", 1, 1, 1, true) end
  end
  f.gearButton = gear
  f.headerButtons = { close, plus, minus, gear }
  f.sizeLabel = text(sz, "GameFontHighlightSmall", 11); f.sizeLabel:SetPoint("BOTTOMLEFT", 0, 7); f.sizeLabel:SetText("Taille")

  -- Recherche (objets du jeu, réglages, recettes de la guilde)
  local sb = CreateFrame("EditBox", "WFOHubSearch", hd)
  sb:SetSize(196, 32)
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

  -- Liste de gauche, sous les onglets (sa place : HX.placeNav)
  local top = CreateFrame("Frame", nil, f)
  top:SetPoint("TOPLEFT", 1, -TOPNAV_H - 1); top:SetSize(HX.NAV_OPEN, H - TOPNAV_H)
  top.motif = ns._Motif(top, "BACKGROUND", 0); top.motif:SetAllPoints(top); top.motif:Tile(W - 2, TOPNAV_H)
  top.buttons, top.seps, top.row, top.kids = {}, {}, {}, {}
  f.topNav = top
  top.find = CreateFrame("Frame", nil, top); top.find:SetPoint("TOPLEFT", 9, -10); top.find:SetPoint("TOPRIGHT", -9, -10); top.find:SetHeight(32)
  sb:SetParent(top.find); sb:SetAllPoints(top.find); sb.slot = false; sb:SetTextInsets(28, 24, 0, 0)
  sz:SetParent(top); sz:SetPoint("BOTTOMLEFT", 14, 36)
  buildNav(f)

  -- Contenu : titre et ses boutons, sous-titre, liste
  local body = CreateFrame("Frame", nil, f)
  body:SetPoint("TOPLEFT", PAD, -(TOPNAV_H + 9)); body:SetPoint("BOTTOMRIGHT", -PAD, 17)
  f.body = body
  HX.placeNav(f)
  f.pageTitle = text(body, "GameFontNormalLarge", 24, "bold"); f.pageTitle:SetPoint("TOPLEFT", 2, -2) -- (Battle.net : grand titre)
  f.pageSub = text(body, "GameFontHighlightSmall", 12); f.pageSub:SetPoint("TOPLEFT", 2, -41); f.pageSub:SetPoint("RIGHT", body, "RIGHT", 0, 0)
  f.pageSub:SetWordWrap(false)
  f.pageTitle:SetWordWrap(false); f.pageTitle:SetWidth(BODY_W)
  -- Boutons de la page : sur la ligne du titre, à droite (fitToolbar)
  f.toolbar = CreateFrame("Frame", nil, body)
  f.toolbar:SetPoint("TOPLEFT", 0, 0); f.toolbar:SetPoint("TOPRIGHT", 0, 0); f.toolbar:SetHeight(30)
  f.toolButtons = {}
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
  f.scrollFade = HX.scrollFade(sf)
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
    ns.db.hubPos, ns.db.hubScale, ns.db.hubHeight = nil, nil, nil
    f:ClearAllPoints(); f:SetPoint("CENTER")
    HX.applyH(f, HX.BASE_H)
    local s = fit(HX.SCALE)
    f:SetScale(s); f.scaleText:SetText(HX.pct(s))
    if f:IsShown() then ns:ShowHub() end
    ns.Notice("Fenêtre remise au centre, à sa taille d'origine.")
  end
  -- (petit écran : la fenêtre est réduite pour tenir, sans changer le réglage enregistré)
  local sc = fit(ns.db.hubScale or HX.SCALE)
  f:SetScale(sc)
  f.scaleText:SetText(HX.pct(sc))
  if ns.db.hubHeight then HX.applyH(f, HX.fitH(ns.db.hubHeight, sc)) end
  HX.sizers(f)
  -- (29/12/2026, « certains cadres étaient coupés » chez un ami en diffusion) La taille n'était ajustée à l'écran qu'à la
  -- première ouverture : résolution, mode fenêtré ou échelle de l'interface changés ensuite, la fenêtre dépassait. Elle
  -- se refait à chaque ouverture et à chaque changement d'écran, sans toucher au réglage enregistré.
  local function refit()
    local s = fit(ns.db.hubScale or HX.SCALE)
    local changed = math.abs(s - (tonumber(f:GetScale()) or 1)) > 0.001
    if changed then f:SetScale(s); f.scaleText:SetText(HX.pct(s)) end
    if ns.db.hubHeight then
      local h = math.floor(HX.fitH(ns.db.hubHeight, s) + 0.5)
      if h ~= H then HX.applyH(f, h); changed = true end
    end
    return changed
  end
  ns._HubRefit = refit
  f:HookScript("OnShow", refit)
  local scr = CreateFrame("Frame")
  for _, e in ipairs({ "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED" }) do pcall(scr.RegisterEvent, scr, e) end
  scr:SetScript("OnEvent", function() if refit() and f:IsShown() then ns:ShowHub() end end)
  return f
end

---------------------------------------------------------------------------
-- Couleurs du thème sur toute la fenêtre
---------------------------------------------------------------------------
-- Haut de la fenêtre : FORGEVER et son logo, les mêmes sur toutes les pages
function ns._UpdateBrand()
  local hd, O = hub and hub.header, ns._Off
  if not hd then return end
  hd.brand:SetText("FORGEVER")
  if O.title then O.title:SetText("FORGEVER") end
  hd.logo:SetShown(not O.on) -- (thème « Officiel » : dans le portrait rond du jeu)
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
  for _, x in ipairs({ hd.art, hd.side }) do x:SetVertexColor(s.art[1], s.art[2], s.art[3], s.artA * 0.6); x:SetShown(not off and x ~= hd.side) end -- (derrière les noms du menu : adouci)
  ns._UpdateBrand()
  hd.brand:SetTextColor(rgb(a)); hd.tagline:SetTextColor(rgb(s.muted)); hub.version:SetTextColor(rgb(s.muted))
  hd.spec:Restyle()
  for _, b in ipairs(hub.headerButtons) do b:Restyle() end
  hub.scaleText:SetTextColor(rgb(s.text)); hub.sizeLabel:SetTextColor(rgb(s.muted))
  styleSearch(hub.searchBox)
  hub.searchBox.clear:Restyle()
  hub.topNav.motif:SetVertexColor(a[1], a[2], a[3], 0.07)
  hub.topNav.motif:SetShown(false)
  for _, l in ipairs(hub.topNav.seps) do l:SetVertexColor(rgb(s.border, 0.7)) end
  for _, b in ipairs(hub.tabRow) do b:Restyle() end
  for _, b in pairs(hub.navButtons) do ns.StyleNavButton(b) end
  hub.pageTitle:SetTextColor(rgb(s.title or s.text)); hub.pageSub:SetTextColor(rgb(s.muted))
  for _, b in pairs(hub.toolButtons) do b:Restyle() end
  for _, c in ipairs(hub.cards) do c.box:Inset(off); c.box:SetColors(ns._Tones().well, s.border) end
  local p = hub.detail
  p.box:Inset(off)
  p.box:SetColors(s.panel, s.border)
  p.art:SetVertexColor(s.art[1], s.art[2], s.art[3], s.artA * 0.8)
  p.artFade:SetVertexColor(rgb(s.panel))
  p.primary:Restyle(); p.secondary:Restyle(); p.third:Restyle(); p.track:Restyle()
  if hub.thumb then if s.flat then hub.thumb:SetVertexColor(rgb(s.muted, 0.45)) else hub.thumb:SetVertexColor(a[1], a[2], a[3], 0.55) end end
  for _, fr in ipairs(HX.fades or {}) do fr.sync() end -- (le fondu des listes prend la couleur du thème)
  hub.free:SetTextColor(rgb(s.text))
end

-- Améliorations en vente (pastille « Hôtel des ventes ») : compte gardé tant que l'équipement, la spé, les poids (valGen)
-- et les prix (scan, guilde) n'ont pas bougé, 5 min au plus (prix de guilde périmé). Un gros relevé se
-- calcule un peu à chaque image (ns:AHUpgrades, soon) : le dernier compte reste affiché en attendant.
local ahBadge = { n = 0 }
local function ahBadgeCount()
  local d = ns:AHData()
  if ns:IsScanning() then return ahBadge.data == d and ahBadge.n or 0 end -- prix vidés pendant le scan : dernier compte
  local now, gen, t, sync = (GetTime and GetTime()) or 0, ns.valGen, d.t or 0, d.ahSyncT or 0
  if not (ahBadge.data == d and ahBadge.gen == gen and ahBadge.t == t and ahBadge.sync == sync
    and now >= ahBadge.at and now - ahBadge.at < 300) then
    local ok, ah, _, busy = pcall(ns.AHUpgrades, ns, { soon = true, count = true })
    if not (ok and busy) then ahBadge.data, ahBadge.gen, ahBadge.t, ahBadge.sync, ahBadge.at = d, gen, t, sync, now end
    if not ok then ahBadge.n = 0 elseif ns.isNum(ah) and (ah > 0 or not busy) then ahBadge.n = ah end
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
    local c = counts[key]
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
  if hub.page == "ah" then ns:RefreshHubSoon("ah") elseif hub.page == "gear" and hub.planTab == "ah" and ns._PlanList then ns._PlanList() else pcall(updateBadges) end
end

-- Place du titre et du sous-titre, bande claire derrière le titre. Accueil de la guilde : pas de titre ; dans la bande, le
-- message du jour (pas de message : pas de bande).
local function placeHead()
  local home = hub.page == "home" or (hub.page == "guild" and ns._GuildPageKey() == "g:overview" and ns.GuildKey() ~= nil)
  local msg = home and hub.pageSub:GetText() or ""
  hub.pageTitle:SetShown(not home); hub.pageSub:SetShown(not home or msg ~= "")
  hub.pageSub:ClearAllPoints(); hub.pageSub:SetPoint("TOPLEFT", home and 4 or hub.subX or 2, home and -8 or -41); hub.pageSub:SetPoint("RIGHT", hub.body, "RIGHT", 0, 0)
  -- (message du jour de la guilde : il s'arrête avant « Voir », le premier bouton de la page)
  local first = hub.toolButtons and hub.toolButtons[0]
  if home and hub.page == "guild" and first and first:IsShown() then hub.pageSub:SetPoint("RIGHT", first, "LEFT", -14, 0) end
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
HX.resetScroll = resetScroll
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
  if i <= 1 then b:SetPoint("LEFT", 0, 0) -- (n° 0 : le choix « Voir », HX.putViews)
  else
    local prevB = toolSlot(i - 1)
    b:SetPoint("LEFT", prevB, "RIGHT", (b.style ~= prevB.style) and 14 or (b.style == "tab" and 2 or 6), 0)
  end
  b:SetActive(active and true or false)
  b:Show()
  return b
end

ns._ToolButton = toolButton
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
  b.segArgs = { i, label, choices, cur, onPick }
  b:SetWidth(b.segW)
  return b
end
-- Choix dans une liste déroulante : « Trier : iLvl ▾ ». choices : { { valeur, nom }, … } ; cur : celle en cours
function ns._ToolChoice(i, label, choices, cur, onPick)
  if #choices >= 2 and #choices <= HX.SEG_MAX then return HX.segChoice(i, label, choices, cur, onPick) end
  return HX.listChoice(i, label, choices, cur, onPick)
end
function HX.listChoice(i, label, choices, cur, onPick)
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
    b:SetHeight(36); b:EnableMouse(true)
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
  -- (à gauche des boutons de la page, s'il y en a)
  local tw = 0
  for _, x in ipairs(hub.toolButtons) do if x:IsShown() then local w = rawget(x, "segW") or x:GetWidth(); tw = tw + (ns.isNum(w) and w or 100) + 12 end end
  b:ClearAllPoints(); b:SetPoint("TOPRIGHT", hub.body, "TOPRIGHT", -tw, 4)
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
function HX.titleFits(shown, x0)
  local w = 0
  for i, b in ipairs(shown) do
    local tw = rawget(b, "segW") or b.text:GetStringWidth()
    w = w + (ns.isNum(tw) and tw or 60) + (rawget(b, "segW") and 0 or 28 + b.arrowW) + (i > 1 and 12 or 0)
  end
  local t = hub.pageTitle.GetUnboundedStringWidth and hub.pageTitle:GetUnboundedStringWidth() or hub.pageTitle:GetStringWidth()
  return x0 + (ns.isNum(t) and t or 160) + 64 + w <= BODY_W
end
-- Titre et boutons ne tiennent pas ensemble : le choix le plus large passe en liste déroulante, puis le suivant, jusqu'à ce
-- que le titre ait sa place (vu le 23/12/2026 : quatre pages sans titre, un bouton coupé au bord)
function HX.shrinkChoices(shown, x0)
  while not HX.titleFits(shown, x0) do
    local big
    for _, b in ipairs(shown) do local w = rawget(b, "segW"); if w and rawget(b, "segArgs") and (not big or w > big.segW) then big = b end end
    if not big then return end
    local a, tip = big.segArgs, big.tip
    HX.listChoice(a[1], a[2], a[3], a[4], a[5]).tip = tip
  end
end
local function fitToolbar()
  local shown = {}
  if hub.toolButtons[0] and hub.toolButtons[0]:IsShown() then shown[1] = hub.toolButtons[0] end
  for _, b in ipairs(hub.toolButtons) do
    if b:IsShown() then shown[#shown + 1] = b end
    if b.text.SetScale then b.text:SetScale(1) end
  end
  local function num(v, d) return (ns.isNum(v) and v > 0) and v or d end
  local tt, tb, x0 = hub.pageTitle, hub.toolbar, hub.titleX or 0
  local y = -2
  if x0 == 0 then x0 = 2 end
  -- (la ligne allumée à gauche dit déjà la page : si le titre et les boutons ne tiennent pas ensemble, le titre s'efface)
  tt:SetAlpha(1)
  if not hub.toolFirst and hub.page ~= "settings" and #shown > 0 then HX.shrinkChoices(shown, x0) end
  local byTabs = not hub.toolFirst and hub.page ~= "settings" and #shown > 0 and not HX.titleFits(shown, x0)
  tt:SetShown(not byTabs and tt:IsShown())
  if hub.toolFirst and shown[1] then
    local b = table.remove(shown, 1)
    b:ClearAllPoints(); b:SetPoint("LEFT", tb, "LEFT", 0, 0)
    x0 = num(b:GetWidth(), 90) + 14
  end
  tt:ClearAllPoints(); tt:SetPoint("TOPLEFT", x0, y)
  -- (capture du 29/12/2026, membres de la guilde : « … Gestion Montrer Tous … », deux groupes de choix collés ; un vrai
  -- écart entre deux groupes à libellé)
  local function gapOf(a, b)
    if rawget(a, "segW") and rawget(b, "segW") then return 28 end
    return (b.style ~= a.style) and 12 or (b.style == "tab" and 2 or 6)
  end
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
  local avail = BODY_W - x0 - (byTabs and 0 or math.min(320, num(tt.GetUnboundedStringWidth and tt:GetUnboundedStringWidth(), num(tt:GetStringWidth(), 160)))) - (HX.starOn and 50 or 24)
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
  tt:SetWidth(math.max(140, BODY_W - x0 - w - (w > 0 and 16 or 0)))
end
-- Réglages qui vont avec la page ouverte : un sujet des Réglages, ou une option (affichée encadrée)
HX.pageSettings = { home = "general", gear = "equip", sets = "equip", enchants = "equip", transmog = "equip", upgrades = "equip", wish = "equip", upcoming = "equip",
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
      r:SetHeight(L.h[i] - (L.w[i] and ns._CELL_GAP or 2))
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", L.x[i] or right and L.w1 + L.gap or 0, -L.y[i] - (L.w[i] and 4 or 0))
      if d.late then d.late(d); d.late = nil end -- (textes longs à préparer : seulement pour les lignes montrées)
      if L.w[i] then r:SetWidth(L.w[i]) elseif L.two and not right then r:SetWidth(L.w1) else r:SetPoint("RIGHT", hub.content, "RIGHT", right and -10 or 0, 0) end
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
  local y1, y2 = list[1] and not list[1].header and not list[1].cell and not two and 8 or 0, 0 -- (sans titre : la première ligne respire sous le texte de la page)
  hub.selData = false
  local L = { two = two, w1 = w1, gap = GAP, y = {}, h = {}, row = {}, x = {}, w = {} }
  local at = 0 -- (cartes déjà posées sur la rangée en cours : HubScenes.lua)
  for i, d in ipairs(list) do
    local h = d.header and HEAD_ROW_H or ROW_H
    local right = d.col == 2
    if d.cell then
      h = (d.cellH or 78) + ns._CELL_GAP
      local cw = math.floor((width - 6 - ns._CELL_GAP * (d.cell - 1)) / d.cell)
      L.x[i], L.w[i] = at * (cw + ns._CELL_GAP), cw
      at = (at + 1) % d.cell
      local after = list[i + 1]
      -- (rangée pas finie : la suivante se pose à côté)
      if not (after and after.cell == d.cell) then at = 0 end
    else at = 0 end
    L[i], L.y[i], L.h[i] = d, right and y2 or y1, h
    if hub.selKey and not d.header and rowKey(d) == hub.selKey then hub.selData = d end
    if right then y2 = y2 + h elseif at == 0 then y1 = y1 + h end
  end
  ns._FreeEmpty(#list == 0 and emptyText)
  if #list == 0 and emptyText then hub.free:SetText(emptyText); hub.free:SetTextColor(rgb(skin().muted)); HX.emptyAct(emptyText) end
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
-- Liste vide : un bouton sous le message mène à ce qu'on peut faire (22/12/2026). { début du message, nom du bouton, page
-- à ouvrir ou fonction }
HX.EMPTY = {
  { "Rien ne t'améliore pour l'instant", "Voir ce qui arrive", "upcoming" },
  { "Rien d'annoncé qui t'améliore", "Voir les améliorations d'aujourd'hui", "upgrades" },
  { "Ta liste est vide", "Voir mes améliorations", "upgrades" },
  { "Aucune recette lue pour ce métier", "Trouver un maître", "masters" },
  { "Tu connais déjà toutes les recettes", "Voir les maîtres", "masters" },
  { "Rien à apprendre chez ton maître", "Voir mes talents", "talents" },
  { "Aucun objet ne correspond à", "Effacer la recherche", function() hub.searchBox:SetText(""); hub.query = nil; ns:ShowHub("lookup") end },
  { "Rien ici n'améliore ta spé", "Voir tout le butin", function() hub.instMine = false; ns:ShowHub("instances") end },
  { "Aucune amélioration en vente", "Voir où les trouver", "upgrades" },
  { "Aucun ensemble commencé", "Voir tous les ensembles", function() ns._SetsAll() end },
  { "Aucune instance à ton niveau", "Voir toutes les instances", function() hub.instFilter = "all"; ns:ShowHub("instances") end },
}
function HX.emptyAct(msg)
  for _, e in ipairs(HX.EMPTY) do
    if msg:sub(1, #e[1]) == e[1] and (type(e[3]) == "function" or ns.PageOn(e[3])) then
      local b = HX.emptyBtn
      if not b then b = makeButton(hub.content, "", 180, 30, nil, "secondary"); HX.emptyBtn = b end
      b:SetLabel(e[2])
      local tw = b.text:GetStringWidth()
      b:SetWidth(math.max(160, math.ceil(ns.isNum(tw) and tw or 140) + 36))
      b:ClearAllPoints(); b:SetPoint("TOP", hub.free, "BOTTOM", 0, -16)
      b:SetScript("OnClick", function() if type(e[3]) == "function" then HX.resetScroll(); e[3]() else ns:ShowHub(e[3]) end end)
      b:Restyle(); b:Show()
      return
    end
  end
end
function ns._FreeEmpty(empty)
  if HX.emptyBtn then HX.emptyBtn:Hide() end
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
showTiles = function(tiles, top, left, right) -- (left, right : la place laissée de chaque côté)
  local s, a = skin(), accent()
  local x0 = left or 0
  local cw = (BODY_W - x0 - (right or 0) - 36) / 4
  for i, c in ipairs(hub.cards) do
    local t = tiles[i]
    if t then
      c:ClearAllPoints()
      c:SetSize(cw, 76)
      c:SetPoint("TOPLEFT", hub.body, "TOPLEFT", x0 + (i - 1) * (cw + 12), top or LIST_TOP)
      c.value:SetText(""); c.value:SetText(t[1]); c.value:SetTextColor(rgb(t[5] or s.text))
      c.label:SetText(t[2]); c.label:SetTextColor(rgb(s.muted))
      c.icon:SetTexture(t[3]); c.iconBorder:SetVertexColor(rgb(s.border)); c.glow:SetVertexColor(a[1], a[2], a[3], 0.16)
      c.glow:SetShown(not s.flat) -- (Battle.net : carte plate)
      if s.flat then c.box:SetColors(s.panel, nil) else c.box:SetColors(ns._Tones().well, s.border) end
      if t[4] then
        ns.Motion.Width(c.bar, math.max(2, math.min(1, t[4] / 100) * (cw - 16)))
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
        tips[#tips + 1] = c.label .. " : " .. (ok and "|cff59ff70prêt|r" or ("prêt le " .. ns.Date("%d/%m à %H:%M", e)))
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
        ns.TrAdd(GameTooltip, ns.DAYS[dIdx] .. " " .. ns.Date("%d/%m", ns.WeekStart(hub.availWeek or 0) + (dIdx - 1) * 86400) .. " · " .. slot .. " (" .. ns.SLOT_HOURS[sIdx] .. ")")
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
    hub.grid.heads[dIdx]:SetText((past and "|cff6f6f6f" or (date("%Y-%m-%d", dt) == today and "|cffffd100" or "")) .. ns.DAYS[dIdx] .. " " .. ns.Date("%d/%m", dt) .. ((past or date("%Y-%m-%d", dt) == today) and "|r" or ""))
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
  hub.planTab = "detail"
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
  for _, k in ipairs({ "grid", "showcase", "gmap", "gpvp", "board", "bankGrid", "typeGrid", "armory", "talGrid", "instView" }) do
    if hub[k] then hub[k]:Hide() end
  end
  -- (image du donjon derrière « Tout le butin », HubPerso.lua)
  for _, k in ipairs({ "scrollArt", "scrollVeil" }) do local t = rawget(hub, k); if t then t:Hide() end end
  -- (cadres des pages ajoutées par un module : la fenêtre des hauts faits d'origine)
  for _, v in pairs(ns._EXTRA_VIEWS or {}) do if v.Hide then v:Hide() end end
end
function ns:ShowHub(page)
  if not hub then
    hub = build()
    HX.restoreFilters()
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
  -- (31/12/2026, « 3 endroits pour afficher les bis ? ») un seul endroit : l'onglet « Liste BiS » de la page Équipement.
  -- Les anciens noms y mènent ; « Mes 3 meilleures » est devenue la page Améliorations elle-même.
  if page == "bislist" or page == "top" or page == "bis" then hub.planTab = "bis"; page = "gear" end
  if page == "best3" then page = "upgrades" end
  if type(page) == "string" and (page:find("^ach:stats") or page == "her:stats") then page = "stats" end -- (les deux pages d'avant)
  -- (menu déplié le temps d'une recherche, SearchFor : une autre page s'ouvre, il se replie comme le joueur l'avait mis)
  if hub.foldAfter == true and page and page ~= hub.page then hub.foldAfter = false; ns.db.navCollapsed = true; if HX.placeNav then HX.placeNav() end end
  if page == "confort" then page = "settings:perso" end -- (ancienne page Confort, réunie aux réglages)
  -- Autre page : recherche, choix et défilement repartent de zéro
  if page and page ~= hub.page then
    searchTyped = searchTyped + 1; hub.searchBox.wait = false
    hub.query = nil; hub.cbQuery, hub.tmogQuery = false, false; hub.selKey = false; hub.armoryReset = true; resetScroll(); keepScroll = 0
    hub.find = false; if ns._FindHide then ns._FindHide() end
  end
  if not hub:IsShown() then hub.armoryReset = true end
  -- Vue de la page Métiers (« learn », « cost »…)
  if ns._PERSO_VIEWS[page or ""] then
    -- (campement et faveur : deux vues de « À apprendre », chacune sa ligne du menu)
    if page == "camp" then hub.profView = "camp"
    elseif page == "masters" then hub.profView = "trainers"
    elseif page == "favor" then hub.profView, hub.profSrc, hub.profSlot = false, "favor", false
    elseif page == "learn" then
      hub.profView = false
      if hub.profSrc == "favor" then hub.profSrc = false end
    end
    hub.profTab, page = ns._PERSO_VIEWS[page], "profs"
  end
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
  last = last and ns._OLD_PAGES[last] or last
  if page == "settings" and hub.page and hub.page ~= "settings" then hub.prevPage = hub.page end -- (la roue y ramène)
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
  if hub.navMenu ~= "all" or hub.navStamp ~= stamp then hub.navStamp = stamp; buildNav(hub) else HX.fillNav(hub) end
  if rawget(hub, "bareNav") ~= HX.noList(hub) then HX.placeNav(hub); ns._FitTopNav(hub.topNav) end
  hub.toolFirst, hub.titleX = false, 0
  hub.detailOn = DETAIL_PAGES[hub.page] ~= nil
  -- Liste des instances : pas de panneau de détail (il sert au butin d'une instance)
  if hub.page == "instances" and (not hub.instSel or (hub.instTab or "boss") ~= "loot") then hub.detailOn = false end
  hub.detailEmpty = DETAIL_PAGES[hub.page] or false
  ns._HideViews()
  -- (page réaffichée : le personnage 3D reste, le cacher le rechargerait)
  if hub.tmogView and hub.page ~= "transmog" then hub.tmogView:Hide() end
  if hub.homeView and hub.page ~= "home" then hub.homeView:Hide() end
  -- Panneau de détail à sa place habituelle (la page Équipement le déplace)
  if hub.page ~= "gear" then HX.detailWide() end
  hub.detail:ClearAllPoints()
  hub.detail:SetPoint("TOPRIGHT", hub.body, "TOPRIGHT", 0, LIST_TOP); hub.detail:SetPoint("BOTTOMRIGHT", hub.body, "BOTTOMRIGHT", 0, 0)
  hub.subX = false
  ns._Well(false)
  -- Cadres qui ont une zone de texte (Métiers, Réglages) : laissés affichés pendant que leur page se redessine. Cacher
  -- une zone de texte lui retire le clavier, et la lettre suivante partait dans les raccourcis du jeu. La page qui s'en
  -- sert les garde (hub.kept) ; les autres les cachent une fois dessinées.
  hub.kept = false
  if hub.craftView or hub.lineIcon then ns._CraftTitle(false) end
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
    hub.subtitle:SetText(who); hub.subtitle:Show()
    hub.title:ClearAllPoints(); hub.title:SetPoint("LEFT", 56, 9) -- (ton nom et ton rang dessous)
    hub.specButton:Hide()
  else
    hub.subtitle:SetText(self:PlayerFullName() or ""); hub.subtitle:Hide()
    -- (21/12/2026 : pas de spé dans cette barre ; elle se lit et se change sous ton nom, sur l'accueil)
    hub.specButton:Hide()
  end
  -- Recherche de l'en-tête : texte de la page et invite adaptée ; en tête de la liste de gauche, sauf sur l'accueil (HubAccueil.lua)
  if hub.page ~= "home" then ns._PlaceSearch() end
  local sb = hub.searchBox
  local typed = hub.query or hub.find or ""
  if sb:GetText() ~= typed and not sb.wait then sb:SetText(typed) end
  sb.hint:SetText((ns._FindOwn and not ns._FindOwn() and (hub.page == "home" and SEARCH_HINTS.all or "Rechercher")) or ((hub.page == "guild" and hub.gtab == "bank") and SEARCH_HINTS.guildBank)
    or ((searchTarget() == "guild" and hub.gtab ~= "crafts") and SEARCH_HINTS.members)
    or SEARCH_HINTS[searchTarget()] or SEARCH_HINTS.lookup)
  applySkin()
  HX.seeMark(hub.side); HX.seeMark(hub.page); HX.seeMark(hub.secView)
  hub.sizeBar:SetShown(hub.page == "settings" and not ns.db.navCollapsed); hub.gearButton:SetActive(hub.page == "settings")
  hub.sheetButton:Update(guildOnly() and ns.GuildKey() ~= nil) -- (sinon : la page « Ma fiche » de « Guilde »)
  updateBadges()
  local key = HX.curKey()
  if not hub:IsShown() then ns.Motion.Fresh()
  elseif key ~= hub.shownKey then ns.Motion.Fresh(); ns.Motion.Fade(hub.body, 0.2, 0.18) end
  hub.shownKey = key
  if not hub:IsShown() then
    for _, f in pairs(allTexts) do f.ok = nil end -- fenêtre rouverte : tous les textes sont reposés une fois
    hub:Show(); if hub.Raise then hub:Raise() end
  end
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
    if hub.homeView then hub.homeView:Hide() end
    hub.scroll:Show()
    showText("Cette page n'a pas pu s'afficher. Tape /reload ; si ça recommence, tape /wfo erreurs et envoie le message.\n\n|cff808080" .. tostring(err) .. "|r")
  end
  if ok then pcall(HX.putViews); pcall(HX.putReset) end
  pcall(HX.keepFilters)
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

-- Temps d'ouverture de chaque page, pour le rapport de « Signaler un problème » (Verification.lua)
do
  local show = ns.ShowHub
  function ns:ShowHub(page)
    if not debugprofilestop then return show(self, page) end
    local t = debugprofilestop()
    show(self, page)
    ns._PageTime(hub.page == "guild" and "g:" .. tostring(hub.gtab) or hub.page, debugprofilestop() - t)
  end
end

function ns:ToggleHub()
  if hub and hub:IsShown() then hub:Hide() else self:ShowHub() end
end

function ns:IsHubShown() return hub and hub:IsShown() end

-- Mise à jour de la page affichée (seulement si la fenêtre est ouverte ; « only » = cette page seulement)
-- Menu des spés (bouton de l'en-tête, Tableau de bord) : « Automatique » (d'après tes talents) en tête, puis les
-- spés de la classe arbre par arbre, variantes comprises ; « tes talents » : celles de l'arbre où sont tes points
-- specOnly (page Équipement, 22/12/2026) : les spés seules, l'objectif (avant raid, raid, JcJ) est déjà en haut de la page
function ns:OpenSpecMenu(anchor, specOnly)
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
  m.title:SetText(specOnly and "Ta spécialisation" or "Ta spécialisation et ton objectif"); m.title:SetTextColor(rgb(s.text))
  m.note:SetText("Elle décide des statistiques, de l'équipement et des talents conseillés."); m.note:SetTextColor(rgb(s.muted))
  local entries, st = self:SpecChoices()
  -- Puis ce que tu prépares : avant raid, raid ou JcJ
  for i, c in ipairs(specOnly and {} or ns.GEAR_MODES) do
    entries[#entries + 1] = { mode = c[1], label = c[1] == "pvp" and "PvP, contre des joueurs" or c[1] == "raid" and "Raid, contre des monstres" or "Avant raid, contre des monstres",
      checked = self:BisMode() == c[1], gap = i == 1 }
  end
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
    local mode = e.mode
    r:SetScript("OnClick", function() m:Hide(); if mode then ns:PickGearMode(mode) else ns:PickSpec(key) end end)
    r:Show()
    y = y - h
  end
  m:SetSize(width + 8, -y + 8)
  m.anchor = anchor
  m:ClearAllPoints(); m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
  m:Show()
end

function ns.HubPage() return hub and hub:IsShown() and hub.page or nil end -- (page affichée, nil si la fenêtre est fermée)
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
  if ns._InstLootRefill then ns._InstLootRefill() end
  -- Un nom d'objet écrit dans l'en-tête d'une page attendait le jeu : la page est refaite
  if ns._heroWait then local w = ns._heroWait; ns._heroWait = nil; if hub.page == w then ns:RefreshHubSoon(w) end end
  -- Un prix marchand manquait : le dépôt comptait pour rien et le bénéfice changeait d'une page à l'autre
  if ns._sellWait then
    ns._sellWait = nil
    if ns._ProfitsReset then ns._ProfitsReset() end
    if hub.page == "profs" then ns:RefreshHubSoon("profs") end
  end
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
    if ns._PlanDress then pcall(ns._PlanDress) end
    if not hub.detailShown then return end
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
  ns._ShowRows = showRows -- (tests)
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
-- gâchettes hautes : onglet du haut ; gâchettes basses : page à gauche. Les autres boutons restent au jeu.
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
    m = row:CreateTexture(nil, "OVERLAY"); m:SetAllPoints(); m:SetColorTexture(accent()[1], accent()[2], accent()[3], 0.14)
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
    local tabs, cur = HX.subjects(), 1
    if #tabs == 0 then return true end
    for i, s in ipairs(tabs) do if s == hub.subject then cur = i end end
    padIdx = 0; padPick(nil)
    HX.openSubject(tabs[(cur - 1 + (button == "PADRSHOULDER" and 1 or -1)) % #tabs + 1])
    return true
  end
  if button == "PADLTRIGGER" or button == "PADRTRIGGER" then
    local pages, at = {}, 1
    for _, o in ipairs(hub.topNav.row) do if o.b then pages[#pages + 1] = o.b; if o.b.bar:IsShown() then at = #pages end end end
    if #pages == 0 then return true end
    padIdx = 0; padPick(nil)
    pages = pages[(at - 1 + (button == "PADRTRIGGER" and 1 or -1)) % #pages + 1]
    pages:GetScript("OnClick")(pages)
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
