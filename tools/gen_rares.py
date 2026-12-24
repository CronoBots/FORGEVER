#!/usr/bin/env python3
"""Génère FORGEVER_Rares/RaresData.lua : monstres rares du monde (noms, niveaux, lieux, butin, réapparition) et coffres.

Usage : python tools/gen_rares.py <dossier QuestieDB> <classic-db .sql.gz> <dossier des CSV du client>
  QuestieDB (Forever)      : data/Forever, src/corrections/Forever, l10n/Forever, src/corrections/enum/zones.lua
  classic-db de cMaNGOS    : Full_DB/ClassicDB_*.sql.gz (butin, réapparition, apparence)
  CSV (wago.tools, wowf)   : ItemSparse, UiMap, UiMapAssignment, FactionTemplate
Un rare vu en jeu sur Forever (relevés de QuestieDB) est confirmé ; un rare de Classic jamais relevé est gardé, marqué.
Rien du contenu ni du code d'un autre addon de rares n'est utilisé."""
import csv, gzip, os, re, sys
from collections import defaultdict

root, sql, client = sys.argv[1:4]
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "gen_inst_quests.py"), encoding="utf-8").read()
tools = {}
exec(compile(src[:src.index("root = sys.argv[1]")], "gen_inst_quests.py", "exec"), tools)  # parse_lua, rows
rows, parse = tools["rows"], tools["parse_lua"]
csv.field_size_limit(10 ** 9)
q = lambda f: os.path.join(root, *f.split("/"))
table = lambda n: csv.DictReader(open(os.path.join(client, n + ".csv"), encoding="utf-8"))

# --- Zones : numéro de zone → carte du jeu (cartes de zone seulement) ---------------------------------------------
zone_maps = {int(r["ID"]) for r in table("UiMap") if r.get("Type") == "3"}
AREA = {}
for r in table("UiMapAssignment"):
    if int(r["UiMapID"]) in zone_maps and r["AreaID"] != "0" and r["UiMin_0"] == "0" and r["UiMax_0"] == "1":
        AREA.setdefault(int(r["AreaID"]), int(r["UiMapID"]))
ZONE = {m[1]: int(m[2]) for m in re.finditer(r"^\s*(\w+) = (\d+),", open(q("src/corrections/enum/zones.lua"), encoding="utf-8").read(), re.M)}


def corrections(path, keys):
    out, cur = {}, None
    for l in open(q(path), encoding="utf-8"):
        m = re.match(r"^ +\[(\d+)\] = \{( -- .*)?$", l)
        if m:
            cur = out.setdefault(int(m[1]), {})
            continue
        m = cur is not None and re.match(r"^ +\[%s\.(\w+)\] = (.*?),?\s*(--.*)?$" % keys, l)
        if m:
            v = re.sub(r"zoneIDs\.(\w+)", lambda x: str(ZONE.get(x[1], 0)), m[2])
            v = re.sub(r"npcRanks\.(\w+)", r'"\1"', v)
            try:
                cur[m[1]] = parse(v)[0]
            except Exception:
                pass
    return out


def french(kind):
    out = {}
    for f in ("l10n/Forever/lookup%s/frFR.lua", "l10n/Forever/traces/lookup%s/frFR.lua"):
        for l in open(q(f % kind), encoding="utf-8"):
            m = re.match(r'^\s*\[(\d+)\] = \{?(["\'])((?:\\.|(?!\2).)*)\2', l)
            if m:
                out[int(m[1])] = re.sub(r"\\(.)", r"\1", m[3]).strip()
    return out


def points(spawns):
    """{ carte : [(x, y)] }, au plus 14 points bien répartis par carte"""
    out = {}
    for z, pts in (spawns or {}).items():
        mp = AREA.get(z)
        if not mp or not isinstance(pts, dict):
            continue
        p = [(float(v[1]), float(v[2])) for v in pts.values() if isinstance(v, dict) and v.get(1, -1) > 0 and v.get(2, -1) > 0]
        out.setdefault(mp, []).extend(p)
    for mp, p in list(out.items()):
        far = 3.0
        while True:
            keep = []
            for a in p:
                if all((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 > far * far for b in keep):
                    keep.append(a)
            if len(keep) <= 14:
                break
            far *= 1.3
        if keep:
            out[mp] = keep
        else:
            del out[mp]
    return out


def places(d):
    return "|".join("%d:%s" % (m, ";".join("%g,%g" % (round(x, 1), round(y, 1)) for x, y in p)) for m, p in d.items())


def lua(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"') + '"'


# --- classic-db ---------------------------------------------------------------------------------------------------
WANT = {"creature_template", "creature_loot_template", "reference_loot_template", "creature"}
cols, data, cur, ins = {}, defaultdict(list), None, None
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
    if ins in WANT:
        for r in re.findall(r"\(((?:[^()']|'(?:[^'\\]|\\.|'')*')*)\)", l):
            data[ins].append(re.findall(r"'(?:[^'\\]|\\.|'')*'|[^,]+", r))
C = {int(r[0]): dict(zip(cols["creature_template"], r)) for r in data["creature_template"]}
LOOT, REF = defaultdict(list), defaultdict(list)
for t, o in (("creature_loot_template", LOOT), ("reference_loot_template", REF)):
    for r in data[t]:
        o[int(r[0])].append((int(r[1]), float(r[2]), int(r[3]), int(r[4]), r[7]))
BACK = {}
for r in data["creature"]:
    i, a, b = int(r[1]), int(r[8]), int(r[9])
    x = BACK.get(i)
    BACK[i] = (min(a, x[0]) if x else a, max(b, x[1]) if x else b)
# Objets qui existent sur Forever, avec leur qualité : ceux de l'addon (disponibles en jeu), puis ceux des tables du client
QUAL = {int(r["ID"]): int(r["OverallQualityID"]) for r in table("ItemSparse")}
txt = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "FORGEVER", "ItemsData.lua"), encoding="utf-8").read()
for m in re.finditer(r'^  \[(\d+)\] = "\d+\|[^|]*\|[^|]*\|[^|]*\|[^|]*\|(\d+)\|', txt, re.M):
    QUAL[int(m[1])] = int(m[2])
droppers = defaultdict(int)
for v in LOOT.values():
    for it, ch, g, n, _ in v:
        if n > 0:
            droppers[it] += 1


def chance(rows_, it, ch, g):
    if ch != 0:
        return abs(ch)
    same = [r for r in rows_ if r[2] == g]  # (chance égale dans son groupe, une fois les chances fixes ôtées)
    eq = [r for r in same if r[1] == 0]
    return max(0.0, 100 - sum(abs(r[1]) for r in same)) / max(1, len(eq))


def loot(i):
    """Butin propre à ce rare : objets verts et mieux que presque personne d'autre ne porte (le reste est du butin du monde)"""
    out = {}
    rs = LOOT.get(int(C[i]["LootId"]) if i in C else 0, [])
    for it, ch, g, n, note in rs:
        if n > 0:
            if ch >= 0 and droppers[it] <= 4:
                out[it] = max(out.get(it, 0), chance(rs, it, ch, g))
        else:
            ref = REF.get(-n, [])
            if "Special Items" in note or 0 < len(ref) <= 8 and "World Drop" not in note and all(r[3] > 0 for r in ref):
                for a, c2, g2, _, _ in ref:
                    out[a] = max(out.get(a, 0), (abs(ch) or 100) / 100 * chance(ref, a, c2, g2))
    good = [(a, c) for a, c in out.items() if c >= 1 and QUAL.get(a, 0) >= 2]
    return sorted(good, key=lambda x: (-x[1], x[0]))[:8]


# --- Rares --------------------------------------------------------------------------------------------------------
N = rows(q("data/Forever/foreverNpcDB.lua"))
B = corrections("src/corrections/Forever/generated/foreverBaseNpc.lua", "npcKeys")
F = corrections("src/corrections/Forever/foreverNPCFixes.lua", "npcKeys")
T = corrections("src/corrections/Forever/traces/foreverNpcTraces.lua", "npcKeys")
FR = french("Npcs")
RANK = {"RARE": 4, "RAREELITE": 2, "RARE_ELITE": 2}
blk = txt[txt.index("ns.NPC_LOOT = {"):]
OURS = {int(m[1]): [int(x) for x in m[2].split(",") if x] for m in re.finditer(r'\[(\d+)\] = "([\d,]*)"', blk[:blk.index("\n}")])}
# Ami d'un camp : lu dans FactionTemplate du client (FriendGroup : 1 tous les joueurs, 2 Alliance, 4 Horde), comme
# gen_monstres_zone.py. QuestieDB écrit « AH » aussi pour un monstre neutre (jaune, attaquable) : avec sa valeur, onze
# vrais rares neutres manquaient (Brontus, Swiftmane, Ironback, Olm the Wise…). Corrigé le 24/12/2026. Sans camp
# connu dans les tables du client, la valeur de QuestieDB reste.
FRIEND = {int(r["ID"]): int(r["FriendGroup"]) for r in table("FactionTemplate")}
def friend_of(faction, questie):
    if faction not in FRIEND:
        return questie or ""
    g = FRIEND[faction]
    return ("A" if g & 3 else "") + ("H" if g & 5 else "")
out, stat, LEVELS = [], defaultdict(int), {}
for i in sorted(set(N) | set(B) | set(F) | set(T)):
    n, d = N.get(i, {}), {}
    d["rank"], d["name"], d["minLevel"], d["maxLevel"], d["spawns"], d["friendlyToFaction"], d["factionID"] = (n.get(k) for k in (6, 1, 4, 5, 7, 13, 12))
    base = d["spawns"]
    for c in (B, F, T):
        d.update({k: v for k, v in c.get(i, {}).items() if k in d and v is not None})
    rank = RANK.get(d["rank"], d["rank"])
    # (niveau et rang de chaque créature, corrections de Forever comprises : repris par tools/gen_betes.py)
    if d["minLevel"]:
        LEVELS[i] = [d["minLevel"], max(d["minLevel"], d["maxLevel"] or 0), rank if isinstance(rank, int) else 0, 1 if i in T or i in F else 0]
    if rank not in (2, 4):
        continue
    d["friendlyToFaction"] = friend_of(d["factionID"], d["friendlyToFaction"])
    if d["friendlyToFaction"] == "AH":
        continue
    name = d["name"]
    if not name or re.search(r"\bDNT\b|UNUSED|\bTest\b|\[", name):
        continue
    pl = points(d["spawns"]) or points(base)
    if not pl:
        stat["sans lieu (instance ou inconnu)"] += 1
        continue
    seen = i in T
    if not seen and i not in N:  # (numéro propre à Forever que personne n'a encore vu : rien de sûr)
        stat["jamais vus, écartés"] += 1
        continue
    drops = loot(i)
    have = {a for a, _ in drops}
    drops += [(a, 0) for a in OURS.get(i, []) if a not in have and a in QUAL]
    lo, hi = d["minLevel"] or 0, d["maxLevel"] or 0
    if not lo and i in C:
        lo, hi = int(C[i]["MinLevel"]), int(C[i]["MaxLevel"])
    back = BACK.get(i)
    back = "%d:%d" % back if back and back[1] >= 300 else ""
    fr = FR.get(i)
    # (en plus de son butin à lui : un objet vert à chaque fois)
    green = any(n < 0 and abs(ch) >= 99 and "Green World Drop" in note for _, ch, _, n, note in LOOT.get(int(C[i]["LootId"]) if i in C else 0, []))
    flags = ("e" if rank == 2 else "") + ("g" if green else "") + ("" if seen else "?") + (d["friendlyToFaction"] or "")
    out.append("  [%d] = { %s, %s, %d, %d, %s, %d, %s, %s, %s }," % (i, lua(name), lua(fr) if fr and fr != name else "false", lo, max(lo, hi), lua(flags),
               int(C[i]["ModelId1"]) if i in C else 0, lua(back), lua(places(pl)), lua(",".join("%d:%d" % (a, round(c)) for a, c in drops))))
    for k, v in (("rares", 1), ("confirmés", seen), ("nom français", bool(fr)), ("avec butin", bool(drops)), ("vert à chaque fois", green), ("réapparition", bool(back)), ("niveau", lo > 0), ("propres à Forever", i not in N)):
        stat[k] += v

# --- Coffres du monde (pas les caisses de quête) --------------------------------------------------------------------
CHEST = re.compile(r"^(Large )?(Battered|Tattered|Dented|Solid|Iron Bound|Mithril Bound|Darkwood|Damaged) Chest$")
O = rows(q("data/Forever/foreverObjectDB.lua"))
TO = corrections("src/corrections/Forever/traces/foreverObjectTraces.lua", "objectKeys")
FO = french("Objects")
chests = defaultdict(lambda: defaultdict(list))
kinds = {}
for i in sorted(set(O) | set(TO)):
    name = TO.get(i, {}).get("name") or (O.get(i) or {}).get(1)
    if not name or not CHEST.match(name) or i not in TO:
        continue
    kinds.setdefault(name, FO.get(i))
    for m, p in points(TO[i].get("spawns") or (O.get(i) or {}).get(4)).items():
        chests[m][name].extend(p)
order = sorted(kinds)
clines = []
for m in sorted(chests):
    parts = []
    for name in order:
        keep = []
        for a in chests[m].get(name, []):
            if all((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 > 1 for b in keep):
                keep.append(a)
        if keep:
            parts.append("%d:%s" % (order.index(name) + 1, ";".join("%g,%g" % (round(x, 1), round(y, 1)) for x, y in keep)))
            stat["coffres (points)"] += len(keep)
    clines.append("  [%d] = %s," % (m, lua("|".join(parts))))
stat["cartes avec coffres"] = len(clines)

text = """local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Rares : la table partagée de FORGEVER, Data.lua)

-- Rares et coffres du monde. Généré par tools/gen_rares.py : ne pas modifier à la main.
-- Sources : QuestieDB Forever (GPL-3.0 : lieux, niveaux, noms, relevés faits en jeu sur Forever), cMaNGOS classic-db
-- (GPL-3.0, github.com/cmangos/classic-db : butin, réapparition, apparence ; valeurs de Classic), tables du client.
-- [pnj] = { nom anglais, nom français (false : pas connu), niveau min, niveau max (0 : pas connu), drapeaux (e élite, g objet vert à chaque fois,
--   ? jamais relevé sur Forever, A ou H ami de ce camp), apparence (0 : pas connue), réapparition en secondes « min:max »,
--   lieux « carte:x,y;x,y|… », butin « objet:chance en %% (0 : pas connue) » }
ns.RARES = {
%s
}
-- Sortes de coffres : { nom anglais, nom français }
ns.RARE_CHEST_KINDS = {
%s
}
-- Coffres du monde : [carte] = « sorte:x,y;x,y|… »
ns.RARE_CHESTS = {
%s
}
""" % ("\n".join(out), "\n".join("  { %s, %s }," % (lua(k), lua(kinds[k]) if kinds[k] else "false") for k in order), "\n".join(clines))
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "FORGEVER_Rares", "RaresData.lua")
open(path, "w", encoding="utf-8", newline="\n").write(text)
print(os.path.normpath(path), len(text) // 1024, "Ko", dict(stat))
import json
json.dump(LEVELS, open(q("niveaux_forever.json"), "w", encoding="utf-8"), separators=(",", ":"))
print("niveaux de %d créatures écrits dans niveaux_forever.json (dossier QuestieDB)" % len(LEVELS))
