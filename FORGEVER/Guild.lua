local ADDON, ns = ...

-- Espace guilde : chaque membre qui a l'addon partage ses personnages (classe, spé, rôle, iLvl,
-- principal / rerolls), ses métiers et recettes, ses accès (clés, harmonisations) et ses disponibilités.
-- Les officiers créent les sorties de raid, chacun s'inscrit. Tout passe par le canal d'addon de la guilde :
-- le client ne laisse pas les addons écrire dans les notes d'officier ni dans les infos de guilde.
-- Règles de confiance : un joueur ne publie que ses propres personnages (présents dans la guilde),
-- seules ses propres inscriptions sont acceptées, et les sorties ne sont créées / annulées que par un officier.

local PREFIX, PROTO = "WFOG", 1
local CHUNK = 220

---------------------------------------------------------------------------
-- Données de référence
---------------------------------------------------------------------------
-- Accès : détection automatique (quête terminée ou objet possédé) ; chacun peut corriger à la main.
-- Chaînes de quêtes étape par étape (« steps », par faction quand elles diffèrent) : l'ordre des étapes est celui
-- des chaînes de WoW classique ; chaque numéro de quête, son titre officiel et sa zone ont été vérifiés dans l'API
-- Blizzard de WoW Forever (namespace static-forever-eu, fr_FR). Une étape à deux numéros = les versions Alliance et
-- Horde de la même quête (un personnage ne peut terminer que celle de sa faction). « par » : étapes faisables dans
-- n'importe quel ordre. L'ORDRE de cette liste ne doit pas changer : il sert d'index dans les messages de guilde.
local BRS, BRD, SW, OG, DWM = "Pic Rochenoire", "Profondeurs de Rochenoire", "Hurlevent", "Orgrimmar", "Marécage d'Âprefange"
local WPL = "Maleterres de l’ouest"
-- Scholomance : chaque faction a ses propres quêtes (QuestieDB Forever : races demandées et quêtes précédentes ; 02/01/2027,
-- une étape double montrait à l'Alliance l'apothicaire de la Horde).
-- Étape sans quête : « item » (objet à obtenir ; compte encore une fois utilisé) ou « rep » (faction, niveau à
-- atteindre) ; « inst » : repère à l'entrée de ce donjon ; « how » : une précision dans l'infobulle. « opt » :
-- facultative, jamais proposée comme prochaine étape. « quest » : l'objet ne tombe qu'avec cette quête, à prendre d'abord.
local ROWE = { 1453, 74.2, 90.3 } -- (l'écuyer Rowe, aux portes de Hurlevent : QuestieDB Forever)
local CALL = "Si elle ne t'est pas proposée, prends d'abord « Un appel aux armes : les Maleterres » dans une capitale."
local function scholoChain(fac)
  local A = fac == "Alliance"
  return {
    A and { q = { 5092 }, t = "Nettoyer le passage", z = WPL, how = CALL } or { q = { 5096 }, t = "Diversions écarlates", z = WPL, how = CALL },
    { q = { A and 5097 or 5098 }, t = "Tout au long des tours de guet", z = WPL },
    { q = { A and 5533 or 838 }, t = "Scholomance", z = WPL },
    { q = { A and 5537 or 964 }, t = "Fragments de squelette", z = WPL },
    { q = { A and 5538 or 5514 }, t = "Moisissure rime avec…", z = WPL },
    { q = { A and 5801 or 5802 }, t = "Forgée dans la Fournaise", z = "Tanaris" },
    { q = { A and 5803 or 5804 }, t = "Le Scarabée d'Araj", z = WPL },
    { q = { A and 5505 or 5511 }, t = "La clé de Scholomance", z = WPL },
  }
end
ns.ATTUNEMENTS = {
  { key = "brd", kind = "key", name = "Clé ombreforge (Profondeurs de Rochenoire)", items = { 11000 },
    steps = { { q = { 3801 }, t = "Héritage Sombrefer", z = BRD }, { q = { 3802 }, t = "Héritage Sombrefer", z = BRD } } },
  { key = "dm", kind = "key", name = "Clé en croissant (Hache-tripes)", items = { 18249 },
    steps = { { item = 18249, t = "Clé en croissant", z = "Hache-tripes Est, sur Pusillin", inst = 9025571,
      how = "Parle à Pusillin et poursuis-le jusqu'à ce qu'il se batte. La clé ouvre Hache-tripes Ouest et Nord." } } },
  { key = "strat", kind = "key", name = "Clé de la ville (Stratholme)", items = { 12382 },
    steps = { { item = 12382, t = "Clé de la ville", z = "Stratholme, sur le magistrat Barthilas", inst = 9020171,
      how = "Elle ouvre l'entrée de service et les grilles entre les deux moitiés de la ville." } } },
  { key = "scholo", kind = "key", name = "Clé squelette (Scholomance)", items = { 13704 },
    steps = { Alliance = scholoChain("Alliance"), Horde = scholoChain("Horde") } },
  { key = "ubrs", kind = "key", name = "Sceau d'ascension (Pic Rochenoire sup.)", items = { 12344 },
    steps = { { q = { 4742 }, t = "Le sceau de l'ascension", z = BRS }, { q = { 4743 }, t = "Le sceau de l'ascension", z = BRS } } },
  { key = "mc", kind = "raid", name = "Harmonisation au Cœur du Magma", quests = { 7848 },
    steps = { { q = { 7848 }, t = "Harmonisation avec le Cœur du Magma", z = "Cœur du Magma" } } },
  { key = "ony", kind = "raid", name = "Amulette drakefeu (Onyxia)", quests = { 6502, 6602 }, items = { 16309 },
    steps = {
      Alliance = {
        { q = { 4182 }, t = "La menace des draconiens", z = "Steppes ardentes" },
        { q = { 4183 }, t = "Les véritables maîtres (1/6)", z = "Steppes ardentes" },
        { q = { 4184 }, t = "Les véritables maîtres (2/6)", z = "Steppes ardentes" },
        { q = { 4185 }, t = "Les véritables maîtres (3/6)", z = "Steppes ardentes" },
        { q = { 4186 }, t = "Les véritables maîtres (4/6)", z = "Steppes ardentes" },
        { q = { 4223 }, t = "Les véritables maîtres (5/6)", z = "Steppes ardentes" },
        { q = { 4224 }, t = "Les véritables maîtres (6/6)", z = "Steppes ardentes" },
        { q = { 4241 }, t = "Maréchal Windsor", z = BRD },
        { q = { 4242 }, t = "Espoir abandonné", z = BRD },
        { q = { 4264 }, t = "Une Note chiffonnée", z = BRD },
        { q = { 4282 }, t = "Un espoir en lambeaux", z = BRD },
        { q = { 4322 }, t = "Evasion !", z = BRD },
        { q = { 6402 }, t = "Le rendez-vous à Hurlevent", z = SW, fin = ROWE },
        { q = { 6403, 99435 }, t = "La grande mascarade", z = SW, go = ROWE },
        { q = { 6501 }, t = "L'Œil de dragon", z = SW },
        { q = { 6502 }, t = "Amulette drakefeu", z = BRS },
      },
      Horde = {
        { q = { 4903 }, t = "Ordre du chef de guerre", z = BRS },
        { q = { 4941 }, t = "Sagesse d'Eitrigg", z = OG },
        { q = { 4974 }, t = "Pour la Horde !", z = BRS },
        { q = { 6566 }, t = "Ce que le vent apporte", z = OG },
        { q = { 6567 }, t = "Le Champion de la Horde", z = OG },
        { q = { 6568 }, t = "Le testament de Rexxar", z = "Désolace" },
        { q = { 6569 }, t = "Illusions d'Occulus", z = BRS },
        { q = { 6570 }, t = "Brandeguerre", z = DWM },
        { q = { 6582 }, t = "L'épreuve des crânes, Clairvoyant", z = DWM, par = true },
        { q = { 6583 }, t = "L'épreuve des crânes, Somnus", z = DWM, par = true },
        { q = { 6584 }, t = "L'épreuve des crânes, Chronalis", z = DWM, par = true },
        { q = { 6585 }, t = "L'épreuve des crânes, Axtroz", z = DWM }, -- (ne s'ouvre qu'après les trois autres)
        { q = { 6601 }, t = "Ascension...", z = DWM },
        { q = { 6602 }, t = "Le sang du champion des dragons noirs", z = BRS },
      },
    } },
  { key = "bwl", kind = "raid", name = "Repaire de l'Aile noire", quests = { 7761 },
    steps = { { q = { 7761 }, t = "Les ordres de Blackhand", z = BRS } } },
  { key = "naxx", kind = "raid", name = "Naxxramas", quests = { 9121, 9122, 9123 },
    steps = { { rep = { 529, 6 }, t = "Être honoré auprès de l'Aube d'argent", z = "Maleterres de l'ouest et de l'est, Stratholme, Scholomance",
      how = "Plus ta réputation est haute, moins l'accès coûte cher : honoré, 5 cristaux des arcanes, 2 cristaux de nexus, 1 orbe de piété et 60 pièces d'or ; révéré, 2 cristaux des arcanes, 1 cristal de nexus et 30 pièces d'or ; exalté, rien." },
      { q = { 9121, 9122, 9123 }, t = "Naxxramas, la citadelle de l'effroi", z = "Maleterres de l'est",
      alt = "trois versions de la même quête, une seule suffit" } } },
  -- Ajouts du 12/12/2026, à la suite des autres (l'ordre sert dans les messages de guilde). Quintessence et sceptre :
  -- numéros, titres, suites et objectifs tirés de QuestieDB (données WoW Forever, GPL-3). Clé des égouts de Dalaran et sac
  -- de couchage, quêtes propres à Forever : guides de Warcraft Tavern (City of Dalaran Quests, Cozy Sleeping Bag Guide) ;
  -- leur titre vient du jeu (« en » : titre anglais en attendant que le jeu le donne).
  -- Quintessence aquatique : de quoi éteindre les runes du Cœur du Magma (duc Hydraxis, Azshara)
  { key = "aqual", kind = "item", name = "Quintessence aquatique (runes du Cœur du Magma)", quests = { 6824 }, items = { 17333, 22754 },
    steps = {
      { q = { 6804 }, t = "Eau empoisonnée", z = "Maleterres de l'est", par = true },
      { q = { 6805 }, t = "Tempêtes", z = "Silithus", par = true },
      { q = { 6821 }, t = "Oeil du Prophète ardent", z = BRS },
      { q = { 6822 }, t = "Le Cœur du Magma", z = "Cœur du Magma" },
      { rep = { 749, 6 }, t = "Être honoré auprès des Hydraxiens", z = "Cœur du Magma" },
      { q = { 6823 }, t = "Agent de Hydraxis", z = "Azshara, une fois honoré auprès des Hydraxiens" },
      { item = 17329, quest = 6824, t = "Main de Lucifron", z = "Cœur du Magma, sur Lucifron", par = true },
      { item = 17331, quest = 6824, t = "Main de Gehennas", z = "Cœur du Magma, sur Gehennas", par = true },
      { item = 17332, quest = 6824, t = "Main de Shazzrah", z = "Cœur du Magma, sur Shazzrah", par = true },
      { item = 17330, quest = 6824, t = "Main de Sulfuron", z = "Cœur du Magma, sur le messager de Sulfuron", par = true },
      { q = { 6824 }, t = "Les mains de l'ennemi", z = "Azshara" },
      { q = { 7486 }, t = "La récompense du héros", z = "Azshara", opt = true },
    } },
  -- Clé des égouts de Dalaran, pour les deux camps : l'Image de l'archimage Modera la donne avec « Cœur de la perturbation »
  -- (92458 Alliance, 96984 Horde ; QuestieDB Forever et Wowhead Forever, 20/12/2026)
  { key = "dalkey", kind = "key", name = "Clé des égouts de Dalaran (Cité de Dalaran)", quests = { 92458, 96984 }, items = { 277507 },
    steps = { Alliance = {
      { q = { 92432 }, t = "Une requête alarmante", z = "Contreforts de Hautebrande (émissaire Jacques)", go = { 1424, 48.3, 60.0 } },
      { q = { 92458 }, t = "Cœur de la perturbation", z = "Forêt des Pins-Argentés, devant les égouts de Dalaran", key = 277507, how = "La clé vient dès que tu acceptes la quête de l'Image de l'archimage Modera.", go = { 1421, 68.4, 45.2 } },
    }, Horde = {
      { q = { 544 }, t = "L'invasion de la prison", z = "Montagnes d'Alterac (Magus Wordeen, Moulin-de-Tarren)", go = { 1424, 61.5, 20.9 }, par = true },
      { q = { 93680 }, fr = "Clé de la ville", en = "Key to the City", z = "Montagnes d'Alterac (Magus Wordeen, Moulin-de-Tarren)", go = { 1424, 61.5, 20.9 }, par = true },
      { q = { 545 }, t = "Les patrouilles de Dalaran", z = "Montagnes d'Alterac" },
      { q = { 92434 }, fr = "Du sang dans les rues", en = "Blood in the Streets", z = "Forêt des Pins-Argentés, devant les égouts de Dalaran", go = { 1421, 68.5, 45.1 } },
      { q = { 96984 }, t = "Cœur de la perturbation", z = "Forêt des Pins-Argentés, devant les égouts de Dalaran", key = 277507, how = "La clé vient dès que tu acceptes la quête de l'Image de l'archimage Modera.", go = { 1421, 68.4, 45.2 } },
    } } },
  -- Sceptre des Sables changeants : ouvre les portes d'Ahn'Qiraj ; montré quand le raid approche (voir ATT_ZONE)
  { key = "sceptre", kind = "item", name = "Sceptre des Sables changeants (Ahn'Qiraj)", quests = { 8742 }, items = { 21175 },
    steps = {
      { q = { 8286 }, t = "Ce que demain apportera", z = "Silithus, puis Tanaris" },
      { q = { 8288 }, t = "Il ne peut y en avoir qu'un", z = "Repaire de l'Aile noire" },
      { q = { 8301 }, t = "Le Chemin des Justes", z = "Silithus" },
      { q = { 8303 }, t = "Anachronos", z = "Tanaris, Grottes du temps" },
      { q = { 8305 }, t = "Des souvenirs oubliés depuis longtemps", z = "Silithus" },
      { q = { 8519 }, t = "Un pion sur l'Echiquier éternel", z = "Tanaris, Grottes du temps" },
      { q = { 8555 }, t = "Le fardeau des Vols draconiques", z = "Tanaris, Grottes du temps" },
      -- Les trois vols draconiques, dans n'importe quel ordre : rouge, bleu, vert
      { q = { 8730 }, t = "La corruption de Nefarius", z = "Repaire de l'Aile noire", par = true },
      { q = { 8575 }, t = "Le grand livre magique d'Azuregos", z = "Azshara, puis Tanaris", par = true },
      { q = { 8576 }, t = "La traduction du grand livre", z = "Tanaris", par = true },
      -- (Narain Divinambolesque lance trois recherches à la fois : son livre, ses lunettes, le poulet de Dirge)
      { q = { 8577 }, t = "Stewvul, ex-M.A.P.V.", z = "Forêt des Pins-Argentés", par = true },
      { q = { 8578 }, t = "Des lunettes d'observation ? Aucun problème !", z = "Cœur du Magma, puis Tanaris", par = true },
      { q = { 8584 }, t = "On ne parle jamais de mon boulot", z = "Tanaris, Gadgetzan", par = true },
      { q = { 8585 }, t = "L'île de l'effroi !", z = "Féralas, île de l'Effroi", par = true },
      { q = { 8586 }, t = "Pyro-côtelettes de chimaerok à la Dirge", z = "Tanaris, Gadgetzan", par = true },
      { q = { 8587 }, t = "Retour vers Narain", z = "Tanaris", par = true },
      { q = { 8599 }, t = "Une chanson d'amour pour Narain", z = "Tanaris, au large", par = true, opt = true },
      { q = { 8597 }, t = "Le draconique pour les nuls", z = "Une île des mers du Sud", par = true },
      { q = { 8598 }, t = "rANçOn !", z = "Tanaris", par = true },
      { q = { 8606 }, t = "Un leurre !", z = "Berceau-de-l'Hiver", par = true },
      { q = { 8620 }, t = "Le seul remède", z = "Tanaris", par = true },
      { q = { 8728 }, t = "La bonne nouvelle et la mauvaise nouvelle", z = "Tanaris", par = true },
      { q = { 8729 }, t = "Le courroux de Neptulon", z = "Azshara, Baie des tempêtes", par = true },
      { q = { 8733 }, t = "Eranikus, le tyran du Rêve", z = "Teldrassil", par = true },
      { q = { 8734 }, t = "Tyrande et Remulos", z = "Reflet-de-Lune", par = true },
      { q = { 8735 }, t = "La corruption du Cauchemar", z = "Les quatre portails du Rêve d'émeraude", par = true },
      { q = { 8736 }, t = "Le Cauchemar se manifeste", z = "Reflet-de-Lune", par = true },
      { q = { 8741 }, t = "Le retour du champion", z = "Tanaris, Grottes du temps", par = true },
      { q = { 8742 }, t = "La puissance de Kalimdor", z = "Tanaris, Grottes du temps" },
      { q = { 8745 }, t = "Le trésor de l'Intemporel", z = "Silithus, après l'ouverture des portes", opt = true },
    } },
  -- Sac de couchage douillet : +3 % d'expérience, se repose partout (dès le niveau 14, sans combat)
  { key = "sac", kind = "item", name = "Sac de couchage douillet (expérience)", quests = { 79976 }, items = { 211527 },
    steps = {
      Alliance = {
        { q = { 79008 }, fr = "… et cette note que vous avez trouvée", en = "...and that note you found", z = "Marche de l'Ouest, puis Les Tarides", go = { 1436, 37, 50 } },
        { q = { 79192 }, fr = "Tort-tue", en = "Stepping Stones", z = "Les Tarides, puis Les Serres-Rocheuses", go = { 1413, 46, 74 } },
        { q = { 79980 }, fr = "Décaniller", en = "Scramble", z = "Les Serres-Rocheuses" },
        { q = { 79974 }, fr = "Travail humide", en = "Wet Job", z = "Loch Modan, sur le barrage", go = { 1432, 49, 12 } },
        { q = { 79975 }, fr = "Le poing de l’aigle", en = "Eagle's Fist", z = "Contreforts de Hautebrande, en haut du mur de Thoradin" },
        { q = { 79976 }, fr = "Ça doit être ici", en = "This Must Be the Place", z = "Contreforts de Hautebrande, en haut du mur de Thoradin" },
      },
      Horde = {
        { q = { 79007 }, fr = "… et cette note que vous avez trouvée", en = "...and that note you found", z = "Les Tarides, puis Marche de l'Ouest", go = { 1413, 46, 74 } },
        { q = { 79192 }, fr = "Tort-tue", en = "Stepping Stones", z = "Marche de l'Ouest, puis Les Serres-Rocheuses", go = { 1436, 37, 50 } },
        { q = { 79980 }, fr = "Décaniller", en = "Scramble", z = "Les Serres-Rocheuses" },
        { q = { 79974 }, fr = "Travail humide", en = "Wet Job", z = "Loch Modan, sur le barrage", go = { 1432, 49, 12 } },
        { q = { 79975 }, fr = "Le poing de l’aigle", en = "Eagle's Fist", z = "Contreforts de Hautebrande, en haut du mur de Thoradin" },
        { q = { 79976 }, fr = "Ça doit être ici", en = "This Must Be the Place", z = "Contreforts de Hautebrande, en haut du mur de Thoradin" },
      },
    } },
  -- Sceptre de Celebras (12/12/2026) : ouvre le raccourci vers la princesse Theradras à Maraudon. Quêtes 7044 et 7046,
  -- les deux camps (QuestieDB, données Forever) ; Cavindra devant l'entrée orange, en Désolace (32,1 ; 64,0)
  { key = "celebras", kind = "key", name = "Sceptre de Celebras (Maraudon)", items = { 17191 },
    steps = {
      { q = { 7044 }, t = "Légendes de Maraudon", z = "Désolace, devant Maraudon (Cavindra)", go = { 1443, 32.1, 64.0 } },
      { q = { 7046 }, t = "Le sceptre de Celebras", z = "Maraudon (Celebras le Racheté)" },
    } },
  -- Ajouts du 22/12/2026 : accès sans quête. Objets, lieux et usages : Wowhead Forever (infobulles) et guides de
  -- Warcraft Tavern (Scarlet Monastery Library, Shadowfang Keep, City of Dalaran, Barrow Deeps). Le Sommet d'Hyjal
  -- n'en demande aucun (même guide) ; dans les Profondeurs des Saisons, seule la seconde moitié est fermée.
  { key = "scarlet", kind = "key", name = "La Clé écarlate (Monastère écarlate)", items = { 7146 },
    steps = { { item = 7146, t = "La Clé écarlate", z = "Bibliothèque du Monastère écarlate, dans le coffre derrière l'Arcaniste Doan", inst = 9007962,
      how = "Elle ouvre l'Armurerie et la Cathédrale. Une seule par groupe suffit." } } },
  { key = "daltome", kind = "item", name = "Tome de Dalaran (boss caché de la Cité de Dalaran)", items = { 275989 },
    steps = {
      { item = 276561, t = "Tome noir", z = "Donjon d'Ombrecroc, sur la table de l'archimage Arugal", inst = 209 },
      { item = 275989, t = "Tome de Dalaran", z = "Forêt des Pins-Argentés, Moulin-de-l'Ambre",
        how = "Utilise le Tome noir auprès du focalisateur de lignes telluriques. Le Tome de Dalaran appelle Lyn, dans une salle près de la sortie des égouts." },
    } },
  { key = "barrow", kind = "item", name = "Broche des Gardiennes (Profondeurs des Saisons)", items = { 277136 },
    steps = {
      { item = 277172, t = "Éclat de Froidhurle corrompu", z = "Profondeurs des Saisons, sur Chillhowl", inst = 16871, par = true },
      { item = 277175, t = "Éclat de Griffe-nouée corrompu", z = "Profondeurs des Saisons, sur l'Ancien Griffenchevêtre", inst = 16871, par = true },
      { item = 277174, t = "Éclat de la Tisseffroi corrompu", z = "Profondeurs des Saisons, sur Khalith la Tisseuse d'effroi", inst = 16871, par = true },
      { item = 277178, t = "Éclat chagriné corrompu", z = "Profondeurs des Saisons, au Puits du chagrin", inst = 16871, par = true },
      { item = 277179, t = "Éclat d'Améthrax corrompu", z = "Profondeurs des Saisons, sur Amethrax", inst = 16871, par = true },
      { item = 277136, t = "Broche des Gardiennes", z = "Profondeurs des Saisons",
        how = "Utilise un éclat pour réunir les cinq. Elle ouvre la prison de Vord'anaar, la seconde moitié du raid ; une réputation auprès des Gardiennes est aussi demandée." },
    } },
  -- Ajout du 02/01/2027, toujours à la suite. Objets du client 1.60.1 ; Qiaga : niveau 50, élite, à 48,6 ; 68,2 (QuestieDB Forever)
  { key = "maillet", kind = "item", name = "Marteau de Zul'Farrak (Gahz'rilla)", items = { 9240 }, inst = 1176,
    steps = {
      { item = 9241, t = "Maillet sacré", z = "Les Hinterlands, à Jintha'Alor, sur Qiaga la Gardienne", go = { 1425, 48.6, 68.2 },
        how = "Qiaga est un élite de niveau 50 : vas-y en groupe." },
      { item = 9240, t = "Marteau de Zul'Farrak", z = "Les Hinterlands, autel en haut de Jintha'Alor",
        how = "Utilise le Maillet sacré à l'autel. À Zul'Farrak, le marteau fait sonner le gong du bassin et appelle Gahz'rilla." },
    } },
}
for i, a in ipairs(ns.ATTUNEMENTS) do a.bit = i end

ns.DAYS = { "Lun", "Mar", "Mer", "Jeu", "Ven", "Sam", "Dim" }
-- Créneaux de 3 h, de 9 h à 3 h du matin (« Fin de nuit » : après minuit, la nuit qui suit ce jour-là)
ns.SLOTS = { "Matin", "Midi", "Après-midi", "Soirée", "Nuit", "Fin de nuit" }
ns.SLOT_HOURS = { "9 h – 12 h", "12 h – 15 h", "15 h – 18 h", "18 h – 21 h", "21 h – 0 h", "0 h – 3 h" }
local NSLOTS = #ns.SLOTS
ns.AVAIL_N = 7 * NSLOTS

-- Disponibilités au calendrier : une grille (7 jours × 6 créneaux, case = (jour - 1) × 6 + créneau) par semaine,
-- repérée par la date de son lundi (« 2026-12-07 »). Cette semaine et les 3 suivantes ; chaque semaine se remplit à part.
ns.AVAIL_WEEKS = 4
local ZERO = string.rep("0", ns.AVAIL_N)
-- Grille des versions d'avant 3.9.4 (7 jours × 3 créneaux : 14 h – 18 h, 18 h – 21 h, 21 h – 0 h) : ses créneaux
-- deviennent Après-midi, Soirée et Nuit. Elle reste envoyée aux membres qui ont encore ces versions.
local OLD_TO_NEW = { 3, 4, 5 }
local function upgradeGrid(v)
  if type(v) ~= "string" or not v:match("^[01]+$") then return nil end
  if #v == ns.AVAIL_N then return v end
  if #v > 21 then return nil end
  v = v .. string.rep("0", 21 - #v)
  local t = {}
  for i = 1, ns.AVAIL_N do t[i] = "0" end
  for d = 0, 6 do
    for o = 1, 3 do if v:sub(d * 3 + o, d * 3 + o) == "1" then t[d * NSLOTS + OLD_TO_NEW[o]] = "1" end end
  end
  return table.concat(t)
end
local function downgradeGrid(v)
  v = upgradeGrid(v) or ZERO
  local t = {}
  for d = 0, 6 do
    for o = 1, 3 do local i = d * NSLOTS + OLD_TO_NEW[o]; t[#t + 1] = v:sub(i, i) end
  end
  return table.concat(t)
end
ns.AvailUpgrade, ns.AvailDowngrade = upgradeGrid, downgradeGrid
-- Lundi 12 h de la semaine « offset » (0 = celle-ci) : midi évite les décalages d'heure d'été
function ns.WeekStart(offset)
  local d = date("*t")
  local back = (d.wday + 5) % 7
  return time({ year = d.year, month = d.month, day = d.day - back + 7 * (offset or 0), hour = 12 })
end
function ns.WeekKey(offset) return date("%Y-%m-%d", ns.WeekStart(offset)) end
-- Semaines gardées : de celle-ci à +3 ; les semaines passées sont oubliées
local function trimWeeks(weeks)
  if type(weeks) ~= "table" then return nil end
  local keep = {}
  for o = 0, ns.AVAIL_WEEKS - 1 do keep[ns.WeekKey(o)] = true end
  local out
  for k, v in pairs(weeks) do
    local g = keep[k] and upgradeGrid(v)
    if g and g ~= ZERO then out = out or {}; out[k] = g end
  end
  return out
end
ns.TrimAvailWeeks = trimWeeks
-- Disponibilités d'une fiche pour une semaine. Fiche d'une version sans calendrier : sa grille vaut pour la semaine en cours.
function ns.AvailOf(m, key)
  if not m then return ZERO end
  if type(m.weeks) == "table" then return upgradeGrid(m.weeks[key]) or ZERO end
  if key == ns.WeekKey(0) and ns.isStr(m.avail) then return upgradeGrid(m.avail) or ZERO end
  return ZERO
end
ns.ROLES = { T = "Tank", H = "Soigneur", D = "DPS" }
-- Icônes de rôle du jeu (bouclier, croix, épées), dans le texte. Ordre : l'atlas du client s'il existe
-- (« roleicon-tiny-* »), sinon la texture de la recherche de groupe avec les coordonnées que le jeu lui-même
-- donne (GetTexCoordsForRole), pour tomber juste quelle que soit la version du fichier.
local ROLE_ATLAS = { T = { "roleicon-tiny-tank", "UI-LFG-RoleIcon-Tank" }, H = { "roleicon-tiny-healer", "UI-LFG-RoleIcon-Healer" },
  D = { "roleicon-tiny-dps", "UI-LFG-RoleIcon-DPS" } }
local ROLE_KEY = { T = "TANK", H = "HEALER", D = "DAMAGER" }
local roleCache = {}
function ns.RoleIcon(role, size)
  if not ROLE_KEY[role or ""] then return "" end
  size = size or 14
  local k = role .. size
  if roleCache[k] then return roleCache[k] end
  local out
  if C_Texture and C_Texture.GetAtlasInfo then
    for _, a in ipairs(ROLE_ATLAS[role]) do
      local ok, info = pcall(C_Texture.GetAtlasInfo, a)
      if ok and info then out = "|A:" .. a .. ":" .. size .. ":" .. size .. "|a"; break end
    end
  end
  if not out and GetTexCoordsForRole then
    local ok, l, r, t, b = pcall(GetTexCoordsForRole, ROLE_KEY[role])
    if ok and l then
      out = string.format("|TInterface\\LFGFrame\\UI-LFG-ICON-ROLES:%d:%d:0:0:1000:1000:%d:%d:%d:%d|t", size, size,
        math.floor(l * 1000), math.floor(r * 1000), math.floor(t * 1000), math.floor(b * 1000))
    end
  end
  out = out or ({ T = "|TInterface\\Icons\\Ability_Defend:" .. size .. "|t", H = "|TInterface\\Icons\\Spell_Holy_FlashHeal:" .. size .. "|t",
    D = "|TInterface\\Icons\\Ability_DualWield:" .. size .. "|t" })[role]
  roleCache[k] = out
  return out
end
-- Icône + nom (« [bouclier] Tank »)
function ns.RoleText(role, size) return ns.RoleIcon(role, size) .. " " .. (ns.ROLES[role or ""] or "") end
local DEFAULT_ROLE = { WARRIOR = "T", PALADIN = "H", PRIEST = "H", DRUID = "H", SHAMAN = "H" }

-- Rôle d'après la spé (plus de choix à la main) : Protection et ours (menace) → tank ; Sacré, Discipline,
-- Restauration → soigneur ; le reste → DPS (Shockadin, Survie en mêlée… compris). « Combat farouche » : ours ou
-- chat selon le profil actif du personnage (« Druide – Farouche (ours, menace) » ou « (chat) »).
function ns.RoleOfSpec(spec, active)
  if not ns.isStr(spec) or spec == "" then return nil end
  local s = ns.Fold(ns.SpecOnly(spec))
  if s:find("^protection") or s:find("ours") or s:find("menace") then return "T" end
  if s:find("^sacre") or s:find("^discipline") or s:find("^restauration") then return "H" end
  if s:find("farouche") then
    local a = ns.Fold(ns.SpecOnly(ns.isStr(active) and active or ""))
    if a:find("farouche") and (a:find("ours") or a:find("menace")) then return "T" end
  end
  return "D"
end
-- Profil de l'addon d'une spé de fiche : nom de profil (« Farouche (chat) », « Restauration ») ou nom d'arbre choisi
-- dans « Ma fiche » (« Combat farouche ») ; un arbre seul prend la spé active quand elle est dans cet arbre (ours,
-- deux mains…), sinon le profil de l'arbre
function ns.ProfileKeyOfSpec(class, spec, activeKey)
  if not (ns.isStr(spec) and spec ~= "") then return nil end
  local cinfo = ns.CLASSES[class or ""]
  if not cinfo then return nil end
  for k, p in pairs(ns.PROFILES) do
    if p.class == class and ns.SpecOnly(p.name) == spec then return k end
  end
  for i, n in ipairs(ns.CLASS_SPECS[class] or {}) do
    if n == spec then
      local tree = ns._TreeOfKey
      if activeKey and tree and tree(activeKey) == i then return activeKey end
      return cinfo.tabs[i]
    end
  end
  return nil
end
-- Rôle d'un personnage : celui de sa spé principale (sinon de sa spé active) ; à défaut, celui reçu
function ns.CharRole(m)
  if type(m) ~= "table" then return "D" end
  return ns.RoleOfSpec(m.ms or (type(m.specs) == "table" and m.specs[1]) or m.spec, m.spec) or m.role or "D"
end

local SECONDARY = { ["Cuisine"] = "Cuisine", Cooking = "Cuisine", ["Secourisme"] = "Secourisme", ["First Aid"] = "Secourisme",
  ["Pêche"] = "Pêche", Fishing = "Pêche", ["Crochetage"] = "Crochetage", Lockpicking = "Crochetage" }
local PRIMARY = { ["Alchimie"] = "Alchimie", Alchemy = "Alchimie", ["Forge"] = "Forge", Blacksmithing = "Forge",
  ["Enchantement"] = "Enchantement", Enchanting = "Enchantement", ["Ingénierie"] = "Ingénierie", Engineering = "Ingénierie",
  ["Herboristerie"] = "Herboristerie", Herbalism = "Herboristerie", ["Travail du cuir"] = "Travail du cuir",
  Leatherworking = "Travail du cuir", ["Minage"] = "Minage", Mining = "Minage", ["Dépeçage"] = "Dépeçage",
  Skinning = "Dépeçage", ["Couture"] = "Couture", Tailoring = "Couture" }
local function profName(n) return PRIMARY[n] or SECONDARY[n] end

---------------------------------------------------------------------------
-- Outils
---------------------------------------------------------------------------
local function realm() return (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName() or ""):gsub("[%s%-]", "") end
-- Nom complet « Nom-Royaume ». Sur Forever, il n'y a pas de royaume : la liste de la guilde et les messages
-- donnent « Prénom Nom- » (tiret final, royaume vide) alors que UnitName ne rend que le prénom. On normalise.
local function fullName(name)
  if not name or name == "" then return nil end
  name = name:gsub("%-+$", "")
  if name == "" then return nil end
  if name:find("-", 1, true) then return name end
  local r = realm()
  return (r ~= "" and (name .. "-" .. r)) or name
end
ns.GuildFullName = fullName
function ns.ShortName(full)
  if not full then return "?" end
  full = tostring(full):gsub("%-+$", "")
  local n, r = full:match("^(.-)%-(.+)$")
  if n and r == realm() then return n end
  return full
end
-- Ton nom tel que la guilde le voit (prénom + nom sur Forever) : lu directement (UnitName rend aussi le nom de
-- famille sur Forever), sinon retrouvé dans la liste de la guilde
local meCache, meFirst
local function me()
  local first = UnitName("player")
  if not first then return nil end
  local own = ns.PlayerFullName and ns:PlayerFullName()
  if ns.isStr(own) and own:find(" ", 1, true) then return fullName(own) end
  if meCache and meFirst == first and GetNumGuildMembers and GetGuildRosterInfo then
    -- Toujours dans la liste de la guilde ? (sinon on cherche à nouveau)
    for i = 1, GetNumGuildMembers() or 0 do
      local name = GetGuildRosterInfo(i)
      if name and fullName(name) == meCache then return meCache end
    end
    meCache = nil
  end
  if IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo then
    local _, myClass = UnitClass("player")
    local lvl = UnitLevel("player")
    local found, count = nil, 0
    for i = 1, GetNumGuildMembers() or 0 do
      local name, _, _, level, _, _, _, _, online, _, class = GetGuildRosterInfo(i)
      local n = name and name:gsub("%-.*$", "")
      if n and (n == first or n:sub(1, #first + 1) == first .. " ") and class == myClass and (online or level == lvl) then
        found, count = fullName(name), count + 1
      end
    end
    if count == 1 then meCache, meFirst = found, first; return found end
  end
  return fullName(first)
end
ns.GuildMe = me
-- Heure du serveur (la même pour tous) : sert à ordonner les messages de joueurs différents
local function now() return (GetServerTime and GetServerTime()) or time() end

local function guildName()
  if not IsInGuild or not IsInGuild() then return nil end
  local g = GetGuildInfo("player")
  if not g then return nil end
  return g .. "@" .. realm()
end
ns.GuildKey = guildName

-- Base de la guilde courante (partagée par tous tes personnages de cette guilde)
-- Spé coupée par l'ancienne limite de 30 octets (« Chasseur – Maîtrise des bê », « Voleur – Assassinat (Mutilat ») :
-- complétée d'après une spé du même joueur reçue en entier (principale, secondaire, double spé) ou le nom d'un arbre
-- de sa classe qui commence pareil. Rien ne correspond : laissée telle quelle.
local function fixSpec(s, m)
  if not (ns.isStr(s) and type(m) == "table") then return s end
  local head, tail = "", s
  for _, sep in ipairs({ " – ", " - " }) do
    local i = s:find(sep, 1, true)
    if i then head, tail = s:sub(1, i + #sep - 1), s:sub(i + #sep); break end
  end
  if tail == "" then return s end
  local cands = {}
  for _, c in ipairs({ m.ms or false, m.os or false, m.specs and m.specs[1] or false, m.specs and m.specs[2] or false }) do
    if ns.isStr(c) then cands[#cands + 1] = ns.SpecOnly(c) end
  end
  -- Déjà entière : un arbre de la classe, ou une variante fermée (« Assassinat (Mutilation) »)
  for _, c in ipairs(ns.CLASS_SPECS[m.class] or {}) do
    if c == tail then return s end
    cands[#cands + 1] = c
  end
  if tail:find("%b()%s*$") then return s end
  for _, c in ipairs(cands) do
    if ns.isStr(c) and #c > #tail and c:sub(1, #tail) == tail then return head .. c end
  end
  return s
end
function ns.FixSpecs(m)
  if type(m) ~= "table" then return m end
  if m.specs then m.specs[1], m.specs[2] = fixSpec(m.specs[1], m), fixSpec(m.specs[2], m) end
  m.spec = fixSpec(m.spec, m)
  return m
end
ns._FixSpec = fixSpec

local specsFixed = setmetatable({}, { __mode = "k" })
function ns:GuildDB()
  local g = guildName()
  if not g then return nil end
  self.db.guild = self.db.guild or {}
  local d = self.db.guild[g]
  if not d then d = { members = {}, events = {}, officerRank = 1 }; self.db.guild[g] = d end
  -- Fiches gardées d'avant la 3.9.5 : spés coupées complétées (une fois par session)
  if not specsFixed[d] then
    specsFixed[d] = true
    for _, m in pairs(d.members or {}) do pcall(ns.FixSpecs, m) end
  end
  return d
end

-- Ton compte : fiches de tous tes personnages (pour publier tes rerolls)
function ns:MyChars()
  self.db.gchars = self.db.gchars or {}
  return self.db.gchars
end

-- Prénom seul : « Drakotan Hurlesang », « Drakotan-Royaume », « Drakotan- » → « Drakotan »
function ns.FirstName(n) return (tostring(n or ""):match("^([^%- ]+)")) or tostring(n or "") end
-- Ce nom (membre de la guilde, « Prénom Nom ») est-il l'un de tes personnages ? Sert à ne pas lister tes
-- personnages deux fois (une fois comme toi ou ton reroll, une fois comme membre de la guilde).
-- Fiche à ce nom complet, ou ton personnage connecté : oui. Personnage gardé au prénom seul (pas reconnecté depuis
-- la lecture du nom complet) : même prénom ET même classe, et aucun de tes personnages déjà connu sous un nom
-- complet avec ce prénom. Un autre joueur de la guilde qui a le même prénom qu'un de tes personnages n'est pas toi.
function ns:IsMyCharName(name, class)
  if not (ns.isStr(name) and self.db) then return false end
  local chars = self:MyChars()
  local short = ns.ShortName(name)
  if chars[name] or chars[short] then return true end
  local own = self.PlayerFullName and self:PlayerFullName()
  if ns.isStr(own) and own:find(" ", 1, true) then
    if own == short then return true end
  end
  if not class then
    local d = self:GuildDB()
    local m = d and (d.members[name] or d.members[fullName(short)])
    class = m and m.class or nil
  end
  local f = ns.FirstName(name)
  local candidate = false
  for k, c in pairs(chars) do
    local ks = tostring(k)
    if ns.FirstName(ks) == f then
      if ks:find(" ", 1, true) then return false end
      if not (class and type(c) == "table" and c.class and c.class ~= class) then candidate = true end
    end
  end
  if candidate and ns.isStr(own) and own:find(" ", 1, true) and ns.FirstName(own) == f then return false end
  return candidate
end

local function esc(s) return (tostring(s or ""):gsub("[%^~\n|]", "")) end

---------------------------------------------------------------------------
-- Liste de la guilde (roster du jeu)
---------------------------------------------------------------------------
local roster, rosterT, rosterComplete = {}, 0, false
-- Race et sexe d'un membre, même sans l'addon (GetPlayerInfoByGUID, d'après le numéro du personnage donné par la liste)
local faces = {}
function ns.GuildFace(name)
  local g = (roster[name] or {}).guid
  if not ns.isStr(g) then return nil end
  if not faces[g] then
    local ok, _, _, _, race, sex = pcall(GetPlayerInfoByGUID or function() end, g)
    if ok and ns.isStr(race) and race ~= "" then faces[g] = { race, ns.isNum(sex) and sex or 2 } end
  end
  if faces[g] then return faces[g][1], faces[g][2] end
end
function ns:GuildRoster()
  if GetTime() - rosterT < 5 and next(roster) then return roster end
  rosterT = GetTime()
  -- Pendant un boss, le jeu cache la liste de la guilde aux addons : on garde la dernière lue
  local okL, hidden = pcall(C_ChatInfo and C_ChatInfo.InChatMessagingLockdown or function() end)
  if okL and hidden == true and next(roster) then return roster end
  wipe(roster)
  rosterComplete = false
  if not (IsInGuild and IsInGuild()) or not GetNumGuildMembers then return roster end
  local n = GetNumGuildMembers() or 0
  local count = 0
  if GetGuildRosterInfo then
    for i = 1, n do
      local ok, name, rank, rankIndex, level, _, zone, note, _, online, status, class, _, _, _, _, _, guid = pcall(GetGuildRosterInfo, i)
      if ok and ns.isStr(name) then
        local full = fullName(name)
        roster[full] = { raw = name, rank = rank, rankIndex = rankIndex, level = level, zone = zone, note = note, online = online, class = class, guid = guid,
          status = status, idx = i } -- (status : 1 absent, 2 occupé ; idx : sa dernière connexion, lue à l'affichage)
        count = count + 1
      end
    end
  elseif C_Club and C_Club.GetGuildClubId and C_Club.GetClubMembers and C_Club.GetMemberInfo then
    -- GetGuildRosterInfo n'est pas documentée pour Forever : la liste de guilde de Blizzard y lit C_Club
    -- (Blizzard_Communities/GuildRoster.lua). guildRankOrder 1 = maître de guilde (rankIndex 0 de l'ancienne API).
    local okC, club = pcall(C_Club.GetGuildClubId)
    local okM, ids = pcall(C_Club.GetClubMembers, okC and club or nil)
    local P = Enum and Enum.ClubMemberPresence or {}
    local inGame = { [P.Online or 1] = true, [P.Away or 4] = true, [P.Busy or 5] = true }
    for _, id in ipairs(okC and club and okM and type(ids) == "table" and ids or {}) do
      local ok, m = pcall(C_Club.GetMemberInfo, club, id)
      if ok and type(m) == "table" and ns.isStr(m.name) then
        local class
        if m.classID and C_CreatureInfo and C_CreatureInfo.GetClassInfo then
          local okI, ci = pcall(C_CreatureInfo.GetClassInfo, m.classID)
          class = okI and type(ci) == "table" and ci.classFile or nil
        end
        roster[fullName(m.name)] = { raw = m.name, rank = m.guildRank, rankIndex = ns.isNum(m.guildRankOrder) and m.guildRankOrder - 1 or 99,
          level = m.level, zone = m.zone, note = m.memberNote, online = inGame[m.presence] or false, class = class, guid = m.guid,
          status = m.presence == (P.Away or 4) and 1 or m.presence == (P.Busy or 5) and 2 or 0,
          last = ns.isNum(m.lastOnlineHour) and { m.lastOnlineYear, m.lastOnlineMonth, m.lastOnlineDay, m.lastOnlineHour } or nil }
        count = count + 1
      end
    end
    n = math.max(n, count)
  end
  -- Complète seulement si le client a donné tous les membres (hors ligne compris)
  rosterComplete = n > 0 and count == n
  -- Ta zone à toi : la vraie. Celle de la liste du jeu reste parfois celle d'avant (Orgrimmar au milieu du cratère d'Un'Goro)
  local me = roster[ns.GuildMe and ns.GuildMe() or ""]
  local here = GetRealZoneText and GetRealZoneText()
  -- Les autres : leur position partagée, sinon la liste, sans le nom anglais que Forever ajoute entre parenthèses
  for name, r in pairs(roster) do
    if r.online then
      local z = ns.GuildMapZoneOf and ns.GuildMapZoneOf(name)
      if z then r.zone = z elseif ns.isStr(r.zone) and ns.NoParen then r.zone = ns.NoParen(r.zone) end
    end
  end
  if me and ns.isStr(here) and here ~= "" then me.zone = ns.NoParen and ns.NoParen(here) or here end
  return roster
end
-- Liste de la guilde complète (hors ligne compris) lors de la dernière lecture ?
function ns.GuildRosterComplete() return rosterComplete end

-- Fiches des membres encore dans la guilde. Un membre parti est ignoré dès que la liste de la guilde est
-- complète, et sa fiche est supprimée après 30 jours sans nouvelles.
function ns:GuildMembers()
  local d = self:GuildDB()
  if not d then return {} end
  local r = self:GuildRoster()
  if not rosterComplete then return d.members end
  local out, old = {}, time() - 30 * 86400
  for name, m in pairs(d.members) do
    if r[name] then out[name] = m
    elseif (m.seen or 0) < old then d.members[name] = nil end
  end
  return out
end

-- Accès faisable maintenant ? « open » (instance ouverte), « soon » (ouvre dans les 14 jours, avec la date)
-- ou « closed » (pas encore ouverte sur Forever)
local ATT_ZONE = { brd = 1584, dm = 2557, strat = 2017, scholo = 2057, ubrs = 1583, mc = 2717, ony = 2159, bwl = 2677, naxx = 3456,
  aqual = 2717, dalkey = 16544, sceptre = 3428, celebras = 2100, maillet = 1176,
  scarlet = 9007962, daltome = 16544, barrow = 16871 }
ns.ATT_ZONE = ATT_ZONE -- (décor de la page : HubAcces.lua)
local ATT_BY_KEY
-- Accès d'une seule faction (aucun aujourd'hui) : jamais montré à l'autre (une guilde n'a qu'une faction)
function ns.AttuneForMe(a)
  return not (a and a.side) or not UnitFactionGroup or UnitFactionGroup("player") == a.side
end
function ns:AttuneState(key)
  if not ATT_BY_KEY then ATT_BY_KEY = {}; for _, a in ipairs(ns.ATTUNEMENTS) do ATT_BY_KEY[a.key] = a end end
  if not ns.AttuneForMe(ATT_BY_KEY[key]) then return "closed" end
  local zid = ATT_ZONE[key]
  if not zid or not self.InstanceOpen then return "open" end
  local ok, open, when = pcall(self.InstanceOpen, self, zid)
  -- Instance à ailes ou sans objet connu (nil) : considérée ouverte
  if not ok or open == nil or open then return "open" end
  if when and when ~= "9999-12-31" then
    local y, mo, d = when:match("^(%d+)-(%d+)-(%d+)$")
    local t = y and time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = 12 })
    if t and t - time() <= 14 * 86400 then return "soon", when end
  end
  return "closed"
end

-- Texte de la double spé d'une fiche : « double spé : Précision » (l'autre spé que celle active), ou nil
function ns.DualSpecText(m)
  if not (m and m.dual) then return nil end
  local other = m.specs and m.specs[m.dual == 1 and 2 or 1]
  if other and other ~= "" then return "double spé : " .. other end
  return "double spé (autre spé pas encore vue)"
end

-- « Chasseur – Maîtrise des bêtes » → « Maîtrise des bêtes » (le tiret long est sur 3 octets : recherche simple)
function ns.SpecOnly(s)
  if not ns.isStr(s) then return s end
  for _, sep in ipairs({ " – ", " - " }) do
    local i = s:find(sep, 1, true)
    if i then return s:sub(i + #sep) end
  end
  return s
end

-- Spécialisations de chaque classe (noms français des arbres)
ns.CLASS_SPECS = { WARRIOR = { "Armes", "Fureur", "Protection" }, PALADIN = { "Sacré", "Protection", "Vindicte" },
  HUNTER = { "Maîtrise des bêtes", "Précision", "Survie" }, ROGUE = { "Assassinat", "Combat", "Finesse" },
  PRIEST = { "Discipline", "Sacré", "Ombre" }, SHAMAN = { "Élémentaire", "Amélioration", "Restauration" },
  MAGE = { "Arcanes", "Feu", "Givre" }, WARLOCK = { "Affliction", "Démonologie", "Destruction" },
  DRUID = { "Équilibre", "Combat farouche", "Restauration" } }

-- Icônes officielles des spécialisations (icônes des onglets de talents du jeu), dans l'ordre de CLASS_SPECS
local SPEC_ICONS = {
  WARRIOR = { "Ability_Rogue_Eviscerate", "Ability_Warrior_InnerRage", "INV_Shield_06" },
  PALADIN = { "Spell_Holy_HolyBolt", "Spell_Holy_DevotionAura", "Spell_Holy_AuraOfLight" },
  HUNTER = { "Ability_Hunter_BeastTaming", "Ability_Marksmanship", "Ability_Hunter_SwiftStrike" },
  ROGUE = { "Ability_Rogue_Eviscerate", "Ability_BackStab", "Ability_Stealth" },
  PRIEST = { "Spell_Holy_WordFortitude", "Spell_Holy_HolyBolt", "Spell_Shadow_ShadowWordPain" },
  SHAMAN = { "Spell_Nature_Lightning", "Spell_Nature_LightningShield", "Spell_Nature_MagicImmunity" },
  MAGE = { "Spell_Holy_MagicalSentry", "Spell_Fire_FireBolt02", "Spell_Frost_FrostBolt02" },
  WARLOCK = { "Spell_Shadow_DeathCoil", "Spell_Shadow_Metamorphosis", "Spell_Shadow_RainOfFire" },
  DRUID = { "Spell_Nature_StarFall", "Ability_Racial_BearForm", "Spell_Nature_HealingTouch" },
}
-- Icône de la spé principale d'une fiche (MS, sinon spé active) ; nil si inconnue
function ns.SpecIcon(m, class)
  if not m then return nil end
  class = class or m.class
  local names, icons = ns.CLASS_SPECS[class or ""], SPEC_ICONS[class or ""]
  if not (names and icons) then return nil end
  local spec = m.ms or (m.specs and m.specs[1]) or ns.SpecOnly(m.spec)
  for i, n in ipairs(names) do if n == spec then return "Interface\\Icons\\" .. icons[i] end end
  return nil
end

-- « MS : Maîtrise des bêtes · OS : Précision » ; sans MS connue : la spé active de la fiche
function ns.SpecLine(m)
  if not m then return nil end
  local ms = m.ms or (m.specs and m.specs[1])
  local os = m.os or (m.dual and m.specs and m.specs[2]) or nil
  if ms and ms ~= "" then
    -- OS seulement quand elle est connue (elle s'ajoute dès qu'elle est validée)
    return "MS : " .. ms .. ((os and os ~= "" and os ~= ms) and (" · OS : " .. os) or "")
  end
  return m.spec
end

-- Choix de ta MS / OS (« ms » ou « os ») : gardé et envoyé à la guilde
function ns:SetMySpec(kind, name)
  local rec = self:UpdateMyRecord()
  if kind == "os" and name and name == rec.ms then return end
  rec.msManual = true
  if kind == "ms" then rec.ms = name; if rec.os == name then rec.os = nil end
  else rec.os = name end
  self:GuildBroadcastMe(1)
  self:RefreshHub("guild")
end

-- Membres + tes personnages de cette guilde (ta propre fiche n'est pas dans la liste reçue des autres)
function ns:GuildMembersAndMe()
  local out = {}
  for n, m in pairs(self:GuildMembers()) do out[n] = m end
  local g = guildName()
  for n, rec in pairs(self:MyChars()) do
    if rec.guild == g and not out[n] and not tostring(n):find("%-$") then out[n] = rec end
  end
  return out
end

function ns:IsOfficer(full)
  local d = self:GuildDB()
  local r = self:GuildRoster()[full or me()]
  return r and d and r.rankIndex <= (d.officerRank or 1) or false
end

-- Rang des officiers : réglé par le maître de guilde seul (rang 0), diffusé à toute la guilde
function ns:CanSetOfficerRank()
  local r = self:GuildRoster()[me()]
  return r ~= nil and r.rankIndex == 0
end

---------------------------------------------------------------------------
-- Collecte de ta fiche
---------------------------------------------------------------------------
-- Renvoie la liste et « complete » (faux si une catégorie repliée de l'onglet Compétences en cache une partie)
local function scanProfessions()
  local out, complete = {}, true
  local function add(name, rank, max)
    local n = profName(name)
    if n then out[#out + 1] = { n = n, r = rank or 0, m = max or 0, s = ns.ProfessionSpec and ns:ProfessionSpec(n) or nil } end
  end
  if GetProfessions and GetProfessionInfo then
    -- métier 1, métier 2, archéologie, pêche, cuisine, secourisme : chacun peut manquer (pas d'ipairs)
    local r = { pcall(GetProfessions) }
    if r[1] then
      for i = 2, 7 do
        if r[i] then local ok2, name, _, rank, max = pcall(GetProfessionInfo, r[i]); if ok2 then add(name, rank, max) end end
      end
    end
  end
  if #out == 0 then
    for _, s in ipairs(ns.SkillLines()) do
      if s.header then
        if not s.expanded then complete = false end
      else add(s.name, s.rank, s.max) end
    end
  -- Crochetage des voleurs : une compétence, pas un métier pour le jeu ; lu dans la fenêtre Compétences
  elseif select(2, UnitClass("player")) == "ROGUE" then
    for _, s in ipairs(ns.SkillLines()) do
      if not s.header and profName(s.name) == "Crochetage" then add(s.name, s.rank, s.max) end
    end
  end
  return out, complete and #out > 0
end

local function questDone(id)
  if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
    local ok, v = pcall(C_QuestLog.IsQuestFlaggedCompleted, id); if ok and v then return true end
  end
  if IsQuestFlaggedCompleted then local ok, v = pcall(IsQuestFlaggedCompleted, id); if ok and v then return true end end
  return false
end
-- Clé d'accès : dans tes sacs ou ta banque ; une clé que tu as eue compte encore (certaines sont utilisées ou détruites)
local function keysHad()
  if not (ns.db and ns.ConfortChar) then return nil end
  local c = ns.ConfortChar()
  c.keysHad = c.keysHad or {}
  return c.keysHad
end
local function hasItem(id)
  local had = keysHad()
  if had and had[id] then return true end
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not f then return false end
  local ok, n = pcall(f, id, true)
  if ok and (n or 0) > 0 then
    if had then had[id] = true end
    return true
  end
  return false
end

local function questInLog(id)
  if C_QuestLog and C_QuestLog.IsOnQuest then
    local ok, v = pcall(C_QuestLog.IsOnQuest, id); if ok and v then return true end
  end
  if GetQuestLogIndexByID then local ok, v = pcall(GetQuestLogIndexByID, id); if ok and (v or 0) > 0 then return true end end
  return false
end

-- Quête du journal dont les objectifs sont accomplis : il ne reste qu'à la rendre (29/12/2026, capture : « ne suit pas
-- l'évolution en direct ? j'ai déjà tué Clairvoyant mais pas encore ramené la quête » ; l'étape disait « Dans ton journal »)
local function questReady(id)
  local Q = C_QuestLog
  for _, fn in ipairs({ Q and Q.ReadyForTurnIn or false, Q and Q.IsComplete or false }) do
    if fn then
      local ok, v = pcall(fn, id)
      if ok and v == true then return true end
    end
  end
  return false
end
-- Le journal de quêtes bouge : la page des harmonisations suit, si elle est affichée
do
  local w = CreateFrame("Frame")
  for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN" }) do pcall(w.RegisterEvent, w, e) end
  w:SetScript("OnEvent", function() if ns.RefreshHubSoon then ns:RefreshHubSoon("attune") end end)
end

-- Étapes de la chaîne pour la faction du joueur (nil : accès sans chaîne de quêtes, clé ramassée en jeu)
function ns:AttuneSteps(a)
  local s = a.steps
  if not s then return nil end
  if s[1] then return s end
  local fac = UnitFactionGroup and UnitFactionGroup("player")
  return s[fac] or s.Alliance
end
-- Titre d'une étape : le nôtre, ou celui que donne le jeu (quêtes propres à Forever, sans titre français dans nos
-- sources ; « en » en attendant que le jeu l'envoie)
function ns.AttStepName(st)
  if st.t then return st.t end
  if not st.q then return st.en or "?" end
  local name = st.fr and st.en and ns.FrEn(st.fr, st.en) or st.en -- (en attendant que le jeu donne le titre)
  return ns.QuestTitle and ns.QuestTitle(st.q[1], name) or name or ("Quête n° " .. tostring(st.q[1]))
end

-- Progression du joueur dans un accès : { done, reached, total, steps = { { step, state = "done"|"log"|"todo", ready } }, next }
-- (ready : étape du journal dont les objectifs sont accomplis, à rendre)
-- « reached » : dernière étape terminée (les étapes d'avant comptent comme faites, sauf celles à faire dans
-- n'importe quel ordre, qui ne comptent que si elles sont terminées)
function ns:AttuneProgress(a)
  local steps = self:AttuneSteps(a) or {}
  local function stepDone(st)
    if st.item then return hasItem(st.item) end
    if st.rep then return (self:FactionStanding(st.rep[1]) or 0) >= st.rep[2] end
    for _, id in ipairs(st.q) do if questDone(id) then return true end end
    return false
  end
  local function stepInLog(st) for _, id in ipairs(st.q or {}) do if questInLog(id) then return true end end return false end
  local doneFlags, reached = {}, 0
  for i, st in ipairs(steps) do
    doneFlags[i] = stepDone(st)
    -- (une réputation se gagne aussi sans la chaîne : elle ne dit rien des étapes d'avant)
    if doneFlags[i] and not st.opt and not st.rep then reached = i end
  end
  local res = { reached = reached, total = #steps, steps = {} }
  for i, st in ipairs(steps) do
    local state = (doneFlags[i] or (i < reached and not st.par and not st.opt)) and "done" or (stepInLog(st) and "log" or "todo")
    local ready = false
    if state == "log" then for _, id in ipairs(st.q or {}) do if questInLog(id) and questReady(id) then ready = true end end end
    res.steps[i] = { step = st, state = state, ready = ready }
    if state ~= "done" and not st.opt and not res.next then res.next = i end
  end
  local done = #steps > 0 and res.next == nil
  for _, q in ipairs(a.quests or {}) do if questDone(q) then done = true end end
  for _, it in ipairs(a.items or {}) do if hasItem(it) then done = true end end
  res.done = done
  -- Accès obtenu (dernière quête ou objet possédé) : toute la chaîne est faite, sauf ses étapes facultatives
  if done then
    res.reached, res.next = res.total, nil
    for _, x in ipairs(res.steps) do if not x.step.opt then x.state = "done" end end
  end
  res.count = 0
  for _, x in ipairs(res.steps) do if x.state == "done" then res.count = res.count + 1 end end
  return res
end

-- Accès obtenus et nombre d'étapes faites par accès (publiés à la guilde)
function ns:DetectAttunements()
  local out, steps = {}, {}
  for _, a in ipairs(ns.ATTUNEMENTS) do
    local p = self:AttuneProgress(a)
    out[a.key] = p.done
    steps[a.key] = p.count
  end
  return out, steps
end

-- Équipement porté, pour la fiche façon armurerie : « objet.enchantement » des emplacements 1 à 19, séparés par
-- des virgules (vide = emplacement vide)
local GEAR_SLOTS = 19
local function myGear()
  local t = {}
  for slot = 1, GEAR_SLOTS do
    local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
    local id, ench
    if ns.isStr(link) then id, ench = link:match("item:(%d+):?(%d*)") end
    t[slot] = id and (id .. "." .. ((ench and ench ~= "") and ench or "0")) or ""
  end
  return table.concat(t, ",")
end
-- Apparence portée, transmogrifications actives comprises, pour les aperçus 3D de la guilde : un personnage de scène
-- invisible habillé comme toi (SetModelByUnit("player")) en donne la liste par emplacement (GetItemTransmogInfoList :
-- apparence, apparence secondaire, illusion), comme le bouton « lien » de la cabine d'essayage de Forever
-- (Blizzard_SharedXMLGame/DressUpModelFrameMixin.lua). Gardée par personnage, envoyée dans la fiche (28e champ) ;
-- chez les autres, l'aperçu la remet avec SetItemTransmogInfo (DressUpItemTransmogInfoList, DressUpFrames.lua).
-- Format : par emplacement 1 à 19, « apparence » ou « apparence.illusion[.secondaire] », vide si rien.
local function lookString(list)
  if type(list) ~= "table" then return nil end
  local t, any = {}, false
  for slot = 1, GEAR_SLOTS do
    local info = list[slot]
    local a = type(info) == "table" and ns.isNum(info.appearanceID) and info.appearanceID > 0 and info.appearanceID < 1e7
      and math.floor(info.appearanceID) or 0
    local i = (a > 0 and ns.isNum(info.illusionID) and info.illusionID > 0) and math.floor(info.illusionID) or 0
    local s = (a > 0 and ns.isNum(info.secondaryAppearanceID) and info.secondaryAppearanceID > 0) and math.floor(info.secondaryAppearanceID) or 0
    if a > 0 then any = true end
    t[slot] = a == 0 and "" or (i > 0 or s > 0) and (a .. "." .. i .. (s > 0 and ("." .. s) or "")) or tostring(a)
  end
  return any and table.concat(t, ",") or nil
end
ns._LookString = lookString
-- Apparence d'une fiche, emplacement -> { a, i, s } (nil si la fiche n'en a pas)
function ns.ParseLook(s)
  if not ns.isStr(s) or s == "" then return nil end
  local out, slot, any = {}, 0, false
  for part in (s .. ","):gmatch("([^,]*),") do
    slot = slot + 1
    if slot > GEAR_SLOTS then break end
    local a, i, sec = part:match("^(%d+)%.?(%d*)%.?(%d*)$")
    a = tonumber(a)
    if a and a > 0 and a < 1e7 then
      out[slot] = { a = a, i = tonumber(i) or 0, s = tonumber(sec) or 0 }
      any = true
    end
  end
  return any and out or nil
end
-- Tenue lue trop tôt (01/01/2027 : un membre sans vêtements, sa fiche ne donnait que son casque) : des pièces visibles
-- portées, combien n'ont pas d'apparence. Collier, anneaux, bijoux et tabard ne comptent pas.
local SEEN = { 1, 3, 5, 6, 7, 8, 9, 10, 15, 16 }
function ns.LookGaps(look, gear)
  local n, gaps = 0, 0
  for _, s in ipairs(SEEN) do
    local g = gear and gear[s]
    if g and (g.id or 0) > 0 then n = n + 1; if not (look and look[s]) then gaps = gaps + 1 end end
  end
  return gaps, n
end
-- Apparence d'une fiche, sauf si elle est à moitié vide : son équipement la remplace
function ns.RecordLook(rec)
  local look = ns.ParseLook(rec.look)
  if not look then return nil end
  local gaps, n = ns.LookGaps(look, ns.ParseGear(rec.gear))
  if n >= 3 and gaps * 2 > n then return nil end
  return look
end
local function wornGear()
  local t = {}
  for _, s in ipairs(SEEN) do local ok, id = pcall(GetInventoryItemID, "player", s); if ok and ns.isNum(id) then t[s] = { id = id } end end
  return t
end
local function wornLooks()
  ns.db.wornLook = ns.db.wornLook or {}
  return ns.db.wornLook
end
local function myLook()
  local s = ns.db and wornLooks()[ns.charKey or "?"]
  return ns.isStr(s) and s or ""
end
local lookScene, lookActor
function ns:ReadWornLook()
  if not (self.db and CreateFrame and guildName()) then return end
  if not lookScene then
    local ok, ms = pcall(CreateFrame, "ModelScene", nil, UIParent)
    if not ok or type(ms) ~= "table" then return end
    lookScene = ms
    ms:SetSize(1, 1); ms:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -10, -10); ms:SetAlpha(0)
    local okA, a = pcall(ms.CreateActor, ms)
    lookActor = okA and a or nil
    ns._LookScene = ms
  end
  if not lookActor then return end
  lookScene:Show()
  -- (forme normale, pour un druide transformé : ses objets restent visibles)
  if not pcall(lookActor.SetModelByUnit, lookActor, "player", false, true, false, true) then lookScene:Hide() return end
  local waited = 0
  lookScene:SetScript("OnUpdate", function(sc, el)
    waited = waited + (el or 0)
    local ok, list = pcall(lookActor.GetItemTransmogInfoList, lookActor)
    local s = ok and lookString(list)
    -- (le personnage s'habille pièce par pièce : on attend la dernière, trois secondes au plus)
    local gaps, n = 0, 0
    if s then gaps, n = ns.LookGaps(ns.ParseLook(s), wornGear()) end
    if not (s and gaps == 0 or waited > 3) then return end
    sc:SetScript("OnUpdate", nil); sc:Hide()
    if n >= 3 and gaps * 2 > n then s = nil end -- (à moitié vide : la lecture précédente reste)
    if not s or wornLooks()[ns.charKey or "?"] == s then return end
    wornLooks()[ns.charKey or "?"] = s
    -- Fiche mise à jour et renvoyée (après le combat) ; vitrine ouverte redessinée
    ns:RecordSoon(10)
    if ns.RefreshHubSoon then pcall(ns.RefreshHubSoon, ns, "guild") end
  end)
end
do
  -- Relue à la connexion, après un changement d'équipement et après une transmogrification ; changements d'arme en
  -- combat : une seule lecture, à la sortie
  local f, pending, waiting = CreateFrame("Frame"), false, false
  for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "TRANSMOGRIFY_SUCCESS", "PLAYER_REGEN_ENABLED" }) do pcall(f.RegisterEvent, f, ev) end
  f:SetScript("OnEvent", function(_, event, login, reload)
    if event == "PLAYER_ENTERING_WORLD" and not (login or reload) then return end
    if event == "PLAYER_REGEN_ENABLED" and not waiting then return end
    if pending then return end
    pending = true
    C_Timer.After(2, function()
      pending = false
      -- (testé ici : le combat peut commencer pendant ces 2 s)
      waiting = (InCombatLockdown and InCombatLockdown()) and true or false
      if not waiting then pcall(ns.ReadWornLook, ns) end
    end)
  end)
end
-- JcJ : victoires honorables (à vie) et rang (0 = aucun ; rang de Forever, voir ns:PvPRank) : « hk.rang »
local function myPvP()
  local hk, rank = 0, 0
  if GetPVPLifetimeStats then local ok, a = pcall(GetPVPLifetimeStats); if ok and ns.isNum(a) then hk = math.floor(a) end end
  if ns.PvPRank then local ok, r = pcall(ns.PvPRank, ns); if ok and ns.isNum(r) then rank = math.floor(r) end end
  return hk .. "." .. rank
end
ns._MyPvP = myPvP
-- Équipement d'une fiche, emplacement -> { id, ench } (nil si la fiche n'en a pas)
function ns.ParseGear(s)
  if not ns.isStr(s) or s == "" then return nil end
  local out, slot = {}, 0
  for part in (s .. ","):gmatch("([^,]*),") do
    slot = slot + 1
    local id, ench = part:match("^(%d+)%.(%d+)$")
    if id then out[slot] = { id = tonumber(id), ench = tonumber(ench) } end
  end
  return out
end

-- Fiche de ce personnage (mise à jour à chaque connexion / changement)
function ns:UpdateMyRecord()
  local g = guildName()
  local chars = self:MyChars()
  local key = me()
  -- Ancienne fiche au prénom seul (avant la lecture du nom complet de Forever) : fusionnée dans la fiche
  -- au nom complet, et le choix « principal » suit
  -- (anciennes clés : « Drakotan » et « Drakotan- », d'avant la lecture du nom complet)
  local first = UnitName("player")
  for _, short in ipairs({ first, first and (first .. "-") }) do
    if short and key ~= short and chars[short] and (chars[short].class == select(2, UnitClass("player"))) then
      local old = chars[short]
      chars[short] = nil
      if not chars[key] then chars[key] = old
      else
        -- Fiche au prénom seul plus récente (MS / OS, note, accès corrigés pendant que le nom complet n'était pas
        -- lu) : ses valeurs l'emportent ; sinon elle ne fait que compléter
        local newer = (old.t or 0) > (chars[key].t or 0)
        for k, v in pairs(old) do if newer or chars[key][k] == nil then chars[key][k] = v end end
      end
      for gk, m in pairs(self.db.mains or {}) do if m == short then self.db.mains[gk] = key end end
    end
    -- Même chose dans la liste des membres de la guilde (ta fiche reçue sous l'ancien nom)
    local d = short and key ~= short and self:GuildDB()
    if d and d.members[short] and d.members[short].class == select(2, UnitClass("player")) then d.members[short] = nil end
  end
  local rec = chars[key] or {}
  chars[key] = rec
  local _, class = UnitClass("player")
  local _, race = UnitRace("player")
  local prevLevel = rec.level
  rec.class, rec.race, rec.level, rec.guild = class, race, UnitLevel("player"), g
  rec.fac = UnitFactionGroup and UnitFactionGroup("player") or rec.fac
  rec.sex = UnitSex and UnitSex("player") or nil
  -- Familier (chasseur, démoniste) : son apparence, pour la vitrine 3D (Pet.lua)
  rec.pet = ns.MyPetLook and ns:MyPetLook() or nil
  -- Date d'arrivée au niveau maximum (vue en direct) : sert à choisir le personnage principal
  local maxLvl = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
  if (rec.level or 0) >= maxLvl and prevLevel and prevLevel < maxLvl and not rec.lvlMaxAt then rec.lvlMaxAt = time() end
  rec.spec = self:GetProfile().name
  -- Double spécialisation (niveau 40, chez le maître de classe) : nombre de jeux de talents, celui qui est actif,
  -- et la spé vue sur chacun (l'autre est connue dès que tu as changé de spé une fois avec l'addon)
  local function call(f) if not f then return nil end local okc, v = pcall(f); return okc and tonumber(v) or nil end
  local S = C_SpecializationInfo
  local nGroups = call(GetNumSpecGroups) or call(GetNumTalentGroups) or 1
  local active = call(S and S.GetActiveSpecGroup) or call(GetActiveTalentGroup) or call(GetActiveSpecGroup) or 1
  rec.specs = rec.specs or {}
  for k, v in pairs(rec.specs) do if type(v) == "string" and v:byte(1) and v:byte(1) >= 128 and v:byte(1) < 192 then rec.specs[k] = nil end end
  if rec.ms and rec.ms:byte(1) and rec.ms:byte(1) >= 128 and rec.ms:byte(1) < 192 then rec.ms = nil end
  if rec.os and rec.os:byte(1) and rec.os:byte(1) >= 128 and rec.os:byte(1) < 192 then rec.os = nil end
  rec.specs[active] = ns.SpecOnly(rec.spec)
  rec.dual = nGroups >= 2 and active or nil
  if nGroups < 2 then rec.specs = { [1] = rec.specs[active] } end
  -- Spé principale (MS) et secondaire (OS) : choisies dans « Ma fiche », sinon les deux jeux de talents
  if not rec.msManual then
    rec.ms = rec.specs[1] or rec.specs[active]
    rec.os = rec.dual and rec.specs[2] or nil
  end
  -- Avancement de l'équipement : celui de la spé principale (le rôle montré à la guilde). Dans la spé secondaire
  -- (un druide soigneur passé en chat…), le meilleur des deux : l'équipement porté mesuré pour la MS, ou la valeur
  -- gardée la dernière fois que tu jouais ta MS (son équipement est alors dans tes sacs)
  local activeKey = self:GetProfileKey()
  local msKey = ns.ProfileKeyOfSpec(class, rec.ms, activeKey) or activeKey
  local tree = ns._TreeOfKey
  local inMS = msKey == activeKey or (tree and tree(msKey) ~= nil and tree(msKey) == tree(activeKey))
  local ok, p = pcall(self.Progress, self, msKey, true)
  if ok and p and self:BisMode() == "pvp" and rec.pct then rec.ilvl = p.ilvl -- (choix JcJ : la dernière mesure JcE reste)
  elseif ok and p then
    rec.ilvl = p.ilvl
    -- Valeur gardée spé par spé (mesurée quand la spé était jouée)
    rec.pctBy = type(rec.pctBy) == "table" and rec.pctBy or {}
    if inMS then rec.pct = p.pct; rec.pctBy[msKey] = math.floor(p.pct * 10 + 0.5) / 10
    else rec.pct = math.max(p.pct, tonumber(rec.pctBy[msKey]) or 0) end
  end
  -- Rôle : celui de la MS (et celui de l'OS, affiché dans « Ma fiche »)
  rec.role = ns.RoleOfSpec(rec.ms or rec.specs[active], rec.spec) or rec.role or DEFAULT_ROLE[class] or "D"
  rec.roleOS = rec.os and ns.RoleOfSpec(rec.os, rec.spec) or nil
  -- Fiches déjà gardées (tes autres personnages, membres reçus d'anciennes versions) : rôle d'après leur MS
  for _, r in pairs(chars) do if r ~= rec then r.role = ns.CharRole(r) end end
  local gdb = g and self.GuildDB and self:GuildDB()
  if gdb and gdb.members then for _, m in pairs(gdb.members) do m.role = ns.CharRole(m) end end
  local profs, complete = scanProfessions()
  if not complete then
    -- Lecture partielle : les métiers déjà connus et absents de la lecture sont gardés
    local seen = {}
    for _, p in ipairs(profs) do seen[p.n] = true end
    for _, p in ipairs(rec.profs or {}) do if not seen[p.n] then profs[#profs + 1] = p end end
  end
  rec.profs = profs
  rec.recipes = rec.recipes or {}
  -- Métier abandonné (lecture complète des métiers) : ses recettes ne sont plus partagées avec la guilde, et ce
  -- personnage n'est plus compté parmi ceux qui savent les fabriquer
  if complete then
    local have = {}
    for _, p in ipairs(profs) do have[p.n] = true end
    for pn in pairs(rec.recipes) do if profName(pn) == pn and not have[pn] then rec.recipes[pn] = nil end end
    local ck = self.charKey or "?"
    for _, c in pairs(self.db.crafts or {}) do
      if type(c) == "table" and type(c.by) == "table" and c.by[ck] and ns.isStr(c.p) and profName(c.p) == c.p and not have[c.p] then c.by[ck] = nil end
    end
  end
  rec.attAuto, rec.attStep = self:DetectAttunements()
  rec.gear, rec.pvp = myGear(), myPvP()
  rec.pvpw = ns.PvPShare and ns:PvPShare(rec) or rec.pvpw
  rec.runs = ns.RunBestsString and ns.RunBestsString() or rec.runs
  rec.ach = ns.AchievementShare and ns.AchievementShare() or rec.ach
  rec.fun = ns.FunShare and ns.FunShare() or rec.fun
  rec.look = myLook()
  rec.saves = ns.MySaves and ns:MySaves() or rec.saves
  rec.cdStr = self.CooldownString and self:CooldownString() or ""
  rec.attManual = rec.attManual or {}
  -- Disponibilités : passage au calendrier (l'ancienne grille devient celle de la semaine en cours), semaines
  -- passées oubliées, grilles de 3 créneaux passées à 6 ; « avail » = la semaine en cours en 3 créneaux (pour les
  -- versions précédentes)
  if rec.weeks == nil and ns.isStr(rec.avail) and rec.avail:find("1", 1, true) then rec.weeks = { [ns.WeekKey(0)] = rec.avail } end
  rec.weeks = trimWeeks(rec.weeks) or {}
  rec.avail = downgradeGrid(rec.weeks[ns.WeekKey(0)])
  rec.t = time()
  -- Principal du compte dans cette guilde : le premier personnage arrivé au niveau maximum, toujours choisi seul
  -- (l'ancien bouton « Définir comme principal » est retiré, son choix aussi)
  self.db.mains = self.db.mains or {}
  self.db.mainsManual = nil
  if g then
    local auto = self:AutoMain(g)
    if auto then self.db.mains[g] = auto end
    if not self.db.mains[g] then self.db.mains[g] = key end
  end
  return rec
end

local function attOf(rec, k)
  local m = rec.attManual and rec.attManual[k]
  if m ~= nil then return m end
  return rec.attAuto and rec.attAuto[k] or false
end
ns.AttOf = attOf

---------------------------------------------------------------------------
-- Recettes : lues quand tu ouvres la fenêtre de métier
---------------------------------------------------------------------------
local function anyTrue(fns)
  for _, fn in ipairs(fns) do
    if fn then
      local ok, v = pcall(fn)
      if ok and v and v ~= "" then return true end
    end
  end
  return false
end
-- Fenêtre de métier d'un autre (lien du chat, recettes de la guilde ou d'un membre, artisan PNJ) : « learned » y
-- décrit l'autre, pas toi (Professions.InLocalCraftingMode, interface de Blizzard)
local function externalTradeSkill()
  local T = C_TradeSkillUI
  return T ~= nil and anyTrue({ T.IsTradeSkillLinked or false, T.IsTradeSkillGuild or false,
    T.IsTradeSkillGuildMember or false, T.IsNPCCrafting or false })
end
-- Filtre ou recherche en cours dans la fenêtre : elle ne montre qu'une partie de tes recettes
local function filteredTradeSkill()
  local T = C_TradeSkillUI
  return T ~= nil and anyTrue({ T.GetRecipeItemNameFilter or false, T.GetOnlyShowMakeableRecipes or false,
    T.GetOnlyShowSkillUpRecipes or false, T.AreAnyInventorySlotsFiltered or false, T.AnyRecipeCategoriesFiltered or false })
end
function ns:ScanRecipes()
  if externalTradeSkill() then return end
  local rec = self:MyChars()[me()]
  if not rec then return end
  local prof, list, ids, names = nil, {}, nil, nil
  if C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo and C_TradeSkillUI.GetBaseProfessionInfo then
    ids, names = {}, {}
    local ok, info = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
    prof = ok and info and profName(info.professionName)
    for _, rid in ipairs(ns.RecipeIDs()) do
      local ok3, ri = pcall(C_TradeSkillUI.GetRecipeInfo, rid)
      if ok3 and ri and ri.learned then
        -- (fiche de la recette : lue une fois par session, Crafting.lua ; illisible : la recette est comptée quand même)
        local ok4, c = pcall(ns.RecipeParts, rid)
        list[#list + 1] = ok4 and c and c.item and ("i" .. c.item) or ("s" .. rid)
        ids[#ids + 1] = rid; names[#ids] = ri.name
      end
    end
  end
  local whole = #list > 0 and not filteredTradeSkill() -- toutes tes recettes sont dans la liste
  if #list == 0 and GetNumTradeSkills and GetTradeSkillLine then
    prof = profName((GetTradeSkillLine()))
    for i = 1, GetNumTradeSkills() or 0 do
      local _, _, kind = pcall(GetTradeSkillInfo, i)
      if kind and kind ~= "header" and kind ~= "subheader" then
        local link = GetTradeSkillItemLink and GetTradeSkillItemLink(i)
        local id = link and link:match("item:(%d+)")
        local sp = link and link:match("enchant:(%d+)")
        if id then list[#list + 1] = "i" .. id elseif sp then list[#list + 1] = "s" .. sp end
      end
    end
  end
  if #list == 0 and GetNumCrafts and GetCraftDisplaySkillLine then
    prof = profName((GetCraftDisplaySkillLine()))
    for i = 1, GetNumCrafts() or 0 do
      local okI, _, _, kind = pcall(GetCraftInfo, i)
      if okI and kind ~= "header" then
        local link = GetCraftItemLink and GetCraftItemLink(i)
        local sp = link and (link:match("enchant:(%d+)") or link:match("spell:(%d+)"))
        local id = link and link:match("item:(%d+)")
        if id then list[#list + 1] = "i" .. id elseif sp then list[#list + 1] = "s" .. sp end
      end
    end
  end
  if prof and #list > 0 then
    rec.recipesT = rec.recipesT or {}
    rec.recipesT[prof] = time()
    local old = rec.recipes[prof]
    -- Versions précédentes : les recettes d'une fenêtre ouverte par un lien du chat ont pu s'ajouter aux tiennes.
    -- La première liste complète de chaque métier remplace donc l'ancienne, une seule fois.
    rec.recipesOwn = rec.recipesOwn or {}
    local replace = whole and not rec.recipesOwn[prof]
    if replace then
      rec.recipesOwn[prof] = true
      -- (ScanCraftReagents, plus bas, remet ton nom sur les recettes lues)
      local ck = self.charKey or "?"
      for _, c in pairs(self.db.crafts or {}) do
        if type(c) == "table" and type(c.by) == "table" and c.p == prof then c.by[ck] = nil end
      end
    end
    -- Les filtres et les catégories repliées de la fenêtre de métier en cachent une partie : on fusionne
    -- avec la liste déjà connue au lieu de l'écraser (une recette apprise ne s'oublie pas)
    local seen = {}
    for _, c in ipairs(list) do seen[c] = true end
    for c in (replace and "" or old or ""):gmatch("[^,]+") do if not seen[c] then seen[c] = true; list[#list + 1] = c end end
    table.sort(list)
    local new = table.concat(list, ",")
    if old ~= new then
      rec.recipes[prof] = new
      self:GuildBroadcastMe(5)
    end
  end
  -- Composants de chaque recette (coût de fabrication)
  if prof and self.ScanCraftReagents then pcall(self.ScanCraftReagents, self, prof, ids, names) end
end

---------------------------------------------------------------------------
-- Recettes : lues quand le joueur ouvre lui-même sa fenêtre de métier (TRADE_SKILL_SHOW, voir Main.lua).
-- L'addon n'ouvre jamais un métier tout seul : C_TradeSkillUI.OpenTradeSkill exige une action du joueur
-- (warcraft.wiki.gg/wiki/API_C_TradeSkillUI.OpenTradeSkill). Un rappel dit d'ouvrir les métiers pas encore lus.
---------------------------------------------------------------------------
-- Le jeu ne donne les recettes que fenêtre ouverte : si un métier à recettes n'a encore rien partagé,
-- un message dit simplement de l'ouvrir une fois (au plus une fois par jour)
local NO_RECIPES = { ["Herboristerie"] = true, ["Dépeçage"] = true, ["Minage"] = false, ["Pêche"] = true, ["Secourisme"] = true, ["Cuisine"] = true,
  ["Crochetage"] = true }
function ns:RecipeReminder()
  if not (ns:ConfortOn("recipesSay") and ns.ShareOn("shareRecipes")) then return end
  local rec = self:MyChars()[me()]
  if not rec then return end
  self.db.recipeHint = self.db.recipeHint or {}
  local missing = {}
  for _, p in ipairs(rec.profs or {}) do
    if p.n and not NO_RECIPES[p.n] and not (rec.recipes and rec.recipes[p.n]) then missing[#missing + 1] = p.n end
  end
  if #missing == 0 then return end
  local key = me() .. "|" .. table.concat(missing, ",")
  if (self.db.recipeHint[key] or 0) > time() - 86400 then return end
  self.db.recipeHint[key] = time()
  ns.NoticeAuto("recipesSay", "Guilde : ouvre une fois ta fenêtre de " .. table.concat(missing, " et de ") .. " pour partager tes recettes avec la guilde (le jeu ne les donne que fenêtre ouverte).")
end

-- Ancien nom (/wfo recettes) : plus aucune ouverture automatique, seulement le rappel des métiers à ouvrir
function ns:AutoScanRecipes(force)
  if force and self.db then self.db.recipeHint = nil end
  pcall(self.RecipeReminder, self)
end

---------------------------------------------------------------------------
-- Annuaire des métiers de la guilde (fourni par le jeu) : métiers et niveaux de tous les membres,
-- y compris ceux qui n'ont pas l'addon. Les recettes, elles, ne viennent que des membres qui ont l'addon.
---------------------------------------------------------------------------
-- Forever : la liste de guilde de Blizzard montre les métiers de chaque membre d'après C_Club (profession1Name,
-- profession1Rank, profession2… : Blizzard_Communities/CommunitiesMemberList.lua) ; l'ancienne liste en secours.
local function clubTradeSkills()
  local out = {}
  local C = C_Club
  if not (C and C.GetGuildClubId and C.GetClubMembers and C.GetMemberInfo) then return out end
  local okC, club = pcall(C.GetGuildClubId)
  local okM, ids = pcall(C.GetClubMembers, okC and club or nil)
  for _, id in ipairs(okC and club and okM and type(ids) == "table" and ids or {}) do
    local ok, m = pcall(C.GetMemberInfo, club, id)
    if ok and type(m) == "table" and ns.isStr(m.name) then
      for _, k in ipairs({ "profession1", "profession2" }) do
        local p = ns.isStr(m[k .. "Name"]) and profName(m[k .. "Name"])
        if p then
          local who = fullName(m.name)
          out[who] = out[who] or {}
          table.insert(out[who], { n = p, r = tonumber(m[k .. "Rank"]) or 0, m = 0 })
        end
      end
    end
  end
  return out
end

function ns:ReadGuildTradeSkills()
  local d = self:GuildDB()
  if not d then return false end
  local out, current = {}, nil
  local n = (GetNumGuildTradeSkill and GetGuildTradeSkillInfo and GetNumGuildTradeSkill()) or 0
  for i = 1, n do
    local r = { pcall(GetGuildTradeSkillInfo, i) }
    if r[1] then
      local skillID, collapsed, _, headerName, _, _, _, playerName, playerFull, class, online, _, skill = r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9], r[10], r[11], r[12], r[13], r[14]
      if headerName then
        current = profName(headerName)
        if collapsed and ExpandGuildTradeSkillHeader then pcall(ExpandGuildTradeSkillHeader, skillID) end
      elseif current and (playerFull or playerName) then
        local who = fullName(playerFull or playerName)
        out[who] = out[who] or {}
        table.insert(out[who], { n = current, r = tonumber(skill) or 0, m = 0 })
      end
    end
  end
  if not next(out) then out = clubTradeSkills() end
  if next(out) then
    d.gameProfs, d.gameProfsT = out, time(); self:RefreshHubSoon("guild")
    C_Timer.After(3, function() pcall(ns.QueryGuildSpecs, ns) end)
  end
  return next(out) ~= nil
end

function ns:QueryGuildTradeSkills()
  if QueryGuildRecipes then pcall(QueryGuildRecipes) end
  C_Timer.After(2, function() pcall(ns.ReadGuildTradeSkills, ns) end)
end

-- Membres et métiers réunis : ceux de l'addon, complétés par l'annuaire du jeu pour les autres
function ns:GuildProfessions()
  local d = self:GuildDB()
  local res = {}
  if not d then return res end
  for name, m in pairs(self:GuildMembersAndMe()) do
    for _, p in ipairs(m.profs or {}) do res[#res + 1] = { name = name, n = p.n, r = p.r, s = p.s, recipes = m.recipes and m.recipes[p.n], addon = true } end
  end
  local have = {}
  for _, x in ipairs(res) do have[x.name .. "|" .. x.n] = true end
  for name, profs in pairs(d.gameProfs or {}) do
    for _, p in ipairs(profs) do
      if not have[name .. "|" .. p.n] then res[#res + 1] = { name = name, n = p.n, r = p.r, s = d.gameSpecs and d.gameSpecs[name] and d.gameSpecs[name][p.n] } end
    end
  end
  return res
end

---------------------------------------------------------------------------
-- Sérialisation
---------------------------------------------------------------------------
-- Fiche : nom^classe^race^niv^spé^rôle^ilvl^pct^principal^accès^dispo^note^t^version^métiers^étapes
-- (« étapes », ajouté en 3.5 : nombre d'étapes faites de chaque accès, « 3,0,16… » ; les versions précédentes s'arrêtent
-- aux 15 premiers champs et l'ignorent)
local function attString(rec)
  local s = {}
  for _, a in ipairs(ns.ATTUNEMENTS) do s[#s + 1] = attOf(rec, a.key) and "1" or "0" end
  return table.concat(s)
end
local function attStepString(rec)
  local s = {}
  for _, a in ipairs(ns.ATTUNEMENTS) do s[#s + 1] = tostring(math.floor(tonumber(rec.attStep and rec.attStep[a.key]) or 0)) end
  return table.concat(s, ",")
end
ns.AttStepString = attStepString
-- Les mêmes, entre membres d'un groupe (AccesGroupe.lua)
function ns.AttEncode(rec) return attString(rec) .. "~" .. attStepString(rec) end
function ns.AttDecode(s)
  local att = {}
  for i, a in ipairs(ns.ATTUNEMENTS) do att[a.key] = s:sub(i, i) == "1" end
  return att
end
-- (nombres seulement, bornés à la longueur de la chaîne ; nil : absents, versions avant 3.5)
function ns.AttStepDecode(s)
  if not (s and s:match("^[%d,]+$")) then return nil end
  local out, i = {}, 0
  for n in (s .. ","):gmatch("(%d*),") do
    i = i + 1
    local a = ns.ATTUNEMENTS[i]
    if not a then break end
    local steps = a.steps and (a.steps[1] and a.steps or a.steps.Alliance) or {}
    local maxN = math.max(#steps, (a.steps and a.steps.Horde and #a.steps.Horde) or 0)
    out[a.key] = math.min(tonumber(n) or 0, maxN)
  end
  return out
end
-- Spécialisations de métier (19e champ, 3.8) : « métier=spé,… » ; ignoré par les versions plus anciennes
local function profSpecString(rec)
  local t = {}
  for _, p in ipairs(rec.profs or {}) do if ns.isStr(p.s) and p.s ~= "" then t[#t + 1] = esc(p.n) .. "=" .. esc(p.s) end end
  return table.concat(t, ",")
end
-- Empreinte d'une liste de recettes : courte (« hachage.longueur »), pour savoir sans la recevoir si la copie
-- qu'on a est à jour. Modulo 2^31 - 1 : reste un entier signé 32 bits (string.format %x du client).
local function recipeSig(list)
  if not ns.isStr(list) or list == "" then return nil end
  local h = 5381
  for i = 1, #list do h = (h * 33 + list:byte(i)) % 2147483647 end
  return string.format("%x.%d", h, #list)
end
ns.RecipeSig = recipeSig
-- Empreintes des recettes (25e champ, 3.9.3) : « métier=empreinte,… » ; ignoré par les versions plus anciennes
local function recipeSigString(rec)
  local t = {}
  for prof, list in pairs(rec.recipes or {}) do
    local s = recipeSig(list)
    if s and profName(prof) == prof then t[#t + 1] = esc(prof) .. "=" .. s end
  end
  table.sort(t)
  return table.concat(t, ",")
end
-- Semaines envoyées : « lundi:grille,… » ; « - » = calendrier vide. old : grilles de 3 créneaux (champ 23, lu par
-- les versions d'avant 3.9.4), sinon de 6 créneaux (champ 26)
local function weeksString(rec, old)
  local t = {}
  for k, v in pairs(trimWeeks(rec.weeks) or {}) do t[#t + 1] = k .. ":" .. (old and downgradeGrid(v) or v) end
  table.sort(t)
  if #t == 0 then return rec.weeks and "-" or "" end
  return table.concat(t, ",")
end
-- « ver » : version de l'addon du membre (fiche transmise pour un autre), sinon la nôtre
local function encodeRecord(name, rec, main, ver)
  local profs = {}
  for _, p in ipairs(rec.profs or {}) do profs[#profs + 1] = esc(p.n) .. ":" .. (p.r or 0) .. ":" .. (p.m or 0) end
  ver = ver or (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or ""
  return table.concat({ name, rec.class or "", rec.race or "", rec.level or 0, esc(rec.spec), rec.role or "D",
    string.format("%.1f", rec.ilvl or 0), string.format("%.0f", rec.pct or 0), main or "", attString(rec),
    downgradeGrid(ns.AvailOf(rec, ns.WeekKey(0))), esc(rec.note), rec.t or 0, ver, table.concat(profs, ","), attStepString(rec),
    rec.gear or "", rec.pvp or "", profSpecString(rec), rec.cdStr or "",
    -- Double spé (21e champ, 3.9) : « actif:spé1;spé2 » ; vide sans double spé
    rec.dual and (rec.dual .. ":" .. esc((rec.specs or {})[1] or "") .. ";" .. esc((rec.specs or {})[2] or "")) or "",
    -- Spé principale et secondaire (22e champ) : « MS;OS »
    (rec.ms or rec.os) and (esc(rec.ms or "") .. ";" .. esc(rec.os or "")) or "",
    -- Disponibilités par semaine (23e champ, 3.9.2) : « lundi:grille,… » ; « - » = calendrier vide (3 créneaux)
    weeksString(rec, true),
    -- Sexe du personnage (24e champ, 3.9.3) : 2 homme, 3 femme ; sert à l'aperçu 3D des membres
    rec.sex or "",
    -- Empreintes des listes de recettes (25e champ, 3.9.3) : l'arrivant ne redemande que celles qui lui manquent
    recipeSigString(rec),
    -- Disponibilités par semaine en créneaux de 3 h (26e champ, 3.9.4) : 6 créneaux par jour
    weeksString(rec),
    -- Familier (27e champ, 3.9.5) : « apparence.scène.nom » ; vide sans familier
    (type(rec.pet) == "table" and ns.isNum(rec.pet.d)) and (math.floor(rec.pet.d) .. "." .. math.floor(rec.pet.s or 0) .. "." .. esc(rec.pet.n)) or "",
    -- Apparence portée, transmogrifications comprises (28e champ, 3.9.5) : voir lookString
    ns.isStr(rec.look) and rec.look or "",
    -- Raids déjà faits cette semaine (29e champ, 3.9.8) : voir ns.EncodeSaves ; vide : pas encore lus
    ns.EncodeSaves and ns.EncodeSaves(rec.saves) or "",
    -- JcJ : points de rang et semaine en cours (30e champ, après la 3.9.9) : voir ns:PvPShare
    ns.isStr(rec.pvpw) and rec.pvpw or "",
    -- Records des donjons (31e champ, après la 3.10.3) : voir ns.RunBestsString ; classement de vitesse de la guilde
    ns.isStr(rec.runs) and rec.runs or "",
    -- Hauts faits de FORGEVER (32e champ) : « points.nombre » ; vide sans l'option
    ns.isStr(rec.ach) and rec.ach or "",
    -- Records pour rire (33e champ) : les compteurs du jeu, voir ns.FunShare ; vide sans l'option
    ns.isStr(rec.fun) and rec.fun or "" }, "^")
end
-- Texte reçu : sans « | » (codes d'affichage du jeu) ni caractères de contrôle, longueur bornée ; vide → nil
local function clean(v, n)
  if type(v) ~= "string" then return nil end
  v = v:gsub("[|%c]", "")
  if #v > n then
    -- Coupé entre deux lettres : un caractère accentué (2 à 4 octets) n'est jamais coupé en deux
    v = v:sub(1, n):gsub("[\192-\255][\128-\191]*$", function(t)
      local b = t:byte(1)
      return #t < (b >= 240 and 4 or b >= 224 and 3 or 2) and "" or t
    end)
  end
  return v ~= "" and v or nil
end
ns.GuildClean = clean
-- Nombre reçu : fini et dans les bornes, sinon nil
local function num(v, lo, hi)
  local x = tonumber(v)
  if not x or x ~= x or x < lo or x > hi then return nil end
  return x
end
-- Disponibilités reçues : semaines gardées seulement si la date et la grille sont valides ; nil = version sans calendrier
local function decodeWeeks(s)
  if not ns.isStr(s) or s == "" or #s > 400 then return nil end
  local w = {}
  for k, v in s:gmatch("(%d%d%d%d%-%d%d%-%d%d):([01]+)") do if #v == 21 or #v == ns.AVAIL_N then w[k] = v end end
  return trimWeeks(w) or {}
end
local function decodeRecord(s)
  local f = { strsplit("^", s) }
  if #f < 15 then return nil end
  local att = ns.AttDecode(f[10])
  local profs = {}
  for p in (f[15] or ""):gmatch("[^,]+") do
    local n, r, m = p:match("^(.-):(%d+):(%d+)$")
    if n and #profs < 12 then profs[#profs + 1] = { n = clean(n, 40) or "?", r = math.min(tonumber(r) or 0, 999), m = math.min(tonumber(m) or 0, 999) } end
  end
  -- Étapes faites (16e champ, absent des versions avant 3.5) : nombres seulement, bornés à la longueur de la chaîne
  local attStep = ns.AttStepDecode(f[16])
  -- Équipement (17e champ, 3.5) : « objet.enchantement » × 19 au plus ; JcJ (18e) : « hk.rang » ; sinon ignorés
  local gear = f[17]
  if not (gear and gear:match("^[%d.,]*$") and select(2, gear:gsub(",", "")) < GEAR_SLOTS and #gear <= 19 * 14) then gear = nil end
  local pvp = f[18] and f[18]:match("^%d+%.%d+$") and #f[18] <= 16 and f[18] or nil
  if f[19] and #f[19] <= 200 then
    for pair in f[19]:gmatch("[^,]+") do
      local pn, ps = pair:match("^(.-)=(.+)$")
      for _, p in ipairs(profs) do if p.n == pn and ps and #ps <= 40 then p.s = clean(ps, 40) end end
    end
  end
  -- Champs reçus d'un autre joueur : classe et rôle connus, nombres bornés, textes sans codes d'affichage
  if not (ns.CLASS_SPECS[f[2]] and f[1] ~= "" and #f[1] <= 60) then return nil end
  local dual = f[21] and tonumber((f[21]:match("^([12]):"))) or nil
  -- Spés : 60 octets (jusqu'à la 3.9.4, 30 : « Chasseur – Maîtrise des bêtes » en fait 33, et arrivait coupée)
  local specs = dual and { clean(f[21]:match("^%d:([^;]*)"), 60), clean(f[21]:match(";(.*)$"), 60) } or nil
  local ms = f[22] and clean(f[22]:match("^([^;]*)"), 60) or nil
  local os = f[22] and clean(f[22]:match(";(.*)$"), 60) or nil
  if os and os == ms then os = nil end
  local avail = f[11] and f[11]:match("^[01]+$") and #f[11] <= 21 and f[11] or ""
  -- Empreintes des recettes (25e champ) : métiers connus seulement, 12 au plus. Champ présent mais vide : aucune
  -- liste de recettes ; complet (rsigAll) : tous les métiers qui en ont une y sont
  local rsig, nsig, rsigAll = nil, 0, false
  if f[25] and #f[25] <= 400 then
    rsig, rsigAll = {}, true
    for pn, s in f[25]:gmatch("([^,=]+)=(%x+%.%d+)") do
      nsig = nsig + 1
      if nsig > 12 then rsigAll = false; break end
      if profName(pn) == pn and #s <= 16 then rsig[pn] = s else rsigAll = false end
    end
  end
  -- Familier (27e champ) : numéro d'affichage et scène bornés, nom sans codes d'affichage
  local pet
  local pd, ps, pn = (f[27] or ""):match("^(%d+)%.(%d+)%.(.*)$")
  if pd and #f[27] <= 60 and num(pd, 1, 1e7) then pet = { d = tonumber(pd), s = num(ps, 1, 1e6), n = clean(pn, 30) } end
  local rec = { class = f[2], race = clean(f[3], 24), level = num(f[4], 1, 70), spec = clean(f[5], 60),
    role = ns.RoleOfSpec(ms or (specs and specs[1]) or clean(f[5], 60), clean(f[5], 60)) or (ns.ROLES[f[6] or ""] and f[6] or nil),
    ilvl = num(f[7], 0, 400), pct = num(f[8], 0, 200),
    main = clean(f[9], 60), att = att, avail = avail, note = clean(f[12], 200) or "",
    t = num(f[13], 0, 4e9) or 0,
    ver = clean(f[14], 12), profs = profs, attStep = attStep, gear = gear ~= "" and gear or nil, pvp = pvp,
    -- Temps de recharge des fabrications (20e champ, 3.9) : « clé:échéance,… »
    cds = ns.ParseCooldownString and ns.ParseCooldownString(f[20]) or nil,
    dual = dual, specs = specs, ms = ms, os = os, weeks = decodeWeeks(f[26]) or decodeWeeks(f[23]), sex = num(f[24], 2, 3),
    rsig = rsig, rsigAll = rsigAll or nil, pet = (f[2] == "HUNTER" or f[2] == "WARLOCK") and pet or nil,
    -- Apparence portée (28e champ) : gardée seulement si elle se lit, longueur bornée
    look = (ns.isStr(f[28]) and #f[28] <= 400 and ns.ParseLook(f[28])) and f[28] or nil,
    -- Raids déjà faits cette semaine (29e champ) ; nil : version plus ancienne, on ne sait pas
    saves = ns.DecodeSaves and ns.DecodeSaves(f[29]) or nil,
    -- Points de rang et semaine JcJ (30e champ) : gardés seulement s'ils se lisent
    pvpw = (ns.ParsePvPShare and ns.ParsePvPShare(f[30])) and f[30] or nil,
    -- Records des donjons (31e champ) : gardés seulement s'ils se lisent
    runs = (ns.ParseRunBests and ns.ParseRunBests(f[31])) and f[31] or nil,
    -- Hauts faits (32e champ) : gardés seulement s'ils se lisent
    ach = (ns.ParseAchievementShare and ns.ParseAchievementShare(f[32])) and f[32] or nil,
    -- Records pour rire (33e champ) : gardés seulement s'ils se lisent
    fun = (ns.ParseFunShare and ns.ParseFunShare(f[33])) and f[33] or nil }
  ns.FixSpecs(rec)
  return clean(f[1], 60), rec
end
ns._GuildRecordCodec = { encode = encodeRecord, decode = decodeRecord } -- (tests)

-- Sortie : id^raid^date^chef^note^t^annulée
local function encodeEvent(e)
  return table.concat({ e.id, esc(e.raid), e.date or 0, e.by or "", esc(e.note), e.t or 0, e.cancel and 1 or 0, e.sr or "" }, "^")
end
ns._encodeEvent = encodeEvent -- (Reservations.lua : réservations permises à chacun, 8e champ)

---------------------------------------------------------------------------
-- Envoi : file d'attente (le serveur limite les messages d'addon) et découpage en morceaux
---------------------------------------------------------------------------
-- Débit : rafale de 8 messages au plus, puis 1 par seconde. Numéro de départ aléatoire : après un /reload,
-- les morceaux d'un ancien envoi incomplet ne se mélangent pas aux nouveaux.
local queue, sending, msgId = {}, false, math.random(0, 998)
local BURST = 8
local tokens, tokensT = BURST, 0
-- Réponse du jeu quand il verrouille le chat des addons (rencontre, JcJ), et messages gardés au plus pendant ce temps
local LOCKDOWN = Enum and Enum.SendAddonMessageResult and Enum.SendAddonMessageResult.AddOnMessageLockdown or 11
local HOLD_MAX = 400
local QUEUE_MAX = 1200 -- hors verrouillage : garde-fou (une publication complète et 60 fiches transmises en font moins)
local pump
local function later(delay) C_Timer.After(delay, function() pump(delay) end) end
-- Trop de messages : les plus anciens partent, en entier (jamais la suite d'un message déjà entamé)
local function trimQueue(max)
  local from = (queue[1] and queue[1].group and queue[1].group.begun) and 2 or 1
  if from == 2 then while queue[from] and queue[from].group == queue[1].group do from = from + 1 end end
  while #queue > max and queue[from] do
    local group = queue[from].group
    repeat table.remove(queue, from) until not group or not queue[from] or queue[from].group ~= group
  end
end
-- Chat verrouillé : la file est gardée telle quelle pour la reprise
local function holdQueue()
  -- Message long déjà entamé : repris au premier morceau, sous un nouveau numéro (celui qui reçoit oublie les
  -- morceaux au bout de 30 s : la suite seule ne lui servirait à rien)
  local m = queue[1]
  if m.group and m.i > 1 then
    msgId = (msgId % 999) + 1
    for i = #m.group, 1, -1 do
      local x = m.group[i]
      x.text = (x.text:gsub("^(%d+~M~)%d+", "%1" .. msgId))
      if i < m.i then table.insert(queue, 1, x) end
    end
  end
  -- Positions sur la carte : seule la dernière a encore un sens (« h », partage coupé, n'est donc jamais perdu)
  local seen
  for i = #queue, 1, -1 do
    if queue[i].kind == "L" then
      if seen then table.remove(queue, i) end
      seen = true
    end
  end
  trimQueue(HOLD_MAX)
end
-- « waited » : délai qu'on vient d'attendre (crédité même si GetTime n'a pas avancé)
pump = function(waited)
  if #queue == 0 then sending = false return end
  sending = true
  local t = GetTime()
  -- 1 message regagné par seconde écoulée
  tokens = math.min(BURST, tokens + math.max(t - tokensT, waited or 0)); tokensT = t
  if tokens < 1 then later(1 - tokens) return end
  -- Réponse commune (sendWhenTurn) : décidée seulement maintenant ; ses messages prennent sa place en tête de file
  while queue[1] and queue[1].run do
    local rest = queue
    local job = table.remove(rest, 1)
    queue = {}
    pcall(job.run)
    for i = 1, #rest do queue[#queue + 1] = rest[i] end
  end
  if #queue == 0 then sending = false return end
  local m = queue[1]
  local fn = (C_ChatInfo and C_ChatInfo.SendAddonMessage) or SendAddonMessage
  if fn and IsInGuild and IsInGuild() then
    local ok, res = pcall(fn, PREFIX, m.text, "GUILD")
    -- Chat des addons verrouillé par le jeu : rien n'est perdu, nouvel essai dans 10 s
    if ok and res == LOCKDOWN then holdQueue(); later(10) return end
    -- Refus du client (false, ou un code autre que 0 = Enum.SendAddonMessageResult.Success) : le message
    -- reste en tête de file et on réessaie 1 s plus tard (5 essais au plus)
    if ok and (res == false or (type(res) == "number" and res ~= 0)) and m.tries < 5 then
      m.tries = m.tries + 1
      tokens = 0
      later(1)
      return
    end
  end
  table.remove(queue, 1)
  if m.group then m.group.begun = true end
  tokens = tokens - 1
  later(0.2)
end
-- De quoi parle un message : fiche d'un personnage, ses recettes d'un métier, un onglet de la banque, une sortie
local SUBJECT = { P = "^[^%^]*", R = "^[^%^]*%^[^%^]*", K = "^", G = "^[^%^]*", E = "^[^%^]*", S = "^[^%^]*", B = "^[^%^]*", O = "^" }
-- Même sujet encore en attente : le plus récent suffit (des arrivées répétées empilaient les mêmes fiches pendant des
-- heures). Identique : gardé à sa place ; changé (ou « last » : à renvoyer après ce qui le précède) : l'ancien sort.
-- Un message déjà entamé finit de partir. Vrai : rien à ajouter.
local function alreadyQueued(subject, body, last)
  for i = 1, #queue do
    local m = queue[i]
    if m.subject == subject and not (m.group and m.group.begun) then
      if m.body == body and not last then return true end
      local group = m.group
      repeat table.remove(queue, i) until not group or not queue[i] or queue[i].group ~= group
      return false
    end
  end
  return false
end
-- Envoi sur le canal caché de la guilde
local function send(kind, payload, last)
  local body = kind .. "~" .. payload
  local subject = SUBJECT[kind] and kind .. "~" .. (payload:match(SUBJECT[kind]) or "") or nil
  if subject and alreadyQueued(subject, body, last) then return end
  if #body <= 250 then
    queue[#queue + 1] = { text = PROTO .. "~" .. body, tries = 0, kind = kind, subject = subject, body = body }
  else
    msgId = (msgId % 999) + 1
    local n = math.ceil(#body / CHUNK)
    local group = {}
    for i = 1, n do
      group[i] = { text = PROTO .. "~M~" .. msgId .. "~" .. i .. "~" .. n .. "~" .. body:sub((i - 1) * CHUNK + 1, i * CHUNK), tries = 0, group = group, i = i, subject = subject, body = body }
      queue[#queue + 1] = group[i]
    end
  end
  trimQueue(QUEUE_MAX)
  if not sending then pump() end
end
ns._guildSend = send
-- Réponse qu'un seul membre doit donner (fiches des absents, prix de l'hôtel des ventes) : fn décide et envoie quand son
-- tour arrive dans la file. Mise en file tout de suite, l'annonce partait derrière les fiches et la banque, trop tard
-- pour retenir les autres membres.
local function sendWhenTurn(fn)
  queue[#queue + 1] = { run = fn }
  if not sending then pump() end
end
ns._guildSendWhenTurn = sendWhenTurn

---------------------------------------------------------------------------
-- Publication
---------------------------------------------------------------------------
local pendingMe, pendingFull
local sentRecipes = {} -- listes de recettes déjà envoyées pendant cette session
local sentRec = {}     -- fiches déjà envoyées pendant cette session : celle d'un reroll inchangé ne repart pas
local pendingAlts      -- quelqu'un vient d'arriver : toutes les fiches repartent
-- Réglage « Partager ta fiche avec la guilde »
local function recordShared() return not (ns.opts and ns.opts.recordShare == false) end
ns._RecordShared = recordShared
-- Les parties de ta fiche, chacune à ton choix (01/01/2027, Réglages › Guilde) : une partie coupée part vide, et les
-- autres l'oublient. Chez toi rien ne change : tes propres pages gardent tout.
function ns.ShareOn(key) return recordShared() and (not ns.ConfortRow or not ns.ConfortRow(key) or ns:Confort(key) ~= false) end
local PARTS = { shareRecipes = { "recipes" }, shareWeek = { "saves", "cdStr" }, shareRuns = { "runs" }, sharePvp = { "pvp", "pvpw" }, shareAch = { "ach" } }
local function sendable(rec)
  local out = rec
  for key, fields in pairs(PARTS) do
    if not ns.ShareOn(key) then
      if out == rec then out = {}; for k, v in pairs(rec) do out[k] = v end end
      for _, f in ipairs(fields) do out[f] = nil end
    end
  end
  return out
end
ns._ShareSendable = sendable -- (tests)
-- Retrait à envoyer (partage coupé) : au début de la session, quand le réglage change, quand quelqu'un arrive ;
-- pas à chaque changement d'équipement
local retractDue = true
local sharedAtLastSend -- réglage lors de la dernière publication de cette session
-- Publie tes personnages de cette guilde (après « delay » secondes, regroupé). Les listes de recettes ne
-- partent que si elles ont changé, ou toutes si « full » (réponse à quelqu'un qui arrive).
-- Réglage « Partager ta fiche » changé depuis la dernière publication : fiche envoyée, ou retrait, sans attendre
-- (rien encore publié dans cette session : la publication de la connexion appliquera le réglage)
function ns:GuildRecordShareChanged()
  if sharedAtLastSend ~= nil and sharedAtLastSend ~= recordShared() then self:GuildBroadcastMe(1, true) end
end

function ns:GuildBroadcastMe(delay, full)
  local g = guildName()
  if not g then return end
  if full then pendingFull = true end
  if pendingMe then return end
  pendingMe = true
  C_Timer.After(delay or 2, function()
    pendingMe = nil
    local all = pendingFull
    local every = all or pendingAlts
    pendingFull, pendingAlts = nil, nil
    -- Guilde quittée (ou changée) pendant l'attente : rien à publier
    local d = self:GuildDB()
    if not d or guildName() ~= g then return end
    local main = self.db.mains and self.db.mains[g]
    local roster = self:GuildRoster()
    -- Partage coupé : « U » retire nos fiches chez les autres (et chez un arrivant, à qui un autre membre
    -- pourrait transmettre une ancienne copie) ; rien d'autre ne part
    if not recordShared() then
      local names = {}
      for name, rec in pairs(self:MyChars()) do
        if rec.guild == g and (name == me() or roster[name]) and #names < 12 then names[#names + 1] = name end
      end
      sentRecipes, sentRec = {}, {}
      -- Fiches et recettes encore en attente : inutiles, et une fiche rallumée ensuite doit partir après le retrait
      for i = #queue, 1, -1 do
        local m = queue[i]
        if m.subject and m.subject:find("^[PR]~") and not (m.group and m.group.begun) then table.remove(queue, i) end
      end
      if #names > 0 and (retractDue or all) then send("U", time() .. "^" .. table.concat(names, ",")) end
      retractDue = false
    end
    sharedAtLastSend = recordShared()
    for name, rec in pairs(self:MyChars()) do
      if recordShared() and rec.guild == g and (name == me() or roster[name]) then
        local rec = sendable(rec) -- (ce que tu as choisi de montrer)
        local body, rk = encodeRecord(name, rec, main ~= name and main or nil), g .. "^" .. name
        if every or name == me() or sentRec[rk] ~= body then
          sentRec[rk] = body
          send("P", body)
        end
        for prof, list in pairs(rec.recipes or {}) do
          local key = g .. "^" .. name .. "^" .. prof
          if all or sentRecipes[key] ~= list then
            sentRecipes[key] = list
            send("R", name .. "^" .. prof .. "^" .. list, true) -- (toujours après la fiche)
          end
        end
        -- Métier déjà partagé qui n'a plus de recettes (abandonné, ou liste d'une fenêtre qui n'était pas la tienne, lue
        -- par une ancienne version) : liste vide, pour que la guilde ne te compte plus parmi ceux qui savent les faire.
        -- Les versions déjà installées l'acceptent (15/12/2026 : un chasseur montré enchanteur)
        for prof in pairs(rec.recipesT or {}) do
          if not (rec.recipes and rec.recipes[prof]) and profName(prof) == prof then
            local key = g .. "^" .. name .. "^" .. prof
            if all or sentRecipes[key] ~= "" then
              sentRecipes[key] = ""
              send("R", name .. "^" .. prof .. "^", true)
            end
          end
        end
      end
    end
    -- Copie locale de tes propres fiches
    for name, rec in pairs(self:MyChars()) do
      if rec.guild == g then
        local _, r = decodeRecord(encodeRecord(name, rec, main ~= name and main or nil))
        r.recipes = rec.recipes
        r.rsig, r.rsigAll = nil, nil
        r.seen = time()
        d.members[name] = r
      end
    end
    self:RefreshHub("guild")
  end)
end

-- Listes de recettes à redemander (« W ») : empreinte reçue dans une fiche ≠ copie qu'on a.
-- Regroupées par expéditeur, demandées après quelques secondes (les listes envoyées juste après la fiche
-- arrivent souvent entre-temps), et oubliées si un autre membre les a déjà demandées.
local want, wantPending = {}, false
local askedAt = {}  -- membre -> heure de sa dernière demande « Q » servie en entier
local answered = {} -- listes déjà renvoyées sur demande (une fois toutes les 20 s au plus)
local function wantRecipes(sender, name, prof, sig)
  want[sender] = want[sender] or {}
  want[sender][name .. "=" .. prof] = sig
  if wantPending then return end
  wantPending = true
  C_Timer.After(3 + math.random() * 3, function()
    wantPending = false
    local list = want
    want = {}
    local d = ns:GuildDB()
    if not d then return end
    for target, keys in pairs(list) do
      local ask = {}
      for key, s in pairs(keys) do
        local name, prof = key:match("^(.-)=(.+)$")
        local m = name and d.members[name]
        if m and (m.by == target or m.relayed == target) and recipeSig(m.recipes and m.recipes[prof]) ~= s and #ask < 24 then ask[#ask + 1] = key end
      end
      if #ask > 0 then
        table.sort(ask)
        send("W", target .. "^" .. table.concat(ask, ","))
      end
    end
  end)
end

-- Données communes renvoyées à un arrivant (sorties, tâches, banque) : un seul membre suffit.
-- On note ce qu'on entend passer, pour ne pas renvoyer ce qu'un autre vient de renvoyer.
local heard = { E = {}, T = {}, K = {}, Y = {}, N = {} }
function ns.GuildHeard(kind, id, t)
  local h = heard[kind]
  if h and id then h[id] = { at = GetTime(), t = tonumber(t) or 0 } end
end
-- Déjà renvoyé par un autre membre depuis « since », dans une version au moins aussi récente que « t » ?
function ns.GuildHeardSince(kind, id, t, since)
  local x = heard[kind] and heard[kind][id]
  return (x and x.at >= (since or 0) and x.t >= (tonumber(t) or 0)) and true or false
end

-- Fiches des membres hors ligne, transmises à celui qui arrive. Sans ça, chacun ne connaît que les membres
-- croisés en ligne depuis qu'il a l'addon : un joueur qui vient de l'installer voyait moins de métiers que les autres.
-- L'arrivant dit depuis quand il est à jour (« Q~2^banque^depuis ») ; un seul membre connecté répond : il annonce
-- (« N~arrivant^nombre^jusqu'à ») puis envoie (« V~auteur^fiche ») les fiches de membres hors ligne changées depuis,
-- 60 au plus (la suite à la connexion suivante). Les autres, entendant l'annonce, n'envoient rien.
-- Une fiche transmise n'en remplace qu'une plus ancienne, et la fiche envoyée par le membre lui-même l'emporte
-- toujours ensuite. Recettes : redemandées (« W ») au membre qui a transmis, vérifiées par leur empreinte.
local RELAY_MAX, RELAY_AGE, RELAY_MARGIN = 60, 90 * 86400, 3600
local relayPending = {}   -- arrivant -> { depuis } (réponse prévue)
local relayWant = {}      -- « perso=métier » -> empreinte attendue d'une liste de recettes transmise
local relayIn             -- transmission annoncée vers nous : { from, count, got, upto }
local relayAskT           -- heure de notre demande (« Q »)
local relaySynced = false -- tout reçu pendant cette session : à la déconnexion, on est à jour

local function cdString(cds)
  local t = {}
  for key, c in pairs(cds or {}) do
    if tostring(key):match("^[%a%d]+$") and type(c) == "table" and tonumber(c.e) then t[#t + 1] = key .. ":" .. math.floor(c.e) end
  end
  table.sort(t)
  return table.concat(t, ",")
end
-- Fiche reçue (décodée) remise au format d'envoi : accès (« att » reçu), temps de recharge, version du membre
local function relayPayload(name, m)
  local view = setmetatable({ attAuto = m.att, cdStr = cdString(m.cds) }, { __index = m })
  return (m.by or name) .. "^" .. encodeRecord(name, view, m.main, m.ver or "")
end

local function relayTo(target, since)
  local d = ns:GuildDB()
  if not (d and guildName()) then return end
  local roster = ns:GuildRoster()
  -- Liste de la guilde incomplète : on ne sait pas qui est hors ligne
  if not ns.GuildRosterComplete() or not roster[target] then return end
  local mine, list = ns:MyChars(), {}
  local floor = math.max(since, time() - RELAY_AGE)
  for name, m in pairs(d.members) do
    local r, pub = roster[name], m.by and roster[m.by]
    -- Membres hors ligne (ceux en ligne envoient leur fiche eux-mêmes), ni les nôtres, ni ceux de l'arrivant
    if r and not r.online and not (pub and pub.online) and not mine[name] and name ~= target and m.by ~= target
      and m.main ~= target and (m.t or 0) > floor and (m.t or 0) > (d.hushed and d.hushed[name] or 0) and ns.CLASS_SPECS[m.class or ""] then
      list[#list + 1] = name
    end
  end
  local function tOf(n) return d.members[n].t or 0 end
  table.sort(list, function(a, b) if tOf(a) ~= tOf(b) then return tOf(a) < tOf(b) end return a < b end)
  -- Trop de fiches : les plus anciennes d'abord, jusqu'à une date que l'arrivant reprendra la fois suivante
  local upto = 0
  if #list > RELAY_MAX then
    local cut = tOf(list[RELAY_MAX + 1])
    for i = #list, RELAY_MAX + 1, -1 do list[i] = nil end
    while #list > 1 and tOf(list[#list]) >= cut do list[#list] = nil end
    upto = tOf(list[#list])
  end
  send("N", target .. "^" .. #list .. "^" .. upto)
  -- Fiches retirées par leur joueur, dont on a entendu le retrait : qui l'a manqué cesse de les transmettre (« D »)
  local gone = {}
  for name, t in pairs(d.retracted or {}) do
    if #gone < 12 and roster[name] and not roster[name].online and ns.isNum(t) and t > time() - RELAY_AGE then gone[#gone + 1] = name .. "=" .. math.floor(t) end
  end
  table.sort(gone)
  if #gone > 0 then send("D", table.concat(gone, ",")) end
  for _, name in ipairs(list) do send("V", relayPayload(name, d.members[name])) end
end

-- « depuis » reçu d'un arrivant : réponse après un délai tiré au hasard, si personne ne l'a déjà annoncée
function ns:GuildRelayAsked(target, since)
  if not target or target == me() then return end
  since = math.max(0, math.floor(tonumber(since) or 0))
  local p = relayPending[target]
  if p then p.since = math.min(p.since, since) return end
  local qT = GetTime()
  relayPending[target] = { since = since }
  C_Timer.After(4 + math.random() * 12, function()
    local x = relayPending[target]
    relayPending[target] = nil
    if not x or ns.GuildHeardSince("N", target, 0, qT) then return end
    -- (vérifié encore au moment de l'envoi : un autre membre a pu l'annoncer pendant que la file se vidait)
    sendWhenTurn(function()
      if not ns.GuildHeardSince("N", target, 0, qT) then relayTo(target, x.since) end
    end)
  end)
end

-- Transmission reçue en entier : à jour jusqu'à « upto » (envoi partiel) ou jusqu'à notre demande
-- (jamais plus tard que notre demande : une annonce fausse bloquait la suite pour toujours)
local function relayDone()
  local d, x = ns:GuildDB(), relayIn
  relayIn = nil
  if not (d and x) then return end
  if (x.upto or 0) > 0 then d.relaySince = math.min(x.upto, relayAskT or time())
  else d.relaySince = math.max(d.relaySince or 0, (relayAskT or time()) - RELAY_MARGIN); relaySynced = true end
end
-- Heure envoyée avec « Q » : fiches changées depuis (0 = toutes)
local function relaySince()
  local d = ns:GuildDB()
  relayAskT = time()
  if d and (tonumber(d.relaySince) or 0) > relayAskT + 600 then d.relaySince = 0 end -- (abîmée par une annonce fausse : tout redemander)
  return math.max(0, math.floor(d and d.relaySince or 0))
end

-- Inscription à une sortie : id^statut(Y/M/N)^rôle^personnage
function ns:GuildSignup(id, status, char)
  local d = self:GuildDB()
  local e = d and d.events[id]
  if not e then return end
  char = char or me()
  local rec = self:MyChars()[char] or {}
  e.signups = e.signups or {}
  e.signups[me()] = { st = status, role = rec.role or "D", char = char, t = time() }
  send("S", id .. "^" .. status .. "^" .. (rec.role or "D") .. "^" .. char .. "^" .. time())
  self:RefreshHub("guild")
end

-- Création d'une sortie (officiers) : texte libre « MC samedi 21h note »
-- Jours reconnus : mots entiers seulement (« venez » ou « merci » ne sont pas des jours)
local DAY_WORDS = { lundi = 2, lun = 2, mardi = 3, mar = 3, mercredi = 4, mer = 4, jeudi = 5, jeu = 5,
  vendredi = 6, ven = 6, samedi = 7, sam = 7, dimanche = 1, dim = 1,
  -- Anglais (interface en anglais) : /wfo event MC saturday 9pm
  sunday = 1, sun = 1, monday = 2, mon = 2, tuesday = 3, tue = 3, wednesday = 4, wed = 4, thursday = 5, thu = 5,
  friday = 6, fri = 6, saturday = 7, sat = 7,
  -- Allemand, espagnol, portugais, russe (sans accents, ns.Fold)
  montag = 2, dienstag = 3, mittwoch = 4, donnerstag = 5, freitag = 6, samstag = 7, sonnabend = 7, sonntag = 1,
  lunes = 2, martes = 3, miercoles = 4, jueves = 5, viernes = 6, sabado = 7, domingo = 1,
  segunda = 2, terca = 3, quarta = 4, quinta = 5, sexta = 6,
  ["понедельник"] = 2, ["вторник"] = 3, ["среда"] = 4, ["среду"] = 4, ["четверг"] = 5, ["пятница"] = 6, ["пятницу"] = 6,
  ["суббота"] = 7, ["субботу"] = 7, ["воскресенье"] = 1 }
local TOMORROW = { demain = true, tomorrow = true, morgen = true, manana = true, amanha = true, ["завтра"] = true }
-- Un mot tel qu'il est rangé ci-dessus : minuscules, sans accents (le russe : première lettre comprise)
local CYR = { ["П"] = "п", ["В"] = "в", ["С"] = "с", ["Ч"] = "ч", ["З"] = "з" }
local function dayWord(w)
  w = ns.Fold(w)
  return CYR[w:sub(1, 2)] and CYR[w:sub(1, 2)] .. w:sub(3) or w
end
local WORD = "[%a\128-\255]+"
-- La date écrite dans le texte, dans l'ordre où l'addon les affiche : 31/12, 12/31 en anglais, 31.12. aussi en allemand
-- et en russe. Un mois au-delà de 12 : les deux nombres étaient à l'envers. Rend jour, mois, et sa place.
local function writtenDate(txt)
  for _, p in ipairs({ "()(%d%d?)/(%d%d?)()", "()(%d%d?)%.(%d%d?)%.?()" }) do
    local slash = p:find("/", 1, true)
    if slash or ns.LANG2 == "de" or ns.LANG2 == "ru" then
      local s, a, b, e = txt:match(p)
      a, b = tonumber(a), tonumber(b)
      if a and slash and ns.LANG == "en" and not ns.LANG2 then a, b = b, a end
      if a and slash and b > 12 and a <= 12 then a, b = b, a end
      if a and a >= 1 and a <= 31 and b >= 1 and b <= 12 then return a, b, s, e end
    end
  end
end
function ns:ParseEventText(txt)
  txt = (txt or ""):gsub("^%s+", "")
  local raid, rest = txt:match("^(%S+)%s*(.*)$")
  if not raid then return nil end
  local now = time()
  local t = date("*t", now)
  local day, month, dateS, dateE = writtenDate(rest)
  if day then rest = rest:sub(1, dateS - 1) .. " " .. rest:sub(dateE) end
  local hour, min = rest:match("(%d%d?)[hH:](%d*)")
  -- 9pm, 9:30pm, 10 am : « am »/« pm » doit finir le mot (« 10 amis », « 3 améliorations » ne sont pas des heures)
  local apS, apE
  do
    local low, init = rest:lower(), 1
    while true do
      local s, e, h12, m12, ap = low:find("(%d%d?):?(%d*)%s*([ap])m", init)
      if not s then break end
      local nx = low:sub(e + 1, e + 1)
      if nx == "" or (nx:byte() < 128 and nx:match("[%s%p]")) then
        hour = (tonumber(h12) % 12) + (ap == "p" and 12 or 0); min = m12
        apS, apE = s, e
        break
      end
      init = e + 1
    end
  end
  local target
  if day then
    target = time({ year = t.year, month = month, day = day, hour = 20, min = 0 })
    if target < now - 86400 then target = time({ year = t.year + 1, month = month, day = day, hour = 20 }) end
  else
    -- Premier jour cité dans le texte
    local wd, tomorrow
    for w in rest:gmatch(WORD) do
      w = dayWord(w)
      if TOMORROW[w] then tomorrow = true end
      if not wd and DAY_WORDS[w] then wd = DAY_WORDS[w] end
    end
    local add = 0
    if wd then add = (wd - t.wday) % 7 end
    if tomorrow then add = 1 end
    target = time({ year = t.year, month = t.month, day = t.day + add, hour = 20, min = 0 })
  end
  local tt = date("*t", target)
  tt.hour, tt.min = tonumber(hour) or 20, tonumber(min) or 0
  target = time(tt)
  if target < now and not day then tt.day = tt.day + 7; target = time(tt) end
  local note = apS and (rest:sub(1, apS - 1) .. rest:sub(apE + 1)) or rest
  note = note:gsub("%d%d?/%d%d?", ""):gsub("%d%d?[hH:]%d*", "")
  note = note:gsub(WORD, function(w) w = dayWord(w); if DAY_WORDS[w] or TOMORROW[w] then return "" end end)
  note = note:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
  return raid, target, note
end

function ns:GuildCreateEvent(txt)
  local d = self:GuildDB()
  if not d then ns.Notice("Tu n'es pas dans une guilde.") return end
  if not self:IsOfficer() then ns.Notice("Seuls les officiers peuvent créer une sortie (rang réglé par le maître de guilde dans Guilde → Ma fiche).") return end
  local raid, when, note = self:ParseEventText(txt)
  if not raid then
    ns.Print(ns.LANG == "en" and "Example: /wfo event MC saturday 9pm On Discord" or "Exemple : /wfo sortie MC samedi 21h Sur Discord")
    return
  end
  local id = string.format("%x%03d", time(), math.random(0, 999))
  local e = { id = id, raid = raid, date = when, by = me(), note = note, t = now(), signups = {} }
  d.events[id] = e
  send("E", encodeEvent(e))
  ns.Notice(ns.LANG == "en" and string.format("Event created: %s on %s.", raid, ns.Date("%d/%m à %H:%M", when))
    or string.format("Sortie créée : %s le %s.", raid, ns.Date("%d/%m à %H:%M", when)))
  self:ShowHub("guild")
end

function ns:GuildCancelEvent(id)
  local d = self:GuildDB()
  local e = d and d.events[id]
  if not e then return end
  if not (self:IsOfficer() or e.by == me()) then return end
  -- Toujours plus récent que la création, même si l'horloge de l'auteur était en avance
  e.cancel, e.t = true, math.max(now(), (e.t or 0) + 1)
  send("E", encodeEvent(e))
  self:RefreshHub("guild")
end

-- Rang des officiers (maître de guilde seulement) : « O~rang^horodatage » ; les clients 3.2.0 ignorent ce type
function ns:SetOfficerRank(n)
  local d = self:GuildDB()
  n = tonumber(n)
  if not d or not n or not self:CanSetOfficerRank() then return false end
  n = math.max(0, math.min(9, math.floor(n)))
  d.officerRank, d.officerRankT = n, math.max(now(), (d.officerRankT or 0) + 1)
  send("O", n .. "^" .. d.officerRankT)
  self:RefreshHub("guild")
  return true
end

---------------------------------------------------------------------------
-- Réception
---------------------------------------------------------------------------
local parts = {}
-- Tes propres réponses aux sorties à venir, et le butin que tu y as réservé
local function resendMine(d)
  for _, e in pairs(d.events) do
    local s = e.signups and e.signups[me()]
    if s and not e.cancel and (e.date or 0) > time() - 3600 then send("S", e.id .. "^" .. s.st .. "^" .. (s.role or "D") .. "^" .. (s.char or me()) .. "^" .. (s.t or 0)) end
  end
  if ns.GuildReserveResend then pcall(ns.GuildReserveResend, ns, d) end
end
local function onEvent(d, sender, s)
  local f = { strsplit("^", s) }
  local id = f[1]
  if not id or id == "" or clean(id, 40) ~= id then return end
  local e = d.events[id]
  local t, when, now = num(f[6], 0, 4e9) or 0, num(f[3], 0, 4e9), time()
  -- Heure d'envoi pas dans le futur, date de sortie à un an au plus, nom de raid présent
  if t > now + 600 or not when or math.abs(when - now) > 366 * 86400 or not clean(f[2], 60) then return end
  -- Renvoyée par un officier (ou son auteur) : les autres n'ont plus besoin de la renvoyer à l'arrivant
  if ns:IsOfficer(sender) or (e and e.by == sender) then ns.GuildHeard("E", id, t) end
  if e and (e.t or 0) >= t then return end
  -- Création ou annulation : officier, ou l'auteur d'origine
  if not ns:IsOfficer(sender) and not (e and e.by == sender) then return end
  e = e or { id = id, signups = {} }
  e.raid, e.date, e.by, e.note, e.t, e.cancel = clean(f[2], 60), when, clean(f[4], 60), clean(f[5], 200) or "", t, f[7] == "1"
  local sr = tonumber(f[8])
  e.sr = sr and sr >= 0 and sr <= 3 and math.floor(sr) or nil
  d.events[id] = e
end

local ST_OK = { Y = true, M = true, N = true }
-- Liste de recettes « i123,s456 » : rien d'autre n'est accepté
local RECIPES_MAX = 12000 -- (13 200 octets : le plus que 60 morceaux peuvent porter)
local function validRecipes(list)
  for code in list:gmatch("[^,]+") do
    if not code:match("^[is]%d+$") then return false end
  end
  return true
end

local function handle(sender, kind, payload)
  local d = ns:GuildDB()
  if not d then return end
  -- Ancien code de guilde du site (retiré en 3.9.3) : messages des versions précédentes ignorés
  if kind == "Y" or kind == "Z" then return end
  if kind == "P" then
    local name, rec = decodeRecord(payload)
    if not name then return end
    -- Date dans le futur (message forgé ou horloge faussée) : refusée, elle bloquerait les vraies mises à jour
    if (rec.t or 0) > math.max(time(), now()) + 600 then return end
    -- Copie transmise par un autre membre : ne fait pas foi, la fiche envoyée par le joueur la remplace toujours
    local stored = d.members[name]
    local old = stored and not stored.relayed and stored or nil
    -- Un joueur ne publie que ses personnages : lui-même ou un reroll présent dans la guilde
    if name ~= sender then
      -- Reroll : présent dans la guilde, et son principal est l'expéditeur, ou le principal de l'expéditeur si
      -- ce principal a lui-même déjà publié l'expéditeur (un principal annoncé par l'expéditeur seul n'est pas une preuve)
      if not ns:GuildRoster()[name] or not rec.main then return end
      local s = d.members[sender]
      if rec.main ~= sender and not (s and not s.relayed and s.byMain and s.main == rec.main) then return end
      if old then
        -- Fiche publiée par le personnage lui-même : seulement pour le principal qu'il a lui-même déclaré
        if old.by == name then
          -- Changement de principal entre les personnages d'un même joueur : accepté si ce personnage avait lui-même
          -- publié l'expéditeur comme son reroll (byMain). Un principal que l'expéditeur est seul à déclarer ne prouve
          -- rien : n'importe quel membre pouvait ainsi réécrire la fiche d'un autre
          local ok = s and not s.relayed and ((s.byMain and s.main == name) or s.prevMain == name)
          if old.main ~= rec.main and not ok then return end
        elseif old.by and old.by ~= sender and old.by ~= rec.main and old.main ~= rec.main then return end
      end
    end
    -- Plus ancienne que la fiche connue : ignorée, sauf si le personnage remplace lui-même la fiche publiée par un autre
    if old and (old.t or 0) > (rec.t or 0) and not (name == sender and old.by ~= name) then return end
    rec.recipes = stored and stored.recipes or {}
    -- Ancien principal confirmé (pour accepter ensuite l'échange principal / reroll entre ses personnages)
    rec.prevMain = (old and old.byMain and old.main ~= rec.main) and old.main or (old and old.prevMain) or nil
    rec.by = sender
    -- Reroll confirmé par son principal (ou un reroll confirmé) : ses disponibilités comptent pour le joueur
    if name ~= sender then rec.byMain = true
    elseif old and old.byMain and rec.main and old.main == rec.main then rec.byMain = true end
    rec.seen = time()
    d.members[name] = rec
    if d.retracted then d.retracted[name] = nil end
    if d.hushed then d.hushed[name] = nil end
    -- Empreintes des recettes (versions récentes) : on ne redemande que les listes qu'on n'a pas à jour
    local sig, all = rec.rsig, rec.rsigAll
    rec.rsig, rec.rsigAll = nil, nil
    if sig then
      -- Fiche envoyée par le joueur : un métier absent de ses empreintes n'a plus de recettes chez lui (métier abandonné,
      -- ou recettes d'une fenêtre qui n'était pas la sienne, lues par une ancienne version). Sa liste sort de la fiche,
      -- sinon il resterait compté parmi ceux qui savent les faire (15/12/2026 : un chasseur montré enchanteur)
      if all then for prof in pairs(rec.recipes) do if not sig[prof] then rec.recipes[prof] = nil end end end
      for prof, s in pairs(sig) do
        if recipeSig(rec.recipes[prof]) ~= s then wantRecipes(sender, name, prof, s) end
      end
    end
    local first = name:match("^(%S+) ")
    if first then
      for _, k in ipairs({ first, first .. "-" }) do
        local o = d.members[k]
        if o and o.class == rec.class and (o.by == sender or o.by == k or o.by == first) then d.members[k] = nil end
      end
    end
  elseif kind == "U" then
    -- Fiche retirée par son joueur (partage coupé) : « heure^nom,nom ». Seulement l'expéditeur lui-même et les
    -- rerolls qu'il a publiés ; une copie transmise plus ancienne que le retrait est ensuite refusée.
    local t, names = payload:match("^(%d+)%^(.+)$")
    t = tonumber(t)
    if not (t and names) or t > math.max(time(), now()) + 600 then return end
    local n = 0
    for name in names:gmatch("[^,]+") do
      n = n + 1
      if n > 12 then break end
      local m = d.members[name]
      if name == sender or (m and (m.by == sender or m.main == sender)) then
        d.members[name] = nil
        d.retracted = d.retracted or {}
        d.retracted[name] = math.max(d.retracted[name] or 0, t)
      end
    end
    ns:RefreshHub("guild")
  elseif kind == "D" then
    -- Retraits rapportés par un autre membre : « nom=heure,… ». Il ne peut pas prouver qu'ils viennent du joueur : la fiche
    -- que tu as n'est donc pas effacée, tu cesses seulement de la transmettre, et une copie plus ancienne que le retrait
    -- est refusée. Tout redevient normal dès que le joueur publie sa fiche lui-même.
    local n = 0
    for name, t in payload:gmatch("([^,=]+)=(%d+)") do
      n = n + 1
      if n > 12 then break end
      t = tonumber(t)
      local r = ns:GuildRoster()[name]
      if r and not r.online and not ns:MyChars()[name] and t <= math.max(time(), now()) + 600 then
        d.hushed = d.hushed or {}
        d.hushed[name] = math.max(d.hushed[name] or 0, t)
      end
    end
  elseif kind == "R" then
    local name, prof, list = payload:match("^(.-)%^(.-)%^(.*)$")
    local m = name and d.members[name]
    -- Métier connu et codes de recettes valides seulement ; envoyée par le joueur, ou par le membre qui a transmis
    -- sa fiche (alors identique à l'empreinte annoncée dans la fiche)
    if m and profName(prof) == prof and #list <= RECIPES_MAX and validRecipes(list) then
      local key = name .. "=" .. prof
      if m.by == sender or (m.relayed == sender and relayWant[key] and relayWant[key] == recipeSig(list)) then
        m.recipes = m.recipes or {}
        m.recipes[prof] = list
        relayWant[key] = nil
      end
    end
  elseif kind == "N" then
    -- Annonce d'une transmission de fiches : « arrivant^nombre^jusqu'à »
    local target, count, upto = strsplit("^", payload)
    count, upto = num(count, 0, 1e6), num(upto, 0, time() + 600) or 0
    if not (ns.isStr(target) and target ~= "" and count) then return end
    ns.GuildHeard("N", target, 0)
    if target == me() and relayAskT then
      relayIn = { from = sender, count = math.max(0, math.min(math.floor(count), RELAY_MAX)), got = 0, upto = upto }
      if relayIn.count == 0 then relayDone() end
    end
  elseif kind == "V" then
    -- Fiche d'un membre hors ligne, transmise par « sender » : « auteur^fiche »
    if relayIn and relayIn.from == sender then
      relayIn.got = relayIn.got + 1
      if relayIn.got >= relayIn.count then relayDone() end
    end
    local by, body = payload:match("^(.-)%^(.*)$")
    by = clean(by, 60)
    local name, rec = nil, nil
    if body then name, rec = decodeRecord(body) end
    if not (by and name and rec) or name == me() or name == sender or ns:MyChars()[name] then return end
    -- Membre encore dans la guilde et hors ligne (en ligne, il envoie sa fiche lui-même)
    local r = ns:GuildRoster()[name]
    if not r or r.online then return end
    if (rec.t or 0) > math.max(time(), now()) + 600 then return end
    local old = d.members[name]
    if old and (old.t or 0) >= (rec.t or 0) then return end
    if d.retracted and d.retracted[name] and (rec.t or 0) <= d.retracted[name] then return end
    if d.hushed and (rec.t or 0) <= (d.hushed[name] or 0) then return end
    rec.recipes = old and old.recipes or {}
    rec.cds = rec.cds or (old and old.cds) or nil
    rec.by, rec.relayed = by, sender
    if by ~= name and rec.main == by then rec.byMain = true
    elseif old and old.byMain and rec.main and old.main == rec.main then rec.byMain = true end
    rec.prevMain = (old and old.main ~= rec.main) and old.main or (old and old.prevMain) or nil
    rec.seen = math.max(old and old.seen or 0, math.min(time(), rec.t or 0))
    d.members[name] = rec
    local sig = rec.rsig
    rec.rsig, rec.rsigAll = nil, nil -- (copie d'un autre membre : elle peut manquer de listes, rien n'est retiré)
    for prof, s in pairs(sig or {}) do
      if recipeSig(rec.recipes[prof]) ~= s then
        relayWant[name .. "=" .. prof] = s
        wantRecipes(sender, name, prof, s)
      end
    end
  elseif kind == "S" then
    local id, st, role, char, t = strsplit("^", payload)
    local e = id and d.events[id]
    -- Statut, rôle valides ; personnage = l'expéditeur ou un de ses personnages
    local cm = char and d.members[char]
    local okChar = char == sender or (cm and (cm.by == sender or cm.main == sender))
    if e and ST_OK[st] and ns.ROLES[role] and okChar then
      e.signups = e.signups or {}
      local old = e.signups[sender]
      t = num(t, 0, math.max(time(), now()) + 600) or 0
      if not old or (old.t or 0) <= t then e.signups[sender] = { st = st, role = role, char = char, t = t } end
    end
  elseif kind == "E" then
    onEvent(d, sender, payload)
  elseif kind == "B" and ns.GuildReserveMessage then
    -- Butin réservé par un membre pour une sortie (Reservations.lua)
    ns:GuildReserveMessage(d, sender, payload)
  elseif kind == "K" and ns.GuildBankMessage then
    -- Contenu de la banque de guilde vu par un membre
    pcall(ns.GuildBankMessage, ns, sender, payload)
  elseif kind == "G" and ns.GuildBankTabMessage then
    -- Rangement d'un onglet de la banque (case par case), juste après le contenu
    pcall(ns.GuildBankTabMessage, ns, sender, payload)
  elseif kind == "H" and ns.GuildAHMessage then
    -- Prix de l'hôtel des ventes lus par un membre (GuildAH.lua)
    pcall(ns.GuildAHMessage, ns, sender, payload)
    return
  elseif kind == "L" and ns.GuildMapMessage then
    -- Position d'un membre sur la carte (GuildMap.lua) : gardée en mémoire seulement
    pcall(ns.GuildMapMessage, ns, sender, payload)
    return
  elseif kind == "X" and ns.GuildErrorMessage then
    -- Rapport d'erreur d'un membre : gardé pour le développeur, rien d'affiché
    pcall(ns.GuildErrorMessage, ns, sender, payload)
    return
  elseif kind == "T" or kind == "C" then
    -- (ancien « Effort de guilde », retiré le 19/12/2026 : messages des anciennes versions ignorés)
  elseif kind == "O" then
    -- Rang des officiers : accepté seulement du maître de guilde (rang 0 dans la liste de la guilde)
    local r = ns:GuildRoster()[sender]
    local rank, t = strsplit("^", payload)
    rank, t = tonumber(rank), num(t, 0, math.max(time(), now()) + 600) or 0
    if r and r.rankIndex == 0 and rank and rank >= 0 and rank <= 9 and rank == math.floor(rank) and t > (d.officerRankT or 0) then
      d.officerRank, d.officerRankT = rank, t
    end
  elseif kind == "W" then
    -- Listes de recettes demandées par un membre : « destinataire^perso=métier,… »
    local target, keys = payload:match("^(.-)%^(.*)$")
    if not target or #keys > 1200 then return end
    if target ~= me() then
      -- Demandées à quelqu'un d'autre : sa réponse passe par la guilde, inutile de les demander à notre tour
      local w = want[target]
      if w then for key in keys:gmatch("[^,]+") do w[key] = nil end end
      return
    end
    local g, n = guildName(), 0
    for key in keys:gmatch("[^,]+") do
      n = n + 1
      if n > 24 then break end
      local name, prof = key:match("^(.-)=(.+)$")
      local rec = name and ns:MyChars()[name]
      local list = rec and ns.ShareOn("shareRecipes") and rec.guild == g and rec.recipes and rec.recipes[prof]
      if name and not rec then
        -- Liste d'un membre hors ligne dont on a transmis la fiche
        local m, r = d.members[name], ns:GuildRoster()[name]
        if m and r and not r.online and m.recipes and profName(prof) == prof then list = m.recipes[prof] end
      end
      if list then
        local k = g .. "^" .. name .. "^" .. prof
        -- Plusieurs demandes rapprochées pour la même liste : un seul envoi (toute la guilde le reçoit)
        if (answered[k] or -1e9) < GetTime() - 20 then
          answered[k] = GetTime()
          if rec then sentRecipes[k] = list end
          send("R", name .. "^" .. prof .. "^" .. list)
        end
      end
    end
  elseif kind == "Q" then
    -- Arrivant d'une version d'avant 3.9.3 (demande vide) : il attend toutes nos recettes. Les versions
    -- récentes (« 2^heure de sa copie de la banque ») comparent les empreintes de nos fiches et ne demandent (« W »)
    -- que les listes qui leur manquent ; la banque ne leur est renvoyée que si leur copie est plus ancienne.
    -- Le même membre redemande dans les 5 minutes (/reload répétés, message forgé) : il a gardé ce qu'il a reçu, seule la
    -- fiche du personnage connecté repart
    local again = (askedAt[sender] or -1e9) > GetTime() - 300
    if not again then askedAt[sender] = GetTime(); ns._qAlts = true end
    if payload == "" and not again then ns._qFull = true end
    local known = tonumber((select(2, strsplit("^", payload)))) or 0
    -- Versions qui reçoivent les fiches transmises : « depuis » (3e champ) → fiches des membres hors ligne
    local since = tonumber((select(3, strsplit("^", payload))))
    if since then ns:GuildRelayAsked(sender, since) end
    if ns.GuildAHAsked then pcall(ns.GuildAHAsked, ns, (select(4, strsplit("^", payload)))) end
    ns._qBankT = math.min(ns._qBankT or math.huge, known)
    -- Plusieurs arrivées rapprochées : une seule réponse groupée (au plus une toutes les 30 s), jamais aucune.
    -- Une demande reçue pendant l'attente est servie par la réponse déjà prévue.
    if ns._qPending then return end
    local wait = math.max(0, (ns._lastQ or -1e9) + 30 - GetTime())
    ns._qPending = true
    local qT = GetTime()
    -- Quelqu'un vient d'arriver : on lui renvoie nos fiches et, pour les officiers, les sorties à venir ;
    -- le maître de guilde renvoie le rang des officiers
    C_Timer.After(wait, function()
    ns._qPending, ns._lastQ = false, GetTime()
    local full, bankT = ns._qFull, ns._qBankT
    retractDue, pendingAlts = true, pendingAlts or ns._qAlts
    ns._qFull, ns._qBankT, ns._qAlts = nil, nil, nil
    ns:GuildBroadcastMe(2 + math.random() * 6, full)
    -- Données communes : après un délai tiré au hasard, et seulement ce qu'aucun autre membre n'a déjà renvoyé
    C_Timer.After(3 + math.random() * 12, function()
      local t0 = time()
      if d.officerRankT and ns:CanSetOfficerRank() then send("O", d.officerRank .. "^" .. d.officerRankT) end
      for _, e in pairs(d.events) do
        if (e.date or 0) > t0 - 3600 and (e.by == me() or ns:IsOfficer()) and not ns.GuildHeardSince("E", e.id, e.t, qT) then
          send("E", encodeEvent(e))
        end
      end
      resendMine(d)
      if ns.GuildBankResend then pcall(ns.GuildBankResend, ns, qT, bankT ~= math.huge and bankT or 0) end
      if ns.GuildAHResend then pcall(ns.GuildAHResend, ns, qT) end
    end)
    end)
  end
  ns:RefreshHubSoon("guild")
end

function ns:OnGuildMessage(prefix, msg, channel, sender)
  if prefix ~= PREFIX or channel ~= "GUILD" then return end
  sender = fullName(sender)
  if sender == me() then return end
  local proto, kind, rest = msg:match("^(%d+)~(%a)~(.*)$")
  if tonumber(proto) ~= PROTO then return end
  if kind == "M" then
    local id, i, n, chunk = rest:match("^(%d+)~(%d+)~(%d+)~(.*)$")
    i, n = tonumber(i), tonumber(n)
    if not id or n < 1 or n > 60 or i < 1 or i > n then return end
    -- Envois sans nouveau morceau depuis plus de 30 s (morceau perdu) : oubliés
    local t = GetTime()
    for k, p in pairs(parts) do if t - p.t > 30 then parts[k] = nil end end
    local key = sender .. "#" .. id
    local p = parts[key]
    if not p or p.n ~= n then p = { n = n, got = 0, t = t }; parts[key] = p end
    if not p[i] then p[i] = chunk; p.got = p.got + 1; p.t = t end
    if p.got == n then
      parts[key] = nil
      local body = table.concat(p, "", 1, n)
      local k, payload = body:match("^(%a)~(.*)$")
      if k then pcall(handle, sender, k, payload) end
    end
  else
    pcall(handle, sender, kind, rest)
  end
end

function ns:GuildInit()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
  elseif RegisterAddonMessagePrefix then pcall(RegisterAddonMessagePrefix, PREFIX) end
  if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster) elseif GuildRoster then pcall(GuildRoster) end
  C_Timer.After(8, function()
    if not guildName() then return end
    self:RecordSoon(1) -- ta fiche, dès que le classement est prêt et hors combat (Main.lua)
    -- « 2 » : on sait comparer les empreintes de recettes ; puis l'heure de notre copie de la banque
    -- (les versions plus anciennes ignorent ce contenu)
    -- puis depuis quand nos fiches des membres sont à jour (fiches des absents transmises), puis depuis quand on a
    -- les prix de l'hôtel des ventes lus par la guilde
    send("Q", "2^" .. (ns.GuildBankKnownTime and ns:GuildBankKnownTime() or 0) .. "^" .. relaySince()
      .. "^" .. (ns.GuildAHKnownTime and ns:GuildAHKnownTime() or 0))
    self:QueryGuildTradeSkills()
  end)
  -- Tes réponses et tes réservations : redites à ton arrivée, pour qui s'est connecté pendant ton absence
  C_Timer.After(14 + math.random() * 8, function() local d = ns:GuildDB(); if d then resendMine(d) end end)
  -- Déconnexion après une transmission complète : les fiches changées pendant la session sont arrivées en direct,
  -- la prochaine demande part de maintenant
  local lf = CreateFrame("Frame")
  pcall(lf.RegisterEvent, lf, "PLAYER_LOGOUT")
  lf:SetScript("OnEvent", function()
    local d = relaySynced and ns:GuildDB()
    if d then d.relaySince = math.max(d.relaySince or 0, time() - RELAY_MARGIN) end
  end)
  -- Métier dont les recettes ne sont toujours pas connues : rappel (une fois par jour) d'ouvrir sa fenêtre
  C_Timer.After(45, function() if guildName() then pcall(self.RecipeReminder, self) end end)
end

---------------------------------------------------------------------------
-- Réglages de ta fiche
---------------------------------------------------------------------------
-- Principal choisi seul : parmi tes personnages de la guilde au niveau maximum, le premier à l'avoir atteint
-- (date notée en jeu ; sans date, celui qui a le meilleur niveau d'objet) ; sans personnage au niveau maximum,
-- le plus haut niveau. nil si aucun personnage connu.
function ns:AutoMain(g)
  local maxLvl = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or 60
  local best, bk
  for name, r in pairs(self:MyChars()) do
    if r.guild == g then
      local atMax = (r.level or 0) >= maxLvl
      -- Clé de tri : au niveau max d'abord, puis la date d'arrivée la plus ancienne (inconnue = avant), puis
      -- le niveau, puis le niveau d'objet, puis le nom (résultat stable)
      local k = { atMax and 0 or 1, atMax and (r.lvlMaxAt or 0) or 0, -(r.level or 0), -(r.ilvl or 0), name }
      local better = not bk
      if bk then
        for i = 1, 5 do if k[i] ~= bk[i] then better = k[i] < bk[i]; break end end
      end
      if better then best, bk = name, k end
    end
  end
  return best
end
-- Case cliquée dans la semaine « key » (date du lundi ; la semaine en cours sans précision)
function ns:ToggleAvail(i, key)
  local rec = self:UpdateMyRecord()
  key = key or ns.WeekKey(0)
  local a = rec.weeks[key] or ZERO
  local c = a:sub(i, i) == "1" and "0" or "1"
  rec.weeks[key] = a:sub(1, i - 1) .. c .. a:sub(i + 1)
  self:SetMyWeeks(rec.weeks)
end
-- Recopie la semaine précédente dans la semaine « key » (vide une semaine si src est vide)
function ns:CopyAvailWeek(key, srcKey)
  local rec = self:UpdateMyRecord()
  rec.weeks[key] = rec.weeks[srcKey] or ZERO
  self:SetMyWeeks(rec.weeks)
end
function ns:SetMyWeeks(weeks)
  weeks = trimWeeks(weeks) or {}
  local cur = downgradeGrid(weeks[ns.WeekKey(0)])
  -- Les disponibilités sont celles du joueur : on les copie sur tous ses personnages
  for _, r in pairs(self:MyChars()) do
    local w = {}
    for k, v in pairs(weeks) do w[k] = v end
    r.weeks, r.avail = w, cur
  end
  self:GuildBroadcastMe(3)
  self:RefreshHub("guild")
end
function ns:ToggleAttManual(key)
  local rec = self:UpdateMyRecord()
  local cur = attOf(rec, key)
  rec.attManual[key] = not cur
  self:GuildBroadcastMe(2)
  self:RefreshHub("guild")
end
-- Quête rendue : si une étape d'accès a avancé, la fiche est republiée pour la guilde
function ns:AttuneChanged()
  if guildName() then
    local rec = self:MyChars()[me()]
    local before = rec and (attStepString(rec) .. attString(rec))
    rec = self:UpdateMyRecord()
    if before ~= attStepString(rec) .. attString(rec) then self:GuildBroadcastMe(5) end
  end
  self:RefreshHub("attune")
  self:RefreshHub("guild")
end
-- Objet d'une étape ramassé (sacs changés) : retenu aussitôt (il peut être utilisé ou réuni avec d'autres), et la page suit
local stepItems
function ns:AttuneItems()
  local had = keysHad()
  if not had then return end
  if not stepItems then
    stepItems = {}
    for _, a in ipairs(ns.ATTUNEMENTS) do
      for _, id in ipairs(a.items or {}) do stepItems[id] = true end
      for _, st in ipairs(a.steps or {}) do if st.item then stepItems[st.item] = true end end
    end
  end
  local new = false
  for id in pairs(stepItems) do if not had[id] and hasItem(id) then new = true end end
  if new then self:AttuneChanged() end
end
-- Points JcJ ou victoires gagnés : le classement de la guilde suit, au plus une fois toutes les 5 minutes et jamais
-- pendant un champ de bataille (en sortir redemande, Pvp.lua). Rien d'autre de la fiche n'est recalculé.
local pvpDue, pvpLast = false, -1e9
function ns:PvPChanged()
  if pvpDue or not guildName() then return end
  pvpDue = true
  C_Timer.After(math.max(30, pvpLast + 300 - GetTime()), function()
    pvpDue = false
    local inside, kind = false, nil
    if IsInInstance then inside, kind = IsInInstance() end
    if inside and kind == "pvp" then return end
    if InCombatLockdown and InCombatLockdown() then return self:PvPChanged() end
    local rec = self:MyChars()[me()]
    if not (rec and rec.guild and rec.guild == guildName()) then return end
    local pvp, week = myPvP(), self:PvPShare(rec)
    if pvp == rec.pvp and week == rec.pvpw then return end
    rec.pvp, rec.pvpw, rec.t = pvp, week, time()
    pvpLast = GetTime()
    self:GuildBroadcastMe(2)
  end)
end
function ns:SetMyNote(txt)
  local rec = self:UpdateMyRecord(); rec.note = (txt or ""):sub(1, 60); self:GuildBroadcastMe(1)
end

---------------------------------------------------------------------------
-- Vues pour l'interface
---------------------------------------------------------------------------
-- Joueurs : principal + rerolls
function ns:GuildPlayers()
  local d = self:GuildDB()
  if not d then return {} end
  local members = self:GuildMembers()
  local players = {}
  for name, m in pairs(members) do
    local main = m.main or name
    if not members[main] then main = name end
    local p = players[main]
    if not p then p = { main = main, chars = {} }; players[main] = p end
    if name ~= main then p.chars[#p.chars + 1] = name end
  end
  local out = {}
  for _, p in pairs(players) do
    p.rec = members[p.main]
    table.sort(p.chars, function(a, b) return (members[a].level or 0) > (members[b].level or 0) end)
    out[#out + 1] = p
  end
  table.sort(out, function(a, b) return (a.rec.ilvl or 0) > (b.rec.ilvl or 0) end)
  return out
end

-- Disponibilités : nombre de joueurs par créneau, rôles et qui (personnage principal : nom, classe, rôle) ;
-- res.players : chaque joueur qui a indiqué au moins un créneau, avec ses cases ; res.none : ceux qui n'ont rien indiqué
function ns:GuildAvailability(key)
  key = key or ns.WeekKey(0)
  local res = { players = {}, none = {} }
  for i = 1, ns.AVAIL_N do res[i] = { n = 0, T = 0, H = 0, D = 0, names = {}, who = {} } end
  local members = self:GuildMembers()
  for _, p in ipairs(self:GuildPlayers()) do
    -- Disponibilités du joueur : celles de sa fiche la plus récente (le principal, ou un reroll confirmé par
    -- lui : la fiche du principal ne peut pas être publiée depuis un reroll)
    local src = p.rec
    for _, n in ipairs(p.chars) do
      local m = members[n]
      if m and m.byMain and (m.avail or m.weeks) and (m.t or 0) > (src.t or 0) then src = m end
    end
    local a = ns.AvailOf(src, key)
    local who = { name = p.main, short = ns.ShortName(p.main), class = p.rec.class, role = p.rec.role or "D", rec = p.rec, slots = {} }
    for i = 1, ns.AVAIL_N do
      if a:sub(i, i) == "1" then
        local r = res[i]
        r.n = r.n + 1
        r[who.role] = (r[who.role] or 0) + 1
        r.names[#r.names + 1] = who.short
        r.who[#r.who + 1] = who
        who.slots[#who.slots + 1] = i
      end
    end
    if #who.slots > 0 then res.players[#res.players + 1] = who else res.none[#res.none + 1] = who end
  end
  local function byName(x, y) return x.short < y.short end
  for i = 1, ns.AVAIL_N do table.sort(res[i].who, byName) end
  table.sort(res.players, function(x, y) if #x.slots ~= #y.slots then return #x.slots > #y.slots end return byName(x, y) end)
  table.sort(res.none, byName)
  return res
end

-- Recherche de recettes : « qui peut fabriquer… »
-- Objets dont le jeu n'a pas encore le nom : demandés une fois par session, et notés dans ns._craftersMissing (la page
-- peut refaire la recherche quand leur nom arrive)
local craftAsked = {}
function ns:GuildCrafters(query)
  self._craftersMissing = nil
  local d = self:GuildDB()
  if not d then return {} end
  -- Recherche sans accents ni majuscules (« epee » trouve « Épée »)
  local fold = ns.Fold or string.lower
  query = fold(query or "")
  local byItem = {}
  for name, m in pairs(self:GuildMembersAndMe()) do
    for prof, list in pairs(m.recipes or {}) do
      -- (vieille liste d'un métier qu'il n'a pas : ignorée, comme dans le livre de recettes)
      if ns.MemberHasProf and not ns:MemberHasProf(name, m, prof) then list = "" end
      for code in tostring(list):gmatch("[^,]+") do
        -- Codes « i123 » / « s456 » seulement (données reçues d'un autre joueur)
        if code:match("^[is]%d+$") then
          local e = byItem[code]
          if not e then e = { code = code, prof = prof, who = {} }; byItem[code] = e end
          e.who[#e.who + 1] = name
        end
      end
    end
  end
  local out = {}
  for code, e in pairs(byItem) do
    local kind, id = code:sub(1, 1), tonumber(code:sub(2))
    local name
    if kind == "i" then
      local GetInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
      local ok, n = pcall(GetInfo, id)
      name = ok and ns.isStr(n) and n or nil
      if not name then
        self._craftersMissing = self._craftersMissing or {}
        table.insert(self._craftersMissing, id)
        if not craftAsked[id] and C_Item and C_Item.RequestLoadItemDataByID then
          craftAsked[id] = true
          pcall(C_Item.RequestLoadItemDataByID, id)
        end
      end
    else
      local f = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
      if f then local ok, n = pcall(f, id); if ok and ns.isStr(n) then name = n end end
    end
    e.name, e.id, e.kind = name or ("#" .. id), id, kind
    if query == "" or fold(e.name):find(query, 1, true) or fold(e.prof):find(query, 1, true) then out[#out + 1] = e end
  end
  table.sort(out, function(a, b) if a.prof ~= b.prof then return a.prof < b.prof end return a.name < b.name end)
  return out
end

---------------------------------------------------------------------------
-- Spécialisations de métier des membres SANS l'addon, via l'annuaire des recettes de la guilde (fourni par le jeu) :
-- 1) une recette réservée à chaque spécialisation est trouvée dans tes données de recettes, en lisant l'infobulle
--    officielle du sort (« Requiert <spécialisation> ») ;
-- 2) le jeu dit quels membres de la guilde connaissent cette recette : ils ont donc la spécialisation.
-- Une recherche à la fois, espacées, au plus une fois par jour.
---------------------------------------------------------------------------
local SKILL_LINE = { ["Travail du cuir"] = 165, ["Forge"] = 164, ["Ingénierie"] = 202 }

local function spellName(id)
  local ok, n = pcall(function() return (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or (GetSpellInfo and GetSpellInfo(id)) end)
  return ok and ns.isStr(n) and n or nil
end
local function tooltipText(spell)
  if not (C_TooltipInfo and C_TooltipInfo.GetSpellByID) then return nil end
  local ok, data = pcall(C_TooltipInfo.GetSpellByID, spell)
  if not (ok and type(data) == "table" and type(data.lines) == "table") then return nil end
  local t = {}
  for _, l in ipairs(data.lines) do if ns.isStr(l.leftText) then t[#t + 1] = l.leftText end end
  return table.concat(t, "\n")
end

-- Recette témoin de chaque spécialisation, { [sort de spécialisation] = sort de recette }, donnée à done(…) : d'abord
-- celles connues de l'addon (ns.SPEC_RECIPES), puis les infobulles du jeu, quelques-unes par image, jamais en combat.
-- Cherchées une fois par semaine au plus : une spécialisation introuvable ne fait pas tout relire chaque jour.
local SPEC_SCAN_STEP, SPEC_SCAN_EVERY = 25, 7 * 86400
local specScanning = false
function ns:SpecMarkerRecipes(done)
  if specScanning then return end
  local db = self.db
  db.specMarkers = db.specMarkers or {}
  local m = db.specMarkers
  for rs, spec in pairs(ns.SPEC_RECIPES or {}) do if not m[spec] or rs < m[spec] then m[spec] = rs end end
  for rs, spec in pairs(ns.RECIPE_SPEC or {}) do if not m[spec] or rs < m[spec] then m[spec] = rs end end
  local jobs, read = {}, 0
  if not db.specMarkersT or time() - db.specMarkersT >= SPEC_SCAN_EVERY then
    for prof, specs in pairs(ns.PROF_SPECS or {}) do
      local rows, have, want = ns.RECIPES and ns.RECIPES[SKILL_LINE[prof] or 0], {}, {}
      -- (deux sorts pour une même spécialisation, « Gnome » : un seul témoin suffit)
      for _, s in ipairs(specs) do if m[s[1]] then have[s[2]] = true end end
      for _, s in ipairs(specs) do
        local sname = rows and not have[s[2]] and spellName(s[1])
        if sname then want[#want + 1] = { s[1], sname } end
      end
      if #want > 0 then jobs[#jobs + 1] = { rows = rows, want = want, i = 0 } end
    end
  end
  if #jobs == 0 then return done(m) end
  specScanning = true
  local function step()
    if InCombatLockdown and InCombatLockdown() then C_Timer.After(5, step) return end
    for _ = 1, SPEC_SCAN_STEP do
      local j = jobs[#jobs]
      if not j then break end
      j.i = j.i + 1
      local row = j.rows[j.i]
      local rs = row and tonumber(row:match("^(%d+)|"))
      local txt = rs and tooltipText(rs)
      if txt and txt ~= "" then
        read = read + 1
        for k = #j.want, 1, -1 do
          if txt:find(j.want[k][2], 1, true) then m[j.want[k][1]] = rs; table.remove(j.want, k) end
        end
      end
      if not row or #j.want == 0 then jobs[#jobs] = nil end
    end
    if #jobs > 0 then C_Timer.After(0, step) return end
    specScanning = false
    if read > 0 then db.specMarkersT = time() end -- (aucune infobulle lisible : à refaire)
    done(m)
  end
  step()
end

local specQueue, specBusy = {}, false
-- Forever : C_GuildInfo.QueryGuildMembersForRecipe (documentée) ; l'ancienne fonction globale en secours
local function queryRecipeFn()
  return (C_GuildInfo and C_GuildInfo.QueryGuildMembersForRecipe) or QueryGuildMembersForRecipe
end
local function nextSpecQuery()
  if specBusy or #specQueue == 0 then return end
  if InCombatLockdown and InCombatLockdown() then C_Timer.After(5, nextSpecQuery) return end -- (rien pendant un combat)
  local q = table.remove(specQueue, 1)
  specBusy = q
  pcall(queryRecipeFn(), q.line, q.recipe)
  C_Timer.After(4, function() if specBusy == q then specBusy = false; nextSpecQuery() end end)
end

function ns:OnGuildRecipeMembers()
  local q = specBusy
  if not q or not (GetGuildRecipeInfoPostQuery and GetGuildRecipeMember) then return end
  local ok, _, _, num = pcall(GetGuildRecipeInfoPostQuery)
  local d = self:GuildDB()
  if ok and d and ns.isNum(num) then
    d.gameSpecs = d.gameSpecs or {}
    for i = 1, math.min(num, 500) do
      local okM, who = pcall(GetGuildRecipeMember, i)
      if okM and ns.isStr(who) then
        local full = fullName(who)
        d.gameSpecs[full] = d.gameSpecs[full] or {}
        d.gameSpecs[full][q.prof] = q.spec
      end
    end
    d.gameSpecsT = time()
  end
  specBusy = false
  C_Timer.After(1.5, nextSpecQuery)
end

function ns:QueryGuildSpecs(force)
  if not (queryRecipeFn() and GetGuildRecipeMember and self.db and IsInGuild and IsInGuild()) then return end
  local d = self:GuildDB()
  if not d or (not force and d.gameSpecsT and time() - d.gameSpecsT < 86400) then return end
  -- (noté avant la recherche : elle dure quelques images, l'annuaire peut se mettre à jour entre-temps)
  d.gameSpecsT = time()
  self:SpecMarkerRecipes(function(markers)
    wipe(specQueue)
    for prof, specs in pairs(ns.PROF_SPECS or {}) do
      for _, s in ipairs(specs) do
        if markers[s[1]] and SKILL_LINE[prof] then specQueue[#specQueue + 1] = { line = SKILL_LINE[prof], recipe = markers[s[1]], prof = prof, spec = s[2] } end
      end
    end
    nextSpecQuery()
  end)
end

---------------------------------------------------------------------------
-- Chat de guilde sur l'accueil de la guilde (demande du 11/12/2026) ; l'affichage est dans HubGuilde.lua.
-- Deux sources réunies : l'historique du jeu (C_Club, celui de la fenêtre de guilde : il garde aussi ce qui s'est dit
-- pendant ton absence) et les messages entendus ici, gardés dans GuildDB().chat si le jeu n'a pas d'historique. Rien
-- n'est envoyé ni partagé, sauf ce que tu écris et valides toi-même.
-- canal : « g » guilde, « o » officiers
---------------------------------------------------------------------------
local CHAT_KEEP, CHAT_SHOW = 80, 120 -- messages gardés par canal, messages affichés
local CHAT_EVENTS = { CHAT_MSG_GUILD = "g", CHAT_MSG_OFFICER = "o" }
local chatAsked, chatUnread = {}, { g = 0, o = 0 }
-- Le jeu masque les discussions pendant certains combats : rien à lire, rien à écrire
local function chatLocked()
  local f = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
  local ok, v = pcall(f or function() end)
  return ok and v == true
end
local function clubStream(ch)
  local C = C_Club
  if chatLocked() or not (C and C.GetGuildClubId and C.GetStreams and C.GetMessageRanges and C.GetMessagesBefore) then return nil end
  local ok, id = pcall(C.GetGuildClubId)
  if not ok or id == nil then return nil end
  local okS, streams = pcall(C.GetStreams, id)
  local T = Enum and Enum.ClubStreamType
  local want = ch == "o" and (T and T.Officer or 2) or (T and T.Guild or 1)
  for _, s in ipairs(okS and type(streams) == "table" and streams or {}) do
    if s.streamType == want then return id, s.streamId end
  end
end
local function classOf(classID)
  local ok, i = pcall(C_CreatureInfo and C_CreatureInfo.GetClassInfo or function() end, classID)
  return ok and type(i) == "table" and i.classFile or nil
end
local function clubLines(ch)
  local out = {}
  local id, stream = clubStream(ch)
  if not id then return out end
  local ok, ranges = pcall(C_Club.GetMessageRanges, id, stream)
  local last = ok and type(ranges) == "table" and ranges[#ranges]
  if not (last and last.newestMessageId and last.oldestMessageId) or last.newestMessageId.epoch < last.oldestMessageId.epoch then return out end
  local okM, list = pcall(C_Club.GetMessagesBefore, id, stream, last.newestMessageId, CHAT_SHOW)
  for _, m in ipairs(okM and type(list) == "table" and list or {}) do
    local a = m.author or {}
    if not m.destroyed and ns.isStr(m.content) and ns.isStr(a.name) then
      out[#out + 1] = { t = math.floor(m.messageId.epoch / 1e6), who = fullName(a.name), class = a.classID and classOf(a.classID), text = m.content }
    end
  end
  return out
end
-- Officier pour le jeu : il lit et écrit dans le canal des officiers
function ns:GuildChatOfficer()
  local ok, v = pcall(C_GuildInfo and C_GuildInfo.IsGuildOfficer or function() end)
  return ok and v == true or (IsGuildLeader and IsGuildLeader() == true) or false
end
-- Messages d'un canal, du plus ancien au plus récent : { t, who, class, text }
function ns:GuildChatLines(ch)
  local d = self:GuildDB()
  if not d then return {} end
  local out = clubLines(ch)
  local n = #out
  local newest, used = n > 0 and out[n].t or 0, {}
  -- Entendus ici mais absents de l'historique du jeu. Un message y est déjà : même auteur, à quelques secondes près ;
  -- d'abord ceux qui ont le même texte (deux messages à la suite ne se confondent pas), puis les autres (un lien
  -- peut y être écrit autrement).
  local left = {}
  for _, m in ipairs(d.chat and d.chat[ch] or {}) do if n == 0 or m.t >= newest - 5 then left[#left + 1] = m end end
  for pass = 1, n > 0 and 2 or 0 do
    for j = #left, 1, -1 do
      local m = left[j]
      for i = n, math.max(1, n - 40), -1 do
        if not used[i] and out[i].who == m.who and math.abs(out[i].t - m.t) <= 5 and (pass == 2 or out[i].text == m.text) then
          used[i] = true; table.remove(left, j)
          break
        end
      end
    end
  end
  for _, m in ipairs(left) do
    local at = #out + 1
    while at > 1 and out[at - 1].t > m.t do at = at - 1 end
    table.insert(out, at, m)
  end
  while #out > CHAT_SHOW do table.remove(out, 1) end
  local roster = self:GuildRoster()
  for _, m in ipairs(out) do m.class = roster[m.who] and roster[m.who].class or m.class end
  return out
end
-- Page ouverte : l'historique est demandé au jeu une fois (il arrive avec CLUB_MESSAGE_HISTORY_RECEIVED)
function ns:GuildChatLoad(ch)
  if chatAsked[ch] or not (C_Club and C_Club.RequestMoreMessagesBefore) then return end
  local id, stream = clubStream(ch)
  if not id then return end
  chatAsked[ch] = true
  if #clubLines(ch) < 20 then pcall(C_Club.RequestMoreMessagesBefore, id, stream, nil, CHAT_SHOW) end
end
function ns:GuildChatUnread(ch) return chatUnread[ch] or 0 end
function ns:GuildChatRead(ch) chatUnread[ch] = 0 end
-- Écrire : vrai si le message est parti ; sinon faux et pourquoi
function ns:GuildChatSend(ch, text)
  text = strtrim(text or "")
  if text == "" then return false end
  if text:sub(1, 1) == "/" then return false, "Les commandes (/) se tapent dans la discussion du jeu." end
  if chatLocked() or ns.Restricted() then return false, "Le jeu bloque les messages pour le moment : réessaie après le combat." end
  local okS, may = pcall(C_GuildInfo and C_GuildInfo.CanSpeakInGuildChat or function() end)
  if ch == "g" and okS and may == false then return false, "Ton rang ne te permet pas d'écrire à la guilde." end
  local go = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
  if not go then return false end
  return (pcall(go, text, ch == "o" and "OFFICER" or "GUILD"))
end
-- Message du jour annoncé par le jeu (connexion, changement) : gardé pour la page Guilde, qui ne peut pas le relire
-- pendant un combat ou un boss (voir ns.Restricted) ; masqué par le jeu pendant ces moments-là : isStr dit non
local motdFrame = CreateFrame("Frame")
pcall(motdFrame.RegisterEvent, motdFrame, "GUILD_MOTD")
motdFrame:SetScript("OnEvent", function(_, _, text) if ns.isStr(text) then ns._GuildMotdSeen = text end end)
local chatFrame = CreateFrame("Frame")
for e in pairs(CHAT_EVENTS) do pcall(chatFrame.RegisterEvent, chatFrame, e) end
for _, e in ipairs({ "CLUB_MESSAGE_HISTORY_RECEIVED", "CLUB_MESSAGE_ADDED", "CLUB_MESSAGE_UPDATED" }) do pcall(chatFrame.RegisterEvent, chatFrame, e) end
chatFrame:SetScript("OnEvent", function(_, event, text, who, _, _, _, _, _, _, _, _, _, guid)
  local ch = CHAT_EVENTS[event]
  if ch then
    -- (valeurs masquées par le jeu pendant certains combats : isStr dit non)
    if not (ns.db and ns.isStr(text) and ns.isStr(who)) then return end
    local d = ns:GuildDB()
    if not d then return end
    d.chat = d.chat or {}
    local l = d.chat[ch] or {}
    d.chat[ch] = l
    local class
    if ns.isStr(guid) and GetPlayerInfoByGUID then
      local ok, _, c = pcall(GetPlayerInfoByGUID, guid)
      class = ok and ns.isStr(c) and c or nil
    end
    l[#l + 1] = { t = GetServerTime and GetServerTime() or time(), who = fullName(who), class = class, text = text }
    while #l > CHAT_KEEP do table.remove(l, 1) end
    if fullName(who) ~= me() then chatUnread[ch] = chatUnread[ch] + 1 end
  end
  if ns._GuildChatNew then ns._GuildChatNew(ch) end
end)
