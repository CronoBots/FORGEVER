#!/usr/bin/env python3
"""Génère FORGEVER_Monstres/MonstresZoneData.lua : les monstres de chaque zone du monde (nom anglais et français, niveaux, élite ou
rare), pour la page « Monstres à marquer » (HubCrane.lua).

Usage : python -X utf8 tools/gen_monstres_zone.py <dossier QuestieDB> <dossier des CSV du client> <classic-db de cMaNGOS .sql.gz>
  classic-db (cMaNGOS, GPL-3) : creature_template, l'apparence de chaque monstre (son portrait dans la liste)
  QuestieDB (Forever, GPL-3) : data/Forever/foreverNpcDB.lua, src/corrections/Forever (generated, fixes, traces),
                               l10n/Forever (lookupNpcs et traces/lookupNpcs, frFR), src/corrections/enum/zones.lua
  CSV (wago.tools, wowf)     : UiMap, UiMapAssignment, FactionTemplate
Gardés : les monstres que tout joueur peut attaquer (ni amis d'un camp, ni marchands ou donneurs de quêtes), placés dans
une zone du monde (pas les instances), sans les bestioles. Les numéros propres à Forever (relevés en jeu, sans camp connu :
familiers de joueurs, tentes, nouveaux habitants…) sont écartés : la page les propose quand tu les croises."""
import csv, gzip, os, re, sys
from collections import defaultdict

root, client, sql = sys.argv[1:4]
here = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(here, "gen_rares.py"), encoding="utf-8").read()
tools = {"__name__": "gen_rares", "__file__": os.path.join(here, "gen_rares.py")}
sys.argv = [sys.argv[0], root, "", client]
exec(compile(src[:src.index("def points(spawns):")], "gen_rares.py", "exec"), tools)  # rows, corrections, french, AREA
rows, corrections, french, AREA = tools["rows"], tools["corrections"], tools["french"], tools["AREA"]
q = lambda f: os.path.join(root, *f.split("/"))

N = rows(q("data/Forever/foreverNpcDB.lua"))
B = corrections("src/corrections/Forever/generated/foreverBaseNpc.lua", "npcKeys")
F = corrections("src/corrections/Forever/foreverNPCFixes.lua", "npcKeys")
T = corrections("src/corrections/Forever/traces/foreverNpcTraces.lua", "npcKeys")
FR = french("Npcs")
RANK = {"ELITE": 1, "RAREELITE": 2, "RARE_ELITE": 2, "WORLDBOSS": 3, "WORLD_BOSS": 3, "RARE": 4, "NORMAL": 0}
# Camps amis des joueurs (FactionTemplate : groupe 1 tous les joueurs, 2 Alliance, 4 Horde)
FRIENDLY = {int(r["ID"]) for r in csv.DictReader(open(os.path.join(client, "FactionTemplate.csv"), encoding="utf-8")) if int(r["FriendGroup"]) & 7}
KNOWN = {int(r["ID"]) for r in csv.DictReader(open(os.path.join(client, "FactionTemplate.csv"), encoding="utf-8"))}
KEYS = {"factionID": 12, "name": 1, "minLevelHealth": 2, "maxLevelHealth": 3, "minLevel": 4, "maxLevel": 5, "rank": 6, "spawns": 7, "friendlyToFaction": 13, "npcFlags": 15}


CITIES = {1453, 1454, 1455, 1456, 1457, 1458}  # (capitales : pas de monstres à marquer)
# Ce qui n'est pas un monstre : repères du jeu, bancs de poissons, décors
NOT_MOB = re.compile(r"\b(Trigger|Credit|Marker|Bunny|Dummy|Structure|Invisible|Stalker|Totem|Target|Quest|Effect|Visual)\b|^School of |^Ravenholdt$", re.I)


def maps(spawns, least):
    """cartes où le monstre a au moins « least » points d'apparition"""
    out = set()
    for z, pts in (spawns or {}).items():
        mp = AREA.get(z)
        if mp and mp not in CITIES and isinstance(pts, dict) and sum(1 for v in pts.values() if isinstance(v, dict) and v.get(1, -1) > 0 and v.get(2, -1) > 0) >= least:
            out.add(mp)
    return out


# Apparence de chaque monstre (classic-db, creature_template : Entry, …, ModelId1)
FACE, cols, cur, ins = {}, [], None, None
for l in gzip.open(sql, "rt", encoding="utf-8", errors="replace"):
    m = re.match(r"CREATE TABLE `(\w+)`", l)
    if m:
        cur = m[1]
        continue
    if cur:
        m = re.match(r"\s+`(\w+)` ", l)
        if m and cur == "creature_template":
            cols.append(m[1])
        elif l.startswith(")"):
            cur = None
        continue
    m = re.match(r"INSERT INTO `(\w+)` (?:\([^)]*\) )?VALUES", l)
    if m:
        ins = m[1]; l = l[m.end():]
    elif not l.startswith("("):
        continue
    if ins == "creature_template":
        k = cols.index("ModelId1")
        for r in re.findall(r"\(((?:[^()']|'(?:[^'\\]|\\.|'')*')*)\)", l):
            f = re.findall(r"'(?:[^'\\]|\\.|'')*'|[^,]+", r)
            if int(f[k]) > 0:
                FACE[int(f[0])] = int(f[k])

zones, stat = defaultdict(dict), defaultdict(int)
for i in sorted(set(N) | set(B) | set(F) | set(T)):
    n = N.get(i, {})
    d = {k: n.get(v) for k, v in KEYS.items()}
    base = d["spawns"]
    for c in (B, F, T):
        d.update({k: v for k, v in c.get(i, {}).items() if k in d and v is not None})
    if i not in N:
        stat["propres à Forever (camp inconnu), écartés"] += 1
        continue
    name = d["name"]
    if not name or re.search(r"\bDNT\b|UNUSED|\bTest\b|[\[\]|;]|\(", name) or len(name) > 60 or NOT_MOB.search(name):
        continue
    fac = d["factionID"] or 0
    # (la base note « ami des deux camps » les monstres neutres, en jaune, qu'on peut attaquer : seul le camp du jeu fait foi)
    if (d["npcFlags"] or 0) != 0 or fac not in KNOWN or fac in FRIENDLY:
        stat["amis d'un camp ou habitants, écartés"] += 1
        continue
    lo, hi = d["minLevel"] or 0, d["maxLevel"] or 0
    mh = d["maxLevelHealth"] or 0
    if lo <= 0 or (hi <= 2 and 0 < mh < 12):
        stat["bestioles ou sans niveau, écartés"] += 1
        continue
    rank = RANK.get(d["rank"], d["rank"]) or 0
    flag = {1: "e", 2: "er", 3: "b", 4: "r"}.get(rank, "")
    fr = FR.get(i)
    fr = fr if fr and fr != name and not re.search(r"[\[\]|;]", fr) else ""
    # (niveau 1 seulement : familiers de marchands et bestioles de décor n'ont qu'un point ou deux, les vrais monstres plusieurs)
    least = 4 if hi <= 1 else 1
    for mp in (maps(d["spawns"], least) or maps(base, least)):
        z = zones[mp]
        key = name
        if key in z:  # (plusieurs numéros pour un même nom : une seule ligne, niveaux réunis)
            o = z[key]
            o[1], o[2] = min(o[1], lo), max(o[2], hi, lo)
            o[3] = o[3] if len(o[3]) >= len(flag) else flag
            o[4].append(i)
            o[0] = o[0] or fr
        else:
            z[key] = [fr, lo, max(lo, hi), flag, [i]]
            stat["lignes"] += 1
            stat["nom français"] += bool(fr)

build = open(os.path.join(root, "COMMIT.txt"), encoding="utf-8").read().split()[0][:12] if os.path.exists(os.path.join(root, "COMMIT.txt")) else "?"
out = ["local ADDON, ns = \"FORGEVER\", FORGEVER_NS -- (module Monstres : la table partagée de FORGEVER, Data.lua)", "",
       "-- Monstres de chaque zone du monde, pour la page « Monstres à marquer ». Généré par tools/gen_monstres_zone.py,",
       "-- ne pas modifier à la main. Source : QuestieDB (données WoW Forever, révision %s), licence GPL-3.0 (voir NOTICE.md)." % build,
       "-- [carte du jeu] = \"nom anglais|nom français|niveau mini|niveau maxi|e élite · r rare · b boss|numéros du monstre|apparence\" par ligne",
       "-- (apparence : pour son portrait, classic-db de cMaNGOS, GPL-3.0 ; vide : pas connue)",
       "ns.ZONE_MOBS = {"]
esc = lambda s: s.replace("\\", "\\\\").replace('"', '\\"')
for mp in sorted(zones):
    z = zones[mp]
    face = lambda ids: str(next((FACE[i] for i in ids if i in FACE), ""))
    stat["avec portrait"] += sum(1 for v in z.values() if face(v[4]))
    lines = ["%s|%s|%d|%d|%s|%s|%s" % (k, v[0], v[1], v[2], v[3], ",".join(map(str, v[4][:4])), face(v[4])) for k, v in sorted(z.items(), key=lambda x: (x[1][1], x[0]))]
    out.append('  [%d] = "%s",' % (mp, esc("\\n".join(lines)).replace("\\\\n", "\\n")))
out.append("}")
open(os.path.join(here, "..", "FORGEVER_Monstres", "MonstresZoneData.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
print(len(zones), "zones ;", dict(stat))
