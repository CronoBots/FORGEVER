#!/usr/bin/env python3
"""Génère FORGEVER_Monstres/OuTrouverData.lua : pour chaque ingrédient, son nom (français et anglais) et les meilleures zones où
le ramasser sur des monstres ordinaires (page « Où trouver », HubOuTrouver.lua).

Usage : python -X utf8 tools/gen_ou_trouver.py <classic-db de cMaNGOS .sql.gz> <dossier des CSV du client>
  classic-db (cMaNGOS, GPL-3) : creature_template (butin de chaque monstre), creature (où il apparaît),
                                creature_loot_template, skinning_loot_template et reference_loot_template (ce qu'il lâche
                                ou ce qu'on en tire en le dépeçant, et à quel taux)
  CSV (wago.tools, wowf)      : ItemSparse (+ frFR) pour les noms, UiMapAssignment pour les cartes
Objets : ceux de ComposantsData.lua (composants des recettes) et de ReputationsOuData.lua (apports des réputations).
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
rd = lambda *p: open(os.path.join(here, "..", *p), encoding="utf-8").read()

items = set(int(i) for i in re.findall(r"^  \[(\d+)\] = \"", rd("FORGEVER", "ComposantsData.lua").split("ns.REAGENT_WHERE = {")[1].split("\n}")[0], re.M))
items |= set(int(i) for i in re.findall(r"^  \[(\d+)\] = \"", rd("FORGEVER_Quetes", "ReputationsOuData.lua").split("ns.REP_WHERE = {")[1].split("\n}")[0], re.M))
for t in re.findall(r" t = \{ (.*?) \} \}", rd("FORGEVER_Quetes", "ReputationsGuideData.lua")):
    for row in re.findall(r"\{ ([\d, ]+) \}", t):
        f = [int(x) for x in row.split(",")]
        items |= set(f[3::2])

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
       "-- [objet] = « nom français|nom anglais (vide : le même)#carte=total(e : des élites, faute de mieux):monstre,taux en %,individus,x,y;monstre…/carte=…#pareil, en dépeçant »",
       "-- (total : ce qu'un tour complet de la zone rapporte, tous ses monstres ordinaires comptés, pas seulement les trois cités)",
       "-- Les zones où le ramasser sur des monstres ordinaires, la meilleure d'abord ; sans « # » : aucune zone connue.",
       "ns.FIND = {"]
stat = defaultdict(int)
fams = defaultdict(list)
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
    out.append('  [%d] = "%s|%s%s",' % (it, esc(fr), "" if en == fr else esc(en), ("#" + txt + ("#" + cut_txt if cut_txt else "")) if (txt or cut_txt) else ""))
    stat["objets"] += 1; stat["avec des zones"] += bool(txt); stat["à dépecer"] += bool(cut_txt)
    fams[family.get(it, "other")].append(it)
out.append("}")
out.append("-- Les familles, dans l'ordre de la page : { clé, « objet,objet… » } (classe de la table Item du client)")
out.append("ns.FIND_FAMILIES = {")
for f in FAMILIES:
    if fams[f]:
        out.append('  { "%s", "%s" },' % (f, ",".join(str(i) for i in fams[f])))
out.append("}")
open(os.path.join(here, "..", "FORGEVER_Monstres", "OuTrouverData.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
print(dict(stat))
