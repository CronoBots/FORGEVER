# Banc de test de l'addon (hors jeu)

Exécute l'addon avec une simulation de l'API WoW, grâce à la bibliothèque Lua 5.4 du système (`liblua5.4`).

    python3 tools/test/runlua.py tools/test/test_hunter.lua
    python3 tools/test/runlua.py tools/test/test_warrior.lua

À lancer depuis la racine du dépôt.

Sous Windows : installer Python 3 et Lua 5.4 (`winget install Python.Python.3.12` puis `winget install DEVCOM.Lua`), puis lancer les tests depuis Git Bash. `runlua.py` trouve `lua54.dll` à côté de `lua.exe` (ou via la variable `LUA_LIB`), et `run_all.sh` prend le premier Python 3 qui fonctionne (`python3`, `python` ou `py`, ou la variable `PYTHON`).

Tout lancer : `sh tools/test/run_all.sh` (règles d'équipement de l'addon et du site comparées à une référence par classe, puis tous les scénarios).
