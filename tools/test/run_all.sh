#!/bin/sh
# Tous les tests : règles d'équipement (addon + site) puis scénarios Lua. Code de sortie 1 au moindre échec.
cd "$(dirname "$0")/../.." || exit 1
fail=0
python3 tools/test/check_rules.py || fail=1
for t in tools/test/test_*.lua; do
  out=$(python3 tools/test/runlua.py "$t" 2>&1); rc=$?
  if [ $rc -ne 0 ] || echo "$out" | grep -q "LUA ERROR\|FAIL\|ÉCHEC\|Traceback"; then echo "ÉCHEC $t"; echo "$out" | grep -m3 "LUA ERROR\|FAIL\|ÉCHEC"; fail=1; else echo "OK    $t"; fi
done
exit $fail
