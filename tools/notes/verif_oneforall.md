# OneForAll 6.14.0 comparé à FORGEVER — vérification du 12/12/2026

Les ~56 000 lignes de code de OneForAll ont été lues en entier, en cinq domaines, puis chaque fonction a été cherchée dans le
code de FORGEVER (78aa01c). Ce document ne garde que ce qui manque ou est incomplet ; tout le reste est présent.

## 1. Avant de supprimer OneForAll : ce qui serait perdu

FORGEVER reprend tes réglages de OneForAll seulement si OneForAll est encore chargé. Aujourd'hui il reprend :
- les réglages du compte ;
- pour chaque personnage, sa liste de réapprovisionnement et sa liste de souhaits.

Il ne reprend pas :
- la liste « À vendre » de chaque personnage ;
- les buffs surveillés ;
- les listes des sacs pleins (« jamais proposer », « ne s'ouvre pas pour ») ;
- les boutons laissés sur la minicarte ;
- les maîtres de vol connus ;
- réparation et vente automatiques ;
- les livres marqués à la main ;
- les ensembles d'équipement nommés ;
- les profils de réglages ;
- l'historique des jeux de guilde.

## 2. Erreurs à corriger (FORGEVER se trompe)

- **Potions de soins décolorées :** le plan de montée envoie chez un maître d'alchimie ordinaire. Seuls deux PNJ l'enseignent.
- **Maîtres qui refusent sous un seuil** (Compagnon 50, Expert 125, Artisan 200) : le guide peut t'envoyer au mauvais maître.
- **Composants lus sur le serveur :** ils ne servent qu'au calcul du coût. Le livre, la fiche et la liste de courses restent
  faux quand Forever change une recette.
- **Transmutation : Légionite** (recette à recharge) : le plan peut encore la choisir.
- **Jeux de guilde :** si l'hôte se déconnecte, la table reste bloquée.
- **Hôtel des ventes, « Pour » :** la liste montre aussi les personnages cachés ou oubliés (à vérifier) et ceux de l'autre camp.
- **Fabriquer :** « Fabriquer N » compte les composants en banque.

## 3. Ce qui manque, par domaine

### Donjons et quêtes
- Boss : niveau, type de créature, description ; boss d'un seul camp.
- Quêtes : statut « manquée » ; quêtes qui demandent un métier ; boutons Carte et Journal pour chaque étape d'une chaîne ;
  « tu reçois aussi » et récompenses des quêtes suivantes.
- Préparation : repère sur l'objectif d'une étape en cours ; petite fenêtre qui suit ; « tout remettre ».
- Historique : jets de butin de la course, gain en % des objets, clic vers le boss.
- Marques : choix des 8 marques (seulement le crâne aujourd'hui).
- Jeton de palier : lien vers les ensembles T1.
- Liste : tri par zone et par nombre de quêtes, vue en liste, état replié gardé, tranches masquées, raids par taille, camp du
  donjon, étiquette « nouveau ».
- Fenêtre du donjon :
  - écart au record en direct ;
  - départ du temps au premier boss ;
  - image de fond, grille, nombre de boss visibles ;
  - taille 60-200 % ;
  - boss sautés ;
  - souhait et quête sur les portraits ;
  - toutes les quêtes du donjon avec un compte x/y.
- Carte : transports de l'autre camp, icônes pâlies sous l'épingle du jeu, ta position en donjon.
- Livres : ensembles repliables, camp, livre surligné après un clic sur la carte.

### Équipement, personnages, talents
- Une flèche sur chaque amélioration des récompenses de quête, dans le journal aussi.
- Étoile et flèche sur la fenêtre de jet de butin.
- Objet de quête : sa chaîne et son donneur sur la carte.
- Harmonisations : repère pour chaque début et rendu, objectif et niveau de chaque étape.
- Alerte de familier : boutons « Cibler » et « Ignorer cette technique » ; lecture de la fenêtre Dressage des bêtes ; zone de
  la bête sur la carte, recherche par nom ou zone, niveau des familiers de l'écurie.
- Ensembles :
  - renommer et choisir une icône ;
  - question et choix à Maj + clic droit ;
  - alerte « va se lier » ;
  - objets possédés par emplacement, marque « tu possèdes mieux ».
- Rangs dépassés : contrôle à la connexion et au passage de niveau ; rapport des rangs bas.
- Démoniste : marchands de grimoires avec repère (les données existent, jamais utilisées).
- Persos : rang des métiers, Zzz, « recharge prête », liste de souhaits d'un autre perso, « planifier comme ce perso ».
- Armurerie : bouton « Afficher » vers le donjon ou le boss, onglets par palier.
- Maître d'une autre classe : armes, quêtes, familiers. Talents : ordre des points sous les arbres, rang suivant.
- Sacs : double flèche quand l'objet améliore les deux spés.

### Métiers, hôtel des ventes, faveur, jeux
- Plan :
  - marge « assez 9 fois sur 10 » ;
  - composants des autres persos ;
  - acheter tout fait ou fabriquer un intermédiaire ;
  - patron déjà dans les sacs compté gratuit ;
  - prix du maître et stock limité appris en jeu ;
  - objectif libre gardé ;
  - marquer n'importe quelle étape faite ;
  - « Tout fabriquer » qui s'arrête à la fin de l'étape.
- Hôtel des ventes :
  - clic sur une amélioration ou un souhait pour l'acheter ;
  - fourchette de niveau ;
  - objets à suffixe (« de l'aigle ») ;
  - plusieurs emplacements, prix maximum libre ;
  - tri par colonne ;
  - tes enchères exclues du prix le plus bas.
- Où trouver un composant : herbes et filons, vraie distance, « Tout afficher », désenchantement, entrée de donjon.
- Liste de courses :
  - arbre des intermédiaires ;
  - case « fabriquer moi-même » ;
  - qui peut le fabriquer ;
  - banque à part ;
  - bouton Fabriquer, y compris pour les intermédiaires.
- Faveur :
  - objectif libre ;
  - prix qui montent avec la quantité ;
  - case « sans mes caisses » ;
  - nombre et total par caisse ;
  - ce qui vient de tes sacs ;
  - âge des prix ;
  - étapes et paliers du guide.
- Bénéfices :
  - plusieurs fabrications par recette ;
  - recharge de transmutation ;
  - marge %, compétence, spécialisation ;
  - fourchette chiffrée ;
  - âge des prix ;
  - accès à la fiche.
- Livre de recettes : % de chance, « (n) » fabricables et spécialisation sur la ligne, filtre « les miennes ou la guilde ».
- Recettes de Faveur : connues marquées, titres par emplacement, recherche. Maîtres : le plus proche de chaque métier.
- Crochetage des voleurs : tuile et guide de montée. Récolte : « tu peux dépecer jusqu'au niveau N ».
- Jeux de guilde :
  - rejoindre une partie en cours ;
  - spectateurs du Morpion ;
  - statut de chaque invité ;
  - qui a les jeux allumés ;
  - fenêtre « à toi de jouer » ;
  - journal de table ;
  - historique complet ;
  - recherche par nom ;
  - position gardée.

### Fenêtre, réglages, barre d'infos, recherche, confort
- Touches pour les talents, les livres et les familiers.
- Profils de réglages nommés par personnage ; envoi à un joueur ; thème, menu et positions dans le texte exporté.
- Barre d'infos :
  - pierre de foyer au clic ;
  - boutons vers les fenêtres du jeu ;
  - ordre par glisser ;
  - spé ;
  - liste de la guilde ;
  - durabilité pièce par pièce ;
  - expéditeurs du courrier ;
  - horloge 12 h ;
  - clic sur l'or ;
  - retirer un perso de l'or ;
  - choix des recharges suivies ;
  - remise à zéro de l'XP par heure.
- Recherche : livres, familiers, talents, maîtres, maîtres de vol, transports, quêtes de classe.
- Dans un donjon, `/wfo` et la touche ouvrent la fiche de ce donjon.
- Nouveautés : anciennes versions et boutons « Ouvrir ». Accueil : assistant de réglages guidé. Rapport de bug.
- Rappel de buffs : par buff, choix du lieu (monde, donjon, raid, JcJ) et de la spé.
- Infobulles : « objet de quête à jeter » ; « Butin de : boss » aussi sans le score.
- Choix des recharges annoncées ; place libre du repère de quête sur les barres de nom.
- Discussion : tailles 10-11, 17, 19, 21-24. Réparation : Maj la suspend, mot si l'or manque.
- Sacs : rouge à 2 places ou moins ; « Maj + Alt + clic droit » pour marquer.
- Minicarte carrée : boutons de zoom au coin ; Maj + clic droit vers la liste de courses ; remise en place de la barre.
- Commandes `/wfo` : liste de courses, partage des quêtes à la main, effacer les erreurs, effacer toutes les marques de livres.
- Version plus récente vue dans le groupe (pas seulement la guilde).

## 4. Laissé de côté exprès
- Carte des donjons avec les boss placés (touche M).
- Lien Ko-fi : la règle de Blizzard interdit les demandes de dons.
- Liens avec Auctionator, TSM et les autres addons ; messages automatiques dans la discussion ; mises et dettes des jeux.
- Couleur du logo (logo définitif) ; outils de test et de développement.
