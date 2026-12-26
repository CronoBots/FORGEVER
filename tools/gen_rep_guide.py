"""Génère FORGEVER_Quetes/ReputationsGuideData.lua : pour chaque faction du jeu, comment monter sa réputation
(page Persos › Réputations, « Comment la monter »).

Sources :
  - table Faction du client WoW Forever (wago.tools, produit wowf) : les factions qui ont une barre, leur camp ;
  - forever.warcraftdb.com (API publique /api/data/node/faction/<id>/tab/quests et /node/quest/<id>) : les quêtes de
    Forever qui donnent de la réputation, combien, dans quelle zone ; pour celles que Classic n'avait pas, ce qu'elles
    demandent (copie locale faite par tools/reputations/fetch_rep.py puis fetch_rep_quests.py, dossier warcraftdb_rep_<date>) ;
  - cMaNGOS classic-db (GPL-3.0, github.com/cmangos/classic-db) : quêtes à refaire, objets demandés, monstres qui
    donnent de la réputation et jusqu'à quel rang ;
  - table UiMap du client : le numéro de carte d'une zone, pour que le jeu donne son nom dans sa langue.
Usage : python tools/gen_rep_guide.py <classic-db .sql.gz> <dossier des CSV du client> <dossier warcraftdb_rep>
"""
import csv, glob, gzip, json, os, re, sys
from collections import defaultdict
from pathlib import Path

sql, client, wdb = sys.argv[1:4]
OUT = Path(__file__).resolve().parent.parent / "FORGEVER_Quetes" / "ReputationsGuideData.lua"
csv.field_size_limit(10 ** 9)
# Factions sans intérêt pour un joueur : spécialités de métier, lignes de titre, essais des développeurs
SKIP = {46, 83, 86, 289, 549, 550, 551, 569, 570, 571, 574, 709, 2800, 2801, 2802, 2807, 67, 469, 891, 892}
ALLY_RACES, HORDE_RACES = 77, 178
MAX_TURN, MAX_ZONES, MAX_KILL = 6, 4, 3
SANE = 20000  # (au-delà : valeur abîmée dans la source, centaures de Désolace)


def tuples(line):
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


WANT = ("quest_template", "creature_onkill_reputation", "creature_template")
cols, rows = {}, defaultdict(list)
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
qi = {n: i for i, n in enumerate(cols["quest_template"])}
classic = {int(r[0]): r for r in rows["quest_template"]}
ci = {n: i for i, n in enumerate(cols["creature_template"])}
npc_en = {int(r[ci["Entry"]]): r[ci["Name"]] for r in rows["creature_template"]}

# --- Factions du jeu ---------------------------------------------------------------------------------------------
factions = {}
for r in csv.DictReader(open(os.path.join(client, "Faction.csv"), encoding="utf-8")):
    fid = int(r["ID"])
    if int(r["ReputationIndex"]) < 0 or fid in SKIP:
        continue
    # Le camp : la table donne, par groupe de races, l'état de départ. Un camp entier « en guerre » (2) avec la faction
    # ne peut pas la monter (les Gardes Foudrepique pour la Horde) ; « en guerre » pour tout le monde (les Grumegueules)
    # ne dit rien. Les factions des champs de bataille restent visibles des deux camps dans la table : leur faction mère.
    parent, war = int(r["ParentFactionID"]), {"A": False, "H": False}
    for i in range(4):
        mask, flags = int(r["ReputationRaceMasks%d_0" % i]) & 0xFFFFFFFF, int(r["ReputationFlags_%d" % i])
        if flags & 2 and mask & ALLY_RACES and not mask & HORDE_RACES:
            war["A"] = True
        if flags & 2 and mask & HORDE_RACES and not mask & ALLY_RACES:
            war["H"] = True
    side = "H" if parent in (67, 892) or (war["A"] and not war["H"]) else "A" if parent in (469, 891) or (war["H"] and not war["A"]) else None
    factions[fid] = {"en": r["Name_lang"], "side": side, "city": parent in (67, 469)}

# --- Cartes : nom anglais d'une zone -> numéro de carte (le jeu en donne le nom dans sa langue) ---------------------
maps = {}
for r in csv.DictReader(open(os.path.join(client, "UiMap.csv"), encoding="utf-8")):
    # (zones, donjons et villes ; à nom égal, la carte de zone d'abord, puis le plus petit numéro)
    t, key = int(r["Type"]), r["Name_lang"]
    if t in (3, 4, 6) and (key not in maps or (t == 3 and maps[key][0] != 3) or (t == maps[key][0] and int(r["ID"]) < maps[key][1])):
        maps[key] = (t, int(r["ID"]))
# (sous-zones : rangées dans leur zone)
MAP_ALIAS = {"Stormwind": "Stormwind City", "Valley of Trials": "Durotar", "Coldridge Valley": "Dun Morogh", "Aerie Peak": "The Hinterlands",
             "Timbermaw Hold": "Felwood"}
# Donjons et raids : le numéro de zone d'Instances.lua (ns.ZoneName en donne le nom dans la langue du jeu)
DUNGEONS = {"Blackfathom Deeps": 719, "Blackmaw Hold": 16554, "Blackrock Depths": 1584, "Blackrock Spire": 1583, "City of Dalaran": 16544,
            "Dire Maul": 2557, "Gnomeregan": 721, "Hyjal Summit": 16597, "Krol'dok Stronghold": 16842, "Maraudon": 2100, "Molten Core": 2717,
            "Naxxramas": 3456, "Onyxia's Lair": 2159, "Razorfen Downs": 722, "Ruins of Ahn'Qiraj": 3429, "Ahn'Qiraj": 3428,
            "Scarlet Monastery": 796, "The Barrow Deeps": 16871, "The Drowned City": 16550, "The Hall of Thanes": 16919, "Zul'Farrak": 1176,
            "Alcaz Prison": 16620, "Stratholme": 2017, "Scholomance": 2057, "Zul'Gurub": 1977, "Blackwing Lair": 2677, "Uldaman": 1337,
            "Sunken Temple": 1477, "The Deadmines": 1581, "Wailing Caverns": 718, "Shadowfang Keep": 209, "Ragefire Chasm": 2437,
            "The Stockade": 717, "Razorfen Kraul": 491}
# Catégories qui ne disent pas où aller (« Épique », « Réputation », et « Dalaran », qui est tantôt la ville tantôt le donjon)
NO_PLACE = {"Epic", "Reputation", "Dalaran"}
CLOTH = [2592, 4306, 4338, 14047]  # (laine, soie, tisse-mage, étoffe runique : les dons aux capitales)
# Catégories qui ne sont pas un lieu : le texte est dans HubReputations.lua (REP_KIND), dans les deux langues
CLASSES = {"Warrior", "Paladin", "Hunter", "Rogue", "Priest", "Shaman", "Mage", "Warlock", "Druid"}
KINDS = {"Crafting", "Seasonal", "Legendary", "Blacksmithing", "Leatherworking", "Tailoring", "Engineering", "Alchemy", "Enchanting",
         "Cooking", "Fishing", "First Aid", "Herbalism", "Mining", "Skinning", "Darkmoon Faire", "Nightmare Incursions", "Blackrock Eruption"}

# --- Quêtes de Forever qui donnent de la réputation --------------------------------------------------------------
quests = defaultdict(dict)  # quête -> { faction : points }
meta = {}                   # quête -> { cat }
for p in glob.glob(os.path.join(wdb, "q*_*.json")):
    fid = int(re.search(r"q(\d+)_", os.path.basename(p))[1])
    for r in json.load(open(p, encoding="utf-8"))["rows"]:
        v = r["reputation"] or 0
        if 0 < v <= SANE and v == int(v):
            quests[r["record_id"]][fid] = int(v)
            meta[r["record_id"]] = {"cat": r["category"]}
detail = {}
for p in glob.glob(os.path.join(wdb, "quests", "*.json")):
    d = json.load(open(p, encoding="utf-8")).get("data")
    if d:
        detail[int(os.path.basename(p)[:-5])] = d


def needs(q):
    """Ce que demande une quête quand ce ne sont que des objets : ([(objet, nombre)], à refaire ?) ; None sinon.
    À refaire : True ou False d'après Classic, None quand la quête n'existe que dans Forever (la source ne le dit pas)."""
    r = classic.get(q)
    if r:
        items = [(int(r[qi["ReqItemId%d" % j]]), int(r[qi["ReqItemCount%d" % j]])) for j in range(1, 5) if int(r[qi["ReqItemId%d" % j]])]
        kills = any(int(r[qi["ReqCreatureOrGOId%d" % j]]) for j in range(1, 5))
        return (items, bool(int(r[qi["SpecialFlags"]]) & 1)) if items and not kills else None
    d = detail.get(q)
    obj = d and d.get("objectives") or []
    if obj and all(o.get("type") == 1 and o.get("link_node") == "item" for o in obj):
        return [(int(o["link_id"]), int(o.get("amount") or 1)) for o in obj], None
    return None


def for_side(q, side):
    """La quête est-elle ouverte à ce camp ? (Classic : races demandées ; Forever : le camp de la fiche, s'il en dit un)"""
    r = classic.get(q)
    if r:
        races = int(r[qi["RequiredRaces"]])
        return races == 0 or bool(races & (ALLY_RACES if side == "A" else HORDE_RACES))
    d = detail.get(q)
    s = d and d.get("side")
    return s not in ("Alliance", "Horde") or s == ("Alliance" if side == "A" else "Horde")


def place_of(q):
    """Où est une quête, d'après sa catégorie : carte, "i:donjon", "c:CLASSE", "k:genre" ; 0 quand elle ne le dit pas"""
    c = meta[q]["cat"]
    c = c and MAP_ALIAS.get(c, c)
    if not c or c in NO_PLACE:
        return "0"
    if c in DUNGEONS:
        return '"i:%d"' % DUNGEONS[c]
    if c in CLASSES:
        return '"c:%s"' % c.upper()
    if c in KINDS:
        return '"k:%s"' % c
    return str(maps[c][1]) if c in maps else "0"


def who_of(q):
    """Pour qui : 0 tout le monde, 1 Alliance, 2 Horde ; plus 4 × les classes demandées (Classic)"""
    a, h = for_side(q, "A"), for_side(q, "H")
    r = classic.get(q)
    return (0 if a == h else 1 if a else 2) + 4 * (int(r[qi["RequiredClasses"]]) if r else 0)


def when_of(q):
    """Quand on peut la prendre, d'après Classic : (niveau demandé, quête d'avant) ; (-1, 0) quand la quête n'existe que
    dans Forever (la source ne dit pas ses conditions). Quête d'avant : positive, il faut l'avoir rendue ; négative, il
    faut l'avoir dans son journal."""
    r = classic.get(q)
    return (int(r[qi["MinLevel"]]), int(r[qi["PrevQuestId"]])) if r else (-1, 0)


guide, unknown_cat = {}, set()
for fid, fac in sorted(factions.items()):
    mine = {q: reps[fid] for q, reps in quests.items() if fid in reps}
    g = {"en": fac["en"], "side": fac["side"], "city": fac["city"]}
    if mine:
        g["n"], g["rep"] = len(mine), sum(mine.values())
        # (une à une, les plus généreuses d'abord : l'addon en fait la liste et compte celles déjà faites)
        g["q"] = [(q, v, place_of(q), who_of(q)) + when_of(q) for q, v in sorted(mine.items(), key=lambda kv: (-kv[1], kv[0]))]
        # Où sont ces quêtes : les zones qui rapportent le plus
        by = defaultdict(lambda: [0, 0])
        for q, v in mine.items():
            c = meta[q]["cat"]
            c = c and MAP_ALIAS.get(c, c)
            if c:
                by[c][0] += v; by[c][1] += 1
        zones = []
        for c, (v, n) in sorted(by.items(), key=lambda kv: (-kv[1][0], kv[0])):
            key = maps.get(c)
            if c in NO_PLACE:
                continue
            if c in DUNGEONS:
                zones.append(('"i:%d"' % DUNGEONS[c], v, n))
            elif c in CLASSES:
                zones.append(('"c:%s"' % c.upper(), v, n))
            elif c in KINDS:
                zones.append(('"k:%s"' % c, v, n))
            elif key:
                zones.append((str(key[1]), v, n))
            else:
                unknown_cat.add(c)
            if len(zones) >= MAX_ZONES:
                break
        g["z"] = zones
        # Ce qu'on peut apporter : les quêtes qui ne demandent que des objets, quand cette faction est celle qui y gagne
        # le plus (une quête d'Alterac donne quelques points à la capitale : elle ne s'y range pas)
        turn, seen = [], set()
        for q, v in mine.items():
            # (à égalité avec une autre faction, la quête va à celle qui n'est pas une capitale : champs de bataille)
            others = [(w, o) for o, w in quests[q].items() if o != fid]
            if any(w > v or (w == v and fac["city"] and not factions[o]["city"]) for w, o in others):
                continue
            nd = needs(q)
            if not nd or (fac["side"] and not for_side(q, fac["side"])):
                continue
            items, again = nd
            key = (tuple(sorted(items)), again)
            # Capitales : les dons de tissu d'abord, du plus simple au plus rare, celui à refaire en dernier
            cloth = fac["city"] and len(items) == 1 and items[0][0] in CLOTH
            order = (0, CLOTH.index(items[0][0]), 1 if again else 0) if cloth else (1, 0 if again else 1 if again is None else 2, -v)
            turn.append((order, -v, q, items, again, key))
        for _, v, q, items, again, key in sorted(turn):
            if key in seen:
                continue
            seen.add(key)
            g.setdefault("t", []).append((q, -v, items, again))
            if len(g["t"]) >= MAX_TURN:
                break
    guide[fid] = g

# --- Monstres qui donnent de la réputation (Classic) : par rang où cela s'arrête --------------------------------
ki = {n: i for i, n in enumerate(cols["creature_onkill_reputation"])}
kills = defaultdict(lambda: defaultdict(list))
for r in rows["creature_onkill_reputation"]:
    for j in ("1", "2"):
        fid, v, cap = int(r[ki["RewOnKillRepFaction" + j]]), int(r[ki["RewOnKillRepValue" + j]]), int(r[ki["MaxStanding" + j]])
        if fid in guide and v > 0 and int(r[0]) in npc_en:
            kills[fid][cap + 1].append((v, int(r[0])))  # (rang de Classic 0…7 -> 1…8, comme ns.REP_RANKS)
for fid, caps in kills.items():
    out = []
    for cap, lst in sorted(caps.items()):
        if cap < 4:
            continue  # (s'arrête avant Neutre : sans intérêt pour monter)
        names, best = [], []
        for v, npc in sorted(lst, key=lambda x: (-x[0], x[1])):
            if npc_en[npc] not in names:
                names.append(npc_en[npc]); best.append(npc)
            if len(best) >= MAX_KILL:
                break
        out.append((cap, len({npc_en[n] for _, n in lst}), best))
    if out:
        guide[fid]["k"] = out

guide = {f: g for f, g in guide.items() if g.get("n") or g.get("k")}
if unknown_cat:
    print("Catégories sans carte ni texte (laissées de côté) :", ", ".join(sorted(unknown_cat)))


def q(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


lines = [
    "local ADDON, ns = \"FORGEVER\", FORGEVER_NS -- (module Quêtes et réputations : la table partagée de FORGEVER, Data.lua)",
    "",
    "-- Comment monter chaque réputation de WoW Forever (page Persos › Réputations). Généré par tools/gen_rep_guide.py.",
    "-- Sources : table Faction du client (wago.tools) ; quêtes de Forever qui donnent de la réputation et ce qu'elles",
    "-- demandent : forever.warcraftdb.com ; quêtes à refaire et monstres : cMaNGOS classic-db (GPL-3.0). Ne pas modifier à la main.",
    "-- [faction] = { en, side = A|H, city = capitale d'un peuple, n = quêtes qui en donnent, rep = leur total,",
    "--   q = { quête, points, où (carte | \"i:donjon\" | \"c:CLASSE\" | \"k:genre\" | 0), pour qui (0 tous · 1 Alliance · 2 Horde, + 4 × classes),",
    "--     niveau demandé (-1 : conditions inconnues, quête propre à Forever), quête d'avant (rendue ; négative : dans le journal ; 0 : aucune)… },",
    "--   z = { { carte | \"c:CLASSE\" | \"k:genre\", points, quêtes } } où elles rapportent le plus,",
    "--   t = { { quête, points, à refaire (1 oui · 0 non · absent : pas dit), objet, nombre[, objet, nombre…] } } ce qu'on peut apporter,",
    "--   k = { { rang où cela s'arrête (5 amical … 8 exalté), combien de monstres, { pnj, nom anglais }… } } }",
    "ns.REP_GUIDE = {",
]
for fid, g in sorted(guide.items()):
    parts = ["en = " + q(g["en"])]
    if g["side"]:
        parts.append('side = "%s"' % g["side"])
    if g["city"]:
        parts.append("city = true")
    if g.get("n"):
        parts.append("n = %d, rep = %d" % (g["n"], g["rep"]))
        parts.append("q = { " + ", ".join("%d, %d, %s, %d, %d, %d" % q for q in g["q"]) + " }")
    if g.get("z"):
        parts.append("z = { " + ", ".join("{ %s, %d, %d }" % z for z in g["z"]) + " }")
    if g.get("t"):
        ts = []
        for quest, v, items, again in g["t"]:
            flat = ", ".join("%d, %d" % it for it in items)
            ts.append("{ %d, %d, %s, %s }" % (quest, v, "1" if again else "0" if again is False else "nil", flat))
        parts.append("t = { " + ", ".join(ts) + " }")
    if g.get("k"):
        ks = []
        for cap, n, best in g["k"]:
            ks.append("{ %d, %d, %s }" % (cap, n, ", ".join("{ %d, %s }" % (npc, q(npc_en[npc])) for npc in best)))
        parts.append("k = { " + ", ".join(ks) + " }")
    lines.append("  [%d] = { %s }," % (fid, ", ".join(parts)))
lines.append("}")
OUT.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\r\n")
print("%d factions, %d avec des quêtes, %d avec des apports, %d avec des monstres" % (
    len(guide), sum(1 for g in guide.values() if g.get("n")), sum(1 for g in guide.values() if g.get("t")), sum(1 for g in guide.values() if g.get("k"))))
