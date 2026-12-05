# WOWFOREVER

Deux outils pour **World of Warcraft: Forever** :

- **`WowForeverOptimizer/`** : l'addon en jeu (scores dans les infobulles, analyse des sacs, équipement automatique, export).
- **`docs/`** : le site compagnon, pensé pour mobile. Il calcule l'**équipement optimal complet** (combinaisons et bonus d'ensemble compris), propose les enchantements, recherche les objets et analyse ton personnage. Par défaut, il ne propose que les objets **disponibles en jeu maintenant**.
- **`supabase/functions/`** : les synchros, qui tournent dans Supabase.
  - `wowforever-sync-sources` (chaque jour) : objets et disponibilité tirés des fichiers du jeu, via la base open source [WoWSims Forever](https://github.com/wowsims/forever). La phase de chaque objet est déduite de ses sources (butin, quêtes, artisanat, vendeurs, réputation).
  - `wowforever-sync-items` (en continu) : API officielle Blizzard (`static-forever-eu`), pour les noms français, les effets et la liaison. La clé API reste dans les secrets Supabase et n'apparaît jamais dans ce repo.
  - Pourquoi pas l'API Blizzard seule : son build (1.60.1.70399) est en retard sur le jeu, environ la moitié des objets y manquent, et son Journal d'aventure, qui listerait le contenu ouvert, est vide.

---

# WOW Forever Optimizer (addon)

Addon d'optimisation d'équipement pour **World of Warcraft: Forever** (patch 1.60.1, interface 16001).

## Ce qu'il fait

- **Détecte ta spé** automatiquement (ou tu la choisis) : 9 classes, 40 builds simulés.
- **Score chaque objet** selon les poids de ta spé, directement dans l'infobulle, avec le gain ou la perte par rapport à ce que tu portes.
- **Tient compte du plafond de toucher** : le toucher au-delà du cap ne compte plus.
- **Analyse tes sacs** et liste toutes les améliorations, emplacement par emplacement : anneaux et bijoux par paire, arme à deux mains comparée à main droite + main gauche.
- **Équipe le meilleur set** en un clic, hors combat. Les objets « lié quand équipé » ne sont jamais équipés automatiquement.
- **Poids modifiables** en jeu, ou importables d'un coup avec `/wfo import`.

## Installation

1. Sur GitHub : **Code → Download ZIP**, puis décompresse l'archive.
2. Copie le dossier **`WowForeverOptimizer`** dans :
   `World of Warcraft\_forever_\Interface\AddOns\`
3. Relance le jeu. Le message `[WFO] chargé` apparaît dans le chat.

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
| `/wfo export` | Code à coller sur le site (équipement + sacs) |
| `/wfo stats` | Stats brutes de l'objet survolé (débogage) |
| `/wfo infobulle` | Activer / couper le score dans les infobulles |

## Poids des stats — d'où viennent les chiffres

Blizzard ne publie aucun poids de stats. Ceux de l'addon viennent des **simulations WoWSims Forever** publiées par [swingtimer.com](https://swingtimer.com/wow-forever/stat-weights/), faites uniquement sur WoW Forever :

- build de jeu **1.60.1.71139** (base d'objets du 2026-12-01), calcul du **2026-12-03** ;
- personnages niveau 60, cible niveau 63, combats de 120 s, **20 000 combats par build**.

**Lus directement dans le client du jeu (officiel)** : les stats de chaque objet, la conversion points → % du toucher et du critique, ton toucher actuel.

**Règles du jeu ajoutées hors simulation** :

- 14 points de PA = 1 DPS d'arme, d'où un poids de 14 pour le DPS de l'arme. Le poids est mis à 0 pour les druides farouches (les formes ignorent l'arme) et pour les lanceurs de sorts.
- Pour les chasseurs, la puissance d'attaque compte aussi à distance.
- Pour les soigneurs, la « puissance des sorts » compte aussi comme du soin.

**À savoir sur les simulations** :

- Les profils de **tank** (guerrier, paladin, ours) sont simulés **pour la menace**, pas pour la survie. L'endurance et la défense y valent presque rien.
- Les **chasseurs** et le **paladin Vindicte** ont un poids de toucher à 0, parce que leur équipement simulé était déjà au plafond. Sous le plafond, ajuste ce poids avec `/wfo poids`.
- Aucune simulation ne chiffre l'expertise, ni la hâte des lanceurs de sorts ou des chasseurs à distance : elles valent donc 0.
- Les valeurs négatives ou proches de 0 (bruit statistique) sont ramenées à 0.

**Plafonds de toucher** (contre un boss de raid) : mêlée 8 %, distance 8 %, sorts 17 %. Ce sont les valeurs affichées sur la feuille de personnage du client Forever. Tu peux les changer avec `/wfo cap`.

## Ensembles, effets et conversions (v1.5)

- **Ensembles :** les pièces viennent des fichiers du jeu. Les bonus viennent des sorts que le jeu attache à chaque palier (table ItemSetSpell, lue dans le code de WoWSims Forever), avec leur valeur exacte (table SpellEffect, build 1.60.1.71309) : 261 paliers chiffrés de cette façon. Le texte officiel français de l'API Blizzard reste affiché ; il sert de secours quand aucun sort n'est lisible, et de contrôle : 170 paliers comparés, 2 écarts, dus au texte de l'API qui omet un des deux effets du palier (Grande tenue de la genèse, Grande tenue du Cœur-Farouche). Les effets temporaires (procs, affaiblissements sur la cible) ne sont jamais comptés comme des stats permanentes. L'addon connaît 155 ensembles chiffrables (`SetsData.lua`).
- **Optimisation globale (site) :** l'outil part du meilleur objet par emplacement, puis teste chaque échange, les paires d'armes et les ensembles de 2, 3, 4… pièces. Il garde tout changement qui augmente le score total.
- **Addon :** chaque comparaison tient compte des bonus d'ensemble gagnés ou perdus.
- **Effets d'objets :** les effets qui donnent des stats sont comptés à leur valeur moyenne estimée (« Utiliser » = durée ÷ recharge ; proc à N par minute = 1 − e^(−N × durée)).
- **Conversions officielles :** table gtCombatRatings des fichiers du jeu Forever : 1 % = 10 toucher, 14 critique, 10 hâte, 10 expertise, 12 esquive, 15 parade, 5 blocage.

## Faction, race et classe (v1.6)

- **Faction :** 724 objets sont réservés à une faction (349 Alliance, 375 Horde). Un objet compte comme réservé s'il porte une restriction dans les fichiers du jeu, ou si toutes ses sources (vendeurs, quêtes, réputations) appartiennent à la même faction.
- **Race :** les 10 races de Forever et leur faction viennent de l'API officielle, dont les deux races Éolides. Les races autorisées pour chaque objet viennent aussi de l'API.
- **Traits raciaux qui changent la valeur des objets :** Humain (Esprit ×1,1), Nain (+1 % de toucher), Elfe de la nuit (+1 % d'esquive). Forever n'a pas de spécialisation d'arme raciale.
- **Classe :** restrictions de classe des fichiers du jeu, plus les règles d'armure et d'armes.
- **Export `WFO2` :** inclut la race. Le site règle alors tout seul la race et la faction.

## Présentation façon armurerie (v1.7)

- **Mannequin :** l'équipement s'affiche comme sur l'armurerie officielle, avec 8 emplacements à gauche, 8 à droite et les armes en bas. La bordure prend la couleur de la qualité, le niveau d'objet s'affiche dans le coin, et deux marques signalent ▲ une amélioration disponible et ✦ un emplacement sans enchantement.
- **Fiche d'objet :** elle s'ouvre au toucher et reprend la présentation officielle : nom à la couleur de la qualité, liaison, emplacement et type, caractéristiques en blanc, autres stats et effets en vert, ensemble avec ses pièces et ses bonus, niveau requis et niveau d'objet. Notre analyse s'ajoute en dessous (score, enchantement conseillé, améliorations). Les flèches « » passent d'un objet à l'autre.

## Limites connues

- Les procs de dégâts et les bonus d'ensemble à effet ne sont pas chiffrés.
- Si une stat d'objet n'est pas reconnue, `/wfo stats` l'affiche en orange. Signale-la pour qu'on l'ajoute dans `Data.lua`.
