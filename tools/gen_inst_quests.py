#!/usr/bin/env python3
"""Génère FORGEVER_Quetes/InstQuestsData.lua : quêtes de chaque donjon et raid (QuestieDB Forever, GPL-3).
Usage : python3 tools/gen_inst_quests.py <QuestieDB>"""
import re, sys, os

def parse_lua(s, i=0):
    """Littéral Lua minimal : tables, chaînes, nombres, nil, true/false."""
    def ws(i):
        while i < len(s) and s[i] in ' \t\r\n': i += 1
        return i
    i = ws(i)
    c = s[i]
    if c == '{':
        i += 1; arr = []; dic = {}; n = 1
        while True:
            i = ws(i)
            if s[i] == '}': i += 1; break
            if s[i] == '[':
                k, i = parse_lua(s, i + 1); i = ws(i); assert s[i] == ']'; i = ws(i + 1); assert s[i] == '='
                v, i = parse_lua(s, i + 1); dic[k] = v
            else:
                v, i = parse_lua(s, i); dic[n] = v; n += 1
            i = ws(i)
            if s[i] == ',': i += 1
        return dic, i
    if c in '"\'':
        q = c; j = i + 1; out = []
        while s[j] != q:
            if s[j] == '\\': out.append(s[j + 1]); j += 2
            else: out.append(s[j]); j += 1
        return ''.join(out), j + 1
    m = re.compile(r'-?\d+(\.\d+)?(e-?\d+)?').match(s, i)
    if m: t = m.group(0); return (float(t) if ('.' in t or 'e' in t) else int(t)), m.end()
    for w, v in (('nil', None), ('true', True), ('false', False)):
        if s.startswith(w, i): return v, i + len(w)
    raise ValueError(s[i:i + 40])

def rows(path):
    out = {}
    for line in open(path, encoding='utf-8'):
        m = re.match(r'^\[(\d+)\] = (\{.*\}),?\s*$', line)
        if m:
            try: out[int(m.group(1))], _ = parse_lua(m.group(2))
            except Exception: pass
    return out

def esc(x): return str(x).replace('\\', '').replace('|', '/').replace('"', "'").replace('\n', ' ')

root = sys.argv[1]
Q = rows(os.path.join(root, 'data/Forever/foreverQuestDB.lua'))
N = rows(os.path.join(root, 'data/Forever/foreverNpcDB.lua'))
QF = rows(os.path.join(root, 'l10n/Forever/lookupQuests/frFR.lua'))
NF = rows(os.path.join(root, 'l10n/Forever/lookupNpcs/frFR.lua'))
src = open('FORGEVER/Instances.lua', encoding='utf-8').read()
blk = src[src.index('ns.INSTANCE_INFO = {'):]; blk = blk[:blk.index('\n}')]
zids = [int(x) for x in re.findall(r'\[(\d+)\] = \{', blk)]
items = open('FORGEVER/ItemsData.lua', encoding='utf-8').read()
rewardQ = {}  # quêtes données comme source d'objets : q:zone:quête
for z, q in re.findall(r'q:(\d+):(\d+)', items): rewardQ.setdefault(int(z), set()).add(int(q))

def g(t, k): return t.get(k) if isinstance(t, dict) else None
# Zones « alias » d'une instance : zones où apparaissent ses boss dans QuestieDB (la base Questie numérote parfois autrement)
alias = {z: {z} for z in zids}
for z, npc in re.findall(r'd:(\d+):(\d+)', items):
    z, npc = int(z), int(npc)
    if z in alias and npc in N:
        for zz in (g(N[npc], 7) or {}):
            if isinstance(zz, int) and zz > 0: alias[z].add(zz)
        zz = g(N[npc], 9)
        if isinstance(zz, int) and zz > 0: alias[z].add(zz)
# Numéros de zone des quêtes dans QuestieDB (AreaTable) pour les instances qui en ont un autre
for z, a in ((721, 133), (1337, 1517), (1176, 978), (1477, 1417), (491, 1717)):
    alias[z].add(a)
zoneTo = {}
for z, al in alias.items():
    for a in al:
        if a not in zids or a == z: zoneTo.setdefault(a, set()).add(z)
# Suites de quêtes : parent = quête préalable (du même camp si possible), enfants = inverse
def facOf(q):
    low = (g(q, 6) or 0) & 0xFFFF
    if low == 0 or (low & 77 and low & 178): return ''
    return 'A' if low & 77 else ('H' if low & 178 else '')
def prereqs(q):
    out = []
    for k in (13, 12):
        for v in (g(q, k) or {}).values():
            if isinstance(v, int) and v in Q: out.append(v)
    return out
children = {}
for qid, q in Q.items():
    for p in prereqs(q): children.setdefault(p, []).append(qid)
def parentOf(qid):
    q = Q[qid]; f = facOf(q)
    ps = prereqs(q)
    for p in ps:
        if facOf(Q[p]) in ('', f) or f == '': return p
    return ps[0] if ps else None
def chainOf(qid):
    up, cur, seen = [], qid, {qid}
    while len(up) < 12:
        p = parentOf(cur)
        if p is None or p in seen: break
        up.insert(0, p); seen.add(p); cur = p
    down, cur = [], qid
    f = facOf(Q[qid])
    while len(down) < 12:
        ch = [c for c in children.get(cur, []) if c not in seen and (facOf(Q[c]) in ('', f) or f == '')]
        nxt = g(Q[cur], 22)
        if isinstance(nxt, int) and nxt in Q and nxt not in seen: ch.insert(0, nxt)
        if not ch: break
        cur = ch[0]; down.append(cur); seen.add(cur)
    full = up + [qid] + down
    return full if len(full) > 1 else []
def qname(i):
    return g(QF.get(i), 1) or g(Q[i], 1) or str(i)
def clean(x): return str(x).replace('|', '/').replace(';', ',').replace('~', '-').replace('"', "'").replace('\\', '')

# Quêtes de donjon que QuestieDB range ailleurs (tri de classe, zone du donneur, Rochenoire) ; objectif dans le donjon,
# vérifié avec les objectifs de QuestieDB et la liste de ForeverDungeons 0.24.1 (licence MIT), 20/12/2026
EXTRA_INST = {
    209: [1740],          # grand fragment de Soran'ruk (Ombrecroc)
    491: [1701, 1838],    # fiole de phlogiston (Roogug)
    719: [1442, 1740],
    796: [1951],
    1337: [1956],
    1477: [4143, 8232, 8236, 8253, 8257, 8413, 8418, 8422, 8425, 9053],
    1581: [373],
    1583: [6821],
    1584: [3906, 4262],
    2057: [7647, 8258],
    2557: [7631, 7643],
}
out = {}
for qid, q in Q.items():
    z = g(q, 17)
    zs = sorted(zoneTo.get(z, ())) if isinstance(z, int) else []
    for zz in zids:
        if qid in rewardQ.get(zz, ()) and zz not in zs: zs.append(zz)
    for zz, lst in EXTRA_INST.items():
        if qid in lst and zz not in zs: zs.append(zz)
    if not zs: continue
    races = g(q, 6) or 0
    low = races & 0xFFFF
    fac = '' if low == 0 or (low & 77 and low & 178) else ('A' if low & 77 else ('H' if low & 178 else ''))
    start = g(g(q, 2), 1); npc = start and g(start, 1)
    npcName, npcZone = '', ''
    if npc and npc in N:
        n = N[npc]; npcName = g(NF.get(npc), 1) or g(n, 1) or ''
        npcZone = g(n, 9) or ''
    pre = []
    for k in (12, 13):
        for v in (g(q, k) or {}).values():
            if isinstance(v, int): pre.append(v)
    nameEN = g(q, 1) or ''
    fr = QF.get(qid)
    name = g(fr, 1) or nameEN
    obj = g(g(fr, 2), 1) or g(g(q, 8), 1) or ''
    ch = chainOf(qid)
    chain = ';'.join(f"{c}~{clean(qname(c))}" for c in ch)
    # Anglais officiel du jeu (base de QuestieDB) pour l'interface en anglais : nom, objectif, PNJ, noms de la suite
    objEN = g(g(q, 8), 1) or ''
    npcEN = (g(N[npc], 1) or '') if npc and npc in N else ''
    chainEN = ';'.join(f"{c}~{clean(g(Q.get(c), 1) or str(c))}" for c in ch)
    rec = '|'.join(esc(x) for x in (qid, g(q, 5) or '', g(q, 4) or '', fac, npc or '', npcName, npcZone, ','.join(map(str, pre)), name, obj[:220])) + '|' + chain
    rec += '|' + '|'.join(esc(x) for x in (nameEN, objEN[:220], npcEN)) + '|' + chainEN
    for zz in zs: out.setdefault(zz, []).append((g(q, 5) or 0, rec))
lines = ['local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)', '',
         '-- Quêtes de chaque donjon et raid : niveau, niveau requis, camp, PNJ qui la donne (et sa zone), quêtes préalables,',
         '-- nom et objectif en français. Source : QuestieDB (WoW Forever, frFR), licence GPL-3.0.',
         '-- Généré par tools/gen_inst_quests.py. Ne pas modifier à la main.',
         '-- Champs : quête|niveau|requis|camp|pnj|nom du pnj|zone du pnj|préalables|nom|objectif|suite (quête~nom;…)',
         '--          |nom anglais|objectif anglais|pnj anglais|suite en anglais (interface en anglais, noms officiels du jeu)',
         'ns.INST_QUESTS = {']
total = 0
for zz in sorted(out):
    lines.append(f'  [{zz}] = {{')
    for _, rec in sorted(out[zz]):
        lines.append(f'    "{rec}",'); total += 1
    lines.append('  },')
lines.append('}')
open('FORGEVER_Quetes/InstQuestsData.lua', 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
print(len(out), 'instances,', total, 'quêtes')
