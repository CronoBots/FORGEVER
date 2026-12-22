# Page CurseForge — à jour pour la 3.11.0

Section « New in 3.11 » / « Nouveau dans la 3.11 » en tête (à remplacer à chaque grosse version), puis le détail par sujet.
Le Discord, et la section « Soutenir » (les dons ne se demandent jamais en jeu : règle de Blizzard). Rien de ce qui n'est pas
encore publié.
À coller :
`python -X utf8 tools/curseforge/to_html.py tools/curseforge/page.md` donne le HTML de la description ; le résumé
va dans General › Summary.

Règles CurseForge (Moderation Policies) : nom en anglais, sans le nom du jeu ni numéro de version ; résumé d'une
phrase, différent de la description ; anglais d'abord, puis les autres langues. Nom « FORGEVER », adresse `forgever`
(avant le 09/12/2026 : « Forever Optimizer », `forever-optimizer`). Dossier `FORGEVER` depuis 3.9.5 (avant : `WowForeverOptimizer`, gardé vide dans le paquet pour reprendre la sauvegarde).
Recherche « forgever » sur CurseForge : la famille « ForeverForge » remonte en premier (noms proches).

## Résumé (Summary, une phrase, 256 caractères au plus)

Know your next upgrade and where to get it: best gear, talents, dungeon maps, battleground helper, sorted bags, professions, auction house and guild tools for WoW Forever, all in one window.

Catégories (22/12/2026) : Class, puis Auction & Economy, Guild, Professions, Bags & Inventory (quatre en plus au maximum).

## Description

<!-- description -->

# FORGEVER

**Character optimization and guild tools for World of Warcraft: Forever, in one window.**

FORGEVER reads your character and shows what to do next: which item is an upgrade and where to get it, which talents to take, what to craft or sell, which dungeons and attunements are left. In a guild, it also builds a shared space with the members who use it: roster, map, crafters, raids and guild bank.

**Join us on [Discord](https://discord.gg/K9qnddkSk6)**: help, ideas and every new version, in English and in your own language.

## New in 3.11

- **A brand new window**: eight tabs on top, the pages of each subject on the left, and your character on the home page.
- **Bags sorted by use**: all your bags in one window, with your own sections, and a whole outfit put on in one click.
- **Battleground helper**: the time before each base is captured, the average rank of both sides, and one click to warn your group.
- **The original achievements**, in your character window, with statistics and tracking.
- **Dungeon maps**: bosses where they stand, their loot in one click.
- **Raid and PvP best gear**, on top of the pre-raid lists, for every spec.
- **Modules**: untick what you don't use, the addon gets lighter.

## At a glance

- **Gear**: an upgrade score in every item tooltip, the 5 best items of each slot for your spec, and where to get them.
- **Talents**: recommended builds for every spec, compared with yours point by point.
- **Auction house and professions**: what to buy, sell or craft, with the profit after the 5% auction cut.
- **Dungeons, attunements and PvP**: each boss and what can still drop for you, quests, weekly raids, attunement steps and rank progress.
- **Quests and travel**: an arrow to your quest, through flights and boats when that is faster.
- **Bags, battlegrounds, achievements**: sorted bags, live help during the match, and the original achievements.
- **Game helpers**: looting, selling, repairs, buff reminders, threat bar, world map… each with its own switch: turn on only what you want.
- **Guild**: members, a map and a 3D preview of who is online, crafters, raids, guild bank.

## Getting started

1. Install it with the CurseForge app, or extract the zip's folders into `Interface\AddOns`.
2. In game, click the minimap button or type `/wfo` (or `/forgever`).
3. On first launch, choose what to load: **All**, **My character** or **Guild only**. Change it any time in **Settings › General**; a part that is off does not run at all. PvP, auction house, guild, quests, achievements, Legacy and pets are modules you can also untick in the game's addon list.
4. The interface follows your game language (English or French). Change it in **Settings › General**.

After each update, a window shows what is new, in your game language (`/wfo notes` opens it again). Buttons you don't use can be hidden in **Settings › Menu**. After an update, quit and restart the game completely when the notes say so (a /reload is not enough).

## My character

### Gear

- Score of every item for your spec in the tooltip, with the gain or loss against what you wear; hit cap taken into account.
- BiS 1 to 5 for each slot, for your spec or another spec of your class, with your worn piece and how far it is from BiS 1.
- Best upgrades available in the game today and where to get them: dungeon, raid, quest, reputation, crafting, vendor, PvP, auction house.
- Equipment page, enchantments (current, best, easier option) with who can apply them, and one-click equipping of your best set, out of combat.
- One gear set per spec, offered when you change spec.
- Three lists to choose from: pre-raid, with raid loot, or PvP. Search every item by slot, stat or resistance.
- In tooltips: the classes and specs that rank the item in their five best, and the Gear Score if you want it.

### Talents

- Talent trees drawn like in the game, with a point plan per character.
- Recommended builds for every spec, compared with your current talents point by point.
- On hover: what each talent does, and why the build takes it or skips it. Spells to learn at your trainer.

### Auction house

- A FORGEVER tab in the game's auction house window, with four screens: sell your bags at a suggested price, buy with shopping lists, good deals, and your own auctions.
- Good deals: after one click on "Read prices", items listed below what any vendor pays, or well below their usual price, with your profit.
- One click, one action: the addon never buys, sells or cancels on its own, and every purchase is confirmed by a second click.
- Prices read by guild members are shared for 7 days; tooltips show the most recent one, with its age.
- Upgrades for sale with their gain, filtered by slot, type and budget.
- Buy all the good deals in a row, recipes worth crafting to resell, your purchases day by day, and filters by level, item level and price.
- Vendor or auction house: every gain is computed after the 5% auction cut.

### Professions

- Every recipe with its effect, its reagents, where to get it and who can make it in your guild; search by name, effect or reagent.
- Shopping list for several crafts, with an on-screen tracker of what you still need.
- Crafting cost of every recipe, profit when you sell the result, and a tip when crafting a reagent yourself is cheaper.
- Recipes still to learn, by source, and crafting cooldowns of your characters and your guild.

### Dungeons, attunements and PvP

- Dungeon and raid journal with illustrated cards: bosses, loot with your gain and drop chance, and 550 dungeon and raid quests: where to pick them up, their status and rewards.
- A dungeon window: one portrait per boss, ticked once defeated, your time, your gold, and what can still drop for you and your group.
- Dungeon maps with the bosses and your own position, what each boss casts, and your best times.
- Raids of the week: done or still open, for each of your characters. Hyjal Summit and the Barrow Deeps included.
- Attunements step by step (Molten Core, Onyxia, Blackwing Lair, Naxxramas, the Ahn'Qiraj scepter, dungeon keys), only for content that is open.
- PvP page: your rank and progress, what each rank unlocks, your best PvP pieces and the call to arms battleground.
- In battlegrounds: capture times under the score, estimated end, average rank of both sides, a one-click warning for your group, and every match on record (wins, honor, length, queue time).

### Bags

- All your bags in one window, sorted by use: gear, consumables, quests, crafting, PvP, junk.
- Your own sections: drag an item in, it stays there.
- Put on a whole outfit in one click, out of combat.

### Achievements and Legacy

- The original achievements in your character window, with statistics, links and on-screen tracking.
- A Legacy guide: the points you can still earn, and how to get them.

### Also included

- **Transmogrification**: try item sets in 3D, from grey to epic, on your character or in another race, with how to get each piece.
- **Game helpers**: faster looting, selling greys, repairs, restocking, buff reminders, info bar, copyable chat, dungeon entrances and flight times on the world map. Each one can be turned off.
- **Quests and travel**: an arrow to your quest, the next flight stop, and what monsters drop for your quests.
- **Farm counter**: your gold per hour, from a button on your action bar. A hungry pet gets a meal offered from your bags.
- **Bags and bank** of all your characters; each bank can be browsed like the guild bank, with its deposits and withdrawals. It stays on your computer.
- Upcoming content, and one search at the top of the window for pages, bosses, items, recipes, quests and members.

## Guild

Nothing to set up: the addon detects your guild and exchanges data with the members who use it, through the game's hidden addon channel.

- **Members**: one list with spec, dual spec, alts, gear and professions; the FORGEVER logo marks members who have the addon.
- **Map and 3D preview**: online members on the map of Azeroth in their class color (in a dungeon, at its entrance), and side by side in 3D.
- **Crafters**: every recipe of every member ("who can craft…?"), and the guild's crafting cooldowns that are ready.
- **Raids**: events, sign-ups, classes by role, attunements and each member's availability.
- **Dungeon speed**: the guild's records for each dungeon, with your rank.
- **PvP ranking**: a podium, the race to rank 14 and trophies every week.
- **Guild chat** on the guild's home page, with the officers' channel.
- **Guild bank**: contents and history (deposits, withdrawals), kept up to date by whoever opens the bank.
- **Guild effort**: officers post goals (herbs, reagents, rare patterns…), everyone logs their share.

## Privacy: what is shared

Only with guild members who have the addon, through the game's hidden addon channel. Each item can be turned off in Settings:

- your character sheet: gear, professions, talents, recipes and availability ("Your sheet"; turned off, it is removed from the other members);
- the guild bank contents and history, when you open the bank ("The guild bank");
- the auction house prices you read ("Auction house prices");
- your position on the guild map ("Your position on the map"; turned off, the guild only sees your zone, as in the game's guild list);
- a short technical report if the addon hits an error ("Send errors to the developer").

Your own bags and bank are never sent. Nothing leaves the game: no website, no external service.

## Safety

- Only the official addon API, and no automation of gameplay: auction house searches start only when you click. Gear is equipped when you click, out of combat; an option, off by default, also equips upgrades that are already bound to you.
- Free, readable source code under the GPLv3 license. No ads, and never a request for donations in game.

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
- Help and ideas: on our [Discord](https://discord.gg/K9qnddkSk6) (#help and #ideas), or in the **Comments** tab. The changes of each version are listed in the **Files** tab, in English and French.

## Support FORGEVER

FORGEVER is free, and every feature is for everyone. The best way to help: share it with your guild, and vote for the ideas you want on [Discord](https://discord.gg/K9qnddkSk6).

---

# FORGEVER (français)

**Optimisation du personnage et outils de guilde pour World of Warcraft: Forever, dans une seule fenêtre.**

FORGEVER lit ton personnage et te montre quoi faire ensuite : quel objet est une amélioration et où l'obtenir, quels talents prendre, quoi fabriquer ou vendre, quels donjons et harmonisations il te reste. En guilde, il crée aussi un espace commun avec les membres qui l'utilisent : membres, carte, artisans, raids et banque de guilde.

**Rejoins-nous sur [Discord](https://discord.gg/K9qnddkSk6)** : aide, idées et chaque nouvelle version, en anglais et dans ta langue.

## Nouveau dans la 3.11

- **Une fenêtre toute neuve** : huit onglets en haut, les pages de chaque sujet à gauche, et ton personnage dès l'accueil.
- **Sacs rangés par usage** : tous tes sacs dans une seule fenêtre, avec tes propres rubriques, et toute une tenue mise d'un clic.
- **Aide en champ de bataille** : le temps avant la prise de chaque base, le rang moyen des deux camps, et un clic pour prévenir ton groupe.
- **Les hauts faits d'origine**, dans la fenêtre de ton personnage, avec les statistiques et le suivi.
- **La carte des donjons** : les boss à leur place, leur butin d'un clic.
- **Meilleur équipement de raid et JcJ**, en plus des listes d'avant raid, pour chaque spé.
- **Des modules** : décoche ce qui ne te sert pas, l'addon s'allège d'autant.

## En bref

- **Équipement** : un score d'amélioration dans chaque infobulle, les 5 meilleurs objets de chaque emplacement pour ta spé, et où les obtenir.
- **Talents** : des builds conseillés pour chaque spé, comparés aux tiens point par point.
- **Hôtel des ventes et métiers** : quoi acheter, vendre ou fabriquer, avec le gain après les 5 % de commission.
- **Donjons, harmonisations et JcJ** : chaque boss et ce qui peut encore tomber pour toi, quêtes, raids de la semaine, étapes des harmonisations et progression du rang.
- **Quêtes et voyages** : une flèche vers ta quête, par les vols et les bateaux quand c'est plus rapide.
- **Sacs, champs de bataille, hauts faits** : des sacs bien rangés, une aide pendant la partie, et les hauts faits d'origine.
- **Aides de jeu** : butin, vente, réparation, rappel de buffs, jauge de menace, carte du monde… chacune avec son interrupteur : n'allume que ce que tu veux.
- **Guilde** : membres, carte et aperçu 3D de ceux qui sont en ligne, artisans, raids, banque de guilde.

## Pour commencer

1. Installe-le avec l'application CurseForge, ou extrais les dossiers du zip dans `Interface\AddOns`.
2. En jeu, clique sur le bouton de la minicarte ou tape `/wfo` (ou `/forgever`).
3. Au premier lancement, choisis ce qui se charge : **Tout**, **Mon personnage** ou **Guilde seulement**. Modifiable à tout moment dans **Réglages › Général** ; une partie coupée ne tourne pas du tout. JcJ, hôtel des ventes, guilde, quêtes, hauts faits, héritage et familiers sont des modules que tu peux aussi décocher dans la liste des addons du jeu.
4. L'interface suit la langue de ton jeu (français ou anglais) ; modifiable dans **Réglages › Général**.

Après chaque mise à jour, une fenêtre montre les nouveautés, dans la langue de ton jeu (`/wfo notes` la rouvre). Les boutons dont tu ne te sers pas se masquent dans **Réglages › Menu**. Après une mise à jour, quitte et relance complètement le jeu quand les notes le demandent (un /reload ne suffit pas).

## Mon personnage

### Équipement

- Score de chaque objet pour ta spé dans l'infobulle, avec le gain ou la perte par rapport à ce que tu portes ; plafond de toucher compris.
- BiS 1 à 5 de chaque emplacement, pour ta spé ou une autre spé de ta classe, avec ta pièce portée et son écart avec le BiS 1.
- Meilleures améliorations disponibles aujourd'hui en jeu, et où les obtenir : donjon, raid, quête, réputation, artisanat, marchand, JcJ, hôtel des ventes.
- Page d'équipement, enchantements (actuel, meilleur, option plus simple) avec qui peut les poser, et ton meilleur set équipé en un clic, hors combat.
- Un équipement par spé, proposé quand tu changes de spé.
- Trois listes au choix : avant raid, avec le butin de raid, ou JcJ. Tous les objets se cherchent par emplacement, caractéristique ou résistance.
- Dans les infobulles : les classes et les spés pour qui l'objet est dans les cinq meilleurs, et le Gear Score si tu le veux.

### Talents

- Arbres dessinés comme dans le jeu, avec un plan de points par personnage.
- Builds conseillés pour chaque spé, comparés à tes talents point par point.
- Au survol : à quoi sert chaque talent, et pourquoi le build le prend ou non. Sorts à apprendre chez ton maître.

### Hôtel des ventes

- Un onglet FORGEVER dans la fenêtre de l'hôtel des ventes du jeu, avec quatre écrans : vendre tes sacs au prix conseillé, acheter avec tes listes, les bonnes affaires, et tes enchères.
- Bonnes affaires : après un clic sur « Lire les prix », les objets vendus moins cher que ce qu'en donne un marchand, ou bien en dessous de leur prix habituel, avec ton gain.
- Un clic, une action : l'addon n'achète, ne vend et n'annule jamais rien tout seul, et chaque achat se confirme d'un second clic.
- Les prix lus par les membres de la guilde sont partagés pendant 7 jours ; l'infobulle montre le plus récent, avec son âge.
- Les améliorations en vente avec leur gain, filtrées par emplacement, type et budget.
- Toutes les bonnes affaires achetées à la suite, les recettes rentables à fabriquer pour revendre, tes achats jour par jour, et des filtres par niveau, niveau d'objet et prix.
- Marchand ou hôtel des ventes : chaque gain est calculé après les 5 % de commission.

### Métiers

- Chaque recette avec son effet, ses composants, où l'obtenir et qui sait la faire dans ta guilde ; recherche par nom, effet ou composant.
- Liste de courses pour plusieurs fabrications, avec un suivi à l'écran de ce qui te manque.
- Coût de fabrication de chaque recette, marge à la revente, et un conseil quand fabriquer un composant toi-même revient moins cher.
- Recettes encore à apprendre, par source, et temps de recharge de tes personnages et de ta guilde.

### Donjons, harmonisations et JcJ

- Journal des donjons et raids en cartes illustrées : boss, butin avec ton gain et ses chances de tomber, et 550 quêtes de donjon et de raid : où les prendre, leur état et leurs récompenses.
- Une fenêtre du donjon : un portrait par boss, coché une fois vaincu, ton temps, ton or, et ce qui peut encore tomber pour toi et pour ton groupe.
- La carte des donjons avec les boss et ta position, les sorts de chaque boss, et tes meilleurs temps.
- Raids de la semaine : faits ou encore libres, pour chacun de tes personnages. Sommet d'Hyjal et Profondeurs des Saisons compris.
- Harmonisations étape par étape (Cœur du Magma, Onyxia, Repaire de l'Aile noire, Naxxramas, le sceptre d'Ahn'Qiraj, clés de donjon), seulement pour le contenu ouvert.
- Page JcJ : ton rang et ta progression, ce que chaque rang débloque, tes meilleures pièces JcJ et le champ de bataille de l'appel aux armes.
- En champ de bataille : les temps de prise sous le score, la fin estimée, le rang moyen des deux camps, un clic pour prévenir ton groupe, et chaque partie notée (victoires, honneur, durée, attente).

### Sacs

- Tous tes sacs dans une seule fenêtre, rangés par usage : équipement, consommables, quêtes, artisanat, JcJ, camelote.
- Tes propres rubriques : glisse un objet dedans, il y reste.
- Toute une tenue mise d'un clic, hors combat.

### Hauts faits et héritage

- Les hauts faits d'origine dans la fenêtre de ton personnage, avec les statistiques, les liens et le suivi à l'écran.
- Un guide de l'héritage : les points qui te restent à gagner, et comment les obtenir.

### Et aussi

- **Transmogrification** : essaie les sets en 3D, du gris à l'épique, sur ton personnage ou dans une autre race, avec comment obtenir chaque pièce.
- **Aides de jeu** : butin plus rapide, vente des objets gris, réparation, réapprovisionnement, rappel de buffs, barre d'infos, discussion à copier, entrées des donjons et temps de vol sur la carte du monde. Chacune se coupe.
- **Quêtes et voyages** : une flèche vers ta quête, le prochain arrêt en vol, et ce que les monstres laissent pour tes quêtes.
- **Compteur de farm** : ton or par heure, d'un bouton sur ta barre d'action. Un familier affamé se voit proposer un plat de tes sacs.
- **Sacs et banque** de tous tes personnages ; chaque banque se consulte comme la banque de guilde, avec ses dépôts et retraits. Elle reste sur ton ordinateur.
- Contenu à venir, et une seule recherche en haut de la fenêtre pour les pages, les boss, les objets, les recettes, les quêtes et les membres.

## Guilde

Rien à régler : l'addon détecte ta guilde et échange avec les membres qui l'utilisent, par le canal caché des addons du jeu.

- **Membres** : une seule liste avec spé, double spé, rerolls, équipement et métiers ; le logo FORGEVER signale les membres qui ont l'addon.
- **Carte et aperçu 3D** : les membres en ligne sur la carte d'Azeroth, à la couleur de leur classe (en donjon, à son entrée), et côte à côte en 3D.
- **Artisans** : toutes les recettes de tous les membres (« qui sait fabriquer… ? »), et les temps de recharge prêts dans la guilde.
- **Raids** : sorties, inscriptions, classes par rôle, harmonisations et disponibilités de chacun.
- **Vitesse des donjons** : les records de la guilde donjon par donjon, avec ta place.
- **Classement JcJ** : un podium, la course au rang 14 et des trophées chaque semaine.
- **Discussion de guilde** sur la page d'accueil de la guilde, avec le canal des officiers.
- **Banque de guilde** : contenu et historique (dépôts, retraits), tenus à jour par celui qui ouvre la banque.
- **Effort de guilde** : les officiers fixent des objectifs (herbes, composants, patrons rares…), chacun note sa part.

## Confidentialité : ce qui est partagé

Seulement avec les membres de ta guilde qui ont l'addon, par le canal caché des addons du jeu. Chaque partage se coupe dans les Réglages :

- ta fiche : équipement, métiers, talents, recettes et disponibilités (« Ta fiche » ; coupée, elle est retirée chez les autres membres) ;
- le contenu et l'historique de la banque de guilde, quand tu l'ouvres (« La banque de guilde ») ;
- les prix que tu lis à l'hôtel des ventes (« Les prix de l'hôtel des ventes ») ;
- ta position sur la carte de la guilde (« Ta position sur la carte » ; coupée, la guilde ne voit que ta zone, comme dans la liste de guilde du jeu) ;
- un court rapport technique si l'addon rencontre une erreur (« Envoyer les erreurs au développeur »).

Le contenu de tes sacs et de ta banque n'est jamais partagé. Rien ne sort du jeu : aucun site, aucun service extérieur.

## Sécurité

- Uniquement l'API officielle des addons, aucune automatisation du jeu : une recherche à l'hôtel des ventes ne se lance que quand tu cliques. Un objet s'équipe d'un clic de ta part, hors combat ; une option, coupée au départ, équipe aussi les améliorations déjà liées à toi.
- Gratuit, code source lisible sous licence GPLv3. Sans publicité, et jamais de demande de dons en jeu.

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
- Aide et idées : sur notre [Discord](https://discord.gg/K9qnddkSk6) (#help et #ideas), ou dans l'onglet **Comments**. Les nouveautés de chaque version sont dans l'onglet **Files**, en anglais et en français.

## Soutenir FORGEVER

FORGEVER est gratuit, et chaque fonction est pour tout le monde. Le meilleur moyen d'aider : le faire connaître à ta guilde, et voter pour les idées que tu veux sur [Discord](https://discord.gg/K9qnddkSk6).
