# FORGEVER (anciennement Forever Optimizer)

Depuis la 3.9.5, chaque version a les mêmes notes en français et en anglais (CHANGELOG.en.md). Sur CurseForge, chaque version affiche les notes anglaises d'abord, puis les françaises, comme la page du projet.

## 3.15.2
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : l'addon a de nouveaux fichiers et de nouveaux modules.

### Nouveautés
- **FORGEVER a sa page web.** Captures, fonctions, installation et réponses aux questions, en six langues (français, anglais, allemand, espagnol, portugais, russe) : cronobots.github.io/FORGEVER
- **Talent à prendre.** À chaque point de talent gagné, un mot discret te dit lequel prendre d'après ton plan ou le build que tu suis. Il attend la fin du combat. À allumer dans Réglages › Ta classe. <!-- option: talentPlanNext -->
- **Enchère dépassée.** Un mot à l'écran, avec l'objet et ta mise, quand un autre joueur passe devant toi à l'hôtel des ventes. À allumer dans Réglages › Hôtel des ventes. <!-- option: ahOutbid -->
- **Quêtes du groupe sur les monstres.** Survole un monstre : sous la quête qui le demande, tu vois où en est chaque membre du groupe qui a FORGEVER. Hors des donjons. À allumer dans Réglages › Quêtes. <!-- option: questGroupTip -->
- **Donjon étape par étape.** Sur le plan d'un donjon, le trajet numéroté : les boss et, entre eux, les portes, clés et objets à ne pas manquer. L'étape en cours avance quand un boss tombe, ou avec « Étape d'avant » et « Étape suivante ». Quinze donjons ont leur trajet, des Mortemines à Stratholme. Bouton « Trajet » sur le plan pour le couper.
- **Que faire maintenant.** Sur l'accueil, trois cartes : ta quête la plus proche, ta meilleure amélioration et un donjon à ton niveau. Un gros bouton « M'y emmener » pose le repère et lance la flèche. À allumer dans Réglages › Général. <!-- option: homeNow -->
- **Cohabitation.** Un autre addon installé fait la même chose qu'une aide de FORGEVER ? Dans Réglages › Cohabitation, tu choisis pour chaque partie : les deux, FORGEVER, ou l'autre addon. FORGEVER ne touche jamais aux réglages de l'autre : il met seulement sa propre partie en retrait. Sans choix de ta part, rien ne change.
- **Allemand, espagnol, portugais, russe.** FORGEVER s'affiche dans la langue de ton jeu, avec les mots du jeu. Ce qui n'est pas encore traduit reste en anglais. Seule ta langue est chargée, l'addon démarre plus vite. Pour changer : Réglages › Général › Langue.
- **Chemin tracé sur la carte.** Avec la flèche, ton trajet se voit sur la carte du monde : des points qui contournent le relief à pied, puis les vols et les bateaux en bleu. Réglages › Carte et voyages. <!-- jeu: Le chemin sur la carte | Des points te montrent la route jusqu'à ta destination. | INV_Misc_Map_01 | set:arrowPath -->
- **Trajet à plusieurs arrêts.** Garde Maj enfoncé en cliquant sur « M'y emmener » : le lieu s'ajoute à ton trajet au lieu de remplacer ta destination. Les arrêts sont numérotés sur la carte, la flèche passe au suivant quand tu arrives, et une barre en bas de la carte propose « Ordre le plus court », « Arrêt suivant » et « Effacer ». Clic droit sur la flèche : le trajet se met en pause. Réglages › Carte et voyages. <!-- option: arrowStops -->
- **Ctrl + clic droit sur la carte.** Le repère se pose là où tu cliques et la flèche t'y mène. Avec Maj en plus, le lieu s'ajoute à ton trajet. Réglages › Carte et voyages. <!-- option: arrowMapClick -->
- **Retour à ton corps.** En fantôme, la flèche te mène d'elle-même à ton corps. Après une mort en donjon, elle te ramène à l'entrée du donjon, celle de l'aile où tu es tombé. Réglages › Carte et voyages. <!-- option: arrowCorpse -->
- **Flèche plus confortable.** Un son discret à l'arrivée, une opacité au choix (elle redevient opaque sous la souris), un verrou pour ne plus la déplacer par erreur. Et quand aucun chemin n'est connu d'ici, elle reste à l'écran et te dit quelle zone rejoindre. Réglages › Carte et voyages. <!-- option: arrowSound -->
- **Rappel avant une sortie de guilde.** Un quart d'heure avant une sortie où tu es inscrit (présent ou peut-être) : un mot à l'écran et un son, une seule fois. À allumer dans Réglages › Guilde. <!-- option: guildEventRemind -->
- **Compte rendu de soirée de raid.** Pendant un raid, l'addon note les boss vaincus ou ratés avec l'heure, les objets épiques reçus et par qui, et la présence de chacun. À relire dans Guilde › Raids › Comptes rendus, avec un texte prêt à coller sur ta messagerie. À allumer dans Réglages › Guilde. <!-- option: raidReport -->
- **Records pour rire.** Le jeu compte tes chutes, tes noyades, tes pierres de foyer, tes câlins… Compare-les avec ta guilde sur l'accueil de la guilde (choix « Voir » › Records pour rire) : le premier de chaque compteur porte un titre (« Testeur de gravité », « Chouchou de Lardeur »…). À allumer dans Réglages › Guilde. <!-- option: funRecords -->
- **Infobulle : bon pour ton autre personnage, même plus tard.** La ligne « Améliore aussi » compte maintenant les personnages encore trop bas pour l'objet, avec le niveau où ils pourront le porter. <!-- option: useAlt -->
- **Des liens pour tout.** La page d'un donjon a un bouton « Liens » : l'adresse du donjon, et celle du boss ou de la quête choisie, à copier dans ton navigateur. Alt + clic sur une quête de classe donne aussi son lien. Les liens s'ouvrent maintenant dans ta langue.
- **Hôtel des ventes : le coût réel.** Chaque amélioration en vente dit son coût réel : son prix, moins ce qu'un marchand t'en redonnera le jour où tu la remplaces. Tu peux trier dessus, et ne garder que les gains d'au moins 2, 5, 10 ou 20 %. Tout se règle dans « Trier et filtrer ».
- **Un menu tout neuf.** Huit onglets bien répartis au lieu de dix : ton prénom (accueil, réputations, hauts faits, collections, sacs), ton équipement, ta classe (talents, sorts et, pour un chasseur, ses familiers), PvE, PvP, tes métiers, l'hôtel des ventes et ta guilde. La liste de gauche et la page tiennent dans un seul cadre. Chaque page a une seule place, et aucune n'a disparu : les métiers que tu n'as pas se replient sur une ligne, l'hôtel des ventes a ses quatre vues dans la liste. <!-- jeu: Un menu tout neuf | Huit onglets, et les pages de chaque sujet à gauche. | logo | home -->
- **Ton portrait dans le menu.** En haut de la fenêtre, ton visage devant ton prénom et l'icône de ta classe devant son nom. <!-- option: tabIcons -->
- **PvP et PvE, partout.** L'addon disait tantôt JcJ, tantôt PvP. Il dit maintenant PvP et PvE, comme les joueurs.
- **Un accueil refait pour toi.** Ton personnage en 3D avec son titre et sa guilde, son familier à côté de lui, et ses caractéristiques du moment. À droite, la pièce à aller chercher avec ses étapes, et un bouton pour la suivre à l'écran ; trois choses à régler ; puis tes progrès : améliorations, rang PvP, raids de la semaine, réputations, Réaux du jour. <!-- option: homePet -->
- **Tes statistiques de jeu sur l'accueil.** Créatures tuées, quêtes terminées, victoires honorables, temps de jeu : ce que le jeu compte depuis la création de ton personnage. <!-- option: homeLife -->
- **Une seule page Statistiques.** Dans ton onglet, juste après les hauts faits : les plus parlantes par sujet (aventure, combat, PvP, richesse), puis toutes celles du jeu. Clique sur une étoile pour choisir les quatre de ton accueil. Elle remplace les deux listes de Hauts faits et d'Héritage.
- **Chaque point d'héritage, guidé.** Le guide d'évolution détaille les étapes de chaque défi : lieux à découvrir, donjons, maîtres de métier, suite de quêtes… Un clic t'y emmène. « Suivre à l'écran » met le défi sous tes quêtes, et la flèche passe toute seule à l'étape suivante. <!-- option: goalsHeritage -->
- **Explorer la zone où tu es.** Il te manque des lieux ici ? Une ligne sous tes quêtes te propose de les suivre : un clic, et la flèche va de l'un à l'autre. Une croix, et cette zone n'est plus proposée. <!-- option: goalsZone -->
- **Explorer depuis la carte ou les hauts faits.** Sur la carte du monde, la longue-vue montre ce qu'il te reste à découvrir dans la zone affichée. Dans Hauts faits, « Suivre » guide aussi les explorations. <!-- option: goalsZoneMap -->
- **Les familiers, famille par famille.** Une carte 3D par famille, les tiennes d'abord. Ouvre-la : toutes ses apparences, les bêtes qui les portent, où les trouver, et ses techniques. Chaque famille donne maintenant son vrai nombre de bêtes : 80 félins au lieu de 36. <!-- jeu: Familiers par famille | Chaque famille en 3D, ses bêtes et où les trouver. | Ability_Hunter_BeastCall | pets -->
- **Une capture suivie comme une quête.** « Suivre la capture » dans la fiche d'une bête : l'écurie la plus proche, le voyage, l'endroit où elle apparaît, tout est sous tes quêtes et la flèche t'y mène. Une fois apprivoisée, elle rejoint tes captures réussies. <!-- option: goalsPets -->
- **Tes objectifs dans le journal, comme de vraies quêtes.** Sous tes quêtes, la rubrique « FORGEVER ». Un clic ouvre la page de l'objectif dans le journal : l'explication, les étapes, la récompense, et les boutons « Abandonner », « M'y emmener » et « Suivre ». La case à droite choisit ce qui reste à l'écran. <!-- option: goalsLog -->
- **Ton arcanum, guidé du début à la fin.** Sur la fiche de ton casque ou de tes jambières, « Suivre à l'écran » : chaque matière de la quête du libram, où la prendre, la plante ou le cristal le plus proche, puis le PNJ à qui tout apporter. Le même bouton suit tes autres enchantements. <!-- option: goals -->
- **Zone, donjon ou raid avant le titre.** Chaque objectif dit d'abord où il se passe : à l'écran, dans le journal et sur sa page. <!-- option: goalsPlace -->
- **Objectif terminé, objectif rangé.** Une fois atteint, il reste coché quelques secondes puis s'en va tout seul. <!-- option: goalsTidy -->
- **Une pièce vendue contre de la réputation ? Guidé aussi.** Les points qu'il te reste, ce qui la fait monter, puis l'intendant qui la vend et son prix quand il est connu. L'arcanum dit aussi combien de cristaux échanger, et à quel pylône. <!-- option: goals -->
- **La lettre du courrier ne se cache plus.** Courrier lu mais pas ramassé : une lettre reste près de la minicarte tant qu'il y a quelque chose à prendre, marques de champ de bataille comprises. <!-- option: mailIconKeep -->
- **Alterac plus lisible.** Les minuteries de capture se rangent sur plusieurs lignes au lieu de traverser l'écran. Sur la carte, les temps sont plus petits et ne se recouvrent plus. En haut, les captures de l'Alliance sont à gauche, celles de la Horde à droite, chacune avec l'icône de la tour, du cimetière ou de la mine, un nom court, et toujours dans l'ordre du champ de bataille, du nord au sud. <!-- option: bgHelperBases -->
- **Une fiche de personnage plus complète.** Sur la page Mes persos : le temps de jeu de chacun, ce que valent ses sacs et sa banque, et ses objets les plus chers. <!-- option: charWealth -->
- **Tu choisis les monnaies du bas du sac.** Clic droit sur une monnaie ou une marque pour la retirer ; Réglages › Sacs › « Monnaies et marques affichées » pour la remettre. <!-- option: bagLowMoney -->
- **Tes rubriques, à la banque aussi.** Avec « Rubriques à ta façon », les titres de la banque s'utilisent comme ceux du sac : lâche un objet dessus, crée ta rubrique au clic droit. Et une pièce lâchée sur « T0.5 » ou un autre palier y reste. <!-- option: bagSectionsEdit -->
- **Les objets de tes objectifs, avec les quêtes.** Le sac range dans « Quêtes » ce qu'un objectif suivi te demande, comme les tubercules d'un arcanum. <!-- option: bagGoals -->
- **Colle ta liste d'achats.** À l'hôtel des ventes, « Importer une liste » lit maintenant des lignes toutes simples, comme « 3 x Étoffe de lin ». Et la liste prévient quand il n'y en a pas assez : « seulement 2 sur 5 en vente ».
- **Une recherche plus indulgente.** Une faute de frappe ? Elle te propose ce qui s'écrit presque pareil. Et « /wfo potion de mana » lance directement la recherche. <!-- option: findNear -->
- **Page d'avant, à la souris.** Souris sur la fenêtre, les boutons latéraux reviennent à la page d'avant et repartent. <!-- option: hubMouseNav -->
- **Tout couper d'un clic.** Dans les réglages, chaque sujet a maintenant « Tout couper », à côté de « Réglages de départ ».
- **La cohabitation se propose toute seule.** Un nouvel addon fait pareil qu'une de tes aides ? À ta prochaine ouverture de FORGEVER, la page Cohabitation s'ouvre, une seule fois. <!-- option: cohabFirst -->
- **Une aide en panne ne gêne plus.** Après cinq erreurs de suite, elle s'arrête seule jusqu'au rechargement ; le reste continue. <!-- option: safeStop -->
- **Le nom d'un rare n'est plus écrit deux fois.** Au survol sur la carte, son nom reste dans l'infobulle, plus au-dessus de son portrait. <!-- option: rareDots -->
- **Les buffs des autres joueurs.** En donjon et en raid, une carte te dit quel buff utile te manque et qui peut le lancer ; un clic lui envoie un petit message. Tu coches ceux que tu veux dans « Choisir… ». <!-- option: buffAsk -->
- **Les BiS à un seul endroit.** Page Équipement, onglet « Liste BiS » : les meilleurs choix de chaque emplacement, pour ta spé ou pour une autre classe. La page BiS et la vue « Par emplacement » d'Améliorations montraient la même chose : elles sont retirées. Améliorations s'ouvre maintenant sur « Mes 3 meilleures ». <!-- jeu: Liste BiS | Les meilleurs choix de chaque emplacement, sur une seule page. | INV_Sword_39 | gear -->
- **Alterac : les logos du jeu.** Devant le rang moyen de chaque camp, ce sont maintenant les logos Alliance et Horde de la barre de score du jeu. <!-- option: bgHelperOne -->
- **« Dire le rang moyen au raid » retiré.** Le jeu ferme la discussion aux addons dès l'entrée en champ de bataille : le message ne partait pas. Le rang moyen des deux camps reste affiché à l'écran.
- **Points de rang par partie corrigés.** Une victoire rapporte 100 points, 150 pendant l'appel aux armes ; l'addon se règle ensuite sur tes propres parties. <!-- option: bgStats -->
- **Le rang PvP moyen de ton groupe.** En groupe ou en raid, une petite ligne au-dessus des cadres. Passe la souris dessus : le rang de chacun. À allumer dans Réglages › PvP. <!-- option: groupRank -->
- **Ton rang PvP au bord de la minicarte.** Un bouton rond avec l'insigne de ton rang, à glisser où tu veux. Passe la souris dessus : tes points, et combien de victoires ou de défaites il te faut encore, avec et sans l'appel aux armes. <!-- option: pvpRankIcon -->
- **Menu Métiers plus simple.** Tous les métiers dans la liste de gauche, avec leur icône : les tiens d'abord. Choisis un métier, puis un outil (recettes, à apprendre, monter, coûts) : l'outil reste ouvert quand tu changes de métier.
- **Une fenêtre moins envahissante.** Elle s'ouvre un peu plus petite. La taille se règle toujours en bas à droite, ou en tirant son coin.
- **Coûts et bénéfices pour tous les métiers.** La page chiffre aussi les métiers que ton personnage n'a pas : les recettes de tes autres personnages, sinon toutes celles du métier.
- **Mes personnages sans blocs blancs.** Les tuiles de la fiche (à faire, raids, métiers) ne sont plus à moitié couvertes de blanc.
- **Montures de ta classe seulement.** Les montures du paladin et du démoniste ne sont plus proposées aux autres classes.
- **Ensembles plus clairs.** Quand tu as les pièces d'un ensemble sans les porter, la ligne te dit combien en porter pour le bonus.
- **Marques du courrier comptées.** En bas du sac, chaque marque de champ de bataille compte aussi celles qui t'attendent au courrier, et le « /30 » disparaît. <!-- option: bagLowMoney -->
- **Un seul prix au marchand.** La ligne « Prix de vente » du jeu laisse sa place à celle de FORGEVER, plus détaillée (Réglages › Infobulles pour la remettre). <!-- option: tipOnePrice -->
- **Infobulle d'objet plus nette.** Le logo devant « FORGEVER », un seul vert, un trait doré, et les prix « Marchand » et « Hôtel des ventes » alignés à droite : le prix d'une pièce d'abord, puis le total de la pile.
- **Objets gris : le marchand seul.** L'infobulle d'un objet gris ne donne plus de prix à l'hôtel des ventes. <!-- option: tipPrices -->
- **Bas de l'infobulle plus lisible.** « Possédé » en doré comme les autres lignes, « sacs 1 » au lieu de « 1 sacs », et tous les métiers écrits dans « Sert en » quand la place le permet. <!-- option: itemCounts -->
- **Liste BiS : ce que tu as déjà.** Une coche verte devant « BiS 1 » quand la pièce est sur toi, dans tes sacs ou ta banque.
- **Ventes en route : le bon montant.** Quand une vente part en plusieurs fois, l'argent attendu suit le nombre vendu. <!-- option: mailIconSales -->
- **Les dates à ta façon.** Jour/mois ou mois/jour selon ta langue, partout dans l'addon. Quand tu crées une sortie de guilde, écris la date comme tu la vois.
- **Le chemin contourne les gros arbres et les rochers.** Il ne connaissait que les pentes : il te fait maintenant passer à côté des géants de Gangrebois, plus à travers. <!-- option: arrowPath -->
- **La flèche et les points, un seul chemin.** La pointe suit exactement le tracé de la carte, tourne en douceur et ne saute plus d'un chemin à l'autre. <!-- option: arrow -->
- **Un temps d'arrivée juste.** Il suit ta vraie vitesse : à pied, à la nage ou en monture. <!-- option: arrow -->
- **Sous terre aussi.** Dans le repaire des Grumegueules et les tunnels vers le mont Hyjal, la flèche suit le vrai couloir. Dans une autre grotte, elle te ramène par où tu es entré. <!-- option: arrow -->
- **Un rare tout près, en un clic.** Son portrait s'affiche sous les cibles de tes quêtes. Clique dessus pour le cibler, avec ton signe au-dessus de la tête. Allumé pour tous, il se coupe dans Réglages › Carte. <!-- option: rareFaces -->
- **Pas de monstre déjà pris.** Un clic sur une cible ignore ceux qu'un autre joueur attaque déjà, et te le dit s'il n'y en a pas d'autre en vue. <!-- option: questFaces -->
- **Un objectif ne ressemble plus à une quête à prendre.** Sur la carte, l'étape d'une quête en cours porte trois points, plus un « ! ». <!-- option: questAreas -->
- **La bonne étape d'abord.** Un objet à trouver, à utiliser ou un portail à prendre avant le reste, que ton journal ne dit pas : la flèche t'y mène et te dit quoi faire. Une quarantaine de quêtes corrigées, dont « Sabres corrompus ». <!-- option: arrow -->
- **Toutes les quêtes vérifiées.** Chaque objectif a été comparé à la dernière base de Forever. Près de 1 400 quêtes de plus savent où aller quand elles sont finies, surtout les répétables, et l'addon connaît plus de lieux au mont Hyjal. <!-- option: arrow -->
- **Plus léger.** Les quêtes prennent bien moins de mémoire : l'addon ne lit plus que celles de ton journal.
- **Plus fluide.** Changer une pièce d'équipement avec la fenêtre ouverte ne fait plus d'à-coup, et la page Équipement s'affiche deux fois plus vite.
- **Des réglages qui répondent au clic.** Toutes les options ont été essayées une par une. Couper le suivi d'un haut fait, une alerte de rare ou une ligne du sac agit maintenant tout de suite.
- **Plantes de Gangrebois.** La flèche attend que tu sois devant la plante avant de montrer la suivante, et connaît plus d'endroits. <!-- option: goals -->
- **Des repères qui s'effacent.** Un repère posé par FORGEVER part quand tu arrives, quand l'objectif est fini ou quand tu suis autre chose. <!-- option: arrow -->
- **Cibles de tes quêtes, plus claires.** Une carte par quête, avec ses monstres, ton avancée et la distance, et seulement les quêtes de ta zone. Un clic sur le nom d'une quête la suit. <!-- option: questFaces -->
- **La quête au bon endroit.** Le jeu montre parfois une quête dans la mauvaise zone (l'Ambre de sang de Gangrebois, au mont Hyjal). La flèche compare maintenant chaque quête à ses lieux connus et te mène là où elle se fait vraiment. <!-- option: arrow -->
- **Le mont Hyjal et les Rives Claires ont leur vrai chemin.** La flèche ne coupe plus les montagnes : elle te fait entrer à Hyjal par les tunnels au sud du Berceau-de-l'Hiver, et dans les Rives Claires par leurs vraies routes. Le repaire des Grumegueules se traverse aussi. <!-- option: arrowPath -->
- **Des passages plus discrets sur la carte.** Les icônes de passage entre deux zones sont plus petites. <!-- option: lmTransitions -->
- **Le bon vol, en un coup d'œil.** Tu suis une quête ou un objectif loin d'ici ? Chez le maître de vol, une flèche montre le point où descendre. Clique son étiquette, et tu t'envoles. <!-- option: arrowFlight -->
- **Le chemin aussi sur la minicarte.** Les points de la flèche se voient maintenant sur la minicarte, près de toi : ils suivent tes pas, le zoom et la rotation. <!-- option: arrowPathMini -->
- **Tes objectifs, comme des quêtes.** Mets une pièce dans ta liste de souhaits : elle apparaît sous tes quêtes avec ses étapes (le donjon, le boss, la quête, le marchand, les matières). Un clic et la flèche t'y mène. Si tu as déjà une liste de souhaits, ses cinq premières pièces y sont dès ta connexion. Réglages › Quêtes. <!-- option: goals -->
- **Enchantements, métier et réputation aussi.** Le bouton « Suivre à l'écran » de « Mes enchantements », le plan de métier que tu suis et la réputation que tu suis deviennent des objectifs, avec ce qu'il te reste à faire. Pour une pièce à faire fabriquer, le bloc te dit qui la sait. <!-- option: goals -->
- **Des réglages mieux rangés.** Chaque aide est sous le bon titre, avec ses options juste dessous. Et ce qui ne se coupait pas a maintenant son interrupteur : les prix des infobulles, les sons, les boss dits au groupe, et chaque partie de ta fiche partagée avec la guilde.
- **Plus d'aides dès le départ.** Un nouveau joueur commence avec neuf aides de plus, comme les temps de vol ou l'alerte avant la noyade. Tes réglages à toi ne changent pas.
- **Un vrai décompte sur tes recharges.** Le temps qui reste s'écrit en grand sur tes sorts, potions et bijoux, à la place du voile noir qui tourne. L'icône passe en gris et s'assombrit en attendant, puis retrouve ses couleurs. Allumé pour tous, il se coupe dans Réglages › Combat. <!-- option: cdNumbers -->
- **Ta progression à droite de la barre de vie.** Sur un monstre de ta quête, l'image et le « 2/8 » se placent maintenant à droite, après son niveau. Ta place à toi reste si tu l'avais choisie. <!-- option: questMarks -->
- **Plus de saccades à l'hôtel des ventes.** Lire les prix ne fige plus le jeu : le travail se fait en douceur, même sur un petit ordinateur. La lecture dit où elle en est, en pourcentage. Et les prix gardés prennent bien moins de mémoire.
- **La mémoire de tes addons.** Quel addon pèse le plus lourd ? Une liste te le montre, et signale ceux qui grossissent. Un clic déplie les modules d'un addon. Dans Réglages › Général › Aide.
- **Une sauvegarde plus légère.** Le détail des jets de butin de tes donjons prend bien moins de place, sans rien perdre.
- **FORGEVER connaît ton camp et ta race.** Le donneur de quête, le marchand ou le donjon conseillé est toujours du tien, et une pièce que chaque camp obtient par une quête différente te montre la tienne.
- **Bien plus de quêtes de classe.** Le paladin mort-vivant, le chasseur humain, les Célestins, la forme de félin, le crochetage, l'incube, l'armure du guerrier, la robe du mage : chaque étape, avec son donneur.
- **Plus proche de ta classe.** Les munitions du guerrier et du voleur, les poisons, les poudres et les gemmes sont suivis dès que tu en as besoin. Les rappels de buffs connaissent aussi la pierre de soins, la pierre d'âme et la gemme de mana. <!-- option: homeClass -->
- **Les cibles de tes quêtes, à gauche de l'écran.** Le visage en 3D du monstre à tuer, ou de celui qui porte l'objet demandé, avec le logo de la quête et ta progression. Seulement les quêtes de la zone où tu es. Clique dessus : il est ciblé, avec ton signe au-dessus de la tête. Clic droit : la flèche t'y mène. Passe la souris dessus : une poignée apparaît pour déplacer le tout. Allumé dès le départ. <!-- jeu: Les cibles de tes quêtes | Le visage du monstre à tuer, à gauche de l'écran. Un clic le cible. | Ability_Hunter_SniperShot | set:questFaces -->
- **Tes objectifs, racontés comme de vraies quêtes.** Clic droit sur un objectif : le parchemin du journal des quêtes s'ouvre, avec ce qu'on te demande, chaque étape, où la faire, la récompense et le coût. Clique sur une étape : la flèche t'y mène. <!-- jeu: Tes objectifs en quêtes | Une pièce, un métier, une réputation : les étapes, où aller et le coût. | INV_Misc_Book_08 | set:goals | goals -->
- **Où trouver chaque matière.** Enchantement, métier ou recette : chaque ingrédient dit combien il t'en manque et où le prendre : le marchand, le monstre, ta récolte ou l'hôtel des ventes, avec son prix. L'objectif commence par ce qui est dans ta zone. <!-- option: goalsWhere -->
- **Plus rien d'oublié à la banque.** Un objet à rendre n'est coché que s'il est dans tes sacs. Sinon, l'objectif te le dit et t'envoie d'abord à la banque. <!-- option: goalsBank -->
- **Achats au courrier bien comptés.** Un achat déjà relevé et utilisé n'est plus annoncé « dans la boîte aux lettres ». <!-- option: goals -->
- **Objectifs : les noms arrivent toujours.** Après un rechargement, « Objet en chargement… » ne reste plus à l'écran. <!-- option: goals -->
- **À l'hôtel des ventes, tout est prêt.** L'objectif dit quoi acheter, combien et à quel prix environ. Tu ouvres l'hôtel des ventes : l'objet est déjà cherché, il ne reste qu'à l'acheter si tu veux. Et ce qui attend dans ta boîte aux lettres ne t'est plus redemandé. <!-- option: goalsAH -->
- **Le plus proche d'abord.** Un objectif à plusieurs étapes commence toujours par celle que tu peux faire le plus près de toi, et change quand tu voyages. Pour un arcanum, les camps de monstres et les plantes à trouver sont maintenant sur la carte. <!-- option: goals -->
- **Ne plus suivre, en un clic.** Une petite croix à droite de chaque objectif à l'écran. Comme une quête, il reste dans ton journal : tu le reprends quand tu veux. <!-- option: goals -->
- **Une quête à faire ? Tout est dit.** Quand une étape est une quête de ton journal, l'objectif montre ce qu'elle demande, où tu en es (« 7/15 ») et où aller. <!-- option: goals -->
- **Tous les endroits sur la carte.** La carte du monde montre chaque monstre, marchand, plante ou filon utile à tes objectifs. <!-- option: goalsMap -->
- **Suis tout ce que tu veux.** Un donjon, un raid, un accès, une pièce, une monture, une mascotte, un rare, ton prochain rang PvP ou les livres de la bibliothèque : le bouton « Suivre comme une quête » est sur leur page. Un clic pour commencer, un autre pour arrêter. <!-- option: goals -->
- **Donjon ou raid ? D'abord, un groupe.** L'objectif te dit combien de joueurs il faut et à quels niveaux, compte ceux que tu as, puis te mène à l'entrée et coche les boss vaincus. <!-- option: goals -->
- **Encore plus à suivre.** « Suivre comme une quête » : tes sorts à apprendre, ceux de ton familier, une maîtrise d'arme, ton plan de talents, une recette ou une suite de quêtes de classe. Et une réputation suivie te dit maintenant quoi échanger et qui tuer pour la monter. <!-- option: goals -->
- **Meilleur équipement et talents à jour.** Guides, simulations et builds relus le 2 janvier.

## 3.15.1
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : l'addon a de nouveaux fichiers.

### Nouveautés
- **Guilde : un vrai tableau de bord.** La vue d'ensemble montre d'un coup d'œil la prochaine sortie et qui vient, l'état de la guilde pour le raid, et ce qu'il faut surveiller. Un clic sur une ligne ouvre la bonne page. <!-- jeu: Tableau de bord de la guilde | La prochaine sortie, l'état de la guilde et ce qu'il faut surveiller. | INV_Misc_Note_06 | guild -->
- **Guilde : la page Gestion.** Dans Membres, le choix « Gestion » montre qui n'est plus venu depuis un mois, les classes et les rôles qui manquent, et prépare une annonce de recrutement à copier.
- **Guilde : le journal.** Sur l'accueil de la guilde, le choix « Journal » raconte les arrivées, départs, promotions, niveaux 60 et boss de raid vaincus.
- **Carte : un panneau clair pour tes repères.** Le bouton FORGEVER de la carte ouvre un panneau rangé par thèmes, avec des cases à cocher et une explication au survol.

### Améliorations
- **Chat de guilde repliable.** Il se range en bas de la vue d'ensemble : le dernier message reste visible, un clic l'ouvre en grand.
- **Mes enchantements.** Le haut de la page dit pour quelle spé et quelle liste (avant raid, raid ou PvP) les conseils sont faits.
- **Enchantement d'arme du chasseur en PvP.** Il est choisi d'après tes stats : l'Agilité passe devant Croisé. Et une arme à deux mains s'appelle bien « Deux mains » sur la page.
- **Carte d'un seul tenant.** Rares, coffres, bancs de poissons, herbes et minerais, bêtes à dompter et membres de la guilde s'y posent maintenant à leur place.
- **Fenêtre du donjon : des parties repliables.** Un clic sur « Boss », « Pour toi », « Pour le groupe » ou « Quêtes » replie cette partie ; un autre clic la rouvre.
- **Carte : le portrait des rares et un vrai coffre.** Chaque rare montre son visage au lieu d'un simple point (terni s'il est déjà tué) : un seul portrait, ses autres endroits possibles en petits points qui grossissent au survol ; les coffres ont leur icône et les bancs de poissons celle du poisson qu'on y pêche.
- **Rares : rondes et minicarte.** Survole le portrait d'un rare qui patrouille : sa ronde se trace sur la carte. Un endroit que plusieurs rares se partagent n'a plus qu'un point, qui les nomme tous. Nouvelle option : les rares et les coffres aussi sur la minicarte.
- **BiS du chasseur : carquois et munitions.** Deux lignes de plus à ses tableaux : le carquois (ou la giberne) avec son bonus de vitesse de tir, et les munitions avec leurs dégâts. Le paladin « Horion sacré » retrouve son libram.
- **BiS : un tableau plus net.** Les deux anneaux et les deux bijoux sont ensemble dans la colonne du 1er choix. Pour les armes, seule la meilleure sorte est montrée (à deux mains, ou une dans chaque main). <!-- jeu: BiS plus net | Anneaux et bijoux par deux, une seule sorte d'arme. | INV_Sword_39 | gear -->
- **Donjons : les boss en 3D.** La page d'un boss le montre en 3D (glisse pour le tourner, molette pour l'approcher) ; un bouton « 3D » revient au portrait. Sur la carte du donjon : numéros d'ordre, boss survolé en 3D, ses meilleures pièces pour toi, et trois réglages (noms, ordre, « pour moi »). L'image du donjon est en fond de toute la page d'un boss, avec les boss, leurs techniques (avec leur nom) et leur butin dessous. Sous le butin d'un boss, un petit plan montre sa place dans le donjon. La liste des donjons a des images plus grandes. Tous les donjons ouverts ont maintenant leur carte (six de plus), et 60 boss de plus y sont à leur vraie place. <!-- jeu: Les boss en 3D | Chaque boss en 3D, sa place dans le donjon et son butin. | INV_Misc_Head_Dragon_01 | instances -->
- **Alerte de rare : le rare en 3D.** Son modèle 3D flotte à l'écran, sans fond, avec son nom, son niveau et les boutons dessous (réglage « Le rare en 3D »).
- **Sacs : ce qui est à vendre, à part.** « Inutile » devient « Vendre au marchand » et reçoit aussi l'équipement lié qui ne sert à aucune de tes spés ou que ta classe ne peut pas porter. Nouvelle rubrique « Vendre à l'HV » pour l'équipement pas encore lié qui ne t'améliore pas.
- **Sacs : objets de quête à supprimer.** Ceux dont les quêtes sont finies ont leur rubrique « À supprimer ». Avec le réglage « Objet de quête : à garder ou à supprimer », l'infobulle dit pour quelle quête un objet sert encore.
- **BiS : un tableau plus lisible.** Le meilleur choix se détache (bande de couleur, icône plus grande, nom en gras), les 2e et 3e choix sont plus discrets.
- **Sacs : les livres de bibliothèque avec les quêtes.** Ils étaient rangés dans Artisanat.
- **Ventes en route sur la lettre du jeu.** Allumé pour tout le monde, se coupe dans Réglages › Infobulles. Au survol de la lettre près de la minicarte : tes ventes, leur montant et la somme, les marques qui t'attendent (comptées à la fin de chaque partie) et les objets restés dans ta boîte. Les montants s'affichent sans « ≈ ».
- **La lettre reste tant qu'il y a du courrier à ramasser.** Courrier lu mais pas pris : la lettre de la minicarte ne disparaît plus, et montre ce qu'il y a dedans.
- **Sacs : l'argent des ventes n'est plus affiché en bas du sac.** Il reste compté dans le total gris entre parenthèses, et se voit sur la lettre du jeu. Pour le revoir en bas du sac : Réglages › Sacs › « Argent des ventes en route ».
- **Carte : les icônes ne disparaissent plus.** Sur la carte d'un seul tenant, toutes les zones visibles gardent leurs rares, coffres et repères, plus seulement celle du centre.
- **Harmonisations : suivies en direct.** Une quête dont l'objectif est accompli est dite « à rendre », et la page se met à jour dès que ton journal change.
- **Bouton de la minicarte : plus simple.** Clic pour la fenêtre, clic droit pour les réglages. Les raccourcis avec Maj, Ctrl et Alt sont retirés, et l'infobulle est plus courte. Il est un peu plus grand, à 115 % pour tout le monde ; la taille se change dans Réglages › Minicarte › « Taille des boutons » (135 % : la taille de la lune du jeu).
- **Équipement : la page « BiS par emplacement » montre les mêmes choix que l'onglet BiS, ceux des guides.** Plus aucun objet ajouté d'après les stats, dans l'onglet BiS non plus.
- **Infobulles : l'étoile de ta liste de souhaits s'affiche bien.**
- **La fenêtre s'adapte quand la taille de l'écran change.**
- **Petites finitions sur toutes les pages.** D'après une nouvelle série de captures : textes au singulier quand il le faut, nombres à virgule, « Nouveau » bien placé dans la liste des donjons, titres lisibles dans les hauts faits, boutons mieux espacés.
- **Listes : un fondu en bas.** Tant qu'il reste des lignes dessous, la liste s'efface doucement au lieu d'être coupée net.
- **Plus léger pendant le jeu.** L'addon ne refait plus le même travail pour rien : créatures déjà vues au survol, marques de la minicarte, points et trajets dans les zones où il n'y a rien à montrer. Les prix de l'hôtel des ventes prennent aussi moins de place.
- **Butin des boss : un chiffre sur chaque pièce.** En vert ce qu'elle t'apporte, en gris ce qu'elle te ferait perdre, « porté » si tu l'as déjà.
- **Listes d'équipement et poids des stats à jour.** Guides, simulations et listes PvP relus le 29 décembre.

## 3.15.0
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : l'addon a de nouveaux fichiers et un nouveau module.
- **Prix de l'hôtel des ventes partagés.** Les prix lus par ta guilde et par les autres joueurs arrivent chez toi, et les tiens chez eux. C'est allumé pour tout le monde ; tu peux le couper dans Réglages.
- **Objets reçus à l'écran : éteints.** La liste qui défile quand tu ramasses un objet est coupée pour tout le monde. Elle se rallume dans Réglages.

### Nouveautés
- **Où trouver.** Tape le nom d'un ingrédient : la page te dit où le récupérer le plus facilement. Monstres par zone avec leur taux, récolte, pêche, fabrication, coffres. <!-- jeu: Où trouver | Tape un ingrédient : la page te dit où le récupérer le plus facilement. | INV_Misc_Spyglass_02 | find -->
- **Montures et mascottes.** Celles que tu as, celles qui te manquent, et d'où elles viennent : marchand et prix, butin, quête. Un clic pose le repère chez le marchand. <!-- jeu: Montures et mascottes | Celles qui te manquent, et d'où elles viennent. | Ability_Mount_RidingHorse | collection -->
- **La ronde des monstres.** Un monstre qui patrouille ? Un clic trace son chemin sur la carte et sur la minicarte, sans même l'ajouter à ta liste. <!-- jeu: La ronde des monstres | Le chemin d'un monstre qui patrouille, sur la carte et la minicarte. | INV_Misc_Map_01 | skull -->
- **Réputations : comment monter chaque faction.** Les quêtes qui en donnent, leurs points, où les prendre, et ce qu'il reste jusqu'à Exalté. « Suivre cette réputation » marque ses donneurs de quêtes d'un « ! » vert. <!-- jeu: Monter une réputation | Les quêtes qui en donnent, et ce qu'il reste jusqu'à Exalté. | INV_Misc_Note_02 | reps -->
- **Un nouvel accueil.** Ton parcours du jour, de grandes cartes illustrées et ta prochaine étape en grand. <!-- jeu: Nouvel accueil | Ton parcours du jour et ta prochaine étape, en grand. | INV_Misc_Book_09 | home -->
- **Mes enchantements.** Une page pour voir d'un coup d'œil le meilleur enchantement de chaque pièce.
- **Portraits.** Chaque monstre à marquer et chaque rare a maintenant son portrait.
- **Module Monstres.** Monstres à marquer, rondes et « Où trouver » forment un module à part, que tu peux décocher.
- **Aperçu des réglages.** Passe la souris sur un interrupteur : une image montre ce qu'il affiche.
- **Deux mains ou deux armes ?** Dans les listes du meilleur équipement, la page dit ce qui rapporte le plus à ta spé : une arme à deux mains, ou une dans chaque main.

### Améliorations
- **Quêtes et réputations.** Les réputations rejoignent le module des quêtes, et la liste des quêtes se lit en trois groupes.
- **Barre de réputation.** Elle s'allume depuis la page de la faction, d'un clic.
- **Carte du monde.** Les repères de l'addon s'affichent aussi sur une carte d'un seul tenant, si tu en utilises une.
- **Modules.** Familiers se décoche tout seul si tu n'es pas chasseur, et chaque module affiche son poids.
- **Réglages.** Toutes les options d'un sujet se voient sans rien déplier.
- **Bonnes affaires.** Les fabrications à revendre sont classées par fiabilité.
- **Infobulle.** La liste du meilleur équipement PvP y figure aussi.
- **Champs de bataille.** Le bandeau « place prête » se fond dans la fenêtre du jeu, et la moyenne de rang s'affiche seule à côté des logos.
- **Repère de quête sur les monstres.** Il se pose au-dessus de la barre de vie, avec l'image de l'objet à récupérer, ta progression et la chance dessous. Sa lueur est dorée et n'éclaire plus la barre.
- **Hauts faits.** La page prend le parchemin du grimoire du jeu.

### Corrections
- **Flèche.** Une quête à rendre vise bien le personnage de ta zone.
- **Barre des boutons.** Les boutons rangés se voient à nouveau.
- **Réputations.** Un personnage présent dans plusieurs zones est montré dans ton camp, et un apport déjà fait n'est plus proposé.
- **Accueil et guilde.** Quelques noms et textes qui s'affichaient mal sont corrigés.
- **Carte d'un seul tenant.** Les maîtres de vol n'ont plus d'ombre noire dessous.
- **Rang moyen au raid.** Le message du début de partie part plus tôt.

## 3.14.0
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : l'addon a de nouveaux fichiers et un nouveau module.

### Nouveautés
- **Enchantements : tes courses en un clic.** Sur chaque pièce, les composants de l'enchantement conseillé et ce que tu as déjà. Un bouton les met dans ta liste de courses, un autre y met tous ceux qui te manquent. <!-- jeu: Enchantements en courses | Les composants de l'enchantement conseillé, dans ta liste de courses en un clic. | Trade_Engraving | gear -->
- **Courses à l'hôtel des ventes.** Ta liste avec le prix de chaque ligne, le total et l'or qu'il te manque. Un rappel discret te dit combien il reste à acheter, sans rien ouvrir à ta place. <!-- jeu: Courses à l'hôtel des ventes | Ta liste, le prix de chaque ligne et le total, avec un rappel discret. | INV_Misc_Coin_02 | set:ahShopHint | ahShopHint -->
- **Arcanums : la quête du libram expliquée.** Ce qu'il faut apporter, objet par objet, où le trouver, et l'or que demande le PNJ. <!-- jeu: Quête du libram | Ce qu'il faut apporter pour ton arcanum, et où le trouver. | INV_Misc_Book_11 | gear -->
- **Artisans de ta guilde.** Ceux qui savent poser l'enchantement, en ligne d'abord. Un clic sur un nom prépare ton message : il ne reste qu'à l'envoyer.
- **Réglages dans les nouveautés.** Chaque nouveauté s'allume ou s'éteint dans cette fenêtre, et les aides conseillées encore éteintes chez toi y sont proposées.
- **Module Sacs.** Les sacs rangés, le tri et « Tes objets » forment un module à part, que tu peux décocher.
- **Enchantements PvP.** Cou, épaules et main gauche sont conseillés. Le cou ne l'était jamais.

### Améliorations
- **« Meilleur » dans l'infobulle.** Quand deux objets portent le même nom, la ligne dit d'où vient le meilleur.
- **Équipement.** Un objet qui demande un métier n'est plus conseillé si tu ne l'as pas, et un objet écarté laisse sa place au choix suivant.
- **Hôtel des ventes.** Une lecture interrompue n'efface plus les prix ni les bonnes affaires.
- **Banque de guilde.** Tu choisis les onglets partagés, et un onglet que tu ne vois pas garde ce qu'on en savait.
- **Meilleur équipement à jour.** Les listes des guides sont relues au 25 décembre.

### Corrections
- **Banque de guilde.** Une erreur à l'ouverture de la page, après avoir ouvert ta banque, est corrigée.
- **Sacs pleins.** Sans marchand, un objet de valeur marqué « à vendre » n'est plus proposé à jeter en premier.
- **Jeu en anglais.** Les maîtres de métier et les bénéfices sont retrouvés.
- **Carte.** Un seul point quand un banc de poissons et un coffre sont au même endroit.

## 3.13.0
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : l'addon a de nouveaux fichiers et de nouveaux modules.

### Nouveautés
- **L'onglet BiS.** Le meilleur équipement de toutes les classes et spés, emplacement par emplacement : avant raid, avec le raid, par phase de niveau et en PvP. <!-- jeu: L'onglet BiS | Le meilleur équipement de chaque classe, emplacement par emplacement. | INV_Sword_39 | gear -->
- **Rares et coffres.** Un module à part : les monstres rares et les coffres sur la carte, ce qu'ils donnent, et une alerte quand un rare est près de toi. <!-- jeu: Rares et coffres | Sur la carte, avec leur butin et une alerte quand l'un d'eux est près de toi. | INV_Misc_Head_Dragon_01 | rares | rareAlert -->
- **Sacs pleins.** Quand un objet n'entre plus, l'addon te dit lequel et comment faire de la place : regrouper, ranger, utiliser, vendre, et seulement ensuite jeter ce qui vaut le moins. <!-- jeu: Sacs pleins | L'objet qui n'entre pas, et comment lui faire de la place sans rien perdre. | INV_Misc_Bag_10 | set:bagsFull -->
- **Tes objets.** Une fenêtre qui range tes sacs et ta banque par ce qu'il y a à en faire : quêtes, métier, à ouvrir, à vendre. Avec tes listes, tes notes et tes marques. <!-- jeu: Tes objets | Tes sacs et ta banque, rangés par ce qu'il y a à en faire. | INV_Misc_Note_01 | set:reviewOpen -->
- **À quoi sert cet objet ?** L'infobulle te le dit : les quêtes et les métiers qui le demandent, ce qu'ouvre une clé, ce qu'un repas ou une potion t'apporte. Chaque ligne s'allume dans les Réglages. <!-- jeu: À quoi sert cet objet ? | Quêtes, métiers, clés, repas : l'infobulle te le dit. | INV_Misc_Book_09 | set:useQuest -->
- **Macro du crâne.** Un bouton pour ta barre d'action : il cible le monstre que tu as choisi pour la zone et lui met un crâne. <!-- jeu: Macro du crâne | Un appui cible le monstre choisi et lui met un crâne. | INV_Misc_Bone_HumanSkull_01 | set:skullMacro -->
- **Fiche d'un objet.** Tout ce que l'addon sait d'un objet, d'où il vient, ta note et tes listes. Une touche l'ouvre sur l'objet survolé, ou écris /wfo objet suivi de son nom.
- **Classement de tous les joueurs.** Vitesse des donjons et rang PvP, entre tous ceux qui ont l'addon, même sans guilde.
- **Hôtel des ventes.** Trois nouvelles vues : Portefeuille, Tendances et Lot du jour, qui te dit quoi fabriquer avec ton or.
- **Désenchantement.** Les chances de WoW Forever sur chaque objet, et l'addon apprend de tes résultats.
- **Ensemble complet.** Les pièces qui vont le mieux ensemble, avec tes minimums de stats.
- **Objets écartés.** Un objet, un boss ou un donjon dont tu ne veux pas : il n'est plus conseillé.
- **Banque rangée comme le sac.** Les mêmes rubriques, tous les onglets réunis.
- **Bancs de poissons sur la carte.** Les endroits connus, et ceux où tu en pêches un. À allumer dans les Réglages. <!-- option: fishPools -->
- **Champ de bataille.** Le temps qu'il te reste pour accepter ta place.
- **Coup de grâce.** Son icône apparaît quand il suffirait à finir ta cible. À allumer dans les Réglages. <!-- option: executeKill -->

### Améliorations
- **Mes personnages.** Une carte par personnage, avec sa prochaine chose à faire.
- **Talents.** Le prochain point de ton plan, et les talents d'un joueur que tu inspectes.
- **Aperçu des drains.** Un crâne quand tes sorts en cours suffisent à tuer le monstre. <!-- option: drainKill -->
- **Infobulles plus lisibles.** Un fond plein sur nos fenêtres, les prix écrits comme ceux du jeu, et la date du prix de l'hôtel des ventes.
- **Prix sur chaque case du sac.** Celui qui rapporte le plus, marchand ou hôtel des ventes.
- **Monstres à marquer.** Tous les monstres de la zone, pas seulement les rares.
- **Noms d'objets en français.** Dans les listes de butin et les ensembles.
- **Chaque page revue.** Moins de vide, les mêmes nombres partout, et rien de proposé que tu as déjà.
- **Meilleur équipement à jour.** Les listes des guides sont relues au 23 décembre.

### Corrections
- **Donjons et raids.** Une erreur à l'ouverture de la page est corrigée.
- **Objets « … du singe » et autres.** Leurs vraies caractéristiques partout.
- **Gain des bijoux.** Plus de « +100 % » sur tous les bijoux.
- **Ventes en route.** Le prix est noté dès la mise en vente.
- **Baguettes d'enchanteur.** Leur désenchantement n'est plus estimé à tort.

## 3.12.0
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : l'addon a de nouveaux fichiers.

### Nouveautés
- **L'onglet Familiers.** 697 bêtes en 3D pour les chasseurs. Dis ce que tu cherches : une technique, la meilleure bête, une belle apparence ou une bête près de toi. <!-- jeu: L'onglet Familiers | 697 bêtes en 3D, et celles qui te conviennent le mieux. | Ability_Hunter_BeastTaming | pets -->
- **Les bêtes rares sur la carte.** Où elles apparaissent, quand tu les as vues, et une alerte quand l'une d'elles est près de toi. À allumer dans les Réglages.
- **Récompenses PvP.** Armures par rang, armes et sceaux. Choisis ce que tu veux : l'addon additionne l'honneur et les marques à farmer, et te dit le rang nécessaire. <!-- jeu: Récompenses PvP | L'honneur, les marques et le rang qu'il te faut pour ce que tu veux. | INV_BannerPVP_02 | pvpshop -->
- **Aperçu de tes drains.** Sur la barre de vie d'un monstre, jusqu'où tes sorts en cours vont la faire descendre. À allumer dans les Réglages. <!-- jeu: Aperçu de tes drains | Jusqu'où tes sorts en cours vont faire descendre la cible. | Spell_Shadow_LifeDrain02 | set:drainPreview -->
- **Barre d'ensembles.** Raid, PvP, ce que tu veux : un clic change tout ton équipement. À allumer dans les Réglages. <!-- jeu: Barre d'ensembles | Un clic change tout ton équipement. | INV_Chest_Plate06 | set:setBar -->
- **L'argent de tes ventes.** En bas du sac : ce que l'hôtel des ventes te doit, et dans combien de temps le courrier arrive. <!-- jeu: L'argent de tes ventes | En bas du sac : ce que l'hôtel des ventes te doit, et quand. | INV_Letter_15 | set:bagSales -->
- **Marques et monnaies en bas du sac.** Tes marques avec leur maximum, tes munitions, et le total en po si tu vends tout. <!-- jeu: Marques et monnaies en bas du sac | Tes marques, tes munitions, et le total si tu vends tout. | INV_Misc_Coin_01 | set:bagView -->
- **Avant raid, raid ou PvP.** Un seul choix, gardé pour chaque spé : conseils, étoiles et enchantements le suivent partout.
- **Toutes les classes et spés.** Regarde la liste BiS de n'importe quelle spé, d'un clic sur son icône.
- **Comparer deux objets.** Côte à côte, avec ce que chacun t'apporte.
- **Où vendre ton équipement.** « HV » ou « PNJ » sur chaque pièce à vendre de ton sac. À allumer dans les Réglages.
- **Rang moyen dit au raid.** Au début d'un champ de bataille, un message avec le rang moyen des deux camps. À allumer dans les Réglages.

### Améliorations
- **Des pages plus claires.** En haut de chaque page : où tu en es, et quoi faire maintenant. Avec Précédent et Suivant, et moins de lignes dans le menu.
- **Onglet PvP refait.** Ton rang, tes champs de bataille et tes récompenses, chacun sa page.
- **Donjons et raids.** Le plus utile pour toi d'abord, avec l'état de chaque instance.
- **Infobulles plus courtes.** L'essentiel en une ligne. Garde Maj enfoncé pour tout le détail.
- **Jauge de menace redessinée.** Plus fine, avec le pourcentage sur ta cible, et jamais sur les joueurs.
- **Îles des Sombrelances.** Le temps avant la prise de chaque base attaquée est de retour.
- **L'étoile aussi sur les enchantements.** Quand le tien est le meilleur pour ta spé et ton objectif.
- **Fenêtre du personnage.** Celle du jeu a maintenant l'allure de la page Équipement.
- **Meilleur équipement à jour.** Les listes sont relues au 23 décembre, après la mise à jour du jeu. Le chasseur Maîtrise des bêtes change le plus.
- **L'addon se vérifie tout seul.** Il compare ses données à ce que tu vois en jeu. Rien ne quitte ton PC.
- **Des aides déjà allumées.** Un nouveau joueur commence avec quinze aides discrètes. Tes réglages à toi ne changent pas.
- **Bouton de cible et bilan de fin de champ de bataille retirés.** Ils n'apportaient pas assez.

### Corrections
- **Prix de l'hôtel des ventes.** Un objet « … du singe » n'affiche plus un vieux prix au-dessus du marché.
- **Gains justes.** Plus de pourcentages gonflés sur les pièces conseillées par les guides.
- **Tableau des scores.** Regarder l'onglet d'un camp ne cache plus l'autre dans l'aide en champ de bataille.
- **Plus d'objets grisés pour rien.** Les sacs reprennent leurs couleurs quand tu quittes un marchand.
- **Donjons et raids.** La page s'affiche à nouveau quand un raid est déjà fait cette semaine.
- **Montures et insignes.** L'infobulle ne les dit plus inutiles.
- **Pièces d'ensemble à fabriquer.** Un clic ouvre leur recette.

## 3.11.0
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : l'addon a de nouveaux fichiers.

### Nouveautés
- **Une fenêtre toute neuve.** Huit onglets en haut, les pages du sujet à gauche, et ton personnage dès l'accueil. Tu peux l'agrandir à la souris. <!-- jeu: Une fenêtre toute neuve | Huit onglets en haut, les pages à gauche, ton personnage à l'accueil. | logo | home -->
- **Sacs rangés par usage.** Tous tes sacs dans une seule fenêtre : équipement, consommables, quêtes, artisanat, PvP. Crée tes propres rubriques, et mets toute une tenue d'un clic. <!-- jeu: Sacs rangés par usage | Tous tes sacs dans une fenêtre, avec tes propres rubriques. | INV_Misc_Bag_10 | set:bagView -->
- **Aide en champ de bataille.** Le temps avant la prise de chaque base, le rang moyen des deux camps, et le détail des équipes au survol. <!-- jeu: Aide en champ de bataille | Le temps avant chaque prise, et le rang moyen des deux camps. | INV_BannerPVP_02 | set:bgHelper -->
- **Tes champs de bataille notés.** Victoires, honneur, durée et attente de chaque partie, et ce qui rapporte le plus cette semaine. <!-- jeu: Tes champs de bataille notés | Victoires, honneur, durée et attente de chaque partie. | INV_BannerPVP_01 | set:bgStats -->
- **Les hauts faits d'origine.** Retrouve-les dans la fenêtre de ton personnage, avec les statistiques et le suivi à l'écran. <!-- jeu: Les hauts faits d'origine | Dans la fenêtre de ton personnage, avec les statistiques. | INV_Misc_Trophy_Gold -->
- **La carte des donjons.** Les boss à leur place et ta position. Clique sur un boss pour voir son butin. <!-- jeu: La carte des donjons | Les boss à leur place, leur butin d'un clic. | INV_Misc_Map_01 -->
- **Des modules à la carte.** PvP, hôtel des ventes, guilde, quêtes, hauts faits, héritage et familiers : décoche ce qui ne te sert pas, l'addon s'allège d'autant.
- **Meilleur équipement : raid et PvP.** Choisis ta liste : avant raid, avec le butin de raid, ou PvP.
- **Guide de l'héritage.** Les points qui te restent à gagner, et comment les obtenir.
- **Jauge de menace.** Une barre sous le monstre pour savoir si tu vas l'attirer. À allumer dans Réglages, sujet Combat.
- **Gear Score.** Le nombre que tout le monde connaît, sur toi et sur les autres. À allumer dans les Réglages.
- **Vitesse des donjons.** Les records de la guilde donjon par donjon, avec ta place.
- **Sorts des boss.** Ce que chaque boss lance, sur sa fiche.

### Améliorations
- **Meilleur équipement à jour.** Toutes les listes sont relues au 22 décembre, et chaque spé a maintenant sa liste de raid.
- **Harmonisations complètes.** La Clé écarlate, le Tome de Dalaran, la Broche des Gardiennes et toute la suite du sceptre d'Ahn'Qiraj.
- **Objets mieux cherchés.** Filtre par caractéristique et par résistance.
- **Réglages plus courts.** Rangés par sujet, avec l'essentiel d'abord.
- **Beaucoup moins de messages.** Plus rien n'arrive tout seul à l'écran, sauf ce que tu as allumé.
- **Plus léger pendant le jeu.** Moins de calculs en combat, dans les sacs et en champ de bataille.
- **Suggestions de quêtes retirées.** Celles qui étaient en pause ne reviendront pas. Les objectifs de tes propres quêtes restent sur la carte.

### Corrections
- **« Buff manquant » juste.** Un buff actif n'est plus annoncé manquant en combat ou en champ de bataille.
- **« BiS » seulement pour qui peut le porter.** L'infobulle ne conseille plus une arme à une classe qui ne la manie pas.
- **Le prix du plan, pas de l'objet.** L'infobulle d'un plan ou d'un patron montre enfin son propre prix.
- **Stratholme du bon côté.** La fenêtre du donjon ne se trompe plus entre la partie vivante et la partie mort-vivante.
- **Transports à l'heure.** Le temps avant le départ ne se dérègle plus.
- **Partage d'objet réparé.** Maj + clic envoie aussi les objets que le jeu n'a pas encore chargés.

## 3.10.3
### Nouveautés
- **Le gain sur les jets de butin.** Au-dessus de la fenêtre du jet : ce que l'objet t'apporte, et à qui d'autre il sert dans ton groupe. Avec « Étoile et flèche sur les jets », dans les Réglages. <!-- jeu: Le gain sur les jets | Ce que l'objet t'apporte, et à qui d'autre il sert dans ton groupe. | INV_Misc_Dice_01 | set:rollWho -->

### Améliorations
- **Les boss dans l'ordre du donjon.** La fenêtre du donjon les range dans l'ordre où tu les croises.
- **Butin du groupe masquable.** Dans les Réglages, la fenêtre du donjon peut ne montrer que ton butin.
- **Rappels plus discrets.** Les icônes des buffs et du familier n'apparaissent qu'en instance ou en combat, et les boutons de tes barres ne brillent plus.
- **Meilleur équipement à jour.** Les listes des guides sont relues au 15 décembre.
- **Jeux de la guilde retirés.** Ils ne font plus partie de l'addon.

### Corrections
- **Stratholme côté mort-vivant reconnu.** Par la porte de service, la fenêtre du donjon montre la bonne partie.
- **« Sauté » seulement à raison.** Là où l'ordre des boss est libre, comme à Stratholme, plus aucun boss n'est marqué sauté à tort.
- **Artisans de la guilde justes.** Un membre n'est plus montré comme artisan d'un métier qu'il n'a pas.
- **Barre de la minicarte complète.** Elle range aussi les boutons qu'elle oubliait.
- **Clic dans les sacs plus bloqué chez le marchand.** Ouvrir un donjon depuis la carte du monde laisse la carte ouverte : ferme-la avec Échap.

## 3.10.2
### Important
- **Aides des quêtes en pause.** Les quêtes sur la carte, dans l'infobulle des PNJ et la tournée de la flèche sont coupées pour tout le monde, le temps de les fiabiliser : elles proposaient parfois des quêtes inutiles ou fausses. Tes réglages sont gardés pour leur retour.

### Corrections
- **Plus d'« action bloquée » en ouvrant la guilde.** Pendant un combat, un boss ou un champ de bataille, la page Guilde ne déclenche plus d'erreur.
- **Hôtel des ventes plus fluide.** Plus de petit arrêt du jeu en cliquant sur « HV » quand tu as beaucoup de prix enregistrés.

## 3.10.1
### Nouveautés
- **Graphique des prix.** Le prix le plus bas d'un objet sur 30 jours, et heure par heure aujourd'hui. À allumer dans les Réglages, puis « Prix sur 30 jours » dans l'onglet de l'hôtel des ventes. <!-- jeu: Graphique des prix | Le prix d'un objet sur 30 jours et heure par heure, à allumer dans les Réglages. | INV_Misc_Note_01 | set:ahChart -->
- **Scan complet repris.** Si un autre addon d'enchères lit tout l'hôtel des ventes, FORGEVER reprend ses prix à jour : plus besoin de relire. À allumer dans les Réglages. <!-- jeu: Scan complet repris | Les prix lus par un autre addon d'enchères, à allumer dans les Réglages. | INV_Misc_Coin_01 | set:ahFullScan -->

## 3.10.0
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : l'addon a de nouveaux fichiers.

### Nouveautés
- **Talents pour toutes les classes.** Prépare les talents de n'importe quelle classe, point par point, et vois l'ordre des points sous les arbres. <!-- jeu: Talents pour toutes les classes | Prépare les talents de n'importe quelle classe, point par point. | Ability_Marksmanship | talents -->
- **Monter un métier au moindre coût.** Le chemin le moins cher jusqu'au rang suivant : fabriquer ou acheter, avec ce que tes autres personnages ont déjà. <!-- jeu: Monter un métier au moindre coût | Le chemin le moins cher, fabriquer ou acheter. | Trade_BlackSmithing | profs -->
- **Tournée de quêtes.** Les quêtes de ta zone dans le meilleur ordre, à pied sur le vrai relief, avec ce que chacune rapporte. <!-- jeu: Tournée de quêtes | Les quêtes de ta zone dans le meilleur ordre, et ce que chacune rapporte. | INV_Misc_Map_01 | set:questTour -->
- **Liste de courses complète.** Les composants intermédiaires, qui peut les fabriquer et où trouver le reste : herbes, filons, marchands ou monstres. <!-- jeu: Liste de courses complète | Les intermédiaires, qui les fabrique et où trouver le reste. | INV_Misc_Bag_10 | profs -->
- **Soirée de raid.** Prépare la sortie, les réservations et les places en quelques clics. <!-- jeu: Soirée de raid | La sortie, les réservations et les places en quelques clics. | INV_Misc_Note_06 | g:events -->
- **Hôtel des ventes.** Un clic achète une amélioration ou un objet de ta liste de souhaits. <!-- jeu: Hôtel des ventes | Un clic pour acheter une amélioration ou un souhait. | INV_Misc_Coin_02 | ah -->
- **Jeux de la guilde.** Des tables à plusieurs, ouvertes à tous, avec leur historique.
- **Faveur des marchands.** Ton objectif, le prix selon la quantité et les recettes qui y mènent.
- **Carte des herbes et des filons.** Ce que ta compétence permet déjà de récolter, et où.
- **Aperçu de la guilde en 3D.** Tes guildiens en 3D, même ceux qui n'ont pas l'addon.
- **Profils de réglages.** Un profil par personnage, à envoyer à un ami.
- **Fenêtre du donjon.** L'écart à ton record en direct, et tes jets de butin juste à côté.
- **Familiers.** La bête à apprivoiser ciblée d'un clic, ton écurie et tes techniques retenues.
- **Harmonisations.** Un repère au départ et au rendu de chaque étape.
- **Ensembles.** Un nom, une icône et la source de chaque pièce.

### Améliorations
- **Tout est à la carte.** Pour un nouveau joueur, chaque fonction est coupée au départ : allume celles qui te servent dans les Réglages, ou toutes d'un clic. Si tu avais déjà l'addon, tes choix restent.
- **Tes réglages repris.** Tu viens d'un autre addon tout-en-un ? Tes réglages, tes personnages et tes listes sont repris à ta première connexion.
- **Récompenses de quête.** Une flèche sur chaque amélioration, aussi dans le journal.
- **Barre d'infos.** La pierre de foyer et les fenêtres du jeu d'un clic, et des infos que tu ranges en les glissant.
- **Recherche.** Elle trouve aussi les livres, les familiers, les talents, les maîtres, les vols et les quêtes de classe.
- **Infobulles.** D'où vient un objet, même sans son score.
- **Version plus récente.** Celle d'un joueur de ton groupe ou de ton raid est annoncée aussi.
- **Meilleur équipement.** Les listes des guides ont été relues le 13 décembre.

### Corrections
- **Actions bloquées par le jeu.** Plus aucune option n'écrit dans les fenêtres du jeu : le clic droit dans les sacs n'est plus bloqué.
- **Clés d'accès.** Une clé utilisée ou détruite garde l'accès obtenu.
- **Métiers.** Potions décolorées, seuils des maîtres et composants corrigés.
- **Personnages.** Ton expérience et ton repos sont bien gardés à la déconnexion.
- **Jeux de la guilde.** Une déconnexion en pleine partie libère la table.

## 3.9.10
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : l'addon a de nouveaux fichiers.

### Nouveautés
- **Une flèche vers ta quête.** Elle te montre la direction, la distance et le temps qu'il reste, et passe par les vols et les bateaux quand c'est plus rapide. <!-- jeu: Une flèche vers ta quête | Direction, distance et temps, vols et bateaux compris. | INV_Misc_Map_01 | set:arrow -->
- **Fenêtre du donjon refaite.** Un portrait par boss, coché une fois vaincu, ton temps, ton or, et ce qui peut encore tomber pour toi et pour ton groupe. Les boss rares ont leur étoile. <!-- jeu: Fenêtre du donjon refaite | Les boss en portraits, ton temps, ton or et le butin pour toi et ton groupe. | INV_Misc_Key_10 | set:dungeonWindow -->
- **Classement PvP de la guilde.** Un podium, la course au rang 14 et des trophées remis en jeu chaque semaine. <!-- jeu: Classement PvP de la guilde | Un podium, la course au rang 14 et des trophées chaque semaine. | INV_BannerPVP_01 | g:pvp -->
- **Compteur de farm.** Un bouton sur ta barre d'action l'allume et le coupe : tu vois l'or gagné et l'or par heure. <!-- jeu: Compteur de farm | Ton or gagné et ton or par heure, d'un bouton sur ta barre d'action. | INV_Misc_Coin_02 | set:farm -->
- **Nourrir ton familier.** Quand il a faim, une petite carte te propose un plat de tes sacs. Un clic et il mange. <!-- jeu: Nourrir ton familier | Il a faim ? Une petite carte, un clic, et il mange. | Ability_Hunter_BeastTraining | set:petAlert -->
- **Les nouveaux raids.** Les boss et le butin du Sommet d'Hyjal et des Profondeurs des Saisons, avec ce qui t'améliore. <!-- jeu: Les nouveaux raids | Sommet d'Hyjal et Profondeurs des Saisons : leurs boss et leur butin. | INV_Misc_Head_Dragon_01 | instances -->
- **Page PvP refaite.** Ton rang, ce que chaque rang débloque, tes meilleures pièces PvP et le champ de bataille de l'appel aux armes.
- **Objets de quête.** L'infobulle d'un monstre dit ce qu'il te donne pour tes quêtes, et avec quelle chance. Sur place, un bouton te propose l'objet à utiliser.
- **Marquer un objet.** À vendre ou à garder : c'est toi qui choisis, l'addon s'en souvient.

### Améliorations
- **Prochain arrêt en vol.** Le prochain maître de vol où tu peux descendre, dans combien de temps, et le bouton juste à côté. Les temps de vol sont aussi plus justes.
- **Infobulles plus courtes.** Elles ne répètent plus ce que le jeu écrit déjà.
- **Boss déjà tombés.** Si tu rejoins un donjon en route, ton groupe te dit quels boss sont vaincus.
- **Meilleur équipement.** Les listes des guides ont été relues après l'ouverture des raids.
- **Menu de la guilde.** Sorties, disponibilités et accès sont réunis sous « Raids ».
- **Petites fenêtres.** Vol, bateau, donjon et farm ont maintenant l'allure des infobulles du jeu.
- **Hôtel des ventes.** La lecture des prix ne fait plus ralentir le jeu.
- **Connexion dans un donjon plus fluide.** La fenêtre du donjon attend que l'addon ait fini de se préparer, sans à-coup.
- **Addon plus léger.** Les polices pèsent deux fois moins, pour un téléchargement plus rapide.

### Corrections
- **Armes à deux mains.** Les gains annoncés à un membre du groupe qui en porte une étaient trop élevés.
- **Transmogrification.** Deux versions d'une même pièce ne comptent plus deux fois.
- **Hôtels des ventes neutres.** Leur commission de 15 % est comptée, et leurs prix ne se mélangent plus aux tiens.
- **Prix de la guilde.** Leur réception reprend après une déconnexion.
- **Recettes d'enchantement.** La coche ✓ s'affiche de nouveau quand ta réputation est déjà suffisante.
- **Actions du jeu bloquées.** Les questions de l'addon ont leur propre fenêtre : « Annuler » de la déconnexion et d'autres boutons du jeu ne sont plus bloqués après elles.
- **Rapports d'erreurs.** Les erreurs des autres addons ne sont plus envoyées comme les nôtres.
- **Transmutations.** Le temps de recharge ne s'affiche plus que si tu sais faire l'arcanite.

## 3.9.9
### Nouveautés
- **Tout acheter.** Dans « Bonnes affaires », un bouton prend à la suite tout ce qui est moins cher que chez le marchand, jamais au-dessus. Reclique pour chaque achat : c'est le jeu qui le demande. <!-- jeu: Tout acheter | Un seul bouton pour tout ce qui est moins cher que chez le marchand. | INV_Misc_Coin_02 | ah -->
- **À fabriquer pour revendre.** Les recettes de tes personnages qui rapportent, une fois payés les composants, la commission et le dépôt. Un clic met les composants dans ta liste de courses. <!-- jeu: À fabriquer pour revendre | Tes recettes qui rapportent, composants, commission et dépôt compris. | Trade_BlackSmithing | ah -->
- **Mes achats.** Tout ce que tu achètes à l'hôtel des ventes, jour par jour, et ce que tu as dépensé. <!-- jeu: Mes achats | Ce que tu as acheté à l'hôtel des ventes, et ce que tu as dépensé. | INV_Misc_Bag_10 | ah -->
- **Filtres de l'hôtel des ventes.** Cherche par niveau, niveau d'objet et prix, et fixe un prix maximum à chaque objet de tes listes. <!-- jeu: Filtres de l'hôtel des ventes | Niveau, niveau d'objet, prix, et un prix maximum dans tes listes. | INV_Misc_Spyglass_03 | ah -->
- **Chat de guilde.** Lis et écris à ta guilde depuis son accueil. Les officiers y ont aussi leur canal. <!-- jeu: Chat de guilde | Lis et écris à ta guilde depuis son accueil. | INV_Letter_15 | guild -->

### Améliorations
- **Discussion tranquille.** L'addon n'écrit plus tout seul dans ta discussion : ses messages passent un instant à l'écran. <!-- jeu: Discussion tranquille | Les messages de l'addon passent un instant à l'écran, plus dans la discussion. | INV_Misc_Note_05 -->
- **Cadre de vol.** Où tu vas, le temps qu'il reste en grand, et le bouton pour descendre au prochain arrêt, dans un seul cadre.
- **Prix partagés avec la guilde.** Quand un membre lit les prix, toute sa lecture arrive aux autres, plus seulement une partie.

### Corrections
- **Onglet de l'hôtel des ventes.** Il ne se cache plus sous ceux d'un autre addon, et un seul onglet est allumé à la fois.
- **Liste de courses.** Les composants en vente ne sont plus annoncés « pas en vente ».
- **Prix des objets ramassés.** Un objet « du singe » ou « du tigre » n'affiche plus le prix d'une autre version, parfois bien plus chère.
- **Améliorations en vente.** La page ne reste plus vide quand tes filtres cachent tout.
- **Butin des boss.** La liste ne saute plus quand tu la fais défiler.

## 3.9.8
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : l'addon a de nouveaux fichiers.

### Nouveautés
- **Métiers refaits.** Chaque recette dit ce qu'elle fait, ses composants, où l'obtenir et qui sait la faire dans ta guilde. Cherche « agilité » et toutes les recettes qui en donnent s'affichent. <!-- jeu: Métiers refaits | Chaque recette : son effet, ses composants, où l'obtenir et qui sait la faire. | Trade_BlackSmithing | profs -->
- **Hôtel des ventes refait.** Dans l'onglet FORGEVER, vends tes sacs au bon prix, achète, suis tes enchères et garde tes listes d'achats. <!-- jeu: Hôtel des ventes refait | Vendre au bon prix, acheter, et voir les bonnes affaires du moment. | INV_Misc_Coin_02 | ah -->
- **Bonnes affaires.** Clique sur « Lire les prix » : les objets vendus moins cher que chez le marchand, ou bien en dessous de leur prix habituel, s'affichent avec ton gain.
- **Liste de courses.** Ajoute plusieurs fabrications : les composants s'additionnent et un petit suivi à l'écran montre ce qui te manque.
- **Quêtes des donjons.** La fiche d'un donjon montre les quêtes à prendre avant d'y aller, où est le donneur et ce que tu y gagnes, avec un repère sur la carte. <!-- jeu: Quêtes des donjons | Les quêtes à prendre avant d'entrer, le donneur et un repère sur la carte. | INV_Misc_Note_01 | instances -->
- **Raids de la semaine.** Les raids déjà faits et ceux encore libres, pour chacun de tes personnages. La guilde voit aussi qui est encore libre. <!-- jeu: Raids de la semaine | Ce qui est fait, ce qui est encore libre, pour tous tes personnages. | INV_Misc_Key_10 | saves -->
- **Un équipement par spé.** Enregistre ta tenue de chaque spé et remets-la d'un clic ; l'addon la propose quand tu changes de spé.
- **Aides de jeu.** Ramassage rapide, objets gris vendus, réparation, réapprovisionnement, rappel de buffs, barre d'infos, discussion à copier… Garde celles qui te servent dans les Réglages. <!-- jeu: Aides de jeu | Butin rapide, vente, réparation, rappel de buffs, barre d'infos : à toi de choisir. | INV_Misc_EngGizmos_30 | settings:perso -->
- **Carte du monde complétée.** Entrées des donjons, maîtres de vol, bateaux et zeppelins avec leur prochain départ, et le temps de chaque vol.
- **Une seule recherche.** Tape un mot en haut de la fenêtre : une page, un boss, un objet, une recette, une quête ou un membre. <!-- jeu: Une seule recherche | Page, boss, objet, recette, quête ou membre : tout se trouve en haut de la fenêtre. | INV_Misc_Spyglass_02 -->
- **Pour qui est cet objet ?** L'infobulle liste les classes et les spés pour qui l'objet est dans les cinq meilleurs avant les raids.

### Améliorations
- **Menu plus simple.** Une seule rangée de boutons sous la bannière, des deux côtés, et une fenêtre plus grande.
- **Réglages réunis.** Tout est sur une page, rangé par sujet, avec une recherche.
- **La vitrine devient « Aperçu ».** Toute la guilde connectée tient sur une seule page, toi en premier. Chacun tient ses propres armes, les familiers sont plus grands, derrière leur maître, et plus rien n'est coupé.
- **Transmogrification.** Les ensembles gris, blancs et verts sont là aussi, avec une recherche et un filtre de qualité.
- **Chance de butin.** La fenêtre du donjon et les infobulles montrent la chance qu'un objet tombe.
- **Temps du donjon.** Durée, expérience, or et ton meilleur temps.
- **Talents conseillés.** Le build sur lequel les guides s'accordent, pour chaque spé.
- **Fenêtre transparente en déplacement.** Elle s'efface quand tu marches pour te laisser voir où tu vas.
- **Plus rapide.** Les pages s'affichent deux fois plus vite et plus rien n'est recalculé en combat.

### Corrections
- **Armes en 3D.** Les autres membres n'apparaissent plus avec les tiennes.
- **Conseils d'armes.** Chaque spé ne voit que les armes de son style : bouclier, deux mains ou deux armes.
- **Prix de l'hôtel des ventes.** L'infobulle montre le prix le plus récent, avec son âge, à côté de ce que donne le marchand. Une lecture interrompue ne fait plus perdre les prix déjà connus.
- **Améliorations annoncées à tort.** Retirer une pièce ou gagner un niveau n'affiche plus « Amélioration ramassée ».

## 3.9.7
### Améliorations
- **Membres à mettre à jour.** Un petit triangle à côté du nom remplace le numéro de version ; sa version s'affiche au survol.

### Corrections
- **Cadres du personnage, du familier et de la cible.** Ils retrouvent l'image du jeu : les portraits 3D sont retirés.
- **Fenêtre des nouveautés.** Ses textes s'affichent dès l'ouverture.

## 3.9.5
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : l'addon change de dossier.

### Nouveautés
- **Nouveau nom : FORGEVER.** Nouveau nom, nouveau logo et nouveau dossier. Rien à faire : tes réglages et tes données suivent tout seuls, et `/wfo` marche toujours. <!-- jeu: Nouveau nom : FORGEVER | Nouveau logo, nouveau dossier, et tes réglages suivent tout seuls. | logo -->
- **Fenêtre des nouveautés.** Après chaque mise à jour, l'essentiel en un coup d'œil, dans ta langue. Relis-la avec `/wfo notes` ou d'un clic sur le numéro de version.
- **Tout se désactive.** « Mon personnage » et « Guilde » se coupent dans Réglages › Modules, comme l'onglet de l'hôtel des ventes, les messages de spé et chaque partage avec la guilde.
- **Carte de la guilde.** Tes guildiens en ligne sur une seule carte du monde, zones comprises, à la couleur de leur classe ; en donjon, à son entrée. Survol : où ils sont ; clic : leur fiche. <!-- jeu: Carte de la guilde | Tes guildiens en ligne sur la carte du monde, à la couleur de leur classe. | INV_Misc_Map_01 | g:map -->
- **Objets reçus à l'écran.** Chaque objet que tu reçois s'affiche un instant près de ton personnage, avec son prix de revente. Se coupe dans les Réglages. <!-- jeu: Objets reçus à l'écran | Chaque objet reçu s'affiche un instant, avec son prix de revente. | INV_Misc_Bag_10 | set:lootToast -->
- **Vitrine 3D.** Les membres connectés côte à côte, en 3D, dans leur tenue, avec le familier des chasseurs et des démonistes. <!-- jeu: Vitrine 3D | Les membres connectés côte à côte, en 3D, dans leur équipement. | INV_Misc_Statue_02 | g:showcase -->
- **Essayage sur d'autres races.** La page Transmogrification montre les sets sur les 8 races, et sur l'autre sexe quand un joueur de cette race est près de toi.
- **Prix de l'hôtel des ventes partagés.** Un membre lit les prix, toute la guilde en profite pendant 7 jours : améliorations en vente, coût des composants et infobulles prennent le prix le plus récent. <!-- jeu: Prix de l'HV partagés | Un membre lit les prix, toute la guilde en profite pendant 7 jours. | INV_Misc_Coin_01 | ah -->
- **Ta banque partout.** La page Sacs et banque s'ouvre sur ta banque, et celle de chacun de tes personnages se consulte de n'importe où. Elle reste sur ton ordinateur et n'est jamais partagée. <!-- jeu: Ta banque partout | La banque de chacun de tes personnages, consultable de n'importe où. | INV_Misc_Bag_08 | bags -->

### Améliorations
- **Cooldowns en tableau.** Un artisan par ligne, une colonne par cooldown : « Prêt » en vert, bientôt prêt en or, et le prochain prêt en haut de la page. <!-- jeu: Cooldowns en tableau | Un artisan par ligne, une colonne par cooldown : qui est prêt saute aux yeux. | INV_Misc_PocketWatch_01 | chars -->
- **Fenêtre plus grande.** Plus de place dans la fenêtre de l'addon ; elle se réduit toute seule sur un petit écran.
- **Infobulles plus courtes.** Prix arrondis, fabrication en deux lignes, et plus de conseil de vente sur un objet lié.
- **Fiche du personnage plus claire.** À côté de chaque pièce, son enchantement : vert s'il est au top, or s'il existe mieux, rouge s'il en manque un, avec la recette à trouver au survol.
- **Banque rangée par type.** Équipement, consommables, composants… : tous tes onglets réunis, chaque objet une seule fois avec son total. « Comme en jeu » garde la vue par onglet. <!-- jeu: Banque rangée par type | Équipement, consommables, composants… chaque objet une seule fois. | INV_Misc_Bag_08 | bags -->
- **Menu plus clair.** « Mon personnage » passe de 19 à 13 entrées : les pages proches sont réunies en onglets, la page Familier disparaît, et les lignes sont plus grandes.
- **BiS par emplacement.** Les 5 meilleurs objets de chaque emplacement pour ta spé, avec ta pièce portée et son rang.
- **Donjons et raids illustrés.** De grandes cartes avec l'écran de chargement du donjon, tes quêtes et ton niveau.
- **Liste des membres.** Une seule liste, le logo FORGEVER à côté de ceux qui ont l'addon, et un tri plus simple.
- **Banque de guilde.** Deux onglets : « Contenu » et « Historique » (dépôts et retraits).
- **En-tête de la guilde.** Le nom et le tabard de ta guilde en haut de la fenêtre.
- **Pastille « Cooldown ».** Le menu de la guilde compte les cooldowns prêts.
- **Fenêtre du donjon.** Elle peut ne plus s'ouvrir en entrant : un réglage, ou Maj + clic sur sa croix.
- **Infobulles d'objets.** Elles s'affichent au survol de l'icône, plus sur toute la ligne.
- **Interface anglaise complète.** Plus aucun texte en français quand ton jeu est en anglais.

### Corrections
- **Spés coupées.** Les spés longues (« Maîtrise des bê… ») arrivent maintenant en entier chez les autres membres.
- **Cooldowns sur le bon personnage.** Un personnage n'affiche plus les cooldowns d'un autre personnage du même prénom.
- **Transmutations regroupées.** Les recettes d'alchimie qui partagent la transmutation n'ajoutent plus de colonnes aux cooldowns.
- **Banque de guilde vide.** Un membre resté sur une ancienne version ne peut plus vider la banque chez toute la guilde.
- **Menus déroulants.** Ils se referment d'un clic ailleurs ou avec Échap.

## 3.9.4
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : la liste des fichiers de l'addon a changé.

### Nouveautés
- **Un seul addon.** « Mon personnage », « Guilde » et l'anglais sont réunis en un seul dossier ; ton choix d'utilisation devient un réglage.
- **Langue automatique.** L'interface suit la langue de ton jeu ; Réglages › Langue permet de choisir Français ou English.
- **Page Transmogrification.** Essaie en 3D les sets que ton camp peut obtenir sur Forever, avec la façon d'obtenir chaque pièce.
- **L'addon vérifie qu'il parle bien au jeu.** À chaque connexion, il contrôle les fonctions du jeu qu'il utilise ; `/wfo verif` affiche le résultat.

### Améliorations
- **Lu sur le jeu Forever.** Familier, écurie, métiers, recettes, guilde, prix des marchands et conseil de jet de butin lisent enfin le jeu Forever : plus de pages vides.
- **Classement des objets.** En tête de chaque emplacement, l'objet choisi par le plus de sources de confiance, pour les 28 spés.
- **Expertise.** Elle compte enfin pour les spés mêlée et tank.
- **Enchantements.** Seulement ceux qui existent sur WoW Forever, chacun avec la bonne recette.
- **PvP.** Ton vrai rang et tes vrais points de rang.
- **Disponibilités de raid.** 6 créneaux de 3 h par jour, et la liste des membres sous la grille.
- **Guilde › Métiers.** Les enchantements rangés par emplacement.
- **Vue d'ensemble de la guilde.** Un membre et ses rerolls comptent une fois.
- **Réglages par partie.** La guilde et « Mon personnage » ont chacun leurs réglages.
- **Noms longs.** Ils ne sont plus coupés pour rien dans les listes.

### Corrections
- **Infobulles des anneaux et des bijoux.** Elles s'affichent de nouveau.
- **Ta propre pièce.** Elle n'est plus affichée deux fois au survol.
- **Infobulle des PNJ.** Plus d'erreurs en combat.
- **Pages en erreur.** Plus de « Cette page n'a pas pu s'afficher » à la première ouverture.
- **Banque de guilde.** Son contenu ne s'efface plus (« 0/98 cases »).
- **Terrasse du Façonneur.** Les récompenses de ses quêtes sont pour les deux camps.

## 3.9.3
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : des fichiers ont été ajoutés.

### Nouveautés
- **Fenêtre du donjon.** En entrant dans un donjon ou un raid, ses boss et le butin qui t'améliore, avec ton gain.
- **Alerte avant un boss.** Un bandeau et un son quand un boss peut faire tomber une amélioration pour toi.
- **Classement par emplacement.** Les meilleurs objets du jeu pour ta spé, avec ta pièce et son rang.
- **Talents en deux vues.** « Mes talents » et « Talents conseillés », avec les points qu'il te reste à placer.
- **Ta spé en haut de la fenêtre.** Un clic pour en changer ; « Automatique » suit tes talents.
- **Interface en anglais.** Un module à cocher dans la liste des addons.
- **Deux boutons sur la minicarte.** Un pour ton personnage, un pour ta guilde.

### Améliorations
- **La même guilde pour tous.** Chacun voit les mêmes membres et les mêmes métiers, même juste après l'installation.
- **Rôle automatique.** Il suit ta spé principale.
- **Chaque personnage a ses données.** Reconnu par son prénom et son nom, avec sa spé et ses talents.
- **Banque de guilde.** Quadrillage ou liste, historique jour par jour et bilan par membre.
- **Recettes de la guilde.** L'effet de chaque enchantement et le coût de ses composants.
- **Classement des soigneurs.** Fiable aussi pour les soigneurs, les chamans, le druide Équilibre et le prêtre Ombre.
- **Régénération de mana.** Enfin comptée sur les pièces et les enchantements.
- **Hôtel des ventes.** Plus aucun scan automatique : seulement quand tu le demandes.
- **Plus léger.** Moins de mémoire et une connexion plus rapide.
- **Nouveau logo.** Rond, sur la minicarte et dans la liste des addons.

### Corrections
- **Règles de Blizzard.** L'addon ne pose plus de marqueur sur les monstres et n'ouvre plus de fenêtre de métier tout seul.
- **Raids de Forever.** Ouverture le 10 décembre à 0 h 01, heure de Paris.
- **Pièces PvP.** Celles de l'autre camp ne sont plus proposées.
- **Messages de l'addon.** Plus de « table: … » à la place du texte.

## 3.9.2
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : deux fichiers ont été ajoutés.

### Nouveautés
- **Disponibilités au calendrier.** Une grille par semaine avec les vraies dates, sur quatre semaines.
- **Banque de guilde partagée.** Chaque ouverture par un membre met le contenu à jour pour toute la guilde.

### Améliorations
- **Temps de recharge.** Regroupés par personnage, avec la date où chacun est prêt.
- **Personnage principal.** Choisi tout seul : le premier arrivé au niveau maximum.
- **Membres.** Le personnage connecté en tête, ses autres personnages juste en dessous.
- **Listes.** Déplier une ligne ne te ramène plus en haut.
- **Rang des objets.** Les pièces des meilleurs sets de chaque spé sont bien classées.

### Corrections
- **Temps de recharge.** Plus de « dans 49 jours » après un redémarrage de l'ordinateur.
- **« Action bloquée ».** Le message n'apparaît plus pour les actions des autres addons.
- **Infobulle des PNJ.** Plus d'erreur en combat.
- **Spé secondaire.** Plus de « OS : ? ».

## 3.9.1
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Puis vérifie dans la liste des addons que les trois dossiers sont cochés.

### Nouveautés
- **Mon personnage et Guilde.** Deux parties à choisir au premier lancement, chacune avec son menu.
- **Espace guilde.** Vue d'ensemble, membres, métiers, classes, accès, raids, banque de guilde et ta fiche.
- **Effort de guilde.** Les officiers publient des objectifs, chacun indique sa part.
- **Donjons et raids.** Une carte par instance, avec ses boss, son butin et ses quêtes.
- **Équipement façon armurerie.** Ton personnage en grand, ses pièces et ses enchantements autour.
- **Thème Polaire.** Nouveau thème par défaut, menu regroupé, pages masquables.

### Améliorations
- **Talents.** Au survol, à quoi sert chaque talent ; les builds conseillés dessinés dans les arbres.
- **Hôtel des ventes.** Deux vues, Acheter et Vendre, avec les gains après commission.
- **PvP.** Ton rang, le suivant et ses récompenses.
- **Enchantements.** L'actuel, le meilleur et une option plus facile, avec qui sait le faire.
- **Infobulle de fabrication.** Le coût, et le gain ou la perte à l'hôtel des ventes.
- **Banque privée.** Seule la banque de guilde est partagée ; tes sacs et ta banque restent à toi.

### Corrections
- **Ton personnage.** Il n'apparaît plus deux fois dans la guilde.
- **Rang PvP.** Il n'est plus affiché trop bas.

## 3.9.0
### Nouveautés
- **Talents dessinés.** Les arbres comme dans le jeu, avec les flèches de prérequis.
- **Page PvP.** Ton rang, ton titre, tes monnaies et les récompenses de chaque rang.
- **Temps de recharge.** Transmutations, étoffe lunaire et tamis à sel, pour toi et ta guilde.

### Améliorations
- **Améliorations par emplacement.** Choisis l'emplacement à regarder.
- **Cabine d'essayage.** Ctrl + clic essaie un objet sur ton personnage.
- **Métiers.** Ta spécialisation, et les recettes hors de portée avec la raison.
- **Infobulle plus compacte.** Le rang pour ta spé et le coût de fabrication.
- **Toucher.** Calculé d'après ton équipement, tes talents et tes effets.

### Corrections
- **Maîtres de métier.** Le bon niveau enseigné.
- **Taille de la fenêtre.** Elle ne dépasse plus de l'écran.

## 3.8.0
### Nouveautés
- **Monstres rares.** Les rares de Forever avec leur zone et leur butin.
- **Rang des objets.** L'infobulle donne le rang de l'objet pour ta spé, et le meilleur de l'emplacement.

### Améliorations
- **Moins d'alertes d'erreur.** Les erreurs de l'addon sont retenues ; `/wfo erreurs` les liste.
- **Talents.** Les onglets portent le nom des spécialisations.
- **Licence.** L'addon passe sous licence GNU GPL version 3.

## 3.7.0
- Nom affiché : **Forever Optimizer** (nom du projet sur CurseForge). Le dossier reste `WowForeverOptimizer` : tes réglages et données sont conservés.
- Hôtel des ventes : onglet « Forever Optimizer » dans la fenêtre officielle (mise à jour des prix de l'équipement et des composants, état des scans, aperçu des améliorations et des reventes, mise à jour seule à l'ouverture une fois par heure au plus).
- Métiers : coût de fabrication de chaque recette (composants au prix marchand, sinon à l'hôtel des ventes), marge à la revente, et conseil quand fabriquer soi-même un composant revient moins cher.
- Hôtel des ventes : comparaison prix marchand et prix de l'HV (revente rentable, achats moins chers à l'HV, où vendre ce qui est dans tes sacs).
- Talents : builds conseillés par spécialisation et niveau, point par point, avec « Suivre ce build ».
- Familier : techniques à apprendre chez le dresseur de familiers.

## 3.6.0
- Donjons et raids (page « Donjons et raids », /wfo donjons) : chaque instance avec ses niveaux (guide de Classic, liste officielle de Blizzard pour les 9 nouveaux donjons de Forever), son ouverture et le nombre d'objets qui t'améliorent ; clic : butin boss par boss et récompenses des quêtes (quêtes faites cochées), filtre « seulement pour moi ». Raids du 9 décembre (Onyxia, Profondeurs des tertres, Sommet d'Hyjal) affichés avec leur date.
- À venir (page « À venir », /wfo avenir) : les 799 objets des prochaines mises à jour présents dans les fichiers du jeu (Cœur du Magma, Aile noire, Zul'Gurub, Ahn'Qiraj, Naxxramas, PvP…) et ceux du 9 décembre, avec leur gain pour ta spé. Ils ne sont jamais proposés comme amélioration tant qu'ils ne sont pas obtenables.
- Monstres rares : alerte à l'écran, son et crâne (seul, chef ou assistant) dès qu'un rare apparaît sur les barres de nom, au survol, en cible ou sur la minimap ; butin utile pour ta spé ; journal des rares vus (/wfo rares). Partage avec la guilde : les membres qui ont l'addon reçoivent l'alerte avec la zone, la position et un point sur la carte.
- Sacs et banque (page « Sacs et banque », /wfo sacs) : or, place libre, sacs et banque de tous tes personnages, recherche d'un objet sur tous tes personnages ; dans chaque infobulle, la quantité sur chaque personnage et dans la banque de guilde. Tri des sacs et de la banque (/wfo trier).
- Marchand : vente des objets gris et réparation automatiques par défaut (une fois ; ton choix est gardé ensuite) ; la réparation utilise les fonds de la guilde quand ton rang le permet.
- Banque de guilde (Guilde → Banque) : contenu, historique des dépôts et retraits (les journaux du jeu, limités à 25 lignes par onglet, sont gardés en entier, sans doublons) et bilan par membre. Personnage « banque » (note de guilde contenant « banque ») : courrier reçu et envoyé et échanges notés comme dépôts et retraits. Tout part au site par le synchroniseur.
- Fenêtre : navigation compacte qui tient entièrement dans la fenêtre (plus de pages qui débordent sous le cadre ; molette si besoin), fenêtre un peu plus haute, cases de l'accueil et pastilles toujours remplies, libellés courts.
- Fenêtre : textes reposés juste après l'affichage (chiffres de l'accueil, titres de sections et pastilles restaient parfois vides quand la police n'était pas encore prête) ; détecteur des « actions bloquées » (addon et fonction en cause affichés dans le chat) ; /wfo diag.
- Infobulle : « Aussi en » ne garde que les deux meilleures autres spés, en court.
- Intelligence mesurée sur ta façon de jouer (classes physiques avec du mana) : après chaque combat de plus de 45 s, l'addon note ton mana le plus bas ; sur tes 20 derniers combats, l'intelligence compte de 25 % (jamais sous 20 % de mana) à 100 % (à sec un combat sur deux). Affiché dans la fiche des objets ; option « Calcul ».
- Talents (page « Talents », /wfo talents) : arbres de ta classe lus dans le jeu, plan de points par personnage (clic +1, clic droit -1) avec les règles du jeu (5 points par palier, prérequis au maximum, niveau - 9 points), prochain point à mettre ; « Copier mes talents » et « Effacer le plan ».
- Familier (page « Familier », chasseurs, /wfo familier) : bonheur et dégâts, loyauté, expérience, points d'entraînement, régime, techniques connues ; techniques à apprendre lues dans « Dressage des bêtes » (coût, niveau) ; écurie vue à la dernière visite ; rappel quand le familier n'est pas content.
- Trésors et coffres : message, son et point sur la carte quand la minimap en montre un ; liste des trésors vus (page « Monstres rares et trésors »).
- Hôtel des ventes : historique des prix (le plus bas de chaque jour, 14 jours), moyenne affichée, « Bonne affaire » quand une offre est au moins 20 % sous la moyenne (filtre dédié) ; prix et moyenne dans l'infobulle de chaque objet.
- Métiers (page « Métiers », /wfo metiers) : pour chacun de tes métiers, les recettes à apprendre maintenant chez le maître avec leur coût, le rang suivant, ce qui arrive dans les 25 prochains points, et les recettes à trouver ailleurs (vendeurs, quêtes, butin, réputation) avec leurs zones, la réputation requise et la faveur de marchand ; les recettes qui fabriquent une amélioration pour ta spé passent en tête avec leur gain. Rappel dans le chat quand une compétence débloque de nouvelles recettes.
- Guilde, noms de Forever (prénom + nom, sans royaume) : plus de tiret à la fin des noms, et ton personnage est reconnu dans la liste de la guilde (il apparaissait « sans l'addon »).
- Collecte des noms en arrière-plan beaucoup plus douce pour le serveur : au plus 2 requêtes par seconde (au lieu de 20), jamais en combat, en instance ou quand la latence dépasse 400 ms ; les objets déjà en mémoire sont lus sans requête. Les rafales de requêtes pouvaient provoquer des déconnexions.
- Donjons et raids, façon journal des donjons : fiche de chaque instance avec onglets Boss (nombre d'objets, combien pour toi, meilleur gain ; clic : butin du boss), Quêtes (faite, dans ton journal, récompenses) et Tout le butin ; filtre « Pour moi ».
- Noms des boss et des PNJ en français : appris en jeu en les croisant (survol, cible, barres de nom), les fichiers du jeu ne donnant que l'anglais.
- Prix affichés avec les pièces du jeu (or, argent, cuivre).
- Hôtel des ventes : budget au choix (10 à 1 000 po ou illimité) ; « Meilleur achat pour ton budget » (un objet par emplacement, deux pour les doigts et les bijoux, plus gros gains d'abord) et tri par rapport gain / prix (points gagnés par pièce d'or).
- Site : onglet « Donjons » (instances, butin et quêtes avec ton gain, objets à venir) et Guilde → Banque (historique, contenu, par membre). Le synchroniseur envoie la banque de guilde et se met à jour tout seul une fois par jour.

## 3.5.1
- Export de guilde WFOG2 (Guilde → Export) : en plus des fiches, l'équipement porté, le PvP, les étapes des harmonisations, les recettes connues, le rang et la date de chaque fiche. Il alimente l'espace de guilde partagé du site (onglet Guilde) ; l'ancien format reste lu.
- Synchronisation automatique avec le site : à chaque déconnexion ou /reload, l'addon range dans sa sauvegarde l'export de ton personnage et celui de la guilde ; le synchroniseur Windows (à installer une fois depuis le site, Guilde → Réglages) les envoie tout seul. Plus de copier-coller.
- Client français : collecte en arrière-plan (20 objets par seconde, hors combat, une seule fois) du nom, du niveau requis et de l'apparence de tous les objets de la base, pour le site.
- Armes selon la spé : Armes et Fureur (deux mains) en arme à deux mains, Fureur en deux armes, tanks en arme + bouclier (les coefficients de WoWSims sont simulés ainsi) ; les autres spés gardent la meilleure combinaison.
- Ambidextrie : pas de chaman sur Forever (aucun sort ni talent) ; voleur dès le niveau 10, guerrier et chasseur dès le niveau 20 (maître de classe).
- Export du personnage : toucher hors équipement (talents et race, lu sur le personnage) pour que le site calcule le plafond de toucher comme en jeu.
- Client français : nom et niveau requis des objets survolés, portés ou dans les sacs, envoyés au site par le synchroniseur (beaucoup d'objets propres à Forever n'ont ni l'un ni l'autre dans l'API Blizzard).
- Marchands (client français) : coût de chaque objet (or, honneur, marques, sceaux) et grade PvP requis, envoyés au site par le synchroniseur.

## 3.5.0
- Harmonisations étape par étape (page « Harmonisations », /wfo harmo) : Cœur du Magma, Onyxia (Alliance ou Horde), Aile noire, Naxxramas, clés de donjon (Pic Rochenoire supérieur, Profondeurs de Rochenoire, Scholomance, Stratholme, Hache-tripes). Étapes faites, quête dans ton journal, étape suivante et sa zone ; correction à la main.
- Guilde → Accès : qui est en cours et à quelle étape (partagé par les membres en 3.5, compatible avec les versions précédentes) ; clic pour voir ta chaîne.
- Quêtes : numéros, titres et zones vérifiés dans l'API officielle Blizzard (WoW Forever) ; chaînes Alliance et Horde séparées (Onyxia, Scholomance).
- Guilde → Vue d'ensemble (nouvel onglet par défaut) : membres, en ligne, avec l'addon ; répartition par classe (option « niveau max seulement »), par niveau et par rang ; clic pour voir ces membres.
- Guilde → Membres : filtre (classe, niveau, rang) et tri (iLvl, niveau, rang, nom) ; clic sur un membre : sa fiche façon armurerie (équipement et enchantements, métiers, PvP, harmonisations, autres personnages).
- Fiches de guilde : l'équipement porté et le PvP (victoires honorables, rang) sont partagés ; les versions précédentes restent compatibles.

## 3.4.0
- Maître de classe (page « Maître de classe », /wfo maitre) : sorts à apprendre maintenant et aux prochains niveaux, avec leur coût ; rappel dans le chat à chaque niveau (option).
- Site : fiche complète (même présentation) pour chaque objet proposé, bloc « Comment l'obtenir » (source, zone, niveau minimal de la quête, faction, prix du vendeur, réputation et conditions officielles), zones, quêtes et réputations en français (API Blizzard).

## 3.3.2
- Guilde : tes recettes sont lues automatiquement à la connexion (une fois par jour, fenêtre de métier ouverte et refermée sans être vue) et partagées. /wfo recettes pour relire tout de suite. Option « Guilde : lire mes recettes automatiquement ».
- Guilde : l'annuaire des métiers du jeu est lu aussi, pour voir le métier et le niveau des membres qui n'ont pas l'addon (marqués *).
- Règles d'équipement : référence par classe vérifiée sur les 6 610 objets du jeu et identique entre l'addon et le site (tools/test/check_rules.py, test_rules.lua).

## 3.3.1
- Chasseur : les armes de jet ne sont plus proposées (elles ne servent pas au Tir automatique ni aux techniques de chasseur). Une arme de jet portée compte pour 0 : n'importe quel arc, fusil ou arbalète est conseillé à sa place. Corrigé aussi sur le site.
- Liens Wowhead Forever et JudgeHype (site, Ctrl + clic dans la fenêtre, /wfo lien).

## 3.3.0
- Nouvelle fenêtre principale : bannière étoilée, navigation par sections avec compteurs, onglets, recherche dans l'en-tête (objets, réglages, recettes), panneau de détail, équipement façon armurerie avec le personnage en 3D, interrupteurs dans les réglages, thèmes Nuit étoilée, Taverne, Émeraude et Graphite, police Inter. Relance complètement le jeu après l'installation.
- Objets pas encore reçus du serveur : leur nom anglais au lieu de « Objet 12345 ».
- Optimisation : paires d'anneaux et de bijoux justes avec un emplacement verrouillé ou vide ; toucher des armes plus compté deux fois au-delà du plafond ; arme à une main comparée aussi à la main gauche ; plus d'arme de main gauche proposée sans maniement de deux armes ; objet unique plus proposé dans les deux mains ; verrouillage respecté partout ; calculs faits en combat refaits après le combat ; objet pas encore chargé plus noté 0.
- Enchantements : un enchantement à effet n'est plus « à remplacer » ; baguettes plus signalées sans enchantement ; objets tenus en main gauche enchantables.
- Butin et quêtes : plus de conseil sur un objet inutilisable ; équipement automatique même sans alerte de butin ; armes et boucliers plus classés « à vendre » ; liste de souhaits signalée au butin même pour un objet trop haut niveau ; plus de fausse alerte après un passage de niveau ; banque relue quand on y prend un objet.
- Guilde : messages malformés ou forgés refusés sans erreur ; débit limité et messages refusés renvoyés ; rang des officiers réglé par le maître de guilde et partagé ; disponibilités cochées depuis un reroll ; membres partis retirés ; jour d'une sortie lu sur des mots entiers ; heure du serveur ; confirmation avant d'annuler une sortie.
- Hôtel des ventes : objets à suffixe aléatoire séparés de l'objet de base.
- Fenêtre : bouton qui restait désactivé après la page HV, recherche qui perdait le clavier, résultats de recherche triés avant d'être coupés, bouton « Couleur de classe » qui ne se coupait pas, changement de thème qui recréait la fenêtre, défilement remis en haut, noms d'objets mis à jour.
- Textes : pluriels, jours en français, aide de /wfo, /wfo stats pour les objets de la base.

## 3.2.0
- Page Recherche : tous les objets équipables du jeu, d'où ils viennent et le gain pour toi.
- Accueil : « Pendant que tu es ici » (améliorations de la zone), rappels sacs pleins et équipement abîmé.
- Réglages dans la fenêtre : toutes les options en un clic, avec recherche ; thèmes Sombre, Nuit, Émeraude, Doré.

## 3.1.0
- Espace guilde (/wfo guilde) : membres avec principal et rerolls, classe, spé, rôle, iLvl et métiers ; qui a l'addon ; en ligne.
- Disponibilités : grille 7 jours × 3 créneaux, meilleurs créneaux avec tanks / soigneurs / DPS.
- Sorties de raid créées par les officiers (/wfo sortie MC samedi 21h), inscription Présent / Peut-être / Absent.
- Métiers et recettes de la guilde : « qui peut fabriquer… ».
- Accès : clés et harmonisations détectées automatiquement (correction manuelle possible).
- Export de la guilde vers la page « Espace guilde » du site.
- Prix d'un autre addon d'enchères utilisés quand l'hôtel des ventes n'a pas encore été scanné.

## 3.0.0
- Nouvelle fenêtre principale : accueil, équipement, améliorations (filtres par source), hôtel des ventes, liste de souhaits, progression, personnages, réglages (thèmes sombre / doré, couleur de classe, taille).
- Scan de l'hôtel des ventes : améliorations en vente avec leur prix.
- Enchantements conseillés pour ta spé, emplacement par emplacement.
- Liste de souhaits (alerte au butin, prix à l'hôtel des ventes), résumé de tous tes personnages.
- Marchand : vente des objets gris et réparation automatiques (options).

## 2.1.0
- Guide : progression, donjons et raids boss par boss, quêtes, réputations, métiers et recettes.

## 2.0.0
- Base intégrée des objets du jeu, bouton de la minimap, nombreuses fonctions, performances.
