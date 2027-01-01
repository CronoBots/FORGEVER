#!/usr/bin/env python3
"""Remet à jour les lieux des quêtes avec la dernière QuestieDB Forever (GPL-3.0), sans refaire le relief.

  1. Depuis le dossier de QuestieDB :  lua <dépôt>/tools/relief/objectifs.lua <dépôt> support/Forever/Zones/areaIdToUiMapId.lua <sortie.tsv>
  2. python tools/completer_quetes.py <sortie.tsv> <UiMapAssignment.csv> <noms français des PNJ> <… des objets>
     (l10n/Forever/lookupNpcs/frFR.lua et lookupObjects/frFR.lua de QuestieDB)
  3. python tools/gen_camps.py <dossier des sources> <dossier de QuestieDB> (le camp des PNJ ajoutés)

Écrit FORGEVER_Quetes/ObjectifsData.lua en entier (même regroupement que tools/relief/gen.js) et ajoute à
ConfortQuetesData.lua les lieux « à rendre » qui manquent : lignes « ?x,y,PNJ,quêtes ». Ceux qui y sont déjà restent."""
import collections, csv, math, os, re, sys

TSV, ASSIGN, NPCFR, OBJFR = sys.argv[1:5]
ABC = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+-"
Z, CONT, ON = {}, {}, {}
for r in csv.DictReader(open(ASSIGN, encoding="utf-8")):
    m = int(r["UiMapID"])
    if m in (1414, 1415) and r["MapID"] in ("0", "1"): CONT[m] = (r["MapID"], float(r["Region_3"]), float(r["Region_0"]), float(r["Region_4"]), float(r["Region_1"]))
    if r["MapID"] in ("0", "1", "2991") and (1411 <= m <= 1458 or m in (2482, 2521, 2548, 2652)) and m not in (1414, 1415):
        ON[m] = r["MapID"]
        Z[m] = (float(r["Region_3"]), float(r["Region_0"]), float(r["Region_4"]), float(r["Region_1"]))

def half(v): return int(math.floor(v + 0.5))
def two(v): return ABC[v // 64] + ABC[v % 64]
def points(t): return [tuple(float(v) for v in p.split(",")) for p in t.split(";")]
def on_zone(m, pts):
    """Un lieu placé sur la carte d'un continent (Pyron, sous le mont Rochenoire) : le même, sur la plus petite zone qui le contient"""
    if m not in CONT: return [(m, pts)]
    c, n0, n1, w0, w1 = CONT[m]
    out = collections.defaultdict(list)
    for x, y in pts:
        n, w = n0 - y / 100 * (n0 - n1), w0 - x / 100 * (w0 - w1)
        ok = [z for z, b in Z.items() if ON[z] == c and b[1] < n < b[0] and b[3] < w < b[2]]
        if ok:
            z = min(ok, key=lambda k: (Z[k][0] - Z[k][1]) * (Z[k][2] - Z[k][3])); b = Z[z]
            out[z].append((round((b[2] - w) / (b[2] - b[3]) * 100, 2), round((b[0] - n) / (b[0] - b[1]) * 100, 2)))
    return list(out.items())
def places(m, pts):
    """Le plus dense d'abord, rayon 75 m ; les petits groupes à côté d'un gros ne servent pas."""
    n0, n1, w0, w1 = Z[m]
    left = [(x, y, n0 - y / 100 * (n0 - n1), w0 - x / 100 * (w0 - w1)) for x, y in pts]
    out = []
    while left and len(out) < 12:
        near = lambda a: [b for b in left if (a[2] - b[2]) ** 2 + (a[3] - b[3]) ** 2 < 5625]
        best = max(left, key=lambda a: len(near(a)))
        inside = near(best)
        left = [b for b in left if b not in inside]
        out.append((best[0], best[1], len(inside), max(math.hypot(best[2] - b[2], best[3] - b[3]) for b in inside)))
    return [p for p in out if p[2] * 4 >= out[0][2] or p[2] >= 6]

spots = collections.defaultdict(list) # (carte, quête, objectif) → points
lines, bosses, ends = collections.defaultdict(lambda: collections.defaultdict(list)), collections.defaultdict(list), []
for l in open(TSV, encoding="utf-8"):
    f = l.rstrip("\n").split("\t")
    if f[0] == "W":
        for m, pts in on_zone(int(f[4]), points(f[5])):
            if m in Z: spots[(m, int(f[1]), f[2] + f[3])] += pts
    elif f[0] == "D": bosses[int(f[1])].append(f"{f[2]}{f[3]}:{f[4]}")
    elif f[0] == "F": ends += [(int(f[1]), f[2], m, f[4], pts) for m, pts in on_zone(int(f[3]), points(f[5])) if m in Z]

for (m, q, key), pts in spots.items():
    lines[m][q].append(key + "".join(two(min(4095, half(x * 40.95))) + two(min(4095, half(y * 40.95))) + ABC[min(63, half(r / 5))] for x, y, _, r in places(m, pts)))

OUT = "FORGEVER_Quetes/ObjectifsData.lua"
old = open(OUT, encoding="utf-8", newline="").read()
nl = "\r\n" if "\r\n" in old else "\n"
old = old.replace("\r\n", "\n")
s = old[:old.index("ns.QUEST_SPOTS = {\n")] + "ns.QUEST_SPOTS = {\n"
for m in sorted(lines): s += f"  [{m}] = [[\n" + "".join(f"{q} {' '.join(lines[m][q])}\n" for q in sorted(lines[m]) if lines[m][q]) + "]],\n"
s += old[old.index("}\n-- En donjon"):old.index("ns.QUEST_BOSSES = {\n")] + "ns.QUEST_BOSSES = {\n"
s += "".join(f'  [{q}] = "{" ".join(bosses[q])}",\n' for q in sorted(bosses)) + "}\n"
open(OUT, "w", encoding="utf-8", newline="").write(s.replace("\n", nl))

# À rendre : seulement les quêtes sans aucun lieu
PINS, FR = "FORGEVER_Quetes/ConfortQuetesData.lua", "FORGEVER_Quetes/ConfortQuetesFRData.lua"
s = open(PINS, encoding="utf-8", newline="").read(); nl = "\r\n" if "\r\n" in s else "\n"; s = s.replace("\r\n", "\n")
have = {int(q) for l in re.findall(r"^\?[\d.]+,[\d.]+,o?\d+,([\d/]+)$", s, re.M) for q in l.split("/")}
add, names = collections.defaultdict(list), {}
for q, who, m, name, pts in ends:
    if q in have: continue
    names[who] = name
    for x, y, _, _ in places(m, pts)[:4]: add[(m, round(x, 1), round(y, 1), who)].append(q)
by = collections.defaultdict(list)
for (m, x, y, who), qs in sorted(add.items()): by[m].append(f"?{x},{y},{who},{'/'.join(map(str, sorted(set(qs))))}\n")
new = 0
for m, l in by.items():
    i = s.find(f"\n  [{m}] = [[\n")
    if i >= 0:
        j = s.index("]],\n", i); s = s[:j] + "".join(l) + s[j:]
    else:
        j = s.index("}\n-- Noms anglais"); s = s[:j] + f"  [{m}] = [[\n" + "".join(l) + "]],\n" + s[j:]; new += 1
def fill(text, table, found):
    """Ajoute « numéro=nom » à une table de noms, rangée comme le fait gen_confort_quests.py"""
    i = text.index(f"ns.{table} = [[\n") + len(f"ns.{table} = [[\n"); j = text.index("]]", i)
    rows = dict(r.split("=", 1) for r in text[i:j].strip("\n").split("\n"))
    for k, v in found.items(): rows.setdefault(k, v.replace("]]", "] ]").replace("=", "-"))
    order = sorted(rows, key=lambda k: (k != "0", k[0] == "o", int(k.lstrip("o"))))
    return text[:i] + "".join(f"{k}={rows[k]}\n" for k in order) + text[j:]
open(PINS, "w", encoding="utf-8", newline="").write(fill(s, "CONFORT_QUEST_GIVERS", names).replace("\n", nl))
def french(path):
    out = {}
    for l in open(path, encoding="utf-8"):
        m = re.match(r'^\s*\[(\d+)\] = \{?(["\'])((?:\\.|(?!\2).)*)\2', l)
        if m: out[m.group(1)] = re.sub(r"\\(.)", r"\1", m.group(3)).strip()
    return out
NF, OF = french(NPCFR), french(OBJFR)
found = {k: (OF if k[0] == "o" else NF).get(k.lstrip("o")) for k in names}
t = open(FR, encoding="utf-8", newline="").read(); nl = "\r\n" if "\r\n" in t else "\n"
open(FR, "w", encoding="utf-8", newline="").write(fill(t.replace("\r\n", "\n"), "CONFORT_QUEST_GIVERS_FR", {k: v for k, v in found.items() if v and v != names[k]}).replace("\n", nl))
print("objectifs :", sum(len(k) for v in lines.values() for k in v.values()), "· à rendre ajoutées :", len({q for v in add.values() for q in v}), "en", len(add), "lieux,", new, "cartes neuves · personnages", len(names), "dont en français", sum(1 for v in found.values() if v))
