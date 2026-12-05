# WOW Forever Optimizer

Addon d'optimisation d'équipement pour **World of Warcraft: Forever** (patch 1.60.1, interface 16001).

## Ce qu'il fait

- **Détecte ta spé** automatiquement (ou tu la choisis), pour les 9 classes et 28 profils.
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
| `/wfo stats` | Stats brutes de l'objet survolé (débogage) |
| `/wfo infobulle` | Activer / couper le score dans les infobulles |

## Poids des stats

- La stat principale vaut **1**. Toucher, critique, hâte et expertise sont pondérés **par 1 %**. L'addon les convertit lui-même en points, avec la conversion lue dans le client quand elle est disponible.
- Les poids fournis sont des **estimations de départ**. Remplace-les par des valeurs simulées dès que tu en as, avec `/wfo poids` ou `/wfo import`.
- Plafonds de toucher par défaut, contre un boss de raid : mêlée 8 %, distance 8 %, sorts 17 %.

## Limites connues

- Les enchantements, gemmes et bonus de set ne sont pas comptés.
- Les effets « Utiliser : » et « Chance au toucher : » des bijoux ne sont pas chiffrés.
- Si une stat d'objet n'est pas reconnue, `/wfo stats` l'affiche en orange. Signale-la pour qu'on l'ajoute dans `Data.lua`.
