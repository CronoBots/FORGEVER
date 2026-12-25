# Garder les données à jour

`python3 tools/fraicheur/fraicheur.py --en-ligne --max 7` dit ce qui a vieilli. La publication le lance avec
`tools/bis_sources/check_age.py --max 3` (listes d'équipement) : si l'un échoue, rien ne part.

## Nouveau build du jeu
1. Comparer avec l'ancien build, sur `https://wago.tools/db2/<table>/csv?build=<build>` : `ItemSparse`,
   `SpellItemEnchantment`, `ItemSetSpell` (puis `SpellEffect` des bonus changés) et `TraitNodeEntry` (rangs des talents).
2. Objets : `python tools/gen_items.py <wowsims-forever>/assets/database/db.json`, sur une copie à jour de
   github.com/wowsims/forever. Relire les différences avant d'enregistrer.
   Puis les effets chiffrés : `python tools/gen_item_effects.py <db.json> <dossier des CSV wago>` (SpellEffect,
   SpellMisc, SpellDuration, SpellAuraOptions, ItemEffect, ItemXItemEffect, et BUILD.txt).
   Et les noms français de l'équipement : `python tools/gen_noms_equipement.py <dossier des CSV> <build> <build Classic>`
   (ItemSparse du jeu et de WoW Classic, en français et en anglais).
3. Rangs de talents changés : `RANKS` et `CHECKED` de `tools/gen_talent_classes.py`, puis `tools/talent_sources/trees.txt`.
4. Les autres fichiers tirés des tables du client (liste `TABLES` de `fraicheur.py`, avec le générateur de chacun) : les
   régénérer. Un fichier fait à la main ou inchangé se compare, puis son build se note dans `revus` de `releve.json`.
5. Écrire le build dans `releve.json`.

## Poids des statistiques
`python tools/gen_weights.py <stat-weights.json>` (adresse dans le script), puis la date et le build dans
`FORGEVER/Data.lua` (en-tête et `WEIGHTS_SOURCE`). Expertise : préréglages de WoWSims, règle dans `Data.lua`. Relancer
ensuite `python tools/gen_consensus.py` : les poids départagent les ex aequo.

## Builds de talents
`python tools/talent_sources/check_sources.py <wowsims-forever>` compare Method, Warcraft Tavern et WoWSims. Icy Veins,
Wowhead et ForeverDB se lisent dans un navigateur : `tools/talent_sources/README.md`.

## Listes d'équipement
`tools/bis_sources/README.md`.
