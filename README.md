# FORGEVER

*Anciennement Forever Optimizer.*

Addon pour **World of Warcraft: Forever**, en un seul dossier, **`FORGEVER/`** : la base (données, calculs, réglages, partage avec la guilde), « Mon personnage » (infobulles, améliorations, HV, talents…), « Guilde » et les textes anglais. Interface en français ou en anglais selon la langue du jeu, modifiable dans Réglages › Langue.

L'ancien site compagnon et ses synchros Supabase sont fermés (décembre 2026). Il ne reste dans **`docs/`** que l'avis de fermeture et la dernière version du synchroniseur Windows, qui se retire d'elle-même des PC où il était installé.

---

# FORGEVER (addon)

Addon d'optimisation d'équipement pour **World of Warcraft: Forever** (patch 1.60.1, interface 16001).

## Ce qu'il fait

- **Détecte ta spé** automatiquement (ou tu la choisis) : 9 classes, 40 builds simulés.
- **Score chaque objet** selon les poids de ta spé, directement dans l'infobulle, avec le gain ou la perte par rapport à ce que tu portes.
- **Tient compte du plafond de toucher** : le toucher au-delà du cap ne compte plus.
- **Analyse tes sacs** et liste toutes les améliorations, emplacement par emplacement : anneaux et bijoux par paire, arme à deux mains comparée à main droite + main gauche.
- **Équipe le meilleur set** en un clic, hors combat. Les objets « lié quand équipé » ne sont jamais équipés automatiquement.
- **Poids modifiables** en jeu, ou importables d'un coup avec `/wfo import`.
- **Touches à choisir** (Options du jeu › Raccourcis › FORGEVER) : la fenêtre, chacune de ses pages (talents, livres de
  bibliothèque et familiers compris), la guilde, la discussion.
- **Réglages à partager** : un texte à copier (Réglages › Partager tes réglages), qu'un ami colle chez lui, avec ton
  thème, ton menu et la place de tes fenêtres ; ou envoyé directement à un joueur, qui accepte ou refuse.
- **Profils** (Réglages › Général › Profils) : plusieurs jeux de réglages nommés, chaque personnage choisit le sien.
- **Barre d'infos** : pierre de foyer d'un clic, boutons vers les fenêtres du jeu, spécialisation, ordre au choix
  (Maj + glisser), membres de la guilde en ligne, usure de chaque pièce, expéditeurs du courrier, heure sur 12 h, or de
  chaque personnage (on en retire du total d'un clic), recharges suivies au choix, expérience par heure remise à zéro.
- **Nouvelle version** (Réglages › Social › Mises à jour) : un mot à l'écran quand un membre de ton groupe ou de ton raid,
  ou deux de ta guilde, ont une version plus récente.
- **Nouveautés** (`/wfo notes`) : les notes des versions précédentes se relisent aussi, et chaque nouveauté a son
  bouton « Ouvrir » vers la bonne page ou le bon réglage.
- **Réglages guidés** (`/wfo assistant`, Réglages › Général) : quelques écrans pour choisir tes aides une à une, juste
  après la fenêtre de bienvenue ; rien n'est coché d'avance.
- **Signaler un problème** (`/wfo bug`, Réglages › Aide) : les erreurs de l'addon prêtes à copier, et le lien du
  Discord pour les y coller. Rien n'est envoyé tout seul.
- **Pendant la montée de niveau** : avant le niveau 60, les scores suivent ton niveau (plus d'Endurance et d'Esprit au début), d'après la forme des poids de Geared Forever reprise par OneForAll (voir NOTICE.md).
- **Ensembles** (Équipement › Ensembles) : tous les ensembles du jeu, les pièces que tu as déjà (portées, en sac, sur tes autres personnages) et les bonus que tu portes.
  Choix du palier (T0, T0.5, T1 de Forever, T1 à T3, JcJ) ; un clic sur une pièce ouvre le donjon sur le boss qui la donne, sa quête ou les métiers.
- **Autres classes** : BiS d'une autre classe (page Améliorations) et sorts de son maître (page Sorts à apprendre), pour préparer un autre personnage :
  aussi ses techniques de familier, ses sorts de quête de classe, ses maîtrises d'armes et ses grimoires.
- **Vendeurs de grimoires** (démoniste, page Sorts à apprendre) : ceux de ton camp, ce que chacun vend, un repère d'un clic ;
  l'infobulle d'un grimoire dit qui le vend.
- **Jetons de palier 1** : l'infobulle d'un jeton montre les pièces qu'il donne (la tienne d'abord) et leur ensemble ; celle d'une pièce, le jeton qui la donne. Un clic sur un jeton dans les jets de butin ou l'historique des donjons ouvre son ensemble.
- **Persos** : le détail de chacun (lieu, repos estimé, or, réputations, équipement porté) ; cacher un personnage
  jusqu'à sa prochaine connexion ou pour toujours ; oublier un personnage supprimé. Le rang de chaque métier, « Zzz »
  quand il se repose, une icône quand une recharge est prête. Sa liste de souhaits se voit et se modifie (Liste de
  souhaits › Pour) ; clic droit › « Planifier comme ce personnage » : sa classe, sa liste et l'hôtel des ventes pour lui.
- **Réputations** (Persos › Réputations) : toutes les factions, ton rang, leurs intendants (un clic pose un repère) et ce
  qu'ils vendent à chaque rang.
- **Quêtes de classe** (Persos › Quêtes de classe) : sorts, montures et objets de classe étape par étape pour ta race, la
  prochaine quête et son donneur ; aussi les chaînes spéciales de Forever.
- **Familiers** (Persos › Familiers) : familles, techniques et rangs connus, bêtes qui les enseignent, bêtes rares, maîtres
  des familiers ; l'alerte des bêtes qui enseignent se règle technique par technique. Tes familiers et leur niveau (lus à
  l'écurie), une bête cherchée par son nom ou sa zone, repère et carte d'un clic ; les rangs connus lus dans la fenêtre
  Dressage des bêtes. Sur l'alerte : « Cibler » la bête (hors combat) et « Ignorer cette technique ».
- **Partage de quêtes** : « Tout partager » (une quête par clic), « Partager au groupe » depuis la fiche d'un donjon, et les
  quêtes déjà faites dites aux équipiers qui ont l'addon.
- **Planifier les talents** (Talents › Afficher › Planifier) : toutes les classes, deux plans chacune, clic pour un point,
  clic droit pour le retirer, niveau de chaque point ; importer un lien de talentsforever.com ou wowforevertalents.com,
  copier son plan, reprendre ses talents. L'ordre des points s'aligne en petites icônes sous les arbres ; l'infobulle
  d'un talent montre le texte de son rang suivant.
- **Jeux de la guilde** : tables à plusieurs (Death Roll, Haut/Bas, jusqu'à 10 joueurs) annoncées à la guilde et
  rejointes d'un clic, invitation à sa table, historique de tes parties, raccourci clavier, tables ouvertes dans la barre
  d'infos. Toujours sans mise : on compte seulement les parties.
- **Jeux de la guilde, la suite** : une table se rejoint même en pleine partie (tu regardes, puis tu joues la suivante),
  Morpion à une table avec ceux qui regardent, qui a les jeux allumés, réponse de chaque invité, recherche par nom,
  petite fenêtre « à toi de jouer », journal de la table, historique complet, position de la fenêtre gardée.
- **Tout se coupe** : chaque page, même celles d'un même sujet, se masque dans Réglages › Menu.
- **Tout est coupé au départ** : l'addon ne change rien à ton jeu tant que tu n'allumes pas une fonction. Seuls les
  boutons de la minicarte et le partage de ta fiche avec la guilde sont allumés. Chaque fonction s'allume à part dans
  Réglages ; Réglages › Général › « Allumer d'un clic » allume les nouveautés ou toutes les fonctions conseillées.
  Si tu avais déjà l'addon, tes réglages ne bougent pas.
- **Aperçu 3D** : les Célestins en 3D comme les autres races (aussi dans l'essayage de la page Transmo) ; les membres
  sans l'addon n'y sont plus, sauf si tu le demandes dans les réglages de la guilde.
- **À ton goût** : ordre des boutons du menu et de la barre de la minicarte, couleur du fond de la barre d'infos, et un
  bouton pour la remettre en haut de l'écran.
- **Donjons** : la clé de chaque donjon (obligatoire ou pratique, si tu l'as, ses quêtes), l'entrée sur la carte d'un
  clic droit, la recherche par zone. La fenêtre du donjon se verrouille, change de taille et d'opacité ; le temps,
  l'expérience et l'or s'y montrent à part ; clic droit sur sa ligne : nouvelle course. Les jets de butin restent le
  temps que tu choisis.
- **Fenêtre du donjon** : écart avec ton record en direct, temps qui part en entrant, au premier ennemi ou au premier
  boss, image du donjon en fond, boss en portraits (nombre par rangée au choix) ou en liste, nombre de boss montrés,
  boss sautés, étoile de souhait et « ! » de quête sur les portraits, toutes les quêtes du donjon avec leur compte,
  taille de 60 à 200 % (aussi en tirant son coin).
- **Quêtes de donjon** : où rendre chaque quête, où tu en es, ce qu'elle rapporte et jusqu'à quel niveau, un conseil,
  l'étape suivante, le camp ; place libre dans ton journal et bouton pour y ouvrir la quête. Les quêtes manquées (une
  autre a pris leur place), celles qui demandent un métier et celles pas encore dans le jeu sont dites ; chaque étape
  d'une suite a ses boutons « Carte » et « Journal », avec ce que tu reçois en plus et les récompenses plus loin. Sur la carte du monde, un
  petit blason marque les quêtes de donjon et Maj + clic ouvre le donjon.
- **Liste des donjons** : tri (niveau, plus hauts d'abord, nom, zone, quêtes à faire, améliorations), en cartes ou en
  liste compacte, tranches de niveaux repliables (gardées d'une fois sur l'autre) ou masquées d'un clic droit, raids
  rangés par taille, territoire de l'entrée, étiquette « Nouveau » des donjons ajoutés par Forever, niveaux en couleur,
  recherche par boss, flèches pour passer au donjon voisin. Dans un donjon, `/wfo` et la touche de FORGEVER peuvent
  ouvrir directement sa fiche (Réglages).
- **Carte** : les bateaux et zeppelins de l'autre camp, plus pâles (réglage) ; nos repères pâlissent sous l'épingle que
  tu poses sur la carte.
- **Livres de bibliothèque** : rangés par ensemble (repliables), le camp de la zone de chaque livre ; un clic sur un
  livre de la carte l'amène dans la liste.
- **Boss** : niveau, type et ce qu'il faut savoir (appelé, facultatif, rare) ; un boss que seul l'autre camp affronte est
  marqué et ne compte plus pour finir le donjon. Chance de butin, étoile sur ta liste de souhaits, recettes qu'il donne et
  qui les connaît, réal du jour ;
  « Cibler » (ou Alt + clic dans la fenêtre du donjon) le cible et lui met le signe de ton choix (crâne, croix, lune…,
  ou aucun), hors combat ; le signe se change d'un clic à côté du bouton.
- **Historique des donjons** : heure de chaque boss, objets obtenus, seul ou en groupe, butin des boss et qui l'a eu,
  nombre de passages et moyenne, recherche. Un clic sur une course la montre en entier : ses boss (clic : la page du
  boss), tes objets avec ce qu'ils t'apportaient en %, et les jets de butin du groupe, avec le choix et le dé de chacun.
- **Métiers** : touches pour monter son métier, le guide, les coûts et la liste de courses ; Alt + clic sur le bouton de
  la minicarte pour le guide. Le guide montre ta chance de progresser, passe une étape et achète ce qui manque chez le
  marchand ouvert, sur ton clic. Une recette s'écarte du plan d'un clic droit. Bénéfice minimum au choix pour revendre.
- **Liste de courses** : ce que tu sais fabriquer s'y ajoute (barres à fondre, étoffes…), chaque fabrication la fait
  baisser, le marchand ouvert vend ce qui manque, clic droit sur une recette prête pour la fabriquer. Où trouver chaque
  composant : marchand de ton camp, créature, dépeçage, pêche, avec un repère sur la carte (Alt + clic).
- **Liste de courses en arbre** : coche « moi-même » sur un composant et ses matières viennent dessous ; qui peut le
  fabriquer (toi, tes autres personnages, ta guilde), ce qui est en banque, un bouton « Fabriquer » ; `/wfo courses`.
- **Où trouver un composant, plus complet** : les zones de chaque herbe et filon, le plus proche d'abord avec sa
  distance, tout afficher en tenant Maj, les objets à désenchanter qui le donnent, l'entrée du donjon pour un butin de donjon.
- **Recettes et maîtres** : les rangs du métier et tous les maîtres de ton camp ; les recettes de faveur par emplacement,
  avec leurs marchands sur la carte ; les objets de campement de chaque métier ; les outils et l'atelier d'une recette.
  Un patron tombé en donjon mène à sa recette. Le crochetage des voleurs rejoint leurs métiers.
- **Crochetage** (voleurs) : une entrée dans « Monter son métier » avec ta compétence, le plafond de ton niveau et où
  monter, étape par étape, de 1 à 300.
- **Maîtres** : le plus proche pour chaque métier, avec sa distance et un repère d'un clic ; les maîtres d'un métier du
  plus près au plus loin ; le nom du livre quand un rang s'apprend par un livre.
- **Livre de recettes** : sur chaque recette à toi, ta chance de gagner un point, combien tu peux en faire « (n) » et
  la spécialisation demandée ; filtre « que tu connais, ou ta guilde ».
- **Coûts et bénéfices** : filtre de compétence, recettes pas encore apprises, sélection au clic droit avec ce qu'elle
  coûte et rapporte. À l'hôtel des ventes, les améliorations pour tes autres personnages. Le plan pour monter un métier
  dit ta chance à chaque étape ; recettes de l'HV ou des marchands et ce que tu as déjà, au choix.
- **Récolte** : ce que ta compétence permet déjà, sur la page du plan et dans le guide (dépecer jusqu'au niveau N,
  l'herbe ou le filon le plus haut, et le suivant).
- **Monter son métier, plus précis** : assez de composants 9 fois sur 10, ceux de tes autres personnages comptés (au
  choix), fabriquer ou acheter tout fait chaque composant intermédiaire, patron déjà à toi gratuit, prix du maître et stock
  des marchands appris en passant, objectif libre gardé, étape marquée faite d'un clic droit, « Fabriquer » qui s'arrête
  à la fin de l'étape.
- **Calculateur de faveurs** (Caisses et commissions) : les caisses à acheter et à remplir pour un objectif de faveurs,
  au moins cher, ce que tu as déjà d'abord, bonus d'héritage +15 % et étiquette +50 compris.
- **Préparer la suite** : Tous les objets par emplacement, jusqu'au niveau choisi, par source ; tous les enchantements d'un emplacement (clic droit sur sa case) ; ensembles à ton nom ; poids gardés sous un nom.
- **Rappel des buffs** : pour chaque buff, où te prévenir (monde, donjon, raid, JcJ) et pour quelle spé.
- **Temps de recharge** : choisis ceux qui sont annoncés (à l'écran et sur la barre d'infos).
- **Repères de quête** : cinq places autour de la barre de nom, et un décalage au choix.
- **Discussion** : toutes les tailles de texte de 10 à 24.
- **Marchand** : Maj maintenu en ouvrant le marchand suspend la réparation ; un mot à l'écran quand l'or manque.
- **Sacs** : places libres en rouge à 2 ou moins ; Maj + Alt + clic droit au choix pour marquer un objet.
- **Minicarte carrée** : boutons du zoom au coin ; Maj + clic droit sur un bouton de FORGEVER pour la liste de courses ;
  le bouton de la barre se remet à sa place.
- **Jets de butin** : accrochés à la fenêtre du donjon, du côté choisi ou en les glissant près d'un bord.
- **Équipement** :
  - une flèche sur chaque récompense de quête qui t'améliore, aussi dans le journal ;
  - sur les jets de butin, une étoile pour ta liste de souhaits et une flèche pour une amélioration ;
  - dans tes sacs, deux flèches quand une pièce améliore ta spé et l'ensemble d'une autre ;
  - dans l'infobulle, d'où vient l'objet, un objet de quête à jeter, et « tu possèdes mieux » ;
  - tes ensembles ont un nom et une icône à ton choix ; Maj + clic droit demande dans quel ensemble garder la pièce, et
    prévient si elle va se lier à toi ;
  - le détail d'un emplacement montre aussi les pièces de tes sacs et de ta banque ;
  - un objet donné par une quête montre la suite qui y mène, avec un repère chez le prochain donneur.
- **Harmonisations** : pour chaque étape, son niveau, son objectif, un repère au départ (clic) et un autre où la rendre
  (clic droit).

## Installation

1. Le plus simple : application CurseForge, version de jeu WoW Forever, recherche « FORGEVER ».
2. À la main : copie les dossiers `FORGEVER` et `WowForeverOptimizer` du zip dans `World of Warcraft\_forever_\Interface\AddOns\`.
   `WowForeverOptimizer` est l'ancien nom du dossier (jusqu'à 3.9.4) : sans code, il ne sert qu'à reprendre ta sauvegarde
   à la première connexion sous FORGEVER. Les anciens dossiers `WowForeverOptimizer_Perso`, `WowForeverOptimizer_Guilde` et `WowForeverOptimizer_English` (avant 3.9.4)
   ne servent plus : l'addon les désactive, tu peux les supprimer.
3. Quitte et relance complètement le jeu. L'addon n'écrit rien dans le chat : ouvre-le avec `/wfo` ou son bouton sur la minicarte.

**Utilisation :** au premier lancement, une fenêtre propose **Tout**, **Mon personnage** ou **Guilde seulement**. La partie non choisie ne tourne pas et le menu s'adapte (au rechargement de l'interface). Changement à tout moment : `/wfo choix` ou Réglages › Général (interrupteurs « Mon personnage » et « Guilde »). Chaque page du menu, l'onglet de l'hôtel des ventes, les messages de spé et chaque partage avec la guilde se coupent aussi dans Réglages.

## Commandes

| Commande | Effet |
| --- | --- |
| `/wfo` | Ouvre / ferme la fenêtre |
| `/wfo analyse` | Liste les améliorations dans tes sacs |
| `/wfo equiper` | Équipe le meilleur set (hors combat) |
| `/wfo profil liste` / `/wfo profil MAGE_FIRE` / `/wfo profil auto` | Choisir la spé |
| `/wfo poids` | Éditeur de poids |
| `/wfo import STR=1, AGI=0.55, CRIT=13, HIT=15` | Importer des poids |
| `/wfo cap spell 16` | Changer un plafond de toucher (`melee`, `ranged`, `spell`) |
| `/wfo stats` | Stats brutes de l'objet survolé (débogage) |
| `/wfo infobulle` | Activer / couper le score dans les infobulles |
| `/wfo chercher` | Meilleurs objets à aller chercher en jeu, emplacement par emplacement, avec leur source |
| `/wfo vendre` | Objets des sacs inutiles pour toutes tes spés |
| `/wfo options` | Options (flèches dans les sacs, fiche perso, quêtes, alertes, équipement auto) |
| `/wfo zone` | Améliorations à obtenir dans la zone ou le donjon où tu es |
| `/wfo verrou jambes` | Verrouiller / libérer un emplacement (aussi Alt + clic droit sur la fiche du personnage) |
| `/wfo pawn` | Exporter les poids au format Pawn (`/wfo import ( Pawn: v1: … )` pour importer) |
| `/wfo sauver` | Enregistrer l'équipement actuel dans le gestionnaire d'équipement du jeu |
| `/wfo minimap` | Afficher / cacher le bouton de la minimap |
| `/wfo choix` | Choisir l'utilisation : Tout, Mon personnage ou Guilde seulement |
| `/wfo guilde` | Ouvre l'espace de la guilde |
| `/wfo hv` | Page de l'hôtel des ventes |
| `/wfo verif` | Vérifier que le jeu fournit toutes les fonctions utilisées par l'addon (fait aussi tout seul à chaque connexion) |
| `/wfo où` | Ta zone et tes coordonnées |
| `/wfo rangs` | Les sorts de tes barres à un rang dépassé, et où ils sont |
| `/wfo merci` | Les derniers buffs reçus d'autres joueurs |
| `/wfo partage` | Proposer tes quêtes à ton groupe (celles du donjon où tu es, sinon toutes), avec le partage du jeu |
| `/wfo erreurs effacer` | Effacer les erreurs de l'addon notées |
| `/wfo livres effacer` | Retirer les marques de livres posées à la main |
| `/rl` | Recharger l'interface |
| `/wfo notes` | Les nouveautés de cette version (la fenêtre s'ouvre seule à la première connexion après une mise à jour, dans la langue de l'interface) |

## Poids des stats — d'où viennent les chiffres

Blizzard ne publie aucun poids de stats. Ceux de l'addon viennent des **simulations WoWSims Forever** publiées par [swingtimer.com](https://swingtimer.com/wow-forever/stat-weights/), faites uniquement sur WoW Forever :

- build de jeu **1.60.1.71346**, calcul du **2026-12-10** ;
- personnages niveau 60, cible niveau 63, combats de 120 s, **20 000 combats par build**.

**Lus directement dans le client du jeu (officiel)** : les stats de chaque objet, la conversion points → % du toucher et du critique, ton toucher actuel.

**Règles du jeu ajoutées hors simulation** :

- 14 points de PA = 1 DPS d'arme, d'où un poids de 14 pour le DPS de l'arme. Le poids est mis à 0 pour les druides farouches (les formes ignorent l'arme) et pour les lanceurs de sorts.
- Pour les chasseurs, la puissance d'attaque compte aussi à distance.
- Pour les soigneurs, la « puissance des sorts » compte aussi comme du soin.

**À savoir sur les simulations** :

- Les profils de **tank** (guerrier, paladin, ours) sont simulés **pour la menace**, pas pour la survie. L'endurance et la défense y valent presque rien.
- Les **chasseurs** et le **paladin Vindicte** ont un poids de toucher à 0, parce que leur équipement simulé était déjà au plafond. Sous le plafond, ajuste ce poids avec `/wfo poids`.
- **Expertise** (« réduit le risque d'être esquivé ou paré ») : swingtimer.com ne la publie pas. Sa valeur vient des préréglages de poids de WoWSims Forever ([code source](https://github.com/wowsims/forever), `ui/specs/*/presets.ts`, relevé du 08/12/2026) : par exemple 1 % d'expertise vaut 23,5 PA pour un guerrier Fureur et 54,5 PA pour un paladin Vindicte. Pour le guerrier Protection et l'ours, ces préréglages mêlent la menace et les dégâts subis. Le paladin Protection n'a aucun préréglage : l'expertise y vaut 0.
- Aucune simulation ne chiffre la hâte des lanceurs de sorts ou des chasseurs à distance : elle vaut donc 0.
- Les valeurs négatives ou proches de 0 (bruit statistique) sont ramenées à 0.

**Plafonds de toucher** (contre un boss de raid) : mêlée 8 %, distance 8 %, sorts 17 %. Ce sont les valeurs affichées sur la feuille de personnage du client Forever. Tu peux les changer avec `/wfo cap`.

## Classement des objets (rang par emplacement)

- **Les 28 spés que traitent les guides** : dans chaque emplacement, l'objet que le plus grand nombre de 5 sources de confiance mettent en premier dans leur liste d'avant raid passe en tête (les deux premiers pour les anneaux et les bijoux). Ces sources sont WoWSims Forever, Icy Veins, Wowhead, Method et Overgear (`BisConsensus.lua`, `tools/gen_consensus.py`, listes dans `tools/bis_sources/`).
  - À égalité de 1ers choix : l'objet que le plus de sources citent, puis le mieux placé dans leurs listes ; ex aequo parfaits (7 emplacements au relevé du 11/12/2026) : les poids de stats de la spé départagent.
  - Le choix se fait dans le jeu, parmi les objets que le personnage peut porter et obtenir : un objet réservé à l'autre camp ou pas encore ouvert laisse la place au suivant des sources.
- **Variantes que les guides ne traitent pas** (Fureur deux mains, Survie en mêlée ou à distance, Givrefeu, Arcanes / Feu, Givre avec Méditation des Arcanes, Combat Attaque sournoise ou Venin, Hémorragie / Coup du destin, Shockadin, Démonologie Marque de l'ombre, SM / Ruine) : les pièces du set d'avant raid simulé par WoWSims passent en tête (`BisData.lua`, `tools/gen_bis.py`).
- Le reste suit les poids de stats. Le butin de raid garde sa valeur et passe devant quand il est meilleur.
- Un objet en tête dit pourquoi : « 1er choix de 4 sources sur 5 », « cité par 3 sources sur 5 », « ex aequo entre les sources, départagé par les stats » ou « simulation WoWSims ».
- Sources examinées et écartées (conditions d'utilisation, simulateur en double, listes fausses) : voir `tools/bis_sources/README.md`.
- `tools/test/test_bis_consensus.lua` contrôle chaque spé face aux sources, dans les deux camps.

## Ensembles, effets et conversions (v1.5)

- **Ensembles :** les pièces viennent des fichiers du jeu. Les bonus viennent des sorts que le jeu attache à chaque palier (table ItemSetSpell, lue dans le code de WoWSims Forever), avec leur valeur exacte (table SpellEffect, build 1.60.1.71309) : 261 paliers chiffrés de cette façon. Le texte officiel français de l'API Blizzard reste affiché ; il sert de secours quand aucun sort n'est lisible, et de contrôle : 170 paliers comparés, 2 écarts, dus au texte de l'API qui omet un des deux effets du palier (Grande tenue de la genèse, Grande tenue du Cœur-Farouche). Les effets temporaires (procs, affaiblissements sur la cible) ne sont jamais comptés comme des stats permanentes. L'addon connaît 155 ensembles chiffrables (`SetsData.lua`).
- **Addon :** chaque comparaison tient compte des bonus d'ensemble gagnés ou perdus.
- **Effets d'objets :** les effets qui donnent des stats sont comptés à leur valeur moyenne estimée (« Utiliser » = durée ÷ recharge ; proc à N par minute = 1 − e^(−N × durée)).
- **Conversions officielles :** table gtCombatRatings des fichiers du jeu Forever : 1 % = 10 toucher, 14 critique, 10 hâte, 10 expertise, 12 esquive, 15 parade, 5 blocage.

## Faction, race et classe (v1.6)

- **Faction :** 724 objets sont réservés à une faction (349 Alliance, 375 Horde). Un objet compte comme réservé s'il porte une restriction dans les fichiers du jeu, ou si toutes ses sources (vendeurs, quêtes, réputations) appartiennent à la même faction.
- **Race :** les 10 races de Forever et leur faction viennent de l'API officielle, dont les deux races Éolides. Les races autorisées pour chaque objet viennent aussi de l'API.
- **Traits raciaux qui changent la valeur des objets :** Humain (Esprit ×1,1), Nain (+1 % de toucher), Elfe de la nuit (+1 % d'esquive). Forever n'a pas de spécialisation d'arme raciale.
- **Classe :** restrictions de classe des fichiers du jeu, plus les règles d'armure et d'armes.

## Présentation façon armurerie (v1.7)

- **Mannequin :** l'équipement s'affiche comme sur l'armurerie officielle, avec 8 emplacements à gauche, 8 à droite et les armes en bas. La bordure prend la couleur de la qualité, le niveau d'objet s'affiche dans le coin, et deux marques signalent ▲ une amélioration disponible et ✦ un emplacement sans enchantement.
- **Fiche d'objet :** elle s'ouvre au toucher et reprend la présentation officielle : nom à la couleur de la qualité, liaison, emplacement et type, caractéristiques en blanc, autres stats et effets en vert, ensemble avec ses pièces et ses bonus, niveau requis et niveau d'objet. Notre analyse s'ajoute en dessous (score, enchantement conseillé, améliorations). Les flèches « » passent d'un objet à l'autre.

## Version 2.0 : performances et nouvelles fonctions

**Base d'objets intégrée.** L'addon embarque les 6 610 objets équipables disponibles en jeu (`ItemsData.lua`, généré par `tools/gen_items.py` depuis les fichiers du jeu). La v1 comparait seulement aux objets de tes sacs, et disait « déjà le meilleur » dès qu'ils n'avaient rien de mieux.
- **Analyse en deux parties :** « Dans tes sacs », puis « À aller chercher en jeu », avec le meilleur objet de chaque emplacement et sa source (boss et zone, quête, vendeur, réputation, artisanat, JcJ).
- **Filtres :** classe, armure et armes autorisées (mailles et plaques au niveau 40), faction, niveau. Les objets de contenu pas encore ouvert n'apparaissent qu'à leur date.
- **Valeurs des fichiers du jeu :** l'objet porté, l'objet en sac et l'objet à aller chercher sont comptés avec les mêmes chiffres. Les objets à suffixe aléatoire (« … du singe ») gardent les stats du client.

**Nouvelles fonctions**
- **Sacs :** flèche verte sur les améliorations.
- **Fiche du personnage :** niveau d'objet sur chaque emplacement, repère rouge « E » sur les emplacements sans enchantement, niveau d'objet moyen.
- **Quêtes :** quand une quête propose plusieurs récompenses, la meilleure est marquée d'une flèche et annoncée un instant à l'écran. Si aucune n'améliore ton équipement, c'est la plus chère à revendre qui est indiquée.
- **Butin :** alerte (avec son) quand tu ramasses une amélioration. En option, l'addon équipe tout seul les améliorations déjà liées, hors combat.
- **Infobulle :** si l'objet est meilleur dans une autre spé de ta classe, l'infobulle l'indique (« Aussi meilleur en Survie +8 % »), ainsi que la source de l'objet.
- **Objets inutiles :** liste des objets liés qui ne servent à aucune de tes spés.
- **Auto-diagnostic :** les stats que le jeu renvoie mais que l'addon ne connaît pas sont signalées, au lieu de compter pour zéro sans le dire.
- **Panneau d'options :** Échap > Options > AddOns, ou `/wfo options`.

**Inspiré des addons d'équipement de Forever sur CurseForge** (GearSetImprover Forever, Character Gear Optimizer, GearQuest Forever, ForeverGear, Upgrado, LootGoblin) :
- **Bouton sur la minimap :** clic gauche pour la fenêtre, Maj + clic pour les améliorations dans le chat, clic droit pour les options. Il se déplace en le faisant glisser et se cache dans les options.
- **Pastilles sur la fiche du personnage :** « +N % » sur chaque emplacement qui a une amélioration disponible en jeu. Le survol d'un objet porté montre la prochaine amélioration et sa source.
- **Emplacements verrouillés :** l'addon n'y propose et n'y équipe plus rien.
- **Banque :** mémorisée à chaque visite ; ses améliorations apparaissent dans l'analyse.
- **Zone actuelle :** améliorations obtenables là où tu es (zone ou donjon).
- **Jets de dés de groupe :** conseil à l'écran (Besoin si c'est une amélioration, ou spé pour laquelle l'objet est meilleur). L'addon ne lance jamais les dés à ta place.
- **Poids Pawn :** import et export au format Pawn.
- **Gestionnaire d'équipement :** enregistrement du set actuel. Les objets de tes sets ne sont jamais proposés « à vendre ».

**Performances**
- **Calculs mis en cache :** stats des objets, scores, comparaisons, spé détectée, équipement porté, objets utilisables. Chaque cache n'est recalculé que par l'événement qui le concerne : équipement, sacs, niveau, talents ou poids.
- **Événements regroupés :** une seule mise à jour toutes les 0,2 s au maximum.
- **Mesures** (banc de test hors jeu, Lua 5.4) :
  - infobulle : 0,0004 ms par affichage ;
  - flèches des sacs : 0,014 ms par mise à jour ;
  - analyse complète avec la base de 6 610 objets : 34 ms la première fois, puis 0,14 ms tant que rien ne change.

## Réglages : les petites aides du jeu

La roue à droite du menu (ou `/wfo confort`) ouvre les réglages : un sujet à gauche, ses options à droite, une recherche, et « Réglages de départ » quand quelque chose a changé. Une option qui dépend d'une autre ne s'affiche qu'avec elle.
- **Butin et marchands :** vente du gris, réparation, réapprovisionnement, butin plus rapide, sacs pleins, objets de quête oubliés.
- **Compteur de farm :** l'or de ton butin et les po par heure (pièces, prix de l'hôtel des ventes ; l'équipement gris, blanc ou vert au prix du marchand). Il s'allume et se coupe d'un bouton posé sur ta barre d'action, ou avec `/wfo farm`.
- **Quêtes :** prendre et rendre sans clic superflu, expérience des quêtes terminées, récompense la plus chère, partage en donjon, repères sur les barres de nom, bouton de l'objet à utiliser. L'infobulle d'un monstre dit ce qu'il peut donner pour tes quêtes, ta progression et sa chance.
- **Flèche :** vers la quête que tu suis ou ton repère sur la carte, avec la distance et le temps qui reste. Si c'est plus rapide, elle passe par les vols que tu connais, les bateaux et les zeppelins. À pied, elle suit le relief du jeu et contourne montagnes et ravins.
- **Tournée de quêtes :** sans rien de choisi, la flèche te mène de quête en quête dans ta zone, dans l'ordre le plus court pour prendre, faire et rendre ; la carte montre les étapes numérotées et le chemin. Clic droit sur la flèche : passer une étape. Les quêtes qui valent le détour passent en premier, celles qui ne rapportent presque rien sont laissées de côté (réglable).
- **Ce que rapporte chaque quête :** sur la carte, chez les PNJ et dans la tournée, l'expérience pour ton niveau, l'argent (retenu dès que le jeu le montre), les réputations et la récompense qui t'améliore. Une étoile sur celles qui valent le détour (objet qui t'améliore, réputation qui te rapproche d'un objet de l'intendant, beaucoup d'expérience) ; « peu utile » sur celles qui ne rapportent presque rien et n'ouvrent aucune suite.
- **Page JcJ :** ton insigne et ta progression, l'échelle des 14 rangs, ce que débloque chaque rang et les pièces JcJ qui t'amélioreraient. Le champ de bataille de l'appel aux armes est affiché en haut, avec les jours qui restent.
- **Classement JcJ de la guilde :** podium, course aux rangs, trophées de la semaine, ta place et le rival à rattraper.
- **Sorts et recettes à apprendre :** maintenant, bientôt, plus tard, bloqués (talent ou rang manquant), appris par une quête de classe, déjà appris avec leur prix ; techniques de familier et grimoires du démoniste ; prix avec la réduction de réputation et de grade JcJ ; clic droit pour ignorer un sort ou une recette (hors du prix, des rappels et de « Tout apprendre ») ; recettes de l'autre camp sur demande, donneur des quêtes de recette, sources des recettes favorites sur la carte.
- **Icônes des sacs :** niveau d'objet sur les armes et armures, camelote en noir et blanc, en rouge ce que tu ne peux pas utiliser, objets assombris quand le PNJ ouvert n'en veut pas, objets identiques qui clignotent avec Alt, tri du jeu à l'ouverture (coupé au départ). Tes ventes en cours à l'hôtel des ventes comptent dans les quantités des infobulles.
- **Sacs, banque et recherche :** cadre bleu sur les objets de tes ensembles, « LqE » sur ce qui n'est pas encore lié, mêmes repères dans la banque ; sacs et banque de chacun de tes personnages ; recherche par nom, type, phrase de l'infobulle, qualité, liaison, niveau (« >50 », « 50-60 ») avec « & », « | » et « ! » ; courrier et monnaies de tes personnages dans les infobulles (option : seulement avec Maj, autre camp, ordre alphabétique) ; à la banque, au courrier ou chez un marchand, les objets cherchés déplacés d'un clic ; un personnage s'oublie d'un clic droit.
- **Hôtel des ventes :** une question avant de mettre en vente sous le prix du marchand ou bien sous le prix habituel.
- **Coûts et bénéfices :** plusieurs fabrications par recette (sélection et liste de courses), marge en %, compétence demandée (en rouge au-dessus de la tienne), spécialisation exigée, recharge de la recette (transmutation comprise), fourchette de compétence chiffrée, âge des prix et fiche de la recette en un clic.
- **Calculateur de faveurs :** objectif libre, prix qui montent avec la quantité achetée, case « Sans mes caisses », ce qui vient de tes sacs, âge des prix et toutes les caisses comparées (nombre et total) ; guide « Comment ça marche » (étapes et paliers). Recettes de faveur : connues marquées, rangées par emplacement, recherche par nom.
- **Acheter une amélioration :** hôtel des ventes ouvert, un clic sur une amélioration ou un souhait la prépare dans l'onglet FORGEVER ; tu cliques sur « Acheter », puis tu confirmes. Objets « … de l'aigle » proposés, fourchette de niveau, plusieurs emplacements, prix maximum libre, tri par colonne ; tes propres enchères ne comptent plus dans le prix le plus bas.
- **Objets marqués :** Alt + clic droit sur un objet de tes sacs : à vendre, puis à garder. Un objet à garder n'est jamais vendu, ni proposé à la vente ou à jeter.
- **Répondre à ta place (coupé au départ) :** invocations, résurrections, esprit libéré en champ de bataille, invitations de guilde refusées.
- **Carte et voyages :** quêtes, donjons, maîtres de vol, quais, livres et passages sur la carte du monde, zones pas encore explorées, niveaux conseillés, temps de vol.
- **Cadres et infobulles :** flèches sur les améliorations, bonus courts, désenchantement, recettes, infobulle à la souris, couleurs de classe, fenêtres du jeu à déplacer et à agrandir.
- **Discussion et groupe :** invitations par mot-clé, duels refusés, copier la discussion, remercier ceux qui te renforcent.
- **Minicarte :** boutons des autres addons rangés dans une barre, minicarte carrée.
- **Outils :** barre d'infos, rappel de buffs, rangs de sorts dépassés (à la connexion, au niveau gagné et chez le maître ; barres, manette et clics sur les cadres), jeux entre membres de la guilde (`/wfo jeux`).
- **Alertes et suivis :** techniques de familier, temps de recharge de tous tes personnages, temps et gains de chaque donjon avec historique.

FORGEVER fait tout lui-même et ne s'efface devant aucun autre addon d'aide : tu peux n'en garder qu'un. Tes réglages de OneForAll sont repris une fois. Aucune aide n'agit sur une fonction protégée du jeu ni pendant un combat à ta place.

## Donjons, raids et ensembles

- **Quêtes d'un donjon :** Donjons › un donjon › Quêtes. Celles à prendre avant d'entrer, la plus proche d'abord, avec le donneur et sa place sur la carte, puis celles à prendre sur place, celles de ton journal et celles qui s'ouvrent plus tard. « Me guider » passe seul à la suivante, et pose un repère sur l'objectif d'une étape en cours ; « Objectif » fait de même pour une quête de ton journal. Une petite fenêtre à l'écran peut suivre la préparation (Réglages › Donjons). « Tout remettre » rend les quêtes enlevées de la liste.
- **Raids de la semaine :** raids déjà faits ou encore libres pour chacun de tes personnages de niveau 60, et entrées de la dernière heure. La guilde voit qui est libre.
- **Recherche :** un seul champ en haut de la fenêtre pour les pages, les boss, les objets, les recettes et les réglages,
  mais aussi les livres de bibliothèque, les familiers, les talents, les maîtres, les maîtres de vol, les bateaux et
  zeppelins, et les quêtes de classe (un clic ouvre la bonne page ou pose un repère).
- **Ensembles par spécialisation :** page Équipement ou `/wfo ensemble`. Un clic remet l'équipement de la spé, proposé aussi quand tu en changes.
- **Jamais vendu :** un objet dont une de tes quêtes a besoin, ou une pièce d'un de tes ensembles.

## Version 2.1 : guide quêtes, donjons, butin, métiers, réputation, progression

`/wfo guide`, le bouton « Guide » de la fenêtre ou Ctrl + clic sur le bouton de la minimap ouvrent le guide. Ses onglets :
- **Progression :** score porté comparé au meilleur possible en jeu (en %), emplacements déjà au maximum, prochains objectifs toutes sources confondues, historique de l'iLvl et du score (une ligne par jour, 60 jours).
- **Donjons :** améliorations par donjon, puis boss par boss.
- **Raids :** idem, plus le contenu annoncé avec sa date d'ouverture.
- **Quêtes :** quêtes qui donnent une amélioration.
- **Réputations :** ton niveau et ta progression dans chaque faction (ex. honoré 3 500 / 12 000), avec « disponible » ou « il te faut exalté ».
- **Page Métiers :** toutes les recettes du jeu par métier, avec leur effet, leurs composants, où les apprendre et qui les connaît dans la guilde ; favoris, liste de courses qui additionne les composants de plusieurs fabrications (à envoyer ou copier) et suivi à l'écran de ce qu'il manque.
- **Métiers (améliorations) :** objets fabriqués qui t'améliorent. Tes métiers apparaissent d'abord, avec ton niveau, et chaque objet indique « recette connue » ou « recette à apprendre ».
- **Autres :** vendeurs, JcJ, butin en monde extérieur.

Dans le jeu :
- **Infobulle des PNJ et des boss :** leur butin qui t'améliore.
- **En entrant dans un donjon :** sa fenêtre montre les boss qui ont une amélioration pour toi (aussi avec `/wfo donjon`).
- **Quête proposée :** si une récompense, au choix ou fixe, t'améliore, l'addon le dit avant même que tu acceptes.

Les objets sans aucune source dans les fichiers du jeu ne sont plus proposés, car ils ne sont pas réellement obtenables. Les bijoux ne sont jamais classés « à vendre ».

## Limites connues

- Les procs de dégâts et les bonus d'ensemble à effet ne sont pas chiffrés.
- Si une stat d'objet n'est pas reconnue, `/wfo stats` l'affiche en orange. Signale-la pour qu'on l'ajoute dans `Data.lua`.
- Si `/wfo verif` signale des fonctions du jeu absentes, une partie de l'addon peut rester vide : signale la liste affichée sur la page CurseForge de l'addon.

## Nouveautés v3.0
- **Fenêtre principale** (bouton de la minimap ou `/wfo`) : menu en haut sur une rangée, une entrée par sujet, la roue des réglages à droite. Un titre avec une flèche mène aux autres pages du même sujet (Améliorations : liste de souhaits, objets à venir, tous les objets). Thèmes sombre / doré, couleur de classe, taille réglable.
- **Hôtel des ventes** : onglet FORGEVER sous la fenêtre de l'HV (vendre, acheter, bonnes affaires, mes enchères, mes achats) et page `/wfo hv` (améliorations en vente avec prix et gain). Bouton « Lire les prix » : met à jour tous les prix, trouve les bonnes affaires et les fabrications qui rapportent (prix de vente, moins la commission de 5 %, le dépôt et les composants). « Tout acheter » enchaîne les achats moins chers que chez le marchand. Le jeu demande un clic par achat.
- **Transmogrification** : les sets d'objets de Forever de tous les types d'armure que ta classe peut porter (base de l'addon : la garde-robe du jeu ne montre que ce que tu as déjà collecté), et les ensembles sans set officiel dont les pièces portent le même nom (« Armure / Bottes / Gants corrompus en cuir »…), essayés sur ton personnage en 3D, même ceux que tu n'as pas encore, seuls ou par-dessus ton équipement, avec les apparences déjà collectées et, pour chaque pièce, si tu portes le bon matériau à son emplacement (on ne transmogrifie que tissu sur tissu, cuir sur cuir, mailles sur mailles, plaques sur plaques), et comment obtenir chaque set et chaque pièce (donjon et boss, quête, vendeur, artisanat, réputation). Du gris à l'épique : les pièces grises, blanches et vertes de bas niveau viennent des fichiers du jeu (apparences collectables, wago.tools) et de QuestieDB Forever (GPL-3) pour leurs vendeurs et leurs quêtes. Recherche par nom, lieu, métier ou qualité.
- **Équipement** : emplacement par emplacement, enchantement manquant ou meilleur enchantement pour ta spé, et meilleure amélioration (clic = toutes les améliorations de cet emplacement).
- **Améliorations** filtrées par source : sacs, donjons, raids, quêtes, réputation, métiers, vendeurs, JcJ, HV.
- **Liste de souhaits** (clic droit sur un objet) avec alerte au butin ; **Personnages** : résumé de tous tes personnages.
- **Marchand** (options, désactivées par défaut) : vente des objets gris, réparation automatique.

## Nouveautés v3.1 — Espace guilde
- `/wfo guilde` (ou page Guilde de la fenêtre). Menu : Accueil, Membres, Aperçu, Carte, Raids (sorties, disponibilités et accès, depuis le titre de la page), Équipement, JcJ, Effort, Recettes, Artisans, Courses, Banque. « Ma fiche » s'ouvre par l'insigne, en haut à gauche.
- Synchronisation par le canal d'addon de la guilde (chaque membre doit avoir l'addon). Un joueur ne publie que ses propres personnages ; seuls les officiers (rang réglable) créent ou annulent les sorties.
- Accès détectés automatiquement (données de WoW classique, à confirmer dans Forever) : clés BRD, Hache-tripes, Stratholme, Scholomance, UBRS ; Cœur du Magma, Onyxia, Aile noire, Naxxramas.

## Nouveautés v3.3 — Nouvelle fenêtre
- **Présentation :** bannière étoilée, navigation par sections avec compteurs (améliorations, sacs, souhaits, HV), onglets soulignés, pied de fenêtre avec les actions courantes. Thèmes Nuit étoilée, Taverne, Émeraude et Graphite (bouton « Thème » en haut), couleur de classe en option, taille réglable (− / +).
- **Recherche dans l'en-tête :** objets du jeu depuis n'importe quelle page, réglages sur la page Réglages, recettes sur l'onglet Métiers de la guilde ; sans tenir compte des accents ni des majuscules.
- **Panneau de détail :** clic sur une amélioration, un résultat de recherche, une offre de l'HV ou un souhait : source, gain, prix, objet porté, et boutons « liste de souhaits » et « lien dans le chat ».
- **Équipement façon armurerie :** ton personnage en 3D (glisse pour le tourner), ses emplacements autour avec niveau d'objet, gain possible et point rouge si l'enchantement manque ; clic sur un emplacement pour son détail.
- **Réglages :** interrupteurs classés par sections.
- **Noms d'objets :** en attendant la réponse du serveur, le nom anglais de la base s'affiche au lieu de « Objet 12345 ».
- **Première installation de cette version :** relance complètement le jeu (pas seulement `/reload`), pour qu'il charge les nouvelles textures et la police.

**Crédits graphiques :** textures dessinées par `tools/art/make_art.mjs` (`node tools/art/make_art.mjs` les régénère) ; police [Inter](https://github.com/rsms/inter) (SIL Open Font License 1.1, voir `FORGEVER/Media/Fonts/OFL.txt`).

## Nouveautés v3.5 — Harmonisations étape par étape
- **Page « Harmonisations »** (`/wfo harmo`) : Cœur du Magma, Onyxia (chaîne Alliance ou Horde selon ta faction), Aile noire, Naxxramas et les clés de donjon (Pic Rochenoire supérieur, Profondeurs de Rochenoire, Scholomance, Stratholme, Hache-tripes). Pour chaque chaîne : étapes faites, quête en cours dans ton journal, étape suivante et sa zone. Clic pour déplier, clic droit pour corriger à la main.
- **Guilde → Accès** : qui a l'accès, qui est en cours (« 9/14 étapes ») et qui n'a pas commencé. Les membres en 3.5 partagent leur nombre d'étapes faites ; les versions précédentes restent compatibles (accès fait ou non).
- **D'où viennent les étapes** : l'ordre des chaînes est celui de WoW classique ; chaque numéro de quête, son titre officiel et sa zone ont été vérifiés dans l'API Blizzard de WoW Forever. Alliance et Horde sont séparées quand les quêtes diffèrent (Onyxia ; Scholomance, d'après la réputation gagnée et le texte officiel de chaque quête). Rien n'est repris de l'addon Attune (pas de licence libre).
- **Guilde façon armurerie** : onglet « Vue d'ensemble » (membres, en ligne, avec l'addon ; répartition par classe, niveau et rang, comme l'armurerie officielle) pour toute la liste de guilde du jeu ; onglet « Membres » avec filtre et tri ; fiche de chaque membre qui a l'addon : équipement et enchantements, métiers, JcJ (victoires honorables, rang), harmonisations, autres personnages. L'API publique de Blizzard ne donne pas encore les guildes ni les personnages de WoW Forever : ces données viennent du jeu, partagées par l'addon.

## Publication sur CurseForge (mises à jour automatiques)
Projet CurseForge : **FORGEVER**. Le dépôt contient `.pkgmeta` et `.github/workflows/release.yml` (BigWigsMods/packager). Le Project ID (1856932) est déjà dans les trois `.toc`. Mise en place restante :
3. Crée un jeton API sur CurseForge (https://legacy.curseforge.com/account/api-tokens) et enregistre-le dans GitHub → Settings → Secrets and variables → Actions sous le nom `CF_API_KEY`.
4. Publication automatique : une fois la variable de dépôt `CF_PUBLISH` réglée sur `true` (Settings → Secrets and variables → Actions → Variables), changer `## Version` dans les **trois** `.toc` (la publication est refusée s'ils diffèrent) sur `main` crée l'étiquette `vX.Y.Z`, construit le zip et l'envoie sur CurseForge et en release GitHub. Sans cette variable, rien n'est publié (verrou tant que CurseForge n'a pas validé le projet).

**Tant que CurseForge n'a pas validé le projet, aucune nouvelle version n'est publiée** (le numéro de version ne change pas ; les changements vont seulement sur le PC de test).

**Règle de publication :** les changements sont d'abord installés et testés sur le PC (pas de publication). Ils sont regroupés en une version au plus une fois par jour, avec son entrée dans `CHANGELOG.md`. Seule une correction urgente (addon cassé) part immédiatement.

## Licence
GNU GPL version 3 ou ultérieure (depuis la version 3.8.0 ; MIT auparavant). Détail des sources et licences de tiers : `FORGEVER/NOTICE.md`.

## Crédits
Liste complète et licences : `FORGEVER/NOTICE.md` (dont OneForAll - Forever pour les réputations et le contrôle des recettes de métier, wago.tools pour les tables du client, ForeverDB pour les builds et les arbres de talents, QuestieDB pour les maîtres de métier, les noms de PNJ et les quêtes).
- Sorts du maître de classe (TrainerData.lua) : addon « What's Training? » (Sveng), version WoW Forever, licence MIT, Copyright (c) 2019. Régénérer avec `python3 tools/gen_trainer.py <WhatsTraining/Classes/Camelot>`.
- Sorts de quête, grimoires, rangs remplacés et factions des maîtres (TrainerExtraData.lua), donneurs des quêtes de recette (RecipeQuestGiversData.lua) : « What's Training? » v12, licence MIT. Régénérer avec `lua tools/gen_trainer_extra.lua <WhatsTraining/Classes/Camelot>` et `lua tools/gen_recipe_quest_givers.lua <WhatsTraining_RecipeSources/Camelot>`.
- Objets, ensembles et enchantements : WoWSims Forever (licence MIT), fichiers du jeu. Enchantements absents des serveurs et lien avec leur recette : Wowhead Forever, recoupé avec Crafter's Journal (`python3 tools/check_enchants.py`, à relancer après une mise à jour du jeu).
- Butin des raids ouverts le 10/12/2026 (Sommet d'Hyjal, Les profondeurs des Saisons, Repaire d'Onyxia) : Wowhead Forever, complété par Method (boss et monstres, relevé du 11/12/2026) ; numéros des combats : BigWigs_Forever (voir `tools/raids/loot.json`).
- Classement d'avant raid des 28 spés : listes de WoWSims Forever, Icy Veins, Wowhead, Method et Overgear (relevé du 11/12/2026, voir `tools/bis_sources/`).
- Noms français, conditions et prix : API officielle Blizzard (namespace WoW Forever).
- Harmonisations : numéros, titres et zones des quêtes vérifiés dans l'API officielle Blizzard (namespace WoW Forever) ; ordre des chaînes de WoW classique.
