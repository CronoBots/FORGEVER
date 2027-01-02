local ADDON, ns = ...
local P = ns.Preview
if not P then return end

-- Aperçus au survol (Apercus.lua) des réglages de Général, Guilde, Social et Hauts faits. Chaque aperçu reprend ce
-- que le réglage montre vraiment, avec les mots que l'addon écrit ; la source est notée au-dessus de chacun.
-- G : une ligne du jeu (grise) ; les lignes de l'addon ont leurs couleurs. Tout texte passe par L(fr, en), lu au survol.
local L = function(fr, en) return ns.FrEn(fr, en) end
local function G(t) return "|cff808080" .. t .. "|r" end
local function green(t) return "|cff40ff40" .. t .. "|r" end
local function red(t) return "|cffff4040" .. t .. "|r" end
local function gold(t) return "|cffffd100" .. t .. "|r" end
local function blue(t) return "|cff3fc7eb" .. t .. "|r" end
local function soft(t) return "|cff9a9a9a" .. t .. "|r" end
local function hunter(t) return "|cffabd473" .. t .. "|r" end
local function warrior(t) return "|cffc79c6e" .. t .. "|r" end
local function mage(t) return "|cff69ccf0" .. t .. "|r" end
local function paladin(t) return "|cfff58cba" .. t .. "|r" end -- (Jin'sora, comme dans Apercus.lua)
local RARE, WHITE_Q = "|cff0070dd", "|cffffffff"
local COIN_G = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local I = "Interface\\Icons\\"
-- L'icône que le jeu donne à un objet, d'après son numéro (tiré des données de l'addon) ; si le jeu ne répond pas :
-- une icône déjà utilisée ailleurs dans l'addon.
local function itemIcon(id, fallback)
  local ok, t = pcall(function() return C_Item.GetItemIconByID(id) end)
  return ok and t or (I .. fallback)
end
local UP = "|TInterface\\Buttons\\Arrow-Up-Up:12:12|t"     -- (les flèches du jeu : sa police n'a pas les triangles)
local DOWN = "|TInterface\\Buttons\\Arrow-Down-Up:12:12|t"
local RGB_HUNTER, RGB_WARRIOR, RGB_MAGE = { 0.67, 0.83, 0.45 }, { 0.78, 0.61, 0.43 }, { 0.41, 0.8, 0.94 }
local function helm() return RARE .. L("Heaume de tyrannie", "Crown of Tyranny") .. "|r" end

---------------------------------------------------------------------------
-- Général › Découvrir FORGEVER, Ce que tu utilises
---------------------------------------------------------------------------
-- Suggestions.lua : la carte « À découvrir · nom de l'aide », sa phrase, ses trois boutons
P("discoverTips", function()
  return { kind = "tip", title = L("À découvrir", "To explore") .. " · " .. L("Vendre les objets gris", "Sell gray items"), lines = {
    L("Vendre tes objets gris tout seul", "Sell your grey items automatically"),
    L("chez le marchand.", "at vendors."),
    soft("[ " .. L("Réglages", "Settings") .. " ]    [ " .. L("Non merci", "No thanks") .. " ]    ") .. green("[ " .. L("Activer", "Turn on") .. " ]") },
    caption = L("Une seule fois par aide, jamais en combat ; rien ne s'allume sans ton clic.", "Once per helper, never in combat; nothing turns on without your click.") }
end)
-- Hub.lua, ns._SUBJECTS.perso : les onglets du haut et quelques-unes de leurs pages
P("module:perso", function()
  local function row(icon, name, pages) return { icon = I .. icon, text = name .. (pages and soft(" · " .. pages) or "") } end
  return { kind = "list", title = L("Mon personnage", "My character"), rows = {
    row("INV_Misc_Book_09", L("Ton prénom", "Your name"), L("Accueil, Réputations, Sacs", "Home, Reputations, Bags")),
    row("INV_Chest_Plate06", L("Équipement", "Gear"), L("Améliorations, Ensembles", "Upgrades, Sets")),
    row("Ability_Marksmanship", L("Ta classe", "Your class"), L("Talents, Sorts, Familiers", "Talents, Spells, Pets")),
    row("INV_Misc_Key_10", "PvE", L("Donjons, Raids, Rares", "Dungeons, Raids, Rares")),
    row("INV_BannerPVP_02", "PvP", L("À réunir, Boutique", "To gather, Shop")),
    row("Trade_BlackSmithing", L("Métiers", "Professions"), L("À apprendre, Coûts", "To learn, Costs")),
    row("INV_Misc_Coin_02", L("HV", "AH"), L("Acheter, Vendre", "Buy, Sell")) },
    caption = L("Les onglets du haut de la fenêtre ; chacun s'éteint juste en dessous.", "The tabs at the top of the window; each one can be turned off just below.") }
end)
-- Hub.lua, onglet « Guilde » de ns._SUBJECTS.perso : ses pages, avec leurs icônes
P("module:guild", function()
  local function row(icon, name) return { icon = I .. icon, text = name } end
  return { kind = "list", title = L("Guilde", "Guild"), rows = {
    row("INV_Shirt_GuildTabard_01", L("Vue d'ensemble", "Overview")),
    row("Achievement_Character_Orc_Male", L("Membres", "Members")),
    row("INV_Chest_Plate06", L("Équipement", "Gear")),
    row("INV_Misc_Map_01", L("Carte", "Map")),
    row("INV_Misc_Note_02", L("Ma fiche", "My sheet")),
    row("INV_Misc_Head_Dragon_01", L("Prochains raids", "Upcoming raids")),
    row("INV_Misc_Bag_10_Blue", L("Banque", "Bank")),
    row("Trade_Engineering", L("Artisans", "Crafters")) } }
end)

---------------------------------------------------------------------------
-- Général › Apparence
---------------------------------------------------------------------------
-- HubConfort.lua (ns.db.accent = "class") ; Hub.lua : accent du thème { 0.98, 0.76, 0.34 }
P("accent", function()
  local name = L("Améliorations", "Upgrades")
  return { kind = "list", rows = {
    { text = hunter(name), right = soft(L("allumé", "on")) },
    { text = "|cfffac257" .. name .. "|r", right = soft(L("éteint", "off")) } },
    caption = L("Titres et boutons : le vert du chasseur, ou la couleur du thème.", "Titles and buttons: the hunter's green, or the theme colour.") }
end)
-- Hub.lua, moveAlpha : MOVE_ALPHA = 0.35 en déplacement, sauf sur un maître de vol
P("fadeMoving", function()
  return { kind = "list", title = L("Opacité de la fenêtre", "Window opacity"), rows = {
    { text = L("À l'arrêt", "Standing still"), right = "100 %" },
    { text = L("À pied ou en monture", "Walking or riding"), right = gold("35 %") },
    { text = L("En vol, en zeppelin, en bateau", "Flying, on a zeppelin or boat"), right = "100 %" } },
    caption = L("Même avec la souris dessus.", "Even with the mouse over it.") }
end)
-- Hub.lua, HX.tabPic : ton portrait et l'icône de ta classe devant les deux onglets
P("tabIcons", function()
  return { kind = "list", rows = {
    { text = L("Ton prénom", "Your first name"), right = gold(L("ton portrait", "your portrait")) },
    { text = L("Ta classe", "Your class"), right = "|T" .. (ns.ClassIcon and ns.ClassIcon() or ns.LOGO) .. ":18|t" } },
    caption = L("Les autres onglets restent en texte.", "The other tabs stay as text.") }
end)
-- Commun.lua (M.On) : fondu à l'ouverture, survols en douceur, barres qui se remplissent
P("hubMotion", function()
  local c = { 0.36, 0.69, 1 }
  return { kind = "bar", bars = {
    { label = L("À l'ouverture", "On opening"), value = 0.3, color = c },
    { label = L("Un instant après", "A moment later"), value = 0.7, color = c },
    { label = L("Couture", "Tailoring"), value = 0.95, color = c, right = "285 / 300" } },
    caption = L("Les barres se remplissent, les fenêtres s'ouvrent en fondu. Éteint : tout s'affiche d'un coup.",
      "Bars fill up, windows fade in. Off: everything shows at once.") }
end)
-- Tooltip.lua, gainText : la flèche du jeu devant le gain ; FORGEVER_Sacs/ConfortSacsIcones.lua : la croix (m.no)
P("colorSigns", function()
  return { kind = "tip", title = helm(), lines = { G(L("Tête · Mailles", "Head · Mail")), blue("FORGEVER"),
    UP .. " |cff00ff00" .. L("+16.4 (+42 %)", "+16.4 (+42%)") .. "|r" .. soft("   " .. L("un gain", "a gain")),
    DOWN .. " " .. red(L("-8.1 (-13 %)", "-8.1 (-13%)")) .. soft("   " .. L("une perte", "a loss")) },
    caption = L("Dans tes sacs, une croix sur les objets marqués en rouge.", "In your bags, a cross on the items marked in red.") }
end)
-- Navigation.lua, arrow() : « ‹ » et « › » à gauche de la roue, leur infobulle et le nom de la page
P("hubHistory", function()
  return { kind = "list", rows = {
    { text = "‹   " .. gold(L("Page d'avant", "Previous page")), right = L("Talents", "Talents") },
    { text = "›   " .. gold(L("Page suivante", "Next page")), right = L("Métiers", "Professions") } },
    caption = L("En haut à droite de la fenêtre, à côté de la roue des réglages.", "At the top right of the window, next to the settings gear.") }
end)
-- Confort.lua, dispatch : cinq erreurs de suite et la réaction n'est plus appelée ; la note du réglage dit laquelle
P("safeStop", function()
  return { kind = "list", rows = {
    { text = L("Une aide en panne s'arrête seule", "A broken helper stops itself"), right = green(L("allumé", "on")) },
    { text = soft(L("Arrêtée jusqu'au rechargement : Vente auto des objets gris", "Stopped until reload: Auto-sell grey items")) } },
    caption = L("Le reste de FORGEVER continue comme si de rien n'était.", "The rest of FORGEVER carries on as if nothing happened.") }
end)
-- Cohabitation.lua, ns.CohabFirstVisit : la page Cohabitation ouverte une fois, avec ce message
P("cohabFirst", function()
  return { kind = "list", title = L("Cohabitation", "Coexistence"), rows = {
    { text = gold(L("Un autre addon fait pareil", "Another addon does the same")) },
    { text = L("Sacs · Sacs rangés par usage", "Bags · Bags sorted by use"), right = soft(L("Les deux", "Both")) } },
    caption = L("Une seule fois par addon, à l'ouverture de la fenêtre.", "Only once per addon, when you open the window.") }
end)
-- Recherche.lua, ns._FindShow : rien d'exact, l'en-tête « Tu cherchais peut-être », puis ce qui s'écrit presque pareil
P("findNear", function()
  return { kind = "list", title = L("Recherche : « talants »", "Search: “talants”"), rows = {
    { text = soft(L("Rien d'exact. Tu cherchais peut-être :", "No exact match. Did you mean:")) },
    { icon = I .. "Ability_Marksmanship", text = L("Talents", "Talents"), right = soft(L("Page", "Page")) } },
    caption = L("Une lettre changée, en trop, en moins, ou deux lettres inversées.", "One letter changed, added, missing, or two letters swapped.") }
end)
-- Navigation.lua (étoile dorée au bout du titre, HX.pins) ; HubAccueil.lua, wantCards : la carte « Page épinglée »
P("addTab", function()
  return { kind = "list", title = L("Guilde", "Guild") .. "   |cffffd100[+]|r", rows = {
    { text = L("Un clic : tes fonctions, en cartes", "One click: your features, as cards") },
    { text = soft(L("Le bouton disparaît quand tout est allumé.", "The button goes away when everything is on.")) } } }
end)
P("hubPins", function()
  local star = "|TInterface\\AddOns\\" .. tostring(ADDON) .. "\\Media\\mark_star:14:14:0:0:16:16:0:16:0:16:255:209:64|t"
  return { kind = "list", title = L("Améliorations", "Upgrades") .. "  " .. star, rows = {
    { text = soft(L("À l'accueil, en tête des cartes :", "On the home page, first among the cards:")) },
    { icon = I .. "Spell_ChargePositive", text = L("Améliorations", "Upgrades") .. soft(" · " .. L("Équipement", "Gear")) },
    { text = soft(L("Page épinglée", "Pinned page")) } },
    caption = L("L'étoile est au bout du titre de la page. Cinq pages au plus.", "The star sits at the end of the page title. Five pages at most.") }
end)
-- Hub.lua, ShowHub : ns.db.hubLastPage reprise à la première ouverture, sinon l'accueil
P("hubLastPage", function()
  return { kind = "list", title = L("À ta reconnexion", "When you log back in"), rows = {
    { icon = I .. "Spell_ChargePositive", text = L("Équipement", "Gear") .. " · " .. L("Améliorations", "Upgrades"), right = green(L("allumé", "on")) },
    { icon = I .. "INV_Misc_Book_09", text = L("Accueil", "Home"), right = soft(L("éteint", "off")) } } }
end)

---------------------------------------------------------------------------
-- Général › Messages, Profils, Tes personnages, Classement, Fiabilité
---------------------------------------------------------------------------
-- ConfortRaccourcis.lua, tell()
P("versionNotice", function()
  return { kind = "msg", lines = { L("FORGEVER 3.15.0 est sortie :", "FORGEVER 3.15.0 is out:"),
    L("mets-la à jour avec", "update it with"), L("l'application CurseForge.", "the CurseForge app.") } }
end)
-- WhatsNew.lua : titre « Quoi de neuf », version, cartes des points forts, lignes repliées, bouton « Compris »
P("updateNotes", function()
  return { kind = "list", title = L("Quoi de neuf", "What's new"), rows = {
    { text = "|cff5cb0ffFORGEVER|r 3.15.0  ·  " .. L("Depuis ta version", "Since your version") .. " 3.14.0" },
    { icon = I .. "INV_Misc_Book_09", text = soft(L("Une carte par nouveauté", "One card per new feature")), right = L("Ouvrir", "Open") },
    { text = "+  " .. L("3 autres changements", "3 more changes") },
    { text = "+  " .. L("2 corrections", "2 fixes") },
    { text = soft(L("Survole une ligne pour le détail", "Hover a line for details")), right = gold(L("Compris", "Got it")) } } }
end)
-- Confort.lua, reprise des anciens réglages : « Repris de ton ancien addon : … »
P("importSay", function()
  return { kind = "msg", lines = { L("Repris de ton ancien addon :", "Taken over from your previous addon:"),
    L("12 objet(s) de ta liste", "12 item(s) of your"), L("de souhaits", "wishlist") } }
end)
-- GuildErrors.lua, ns:ReportError : genre, version, texte de l'erreur, fichier et ligne ; rien n'est montré en jeu
P("shareErrors", function()
  return { kind = "list", title = L("Ce qui part au développeur", "What goes to the developer"), rows = {
    { icon = I .. "INV_Misc_Note_01", text = L("Le texte de l'erreur", "The error text") },
    { icon = I .. "INV_Misc_Note_01", text = L("Le fichier et la ligne", "The file and line") },
    { icon = I .. "INV_Misc_Note_01", text = L("La version de l'addon", "The addon version"), right = "3.14.0" } },
    caption = L("Une fois par version, par le canal caché de la guilde. Rien d'autre, rien de visible.",
      "Once per version, over the guild's hidden channel. Nothing else, nothing visible.") }
end)
-- Main.lua : « Action bloquée par le jeu (…) : un rapport est envoyé au développeur, rien à faire de ton côté. »
P("blockedSay", function()
  return { kind = "msg", lines = { "|cffff8000" .. L("Action bloquée par le jeu", "Action blocked by the game") .. "|r :",
    L("un rapport est envoyé", "a report is sent"), L("au développeur, rien à faire", "to the developer, nothing to do"), L("de ton côté.", "on your side.") } }
end)
-- ConfortRaccourcis.lua, classProfile : un profil au nom de la classe, pris d'office par ses personnages
P("profileByClass", function()
  return { kind = "list", title = L("Profil de ce personnage", "This character's profile"), rows = {
    { icon = I .. "ClassIcon_Hunter", text = hunter("Drakotan"), right = L("Chasseur", "Hunter") },
    { icon = I .. "ClassIcon_Paladin", text = paladin("Jin'sora"), right = "Paladin" } },
    caption = L("Chaque classe part d'une copie de tes réglages d'aujourd'hui.", "Each class starts from a copy of your settings as they are today.") }
end)
-- ConfortRaccourcis.lua, ns.ProfileMessage : la question posée avant de recevoir
P("profileReceive", function()
  return { kind = "tip", lines = {
    L("Brennos veut t'envoyer ses réglages", "Brennos wants to send you their"),
    L("(« Raid »). Ils arriveront dans un", "settings (« Raid »). They will arrive"),
    L("profil à part : rien ne change chez toi.", "in a separate profile: nothing changes."),
    green("[ " .. L("Recevoir", "Receive") .. " ]") .. soft("    [ " .. L("Refuser", "Decline") .. " ]") } }
end)
-- HubPerso.lua, fiche d'un personnage (« Où il en est », « Réputations », « Équipement porté »)
P("charDetail", function()
  return { kind = "list", title = "Jin'sora · " .. L("Où il en est", "Where they stand"), rows = {
    { icon = I .. "INV_Misc_Map_01", text = "Orgrimmar" .. soft(" · " .. L("à l'auberge ou en ville", "at an inn or in a city")) },
    { icon = I .. "INV_Misc_PocketWatch_01", text = L("Expérience : 41200 / 98000", "Experience: 41200 / 98000") },
    { text = soft(L("repos : 35 % d'un niveau (estimé)", "rested: 35 % of a level (estimated)")) },
    { icon = I .. "INV_Misc_Note_02", text = "Orgrimmar", right = "|cff59ff73" .. L("Exalté", "Exalted") .. "|r" },
    { icon = itemIcon(18711, "INV_Bracer_13"), text = RARE .. L("Poignets de l'arène", "Arena Bands") .. "|r" .. soft(" · " .. L("Poignets", "Wrist")), right = "50" } } }
end)
-- FORGEVER_Guilde/HubGuildeClassements.lua : une ligne de donjon, son podium, ta place (choix « Tous les joueurs »)
P("worldRank", function()
  return { kind = "list", title = L("Vitesse des donjons", "Dungeon speed") .. " · " .. L("Tous les joueurs", "All players"), rows = {
    { icon = I .. "INV_Misc_PocketWatch_01", text = "Stratholme", right = gold("24:10") },
    { text = "1. " .. warrior("Brennos") .. " 24:10  ·  2. " .. hunter("Drakotan") .. " 25:02" },
    { text = soft(L("toi : 2e sur 14 · 25:02", "you: 2nd of 14 · 25:02")) } },
    caption = L("Chacun annonce ses propres records : le jeu ne les vérifie pas.", "Everyone announces their own records: the game does not check them.") }
end)
-- Verification.lua, ns.CheckText : « · vu par toi » après la source de l'objet (Tooltip.lua)
P("dataCheck", function()
  return { kind = "tip", title = helm(), lines = { G(L("Tête · Mailles", "Head · Mail")), G(L("+25 Endurance", "+25 Stamina")),
    "|cff9d9d9d" .. L("Donjon : Balnazzar (Stratholme)", "Dungeon: Balnazzar (Stratholme)") .. "|r · " .. green(L("vu par toi", "seen by you")) },
    caption = L("Une différence est notée sur ton ordinateur ; rien n'est envoyé.", "A difference is noted on your computer; nothing is sent.") }
end)

---------------------------------------------------------------------------
-- Guilde
---------------------------------------------------------------------------
-- FORGEVER_Guilde/HubGuilde.lua, page « Ma fiche » : le groupe « Aussi partagé avec ta guilde »
P("recordShare", function()
  return { kind = "list", title = L("Aussi partagé avec ta guilde", "Also shared with your guild"), rows = {
    { icon = I .. "Trade_BlackSmithing", text = L("Tes métiers", "Your professions"), right = soft(L("Artisans", "Crafters")) },
    { text = soft(L("Couture 300 · Enchantement 285", "Tailoring 300 · Enchanting 285")) },
    { icon = I .. "INV_Chest_Chain_05", text = L("Ton équipement", "Your gear"), right = soft(L("Équipement", "Gear")) },
    { text = soft(L("Niveau d'objet 62.4", "Item level 62.4")) },
    { icon = I .. "INV_Misc_Key_03", text = L("Tes accès aux raids", "Your raid accesses") },
    { icon = I .. "INV_Misc_PocketWatch_01", text = L("Tes disponibilités", "Your availability") } },
    caption = L("Coupé : ta fiche est retirée chez eux ; tu vois toujours les leurs.", "Off: your sheet is removed on their side; you still see theirs.") }
end)
-- FORGEVER_Guilde/HubGuilde.lua, page « Artisans » : « N recettes · clic : voir », « recettes pas encore lues »
P("shareRecipes", function()
  return { kind = "list", title = L("Artisans", "Crafters") .. " · " .. L("Couture", "Tailoring"), rows = {
    { icon = I .. "ClassIcon_Hunter", text = hunter("Drakotan") .. "  ·  " .. L("14 recettes", "14 recipes") .. soft(" · " .. L("clic : voir", "click: show")) },
    { icon = I .. "ClassIcon_Warrior", text = warrior("Brennos") .. "  ·  " .. L("recettes pas encore lues", "recipes not read yet") } },
    caption = L("Le jeu ne donne tes recettes que fenêtre de métier ouverte.", "The game only provides your recipes while the profession window is open.") }
end)
-- Guild.lua, ns:RecipeReminder
P("recipesSay", function()
  return { kind = "msg", lines = { L("Guilde : ouvre une fois", "Guild: open your"), L("ta fenêtre de Couture", "Tailoring window once"),
    L("pour partager tes recettes", "to share your recipes"), L("avec la guilde", "with the guild") } }
end)
-- GuildMap.lua : ton point, de la couleur de ta classe ; FORGEVER_Guilde/HubGuilde.lua : la phrase quand c'est coupé
P("mapShare", function()
  return { kind = "map", pins = {
    { x = 0.42, y = 0.45, color = RGB_HUNTER, label = "Drakotan (" .. L("toi", "you") .. ")" } },
    caption = L("Coupée : la guilde voit seulement ta zone. En donjon : son entrée.", "Off: the guild only sees your zone. In a dungeon: its entrance.") }
end)
-- GuildMap.lua : un point par membre en ligne, de la couleur de sa classe ; infobulle : nom, niveau, zone
P("mapPins", function()
  return { kind = "map", pins = {
    { x = 0.22, y = 0.3, color = RGB_WARRIOR, label = "Brennos" },
    { x = 0.5, y = 0.62, color = RGB_HUNTER, label = "Drakotan (" .. L("toi", "you") .. ")" },
    { x = 0.8, y = 0.25, color = RGB_MAGE, label = "Kern" } },
    caption = L("Au survol : son niveau et sa zone. En donjon ou en raid : montré à l'entrée.", "On hover: their level and zone. In a dungeon or raid: shown at the entrance.") }
end)
-- FORGEVER_Guilde/HubGuilde.lua, GUILD_TABS.bank : la ligne du contenu, puis l'historique jour par jour
P("guildBankShare", function()
  return { kind = "list", title = L("Banque de guilde", "Guild Bank"), rows = {
    { icon = I .. "INV_Misc_Bag_08", text = L("Banque de guilde", "Guild Bank"), right = "412 " .. COIN_G },
    { text = gold(L("Aujourd'hui", "Today")) },
    { icon = itemIcon(14047, "INV_Fabric_Linen_01"), text = WHITE_Q .. L("Etoffe runique", "Runecloth") .. "|r" .. soft(" · Brennos"), right = "|cff4dff66+×20|r" },
    { icon = I .. "INV_Misc_Coin_01", text = "25 " .. COIN_G .. soft(" · Kern"), right = "|cffff7373-25 " .. COIN_G .. "|r" } },
    caption = L("Ce que lisent les autres membres te parvient dans tous les cas.", "What the other members read reaches you in any case.") }
end)
-- FORGEVER_HV/AHTab.lua, statusText : « Prix lus … · N objets · guilde : prix de Untel … »
P("ahShare", function()
  return { kind = "list", title = L("Hôtel des ventes", "Auction House"), rows = {
    { icon = I .. "INV_Misc_Coin_01", text = L("Prix lus il y a 2 h · 4812 objets", "Prices read 2 h ago · 4812 items") },
    { icon = I .. "INV_Shirt_GuildTabard_01", text = L("guilde : prix de Brennos il y a 10 min", "guild: prices from Brennos 10 min ago") } },
    caption = L("Chacun a les prix les plus récents, même sans y passer.", "Everyone has the latest prices, even without going there.") }
end)
-- Cooldowns.lua, ns:CheckCooldownsReady : « Nom (personnage) : prêt. »
P("cdAlertGuilde", function()
  return { kind = "msg", lines = { "Arcanite (Jin'sora) : " .. green(L("prêt", "ready")) .. "." } }
end)
-- FORGEVER_Guilde/HubGuilde.lua, carte « bare » : « Sans l'addon », emblème de classe, classe et niveau, zone
P("showcaseBare", function()
  return { kind = "list", rows = {
    { text = "|cff9e9ea8" .. L("Sans l'addon", "Without the addon") .. "|r" },
    { icon = I .. "ClassIcon_Mage", text = mage("Kern"), right = L("Niveau 54", "Level 54") },
    { text = soft("Mage · Orgrimmar") } },
    caption = L("Une carte simple, après celles des membres qui ont l'addon.", "A simple card, after those of the members who have the addon.") }
end)

---------------------------------------------------------------------------
-- Social
---------------------------------------------------------------------------
-- ConfortBase.lua, PARTY_INVITE_REQUEST : AcceptGroup() à ta place
P("inviteOn", function()
  return { kind = "tip", lines = { G(L("Brennos vous invite à rejoindre un groupe.", "Brennos invites you to a group.")),
    green(L("Accepté pour toi, sans fenêtre", "Accepted for you, without a window")) },
    caption = L("Maj maintenu : la fenêtre habituelle.", "Hold Shift for the usual window.") }
end)
P("inviteSay", function()
  return { kind = "msg", lines = { L("Invitation de Brennos acceptée.", "Invite from Brennos accepted.") } }
end)
-- ConfortBase.lua, CHAT_MSG_WHISPER : le mot exact (« inv » au départ), puis l'invitation
P("keywordOn", function()
  return { kind = "tip", lines = { G(L("[Kern] chuchote : inv", "[Kern] whispers: inv")),
    green(L("Kern est invité dans ton groupe", "Kern is invited to your group")) },
    caption = L("Seulement si le message est exactement ce mot.", "Only when the message is exactly this word.") }
end)
-- ConfortBase.lua, DUEL_REQUESTED : CancelDuel()
P("duelOn", function()
  return { kind = "tip", lines = { G(L("Kern vous provoque en duel.", "Kern has challenged you to a duel.")),
    red(L("Refusé, sans fenêtre", "Declined, without a window")) } }
end)
P("duelSay", function()
  return { kind = "msg", lines = { L("Duel de Kern refusé.", "Duel from Kern declined.") } }
end)
-- ConfortBase.lua : le bouton (UI-GuildButton-PublicNote-Up) en haut à droite de chaque fenêtre de discussion
P("copyChat", function()
  return { kind = "list", rows = {
    { icon = "Interface\\Buttons\\UI-GuildButton-PublicNote-Up", text = L("Copier la discussion", "Copy chat") },
    { text = G(L("[Guilde] [Brennos] : rdv 21 h devant le raid", "[Guild] [Brennos]: 9 pm at the raid entrance")) },
    { text = G(L("[Guilde] [Kern] : j'arrive", "[Guild] [Kern]: on my way")) } },
    caption = L("En haut à droite de la discussion. Le texte s'ouvre : Ctrl+C le copie.", "At the top right of the chat. The text opens: Ctrl+C copies it.") }
end)
-- ConfortBase.lua, SetAltArrowKeyMode(false) : l'historique du jeu, avec le canal de chaque message
P("chatHistory", function()
  return { kind = "tip", lines = { G(L("Zone de saisie de la discussion", "Chat input box")),
    UP .. "  /g " .. L("bonjour à tous", "hello everyone"),
    UP .. UP .. "  /w Brennos " .. L("j'arrive", "on my way") },
    caption = L("Tes derniers messages reviennent dans leur canal, sans maintenir Alt.", "Your last messages come back in their channel, without holding Alt.") }
end)
-- ConfortBase.lua : le bouton FORGEVERChatButton (UI-ChatIcon-Chat-Up), au-dessus du bouton de menu de la discussion
P("chatHide", function()
  return { kind = "list", rows = {
    { icon = "Interface\\ChatFrame\\UI-ChatIcon-Chat-Up", text = L("Cacher la discussion", "Hide the chat") },
    { icon = "Interface\\ChatFrame\\UI-ChatIcon-Chat-Up", text = soft(L("Montrer la discussion", "Show the chat")) } },
    caption = L("Un clic cache fenêtres, onglets et boutons ; un autre les remontre.", "One click hides windows, tabs and buttons; another shows them again.") }
end)
-- ConfortAides.lua, trySummon : C_SummonInfo.ConfirmSummon() dès que tu es hors combat
P("autoSummon", function()
  return { kind = "tip", lines = { G(L("Brennos veut vous invoquer à Orgrimmar.", "Brennos wants to summon you to Orgrimmar.")),
    green(L("Accepté dès que tu es hors combat", "Accepted as soon as you are out of combat")) },
    caption = L("Maj maintenu : la fenêtre habituelle.", "Hold Shift for the usual window.") }
end)
P("summonSay", function()
  return { kind = "msg", lines = { L("Invocation de Brennos acceptée :", "Summon from Brennos accepted:"), "Orgrimmar" } }
end)

---------------------------------------------------------------------------
-- Hauts faits
---------------------------------------------------------------------------
-- FORGEVER_HautsFaits/HautsFaits.lua : l'annonce du jeu (titre, nom, points sur le bouclier) ; HautsFaitsData.lua, n° 11
P("achievements", function()
  return { kind = "list", title = L("Haut fait obtenu", "Achievement earned"), rows = {
    { icon = I .. "Achievement_Level_60", text = L("Niveau 60", "Level 60"), right = gold("10") },
    { text = soft(L("Atteindre le niveau 60.", "Reach level 60.")) } },
    caption = L("Annoncé comme dans le jeu. Ce que tu as déjà fait compte tout de suite.", "Announced as in the game. What you already did counts at once.") }
end)
-- HautsFaits.lua, makeTab : un onglet du jeu (icône Achievement_Level_60, infobulle « Hauts faits ») sous le dernier
P("achTab", function()
  return { kind = "list", title = G(L("Fenêtre de ton personnage", "Your character window")), rows = {
    { text = G(L("Statistiques", "Statistics")) },
    { icon = I .. "Achievement_Level_60", text = gold(L("Hauts faits", "Achievements")) } },
    caption = L("Sous le dernier onglet du jeu, à droite de la fenêtre.", "Under the game's last tab, on the right of the window.") }
end)
-- HautsFaits.lua, ns.AchLinkify (lien jaune) et la fiche du lien : nom, ce qu'il demande, points, où tu en es
P("achLinks", function()
  return { kind = "tip", lines = {
    G(L("[Guilde] [Brennos] : ", "[Guild] [Brennos]: ")) .. "|cffffff00[" .. L("500 quêtes achevées", "500 Quests Completed") .. "]|r",
    soft(L("Un clic sur le lien :", "A click on the link:")),
    gold(L("500 quêtes achevées", "500 Quests Completed")),
    L("Achever 500 quêtes.", "Complete 500 quests."),
    { gold("10 points"), "|cff999999412 / 500|r" } } }
end)
-- HautsFaits.lua, buildTracker : « Hauts faits suivis », nom doré, puis « - où tu en es » ou « - ce qu'il demande »
P("achTrack", function()
  return { kind = "list", title = L("Hauts faits suivis", "Tracked achievements"), rows = {
    { text = gold(L("500 quêtes achevées", "500 Quests Completed")) },
    { text = "  - 412 / 500" },
    { text = gold(L("Cœur du Magma", "Molten Core")) },
    { text = "  - " .. L("Vaincre Ragnaros.", "Defeat Ragnaros.") } },
    caption = L("Une petite fenêtre à déplacer. Jusqu'à 10 hauts faits.", "A small window you can move. Up to 10 achievements.") }
end)
-- FORGEVER_HautsFaits/HubHautsFaits.lua : le classement « Joueurs de l'addon croisés » (N hauts faits, points)
P("achShare", function()
  local function row(n, name, count, pts)
    return { text = n .. ". " .. name .. soft(" · " .. string.format(L("%d hauts faits", "%d achievements"), count)), right = pts .. " pts" }
  end
  return { kind = "list", title = L("Joueurs de l'addon croisés", "Addon players you met"), rows = {
    row(1, warrior("Brennos"), 112, 1240), row(2, hunter("Drakotan"), 96, 1050), row(3, mage("Kern"), 74, 810) } }
end)

-- FORGEVER_Guilde/RappelSortie.lua : le mot à l'écran, un quart d'heure avant
P("guildEventRemind", function()
  return { kind = "msg", lines = { L("Cœur du Magma : départ dans 15 min.", "Molten Core: starting in 15 min.") },
    caption = L("Une seule fois par sortie, avec un son. Rien dans la discussion.", "Once per event, with a sound. Nothing in the chat.") }
end)

-- FORGEVER_Guilde/CompteRendu.lua : la page « Comptes rendus » (Guilde › Raids)
P("raidReport", function()
  local function row(icon, name) return { icon = I .. icon, text = name } end
  return { kind = "list", title = L("Cœur du Magma · sam. 21:00 à 23:40", "Molten Core · Sat. 21:00 to 23:40"), rows = {
    row("INV_Misc_Head_Dragon_01", L("21:05  Lucifron, vaincu en 2 min 14", "21:05  Lucifron, defeated in 2 min 14")),
    row("Ability_Rogue_FeignDeath", L("23:32  Ragnaros, non vaincu · 2 essais", "23:32  Ragnaros, not defeated · 2 tries")),
    row("INV_Boots_Cloth_05", L("Bottes d'arcaniste : Thrallia", "Arcanist Boots: Thrallia")),
    row("Achievement_Character_Orc_Male", L("Présence : 38 joueurs, 34 à tous les combats", "Attendance: 38 players, 34 at every fight")) } }
end)

-- FORGEVER_Guilde/RecordsPourRire.lua : la page « Records pour rire » (Guilde › Classements)
P("funRecords", function()
  local function row(icon, name) return { icon = icon, text = name } end
  return { kind = "list", title = L("Records pour rire", "Fun records"), rows = {
    row(itemIcon(6948, "INV_Misc_Rune_01"), L("Casanier : Thrallia, 412 pierres de foyer", "Homebody: Thrallia, 412 hearthstones")),
    row(I .. "INV_Misc_Bone_HumanSkull_01", L("Habitué du cimetière : à toi, 87 morts", "Graveyard Regular: yours, 87 deaths")),
    row(I .. "Spell_Fire_Fire", L("Bien cuit : Jaina, 9 · toi : 2 (3e)", "Well Done: Jaina, 9 · you: 2 (3rd)")) },
    caption = L("Les compteurs sont ceux du jeu.", "The counters are the game's own.") }
end)
