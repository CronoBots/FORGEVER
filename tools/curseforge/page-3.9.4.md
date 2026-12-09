# Page CurseForge — en ligne pendant la 3.9.4

Mise en ligne le 09/12/2026 dans l'espace auteur (Description et General › Summary), par `to_html.py` : ne décrit
que ce que contient la 3.9.4 publiée. À remplacer par page.md le jour où la 3.9.5 est publiée.
Notes du fichier 3.9.4 (Files › Edit file › Changelog) : la version anglaise (CHANGELOG.en.md) ajoutée au-dessus
de la française le même jour, sous « FORGEVER 3.9.4 » et « FORGEVER 3.9.4 (français) ».

Règles CurseForge (Moderation Policies) : nom en anglais, sans le nom du jeu ni numéro de version ; résumé d'une
phrase, différent de la description ; anglais d'abord, puis les autres langues. Nom « FORGEVER », adresse `forgever`
(avant le 09/12/2026 : « Forever Optimizer », `forever-optimizer`). Le dossier `WowForeverOptimizer` ne change pas.

## Résumé (Summary, une phrase, 256 caractères au plus)

Character optimizer and guild companion for WoW Forever: gear upgrades, talent builds, dungeons, professions and auction house, plus a shared guild space (roster, crafters, raids, guild bank).

## Description

<!-- description -->

# FORGEVER

**Character optimization and guild tools for World of Warcraft: Forever, in one window.**

*Formerly Forever Optimizer: the new name shows in game from version 3.9.5.*

FORGEVER reads your character and shows what to do next: which item is an upgrade and where to get it, which talents to take, what to craft or sell, which dungeons and attunements are left. In a guild, it also builds a shared space with the members who use it: roster, crafters, raids and guild bank.

## At a glance

- **Gear**: an upgrade score in every item tooltip, and the best upgrades available today with where to get them.
- **Talents**: recommended builds for every spec, compared with yours point by point.
- **Auction house and professions**: what to buy, sell or craft, with the profit after the 5% auction cut.
- **Dungeons, attunements and PvP**: loot, quests, attunement steps and rank progress.
- **Guild**: members, crafters, raids with sign-ups and availability, guild bank.

## Getting started

1. Install it with the CurseForge app, or extract the `WowForeverOptimizer` folder into `Interface\AddOns`.
2. In game, click the minimap button or type `/wfo`.
3. On first launch, choose what to load: **All**, **My character** or **Guild only**. Change it any time with `/wfo choose`.
4. The interface follows your game language (English or French). Change it in **Settings › Language**.

Updating from a version older than 3.9.4: quit and restart the game completely (a /reload is not enough).

## My character

### Gear

- Score of every item for your spec in the tooltip, with the gain or loss against what you wear; hit cap taken into account.
- Best upgrades available in the game today and where to get them: dungeon, raid, quest, reputation, crafting, vendor, PvP, auction house.
- Equipment page with a star on items that are already the best for your spec, and enchantments (current, best, easier option) with who can apply them.
- Bag analysis and one-click equipping of your best set (out of combat; bind-on-equip items are never equipped automatically).

### Talents

- Talent trees drawn like in the game, with a point plan per character.
- Recommended builds for every spec, compared with your current talents point by point.
- On hover: what each talent does, and why the build takes it or skips it.

### Auction house

- A tab in the game's auction house window updates the prices the addon uses.
- Buy: upgrades for sale with their gain. Sell: what to sell from your bags. Filters by slot and type.
- Vendor or auction house: every gain is computed after the 5% auction cut.

### Professions

- Crafting cost of every recipe, profit when you sell the result, and a tip when crafting a reagent yourself is cheaper.
- Recipes still to learn, by source, and crafting cooldowns of your characters and your guild.

### Dungeons, attunements and PvP

- Dungeon and raid journal: bosses, loot with your gain, and 550 dungeon and raid quests with their status and rewards.
- Attunements step by step (Molten Core, Onyxia, Blackwing Lair, Naxxramas, dungeon keys), only for content that is open.
- PvP rank read from the game, progress to the next rank, and rewards unlocked, next and locked.

### Also included

Progress page, upcoming content, rare monster alerts, bags and bank of all your characters, hunter pet, transmogrification sets in 3D.

## Guild

Nothing to set up: the addon detects your guild and exchanges data with the members who use it, through the game's hidden addon channel.

- **Members**: online first, spec and dual spec, main and off spec, gear.
- **Crafters**: every recipe of every member ("who can craft…?").
- **Raids**: events, sign-ups, classes by role, attunements and each member's availability.
- **Guild bank**: its contents, kept up to date by whoever opens it.
- **Guild effort**: officers post goals (herbs, reagents, rare patterns…), everyone logs their share.

## Privacy: what is shared

Only with guild members who have the addon, through the game's hidden addon channel:

- your character sheet: gear, professions, talents and availability;
- the guild bank contents, when you open the bank;
- a short technical report if the addon hits an error (turn it off in Settings: "Send errors to the developer").

Your own bags and bank are never sent. Nothing leaves the game: no website, no external service.

## Safety

- Only the official addon API, and no automation of gameplay: auction house searches start only when you click, and gear is equipped only when you click, out of combat.
- Free, readable source code under the GPLv3 license. No ads, no donation requests.

## Commands

| Command | What it does |
|---|---|
| `/wfo` | Open the window |
| `/wfo guild` | Guild space |
| `/wfo ah` | Auction house page |
| `/wfo choose` | Choose what to load |
| `/wfo help` | All commands |

## Compatibility and feedback

- Built for WoW Forever (client 1.60.1), English and French game clients.
- Bugs and suggestions: post them in the **Comments** tab. The changes of each version are listed in the **Files** tab, in English and French.

---

# FORGEVER (français)

**Optimisation du personnage et outils de guilde pour World of Warcraft: Forever, dans une seule fenêtre.**

*Anciennement Forever Optimizer : le nouveau nom apparaît en jeu à partir de la version 3.9.5.*

FORGEVER lit ton personnage et te montre quoi faire ensuite : quel objet est une amélioration et où l'obtenir, quels talents prendre, quoi fabriquer ou vendre, quels donjons et harmonisations il te reste. En guilde, il crée aussi un espace commun avec les membres qui l'utilisent : membres, artisans, raids et banque de guilde.

## En bref

- **Équipement** : un score d'amélioration dans chaque infobulle, et les meilleures améliorations disponibles aujourd'hui, avec où les obtenir.
- **Talents** : des builds conseillés pour chaque spé, comparés aux tiens point par point.
- **Hôtel des ventes et métiers** : quoi acheter, vendre ou fabriquer, avec le gain après les 5 % de commission.
- **Donjons, harmonisations et JcJ** : butin, quêtes, étapes des harmonisations et progression du rang.
- **Guilde** : membres, artisans, raids avec inscriptions et disponibilités, banque de guilde.

## Pour commencer

1. Installe-le avec l'application CurseForge, ou extrais le dossier `WowForeverOptimizer` dans `Interface\AddOns`.
2. En jeu, clique sur le bouton de la minicarte ou tape `/wfo`.
3. Au premier lancement, choisis ce qui se charge : **Tout**, **Mon personnage** ou **Guilde seulement**. Modifiable à tout moment avec `/wfo choix`.
4. L'interface suit la langue de ton jeu (français ou anglais) ; modifiable dans **Réglages › Langue**.

Mise à jour depuis une version d'avant la 3.9.4 : quitte et relance complètement le jeu (un /reload ne suffit pas).

## Mon personnage

### Équipement

- Score de chaque objet pour ta spé dans l'infobulle, avec le gain ou la perte par rapport à ce que tu portes ; plafond de toucher compris.
- Meilleures améliorations disponibles aujourd'hui en jeu, et où les obtenir : donjon, raid, quête, réputation, artisanat, marchand, JcJ, hôtel des ventes.
- Page d'équipement avec une étoile sur les pièces déjà au meilleur pour ta spé, et enchantements (actuel, meilleur, option plus simple) avec qui peut les poser.
- Analyse des sacs et équipement de ton meilleur set en un clic (hors combat ; jamais les objets liés quand équipés).

### Talents

- Arbres dessinés comme dans le jeu, avec un plan de points par personnage.
- Builds conseillés pour chaque spé, comparés à tes talents point par point.
- Au survol : à quoi sert chaque talent, et pourquoi le build le prend ou non.

### Hôtel des ventes

- Un onglet dans la fenêtre de l'hôtel des ventes du jeu met à jour les prix utilisés par l'addon.
- Acheter : les améliorations en vente avec leur gain. Vendre : quoi vendre dans tes sacs. Filtres par emplacement et par type.
- Marchand ou hôtel des ventes : chaque gain est calculé après les 5 % de commission.

### Métiers

- Coût de fabrication de chaque recette, marge à la revente, et un conseil quand fabriquer un composant toi-même revient moins cher.
- Recettes encore à apprendre, par source, et temps de recharge de tes personnages et de ta guilde.

### Donjons, harmonisations et JcJ

- Journal des donjons et raids : boss, butin avec ton gain, et 550 quêtes de donjon et de raid avec leur état et leurs récompenses.
- Harmonisations étape par étape (Cœur du Magma, Onyxia, Repaire de l'Aile noire, Naxxramas, clés de donjon), seulement pour le contenu ouvert.
- Rang JcJ lu dans le jeu, progression vers le rang suivant, et récompenses débloquées, suivantes et verrouillées.

### Et aussi

Page de progression, contenu à venir, alertes de monstres rares, sacs et banque de tous tes personnages, familier du chasseur, sets de transmogrification en 3D.

## Guilde

Rien à régler : l'addon détecte ta guilde et échange avec les membres qui l'utilisent, par le canal caché des addons du jeu.

- **Membres** : en ligne d'abord, spé et double spé, spé principale et secondaire, équipement.
- **Artisans** : toutes les recettes de tous les membres (« qui sait fabriquer… ? »).
- **Raids** : sorties, inscriptions, classes par rôle, harmonisations et disponibilités de chacun.
- **Banque de guilde** : son contenu, tenu à jour par celui qui l'ouvre.
- **Effort de guilde** : les officiers fixent des objectifs (herbes, composants, patrons rares…), chacun note sa part.

## Confidentialité : ce qui est partagé

Seulement avec les membres de ta guilde qui ont l'addon, par le canal caché des addons du jeu :

- ta fiche : équipement, métiers, talents et disponibilités ;
- le contenu de la banque de guilde, quand tu l'ouvres ;
- un court rapport technique si l'addon rencontre une erreur (désactivable dans les Réglages : « Envoyer les erreurs au développeur »).

Tes sacs et ta banque ne partent jamais. Rien ne sort du jeu : aucun site, aucun service extérieur.

## Sécurité

- Uniquement l'API officielle des addons, aucune automatisation du jeu : les recherches à l'hôtel des ventes ne partent que sur ton clic, et l'équipement ne se fait que sur ton clic, hors combat.
- Gratuit, code source lisible sous licence GPLv3. Sans publicité, sans demande de dons.

## Commandes

| Commande | Rôle |
|---|---|
| `/wfo` | Ouvre la fenêtre |
| `/wfo guilde` | Espace guilde |
| `/wfo hv` | Page de l'hôtel des ventes |
| `/wfo choix` | Choisir ce qui se charge |
| `/wfo aide` | Toutes les commandes |

## Compatibilité et contact

- Conçu pour WoW Forever (client 1.60.1), clients du jeu en français et en anglais.
- Bugs et idées : écris-les dans l'onglet **Comments**. Les nouveautés de chaque version sont dans l'onglet **Files**, en anglais et en français.
