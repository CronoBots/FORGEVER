# Page CurseForge — à mettre en ligne le jour de la 3.9.5

Même présentation que la page en ligne (page-3.9.4.md), avec les nouveautés de la 3.9.5 : carte et vitrine 3D de la
guilde, BiS 1 à 5, banque avec historique, essai des sets sur une autre race, Réglages › Modules, prix de l'hôtel des
ventes partagés, chaque partage désactivable, `/forgever`. À coller **le jour où la 3.9.5 est publiée** :
`python -X utf8 tools/curseforge/to_html.py tools/curseforge/page.md` donne le HTML de la description ; le résumé
va dans General › Summary.

Règles CurseForge (Moderation Policies) : nom en anglais, sans le nom du jeu ni numéro de version ; résumé d'une
phrase, différent de la description ; anglais d'abord, puis les autres langues. Nom « FORGEVER », adresse `forgever`
(avant le 09/12/2026 : « Forever Optimizer », `forever-optimizer`). Dossier `FORGEVER` depuis 3.9.5 (avant : `WowForeverOptimizer`, gardé vide dans le paquet pour reprendre la sauvegarde).
Recherche « forgever » sur CurseForge : la famille « ForeverForge » remonte en premier (noms proches).

## Résumé (Summary, une phrase, 256 caractères au plus)

Character optimizer and guild companion for WoW Forever: gear upgrades, talent builds, dungeons, professions and auction house, plus a shared guild space (roster, map, crafters, raids, guild bank).

## Description

<!-- description -->

# FORGEVER

**Character optimization and guild tools for World of Warcraft: Forever, in one window.**

*Formerly Forever Optimizer.*

FORGEVER reads your character and shows what to do next: which item is an upgrade and where to get it, which talents to take, what to craft or sell, which dungeons and attunements are left. In a guild, it also builds a shared space with the members who use it: roster, map, crafters, raids and guild bank.

## At a glance

- **Gear**: an upgrade score in every item tooltip, the 5 best items of each slot for your spec, and where to get them.
- **Talents**: recommended builds for every spec, compared with yours point by point.
- **Auction house and professions**: what to buy, sell or craft, with the profit after the 5% auction cut.
- **Dungeons, attunements and PvP**: loot, quests, attunement steps and rank progress.
- **Guild**: members, a map and a 3D showcase of who is online, crafters, raids, guild bank.

## Getting started

1. Install it with the CurseForge app, or extract the zip's folders into `Interface\AddOns`.
2. In game, click the minimap button or type `/wfo` (or `/forgever`).
3. On first launch, choose what to load: **All**, **My character** or **Guild only**. Change it any time in **Settings › Modules**; a part that is off does not run at all.
4. The interface follows your game language (English or French). Change it in **Settings › Language**.

After each update, a window shows what is new, in your game language (`/wfo notes` opens it again). Every page and tab you don't use can be hidden in **Settings › Menu pages**. Updating from a version older than 3.9.4: quit and restart the game completely (a /reload is not enough).

## My character

### Gear

- Score of every item for your spec in the tooltip, with the gain or loss against what you wear; hit cap taken into account.
- BiS 1 to 5 for each slot, for your spec or another spec of your class, with your worn piece and how far it is from BiS 1.
- Best upgrades available in the game today and where to get them: dungeon, raid, quest, reputation, crafting, vendor, PvP, auction house.
- Equipment page, enchantments (current, best, easier option) with who can apply them, and one-click equipping of your best set (out of combat; bind-on-equip items are never equipped automatically).

### Talents

- Talent trees drawn like in the game, with a point plan per character.
- Recommended builds for every spec, compared with your current talents point by point.
- On hover: what each talent does, and why the build takes it or skips it. Spells to learn at your trainer.

### Auction house

- A FORGEVER tab in the game's auction house window updates the prices the addon uses; prices read by guild members are shared for 7 days.
- Buy: upgrades for sale with their gain. Sell: what to sell from your bags. Filters by slot and type.
- Vendor or auction house: every gain is computed after the 5% auction cut.

### Professions

- Crafting cost of every recipe, profit when you sell the result, and a tip when crafting a reagent yourself is cheaper.
- Recipes still to learn, by source, and crafting cooldowns of your characters and your guild.

### Dungeons, attunements and PvP

- Dungeon and raid journal with illustrated cards: bosses, loot with your gain, and 550 dungeon and raid quests with their status and rewards.
- Attunements step by step (Molten Core, Onyxia, Blackwing Lair, Naxxramas, dungeon keys), only for content that is open.
- PvP rank read from the game, progress to the next rank, and rewards unlocked, next and locked.

### Also included

- **Transmogrification**: try item sets in 3D on your character or in another race, with how to get each piece.
- **Bags and bank** of all your characters; each bank can be browsed like the guild bank, with its deposits and withdrawals. It stays on your computer.
- Progress page, upcoming content, rare monster alerts, hunter pet.

## Guild

Nothing to set up: the addon detects your guild and exchanges data with the members who use it, through the game's hidden addon channel.

- **Members**: one list with spec, dual spec, alts, gear and professions; the FORGEVER logo marks members who have the addon.
- **Map and 3D showcase**: online members on the map of Azeroth in their class color (in a dungeon, at its entrance), and side by side in 3D.
- **Crafters**: every recipe of every member ("who can craft…?"), and the guild's crafting cooldowns that are ready.
- **Raids**: events, sign-ups, classes by role, attunements and each member's availability.
- **Guild bank**: contents and history (deposits, withdrawals), kept up to date by whoever opens the bank.
- **Guild effort**: officers post goals (herbs, reagents, rare patterns…), everyone logs their share.

## Privacy: what is shared

Only with guild members who have the addon, through the game's hidden addon channel. Each item can be turned off in Settings:

- your character sheet: gear, professions, talents, recipes and availability ("Share your sheet with the guild"; turned off, it is removed from the other members);
- the guild bank contents and history, when you open the bank ("Share the guild bank");
- the auction house prices you read ("Share auction house prices");
- your position on the guild map ("Share your position with the guild"; turned off, the guild only sees your zone, as in the game's guild list);
- a short technical report if the addon hits an error ("Send errors to the developer").

Your own bags and bank are never sent. Nothing leaves the game: no website, no external service.

## Safety

- Only the official addon API, and no automation of gameplay: auction house searches start only when you click, and gear is equipped only when you click, out of combat.
- Free, readable source code under the GPLv3 license. No ads, no donation requests.

## Commands

| Command | What it does |
|---|---|
| `/wfo` or `/forgever` | Open the window |
| `/wfo guild` | Guild space |
| `/wfo ah` | Auction house page |
| `/wfo choose` | Choose what to load |
| `/wfo notes` | What's new in this version |
| `/wfo help` | All commands |

## Compatibility and feedback

- Built for WoW Forever (client 1.60.1), English and French game clients.
- Bugs and suggestions: post them in the **Comments** tab. The changes of each version are listed in the **Files** tab, in English and French.

---

# FORGEVER (français)

**Optimisation du personnage et outils de guilde pour World of Warcraft: Forever, dans une seule fenêtre.**

*Anciennement Forever Optimizer.*

FORGEVER lit ton personnage et te montre quoi faire ensuite : quel objet est une amélioration et où l'obtenir, quels talents prendre, quoi fabriquer ou vendre, quels donjons et harmonisations il te reste. En guilde, il crée aussi un espace commun avec les membres qui l'utilisent : membres, carte, artisans, raids et banque de guilde.

## En bref

- **Équipement** : un score d'amélioration dans chaque infobulle, les 5 meilleurs objets de chaque emplacement pour ta spé, et où les obtenir.
- **Talents** : des builds conseillés pour chaque spé, comparés aux tiens point par point.
- **Hôtel des ventes et métiers** : quoi acheter, vendre ou fabriquer, avec le gain après les 5 % de commission.
- **Donjons, harmonisations et JcJ** : butin, quêtes, étapes des harmonisations et progression du rang.
- **Guilde** : membres, carte et vitrine 3D de ceux qui sont en ligne, artisans, raids, banque de guilde.

## Pour commencer

1. Installe-le avec l'application CurseForge, ou extrais les dossiers du zip dans `Interface\AddOns`.
2. En jeu, clique sur le bouton de la minicarte ou tape `/wfo` (ou `/forgever`).
3. Au premier lancement, choisis ce qui se charge : **Tout**, **Mon personnage** ou **Guilde seulement**. Modifiable à tout moment dans **Réglages › Modules** ; une partie coupée ne tourne pas du tout.
4. L'interface suit la langue de ton jeu (français ou anglais) ; modifiable dans **Réglages › Langue**.

Après chaque mise à jour, une fenêtre montre les nouveautés, dans la langue de ton jeu (`/wfo notes` la rouvre). Chaque page et chaque onglet dont tu ne te sers pas se masque dans **Réglages › Pages du menu**. Mise à jour depuis une version d'avant la 3.9.4 : quitte et relance complètement le jeu (un /reload ne suffit pas).

## Mon personnage

### Équipement

- Score de chaque objet pour ta spé dans l'infobulle, avec le gain ou la perte par rapport à ce que tu portes ; plafond de toucher compris.
- BiS 1 à 5 de chaque emplacement, pour ta spé ou une autre spé de ta classe, avec ta pièce portée et son écart avec le BiS 1.
- Meilleures améliorations disponibles aujourd'hui en jeu, et où les obtenir : donjon, raid, quête, réputation, artisanat, marchand, JcJ, hôtel des ventes.
- Page d'équipement, enchantements (actuel, meilleur, option plus simple) avec qui peut les poser, et ton meilleur set équipé en un clic (hors combat ; jamais les objets liés quand équipés).

### Talents

- Arbres dessinés comme dans le jeu, avec un plan de points par personnage.
- Builds conseillés pour chaque spé, comparés à tes talents point par point.
- Au survol : à quoi sert chaque talent, et pourquoi le build le prend ou non. Sorts à apprendre chez ton maître.

### Hôtel des ventes

- Un onglet FORGEVER dans la fenêtre de l'hôtel des ventes du jeu met à jour les prix utilisés par l'addon ; les prix lus par les membres de la guilde sont partagés pendant 7 jours.
- Acheter : les améliorations en vente avec leur gain. Vendre : quoi vendre dans tes sacs. Filtres par emplacement et par type.
- Marchand ou hôtel des ventes : chaque gain est calculé après les 5 % de commission.

### Métiers

- Coût de fabrication de chaque recette, marge à la revente, et un conseil quand fabriquer un composant toi-même revient moins cher.
- Recettes encore à apprendre, par source, et temps de recharge de tes personnages et de ta guilde.

### Donjons, harmonisations et JcJ

- Journal des donjons et raids en cartes illustrées : boss, butin avec ton gain, et 550 quêtes de donjon et de raid avec leur état et leurs récompenses.
- Harmonisations étape par étape (Cœur du Magma, Onyxia, Repaire de l'Aile noire, Naxxramas, clés de donjon), seulement pour le contenu ouvert.
- Rang JcJ lu dans le jeu, progression vers le rang suivant, et récompenses débloquées, suivantes et verrouillées.

### Et aussi

- **Transmogrification** : essaie les sets en 3D sur ton personnage ou dans une autre race, avec comment obtenir chaque pièce.
- **Sacs et banque** de tous tes personnages ; chaque banque se consulte comme la banque de guilde, avec ses dépôts et retraits. Elle reste sur ton ordinateur.
- Page de progression, contenu à venir, alertes de monstres rares, familier du chasseur.

## Guilde

Rien à régler : l'addon détecte ta guilde et échange avec les membres qui l'utilisent, par le canal caché des addons du jeu.

- **Membres** : une seule liste avec spé, double spé, rerolls, équipement et métiers ; le logo FORGEVER signale les membres qui ont l'addon.
- **Carte et vitrine 3D** : les membres en ligne sur la carte d'Azeroth, à la couleur de leur classe (en donjon, à son entrée), et côte à côte en 3D.
- **Artisans** : toutes les recettes de tous les membres (« qui sait fabriquer… ? »), et les temps de recharge prêts dans la guilde.
- **Raids** : sorties, inscriptions, classes par rôle, harmonisations et disponibilités de chacun.
- **Banque de guilde** : contenu et historique (dépôts, retraits), tenus à jour par celui qui ouvre la banque.
- **Effort de guilde** : les officiers fixent des objectifs (herbes, composants, patrons rares…), chacun note sa part.

## Confidentialité : ce qui est partagé

Seulement avec les membres de ta guilde qui ont l'addon, par le canal caché des addons du jeu. Chaque partage se coupe dans les Réglages :

- ta fiche : équipement, métiers, talents, recettes et disponibilités (« Partager ta fiche avec la guilde » ; coupée, elle est retirée chez les autres membres) ;
- le contenu et l'historique de la banque de guilde, quand tu l'ouvres (« Partager la banque de guilde ») ;
- les prix que tu lis à l'hôtel des ventes (« Partager les prix de l'hôtel des ventes ») ;
- ta position sur la carte de la guilde (« Partager ta position avec la guilde » ; coupée, la guilde ne voit que ta zone, comme dans la liste de guilde du jeu) ;
- un court rapport technique si l'addon rencontre une erreur (« Envoyer les erreurs au développeur »).

Le contenu de tes sacs et de ta banque n'est jamais partagé. Rien ne sort du jeu : aucun site, aucun service extérieur.

## Sécurité

- Uniquement l'API officielle des addons, aucune automatisation du jeu : une recherche à l'hôtel des ventes ne se lance que quand tu cliques, et un objet ne s'équipe que d'un clic de ta part, hors combat.
- Gratuit, code source lisible sous licence GPLv3. Sans publicité, sans demande de dons.

## Commandes

| Commande | Rôle |
|---|---|
| `/wfo` ou `/forgever` | Ouvre la fenêtre |
| `/wfo guilde` | Espace guilde |
| `/wfo hv` | Page de l'hôtel des ventes |
| `/wfo choix` | Choisir ce qui se charge |
| `/wfo notes` | Les nouveautés de cette version |
| `/wfo aide` | Toutes les commandes |

## Compatibilité et contact

- Conçu pour WoW Forever (client 1.60.1), clients du jeu en français et en anglais.
- Bugs et idées : écris-les dans l'onglet **Comments**. Les nouveautés de chaque version sont dans l'onglet **Files**, en anglais et en français.
