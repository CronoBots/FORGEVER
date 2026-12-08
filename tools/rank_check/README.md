# Contrôle des rangs d'objets

Compare le rang donné par l'addon aux pièces des sets « meilleur équipement » simulés par WoWSims Forever.

1. `python3 tools/gen_bis.py <wowsims-forever>` régénère `WowForeverOptimizer/BisData.lua`.
2. Pour chaque classe : `CLS=HUNTER python3 tools/test/runlua.py tools/rank_check/rank.lua`
   (colonnes : profil, set, emplacement, objet, base, rang, total).

Mesure du 07/12/2026 (414 pièces, 26 builds) : rang 1 pour 93 % (avant : 34 %), top 3 pour 100 % (avant : 49 %) ;
les rangs 2 restants étaient la 2e bague ou le 2e bijou d'une paire.
Depuis 3.9.3, les deux meilleurs anneaux / bijoux sont tous deux 1ers (« meilleure paire ») : 414 / 414 au rang 1 (contrôlé par tools/test/test_rank_pair.lua).
Depuis 3.9.3 aussi, les soigneurs, les chamans, le druide Équilibre et le prêtre Ombre suivent la majorité de 5 sources
(tools/gen_consensus.py, tools/bis_sources/) au lieu du set WoWSims : test_rank_pair.lua contrôle les 366 pièces des
spés classées par la simulation, test_bis_consensus.lua chaque spé face à la majorité des sources.
