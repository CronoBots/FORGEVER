# Chances de butin des boss

- **Source** : Wowhead Forever, onglet Butin de chaque PNJ (`https://www.wowhead.com/forever/npc=<id>`). Pour chaque objet, Wowhead donne le nombre de fois où il est tombé (`count`) sur le nombre de victoires relevées (`outof`).
- **Relevé** : `wowhead_forever.txt`, une ligne par boss : `<pnj>|<victoires>|<objet>:<fois>,…`. Seuls les objets de la base de l'addon (source « d: » d'un boss dans `FORGEVER/ItemsData.lua`) sont gardés.
- **Génération** : `python -X utf8 tools/gen_drop_rates.py` écrit `FORGEVER/DropRatesData.lua`.
- **Affichage** : l'addon montre une chance seulement si au moins 20 victoires ont été relevées (`DROP_MIN_KILLS`, `FORGEVER/Items.lua`).

## État du relevé (10/12/2026)

35 boss relevés sur 327 : ceux de 622 à 3914 par numéro, plus Général Drakkisath (10363). Le relevé s'est arrêté au PNJ 3927, quand Wowhead a refusé la requête (statut 405, protection contre les robots). Il reprendra au PNJ 3927, lentement, une page à la fois, et s'arrêtera au premier refus. Jamais de contournement.
