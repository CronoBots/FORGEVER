# Listes « meilleur équipement d'avant raid » des guides

Ces fichiers servent à `tools/gen_consensus.py`, qui écrit `WowForeverOptimizer/BisConsensus.lua`. C'est le
classement des objets pour les spés que WoWSims Forever ne simule pas ou simule mal : soigneurs, chamans, druide
Équilibre et prêtre Ombre. Les autres spés gardent la simulation WoWSims (`BisData.lua`, `tools/gen_bis.py`).

## Les 5 sources de confiance

| Source | Fichier | Pages |
|---|---|---|
| WoWSims Forever (simulation) | `WowForeverOptimizer/BisData.lua` | https://github.com/wowsims/forever (ui/specs/*/gear_sets) |
| Icy Veins | `icy-veins.json` | https://www.icy-veins.com/wow-forever/ |
| Wowhead | `wowhead.json` | https://www.wowhead.com/forever/guide/classes/ (pages bis-gear) |
| Method | `method.json` | https://www.method.gg/wow-forever/class-guides |
| Overgear | `overgear.json` | https://overgear.com/guides/wow-forever/pre-raid-bis/ |

Chaque fichier donne, pour chacune des 28 spés, l'adresse de la page, sa date de mise à jour quand la page l'affiche,
et pour chaque emplacement les objets du meilleur au moins bon. Les numéros d'objet viennent des liens Wowhead des
pages. Relevé du 8 décembre 2026, avant l'ouverture des raids.

Sources écartées : celles qui interdisent la reprise de leurs données, les classements automatiques par poids de
stats, les sites de vente de services et les projets non vérifiés.

## Mettre à jour (après l'ouverture des raids, quand les guides ont changé)

1. Relire la liste de chaque spé sur chaque site et remplacer `slots` dans le fichier de la source (mêmes clés :
   head, neck, shoulders, back, chest, wrist, hands, waist, legs, feet, finger, trinket, mainhand, twohand, offhand,
   ranged ; les deux premiers anneaux et bijoux d'abord). Mettre à jour `read` (date du relevé).
   Pour Wowhead, ouvrir chaque page dans un navigateur et exécuter `wowhead_extract.js` dans la console. Le site
   bloque les téléchargements automatiques.
2. `python3 tools/gen_bis.py <wowsims-forever>` si WoWSims a publié de nouveaux sets.
3. `python3 tools/gen_consensus.py` régénère `BisConsensus.lua` et `tools/test/bis_majority.lua`.
4. `bash tools/test/run_all.sh` : `test_bis_consensus.lua` vérifie que chaque spé suit la majorité des sources.
