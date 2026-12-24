#!/usr/bin/env python3
"""Génère FORGEVER_Rares/BancsData.lua : les bancs de poissons du monde (où ils peuvent apparaître, ce qu'on y pêche).

Usage : python tools/gen_bancs.py <classic-db .sql.gz> <dossier des CSV du client> [dossier QuestieDB]
  classic-db de cMaNGOS (GPL-3.0, github.com/cmangos/classic-db) : objets de type « trou de pêche » (25), leurs
    positions dans le monde et leur butin. Valeurs de Classic : aucun relevé fait sur Forever n'existe pour les bancs.
  CSV (wago.tools, wowf) : UiMap, UiMapAssignment (bornes de chaque carte de zone), ItemSparse (les objets existent).
  QuestieDB (GPL-3.0) : contrôle (ses bancs doivent retomber sur les nôtres), et ses points en plus là où classic-db
    n'en a aucun pour cette sorte sur cette carte (les bancs de la côte des Tarides).
Position du monde → carte : x carte = (max Y − y) / (max Y − min Y), y carte = (max X − x) / (max X − min X), dans la
zone dont le centre est le plus proche (les rectangles des cartes se chevauchent)."""
import csv, gzip, os, re, sys
from collections import defaultdict

sql, client = sys.argv[1:3]
questie = sys.argv[3] if len(sys.argv) > 3 else None
csv.field_size_limit(10 ** 9)
table = lambda n: csv.DictReader(open(os.path.join(client, n + ".csv"), encoding="utf-8"))


def tuples(line):
    """Les lignes d'un INSERT : listes de valeurs (texte ou nombre)"""
    i, n = line.index("VALUES") + 6, len(line)
    while i < n:
        if line[i] != "(":
            i += 1
            continue
        i += 1
        row, cur, quoted = [], [], False
        while True:
            c = line[i]
            if quoted:
                if c == "\\":
                    cur.append(line[i + 1]); i += 2; continue
                if c == "'":
                    quoted = False
                else:
                    cur.append(c)
            elif c == "'":
                quoted = True
            elif c == ",":
                row.append("".join(cur)); cur = []
            elif c == ")":
                row.append("".join(cur)); i += 1
                break
            else:
                cur.append(c)
            i += 1
        yield row


cols, rows = {}, defaultdict(list)
WANT = ("gameobject", "gameobject_template", "gameobject_loot_template")
with gzip.open(sql, "rt", encoding="utf-8", errors="replace") as f:
    cur = None
    for l in f:
        m = re.match(r"CREATE TABLE `(\w+)`", l)
        if m:
            cur = m[1] if m[1] in WANT else None
            if cur:
                cols[cur] = []
            continue
        if cur and l.lstrip().startswith("`"):
            cols[cur].append(re.match(r"\s*`(\w+)`", l)[1])
            continue
        if l.startswith(")"):
            cur = None
        m = re.match(r"INSERT INTO `(\w+)` VALUES", l)
        if m and m[1] in WANT:
            rows[m[1]].extend(tuples(l))
col = lambda t, name: cols[t].index(name)

# --- Sortes de bancs : objets de type 25, et ce qu'on y pêche -----------------------------------------------------
T = "gameobject_template"
raw_holes = {}
for r in rows[T]:
    if r[col(T, "type")] == "25":
        raw_holes[int(r[col(T, "entry")])] = (r[col(T, "name")], int(r[col(T, "data1")]))
L = "gameobject_loot_template"
loot = defaultdict(list)
for r in rows[L]:
    ref = int(r[col(L, "mincountOrRef")])
    if ref > 0:
        loot[int(r[col(L, "entry")])].append((int(r[col(L, "item")]), abs(float(r[col(L, "ChanceOrQuestChance")]))))
items = {int(r["ID"]) for r in table("ItemSparse")}
# Herbes (classe 7, sous-classe 9) : un « banc » qui donne une herbe est un objet d'essai (180184, pacifique à 100 %)
HERBS = {int(r["ID"]) for r in table("Item") if r.get("ClassID") == "7" and r.get("SubclassID") == "9"}


def loot_of(lid):
    got = sorted(((it, ch) for it, ch in loot.get(lid, ()) if it in items), key=lambda v: (-v[1], v[0]))[:3]
    return tuple(got)


# Une sorte = un nom ET un butin : les épaves de chaque tranche de niveau gardent leur propre coffre. Écartés : les objets
# d'essai (butin d'herbes) et ceux d'une autre extension (numéro au-delà de 182000).
holes = {}
for e, (name, lid) in raw_holes.items():
    lo = loot_of(lid)
    if e >= 182000 or (lo and lo[0][0] in HERBS):  # (l'algue étrangleuse, en second, est un vrai butin de banc)
        continue
    holes[e] = (name, lo)

# --- Cartes de zone : bornes dans le monde -----------------------------------------------------------------------
zone_maps = {int(r["ID"]) for r in table("UiMap") if r.get("Type") == "3"}
boxes = defaultdict(list)  # continent → (carte, minX, minY, maxX, maxY)
AREA = {}
for r in table("UiMapAssignment"):
    mp = int(r["UiMapID"])
    if mp in zone_maps and r["UiMin_0"] == "0" and r["UiMax_0"] == "1" and r["UiMin_1"] == "0" and r["UiMax_1"] == "1":
        if r["AreaID"] != "0":
            AREA.setdefault(int(r["AreaID"]), mp)
        box = (mp, float(r["Region_0"]), float(r["Region_1"]), float(r["Region_3"]), float(r["Region_4"]))
        if box not in boxes[int(r["MapID"])]:
            boxes[int(r["MapID"])].append(box)


def place(cont, x, y):
    best = None
    for mp, x0, y0, x1, y1 in boxes.get(cont, ()):
        if x0 <= x <= x1 and y0 <= y <= y1:
            mx, my = (y1 - y) / (y1 - y0) * 100, (x1 - x) / (x1 - x0) * 100
            far = max(abs(mx - 50), abs(my - 50))
            if not best or far < best[0]:
                best = (far, mp, mx, my)
    return best and best[1:]


G = "gameobject"
spots = defaultdict(lambda: defaultdict(list))  # carte → nom → points
lost = 0
for r in rows[G]:
    e = int(r[col(G, "id")])
    if e in holes and r[col(G, "map")] in ("0", "1"):
        p = place(int(r[col(G, "map")]), float(r[col(G, "position_x")]), float(r[col(G, "position_y")]))
        if p:
            spots[p[0]][holes[e]].append((p[1], p[2]))
        else:
            lost += 1

# --- QuestieDB : contrôle, et points en plus ------------------------------------------------------------------------
names = set(holes.values())
added = 0
if questie:
    s = open(os.path.join(questie, "data", "Forever", "foreverObjectDB.lua"), encoding="utf-8").read()
    ok = bad = 0
    extra = defaultdict(lambda: defaultdict(list))
    for m in re.finditer(r'^\[(\d+)\] = \{"([^"]*)",(.*)$', s, re.M):
        kind = holes.get(int(m[1]))
        if not kind or kind[0] != m[2]:
            continue
        m = (None, kind, m[3])
        for z, pts in re.findall(r"\[(\d+)\]=\{((?:\{[^{}]*\},?)+)\}", m[2]):
            mp = AREA.get(int(z))
            if not mp:
                continue
            for x, y in re.findall(r"\{([\d.]+),([\d.]+)\}", pts):
                x, y = float(x), float(y)
                if spots.get(mp, {}).get(m[1]):
                    near = any((x - a) ** 2 + (y - b) ** 2 < 2.25 for a, b in spots[mp][m[1]])
                    ok, bad = ok + near, bad + (not near)
                else:
                    extra[mp][m[1]].append((x, y))
    print("contrôle QuestieDB : %d points retrouvés à moins de 1,5 de carte, %d non" % (ok, bad))
    if ok < 5 * max(1, bad):
        sys.exit("ÉCHEC : la conversion des positions ne retombe pas sur les relevés de QuestieDB")
    for mp, d in extra.items():
        for n, p in d.items():
            spots[mp][n].extend(p); added += len(p)

# Sortes : tous les trous de pêche connus (un banc pêché en jeu se reconnaît à son numéro) ; butin : les trois objets
# les plus fréquents
kinds = sorted(names)
kind_loot = {n: list(n[1]) for n in kinds}

lines, total = [], 0
for mp in sorted(spots):
    parts = []
    for n in kinds:
        keep = []
        for a in spots[mp].get(n, ()):
            if all((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 > 1 for b in keep):
                keep.append(a)
        if keep:
            parts.append("%d:%s" % (kinds.index(n) + 1, ";".join("%g,%g" % (round(x, 1), round(y, 1)) for x, y in keep)))
            total += len(keep)
    lines.append('  [%d] = "%s",' % (mp, "|".join(parts)))

lua = lambda s: '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'
text = """local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Rares : la table partagée de FORGEVER, Data.lua)

-- Bancs de poissons du monde. Généré par tools/gen_bancs.py : ne pas modifier à la main.
-- Sources : cMaNGOS classic-db (GPL-3.0, github.com/cmangos/classic-db) : positions et butin de Classic ; QuestieDB
-- (GPL-3.0) : quelques points en plus. Jamais relevés sur Forever. Un banc n'est pas toujours là : ce sont les endroits
-- où il peut apparaître.
-- Sortes : { nom anglais, « objet:chance en %% » (les trois plus fréquents ; vide : butin pas connu) }
ns.FISH_POOL_KINDS = {
%s
}
-- [carte] = « sorte:x,y;x,y|… »
ns.FISH_POOLS = {
%s
}
-- Numéro de l'objet du jeu → sorte (pour reconnaître le banc où tu viens de pêcher)
ns.FISH_POOL_IDS = { %s }
""" % ("\n".join("  { %s, %s }," % (lua(n[0]), lua(",".join("%d:%d" % (i, round(c)) for i, c in kind_loot[n]))) for n in kinds), "\n".join(lines),
       ", ".join("[%d] = %d" % (e, kinds.index(holes[e]) + 1) for e in sorted(holes)))
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "FORGEVER_Rares", "BancsData.lua")
open(path, "w", encoding="utf-8", newline="\n").write(text)
print(os.path.normpath(path), len(text) // 1024, "Ko ·", len(kinds), "sortes ·", len(lines), "cartes ·", total, "points (dont", added, "de QuestieDB) · hors carte :", lost)
for n in kinds:
    print("  ", n[0], kind_loot[n], sum(len(m.get(n, ())) for m in spots.values()))
