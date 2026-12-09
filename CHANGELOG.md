# FORGEVER (anciennement Forever Optimizer)

Depuis la 3.9.5, chaque version a les mêmes notes en français et en anglais (CHANGELOG.en.md). Sur CurseForge, chaque version affiche les notes anglaises d'abord, puis les françaises, comme la page du projet.

## 3.9.5
### Important
- **Après cette mise à jour, quitte et relance complètement le jeu.** Un /reload ne suffit pas : l'addon change de dossier.

### Nouveautés
- **Nouveau nom : FORGEVER.** Nouveau nom, nouveau logo et nouveau dossier. Rien à faire : tes réglages et tes données suivent tout seuls, et `/wfo` marche toujours. <!-- jeu: Nouveau nom : FORGEVER | Nouveau logo, nouveau dossier, et tes réglages suivent tout seuls. | logo -->
- **Fenêtre des nouveautés.** Après chaque mise à jour, l'essentiel en un coup d'œil, dans ta langue. Relis-la avec `/wfo notes` ou d'un clic sur le numéro de version.
- **Tout se désactive.** « Mon personnage » et « Guilde » se coupent dans Réglages › Modules, comme l'onglet de l'hôtel des ventes, les messages de spé et chaque partage avec la guilde.
- **Carte de la guilde.** Tes guildiens en ligne sur une seule carte du monde, zones comprises, à la couleur de leur classe ; en donjon, à son entrée. Survol : où ils sont ; clic : leur fiche. <!-- jeu: Carte de la guilde | Tes guildiens en ligne sur la carte du monde, à la couleur de leur classe. | INV_Misc_Map_01 -->
- **Objets reçus à l'écran.** Chaque objet que tu reçois s'affiche un instant près de ton personnage, avec son prix de revente. Se coupe dans les Réglages. <!-- jeu: Objets reçus à l'écran | Chaque objet reçu s'affiche un instant, avec son prix de revente. | INV_Misc_Bag_10 -->
- **Portraits 3D.** Ton visage, celui de ton familier et celui de ta cible en 3D, animés, sur leurs cadres. Chacun se coupe dans les Réglages. <!-- jeu: Portraits 3D | Toi, ton familier et ta cible en 3D, animés, sur vos cadres. | INV_Misc_Head_Orc_01 -->
- **Vitrine 3D.** Les membres connectés côte à côte, en 3D, dans leur tenue, avec le familier des chasseurs et des démonistes. <!-- jeu: Vitrine 3D | Les membres connectés côte à côte, en 3D, dans leur équipement. | INV_Misc_Statue_02 -->
- **Essayage sur d'autres races.** La page Transmogrification montre les sets sur les 8 races, et sur l'autre sexe quand un joueur de cette race est près de toi.
- **Prix de l'hôtel des ventes partagés.** Un membre lit les prix, toute la guilde en profite pendant 7 jours : améliorations en vente, coût des composants et infobulles prennent le prix le plus récent. <!-- jeu: Prix de l'HV partagés | Un membre lit les prix, toute la guilde en profite pendant 7 jours. | INV_Misc_Coin_01 -->
- **Ta banque partout.** La banque de chacun de tes personnages se consulte de n'importe où, avec son historique. Elle reste sur ton ordinateur et n'est jamais partagée. <!-- jeu: Ta banque partout | La banque de chacun de tes personnages, consultable de n'importe où. | INV_Misc_Bag_08 -->

### Améliorations
- **Cooldowns en tableau.** Un artisan par ligne, une colonne par cooldown : « Prêt » en vert, bientôt prêt en or, et le prochain prêt en haut de la page. <!-- jeu: Cooldowns en tableau | Un artisan par ligne, une colonne par cooldown : qui est prêt saute aux yeux. | INV_Misc_PocketWatch_01 -->
- **Fenêtre plus grande.** Plus de place dans la fenêtre de l'addon ; elle se réduit toute seule sur un petit écran.
- **Infobulles plus courtes.** Prix arrondis, fabrication en deux lignes, et plus de conseil de vente sur un objet lié.
- **Fiche du personnage plus claire.** Une flèche verte quand il existe mieux, et tes enchantements à côté de chaque pièce, comme dans l'addon.
- **Banque rangée par type.** Équipement, consommables, composants… : tous tes onglets réunis, chaque objet une seule fois avec son total. « Comme en jeu » garde la vue par onglet. <!-- jeu: Banque rangée par type | Équipement, consommables, composants… chaque objet une seule fois. | INV_Misc_Bag_08 -->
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
- **JcJ.** Ton vrai rang et tes vrais points de rang.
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
- **Important : après cette mise à jour, quitte et relance complètement le jeu (un /reload ne suffit pas : des fichiers ont été ajoutés, dont le nouveau module « Forever Optimizer · English »).**
- **Règles de Blizzard respectées** : l'addon ne pose plus de marqueur (crâne) sur les monstres, et n'ouvre plus jamais une fenêtre de métier tout seul ; ces deux actions sont réservées au joueur depuis la mise à jour Midnight (warcraft.wiki.gg : SetRaidTarget, C_TradeSkillUI.OpenTradeSkill). Tes recettes sont lues quand tu ouvres toi-même ta fenêtre de métier, et un rappel indique celles qui restent à ouvrir. Le réglage « Marquer les rares » disparaît.
- **Raids de Forever** : ouverture le 10 décembre à 0 h 01 (heure de Paris), à la minute près, au lieu du 9 décembre à minuit ; nom officiel « Profondeurs des Saisons » (annonce de Blizzard, news.blizzard.com).
- **Talents : deux vues, « Mes talents » et « Talents conseillés », en lecture seule.** « Mes talents » montre tes talents appris (doré au rang maximum, vert en cours), les points qui te restent à placer dans la fenêtre des talents du jeu et le prochain point conseillé. « Talents conseillés » dessine le build ForeverDB dans les arbres, comparé à tes talents (vert : à prendre, rouge : en trop), avec un menu pour choisir le build quand il y en a plusieurs ; l'infobulle d'un talent dit pourquoi il est pris et à quel niveau. Le build suivi par défaut est celui qui correspond le mieux à tes talents du moment (par exemple Maîtrise des bêtes · raid 31/20/0, 100 % en place), et plus le premier de la liste. Plus de plan à remplir à la main en cliquant sur les talents, ni de boutons « Copier mes talents », « Effacer le plan », « Suivre ce build » ou « Ordre des points ».
- **Ta spé, bien en vue et facile à changer**. En haut de la fenêtre, à côté de ton nom, un bouton montre ta spé (« Maîtrise des bêtes · auto ») ; un clic ouvre le menu des spés : « Automatique — d'après tes talents (31/20/0) » en tête, puis les spés de ta classe et leurs variantes (Survie à distance ou en mêlée, Farouche chat ou ours…), celles de l'arbre de tes talents marquées « tes talents ». Le Tableau de bord le dit aussi (« Spé : Maîtrise des bêtes, détectée d'après tes talents (31/20/0) ») avec un bouton « Changer de spé ». Une spé choisie à la main tient, même d'un autre arbre que tes talents, jusqu'à ce que tes talents changent d'arbre. Guerrier Fureur : « deux mains » ou « deux armes » suit l'arme que tu portes. Un arbre qui se joue de plusieurs façons est signalé une fois dans la discussion. À la connexion, la spé annoncée attend que le jeu ait lu tes talents (elle pouvait être fausse quelques secondes, puis rester en mémoire). `/wfo spec` reste disponible.
- **Équipement : une seule vue**, le personnage en entier dans son cadre avec le détail de la pièce choisie à droite. La vue armurerie large (noms autour du personnage) est retirée : le jeu y grossissait le personnage, coupé en haut et en bas. Les pièces sont un peu plus écartées du personnage, le cadre et le panneau de droite sont alignés (même hauteur, sans trait qui passe derrière), et la vue de départ revient à chaque réouverture, même après un zoom à la molette. Sans pièce choisie, le panneau de droite résume l'équipement : enchantements qui manquent, plus grosses améliorations, avec « Voir les améliorations » et « Équiper le meilleur ». Les pièces se répartissent sur toute la hauteur du cadre (la dernière de chaque colonne à la ligne des armes), le texte sous le titre tient sur une ligne, et les noms des composants et des améliorations se remplissent tout seuls dès que le jeu les reçoit (plus de « Objet en chargement… » qui reste affiché). Menu : « Objets à venir » au lieu de « Prochaines mises à jour », qui était coupé.
- Détail d'une pièce : plus de « Bonus appliqué · déjà le meilleur que tu puisses avoir » quand rien n'est posé sur la pièce et qu'il n'existe rien d'utile à y poser (des épaules quand aucune inscription n'est disponible, par exemple).
- **Détail d'une pièce : composants cliquables.** Sous l'enchantement ou le renfort conseillé, chaque composant a sa ligne avec son icône, « 4 × Grand éclat brillant » et combien tu en as (sacs et banque : « 0 / 4 » en rouge, « ✓ 20 » en vert). Un clic le cherche dans la fenêtre de l'hôtel des ventes du jeu quand elle est ouverte (onglet Acheter, nom dans la recherche) : tu n'as plus qu'à choisir l'offre et acheter toi-même. Hôtel des ventes fermé : un message te dit de l'ouvrir puis de cliquer à nouveau. Maj + clic : lien dans la discussion ; survol : l'objet, combien il en faut et son prix vu à l'hôtel des ventes ou chez les marchands. En dessous, ce qui manque coûte « Il te manque pour … » (d'après les derniers prix vus). Les lignes ne passent jamais sous les boutons du bas.
- Détail d'une pièce : l'étiquette « Meilleur possible : enchantement / renf… », coupée, devient « Bonus à améliorer ».
- **Guilde : tout le monde voit les mêmes membres et les mêmes métiers.** Jusqu'ici, chacun ne connaissait que les membres croisés en ligne depuis qu'il a l'addon : un joueur qui venait de l'installer voyait moins d'enchanteurs que les autres. Maintenant, à ta connexion, un membre connecté te transmet les fiches des membres hors ligne (métiers, équipement, disponibilités…) changées depuis ta dernière connexion, et leurs recettes. Un seul membre s'en charge, 60 fiches au plus à la fois (la suite à la connexion suivante). Une fiche transmise ne remplace jamais une fiche plus récente, et celle que le membre envoie lui-même l'emporte toujours. Les membres doivent avoir cette version pour transmettre.
- Guilde › Membres : bouton « Masquer hors ligne » (le choix est gardé) ; un joueur reste visible si l'un de ses personnages est connecté.
- **Guilde : l'avancement de l'équipement d'un membre est celui de sa spé principale**, celle du rôle affiché. Un druide soigneur passé dans ses talents farouches montrait « Avancement de l'équipement : 0 % » (son équipement de soigneur était mesuré pour le chat) ; il montre maintenant l'avancement de son équipement de soigneur. Quand il porte l'équipement de son autre spé, la valeur vue la dernière fois qu'il jouait sa spé principale est gardée. Fonctionne aussi avec la seule partie « Guilde » installée.
- Guilde › Ma fiche : plus de bouton « Définir comme principal ». Ton personnage principal est toujours choisi seul (le premier arrivé au niveau 60) ; un ancien choix fait à la main est retiré.
- **Site compagnon fermé.** L'addon ne prépare plus rien pour lui : plus de bouton ni de commande « Exporter » (/wfo export), plus de code de guilde échangé entre les membres, plus de collecte des noms d'objets en arrière-plan (elle interrogeait le serveur du jeu), plus d'exports écrits dans la sauvegarde à la déconnexion. Ta sauvegarde est nettoyée à la connexion, sauf les prix des marchands, qui servent toujours aux coûts de fabrication. Le synchroniseur Windows installé depuis le site se retire tout seul du PC, avec un message.
- Canal de la guilde beaucoup moins chargé : à chaque connexion, les membres ne renvoient plus toutes leurs recettes. Chaque fiche porte une empreinte de ses listes de recettes, et seules celles qui manquent sont redemandées. Les sorties, tâches et contenu de la banque ne sont renvoyés que par un seul membre. Les versions précédentes de l'addon restent servies comme avant.
- **Guilde › Banque : vue « Quadrillage » (par défaut) et vue « Liste »**, deux boutons encadrés bien visibles à côté des onglets « Contenu », « Historique » et « Par membre » ; ton choix est gardé. Le quadrillage montre chaque onglet de la banque comme la fenêtre du jeu : 7 colonnes de 14 cases, chaque objet dans sa case avec sa quantité et le liseré de sa qualité, les onglets à droite (survol : l'objet ; Maj + clic : son lien ; la recherche estompe les autres objets). La liste suit le même rangement : onglet par onglet, dans l'ordre des cases, un même objet regroupé avec le total de ses piles. Le rangement est partagé avec la guilde quand un membre ouvre la banque ; un membre qui a déjà la dernière copie ne la reçoit plus à chaque connexion. Tant qu'aucun membre n'a ouvert la banque avec cette version, la liste rangée par catégorie s'affiche à la place du quadrillage, avec une note.
- **Monstres rares et trésors retirés de l'addon** : plus d'alerte (rares sur les barres de nom, au survol, en cible ou sur la minimap, coffres de la minimap), plus de page « Monstres rares et trésors » ni de commande /wfo rares, plus de réglages, de journal ni d'envoi au site. Ta sauvegarde est nettoyée à la connexion. Les noms français des PNJ (sources des objets) s'apprennent toujours en les croisant.
- Boss rares de donjon et de raid (Krân et Échine-de-pierre à Stratholme, Panzor l'Invincible, les Pierre-du-pic, Zerillis…) : traités comme les autres boss, dans la page des donjons et la fenêtre du donjon avec leur butin, et avec l'alerte avant un boss quand ils peuvent faire tomber une amélioration pour toi. Pas d'alerte de rare à part.
- **Régénération de mana (PM5) enfin comptée** : elle n'était jamais lue dans la base des objets ni des enchantements (315 pièces, et l'enchantement de bracelets « Régénération de mana »). Les pièces de soigneur à mana remontent dans le classement, les gains et les améliorations (prêtre Sacré : 3,5 de soins par point de PM5 ; paladin Sacré 2,7 ; chaman Restauration 3,31 ; druide Restauration 1,09, d'après les simulations WoWSims Forever publiées par Swing Timer).
- Classements par emplacement recalculés dès que les poids, le profil ou le niveau changent (ils restaient sur les anciens poids jusqu'au /reload).
- **Classement des objets fiable pour les soigneurs, les chamans, le druide Équilibre et le prêtre Ombre.** WoWSims Forever ne simule pas ces spés, ou les simule avec un set que la plupart des guides contredisent. Dans ces spés, les objets que la majorité des 5 sources de confiance mettent en premier dans leur liste d'avant raid passent maintenant en tête de leur emplacement ; le reste suit les poids de stats. Ces 5 sources sont WoWSims Forever, Icy Veins, Wowhead, Method et Overgear, relevées le 8 décembre. Exemples : le prêtre Sacré suivait ces sources sur 2 objets sur 11, le chaman Restauration sur 3 sur 16 ; c'est maintenant tous. Les autres spés gardent la simulation WoWSims. Un objet en tête dit pourquoi, dans l'infobulle, le détail d'une pièce, Top équipement et la fenêtre du donjon : « 1er choix de 4 sources sur 5 » ou « simulation WoWSims ». Sources citées dans Réglages › Aide.
- Réputation exigée par un objet : la faction de ton camp (Loup-de-givre, Chanteguerres, Défenseurs de la Profanation pour la Horde ; Garde Foudrepique, Sentinelles d'Aile-argent, Ligue d'Arathor pour l'Alliance).
- Sorties : « 21h avec 10 amis » n'est plus lu comme 10 h du matin (« am »/« pm » seulement en fin de mot).
- Bijoux « Blackhand's Breadth » et « Eye of the Beast » : +1 % de critique bien compté (Wowhead Forever).
- Messages de l'addon dans la discussion : plus de « table: … » à la place du texte.
- **Plus léger et plus fluide** : environ 2 Mo de mémoire en moins et une connexion plus rapide (seules les pièces que ta classe peut porter sont lues dans la base au démarrage) ; l'équipement n'est plus recalculé quand un objet entre dans tes sacs, seulement quand une pièce portée change ; en raid, le mana, l'équipement et les familiers des autres joueurs ne sont plus suivis ; l'alerte avant un boss ne recalcule plus rien au survol des monstres ordinaires ; l'onglet de l'hôtel des ventes ne recalcule son aperçu que quand les prix changent ; pages Sorties et Accès de la guilde plus rapides ; classement des autres spés gardé pour l'infobulle.
- Sauvegarde plus légère : l'historique des prix garde 14 jours aussi pour les objets qui ne sont plus en vente ; erreurs et sorties de guilde de plus de 30 jours retirées ; l'envoi des prix au site reste toujours sous la limite acceptée par le serveur.
- Menu de la guilde : « Mon personnage » (le libellé ne passait plus sous le compteur et sortait du menu) ; les libellés trop longs du menu sont coupés avec « … ».
- **Nouveau logo** : le bouton de la minicarte et la liste des addons affichent le logo de Forever Optimizer (le même que sur CurseForge), rond, à la place de l'engrenage carré qui dépassait de l'anneau.
- Guilde › Membres : iLvl dans la couleur du thème et grade en clair et en gras, pour les repérer d'un coup d'œil ; « +1 reroll » (au lieu de « +1 personnage ») placé juste avant l'avis de mise à jour de l'addon.
- Guilde › Artisans : « 3 membres au maximum » (au lieu de « 3 au maximum ») ; « le plus de recettes : Nom (152) » indique qui connaît le plus de recettes du métier (ex aequo : les deux noms) ; pour un métier de récolte sans personne au maximum, « niveau le plus haut : Nom (117) ».
- Majuscules : chaque ligne de la fenêtre commence par une majuscule (« Niveau connu : 2 / 4 », « Clic : ouvrir les raids »…), aussi en anglais.
- Fenêtre du donjon redessinée dans le thème de l'addon (couleurs du thème choisi, police Inter, coins arrondis, ombre, en-tête avec filet) : portraits ronds, « jusqu'à +X » par boss, objets avec liseré de qualité, gain et part, parties « Utile au groupe » et « Quêtes de l'instance » titrées, boss vaincus estompés.
- **Alerte avant un boss** : en ciblant ou survolant, hors combat, un boss qui peut faire tomber une amélioration pour toi, un bandeau en haut de l'écran (boss, objet, gain) et un son ; sa ligne est mise en avant dans la fenêtre du donjon. Une fois par boss et par instance, réglage « Alerte avant un boss ».
- **Interface en anglais** : nouveau module « Forever Optimizer · English » à cocher dans la liste des addons (écran des personnages), comme « Mon personnage » et « Guilde ». Toute l'interface passe en anglais avec les termes officiels du jeu (zones, donjons, classes, spés, métiers, caractéristiques, rangs JcJ) ; les objets s'affichent sous leur nom anglais et les boss sous leur nom anglais officiel. Décoché : tout reste en français. Un joueur dont le jeu n'est pas en français reçoit une fois l'indication en anglais. Les noms des quêtes, leurs objectifs et leurs donneurs viennent aussi de l'anglais officiel du jeu (QuestieDB). Commandes en anglais (/wfo help, wishlist, dungeon, event MC saturday 9pm, lock head…), les commandes françaises restent valables.
- Réglages › Aide : ligne de crédit « Créé par Drakotan Hurlesang · guilde Emotionally Unstable · serveur PvE normal ».
- Spé : suit tes talents de WoW Forever (arbre « Traits ») dès qu'ils changent ; une spé choisie à la main dans un autre arbre que celui de tes points est retirée (message), la spé détectée reprend.
- Hôtel des ventes : plus aucun scan automatique (ni à l'ouverture, ni avec /wfo hv) ; uniquement sur demande, avec les boutons « Scanner », « Tout mettre à jour » ou « Prix des composants ». L'option correspondante disparaît.
- Détail d'une pièce : un seul conseil « À faire » (le meilleur enchantement si quelqu'un chez toi peut le faire, sinon le plus facile), avec ses composants et combien tu en as dans tes sacs et ta banque (✓ ou manquants).
- Équipement : plus de barre de boutons (Équiper le meilleur reste au Tableau de bord) ; le personnage monte, avec dessous une seule ligne : iLvl, part du meilleur et pièces au meilleur.
- Guilde › Membres : le tri (iLvl, niveau, rang, nom) s'applique à toute la liste ; « En ligne d'abord » devient un bouton au choix.
- Vue armurerie : le personnage revient de face et sans zoom à chaque ouverture (un coup de molette en faisant défiler la page le zoomait) ; double-clic : vue de départ.
- Fenêtre de donjon enrichie : portrait de chaque boss ; objets marqués « BiS » (set WoWSims), infobulle avec ton gain, le rang de l'objet et la comparaison avec ta pièce ; **besoins du groupe** (« aussi : Kern +5.1 » sous chaque objet, et une partie « Utile au groupe » pour le butin qui sert aux autres membres ayant l'addon) ; quêtes avec leur état (à prendre, en cours 1/5, préalable à faire) et qui les donne.
- Noms des boss en français : les boss propres à WoW Forever (Repaire des Noiregueules…), absents des traductions, sont maintenant demandés au jeu dans sa langue (fenêtre de donjon, Instances).
- Guilde › Banque : le contenu s'ouvre par défaut, rangé par catégorie (consommables, composants d'artisanat, recettes, équipement, quête, divers) puis par nom, avec le type précis de chaque objet ; historique et « par membre » ensuite.
- Guilde : la fiche d'un membre s'ouvre depuis toutes les pages (vue d'ensemble, classes, équipement, accès, artisans) avec un retour à la page d'origine ; les filtres de la vue d'ensemble trouvent aussi les rerolls ; recherche possible depuis une fiche ; « … et N autres » montre les membres en ligne ; compteurs par joueur ; rafraîchissements regroupés (plus de saccades quand la guilde envoie ses fiches) ; titres de tâches avec lien d'objet propres chez tous.
- Espace guilde revu page par page : lignes des membres plus courtes et lisibles (niveau, spé, rôle, reroll, métiers de fabrication ; récolte et métiers secondaires sur la fiche), membres sans l'addon sans le rang répété ni les faux niveaux « 1 » de métier, bouton « Afficher les rerolls », vue d'ensemble qui compte les joueurs avec l'addon (comme la page Membres), spé complète dans Équipement, « Tamis à sel » sans crochet, Recharges avec Tout déplier / Tout replier, banque sans « Banque de guilde » sur chaque objet, sous-titres qui ne sont plus coupés, rang des officiers visible des officiers seulement.
- Rang, améliorations et infobulle enfin d'accord : une pièce des sets simulés par WoWSims garde partout la valeur que lui donne son rang ; un objet moins bien classé que ta pièce n'est plus proposé comme amélioration.
- Fenêtre : pied retiré (rapport, guide, export, recharger, profil, fermer) ; la liste gagne la place. Restent /wfo analyse, /wfo guide, /wfo export, et la croix en haut pour fermer.
- Équipement : **vue armurerie par défaut**, avec le décor de la race sur toute la largeur, le personnage au centre avec le nom de chaque pièce (couleur de qualité) et son enchantement en vert dessous, comme l'armurerie de Blizzard ; clic sur une pièce : son détail.
- Hôtel des ventes : la fenêtre de l'addon ne s'ouvre plus d'elle-même après un scan ; la mise à jour des prix se fait en arrière-plan (une ligne dans la discussion), le détail reste dans l'onglet Forever Optimizer de l'HV ou /wfo hv.
- Classement par emplacement : 5 objets par emplacement puis « Voir plus » jusqu'au classement complet ; tes pièces portées apparaissent avec leur rang et leur écart au 1er.
- Guilde › Membres : les rerolls sont masqués par défaut (« +2 persos » sur la ligne du joueur, noms dans l'infobulle) ; bouton « Rerolls » pour les afficher.
- Guilde › Artisans : recettes rangées comme la fenêtre de métier du jeu (par catégorie : potions, élixirs, tête, torse…, la plus avancée d'abord), avec le niveau de chaque recette.
- Barre de recherche : invites plus claires selon la page, nombre de résultats, Échap efface puis quitte, résultats mis à jour après une courte pause pendant la frappe.
- Équipement : étoile sur les pièces au meilleur, comme sur la fiche du personnage du jeu, et leur nombre sous le personnage ; étiquettes du panneau de détail qui ne débordent plus, rang plus court, effet d'enchantement non répété.
- Nouvelle **fenêtre du donjon** : en entrant dans un donjon ou un raid, une petite fenêtre liste les boss (et l'aile : Strat vivante / UD, LBRS / UBRS…) avec le butin qui améliore ton équipement et son gain ; les boss vaincus sont grisés, les récompenses de quête utiles en bas. Déplaçable, repliable, clic droit sur un objet : liste de souhaits. Réglage « Fenêtre du donjon », commande /wfo donjon.
- Donjons et raids : Stratholme vivante / mort-vivante (UD), Pic Rochenoire inférieur (LBRS) / supérieur (UBRS), Hache-Tripes Est / Ouest / Nord et les 4 ailes du Monastère écarlate ont chacun leur fiche (boss, butin, quêtes, niveaux). La source d'un objet nomme l'aile (« Baron Rivendare (Stratholme – Mort-vivante) »).
- Améliorations : nouvelle vue **Classement par emplacement**, à côté de « Pour moi » : les meilleurs objets du jeu par emplacement pour ta spé (ou une autre spé de ta classe), avec leur source, leur rang, les pièces des sets WoWSims et ce que tu portes déjà.
- Pièces JcJ : celles de l'autre faction ne sont plus proposées (faction déduite du grade quand la base ne la donne pas).
- Guilde › Membres : versions de l'addon en service dans le titre (« 3.9.2 : 5, 3.9.1 : 2 ») ; un membre qui n'a pas la dernière version est signalé « pas à jour » sur sa ligne.
- Guilde : l'onglet « Artisans » s'appelle désormais « Métiers », dans l'addon comme sur le site.
- **Banque de guilde : historique et bilan par membre réparés.** Le journal du jeu n'était jamais demandé (la liste des onglets n'est connue qu'un instant après l'ouverture) : l'addon attend maintenant qu'elle arrive, puis demande le contenu de chaque onglet, leurs journaux et celui de l'or, une demande à la fois. Un onglet pas encore reçu garde son dernier contenu connu au lieu d'apparaître vide.
- Banque de guilde : historique jour par jour (Aujourd'hui, Hier…) avec l'heure approchée, l'onglet et le membre ; clic sur un membre dans « Par membre » : ses opérations seulement. Sous le quadrillage : cases occupées et derniers mouvements ; plus de bouton d'onglet quand la banque n'en a qu'un.
- Guilde : « Banque » devient « Banque de guilde », « Recharges (CD) » devient « Cooldown » (sans les boutons déplier / replier) ; la vue d'ensemble n'a plus les boutons « Niveau 60 seulement » et « Exporter ».
- Infobulles des listes : affichées à côté du pointeur, et non plus au bout de la ligne.
- **Guilde › Ma fiche : le rôle est automatique.** Plus de boutons Tank / Soigneur / DPS : le rôle suit la spé principale (Protection et ours → tank ; Sacré, Discipline, Restauration → soigneur ; le reste → DPS), celui de l'OS est affiché à côté. Les fiches des autres membres, même envoyées par une ancienne version, et tes autres personnages suivent la même règle.
- **Plusieurs personnages : chacun ses données.** Double spé : choix de spé, plan de talents et build suivi propres à chaque jeu de talents (changer de jeu n'efface plus le plan). Recettes refusées par un maître de métier (réputation…) : propres à chaque personnage ; ce qu'un maître propose est réuni d'une visite à l'autre. Tes personnages vus dans la guilde ne sont plus listés deux fois parmi les artisans et les enchanteurs. Métier abandonné : plus compté ni partagé avec la guilde. Fiche gardée au prénom seul : ses derniers choix ne sont plus perdus à la fusion. Export vers le site : une seule entrée par personnage.
- **Prénom et nom de famille** : chaque personnage est reconnu par son nom complet (« Drakotan Hurlesang »), lu directement dans le jeu (sur Forever, le jeu donne le nom de famille avec le prénom), au lieu du seul prénom. Deux personnages au même prénom ne partagent plus rien ; les données déjà gardées (sacs, cooldowns, spé, talents, liste d'envies…) suivent toutes seules à la connexion de chaque personnage. Le nom complet s'affiche en haut de la fenêtre et part tel quel vers la guilde et le site, même hors guilde. Un joueur de ta guilde qui a le même prénom qu'un de tes personnages n'est plus pris pour toi : ses cooldowns et ses recettes restent affichés à son nom, et dans le groupe il est reconnu par son nom complet (fenêtre du donjon : nom complet quand deux joueurs du groupe ont le même prénom).
- **Fenêtre du donjon : elle suit la spé du personnage.** La spé utilisée pour les gains est écrite en tête, et la fenêtre se recalcule quand la spé change (talents lus après l'entrée dans l'instance, double spé, choix dans l'addon).
- **Deux boutons sur la minimap** : l'icône de ta classe pour ton personnage (comme le tabard, lisible dans le petit cercle ; elle suit le personnage connecté) et le tabard pour la guilde, chacun déplaçable à part et avec son réglage (Réglages › Interface ; /wfo minimap, /wfo minimap guilde). Seuls les boutons des parties choisies s'affichent (Tout : les deux ; Mon personnage ; Guilde seulement). La fenêtre ne mélange plus les deux : le menu de la guilde n'a plus d'entrée « Mon personnage » et celui de ton personnage n'a plus d'entrée « Guilde » ; chaque bouton ouvre sa partie et la referme.
- **Recherche de recettes de la guilde** : chaque recette montre l'effet de l'enchantement (« +9 Agilité ») et le coût de ses composants, au meilleur prix connu de chacun (marchand, hôtel des ventes, fabrication) ; l'infobulle détaille les composants et leur prix. Même chose dans la liste des recettes d'un artisan.
- Rangs : anneaux et bijoux se portent par deux, les deux meilleurs sont donc tous deux 1ers (« meilleure paire ») ; toutes les pièces des sets simulés par WoWSims sont désormais 1res de leur emplacement.

## 3.9.2
- **Important : après cette mise à jour, quitte et relance complètement le jeu (un /reload ne suffit pas : deux fichiers ont été ajoutés).**
- Temps de recharge : une recharge commencée avant le dernier redémarrage de l'ordinateur ne s'affiche plus « dans 49 jours » (horloge du jeu qui fait le tour) ; les échéances aberrantes déjà notées sont oubliées et relues.
- « Action bloquée par le jeu » : le message ne s'affiche plus pour les actions des autres addons (par exemple OpenMap), seulement si Forever Optimizer est en cause.
- Rapports d'erreurs : si l'addon rencontre une erreur, un court rapport technique part au développeur par le canal caché de la guilde (une fois par version, rien de visible, rien de personnel). Réglage « Envoyer les erreurs au développeur » dans Réglages › Interface ; /wfo erreurs guilde affiche les rapports reçus.
- Erreurs des dossiers « Mon personnage » et « Guilde » retenues comme celles de la base (plus de fenêtre d'erreur du jeu).
- Infobulle des PNJ : plus d'erreur avec les valeurs protégées du jeu en combat.
- Guilde : plusieurs membres qui se connectent à quelques secondes d'écart reçoivent tous les fiches.
- Spé secondaire (OS) : plus de « OS : ? » ; elle s'affiche seulement une fois connue.
- Temps de recharge regroupés par personnage (les tiens d'abord), avec la date où chacun est prêt ; l'annonce « prêt » dans le chat nomme le personnage.
- Disponibilités au calendrier : une grille par semaine avec les vraies dates (cette semaine et les 3 suivantes), remplie semaine par semaine ; « Reprendre la semaine d'avant » pour aller vite ; jours passés grisés, aujourd'hui en jaune. Les grilles des versions précédentes valent pour la semaine en cours.
- Page des temps de recharge renommée « Recharges (CD) ».
- Site : tes sacs et ta banque personnelle ne sont visibles que par toi (ton identifiant de compte n'est plus jamais envoyé aux autres membres) ; la banque de guilde garde la copie la plus récente.
- Rang des objets fiable : les pièces des sets simulés par WoWSims Forever pour chaque spé (effets spéciaux et bonus d'ensemble compris) valent au moins la meilleure autre pièce hors raid de leur emplacement, et les bonus de dégâts d'une école de magie (feu, givre, ombre…) comptent pour les spés concernées. Contrôle sur 26 builds : la pièce de référence est 1re dans 93 % des cas (34 % avant), dans le top 3 dans 100 % (49 % avant). Le butin de raid reste comparé à sa valeur.
- Listes : déplier une ligne (métier, artisan, classe…) ou changer un filtre garde la position de défilement au lieu de remonter en haut.
- Artisans : un clic sur un artisan sans recettes partagées ne quitte plus la liste (il dépliait sa fiche et remontait en haut) ; la ligne dépliée explique comment partager ses recettes. Clic droit : sa fiche.
- Personnage principal choisi seul : le premier personnage du compte arrivé au niveau maximum (sinon le plus haut niveau) ; les autres sont ses rerolls. Le bouton « Principal » de Ma fiche permet toujours de le choisir à la main.
- Membres : le personnage affiché en tête est celui qui est joué (connecté), sinon le principal ; ses autres personnages (principal compris) ont chacun leur ligne en dessous, au lieu d'être cachés dans l'infobulle.
- Recettes : relues aussi quand le jeu remplit la fenêtre de métier juste après son ouverture ; si un métier n'a encore rien partagé, un rappel (une fois par jour) dit de l'ouvrir une fois.
- Banque de guilde partagée en jeu : chaque ouverture par un membre qui a l'addon met à jour le contenu chez toute la guilde (« vu le … par … ») ; une copie plus ancienne ne remplace jamais une plus récente.

## 3.9.1
- **Important : après cette mise à jour, quitte et relance complètement le jeu (un /reload ne suffit pas), puis vérifie dans la liste des addons que les trois « Forever Optimizer » (base, Mon personnage, Guilde) sont cochés.**
- Trois dossiers, un seul téléchargement : la base (données, calculs, réglages, partage avec la guilde), « Mon personnage » et « Guilde ». Au premier lancement, une fenêtre de bienvenue propose Tout, Mon personnage ou Guilde seulement ; la partie non choisie n'est plus chargée du tout et le menu s'adapte. Changement à tout moment dans Réglages › Utilisation de l'addon, ou avec /wfo choix.
- Guilde : son propre menu à gauche (Vue d'ensemble, Membres, Équipement, Artisans, Classes, Accès, Raids, Effort de guilde, Banque, Ma fiche), avec « Retour à mon personnage » dans la version complète.
- Membres : en ligne d'abord, pastille verte sur l'icône des connectés, icône grisée hors ligne, blocs « Avec l'addon » et « Sans l'addon », icône officielle de la spécialisation de chacun, double spécialisation indiquée.
- Spécialisation principale et secondaire (« MS » et « OS ») : lues dans la double spécialisation, modifiables dans « Ma fiche », affichées dans les membres, les classes, les fiches et à côté des noms dans les inscriptions aux sorties.
- Artisans : liste dépliante par métier → artisans (niveau, spécialisation de métier, nombre de recettes) → toutes leurs recettes. « Qui sait fabriquer… ? » : tape un objet dans la recherche pour voir qui le fait. Recharges : une ligne par fabrication avec le nom complet des artisans.
- Classes : liste dépliante par classe, filtre par rôle (tank, soin, dégâts) pour tout le monde ; rôles avec les icônes du jeu.
- Accès : seulement les donjons et raids ouverts (ou qui ouvrent dans les 14 jours) ; clic : tous les membres niveau 55+ qui l'ont, en cours ou pas commencé.
- Effort de guilde (nouveau) : les officiers publient des tâches avec un objectif (plantes, composants, patrons…) ; chacun indique sa part ; barre d'avancement et meilleurs contributeurs.
- Banque : seule la banque de guilde est partagée ; tes sacs et ta banque personnelle restent privés, y compris sur le site. L'ancien « personnage banque » est retiré et ce qu'il avait noté est effacé.
- Ton personnage n'apparaît plus deux fois dans la guilde.
- Talents : au survol de chaque talent, à quoi il sert (9 classes) ; dans un build conseillé, l'explication suit le build et l'arbre complet (pris pour cet usage, pour débloquer la rangée suivante, talent ultime, ou pourquoi il n'est pas pris). Une explication n'est affichée que si l'arbre du jeu correspond exactement à nos données.
- Hôtel des ventes : deux vues (« Acheter : améliorations », « Vendre : mes objets »), filtres par emplacement et par type, état du scan, gains calculés après la commission de 5 %.
- JcJ : rang lu sur la barre de rang du jeu (corrige un rang affiché trop bas) ; page refaite avec le prochain rang et les récompenses débloquées, suivantes et verrouillées.
- Progression : chiffres clés, « à faire tout de suite », objectifs cliquables, évolution jour par jour ; la main gauche et les emplacements verrouillés ne faussent plus le compte avec une arme à deux mains.
- Harmonisations : seulement les donjons et raids ouverts, étapes en retrait avec leur état.
- Étoile de la fiche de personnage = meilleure pièce dans l'absolu ; une amélioration qui ne gagne que grâce au toucher au-dessus du plafond est expliquée.
- Fiche d'un objet en sections : rang pour ta spé, Pour ta spé, Comment l'obtenir (conditions, HV, fabrication, qui peut le faire), Tu portes.
- Équipement présenté comme une armurerie : décor de ta race, personnage en grand, pièces et enchantements à côté. Rang d'un objet fixé parmi tout l'équipement de ta classe.
- Thème « Polaire » (par défaut), menu regroupé par famille, pages masquables, réglages classés et décrits.
- Enchantements : actuel, le meilleur et une option plus facile, avec la recette et qui sait le faire ; un emplacement n'est signalé « à compléter » que s'il existe quelque chose d'utile pour ta spé. La lunette SAF-T n'est plus conseillée tant qu'on ne sait pas où trouver son schéma.
- Objets d'intendant : réputation requise (680 objets) avec ta réputation actuelle.
- Infobulle de fabrication : coût en achetant les composants ou en les fabriquant, gain ou perte à l'HV après commission.
- Donjons et raids façon journal : carte par instance, boss et butin, 550 quêtes de donjon et de raid avec leur état, leurs étapes et leurs récompenses ; noms des boss et des vendeurs en français.
- Talents › Builds conseillés dessinés dans les arbres et comparés à tes talents.
- Métiers : filtre des recettes à trouver par source. Rares : chefs de faction amicaux ignorés.
- Fiabilité : messages de guilde vérifiés (textes, nombres et dates bornés), anciens relevés de mise au point retirés de la sauvegarde.

## 3.9.0
- Talents : arbres dessinés comme dans le jeu (icônes par palier, flèches de prérequis, rangs prévus, clic +1 / clic droit −1) ; l'ancienne liste des talents est retirée.
- JcJ (nouvelle page) : rang tel que Forever le donne, titre selon la faction, prochain palier, monnaies (honneur, marques), victoires honorables, réputations des champs de bataille, récompenses par rang, classement de la guilde. Objets JcJ proposés selon ton rang.
- Métiers › Temps de recharge (nouveau) : transmutations, étoffe lunaire, tamis à sel et toute recette à temps de recharge vue dans la fenêtre de métier ; tes personnages et ta guilde (membres avec l'addon) ; « prêt » ou temps restant ; annonce dans le chat quand c'est prêt.
- Améliorations : choix de l'emplacement (tous, tête, cou… anneaux, bijoux, armes).
- Listes : Ctrl + clic essaie l'objet sur ton personnage (cabine d'essayage), Alt + clic ouvre Wowhead / JudgeHype.
- Métiers : spécialisation détectée et affichée ; recettes de spé, de réputation non atteinte ou refusées par le maître classées dans « Pas accessible pour toi » avec la raison ; recettes à apprendre regroupées par maître (zone, position, repère au clic) ; lecture du maître confirmée dans le chat ; recettes colorées selon la qualité.
- Guilde : spécialisation de métier des membres sans l'addon, via l'annuaire des recettes du jeu.
- Infobulle : bloc regroupé et compact ; rang pour ta spé (autres spés en option) ; coût en achetant les composants, coût en fabriquant, marge ; part utile du toucher sous le plafond.
- Toucher : calculé depuis l'équipement porté, les talents et les effets ; `/wfo toucher` détaille le calcul.
- Rares : noms du butin en français dès l'ouverture.
- Maîtres de métier : niveau enseigné corrigé (le titre du maître est un rang au-dessus de ce qu'il enseigne : un « Artisan » forme jusqu'à 225, seul le « Maître » jusqu'à 300) ; vendeurs de plans retirés de la liste des maîtres.
- JcJ : armure épique indiquée comme « pièce bleue + sceau » avec le rang requis.
- Corrections : page Familier (icônes, dressage), scan partiel de l'HV fusionné, réglages sans action bloquée, taille de fenêtre limitée à l'écran (clic sur le pourcentage : 100 %), messages d'erreur clairs, `/wfo recettes` relit bien tes recettes.

## 3.8.0
- Monstres rares : base de 359 rares de WoW Forever (rare et rare élite) avec niveau, zone, positions et butin, noms en français. Page « Monstres rares » : onglets Ma zone, Mon niveau, Tous et Vus ; clic sur un rare : son butin (avec le gain pour ta spé) et ses positions, et un repère placé sur ta carte. Un rare de la base est reconnu même quand le jeu ne le signale pas comme rare. Données : QuestieDB (licence GPL-3).
- Infobulle : rang de l'objet parmi tous les objets du jeu de son emplacement pour ta spé (« Rang : 5e sur 204 (Tête) »), avec le meilleur objet. Option dans les réglages.
- Erreurs : celles de l'addon sont notées et retenues, pour ne plus déclencher l'avertissement « Vos add-ons subissent un grand nombre d'erreurs » ; `/wfo erreurs` les liste. Lecture des valeurs « secrètes » du combat (mana, niveau, nom des rares) sécurisée.
- Talents : onglets aux noms des spécialisations (« Maîtrise des bêtes » au lieu de « Chasseur ») ; un arbre coupé par une colonne vide n'apparaît plus comme un 4e arbre.
- Familier : section État avec la vie du familier ; icônes réelles des techniques.
- Licence : GNU GPL version 3 ou ultérieure (MIT auparavant). Détail dans NOTICE.md.

## 3.7.0
- Nom affiché : **Forever Optimizer** (nom du projet sur CurseForge). Le dossier reste `WowForeverOptimizer` : tes réglages et données sont conservés.
- Hôtel des ventes : onglet « Forever Optimizer » dans la fenêtre officielle (mise à jour des prix de l'équipement et des composants, état des scans, aperçu des améliorations et des reventes, mise à jour seule à l'ouverture une fois par heure au plus).
- Métiers : coût de fabrication de chaque recette (composants au prix marchand, sinon à l'hôtel des ventes), marge à la revente, et conseil quand fabriquer soi-même un composant revient moins cher.
- Hôtel des ventes : comparaison prix marchand et prix de l'HV (revente rentable, achats moins chers à l'HV, où vendre ce qui est dans tes sacs).
- Talents : builds conseillés par spécialisation et niveau, point par point, avec « Suivre ce build ».
- Familier : techniques à apprendre chez le dresseur de familiers.

## 3.6.0
- Donjons et raids (page « Donjons et raids », /wfo donjons) : chaque instance avec ses niveaux (guide de Classic, liste officielle de Blizzard pour les 9 nouveaux donjons de Forever), son ouverture et le nombre d'objets qui t'améliorent ; clic : butin boss par boss et récompenses des quêtes (quêtes faites cochées), filtre « seulement pour moi ». Raids du 9 décembre (Onyxia, Profondeurs des tertres, Sommet d'Hyjal) affichés avec leur date.
- À venir (page « À venir », /wfo avenir) : les 799 objets des prochaines mises à jour présents dans les fichiers du jeu (Cœur du Magma, Aile noire, Zul'Gurub, Ahn'Qiraj, Naxxramas, JcJ…) et ceux du 9 décembre, avec leur gain pour ta spé. Ils ne sont jamais proposés comme amélioration tant qu'ils ne sont pas obtenables.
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
- Métiers (page « Métiers », /wfo metiers) : pour chacun de tes métiers, les recettes à apprendre maintenant chez le maître avec leur coût, le rang suivant, ce qui arrive dans les 25 prochains points, et les recettes à trouver ailleurs (vendeurs, quêtes, butin, réputation) avec leurs zones, la réputation requise et la faveur de marchand ; les recettes qui fabriquent une amélioration pour ta spé passent en tête avec leur gain. Rappel dans le chat quand une compétence débloque de nouvelles recettes. Données : What's Training? (version Forever, licence MIT).
- Guilde, noms de Forever (prénom + nom, sans royaume) : plus de tiret à la fin des noms, et ton personnage est reconnu dans la liste de la guilde (il apparaissait « sans l'addon »).
- Collecte des noms en arrière-plan beaucoup plus douce pour le serveur : au plus 2 requêtes par seconde (au lieu de 20), jamais en combat, en instance ou quand la latence dépasse 400 ms ; les objets déjà en mémoire sont lus sans requête. Les rafales de requêtes pouvaient provoquer des déconnexions.
- Donjons et raids, façon journal des donjons : fiche de chaque instance avec onglets Boss (nombre d'objets, combien pour toi, meilleur gain ; clic : butin du boss), Quêtes (faite, dans ton journal, récompenses) et Tout le butin ; filtre « Pour moi ».
- Noms des boss et des PNJ en français : appris en jeu en les croisant (survol, cible, barres de nom), les fichiers du jeu ne donnant que l'anglais.
- Prix affichés avec les pièces du jeu (or, argent, cuivre).
- Hôtel des ventes : budget au choix (10 à 1 000 po ou illimité) ; « Meilleur achat pour ton budget » (un objet par emplacement, deux pour les doigts et les bijoux, plus gros gains d'abord) et tri par rapport gain / prix (points gagnés par pièce d'or).
- Site : onglet « Donjons » (instances, butin et quêtes avec ton gain, objets à venir) et Guilde → Banque (historique, contenu, par membre). Le synchroniseur envoie la banque de guilde et se met à jour tout seul une fois par jour.

## 3.5.1
- Export de guilde WFOG2 (Guilde → Export) : en plus des fiches, l'équipement porté, le JcJ, les étapes des harmonisations, les recettes connues, le rang et la date de chaque fiche. Il alimente l'espace de guilde partagé du site (onglet Guilde) ; l'ancien format reste lu.
- Synchronisation automatique avec le site : à chaque déconnexion ou /reload, l'addon range dans sa sauvegarde l'export de ton personnage et celui de la guilde ; le synchroniseur Windows (à installer une fois depuis le site, Guilde → Réglages) les envoie tout seul. Plus de copier-coller.
- Client français : collecte en arrière-plan (20 objets par seconde, hors combat, une seule fois) du nom, du niveau requis et de l'apparence de tous les objets de la base, pour le site.
- Armes selon la spé : Armes et Fureur (deux mains) en arme à deux mains, Fureur en deux armes, tanks en arme + bouclier (les coefficients de WoWSims sont simulés ainsi) ; les autres spés gardent la meilleure combinaison.
- Ambidextrie : pas de chaman sur Forever (aucun sort ni talent) ; voleur dès le niveau 10, guerrier et chasseur dès le niveau 20 (maître de classe).
- Export du personnage : toucher hors équipement (talents et race, lu sur le personnage) pour que le site calcule le plafond de toucher comme en jeu.
- Client français : nom et niveau requis des objets survolés, portés ou dans les sacs, envoyés au site par le synchroniseur (beaucoup d'objets propres à Forever n'ont ni l'un ni l'autre dans l'API Blizzard).
- Marchands (client français) : coût de chaque objet (or, honneur, marques, sceaux) et grade JcJ requis, envoyés au site par le synchroniseur.

## 3.5.0
- Harmonisations étape par étape (page « Harmonisations », /wfo harmo) : Cœur du Magma, Onyxia (Alliance ou Horde), Aile noire, Naxxramas, clés de donjon (Pic Rochenoire supérieur, Profondeurs de Rochenoire, Scholomance, Stratholme, Hache-tripes). Étapes faites, quête dans ton journal, étape suivante et sa zone ; correction à la main.
- Guilde → Accès : qui est en cours et à quelle étape (partagé par les membres en 3.5, compatible avec les versions précédentes) ; clic pour voir ta chaîne.
- Quêtes : numéros, titres et zones vérifiés dans l'API officielle Blizzard (WoW Forever) ; chaînes Alliance et Horde séparées (Onyxia, Scholomance).
- Guilde → Vue d'ensemble (nouvel onglet par défaut) : membres, en ligne, avec l'addon ; répartition par classe (option « niveau max seulement »), par niveau et par rang ; clic pour voir ces membres.
- Guilde → Membres : filtre (classe, niveau, rang) et tri (iLvl, niveau, rang, nom) ; clic sur un membre : sa fiche façon armurerie (équipement et enchantements, métiers, JcJ, harmonisations, autres personnages).
- Fiches de guilde : l'équipement porté et le JcJ (victoires honorables, rang) sont partagés ; les versions précédentes restent compatibles.

## 3.4.0
- Maître de classe (page « Maître de classe », /wfo maitre) : sorts à apprendre maintenant et aux prochains niveaux, avec leur coût ; rappel dans le chat à chaque niveau (option). Données : addon What's Training? (version Forever, licence MIT).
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
- Prix d'Auctionator utilisés quand l'hôtel des ventes n'a pas encore été scanné.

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
