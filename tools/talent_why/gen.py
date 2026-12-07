# Ajoute ns.TALENT_WHY (why.py) à la fin de WowForeverOptimizer/TalentBuildsData.lua (remplace la version précédente).
# Lancement : python3 tools/talent_why/gen.py   (depuis la racine du dépôt). Vérifier avant : python3 tools/talent_why/check.py
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from why import W
def esc(s): return s.replace('\\', '\\\\').replace('"', '\\"')
out = ['-- Pourquoi prendre chaque talent, dans l\'ordre des arbres (rangée puis colonne), comme les builds conseillés.',
       '-- Arbres et effets : ForeverDB (foreverdb.net/class/<classe>/talents, consulté le 07/12/2026).', 'ns.TALENT_WHY = {']
for c, trees in W.items():
    out.append(f' {c} = {{')
    for t in trees: out.append('  { ' + ', '.join('"' + esc(x) + '"' for x in t) + ' },')
    out.append(' },')
out.append('}')
# Rangs max de chaque arbre, dans le même ordre : l'addon ne montre une explication que si l'arbre du jeu a exactement
# ces rangs dans cet ordre (sinon les textes risqueraient d'aller au mauvais talent)
from maxranks import M
out.append('ns.TALENT_WHY_MAX = {')
for c, trees in M.items():
    out.append(f' {c} = {{ ' + ', '.join('"' + ''.join(str(x) for x in t) + '"' for t in trees) + ' },')
out.append('}')
p = 'WowForeverOptimizer/TalentBuildsData.lua'
b = open(p, encoding='utf-8').read()
marker = '\n-- ===== Pourquoi chaque talent (tools/talent_why) =====\n'
if marker in b: b = b[:b.index(marker)]
open(p, 'w', encoding='utf-8').write(b.rstrip('\n') + '\n' + marker + '\n'.join(out) + '\n')
print('ok')
