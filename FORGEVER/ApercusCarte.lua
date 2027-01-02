local ADDON, ns = ...
local P = ns.Preview

-- Aperçus au survol (Apercus.lua) des réglages de la carte, de la minicarte et des quêtes. Chaque aperçu reprend ce que
-- l'option écrit vraiment dans le jeu : mêmes mots, mêmes couleurs (le fichier d'origine est cité au-dessus de chacun).
-- Les lignes du jeu sont grises (G), celles de l'addon portent leurs couleurs.

local L = function(fr, en) return ns.FrEn(fr, en) end
local function rgb(r, g, b, t) return string.format("|cff%02x%02x%02x%s|r", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5), t) end
local function G(t) return "|cff808080" .. t .. "|r" end
local function green(t) return "|cff40ff40" .. t .. "|r" end
local function gold(t) return "|cffffd100" .. t .. "|r" end
local function white(t) return "|cffffffff" .. t .. "|r" end
local function soft(t) return "|cff9a9a9a" .. t .. "|r" end
local function pale(t) return rgb(0.8, 0.8, 0.85, t) end   -- (deuxième ligne des infobulles de repère)
local function hint(t) return rgb(0.55, 0.55, 0.6, t) end  -- (« Clic : … » des infobulles de repère)
local RARE, WHITE_Q = "|cff0070dd", "|cffffffff"
local COIN_G = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local COIN_S = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local I = "Interface\\Icons\\"
local CHECK = "  |TInterface\\AddOns\\FORGEVER\\Media\\mark_check:12:12|t"
local CLASS_ICON = I .. "ClassIcon_Hunter"

-- Couleurs des repères, telles que le code les pose
local LM_GOLD, LM_BLUE, LM_RED, LM_GREEN, LM_PALE = { 1, 0.85, 0.4 }, { 0.62, 0.85, 1 }, { 1, 0.36, 0.3 }, { 0.6, 1, 0.62 }, { 0.85, 0.86, 0.9 } -- ConfortLieux.lua
local Q_KILL, Q_LOOT, Q_USE, Q_FIND = { 1, 0.25, 0.2 }, { 0.3, 1, 0.35 }, { 0.35, 0.7, 1 }, { 1, 0.82, 0 }                                   -- QuetesCarte.lua
local R_GOLD, R_GREY, R_SEEN, R_CHEST = { 1, 0.82, 0.2 }, { 0.55, 0.55, 0.6 }, { 0.35, 1, 0.45 }, { 0.75, 0.5, 0.95 }                         -- Rares.lua
local F_WATER, F_MINE = { 0.35, 0.75, 1 }, { 0.4, 1, 0.85 }                                                                                  -- Bancs.lua

---------------------------------------------------------------------------
-- Carte du monde
---------------------------------------------------------------------------
-- QuetesCarte.lua : zones colorées par sorte d'objectif, infobulle « quête / À tuer : … »
P("questAreas", function()
  return { kind = "map", pins = {
    { x = 0.12, y = 0.08, color = Q_KILL, label = L("À tuer", "To kill") },
    { x = 0.50, y = 0.34, color = Q_LOOT, label = L("À ramasser", "To loot") },
    { x = 0.22, y = 0.62, color = Q_USE, label = L("À utiliser", "To use") },
    { x = 0.56, y = 0.92, color = Q_FIND, label = L("Objectif", "Objective") } },
    caption = L("Une zone par objectif pas encore fini. Survol : la quête et ta progression.", "One area per unfinished objective. Hover: the quest and your progress.") }
end)

-- ConfortFleche.lua : distance · temps (blanc), nom de la destination (or), étape (gris bleu)
P("arrow", function()
  return { kind = "msg", lines = {
    white(L("320 m · 1:45", "350 yd · 1:45")),
    gold(L("Les zhévras", "The Zhevra")),
    rgb(0.8, 0.83, 0.88, L("Vol pour La Croisée", "Flight to The Crossroads")) },
    caption = L("Au-dessus, la flèche tourne vers ta destination ; elle grisonne quand tu lui tournes le dos.", "Above, the arrow turns towards your destination; it goes grey when you turn your back on it.") }
end)
-- ConfortFleche.lua, infobulle de la flèche : « Ton trajet » et ses étapes
P("arrowTravel", function()
  return { kind = "tip", title = gold(L("Ton trajet", "Your route")), lines = {
    white(L("Vol pour La Croisée", "Flight to The Crossroads")),
    white(L("Vers Mille pointes", "To Thousand Needles")),
    white(L("Les zhévras", "The Zhevra")),
    rgb(0.7, 0.72, 0.78, L("Glisser : déplacer", "Drag: move")),
    rgb(0.7, 0.72, 0.78, L("Clic droit : ne plus suivre", "Right-click: stop tracking")) } }
end)

-- FlecheChemin.lua : points de la couleur du thème à pied, bleu pâle en vol ou en bateau
P("arrowPath", function()
  local a = ns.Theme and ns.Theme.accent() or { 1, 0.82, 0 }
  return { kind = "map", pins = {
    { x = 0.16, y = 0.14, color = { 1, 1, 1 }, label = L("Toi", "You") },
    { x = 0.30, y = 0.36, color = a, label = L("À pied, par le relief", "On foot, around the terrain") },
    { x = 0.52, y = 0.60, color = { 0.62, 0.84, 1 }, label = L("En vol ou en bateau", "By flight or boat") },
    { x = 0.40, y = 0.90, color = a, label = L("Les zhévras", "The Zhevra") } },
    caption = L("Le chemin se voit sur la carte du monde ; il raccourcit quand tu avances.", "The path shows on the world map; it gets shorter as you move.") }
end)

-- FlecheMinicarte.lua : les mêmes points, près de toi, sur la minicarte
P("arrowPathMini", function()
  local a = ns.Theme and ns.Theme.accent() or { 1, 0.82, 0 }
  return { kind = "map", pins = {
    { x = 0.50, y = 0.50, color = { 1, 1, 1 }, label = L("Toi", "You") },
    { x = 0.62, y = 0.38, color = a }, { x = 0.72, y = 0.27, color = a }, { x = 0.80, y = 0.15, color = a, label = L("Vers ta destination", "To your destination") } },
    caption = L("Sur la minicarte, le chemin suit tes pas, le zoom et la rotation.", "On the minimap, the path follows your steps, the zoom and the rotation.") }
end)

-- FlecheChemin.lua : le maître de vol où descendre, sur la carte des vols
P("arrowFlight", function()
  return { kind = "map", pins = {
    { x = 0.72, y = 0.30, color = { 0.4, 1, 0.4 }, label = L("Toi", "You") }, { x = 0.55, y = 0.55, color = { 0.8, 0.83, 0.88 } }, { x = 0.66, y = 0.72, color = { 0.8, 0.83, 0.88 } },
    { x = 0.30, y = 0.42, color = { 1, 0.82, 0.1 }, label = L("La Croisée", "The Crossroads") } },
    caption = L("Une flèche montre où descendre ; un clic sur l'étiquette et tu t'envoles.", "An arrow shows where to land; click the label and off you go.") }
end)
-- Buts.lua, ButsEcran.lua : une pièce voulue, suivie comme une quête sous les quêtes du jeu
P("goals", function()
  return { kind = "tip", title = gold(L("Objectifs", "Goals")), lines = {
    rgb(0.75, 0.61, 0, L("Capuche du maître", "Master's hood")),
    rgb(0.6, 0.6, 0.6, L("✓ Va à Scholomance", "✓ Go to Scholomance")),
    white(L("- Tue le Sombre Maître · 12 % de chance", "- Kill the Dark Master · 12% chance")),
    rgb(0.75, 0.61, 0, L("Bottes de forgeron", "Smith's boots")),
    white(L("- Barre de thorium : 12/20", "- Thorium bar: 12/20")),
    rgb(0.8, 0.8, 0.8, L("- Fabrique-la", "- Craft it")),
    rgb(0.6, 0.6, 0.6, L("Clic : la flèche t'y mène", "Click: the arrow takes you there")) } }
end)

-- FORGEVER_Heritage/Suivi.lua : un défi d'héritage sous les quêtes du jeu
P("goalsHeritage", function()
  return { kind = "tip", title = gold(L("Objectifs", "Goals")), lines = {
    rgb(0.75, 0.61, 0, L("Exploration de Mulgore · 12/14", "Explore Mulgore · 12/14")),
    white(L("- Découvre Rocher Rouge", "- Discover Red Rocks")),
    rgb(0.8, 0.8, 0.8, L("- Découvre Puits Corne-tonnerre", "- Discover Thunderhorn Water Well")),
    rgb(0.6, 0.6, 0.6, L("Clic : la flèche t'y mène", "Click: the arrow takes you there")) } }
end)

-- FORGEVER_Familiers/Captures.lua : une capture sous les quêtes du jeu
P("goalsPets", function()
  return { kind = "tip", title = gold(L("Objectifs", "Goals")), lines = {
    rgb(0.75, 0.61, 0, L("Apprivoiser Humar le Fier", "Tame Humar the Pridelord")),
    rgb(0.6, 0.6, 0.6, L("✓ Laisse ton familier à l'écurie", "✓ Leave your pet at the stable")),
    white(L("- Va à : les Tarides", "- Go to: The Barrens")),
    rgb(0.8, 0.8, 0.8, L("- Trouve Humar le Fier", "- Find Humar the Pridelord")),
    rgb(0.6, 0.6, 0.6, L("Clic : la flèche t'y mène", "Click: the arrow takes you there")) } }
end)

-- FlecheArrets.lua : arrêts numérotés sur la carte, barre « Trajet · 3 arrêts »
P("arrowStops", function()
  local a = ns.Theme and ns.Theme.accent() or { 1, 0.82, 0 }
  return { kind = "map", pins = {
    { x = 0.20, y = 0.16, color = a, label = white("1 · " .. L("La Croisée", "The Crossroads")) },
    { x = 0.52, y = 0.44, color = a, label = "2 · " .. L("Les zhévras", "The Zhevra") },
    { x = 0.30, y = 0.80, color = a, label = "3 · Camp Taurajo" } },
    caption = L("Maj + « M'y emmener » ajoute un arrêt. En bas de la carte : ordre le plus court, arrêt suivant, effacer.", "Shift + \"Take me there\" adds a stop. At the bottom of the map: shortest order, next stop, clear.") }
end)

-- FlecheClic.lua : les deux gestes
P("arrowMapClick", function()
  return { kind = "list", rows = {
    { text = gold(L("Ctrl + clic droit", "Ctrl + right-click")) .. white(L(" : m'y emmener", ": take me there")) },
    { text = gold(L("Ctrl + Maj + clic droit", "Ctrl + Shift + right-click")) .. white(L(" : ajouter un arrêt", ": add a stop")) } },
    caption = L("Sur la carte du monde. Sans Ctrl, la carte garde tous ses clics.", "On the world map. Without Ctrl, the map keeps all its clicks.") }
end)

-- FlecheCorps.lua : sous la flèche, « Ton corps » et l'entrée du donjon où il est resté
P("arrowCorpse", function()
  return { kind = "msg", lines = {
    white(L("410 m · 0:52", "450 yd · 0:52")),
    gold(L("Ton corps", "Your corpse")),
    rgb(0.8, 0.83, 0.88, L("Entrée : Cavernes des Lamentations", "Entrance: Wailing Caverns")) },
    caption = L("En fantôme, la flèche passe avant ta destination ; elle y revient dès que tu revis.", "As a ghost, the arrow comes before your destination; it goes back to it once you are alive.") }
end)

-- ConfortBase.lua, GOSSIP_SHOW : la réponse « vol » du maître de vol est choisie d'office
P("flightMapNow", function()
  return { kind = "list", title = gold(L("Au maître de vol", "At the flight master")), rows = {
    { icon = I .. "Ability_Mount_Wyvern_01", text = G(L("Tu lui parles", "You talk to them")) },
    { text = green(L("La carte des vols s'ouvre aussitôt", "The flight map opens at once")) },
    { text = soft(L("S'il a une quête : son dialogue reste", "If they have a quest: the dialogue stays")) } },
    caption = L("Maj maintenu : tu gardes son dialogue.", "Hold Shift to keep the dialogue.") }
end)

-- ConfortLieux.lua, fenêtre du vol : ville et zone, heure d'arrivée, temps qui reste, prochain arrêt possible
P("flightTimes", function()
  return { kind = "list", title = gold("Gadgetzan, Tanaris"), rows = {
    { text = white(L("Arrivée vers 21:14", "Arrival around 21:14")), right = white("5:12") },
    { text = soft(L("Prochain arrêt :", "Next stop:")) .. " " .. white(L("La Croisée", "The Crossroads")), right = white("1:05") } },
    caption = L("Un bouton te pose au prochain arrêt. Sur la carte des vols, chaque trajet dit « Temps de vol : 5:12 ».", "A button lands you at the next stop. On the flight map, each route says “Flight time: 5:12”.") }
end)

-- ConfortLieux.lua, remind() : un mot à l'écran en arrivant dans la zone
P("flightRemind", function()
  return { kind = "msg", lines = {
    L("Maître de vol pas encore", "Flight master not learned"),
    L("appris dans cette zone :", "yet in this zone:"),
    white("Camp Taurajo (45, 59)") } }
end)

-- ConfortLieux.lua, showDock() : une ligne par destination, verte à quai (elle se vide jusqu'au départ)
P("dockTimer", function()
  return { kind = "bar", bars = {
    { label = gold(L("Vers Fossoyeuse", "To Undercity")), right = rgb(0.4, 1, 0.45, L("Départ dans 0:42", "Departs in 0:42")), value = 0.7, color = { 0.4, 1, 0.45 } },
    { label = gold(L("Vers Campement Grom'gol", "To Grom'gol Base Camp")), right = soft(L("Arrivée dans", "Arrives in")) .. " 2:15", value = 0.45, color = { 1, 0.82, 0 } } },
    caption = L("Quand tu attends au quai. Vert : il est là, la jauge se vide jusqu'au départ.", "While you wait at the dock. Green: it is here, the gauge empties until it leaves.") }
end)

-- ConfortLieux.lua, showBook() : la petite fenêtre et ses deux boutons
P("bookAlert", function()
  return { kind = "list", title = gold(L("Livre de bibliothèque tout près", "Library book nearby")), rows = {
    { icon = I .. "INV_Misc_Book_09", text = white(L("Baxtan : Sur les magies destructrices", "Baxtan: On Destructive Magics")) },
    { text = soft(L("Cabestan, à côté de Gazlowe", "Ratchet, next to Gazlowe")) },
    { text = soft(L("Voir sur la carte", "Show on the map")) },
    { text = soft(L("Pas d'alerte pendant 30 minutes", "No alert for 30 minutes")) } } }
end)

-- ConfortLieux.lua, entries() : un repère par lieu utile, chacun sa couleur
P("mapLandmarks", function()
  return { kind = "map", pins = {
    { x = 0.50, y = 0.02, color = LM_GREEN, label = L("Livre de bibliothèque", "Library book") },
    { x = 0.42, y = 0.21, color = LM_BLUE, label = L("La Croisée", "The Crossroads") },
    { x = 0.16, y = 0.40, color = LM_GOLD, label = L("Cavernes des Lamentations", "Wailing Caverns") },
    { x = 0.92, y = 0.40, color = LM_GOLD, label = L("Bateau", "Boat") },
    { x = 0.30, y = 0.60, color = LM_RED, label = "Camp Taurajo" },
    { x = 0.44, y = 0.96, color = LM_PALE, label = L("Mille pointes", "Thousand Needles") } },
    caption = L("Donjons, maîtres de vol (rouge : pas encore appris), bateaux, passages, livres. Survol : le détail.", "Dungeons, flight masters (red: not learned yet), boats, crossings, books. Hover for details.") }
end)
-- ConfortLieux.lua, fillTip() « entree »
P("lmDungeons", function()
  return { kind = "tip", lines = {
    { gold(L("Cavernes des Lamentations", "Wailing Caverns")), pale("17 – 24") },
    hint(L("Clic : boss, butin et quêtes", "Click: bosses, loot and quests")) } }
end)
-- ConfortLieux.lua, fillTip() « vol »
P("lmFlight", function()
  return { kind = "tip", title = gold("Camp Taurajo"), lines = {
    pale(L("Maître de vol", "Flight master")),
    rgb(1, 0.35, 0.3, L("Pas encore appris", "Not learned yet")) } }
end)
-- ConfortLieux.lua, fillTip() « quai » : destination et prochain départ (vert : il est à quai)
P("lmTransport", function()
  return { kind = "tip", title = gold("Zeppelin"), lines = {
    white(L("Fossoyeuse", "Undercity")) .. "  " .. rgb(0.4, 1, 0.45, L("part dans 0:42", "leaves in 0:42")),
    white(L("Campement Grom'gol", "Grom'gol Base Camp")) .. "  " .. pale(L("arrive dans 2:15", "arrives in 2:15")),
    hint(L("Clic : la carte d'arrivée", "Click: the destination map")) } }
end)
-- Services.lua, ns._ServiceTip() « classe »
P("lmTrainers", function()
  return { kind = "tip", title = gold(L("Maître de ta classe", "Your class trainer")), lines = {
    white("Ormak Grimshot, Xor'juul, Sian'dur"),
    rgb(0.35, 1, 0.45, L("3 sorts à apprendre", "3 spells to learn") .. " · 4" .. COIN_G .. " 20" .. COIN_S),
    hint(L("Clic : poser un repère et suivre la flèche", "Click: set a pin and follow the arrow")) } }
end)
-- ConfortLieux.lua, fillTip() « passage »
P("lmTransitions", function()
  return { kind = "tip", title = gold(L("Mille pointes", "Thousand Needles")), lines = {
    pale(L("Passage entre deux zones", "Crossing between two zones")),
    hint(L("Clic : ouvrir sa carte", "Click: open its map")) } }
end)
-- ConfortLieux.lua, fillTip() « livre »
P("mapBooks", function()
  return { kind = "tip", title = gold(L("Baxtan : Sur les magies destructrices", "Baxtan: On Destructive Magics")), lines = {
    pale(L("Livre de bibliothèque", "Library book")),
    white(L("Cabestan, à côté de Gazlowe", "Ratchet, next to Gazlowe")),
    hint(L("À rapporter à Owen Thadd, à Fossoyeuse", "Bring it to Owen Thadd in Undercity")),
    hint(L("Clic : ce livre dans la liste des livres", "Click: this book in the book list")) } }
end)

-- ConfortLieux.lua, openMenu() : le menu du bouton, une coche sur ce qui est allumé, le reste en gris
P("mapButton", function()
  return { kind = "list", title = gold("FORGEVER"), rows = {
    { text = white(L("Repères sur la carte du monde", "Markers on the world map")) .. CHECK },
    { text = "    " .. white(L("Entrées des donjons et des raids", "Dungeon and raid entrances")) .. CHECK },
    { text = "    " .. white(L("Maîtres de vol", "Flight masters")) .. CHECK },
    { text = "    |cff8a8d95" .. L("Passages entre les zones", "Zone crossings") .. "|r" },
    { text = gold(L("Tous les réglages de la carte…", "All map settings…")) } },
    caption = L("Un clic sur le logo, en haut à gauche de la carte, ouvre ce menu.", "A click on the logo, at the top left of the map, opens this menu.") }
end)

-- ConfortExploration.lua, drawFog() : les morceaux de carte jamais explorés sont dessinés aussi, teintés si tu le choisis
P("mapFog", function()
  return { kind = "map", pins = {
    { x = 0.30, y = 0.22, color = { 1, 1, 1 }, label = white(L("La Croisée", "The Crossroads")) .. " " .. soft(L("(explorée)", "(explored)")) },
    { x = 0.18, y = 0.70, color = { 0.6, 0.6, 1 }, label = rgb(0.6, 0.6, 1, L("Camp Taurajo", "Camp Taurajo")) .. " " .. soft(L("(jamais vue)", "(never seen)")) } },
    caption = L("Les endroits jamais visités se dessinent aussi, avec la teinte et l'opacité que tu choisis.", "Places you never visited are drawn too, with the tint and opacity you pick.") }
end)

-- ConfortExploration.lua : le réglage du jeu (50 %), ou l'opacité choisie à côté
P("mapFade", function()
  return { kind = "list", rows = {
    { text = L("Tu marches, carte ouverte", "You walk with the map open"), right = green("50 %") },
    { text = L("À l'arrêt, ou sous ta souris", "Standing still, or under your mouse"), right = soft("100 %") } },
    caption = L("L'opacité en marche se choisit à côté, de 20 à 80 %.", "The opacity while walking is picked next to it, from 20 to 80%.") }
end)

-- ConfortExploration.lua, drawZone() et labelTick() : « Niveau 10-25 » en haut à droite, « (10-25) » après le nom survolé
P("mapZoneLevel", function()
  return { kind = "list", rows = {
    { text = G("Silithus"), right = rgb(1, 0.82, 0.2, L("Niveau 55-60", "Level 55-60")) },
    { text = G(L("Les Tarides", "The Barrens")), right = rgb(0.65, 0.65, 0.65, L("Niveau 10-25", "Level 10-25")) },
    { text = G(L("Marécage d'Âprefange", "Dustwallow Marsh")) .. " " .. rgb(0.65, 0.65, 0.65, "(35-45)") } },
    caption = L("Doré : ta zone. Gris : tu l'as dépassée. Rouge : trop haute pour toi.", "Gold: your zone. Grey: you outgrew it. Red: too high for you.") }
end)

-- Rares.lua, showCard() : la carte d'alerte et ses deux boutons
P("rareAlert", function()
  return { kind = "list", title = gold(L("Kashoch le ravageur", "Kashoch the Reaver")), rows = {
    { icon = I .. "INV_Misc_Head_Dragon_Black", text = white(L("Niveau 60 · élite · jamais tué", "Level 60 · elite · never killed")) },
    { text = rgb(1, 0.82, 0.3, L("Un objet vert à chaque fois", "A green item every time")) },
    { text = soft("[ " .. L("Cibler", "Target") .. " ]   [ " .. L("Voir sa fiche", "See its page") .. " ]") } },
    caption = L("Dès que sa barre de nom s'affiche ou que ta souris passe dessus. Elle s'efface après 15 secondes.", "As soon as its nameplate shows or your mouse passes over it. It fades after 15 seconds.") }
end)
-- QuetesCibles.lua, rares() : sous les cibles de tes quêtes
P("rareFaces", function()
  return { kind = "list", rows = {
    { text = "|A:VignetteKill:16:16|a " .. soft(L("Rare tout près", "Rare nearby")) },
    { icon = I .. "INV_Misc_Head_Dragon_Black", text = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:14|t " .. gold(L("Kashoch le ravageur", "Kashoch the Reaver")) .. "   " .. rgb(0.3, 1, 0.35, L("en vue", "in sight")) },
    { text = soft(L("Niveau 60 · élite", "Level 60 · elite")) } },
    caption = L("En jeu, c'est le portrait du rare. Un clic le cible et lui pose ton signe.", "In game, it shows the rare's portrait. A click targets it and puts your mark on it.") }
end)
-- Rares.lua, draw() : or = à trouver, gris = déjà tué, vert = vu par toi
P("rareDots", function()
  return { kind = "map", pins = {
    { x = 0.30, y = 0.10, color = R_GOLD, label = L("Juge écarlate", "Scarlet Judge") },
    { x = 0.48, y = 0.40, color = R_GREY, label = soft(L("Contremaître Marcrid", "Foreman Marcrid")) },
    { x = 0.20, y = 0.68, color = R_SEEN, label = L("Forgeron écarlate", "Scarlet Smith") .. " " .. rgb(0.4, 1, 0.5, L("· vu par toi", "· seen by you")) },
    { x = 0.55, y = 0.94, color = R_GOLD, label = L("Seigneur Maldazzar", "Lord Maldazzar") } },
    caption = L("Gris : déjà tué. Survol : son niveau, son butin et sa réapparition.", "Grey: already killed. Hover: its level, loot and respawn.") }
end)
-- Rares.lua, draw() et tip() : points violets, « Un coffre peut apparaître ici »
P("rareChests", function()
  return { kind = "map", pins = {
    { x = 0.22, y = 0.12, color = R_CHEST, label = rgb(0.8, 0.6, 1, L("Coffre endommagé", "Battered Chest")) },
    { x = 0.58, y = 0.45, color = R_CHEST },
    { x = 0.36, y = 0.80, color = R_CHEST, label = pale(L("Un coffre peut apparaître ici", "A chest can appear here")) } } }
end)
-- Rares.lua, ns.MiniDots : les repères de la carte, autour de toi sur la minicarte
P("rareMini", function()
  return { kind = "map", pins = {
    { x = 0.34, y = 0.22, color = R_GOLD, label = L("Juge écarlate", "Scarlet Judge") },
    { x = 0.60, y = 0.50, color = R_GOLD },
    { x = 0.28, y = 0.78, color = R_CHEST, label = rgb(0.8, 0.6, 1, L("Coffre endommagé", "Battered Chest")) } },
    caption = L("Sur la minicarte, quand tu passes près d'un de leurs endroits.", "On the minimap, when you pass near one of their places.") }
end)
-- Bancs.lua, draw() et tip() : bleu = endroit possible, turquoise = tu y as pêché
P("fishPools", function()
  return { kind = "map", pins = {
    { x = 0.20, y = 0.15, color = F_WATER, label = rgb(0.45, 0.8, 1, L("Banc de poissons", "Fishing pool")) },
    { x = 0.52, y = 0.50, color = F_WATER, label = pale(L("Un banc peut apparaître ici", "A pool can appear here")) },
    { x = 0.30, y = 0.86, color = F_MINE, label = rgb(0.4, 1, 0.5, L("Tu y as pêché 3 fois", "You fished here 3 times")) } },
    caption = L("Survol : ce qu'on y pêche, avec sa chance.", "Hover: what you catch there, with its chance.") }
end)

---------------------------------------------------------------------------
-- Minicarte
---------------------------------------------------------------------------
-- Minimap.lua : l'infobulle du bouton (icône de ta classe)
P("minimapPerso", function()
  return { kind = "tip", title = "|T" .. CLASS_ICON .. ":0|t |cff33ccffFORGEVER|r", lines = {
    rgb(0.8, 0.8, 0.8, L("iLvl moyen 62.4", "Average iLvl 62.4")),
    rgb(0.2, 1, 0.2, L("2 emplacements à améliorer en jeu", "2 slots to upgrade in game")),
    gold(L("Clic gauche : la fenêtre FORGEVER", "Left-click: the FORGEVER window")),
    gold(L("Clic droit : réglages · glisser : déplacer", "Right click: settings · drag: move")) } }
end)
-- ConfortMinicarte.lua, build() : un bouton (le sac) au bord de la minicarte, la barre s'ouvre au clic
P("mmCollect", function()
  return { kind = "icons", icons = {
    { icon = I .. "INV_Misc_Bag_10", border = { 1, 0.82, 0 } },
    { icon = I .. "INV_Misc_Map_01" }, { icon = I .. "INV_Misc_Book_09" }, { icon = I .. "INV_Misc_Gem_Variety_01" } },
    caption = L("Le sac reste seul au bord de la minicarte ; un clic ouvre la barre avec les boutons des autres addons.", "The bag stays alone at the minimap's edge; a click opens the bar with the other addons' buttons.") }
end)
-- ConfortMinicarte.lua, square() : masque carré, fin cadre noir, boutons replacés au bord, zoom au coin
P("mmSquare", function()
  return { kind = "map", pins = {
    { x = 0, y = 0.25, icon = CLASS_ICON, label = "FORGEVER" },
    { x = 1, y = 1, color = { 1, 1, 1 }, label = L("zoom + et −", "zoom + and −") } },
    caption = L("Carrée, avec un fin cadre noir : les boutons suivent son bord, ceux du zoom vont au coin.", "Square, with a thin black frame: buttons follow its edge, the zoom ones go to the corner.") }
end)

---------------------------------------------------------------------------
-- Quêtes
---------------------------------------------------------------------------
-- ConfortBase.lua, QUEST_DETAIL : acceptée, sauf grise, répétable ou qui active le JcJ
P("autoAccept", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Misc_Book_09", text = G(L("Un PNJ te propose une quête", "An NPC offers you a quest")) },
    { text = green(L("Elle est acceptée aussitôt", "It is accepted at once")) },
    { text = soft(L("Grise, répétable ou PvP : à toi de choisir", "Grey, repeatable or PvP: your call")) } },
    caption = L("Maj maintenu : tu lis et tu acceptes à la main.", "Hold Shift to read and accept yourself.") }
end)
-- ConfortBase.lua, QUEST_PROGRESS et QUEST_COMPLETE : rendue, sauf récompense à choisir, or à payer ou quête répétable
P("autoTurnIn", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Misc_Book_09", text = G(L("Tu reviens avec une quête terminée", "You come back with a finished quest")) },
    { text = green(L("Elle est rendue aussitôt", "It is turned in at once")) },
    { text = soft(L("Récompense à choisir : à toi de choisir", "Reward to pick: your call")) },
    { text = soft(L("Or à payer, répétable : à la main", "Costs gold, repeatable: by hand")) } },
    caption = L("Maj maintenu : tu rends à la main.", "Hold Shift to turn in yourself.") }
end)
-- ConfortBase.lua, takesMarks() : le mot à l'écran
P("turnInSay", function()
  return { kind = "msg", lines = {
    L("Cette quête prend tes marques", "This quest takes your marks"),
    L("d'honneur : rends-la à la main", "of honor: turn it in yourself"),
    L("si tu le veux.", "if you want to.") } }
end)
-- ConfortBase.lua, questPaused() : l'inverse de la pause
P("questShiftOnly", function()
  return { kind = "list", rows = {
    { text = L("Maj maintenu", "Shift held"), right = green(L("toute seule", "automatic")) },
    { text = L("Sans Maj", "Without Shift"), right = soft(L("à la main", "by hand")) } },
    caption = L("Les quêtes ne se prennent et ne se rendent seules que si tu tiens Maj.", "Quests are only accepted and turned in on their own while you hold Shift.") }
end)

-- ConfortBase.lua, SERVICES : le dialogue n'a qu'une réponse, elle est choisie d'office
local function shortcut(icon, whoFr, whoEn, thenFr, thenEn)
  return function()
    return { kind = "list", title = gold(L(whoFr, whoEn)), rows = {
      { icon = icon, text = G(L("Tu lui parles : il n'a que ce service", "You talk to them: it is their only service")) },
      { text = green(L(thenFr, thenEn)) } },
      caption = L("Maj maintenu : son dialogue reste affiché.", "Hold Shift to keep the dialogue.") }
  end
end
P("gossipVendor", shortcut(I .. "INV_Misc_Bag_10", "Chez un marchand", "At a vendor", "Sa boutique s'ouvre aussitôt", "The shop opens at once"))
P("gossipTrainer", shortcut(I .. "INV_Misc_Book_09", "Chez un maître de classe ou de métier", "At a class or profession trainer", "La liste de ses leçons s'ouvre aussitôt", "The training list opens at once"))
P("gossipBank", shortcut(I .. "INV_Misc_Coin_02", "À la banque", "At the bank", "Ton coffre s'ouvre aussitôt", "Your vault opens at once"))
P("gossipOther", shortcut(I .. "INV_Misc_Coin_01", "À l'hôtel des ventes", "At the auction house", "Sa fenêtre s'ouvre aussitôt", "Its window opens at once"))
P("gossipStable", shortcut(I .. "Ability_Hunter_BeastCall", "Chez un maître des écuries", "At a stable master", "L'écurie s'ouvre aussitôt", "The stable opens at once"))
P("gossipTabard", shortcut(I .. "INV_Shirt_GuildTabard_01", "Chez un vendeur de tabards", "At a tabard vendor", "La fenêtre du tabard s'ouvre aussitôt", "The tabard window opens at once"))
P("gossipBattle", shortcut(I .. "INV_BannerPVP_02", "Chez un maître de guerre", "At a battlemaster", "L'inscription s'ouvre aussitôt", "The sign-up opens at once"))

-- ConfortQuetes.lua, dropTip() : titre de la quête (or), puis « objet : 2/4 · ≈ 35 % »
P("questDropTip", function()
  return { kind = "tip", title = "|cffff4040" .. L("Loup Alpha des prairies", "Prairie Wolf Alpha") .. "|r", lines = {
    G(L("Niveau 10 · Bête", "Level 10 · Beast")),
    gold(L("Le Totem de Wildmane", "Wildmane Totem")),
    white("  " .. L("Dent d'Alpha des prairies : 2/8 · ≈ 36 %", "Prairie Alpha Tooth: 2/8 · ≈ 36%")) },
    caption = L("Sur l'objet lui-même : « Pour ta quête », son nom et où tu en es.", "On the item itself: “For your quest”, its name and where you stand.") }
end)
-- QuetesGroupe.lua, groupTip() : sous la quête, chaque membre à la couleur de sa classe et où il en est
P("questGroupTip", function()
  return { kind = "tip", title = "|cffff4040" .. L("Loup Alpha des prairies", "Prairie Wolf Alpha") .. "|r", lines = {
    G(L("Niveau 10 · Bête", "Level 10 · Beast")),
    gold(L("Le Totem de Wildmane", "Wildmane Totem")),
    white("  " .. L("Dent d'Alpha des prairies : 2/8", "Prairie Alpha Tooth: 2/8")),
    white("  |cff3fc7ebBrennos|r" .. L(" : Dent d'Alpha des prairies 5/8", ": Prairie Alpha Tooth 5/8")),
    white("  |cffc69b6dKern|r" .. L(" : Dent d'Alpha des prairies ", ": Prairie Alpha Tooth ") .. "|cff9d9d9d" .. L("terminé", "done") .. "|r") },
    caption = L("Seuls les membres du groupe qui ont FORGEVER et cette aide apparaissent.", "Only group members who have FORGEVER and this helper show up.") }
end)
-- ConfortQuetes.lua, drawMark() : épée (à tuer) ou sac (porte un objet), et ta progression en or à côté de la barre de vie
P("questMarks", function()
  return { kind = "bar", bars = {
    { label = L("Chasseur Tranchecrin", "Razormane Hunter"), value = 1, color = { 0.8, 0.1, 0.1 }, right = "|TInterface\\Cursor\\Attack:14|t " .. gold("1/3") },
    { label = L("Messager zhévra", "Zhevra Runner"), value = 0.6, color = { 0.8, 0.1, 0.1 }, right = "|TInterface\\Cursor\\Pickup:14|t " .. gold("2/4") } },
    caption = L("L'épée : à tuer. Le sac : il porte un objet de ta quête. Rien en donjon.", "The sword: to kill. The bag: it carries an item for your quest. Nothing in dungeons.") }
end)
-- QuetesCibles.lua, card() et build() : la quête, puis le visage, le nom, la progression et la distance ; le signe que pose le clic
P("questFaces", function()
  local skull, logo = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:14|t ", "|TInterface\\GossipFrame\\ActiveQuestIcon:14|t "
  return { kind = "list", rows = {
    { text = logo .. soft(L("La dent tranchante", "Cutting Teeth")) },
    { icon = I .. "Ability_Hunter_Pet_Boar", text = skull .. gold(L("Sanglier tacheté", "Mottled Boar")) .. white("   3/8   85 m") },
    { text = logo .. soft(L("L'aiguillon du scorpide", "Sting of the Scorpid")) },
    { icon = I .. "Ability_Hunter_Pet_Scorpid", text = skull .. gold(L("Scorpide ouvrier", "Scorpid Worker")) .. white("   4/10   140 m") } },
    caption = L("En jeu, c'est le portrait du monstre. Un clic le cible et lui pose ton signe.", "In game, it shows the monster's portrait. A click targets it and puts your mark on it.") }
end)
-- ConfortQuetes.lua, sparkle() : le réglage du jeu qui fait briller ce qui se ramasse
P("questSparkles", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Crate_01", text = G(L("Un objet de quête posé au sol", "A quest object lying on the ground")) },
    { text = green(L("Il brille : tu le repères de loin", "It sparkles: you spot it from afar")) } },
    caption = L("Relance le jeu pour les voir partout.", "Restart the game to see them everywhere.") }
end)
-- Overlays.lua, markRewards() et le choix conseillé : la flèche verte en haut à gauche de la récompense
P("questReward", function()
  return { kind = "icons", icons = {
    { icon = I .. "INV_Helmet_03", tl = "|TInterface\\Buttons\\UI-MicroStream-Green:14|t" },
    { icon = I .. "INV_Sword_39" }, { icon = I .. "INV_Chest_Plate06" } },
    caption = L("À l'écran : « Récompense conseillée : ", "On screen: “Suggested reward: ") .. RARE .. L("[Heaume de tyrannie]", "[Crown of Tyranny]") .. "|r  |cff00ff00" .. L("+1.2 (+3 %)", "+1.2 (+3%)") .. "|r" .. L(" ».", "”.") }
end)
-- ConfortQuetes.lua, xpTip() : les lignes ajoutées à l'infobulle de la barre d'expérience (ici celle de Jin'sora, niveau 48 :
-- Drakotan est au niveau 60 ; deux quêtes de Tanaris)
P("questXP", function()
  return { kind = "tip", lines = {
    G(L("Expérience 61200 / 120000", "Experience 61200 / 120000")),
    gold(L("Quêtes à rendre : +14350 d'expérience (12 %)", "Quests to turn in: +14350 experience (12 %)")),
    { rgb(0.9, 0.9, 0.9, L("Le gobelin assoiffé", "The Thirsty Goblin")), rgb(0.9, 0.9, 0.9, "+8750") },
    { rgb(0.9, 0.9, 0.9, L("La base des Cognedunes", "The Dunemaul Compound")), rgb(0.9, 0.9, 0.9, "+5600") } },
    caption = L("Ici avec Jin'sora, niveau 48. Sur la barre d'expérience, une zone dorée montre ce que tu gagnes en les rendant.",
      "Here with Jin'sora, level 48. On the experience bar, a golden zone shows what you gain by turning them in.") }
end)
-- ConfortQuetes.lua, drawCoins() : la pièce d'or en haut à droite de la récompense la plus chère
P("questSellCoin", function()
  return { kind = "icons", icons = {
    { icon = I .. "INV_Helmet_03" },
    { icon = I .. "INV_Sword_39", tr = "|TInterface\\MoneyFrame\\UI-GoldIcon:14|t" },
    { icon = I .. "INV_Chest_Plate06" } },
    caption = L("La pièce marque le choix qui se revend le mieux.", "The coin marks the choice that sells for the most.") }
end)
-- ConfortQuetes.lua, drawShare() : la quête, ceux qui peuvent la prendre (et leur réponse), le bouton
P("questShare", function()
  return { kind = "list", title = gold(L("Quêtes à partager", "Quests to share")), rows = {
    { text = white(L("L'archiviste", "The Archivist")), right = gold(L("Partager", "Share")) },
    { text = soft("Brennos, Kern") },
    { text = white(L("Le cadeau de Menethil", "Menethil's Gift")), right = gold(L("Partager", "Share")) },
    { text = soft(L("Kern (acceptée)", "Kern (accepted)")) } },
    caption = L("Des membres de ton groupe peuvent encore les prendre.", "Some of your group members can still take them.") }
end)
-- ConfortAides.lua, draw() : un bouton à l'allure de tes barres d'action, les charges en bas à droite, la quête dessous
P("questItem", function()
  return { kind = "icons", icons = { { icon = I .. "INV_Misc_Bell_01", br = "3" } },
    caption = L("Le nom de ta quête s'écrit dessous. Il n'apparaît qu'une fois sur place ; un clic utilise l'objet.", "Your quest's name is written below. It only appears once you are on site; a click uses the item.") }
end)
-- HubAccueilVue.lua : le bandeau sous ton personnage (Statistiques.lua, LifeShown)
P("homeLife", function()
  return { kind = "list", rows = {
    { icon = I .. "Ability_DualWield", text = soft(L("Créatures tuées", "Creatures killed")), right = white("21 192") },
    { icon = I .. "INV_Misc_Book_07", text = soft(L("Quêtes terminées", "Quests completed")), right = white("1 204") },
    { icon = I .. "INV_BannerPVP_02", text = soft(L("Victoires honorables", "Honorable kills")), right = white("3 870") },
    { icon = I .. "INV_Misc_PocketWatch_01", text = soft(L("Temps de jeu", "Time played")), right = white(L("21 j 4 h", "21 d 4 h")) } },
    caption = L("Ce que le jeu compte pour toi. L'étoile, sur la page Statistiques, choisit lesquelles.", "What the game counts for you. The star, on the Statistics page, picks which ones.") }
end)
-- HubAccueilVue.lua : l'étiquette du familier
P("homePet", function()
  return { kind = "list", rows = {
    { icon = I .. "Ability_Hunter_BeastCall", text = white(L("Grogneur", "Snarler")), right = green(L("heureux", "happy")) } },
    caption = L("À côté de ton personnage, en 3D.", "Next to your character, in 3D.") }
end)
-- HubAccueil.lua, nowCards : trois cartes au plus sur l'accueil, chacune avec son bouton « M'y emmener »
P("homeNow", function()
  return { kind = "list", rows = {
    { icon = I .. "INV_Misc_Note_01", text = white(L("Cortège de cendres", "Procession of Ashes")), right = soft("240 m") },
    { icon = I .. "INV_Sword_27", text = white(L("Meilleure amélioration", "Best upgrade")), right = green("+12 %") },
    { icon = I .. "INV_Misc_Key_10", text = white(L("Donjon à ton niveau", "Dungeon at your level")), right = soft(L("Niveaux 17 à 24", "Levels 17 to 24")) },
    { text = gold(L("M'y emmener", "Take me there")) } },
    caption = L("Le bouton pose le repère du jeu et allume la flèche.", "The button places the game's pin and turns the arrow on.") }
end)
