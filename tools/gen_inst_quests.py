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
# Relecture avant suppression de l'ancien journal des donjons (20/12/2026) : quêtes faites dans le donjon que la page
# n'avait pas (objectifs QuestieDB) : armures de guerrier (Tranchebauge), esprit troublé (temple), tesson de gangrevigne,
# fragments du passé et sang de satyre (Hache-tripes), épreuve de droiture du paladin (Mortemines, Brassenoire, Ombrecroc)
for zz, lst in {491: [1782, 1848], 1477: [8417], 2557: [5526, 5247, 7581], 1581: [1806], 719: [1806], 209: [1806]}.items():
    EXTRA_INST.setdefault(zz, []).extend(lst)
# Classe d'une quête de classe (champ 16) : masque de classes de QuestieDB
CLASS_BITS = ((1, 'WARRIOR'), (2, 'PALADIN'), (4, 'HUNTER'), (8, 'ROGUE'), (16, 'PRIEST'), (64, 'SHAMAN'), (128, 'MAGE'),
              (256, 'WARLOCK'), (1024, 'DRUID'))
def classesOf(q):
    m = g(q, 7) or 0
    if not isinstance(m, int) or m <= 0: return ''
    l = [c for b, c in CLASS_BITS if m & b]
    return ','.join(l) if len(l) < len(CLASS_BITS) else ''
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
    cls = classesOf(q)
    if cls: rec += '|' + cls  # (quête de classe : montrée à ces classes seulement)
    for zz in zs: out.setdefault(zz, []).append((g(q, 5) or 0, rec))
lines = ['local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)', '',
         '-- Quêtes de chaque donjon et raid : niveau, niveau requis, camp, PNJ qui la donne (et sa zone), quêtes préalables,',
         '-- nom et objectif en français. Source : QuestieDB (WoW Forever, frFR), licence GPL-3.0.',
         '-- Généré par tools/gen_inst_quests.py. Ne pas modifier à la main.',
         '-- Champs : quête|niveau|requis|camp|pnj|nom du pnj|zone du pnj|préalables|nom|objectif|suite (quête~nom;…)',
         '--          |nom anglais|objectif anglais|pnj anglais|suite en anglais (interface en anglais, noms officiels du jeu)',
         '--          |classes (quête de classe : WARRIOR,PALADIN… ; rien pour toutes)',
         'ns.INST_QUESTS = {']
total = 0
for zz in sorted(out):
    lines.append(f'  [{zz}] = {{')
    for _, rec in sorted(out[zz]):
        lines.append(f'    "{rec}",'); total += 1
    lines.append('  },')
lines.append('}')
# Réputation demandée pour prendre la quête (QuestieDB requiredMinRep : faction, points ; 3000 amical, 9000 honoré,
# 21000 révéré, 42000 exalté, en dessous neutre) : « faction:points », pour la fiche de la quête
reps = {}
for zz in out:
    for _, rec in out[zz]:
        qid = int(rec.split('|', 1)[0]); r = g(Q.get(qid), 19)
        if isinstance(r, dict) and r.get(1): reps[qid] = f"{r[1]}:{r.get(2) or 0}"
lines += ['', '-- Réputation demandée pour prendre la quête : « faction:points » (QuestieDB requiredMinRep)', 'ns.QUEST_REP = {']
lines += [f'  [{q}] = "{reps[q]}",' for q in sorted(reps)]
lines.append('}')
open('FORGEVER_Quetes/InstQuestsData.lua', 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
print(len(out), 'instances,', total, 'quêtes')

# Quêtes de la vallée d'Alterac (page JcJ, module FORGEVER_JcJ) : quêtes à faire une fois, par camp, dans l'ordre de leurs
# suites (QuestieDB : objectifs, suites ; la liste suit les quêtes de la vallée qu'on rend une fois, sans les quêtes de
# Korrak retirées du jeu ni les remises répétables de composants). Relecture du 20/12/2026.
AV = {
    'A': [7261, 7162, 7168, 7169, 7170, 7171, 7172, 7221, 7141, 8271, 7081, 7102, 7121, 7122, 7223, 7282, 7301, 7367, 8375],
    'H': [7241, 7161, 7163, 7164, 7165, 7166, 7167, 7222, 7142, 8272, 7082, 7101, 7123, 7124, 7224, 7281, 7302, 7368, 8369],
}
av_lines = []
for fac, lst in AV.items():
    for qid in lst:
        q = Q.get(qid)
        if not q:
            print('vallée d\'Alterac : quête absente de QuestieDB', qid); continue
        fr = QF.get(qid)
        name, nameEN = g(fr, 1) or g(q, 1) or '', g(q, 1) or ''
        obj, objEN = g(g(fr, 2), 1) or g(g(q, 8), 1) or '', g(g(q, 8), 1) or ''
        start = g(g(q, 2), 1); npc = start and g(start, 1)
        npcName = (g(NF.get(npc), 1) or g(N[npc], 1) or '') if npc and npc in N else ''
        npcEN = (g(N[npc], 1) or '') if npc and npc in N else ''
        pre = [v for k in (12, 13) for v in (g(q, k) or {}).values() if isinstance(v, int)]
        ch = [c for c in chainOf(qid) if c in lst]
        chain = ';'.join(f"{c}~{clean(qname(c))}" for c in ch) if len(ch) > 1 else ''
        chainEN = ';'.join(f"{c}~{clean(g(Q.get(c), 1) or str(c))}" for c in ch) if len(ch) > 1 else ''
        rec = '|'.join(esc(x) for x in (qid, g(q, 5) or '', g(q, 4) or '', fac, npc or '', npcName, '', ','.join(map(str, pre)), name, obj[:220])) + '|' + chain
        rec += '|' + '|'.join(esc(x) for x in (nameEN, objEN[:220], npcEN)) + '|' + chainEN
        av_lines.append(f'  "{rec}",')
open('FORGEVER_JcJ/AlteracQuestsData.lua', 'w', encoding='utf-8').write('\n'.join([
    'local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module JcJ : la table partagée de FORGEVER, Data.lua)', '',
    "-- Quêtes de la vallée d'Alterac à faire une fois, par camp, dans l'ordre (page JcJ). Même format que les quêtes",
    '-- des donjons (FORGEVER_Quetes/InstQuestsData.lua). Source : QuestieDB (WoW Forever, frFR), licence GPL-3.0.',
    '-- Généré par tools/gen_inst_quests.py. Ne pas modifier à la main.',
    'ns.ALTERAC_QUESTS = {'] + av_lines + ['}']) + '\n')
print(len(av_lines), "quêtes de la vallée d'Alterac")
