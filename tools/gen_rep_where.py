#!/usr/bin/env python3
"""Génère FORGEVER_Quetes/ReputationsOuData.lua : pour chaque objet à apporter du guide des réputations
(FORGEVER_Quetes/ReputationsGuideData.lua), à qui on le rend et d'où il vient.

Usage : python -X utf8 tools/gen_rep_where.py <classic-db .sql.gz de cMaNGOS> <dossier QuestieDB>
À lancer après tools/gen_rep_guide.py (il lit le fichier que celui-ci écrit).
Sources (GPL-3) : cMaNGOS classic-db (butin des créatures, marchands, à qui se rend une quête de Classic) ;
QuestieDB Forever (où sont les PNJ, qui rend quelle quête, noms français). La carte d'une zone est reprise des PNJ
que l'addon connaît déjà (ComposantsData.lua, RecipeSourcesData.lua : même zone, même carte)."""
import gzip, os, re, sys
from collections import Counter, defaultdict

sql, qdb = sys.argv[1], sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__))
# (lecture des INSERT de la base : la fonction de gen_rep_guide.py)
_src = open(os.path.join(HERE, "gen_rep_guide.py"), encoding="utf-8").read()
_ns = {}
exec(_src[_src.index("def tuples(line):"):_src.index("WANT = (")], _ns)
tuples = _ns["tuples"]
MAX_DROPS, MAX_VENDORS = 4, 6
MIN_CHANCE = 0.5  # (en %, butin direct : en dessous, ce n'est pas un endroit où aller en chercher)
MAX_SOURCES = 40  # (au-delà : butin de tout le monde, les étoffes ; citer quatre créatures n'aiderait personne)

# --- Le guide : quêtes et objets à apporter ------------------------------------------------------------------
guide = open("FORGEVER_Quetes/ReputationsGuideData.lua", encoding="utf-8").read()
quests, items = set(), set()
for blk in re.findall(r"\bt = \{ (\{ \d.*?) \} \}", guide):
    for t in re.findall(r"\{ ([^{}]*) \}", blk + " }"):
        f = [x.strip() for x in t.split(",")]
        quests.add(int(f[0]))
        items.update(int(f[i]) for i in range(3, len(f), 2))

# (toutes les quêtes qui donnent de la réputation : qui les donne)
listed = set()
for blk in re.findall(r"\bq = \{ (\d[^{}]*) \}", guide):
    f = [x.strip() for x in blk.split(",")]
    listed.update(int(f[i]) for i in range(0, len(f), 6))

# --- Zone -> carte, d'après les PNJ déjà placés par l'addon --------------------------------------------------
votes = defaultdict(Counter)
known = set()
for name in ("ComposantsData.lua", "RecipeSourcesData.lua"):
    for npc, raw in re.findall(r'\n  \[(\d+)\] = "([^"]*)"', open(os.path.join("FORGEVER", name), encoding="utf-8").read()):
        f = raw.split("|")
        if len(f) >= 6 and f[2].isdigit() and f[3].isdigit():
            votes[int(f[2])][int(f[3])] += 1
            known.add(int(npc))
area_map = {a: c.most_common(1)[0][0] for a, c in votes.items()}
# (les objets dont l'addon sait déjà l'origine : composants de recettes)
has_where = {int(i) for i in re.findall(r"\n  \[(\d+)\] = \"[a-z]\d*:", open("FORGEVER/ComposantsData.lua", encoding="utf-8").read())}

# --- QuestieDB : où sont les PNJ, quelles quêtes ils rendent, leur nom français ---------------------------------
src = open(os.path.join(HERE, "gen_inst_quests.py"), encoding="utf-8").read()
tools = {}
exec(compile(src[:src.index("root = sys.argv[1]")], "gen_inst_quests.py", "exec"), tools)
N = tools["rows"](os.path.join(qdb, "data/Forever/foreverNpcDB.lua"))
fr = {}
for path in ("l10n/Forever/lookupNpcs/frFR.lua", "l10n/Forever/traces/lookupNpcs/frFR.lua"):
    p = os.path.join(qdb, path)
    if os.path.exists(p):
        for line in open(p, encoding="utf-8"):
            m = re.match(r'^\s*\[(\d+)\] = \{?(["\'])((?:\\.|(?!\2).)*)\2', line)
            if m:
                fr[int(m.group(1))] = re.sub(r"\\(.)", r"\1", m.group(3)).strip()


def vals(t):
    return list(t.values()) if isinstance(t, dict) else []


# (PNJ et quêtes propres à Forever : les fichiers de corrections de QuestieDB complètent la base)
for path in ("generated/foreverBaseNpc.lua", "traces/foreverNpcTraces.lua", "foreverNPCFixes.lua"):
    cur = None
    for line in open(os.path.join(qdb, "src/corrections/Forever", path), encoding="utf-8"):
        m = re.match(r"^ +\[(\d+)\] = \{", line)
        if m:
            cur = N.setdefault(int(m.group(1)), {})
            continue
        m = cur is not None and re.match(r"^ +\[npcKeys\.(\w+)\] = (.*)", line)
        if not m:
            continue
        key, val = m.group(1), m.group(2).split("--")[0]
        if key == "name":
            n = re.match(r'^(["\'])((?:\\.|(?!\1).)*)\1', val)
            if n:
                cur[1] = re.sub(r"\\(.)", r"\1", n.group(2))
        elif key == "zoneID" and re.match(r"\d+", val):
            cur[9] = int(re.match(r"\d+", val).group(0))
        elif key == "spawns":
            sp = {}
            for z, pts in re.findall(r"\[(\d+)\] ?= ?\{((?:\{[^{}]*\},?)+)\}", val):
                xy = re.findall(r"\{(-?[\d.]+), ?(-?[\d.]+)", pts)
                sp[int(z)] = {i + 1: {1: float(a), 2: float(b)} for i, (a, b) in enumerate(xy)}
            if sp:
                cur[7] = sp
        elif key == "friendlyToFaction" and re.match(r'"[AH]"', val):
            cur[13] = val[1]
        elif key in ("questEnds", "questEnds_add", "questStarts", "questStarts_add"):
            slot = 11 if key.startswith("questEnds") else 10
            ends = cur.get(slot) if isinstance(cur.get(slot), dict) else {}
            if not key.endswith("_add"):
                ends = {}
            for q in re.findall(r"\d+", val):
                ends[len(ends) + 1] = int(q)
            cur[slot] = ends

ender = {}
for npc, r in N.items():
    for q in vals(r.get(11)):
        if (q in quests or q in listed) and (q not in ender or npc < ender[q]):
            ender[q] = npc

starter = {}
for npc, r in N.items():
    for q in vals(r.get(10)):
        if q in listed and (q not in starter or npc < starter[q]):
            starter[q] = npc

# --- cMaNGOS : butin, marchands, à qui se rend une quête -------------------------------------------------------
WANT = ("creature_loot_template", "npc_vendor", "creature_involvedrelation", "creature_questrelation")
rows = defaultdict(list)
with gzip.open(sql, "rt", encoding="utf-8", errors="replace") as f:
    for l in f:
        m = re.match(r"INSERT INTO `(\w+)` VALUES", l)
        if m and m[1] in WANT:
            rows[m[1]].extend(tuples(l))
for r in rows["creature_involvedrelation"]:
    npc, q = int(r[0]), int(r[1])
    if (q in quests or q in listed) and q not in ender and npc in N:
        ender[q] = npc
for r in rows["creature_questrelation"]:
    npc, q = int(r[0]), int(r[1])
    if q in listed and q not in starter and npc in N:
        starter[q] = npc
drops, vendors = defaultdict(list), defaultdict(list)
for r in rows["creature_loot_template"]:
    npc, item, chance, ref = int(r[0]), int(r[1]), abs(float(r[2])), int(r[4])
    if item in items and ref > 0 and chance >= MIN_CHANCE:
        drops[item].append((-chance, npc))
for r in rows["npc_vendor"]:
    if int(r[1]) in items:
        vendors[int(r[1])].append(int(r[0]))

# --- PNJ cités : « nom français (vide : le même ; ? : inconnu)|nom anglais|zone|carte|x|y|camp » -------------------
npcs = {}
also = {}  # (PNJ présent dans plusieurs zones : ses autres places — le même technicien des fêtes est dans six capitales)


def cite(npc):
    """Le PNJ a une place connue : noté (sauf si l'addon l'a déjà), True"""
    r = N.get(npc)
    if not r or not r.get(1):
        return False
    area = r.get(9) if isinstance(r.get(9), int) and r.get(9) > 0 else None
    spawns = r.get(7) if isinstance(r.get(7), dict) else {}
    pts = vals(spawns.get(area)) if area in spawns else []
    if not pts:
        for a, p in spawns.items():
            if vals(p):
                area, pts = a, vals(p)
                break
    if not area:
        return False
    x, y = (pts[0].get(1), pts[0].get(2)) if pts and isinstance(pts[0], dict) else (None, None)
    m = area_map.get(area)
    at = m and isinstance(x, (int, float)) and x > 0 and y > 0
    others = []
    for a, p in sorted(spawns.items()):
        p, m2 = vals(p), area_map.get(a)
        if a != area and m2 and m2 != m and p and isinstance(p[0], dict) and isinstance(p[0].get(1), (int, float)) and p[0][1] > 0 and p[0].get(2, 0) > 0:
            others.append("%d,%d,%.1f,%.1f" % (a, m2, p[0][1], p[0][2]))
    if at and others:
        also[npc] = ";".join(others)
    if npc not in known:
        name = fr.get(npc, "?")
        side = r.get(13) if r.get(13) in ("A", "H") else ""
        npcs[npc] = "|".join([("" if name == r[1] else name), r[1], str(area), str(m) if at else "", ("%.1f" % x) if at else "",
                              ("%.1f" % y) if at else "", side]).replace('"', "'")
    return True


turn = {q: n for q, n in sorted(ender.items()) if cite(n)}
start = {q: n for q, n in sorted(starter.items()) if cite(n)}
where = {}
for item in sorted(items - has_where):
    parts = []
    # (seuls les PNJ montrés sont notés ; le nombre devant dit combien il y en a en tout)
    v = [n for n in sorted(set(vendors[item])) if n in N]
    shown = [n for n in v[:MAX_VENDORS] if cite(n)]
    if shown:
        parts.append("v%s:%s" % (len(v) if len(v) > len(shown) else "", ",".join(map(str, shown))))
    d = [n for _, n in sorted(set(drops[item])) if n in N]
    shown = [n for n in d[:MAX_DROPS] if cite(n)] if len(v) < 3 and len(d) <= MAX_SOURCES else []
    if shown:
        parts.append("d%s:%s" % (len(d) if len(d) > len(shown) else "", ",".join(map(str, shown))))
    if parts:
        where[item] = ";".join(parts)

out = ["local ADDON, ns = \"FORGEVER\", FORGEVER_NS -- (module Quêtes et réputations : la table partagée de FORGEVER, Data.lua)", "",
       "-- Fichier généré par tools/gen_rep_where.py : ne pas modifier à la main.",
       "-- Guide des réputations : à qui se rend chaque apport, et d'où vient l'objet quand les données des métiers ne le",
       "-- disent pas. Sources (GPL-3) : cMaNGOS classic-db (butin, marchands), QuestieDB Forever (places, noms français).",
       "", "-- [quête] = PNJ à qui on la rend",
       "ns.REP_TURN = { " + ", ".join("[%d] = %d" % kv for kv in turn.items()) + " }",
       "", "-- [quête] = PNJ qui la donne (les quêtes qui rapportent de la réputation)",
       "ns.REP_START = { " + ", ".join("[%d] = %d" % kv for kv in start.items()) + " }",
       "", "-- [objet] = « v[nombre]:marchands;d[nombre]:créatures », comme ns.REAGENT_WHERE",
       "ns.REP_WHERE = {"]
out += ['  [%d] = "%s",' % kv for kv in sorted(where.items())]
out += ["}", "", "-- PNJ cités : « nom français (vide : le même ; ? : inconnu)|nom anglais|zone|carte|x|y|camp », comme ns.REAGENT_NPCS",
        "ns.REP_NPCS = {"]
out += ['  [%d] = "%s",' % kv for kv in sorted(npcs.items())]
out += ["}", "", "-- Donneurs et receveurs de quêtes présents dans plusieurs zones : leurs autres places, « zone,carte,x,y;… »",
        "ns.REP_NPC_ALSO = {"]
out += ['  [%d] = "%s",' % (n, also[n]) for n in sorted(set(turn.values()) | set(start.values())) if n in also]
out += ["}", ""]
open("FORGEVER_Quetes/ReputationsOuData.lua", "w", encoding="utf-8", newline="\n").write("\n".join(out))
print("%d quêtes, %d avec leur donneur, %d avec celui qui la reprend" % (len(listed), len(start), sum(1 for q in listed if q in turn)))
print("%d apports, %d avec leur PNJ ; %d objets, %d avec une origine (dont %d déjà connus des métiers) ; %d PNJ notés" % (
    len(quests), len(turn), len(items), len(where) + len(items & has_where), len(items & has_where), len(npcs)))
