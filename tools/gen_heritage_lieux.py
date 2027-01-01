#!/usr/bin/env python3
"""Génère FORGEVER_Heritage/LieuxData.lua : où se trouve chaque lieu à découvrir des défis d'exploration, et le donjon ou
le raid de chaque critère des défis de donjons et de raids.

Usage : python -X utf8 tools/gen_heritage_lieux.py <dossier des tables>
Source : tables du client WoW Forever exportées par wago.tools (produit wowf) : Achievement, CriteriaTree, Criteria,
WorldMapOverlay, UiMapXMapArt. Un critère « découvrir » (genre 43) vise un calque de la carte (WorldMapOverlay) ; sa place
est le centre du rectangle que la souris survole. Les critères visent l'ancien dessin des cartes : le lieu est retrouvé
par son numéro de zone sur le dessin actuel, et les deux places doivent tomber au même endroit. Un lieu sans rectangle
prend le centre de son image ; un lieu qui a un maître de vol prend la place exacte de celui-ci (FORGEVER/LieuxData.lua)."""
import csv, os, re, sys
from collections import Counter, defaultdict

def table(name): return list(csv.DictReader(open(os.path.join(sys.argv[1], name + '.csv'), encoding='utf-8')))

crit = {c['ID']: c for c in table('Criteria')}
kids = defaultdict(list)
for t in table('CriteriaTree'): kids[t['Parent']].append(t)
for l in kids.values(): l.sort(key=lambda t: int(t['OrderIndex']))
ach = {a['ID']: a for a in table('Achievement')}
overlays = {o['ID']: o for o in table('WorldMapOverlay')}
maps = {r['UiMapArtID']: int(r['UiMapID']) for r in table('UiMapXMapArt') if r['PhaseID'] == '0'}
def areas(o): return [o[f'AreaID_{i}'] for i in range(4) if o[f'AreaID_{i}'] != '0']
def center(o):
    l, r, t, b = (int(o['HitRect' + k]) for k in ('Left', 'Right', 'Top', 'Bottom'))
    return None if r <= l or b <= t else ((l + r) / 2 / 10.02, (t + b) / 2 / 6.68)
def picture(o): # (l'image peut dépasser du bord de la carte)
    x, y, w, h = (int(o[k]) for k in ('OffsetX', 'OffsetY', 'TextureWidth', 'TextureHeight'))
    return ((x + min(1002, x + w)) / 2 / 10.02, (y + min(668, y + h)) / 2 / 6.68)
flight = {}
for m in re.finditer(r'\{\d+,(\d+),([\d.]+),([\d.]+),"[AH]+",(\d+),"', open('FORGEVER/LieuxData.lua', encoding='utf-8').read()):
    flight[(int(m[1]), m[4])] = (float(m[2]), float(m[3]))
# Kharanos : son rectangle est à l'envers dans la table ; Ragnar, donneur de quêtes du village (ConfortQuetesData.lua)
FIX = {'505': (1426, 46.8, 52.4)}
now = defaultdict(list)
for o in overlays.values():
    if o['UiMapArtID'] in maps:
        for a in areas(o): now[a].append(o)

places, count, far = {}, 0, []
for a in sorted(ach.values(), key=lambda a: int(a['ID'])):
    if a['Category'] not in ('14777', '14778'): continue
    found, rows = Counter(), []
    for t in kids[a['Criteria_tree']]:
        c = crit[t['CriteriaID']]
        assert c['Type'] == '43', (a['ID'], t)
        o = overlays[c['Asset']]
        same = [n for z in areas(o) for n in now[z]]
        found.update(maps[n['UiMapArtID']] for n in same)
        rows.append((c['ID'], o, same))
    uimap, out = found.most_common(1)[0][0], []
    for cid, o, same in rows:
        p = center(o)
        for n in same:
            q = center(n)
            if maps[n['UiMapArtID']] == uimap and p and q and abs(p[0] - q[0]) + abs(p[1] - q[1]) > 1: far.append((a['ID'], cid, p, q))
        p = p or picture(o)
        for z in areas(o): p = flight.get((uimap, z), p)
        if cid in FIX: assert FIX[cid][0] == uimap; p = FIX[cid][1:]
        assert 0 < p[0] < 100 and 0 < p[1] < 100, (a['ID'], cid, p)
        out.append(f'{cid}:{p[0]:.1f},{p[1]:.1f}')
        count += 1
    places[int(a['ID'])] = f"{uimap};{';'.join(out)}"
assert not far, far

# Donjons : le critère est la mort du dernier boss ; numéro de l'instance dans FORGEVER (Horde / Alliance si elle change)
BOSS = {
    '250657': 16611, '3654': 718, '639': 1581, '4275': 209, '260326': 16732, '246020': 16544, '4829': 719, '7800': 721, '260243': 16550,
    '4543': 9007961, '6487': 9007962, '3975': 9007963, '3976': 9007964, '4421': 491, '258968': 16842, '7358': 722, '2748': 1337, '7267': 1176,
    '12201': 2100, '255702': 16620, '5709': 1477, '9019': 1584, '247234': 16554, '9568': 9015831, '10363': 9015832, '1853': 2057,
    '10813': 9020171, '10440': 9020172, '11492': 9025571, '11501': 9025573, '11496': 9025572, '261809': 16667 }
DUNGEONS = {'19213': '2437/16919', '117733': '2437/16919', '119884': '9020171'} # (Ragefeu ou salle des Thanes ; Stratholme vivant : rencontre 478)
for i in ('62031', '62032', '62033', '64016', '64017', '64018'):
    for t in kids[ach[i]['Criteria_tree']]:
        c = crit[t['CriteriaID']]
        if c['ID'] not in DUNGEONS:
            assert c['Type'] == '0', (i, t)
            DUNGEONS[c['ID']] = str(BOSS[c['Asset']])
RAIDS = {'684': 2159, '64030': 2159, '62034': 16597, '64019': 16597, '62035': 16871, '64020': 16871}

path = 'FORGEVER_Heritage/LieuxData.lua'
with open(path, 'w', encoding='utf-8', newline='\n') as f:
    f.write('''local ADDON, ns = "FORGEVER", FORGEVER_NS

-- Défis d'héritage : où aller. Tables du client WoW Forever, générées par tools/gen_heritage_lieux.py. Ne pas modifier à la main.
-- [défi d'exploration] = "carte;critère:x,y;…"
ns.HER_PLACES = {
''')
    for i, v in places.items(): f.write(f'  [{i}] = "{v}",\n')
    f.write('}\n-- [critère « terminer un donjon »] = instance, ou { Horde, Alliance }\nns.HER_DUNGEONS = {\n')
    for k in sorted(DUNGEONS, key=int):
        v = DUNGEONS[k]
        f.write(f"  [{k}] = {'{ ' + v.replace('/', ', ') + ' }' if '/' in v else v},\n")
    f.write('}\n-- [défi de raid] = instance\nns.HER_RAIDS = { ' + ', '.join(f'[{k}] = {v}' for k, v in RAIDS.items()) + ' }\n')
print('zones', len(places), 'lieux', count, 'taille', os.path.getsize(path))
