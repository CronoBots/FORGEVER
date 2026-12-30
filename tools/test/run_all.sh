#!/bin/sh
# Tous les tests : règles d'équipement de l'addon, API du jeu, synchroniseur retiré, puis scénarios Lua. Code de sortie 1 au moindre échec.
cd "$(dirname "$0")/../.." || exit 1
# Python 3 : PYTHON si défini, sinon le premier qui fonctionne (sous Windows, « python3 » n'est souvent qu'un raccourci vers le Store)
PY=${PYTHON:-}
if [ -z "$PY" ]; then
  for c in python3 python py; do
    if "$c" -c "import sys; sys.exit(0 if sys.version_info >= (3, 8) else 1)" >/dev/null 2>&1; then PY=$c; break; fi
  done
fi
[ -n "$PY" ] || { echo "Python 3 introuvable"; exit 1; }
export PYTHONUTF8=1
fail=0
"$PY" tools/test/check_rules.py || fail=1
# Textes des joueurs : ni l'ancien nom de l'addon, ni le nom d'un autre addon
"$PY" tools/test/check_player_texts.py || fail=1
# Lua 5.1 du jeu : rien de Lua 5.2 ou plus (les tests tournent en 5.4)
"$PY" tools/test/check_lua51.py || fail=1
# Fonctions et événements du jeu utilisés : connus de l'API de Forever, ou justifiés et protégés (tools/forever_api)
"$PY" tools/forever_api/check_api.py || fail=1
# Méthodes appelées sur les objets du jeu : connues (19/12/2026, GetWordWrap inexistant : 1 043 erreurs en champ de bataille)
"$PY" tools/forever_api/check_methods.py || fail=1
"$PY" tools/test/check_sync_hash.py || fail=1
# Listes des guides : relevés datés, et date annoncée par l'addon (l'âge maximal n'est contrôlé qu'à la publication)
"$PY" tools/bis_sources/check_age.py || fail=1
# Build du jeu, poids et talents : dates annoncées, et le contrôle lui-même (en ligne à la publication seulement)
"$PY" tools/fraicheur/fraicheur.py || fail=1
"$PY" tools/test/check_fraicheur.py || fail=1
# Notes de version : celles du jeu (UpdateNotes.lua) à jour, celles de CurseForge constructibles pour la version du .toc
"$PY" tools/notes/notes.py lua --check || fail=1
"$PY" tools/notes/notes.py release > /dev/null || fail=1
"$PY" tools/test/check_notes_options.py > /dev/null || { echo "ÉCHEC tools/test/check_notes_options.py"; fail=1; }
# Annonce Discord par le bot après chaque publication (réseau simulé)
"$PY" tools/test/check_discord_annonce.py > /dev/null || { echo "ÉCHEC tools/test/check_discord_annonce.py"; fail=1; }
# Page web (docs/) : à jour de ses textes, mêmes textes dans chaque langue, trouvable, sans pistage
"$PY" tools/test/check_site.py || fail=1
# Autres langues du jeu : traductions conformes à l'original (%d, couleurs, mots du jeu), fichiers du jeu à jour
"$PY" tools/i18n/langues.py check || fail=1
for t in tools/test/test_*.lua; do
  out=$("$PY" tools/test/runlua.py "$t" 2>&1); rc=$?
  if [ $rc -ne 0 ] || echo "$out" | grep -q "LUA ERROR\|FAIL\|ÉCHEC\|Traceback"; then echo "ÉCHEC $t"; echo "$out" | grep -m3 "LUA ERROR\|FAIL\|ÉCHEC"; fail=1; else echo "OK    $t"; fi
done
exit $fail
