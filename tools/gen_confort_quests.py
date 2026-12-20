#!/usr/bin/env python3
"""Génère FORGEVER_Quetes/ConfortQuetesData.lua et FORGEVER_Quetes/ConfortQuetesFRData.lua (page Confort, quêtes) : donneurs de
quête par carte, qui rend quoi, trajets des PNJ qui marchent, monstres qui portent un objet de quête, noms français.

Usage : python -X utf8 tools/gen_confort_quests.py <dossier QuestieDB> <dossier de l'addon OneForAll>
Sources (GPL-3) : QuestieDB Forever (bases et noms français) ; tri des quêtes par carte et corrections : Data/QuestPins.lua
et Data/QuestDrops.lua de OneForAll (eux-mêmes tirés de QuestieDB)."""
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

root, ofa = sys.argv[1], sys.argv[2]
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gen_inst_quests.py'), encoding='utf-8').read()
tools = {}
exec(compile(src[:src.index('root = sys.argv[1]')], 'gen_inst_quests.py', 'exec'), tools)  # parse_lua, rows
rows = tools['rows']

def names(path):
    """Noms français : [id] = "nom" ou [id] = {"nom", …}"""
    out = {}
    for line in open(path, encoding='utf-8'):
        m = re.match(r'^\s*\[(\d+)\] = \{?(["\'])((?:\\.|(?!\2).)*)\2', line)
        if m: out[int(m.group(1))] = re.sub(r'\\(.)', r'\1', m.group(3)).strip()
    return out

data = os.path.join(root, 'data/Forever')
Q, N, O = (rows(os.path.join(data, f'forever{n}DB.lua')) for n in ('Quest', 'Npc', 'Object'))
# Noms français : ceux vus en jeu (traces) complètent la liste de base
QF, NF, OF = ({**names(os.path.join(root, f'l10n/Forever/lookup{n}/frFR.lua')), **names(os.path.join(root, f'l10n/Forever/traces/lookup{n}/frFR.lua'))}
              for n in ('Quests', 'Npcs', 'Objects'))

def vals(t): return [v for v in t.values()] if isinstance(t, dict) else []
# Donneurs : numéro (« o » devant pour un objet du décor) → [nom, quêtes données, quêtes rendues]. Les PNJ propres à
# Forever ne sont que dans les fichiers de corrections de QuestieDB.
G = {}
for base, p, st, en in ((N, '', 10, 11), (O, 'o', 2, 3)):
    for i, r in base.items(): G[p + str(i)] = [r.get(1), set(vals(r.get(st))), set(vals(r.get(en)))]
fix = os.path.join(root, 'src/corrections/Forever')
for path, p in (('generated/foreverBaseNpc.lua', ''), ('traces/foreverNpcTraces.lua', ''), ('foreverNPCFixes.lua', ''),
                ('generated/foreverBaseObject.lua', 'o'), ('traces/foreverObjectTraces.lua', 'o'), ('foreverObjectFixes.lua', 'o')):
    cur = None
    for line in open(os.path.join(fix, path), encoding='utf-8'):
        m = re.match(r'^ +\[(\d+)\] = \{', line)
        if m: cur = G.setdefault(p + m.group(1), [None, set(), set()]); continue
        m = cur and re.match(r'^ +\[\w+Keys\.(name|questStarts|questEnds)\w*\] = (.*)', line)
        if not m: continue
        if m.group(1) == 'name':
            n = re.match(r'^(["\'])((?:\\.|(?!\1).)*)\1', m.group(2))
            if n: cur[0] = re.sub(r'\\(.)', r'\1', n.group(2))
        else: cur[1 if m.group(1) == 'questStarts' else 2].update(int(x) for x in re.findall(r'\d+', m.group(2).split('--')[0]))
for q, r in Q.items():
    for f, k in ((2, 1), (3, 2)):
        t = r.get(f)
        if not isinstance(t, dict): continue
        for i in vals(t.get(1)):
            if str(i) in G: G[str(i)][k].add(q)
        for i in vals(t.get(2)):
            if 'o' + str(i) in G: G['o' + str(i)][k].add(q)
byName = {}
for k, g in G.items():
    if g[0]: byName.setdefault(g[0], []).append(k)

pins = open(os.path.join(ofa, 'Data/QuestPins.lua'), encoding='utf-8').read()
maps, used, quests, lost, doubt = {}, {}, set(), set(), set()
def key(qids, field, name):
    """Le donneur de ce nom qui a ces quêtes ; à défaut celui qui en a d'autres"""
    best = max(byName.get(name) or [], key=lambda k: (len(G[k][field] & set(qids)), len(G[k][1]) + len(G[k][2]), -int(k.lstrip('o'))), default=None)
    if best is None: lost.add(name)
    elif not G[best][field] & set(qids): doubt.add(name)
    return best
for mid, raw in re.findall(r'\[(\d+)\] = \[\[\n?(.*?)\]\]', pins, re.S):
    out, cur = [], None
    lines = raw.strip('\n').split('\n')
    i = 0
    while i < len(lines):
        l = lines[i]
        if l[0] == '!':
            x, y, name = re.match(r'^!([\d.]+),([\d.]+),(.*)$', l).groups()
            j, qs, route = i + 1, [], None
            while j < len(lines) and lines[j][0] not in '!?':
                if lines[j][0] == '~': route = lines[j]
                else: qs.append(lines[j].split('|'))
                j += 1
            k = key([int(q[0]) for q in qs], 1, name)
            if k is None: k = '0'
            used[k] = name
            out.append(f'!{x},{y},{k}')
            if route: out.append(route)
            for q in qs:
                quests.add(int(q[0]))
                out.append('|'.join(q[:11]).rstrip('|'))
            i = j
        elif l[0] == '?':
            x, y, ids, name = re.match(r'^\?([\d.]+),([\d.]+),([\d/]+),(.*)$', l).groups()
            k = key([int(q) for q in ids.split('/')], 2, name) or '0'
            used[k] = name
            quests.update(int(q) for q in ids.split('/'))
            out.append(f'?{x},{y},{k},{ids}')
            i += 1
        else:
            out.append(l); i += 1
    maps[int(mid)] = out

# Trajets : un point sur la même ligne droite que ses voisins n'apporte rien (le dessin est le même)
def simplify(path):
    pts = [tuple(float(v) for v in p.split(',')) for p in path.split(';')]
    seen, segs = set(), []
    for a, b in zip(pts, pts[1:]):  # un aller-retour par le même chemin n'est dessiné qu'une fois
        k = (min(a, b), max(a, b))
        if a != b and k not in seen: seen.add(k); segs.append((a, b))
    out = []
    for a, b in segs:
        if out and out[-1][-1] == a: out[-1].append(b)
        else: out.append([a, b])
    res = []
    for p in out:
        q = [p[0]]
        for n, c in enumerate(p[1:-1], 1):
            (x0, y0), (x1, y1) = q[-1], p[n + 1]
            d = abs((x1 - x0) * (y0 - c[1]) - (x0 - c[0]) * (y1 - y0)) / (((x1 - x0) ** 2 + (y1 - y0) ** 2) ** .5 or 1)
            if d > 0.12: q.append(c)
        q.append(p[-1]); res.append(q)
    return '|'.join(';'.join(f'{x:g},{y:g}' for x, y in p) for p in res)
for out in maps.values():
    for i, l in enumerate(out):
        if l[0] == '~': out[i] = '~' + '|'.join(s for s in (simplify(p) for p in l[1:].split('|')) if s)
    out[:] = [l for l in out if l != '~']  # (PNJ qui tourne sur place : pas de trajet)

# Monstre → objet de quête, rangé par quête (seules celles du journal sont lues)
drops = {}
for npc, l in re.findall(r'\[(\d+)\] = "([^"]*)"', open(os.path.join(ofa, 'Data/QuestDrops.lua'), encoding='utf-8').read()):
    for q, it in re.findall(r'(\d+):(\d+)', l): drops.setdefault(int(q), {}).setdefault(int(it), []).append(int(npc))
def ranges(ids):
    """Liste compacte : 12,14,15,16 → 12,14-16"""
    ids = sorted(set(ids)); out = []
    i = 0
    while i < len(ids):
        j = i
        while j + 1 < len(ids) and ids[j + 1] == ids[j] + 1: j += 1
        out.append(str(ids[i]) if i == j else f'{ids[i]}-{ids[j]}'); i = j + 1
    return ','.join(out)

# Livres des bibliothécaires : la quête n'est proposée que si le livre est dans les sacs
books = re.findall(r'questId=(\d+),itemId=(\d+)', open(os.path.join(ofa, 'Data.lua'), encoding='utf-8').read())

def clean(s): return s.replace('\n', ' ').replace(']]', '] ]').replace('=', '-')
HEAD = '''local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)

-- %s
-- Source : QuestieDB Forever (GPL-3.0), tri par carte et corrections repris de OneForAll (GPL-3.0).
-- Généré par tools/gen_confort_quests.py. Ne pas modifier à la main.
'''
order = lambda k: (k[0] == 'o', int(k.lstrip('o')))
with open('FORGEVER_Quetes/ConfortQuetesData.lua', 'w', encoding='utf-8', newline='\n') as f:
    f.write(HEAD % 'Page Confort : quêtes à prendre et à rendre sur la carte, une chaîne par carte, lue quand elle s\'ouvre.')
    f.write('''-- « !x,y,donneur » puis une ligne par quête : id|niveau|requis|niveau max|camp|races|classes|une de ces quêtes faite
--   (a/b)|toutes faites|exclue par|mène à ; « ?x,y,PNJ,quêtes » : où on les rend ; « ~ » : trajet du PNJ de la ligne
--   précédente. Donneur : numéro du PNJ, « o » devant pour un objet du décor.
ns.CONFORT_QUEST_PINS = {
''')
    for m in sorted(maps): f.write(f'  [{m}] = [[\n' + '\n'.join(maps[m]) + '\n]],\n')
    f.write('}\n-- Noms anglais des donneurs (les noms français sont dans ConfortQuetesFRData.lua)\nns.CONFORT_QUEST_GIVERS = [[\n0=\n')
    for k in sorted(used, key=order):
        if k != '0': f.write(f'{k}={clean(used[k])}\n')
    f.write(']]\n-- Livres des bibliothécaires : quête proposée seulement avec le livre dans les sacs\nns.CONFORT_QUEST_BOOKS = { ')
    f.write(', '.join(f'[{q}] = {i}' for q, i in books) + ' }\n')
    f.write('-- Objets de quête portés par des monstres : [quête] = "objet:monstres;objet:monstres" (12-15 : de 12 à 15)\nns.CONFORT_QUEST_DROPS = {\n')
    for q in sorted(drops): f.write(f'  [{q}] = "' + ';'.join(f'{it}:{ranges(n)}' for it, n in sorted(drops[q].items())) + '",\n')
    f.write('}\n')
with open('FORGEVER_Quetes/ConfortQuetesFRData.lua', 'w', encoding='utf-8', newline='\n') as f:
    f.write(HEAD % 'Page Confort : noms français des quêtes et de leurs donneurs, pour un client en français.')
    f.write('if not (GetLocale and GetLocale() == "frFR") then return end\nns.CONFORT_QUEST_GIVERS_FR = [[\n0=\n')
    nf = 0
    for k in sorted(used, key=order):
        fr = (OF if k[0] == 'o' else NF).get(int(k.lstrip('o')))
        if fr and fr != used[k]: f.write(f'{k}={clean(fr)}\n'); nf += 1
    f.write(']]\nns.CONFORT_QUEST_NAMES_FR = [[\n0=\n')
    qf = 0
    for q in sorted(quests):
        fr = QF.get(q)
        if fr and fr != (Q.get(q) or {}).get(1): f.write(f'{q}={clean(fr)}\n'); qf += 1
    f.write(']]\n')
print('cartes', len(maps), 'quêtes', len(quests), 'donneurs', len(used), 'en français', nf, 'quêtes en français', qf, 'butin', len(drops), 'livres', len(books))
print('donneurs sans numéro', sorted(lost)[:40], len(lost), 'à vérifier', sorted(doubt)[:40], len(doubt))
for n in ('ConfortQuetesData.lua', 'ConfortQuetesFRData.lua'): print(n, os.path.getsize('FORGEVER_Quetes/' + n))
