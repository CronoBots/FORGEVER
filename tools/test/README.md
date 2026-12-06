# Banc de test de l'addon (hors jeu)

Exécute l'addon avec une simulation de l'API WoW, grâce à la bibliothèque Lua 5.4 du système (`liblua5.4`).

    python3 tools/test/runlua.py tools/test/test_hunter.lua
    python3 tools/test/runlua.py tools/test/test_warrior.lua

À lancer depuis la racine du dépôt.

Tout lancer : `sh tools/test/run_all.sh` (règles d'équipement de l'addon et du site comparées à une référence par classe, puis tous les scénarios).
