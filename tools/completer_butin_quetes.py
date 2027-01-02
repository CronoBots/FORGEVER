#!/usr/bin/env python3
"""Ajoute à ns.CONFORT_QUEST_DROPS (ConfortQuetesData.lua) les objets de quête dont les porteurs manquent, d'après QuestieDB
Forever (GPL-3.0), corrections et quêtes propres à Forever comprises. Ce qui y est déjà reste tel quel.

  1. Depuis le dossier de QuestieDB :  lua <dépôt>/tools/gen_quest_kills.lua <dépôt> <sortie.tsv>
  2. python -X utf8 tools/completer_butin_quetes.py <sortie.tsv>

Laissés de côté : les pièces d'équipement (un ensemble à échanger) et ce que plus de 24 monstres donnent (il tombe partout)."""
import io, re, sys

PATH, MAX = 'FORGEVER_Quetes/ConfortQuetesData.lua', 24
raw = io.open(PATH, encoding='utf-8', newline='').read()
nl = '\r\n' if '\r\n' in raw else '\n'
t = raw.replace('\r\n', '\n')
a = t.index('ns.CONFORT_QUEST_DROPS = {\n') + len('ns.CONFORT_QUEST_DROPS = {\n')
b = t.index('\n}\n', a) + 1
cur = {int(q): dict(x.split(':') for x in l.split(';')) for q, l in re.findall(r'\[(\d+)\] = "([^"]*)"', t[a:b])}


def ranges(ids):
    ids, out, i = sorted(set(ids)), [], 0
    while i < len(ids):
        j = i
        while j + 1 < len(ids) and ids[j + 1] == ids[j] + 1:
            j += 1
        out.append(str(ids[i]) if i == j else f'{ids[i]}-{ids[j]}')
        i = j + 1
    return ','.join(out)


n = 0
for l in io.open(sys.argv[1], encoding='utf-8'):
    q, item, cls, npcs = l.rstrip('\n').split('\t')
    npcs = [int(v) for v in npcs.split(',') if v]
    if not npcs or len(npcs) > MAX or cls in ('2', '4') or item in cur.get(int(q), {}):
        continue
    cur.setdefault(int(q), {})[item] = ranges(npcs)
    n += 1
body = ''.join(f'  [{q}] = "' + ';'.join(f'{i}:{v}' for i, v in sorted(cur[q].items(), key=lambda p: int(p[0]))) + '",\n' for q in sorted(cur))
io.open(PATH, 'w', encoding='utf-8', newline='').write((t[:a] + body + t[b:]).replace('\n', nl))
print(n, 'objets ajoutés ;', len(cur), 'quêtes, dont', sum(q > 80000 for q in cur), 'propres à Forever')
