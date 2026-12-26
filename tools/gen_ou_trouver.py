#!/usr/bin/env python3
"""Génère FORGEVER_Monstres/OuTrouverData.lua : pour chaque ingrédient, son nom (français et anglais) et les meilleures zones où
le ramasser sur des monstres ordinaires (page « Où trouver », HubOuTrouver.lua).

Usage : python -X utf8 tools/gen_ou_trouver.py <classic-db de cMaNGOS .sql.gz> <dossier des CSV du client>
  classic-db (cMaNGOS, GPL-3) : creature_template (butin de chaque monstre), creature (où il apparaît),
                                creature_loot_template, skinning_loot_template et reference_loot_template (ce qu'il lâche
                                ou ce qu'on en tire en le dépeçant, et à quel taux)
  CSV (wago.tools, wowf)      : ItemSparse (+ frFR) pour les noms, UiMapAssignment pour les cartes, AreaTable pour
                                rattacher une sous-zone de pêche à sa zone
  classic-db, pour la récolte : gameobject_template (le filon ou le plant, par son nom anglais) et
                                gameobject_loot_template (ce qu'il donne : le minerai, mais aussi les pierres et les gemmes)
Objets : ceux de ComposantsData.lua (composants des recettes) et de ReputationsOuData.lua (apports des réputations),
tous les composants de toutes les recettes (RecipeDetailsData.lua : barres, rouleaux d'étoffe…), et tout ce que donnent
les filons et les plants de RecoltesData.lua (27/12/2026 : la page ne connaissait que 6 minerais et 16 herbes).
Monstres : seulement ceux de MonstresZoneData.lua, jamais les rares, dans leur zone ; les élites seulement pour un objet
qu'aucun monstre ordinaire ne donne (cuir de diablosaure).
Une zone vaut la somme, sur ses monstres, de « nombre d'individus × taux » : ce qu'un tour complet rapporte."""
import csv, gzip, os, re, sys
from collections import defaultdict

sql, client = sys.argv[1:3]
here = os.path.dirname(os.path.abspath(__file__))
MIN_CHANCE = 1.0   # (en % : en dessous, ce n'est pas un endroit où aller exprès)
MAX_ZONES, MAX_MOBS = 4, 3
MIN_SCORE = 0.5    # (objets attendus pour un tour complet de la zone)
MIN_GATHER = 0.1   # (en % : une gemme rare d'un filon compte, on mine de toute façon)
rd = lambda *p: open(os.path.join(here, "..", *p), encoding="utf-8").read()

items = set(int(i) for i in re.findall(r"^  \[(\d+)\] = \"", rd("FORGEVER", "ComposantsData.lua").split("ns.REAGENT_WHERE = {")[1].split("\n}")[0], re.M))
items |= set(int(i) for i in re.findall(r"^  \[(\d+)\] = \"", rd("FORGEVER_Quetes", "ReputationsOuData.lua").split("ns.REP_WHERE = {")[1].split("\n}")[0], re.M))
for t in re.findall(r" t = \{ (.*?) \} \}", rd("FORGEVER_Quetes", "ReputationsGuideData.lua")):
    for row in re.findall(r"\{ ([\d, ]+) \}", t):
        f = [int(x) for x in row.split(",")]
        items |= set(f[3::2])

for row in re.findall(r'^    "\d+\|\d+\|\d+\|\d+\|\d+\|([\d:,]*)",$', rd("FORGEVER", "RecipeDetailsData.lua"), re.M):
    items |= set(int(i) for i in re.findall(r"(\d+):\d+", row))
# Filons et plants, dans l'ordre de ns.NODES (leur numéro sert dans le jeu) : (métier, compétence, objet, nom anglais)
NODES = [(int(a), int(b), int(c), d) for a, b, c, d in re.findall(r'^  \{ (\d+), (\d+), (\d+), "([^"]*)", "[^"]*" \},$', rd("FORGEVER", "RecoltesData.lua"), re.M)]
node_names = set(n[3] for n in NODES)
items |= set(n[2] for n in NODES)

# Monstres ordinaires de chaque zone : [monstre] -> cartes
plain, elite = defaultdict(set), set()
for mp, text in re.findall(r'^  \[(\d+)\] = "(.*)",$', rd("FORGEVER_Monstres", "MonstresZoneData.lua"), re.M):
    for flag, ids in re.findall(r"\|([a-z]*)\|([\d,]+)\|\d*(?:\\n|$)", text):
        if flag in ("", "e"):  # (les élites : seulement pour un objet qu'aucun monstre ordinaire ne donne)
            for i in ids.split(","):
                plain[int(i)].add(int(mp))
                if flag == "e":
                    elite.add(int(i))

rect = {}
for r in csv.DictReader(open(os.path.join(client, "UiMapAssignment.csv"), encoding="utf-8")):
    mp = int(r["UiMapID"])
    if int(r["OrderIndex"]) == 0 and mp not in rect and float(r["Region_3"]) > float(r["Region_0"]):
        rect[mp] = (int(r["MapID"]), float(r["Region_0"]), float(r["Region_1"]), float(r["Region_3"]), float(r["Region_4"]))

cols, cur, ins = {}, None, None
tpl, spawns, loot, ref = {}, defaultdict(list), defaultdict(list), defaultdict(list)
skin = defaultdict(list)
go_loot, go_ids = defaultdict(list), defaultdict(list)  # [butin] -> lignes ; [nom anglais] -> [butin de chaque objet du monde à ce nom]
go_tpl, go_spawn = {}, defaultdict(list)                # [objet du monde] -> (butin, nom) ; -> [(continent, x, y)]
pools = set()
fish_loot, box_loot = defaultdict(list), defaultdict(list)  # [zone du jeu] -> lignes ; [objet qui s'ouvre] -> lignes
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
    if ins == "gameobject_template":
        for r in re.findall(r"\(((?:[^()']|'(?:[^'\\]|\\.|'')*')*)\)", l):
            f = dict(zip(cols[ins], re.findall(r"'(?:[^'\\]|\\.|'')*'|[^,]+", r)))
            nm = f["name"].strip("'").replace("\\'", "'").replace("''", "'")
            if int(f["type"]) == 3 and int(f["data1"]) > 0:
                if nm in node_names:
                    go_ids[nm].append(int(f["data1"]))
                else:
                    go_tpl[int(f["entry"])] = (int(f["data1"]), nm)
            elif int(f["type"]) == 25 and int(f["data1"]) > 0:  # (un banc de poissons)
                go_tpl[int(f["entry"])] = (int(f["data1"]), nm)
                pools.add(int(f["entry"]))
    elif ins == "gameobject":
        for r in re.findall(r"\(((?:[^()']|'(?:[^'\\]|\\.|'')*')*)\)", l):
            f = dict(zip(cols[ins], re.findall(r"'(?:[^'\\]|\\.|'')*'|[^,]+", r)))
            if int(f["map"]) in (0, 1):
                go_spawn[int(f["id"])].append((int(f["map"]), float(f["position_x"]), float(f["position_y"])))
    elif ins in ("gameobject_loot_template", "fishing_loot_template", "item_loot_template"):
        for r in re.findall(r"\(((?:[^()']|'(?:[^'\\]|\\.|'')*')*)\)", l):
            f = dict(zip(cols[ins], re.findall(r"'(?:[^'\\]|\\.|'')*'|[^,]+", r)))
            (go_loot if ins == "gameobject_loot_template" else fish_loot if ins == "fishing_loot_template" else box_loot)[int(f["entry"])].append((int(f["item"]), float(f["ChanceOrQuestChance"]), int(f["groupid"]), int(f["mincountOrRef"]), int(f["maxcount"])))
    if ins in ("creature_template", "creature", "creature_loot_template", "reference_loot_template", "skinning_loot_template"):
        for r in re.findall(r"\(((?:[^()']|'(?:[^'\\]|\\.|'')*')*)\)", l):
            f = dict(zip(cols[ins], re.findall(r"'(?:[^'\\]|\\.|'')*'|[^,]+", r)))
            if ins == "creature_template":
                if int(f["Entry"]) in plain:
                    tpl[int(f["Entry"])] = (int(f["LootId"]), int(f["SkinningLootId"]))
            elif ins == "creature":
                if int(f["id"]) in plain:
                    spawns[int(f["id"])].append((int(f["map"]), float(f["position_x"]), float(f["position_y"])))
            else:
                row = (int(f["item"]), float(f["ChanceOrQuestChance"]), int(f["groupid"]), int(f["mincountOrRef"]), int(f["maxcount"]))
                (loot if ins == "creature_loot_template" else skin if ins == "skinning_loot_template" else ref)[int(f["entry"])].append(row)


def chances(rows, depth=0):
    """{objet: taux en %} d'une table de butin (objets de quête écartés ; groupes à parts égales ; références suivies)"""
    out = defaultdict(float)
    groups = defaultdict(list)
    for r in rows:
        groups[r[2]].append(r)
    for g, rs in groups.items():
        explicit = sum(abs(r[1]) for r in rs if r[1] != 0 and r[3] > 0)
        zero = [r for r in rs if r[1] == 0 and r[3] > 0]
        share = max(0.0, 100.0 - explicit) / len(zero) if zero and g > 0 else 0.0
        for item, ch, _, mc, mx in rs:
            if mc < 0:  # (une référence : tirée « mx » fois avec ce taux)
                if depth < 3 and ch > 0:
                    for it, c in chances(ref.get(-mc, []), depth + 1).items():
                        out[it] += min(100.0, ch * max(1, mx)) / 100.0 * c
            elif ch > 0:
                out[item] += ch
            elif ch == 0 and g > 0:
                out[item] += share
    return out


# Récolte : [objet] -> [(numéro du filon ou du plant dans ns.NODES, taux en %)]. Plusieurs objets du monde portent le
# même nom : la table de butin la plus répandue fait foi. L'objet principal du filon vaut toujours 100.
gather = defaultdict(list)
for i, (line, rank, main, en) in enumerate(NODES, 1):
    ids = go_ids.get(en, [])
    got = {}
    if ids:
        best = max(sorted(set(ids)), key=ids.count)
        got = {it: min(c, 100.0) for it, c in chances(go_loot.get(best, [])).items() if c >= MIN_GATHER}
    got[main] = 100.0
    for it, c in got.items():
        gather[it].append((i, c))
items |= set(gather)

# Pêche : [objet] -> [(carte, taux en % par prise)]. La table est rangée par zone du jeu ; seules les zones qui ont leur
# propre carte comptent (les sous-zones gardent le poisson de leur zone).
area_map = {}
for r in csv.DictReader(open(os.path.join(client, "UiMapAssignment.csv"), encoding="utf-8")):
    if int(r["AreaID"]) > 0 and int(r["OrderIndex"]) == 0 and int(r["UiMapID"]) in rect:
        area_map.setdefault(int(r["AreaID"]), int(r["UiMapID"]))
parent = {int(r["ID"]): int(r["ParentAreaID"]) for r in csv.DictReader(open(os.path.join(client, "AreaTable.csv"), encoding="utf-8"))}
fishing = defaultdict(dict)
for area, rows in fish_loot.items():
    up, hops = area, 0
    while up and up not in area_map and hops < 5:  # (une sous-zone : la carte de sa zone)
        up, hops = parent.get(up, 0), hops + 1
    mp = area_map.get(up)
    if mp:
        for it, c in chances(rows).items():
            if it in items and c >= 2.0:
                fishing[it][mp] = max(fishing[it].get(mp, 0), min(c, 100.0))
# Dans un objet qui s'ouvre (palourde, caisse) : [objet] -> [(contenant, taux en %)]
boxes = defaultdict(list)
for box, rows in box_loot.items():
    for it, c in chances(rows).items():
        if it in items and c >= 1.0 and box != it:
            boxes[it].append((box, min(c, 100.0)))
# Posé dans le monde (cristaux d'Un'Goro, sang des héros) : [objet][carte] -> (endroits, x, y), hors filons et plants
# (les rectangles des cartes se chevauchent : un endroit appartient à la zone du monstre ordinaire le plus proche,
#  d'après MonstresZoneData.lua ; aucun monstre à moins de 300 m : écarté)
CELL = 150.0
grid = defaultdict(list)
for npc, pts in spawns.items():
    if len(plain[npc]) == 1:
        mp = next(iter(plain[npc]))
        for c, x, y in pts:
            grid[(c, int(x // CELL), int(y // CELL))].append((x, y, mp))
def zone_of(c, x, y):
    best, bd = None, 300.0 ** 2
    gx, gy = int(x // CELL), int(y // CELL)
    for dx in (-2, -1, 0, 1, 2):
        for dy in (-2, -1, 0, 1, 2):
            for px, py, mp in grid.get((c, gx + dx, gy + dy), ()):
                d = (px - x) ** 2 + (py - y) ** 2
                if d < bd:
                    best, bd = mp, d
    return best
ground, pool_spots = defaultdict(dict), defaultdict(dict)
for go, (lootid, nm) in go_tpl.items():
    got = {it: c for it, c in chances(go_loot.get(lootid, [])).items() if it in items and c >= 10.0}
    if not got or not go_spawn.get(go):
        continue
    for c, x, y in go_spawn[go]:
        mp = zone_of(c, x, y)
        if mp in rect:
            cont, x0, y0, x1, y1 = rect[mp]
            for it in got:
                (pool_spots if go in pools else ground)[it].setdefault(mp, []).append(((y1 - y) / (y1 - y0) * 100, (x1 - x) / (x1 - x0) * 100))

# [objet][carte] -> [(monstre, taux, individus, x, y)] : sur le cadavre (zones), en le dépeçant (skins)
zones = defaultdict(lambda: defaultdict(list))
skins = defaultdict(lambda: defaultdict(list))
for npc, (lootid, skinid) in sorted(tpl.items()):
    got = {it: c for it, c in chances(loot.get(lootid, [])).items() if it in items and c >= MIN_CHANCE}
    cut = {it: c for it, c in chances(skin.get(skinid, [])).items() if it in items and c >= MIN_CHANCE} if skinid else {}
    if not (got or cut):
        continue
    for mp in sorted(plain[npc]):
        if mp not in rect:
            continue
        cont, x0, y0, x1, y1 = rect[mp]
        pts = [((y1 - y) / (y1 - y0) * 100, (x1 - x) / (x1 - x0) * 100) for c, x, y in spawns[npc] if c == cont and x0 <= x <= x1 and y0 <= y <= y1]
        if not pts:
            continue
        cx, cy = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
        px, py = min(pts, key=lambda p: (p[0] - cx) ** 2 + (p[1] - cy) ** 2)  # (un vrai individu, au cœur du groupe)
        for it, c in got.items():
            zones[it][mp].append((npc, min(c, 100.0), len(pts), px, py))
        for it, c in cut.items():
            skins[it][mp].append((npc, min(c, 100.0), len(pts), px, py))

names = {}
for path, k in (("ItemSparse.csv", 1), ("ItemSparse.frFR.csv", 0)):
    for r in csv.DictReader(open(os.path.join(client, path), encoding="utf-8")):
        i = int(r["ID"])
        if i in items and r.get("Display_lang"):
            names.setdefault(i, ["", ""])[k] = r["Display_lang"]

# Familles (classe et sous-classe de la table Item du client), dans l'ordre de la page
FAMILIES = ["cloth", "leather", "metal", "herb", "elem", "ench", "food", "parts", "use", "quest", "other"]
SUB7 = {5: "cloth", 6: "leather", 7: "metal", 9: "herb", 10: "elem", 12: "ench", 8: "food", 1: "parts"}
family = {}
for r in csv.DictReader(open(os.path.join(client, "Item.csv"), encoding="utf-8")):
    i = int(r["ID"])
    if i in items:
        c, s = int(r["ClassID"]), int(r["SubclassID"])
        family[i] = SUB7.get(s, "other") if c == 7 else "use" if c == 0 else "quest" if c in (12, 15) else "other"

esc = lambda s: s.replace("\\", "\\\\").replace('"', '\\"').replace("|", "/").replace("#", "")
out = ["local ADDON, ns = \"FORGEVER\", FORGEVER_NS -- (module Monstres : la table partagée de FORGEVER, Data.lua)", "",
       "-- Où trouver un ingrédient. Généré par tools/gen_ou_trouver.py : ne pas modifier à la main.",
       "-- Sources : noms de la table ItemSparse du client (wago.tools) ; butin et lieux des monstres de classic-db de cMaNGOS",
       "-- (GPL-3.0, github.com/cmangos/classic-db : valeurs de Classic), voir NOTICE.md.",
       "-- [objet] = « nom français|nom anglais (vide : le même)#carte=total(e : des élites, faute de mieux):monstre,taux en %,individus,x,y;monstre…/carte=…#pareil, en dépeçant#filon ou plant (son rang dans ns.NODES),taux en %;filon…#carte,taux en % par prise;carte… (pêche)#contenant,taux en %;… (objet qui s'ouvre)#carte,endroits,x,y(p : un banc de poissons);… (posé dans le monde) »",
       "-- (récolte : gameobject_loot_template de classic-db ; les lieux des filons et des plants sont dans RecoltesData.lua)",
       "-- (total : ce qu'un tour complet de la zone rapporte, tous ses monstres ordinaires comptés, pas seulement les trois cités)",
       "-- Les zones où le ramasser sur des monstres ordinaires, la meilleure d'abord ; sans « # » : aucune zone connue.",
       "ns.FIND = {"]
stat = defaultdict(int)
fams = defaultdict(list)
box_used = set()
for it in sorted(items):
    fr, en = names.get(it, ["", ""])
    if not (fr or en):
        stat["sans nom, écartés"] += 1
        continue
    fr, en = fr or en, en or fr
    def zone_text(by_map):
        best = []
        # (monstres ordinaires d'abord ; les élites seulement si aucun monstre ordinaire ne le donne)
        easy = {mp: [m for m in mobs if m[0] not in elite] for mp, mobs in by_map.items()}
        hard = not any(easy.values())
        for mp, mobs in (by_map if hard else easy).items():
            score = sum(c / 100.0 * n for _, c, n, _, _ in mobs)
            if score >= MIN_SCORE:
                mobs = sorted(mobs, key=lambda m: (-m[1] * m[2], m[0]))[:MAX_MOBS]
                best.append((-score, mp, mobs))
        best.sort()
        return "/".join("%d=%.1f%s:%s" % (mp, -sc, "e" if hard else "", ";".join("%d,%s,%d,%.1f,%.1f" % (n, ("%.1f" % c).rstrip("0").rstrip("."), k, x, y) for n, c, k, x, y in mobs)) for sc, mp, mobs in best[:MAX_ZONES])
    txt, cut_txt = zone_text(zones.get(it, {})), zone_text(skins.get(it, {}))
    g_txt = ";".join("%d,%s" % (i, ("%.1f" % c).rstrip("0").rstrip(".")) for i, c in sorted(gather.get(it, []), key=lambda g: (-g[1], g[0])))
    f_txt = ";".join("%d,%s" % (mp, ("%.1f" % c).rstrip("0").rstrip(".")) for mp, c in sorted(fishing.get(it, {}).items(), key=lambda g: (-g[1], g[0]))[:6])
    b_txt = ";".join("%d,%s" % (b, ("%.1f" % c).rstrip("0").rstrip(".")) for b, c in sorted(boxes.get(it, []), key=lambda g: (-g[1], g[0]))[:3])
    for b, _ in sorted(boxes.get(it, []), key=lambda g: (-g[1], g[0]))[:3]:
        box_used.add(b)
    spots = []
    for kind, src in (("", ground), ("p", pool_spots)):  # (p : un banc de poissons, pas un objet posé)
        for mp, pts in src.get(it, {}).items():
            cx, cy = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
            px, py = min(pts, key=lambda p: (p[0] - cx) ** 2 + (p[1] - cy) ** 2)
            spots.append((-len(pts), mp, px, py, kind))
    o_txt = ";".join("%d,%d,%.1f,%.1f%s" % (mp, -n, x, y, k) for n, mp, x, y, k in sorted(spots)[:5])
    stat["à pêcher"] += bool(f_txt); stat["dans un contenant"] += bool(b_txt); stat["posés dans le monde"] += bool(o_txt)
    tail = [txt, cut_txt, g_txt, f_txt, b_txt, o_txt]
    while tail and not tail[-1]:
        tail.pop()
    out.append('  [%d] = "%s|%s%s",' % (it, esc(fr), "" if en == fr else esc(en), "".join("#" + t for t in tail)))
    stat["objets"] += 1; stat["avec des zones"] += bool(txt); stat["à dépecer"] += bool(cut_txt); stat["à récolter"] += bool(g_txt)
    fams[family.get(it, "other")].append(it)
out.append("}")
out.append("-- Les objets qui s'ouvrent (palourdes, caisses) cités plus haut : « nom français|nom anglais »")
out.append("ns.FIND_BOXES = {")
box_names = {}
for path, k in (("ItemSparse.csv", 1), ("ItemSparse.frFR.csv", 0)):
    for r in csv.DictReader(open(os.path.join(client, path), encoding="utf-8")):
        if int(r["ID"]) in box_used and r.get("Display_lang"):
            box_names.setdefault(int(r["ID"]), ["", ""])[k] = r["Display_lang"]
for b in sorted(box_used):
    fr, en = box_names.get(b, ["", ""])
    if fr or en:
        out.append('  [%d] = "%s|%s",' % (b, esc(fr or en), "" if (en or fr) == (fr or en) else esc(en)))
out.append("}")
out.append("-- Les familles, dans l'ordre de la page : { clé, « objet,objet… » } (classe de la table Item du client)")
out.append("ns.FIND_FAMILIES = {")
for f in FAMILIES:
    if fams[f]:
        out.append('  { "%s", "%s" },' % (f, ",".join(str(i) for i in fams[f])))
out.append("}")
open(os.path.join(here, "..", "FORGEVER_Monstres", "OuTrouverData.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
print(dict(stat))
