# Niveau des quêtes qui donnent une pièce d'équipement (QuestItemLevelsData.lua) : beaucoup de récompenses n'ont
# pas de niveau écrit sur elles, c'est la quête qui en demande un. Sources : les données de quêtes du module Quêtes (QuestieDB).
import re, io
def read(p): return io.open(p, encoding='utf-8').read()
CLS = {'WARRIOR':1,'PALADIN':2,'HUNTER':4,'ROGUE':8,'PRIEST':16,'SHAMAN':64,'MAGE':128,'WARLOCK':256,'DRUID':1024}
Q = {}
for l in read('FORGEVER_Quetes/ConfortQuetesData.lua').split('\n'):
    if re.match(r'\d+\|', l):
        f = l.split('|') + [''] * 11
        Q[int(f[0])] = (int(f[2] or 0), f[4], int(f[6] or 0), [int(x) for x in re.findall(r'\d+', f[8])])
for p in ('FORGEVER_Quetes/InstQuestsData.lua', 'FORGEVER_Quetes/InstQuestsForever.lua', 'FORGEVER_Quetes/ClassQuestsData.lua'):
    for l in re.findall(r'^\s*"(\d+\|[^\n]*)",?\s*$', read(p), re.M):
        f = l.split('|')
        if int(f[0]) in Q or len(f) < 5 or not f[2].isdigit(): continue
        mask = sum(CLS.get(c, 0) for c in f[-1].split(',')) if re.fullmatch(r'[A-Z,]+', f[-1]) else 0
        Q[int(f[0])] = (int(f[2]), f[3] if f[3] in ('A', 'H') else '', mask, [])
def need(q, seen=()):
    # (la quête d'avant, obligatoire, peut demander plus)
    if q not in Q or q in seen: return 0
    return max([Q[q][0]] + [need(p, seen + (q,)) for p in Q[q][3]])
items = {}
for a, c in re.findall(r'\[(\d+)\] = "(.*?)",', read('FORGEVER/ItemsData.lua')):
    m = re.search(r'\|q:-?\d*:(\d+)$', c) # (zone négative : quête de classe)
    if m: items[int(a)] = (int(m[1]), c.split('|'))
qs = sorted({q for q, _ in items.values() if q in Q})
out = ['local ADDON, ns = ...', '', "-- Niveau demandé par les quêtes qui donnent une pièce d'équipement.",
       '-- Généré par tools/gen_quest_item_levels.py. Ne pas modifier à la main.', 'ns.QUEST_ITEM_LEVELS = {']
for q in qs:
    # (pas le camp : la même pièce vient souvent d'une quête de chaque camp, une seule est notée dans la base)
    out.append('  [%d] = %d,' % (q, need(q)))
out.append('}')
io.open('FORGEVER/QuestItemLevelsData.lua', 'w', encoding='utf-8', newline='\r\n').write('\n'.join(out) + '\n')
if __name__ == '__main__':
    miss = [(a, q, f[4]) for a, (q, f) in items.items() if q not in Q]
    print(len(qs), 'quêtes ;', len(miss), 'objets sans quête connue', miss[:25])
