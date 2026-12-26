#!/usr/bin/env python3
"""Génère FORGEVER_Monstres/TrajetsData.lua : la ronde des monstres qui patrouillent (ceux des listes de zone et les rares), pour
la tracer sur la carte à la demande (Trajets.lua).

Usage : python -X utf8 tools/gen_trajets.py <classic-db de cMaNGOS .sql.gz> <dossier des CSV du client>
  classic-db (cMaNGOS, GPL-3) : creature (où apparaît chaque individu), creature_movement (sa ronde, point par point),
                                creature_movement_template (ronde commune à tous les individus d'un monstre)
  CSV (wago.tools, wowf)      : UiMapAssignment (le rectangle de chaque carte dans le monde)
Gardés : les monstres de MonstresZoneData.lua et de RaresData.lua. Chaque ronde est posée sur la carte de zone où
l'individu apparaît, en pourcentage, allégée (les points alignés sautent ; un tronçon parcouru deux fois n'est noté
qu'une fois)."""
import csv, gzip, os, re, sys
from collections import defaultdict

sql, client = sys.argv[1:3]
here = os.path.dirname(os.path.abspath(__file__))
TOL = 0.12      # (en pourcentage de la carte : un point plus près que ça de la ligne saute)
MAX_PATHS = 12  # (individus tracés au plus par monstre et par carte : au-delà, la carte devient illisible)

zone = open(os.path.join(here, "..", "FORGEVER_Monstres", "MonstresZoneData.lua"), encoding="utf-8").read()
maps_of = defaultdict(set)  # monstre -> cartes où il est listé
for mp, text in re.findall(r'^  \[(\d+)\] = "(.*)",$', zone, re.M):
    for ids in re.findall(r"\|([\d,]+)\|\d*(?:\\n|$)", text):
        for i in ids.split(","):
            maps_of[int(i)].add(int(mp))
rares = open(os.path.join(here, "..", "FORGEVER_Rares", "RaresData.lua"), encoding="utf-8").read()
for i, places in re.findall(r'^  \[(\d+)\] = \{.*?"(\d+:[^"]*)", "[^"]*" \},$', rares, re.M):
    for mp in re.findall(r"(?:^|\|)(\d+):", places):
        maps_of[int(i)].add(int(mp))

# Rectangle de chaque carte de zone dans le monde : [continent] -> (carte, minX, minY, maxX, maxY)
rect = {}
for r in csv.DictReader(open(os.path.join(client, "UiMapAssignment.csv"), encoding="utf-8")):
    mp = int(r["UiMapID"])
    if int(r["OrderIndex"]) == 0 and mp not in rect and float(r["Region_3"]) > float(r["Region_0"]):
        rect[mp] = (int(r["MapID"]), float(r["Region_0"]), float(r["Region_1"]), float(r["Region_3"]), float(r["Region_4"]))


def to_map(mp, wx, wy):
    _, x0, y0, x1, y1 = rect[mp]
    return (y1 - wy) / (y1 - y0) * 100, (x1 - wx) / (x1 - x0) * 100


cols, cur, ins = {}, None, None
cre, by_guid, by_entry = {}, defaultdict(list), defaultdict(lambda: defaultdict(list))
for l in gzip.open(sql, "rt", encoding="utf-8", errors="replace"):
    m = re.match(r"CREATE TABLE `(\w+)`", l)
    if m:
        cur = m[1]; cols[cur] = []
        continue
    if cur:
        m = re.match(r"\s+`(\w+)` ", l)
        if m:
            cols[cur].append(m[1])
            continue
        if l.startswith(")"):
            cur = None
    m = re.match(r"INSERT INTO `(\w+)` (?:\([^)]*\) )?VALUES", l)
    if m:
        ins = m[1]; l = l[m.end():]
    elif not l.startswith("("):
        continue
    if ins in ("creature", "creature_movement", "creature_movement_template"):
        for r in re.findall(r"\(((?:[^()']|'(?:[^'\\]|\\.|'')*')*)\)", l):
            f = dict(zip(cols[ins], re.findall(r"'(?:[^'\\]|\\.|'')*'|[^,]+", r)))
            if ins == "creature":
                if int(f["id"]) in maps_of:
                    cre[int(f["guid"])] = (int(f["id"]), int(f["map"]), float(f["position_x"]), float(f["position_y"]))
            elif ins == "creature_movement":
                by_guid[int(f["Id"])].append((int(f["Point"]), float(f["PositionX"]), float(f["PositionY"])))
            else:
                by_entry[int(f["Entry"])][int(f["PathId"])].append((int(f["Point"]), float(f["PositionX"]), float(f["PositionY"])))


def thin(pts):
    """Douglas-Peucker : garde les points qui font la forme"""
    if len(pts) < 3:
        return pts
    (ax, ay), (bx, by) = pts[0], pts[-1]
    dx, dy = bx - ax, by - ay
    n = (dx * dx + dy * dy) ** 0.5
    far, at = 0, 0
    for i in range(1, len(pts) - 1):
        px, py = pts[i]
        d = abs(dx * (ay - py) - dy * (ax - px)) / n if n > 0 else ((px - ax) ** 2 + (py - ay) ** 2) ** 0.5
        if d > far:
            far, at = d, i
    if far <= TOL:
        return [pts[0], pts[-1]]
    return thin(pts[:at + 1])[:-1] + thin(pts[at:])


def shape(world, mp):
    """La ronde d'un individu : « x,y x,y…/x,y… » — des morceaux, chaque tronçon tracé une seule fois"""
    pts = [to_map(mp, x, y) for _, x, y in sorted(world)]
    # (arrivé au dernier point, il repart vers le premier)
    if len(pts) > 2 and ((pts[0][0] - pts[-1][0]) ** 2 + (pts[0][1] - pts[-1][1]) ** 2) ** 0.5 > 0.5:
        pts.append(pts[0])
    names, last = [], None
    for x, y in thin(pts):
        n = "%.1f,%.1f" % (x, y)
        if n != last:
            names.append(n); last = n
    # (un aller-retour repasse sur les mêmes tronçons : ils ne sont notés qu'une fois)
    seen, pieces, cur = set(), [], []
    for a, b in zip(names, names[1:]):
        key = (a, b) if a < b else (b, a)
        if key in seen:
            if len(cur) > 1:
                pieces.append(cur)
            cur = []
            continue
        seen.add(key)
        cur = cur or [a]
        cur.append(b)
    if len(cur) > 1:
        pieces.append(cur)
    return "/".join(" ".join(c) for c in pieces) if pieces else None


paths, stat = defaultdict(lambda: defaultdict(list)), defaultdict(int)
for guid, (entry, cont, sx, sy) in sorted(cre.items()):
    world = by_guid.get(guid)
    if not world and entry in by_entry:
        world = by_entry[entry].get(0) or next(iter(by_entry[entry].values()))
    if not world or len(world) < 2:
        continue
    # (la carte de zone, parmi celles où il est listé, qui contient le plus de sa ronde ; une ronde qui sort de la
    # carte — données d'un autre continent, erreur de la base — est écartée)
    def inside(m):
        _, x0, y0, x1, y1 = rect[m]
        return sum(1 for _, x, y in world if x0 <= x <= x1 and y0 <= y <= y1)
    cands = [m for m in sorted(maps_of[entry]) if m in rect and rect[m][0] == cont]
    mp = max(cands, key=inside, default=None)
    if not mp or inside(mp) < len(world):
        stat["rondes hors de leurs cartes, écartées"] += 1
        continue
    s = shape(world, mp)
    if s and s not in paths[entry][mp]:
        paths[entry][mp].append(s)

out = ["local ADDON, ns = \"FORGEVER\", FORGEVER_NS -- (module Monstres : la table partagée de FORGEVER, Data.lua)", "",
       "-- Rondes des monstres qui patrouillent. Généré par tools/gen_trajets.py : ne pas modifier à la main.",
       "-- Source : classic-db de cMaNGOS (GPL-3.0, github.com/cmangos/classic-db : valeurs de Classic), voir NOTICE.md.",
       "-- [monstre] = « carte:x,y x,y…/x,y…;x,y x,y…|carte:… » : une ronde par individu (en morceaux quand elle se",
       "-- recoupe), en pourcentage de la carte",
       "ns.MOB_PATHS = {"]
for entry in sorted(paths):
    parts = []
    for mp in sorted(paths[entry]):
        keep = paths[entry][mp][:MAX_PATHS]
        stat["rondes"] += len(keep); stat["rondes en trop, écartées"] += len(paths[entry][mp]) - len(keep)
        stat["points"] += sum(len(re.findall(r"[ /]", p)) + 1 for p in keep)
        parts.append("%d:%s" % (mp, ";".join(keep)))
    out.append('  [%d] = "%s",' % (entry, "|".join(parts)))
    stat["monstres"] += 1
out.append("}")
open(os.path.join(here, "..", "FORGEVER_Monstres", "TrajetsData.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
print(dict(stat))
