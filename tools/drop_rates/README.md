# Chances de butin des boss

- **Source** : Wowhead Forever, onglet Butin de chaque PNJ (`https://www.wowhead.com/forever/npc=<id>`). Pour chaque objet, Wowhead donne le nombre de fois où il est tombé (`count`) sur le nombre de victoires relevées (`outof`).
- **Relevé** : `wowhead_forever.txt`, une ligne par boss : `<pnj>|<victoires>|<objet>:<fois>,…`. Seuls les objets de la base de l'addon (source « d: » d'un boss dans `FORGEVER/ItemsData.lua`) sont gardés.
- **Génération** : `python -X utf8 tools/gen_drop_rates.py` écrit `FORGEVER/DropRatesData.lua`.
- **Affichage** : l'addon montre une chance seulement si au moins 20 victoires ont été relevées (`DROP_MIN_KILLS`, `FORGEVER/Items.lua`).

## État du relevé (10/12/2026)

Les 327 boss sont relevés : 1 257 couples objet/boss sur 1 327 voulus. Huit boss n'ont aucun de nos objets sur leur page (3865, 5762, 7274, 8443, 9034, 9438, 15341, 16059) ; l'addon n'affiche alors aucune chance. Quelques objets manquent aussi sur la page de 22 autres boss.

Pour refaire le relevé : lentement, une page à la fois (10 secondes d'écart au moins), et arrêt au premier refus. Jamais de contournement.
