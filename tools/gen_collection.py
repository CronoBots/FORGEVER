# -*- coding: utf-8 -*-
"""Montures et mascottes : la liste du jeu, et où obtenir chacune.

Écrit FORGEVER/CollectionData.lua.

  python tools/gen_collection.py <db.sql.gz de cMaNGOS classic-db> <dossier des tables du client> <dossier QuestieDB>

Sources :
  - tables du client WoW Forever (wago.tools, produit wowf) : Mount (+ frFR), BattlePetSpecies, ItemEffect,
    ItemXItemEffect, ItemSparse (+ frFR), UiMapAssignment, Map (+ frFR) ;
  - cMaNGOS classic-db (GPL-2) : npc_vendor, npc_vendor_template, creature_template, creature,
    creature_loot_template, reference_loot_template, quest_template, item_loot_template,
    gameobject_loot_template, gameobject_template ;
  - QuestieDB (GPL-3), l10n/Forever/lookupNpcs/frFR.lua : noms français des personnages ; ses récompenses de quêtes
    (FORGEVER_Quetes/RecompensesData.lua) pour les quêtes propres à Forever.
Le jeu ne donne aucun texte de provenance (colonne SourceText vide) : d'où ce croisement. Une monture ou une
mascotte propre à Forever, absente de ces tables, reste sans provenance — rien n'est inventé.
"""
import csv, gzip, os, re, sys
from collections import defaultdict

sql, client, questie = sys.argv[1:4]
here = os.path.dirname(os.path.abspath(__file__))
rdcsv = lambda n: list(csv.DictReader(open(os.path.join(client, n), encoding="utf-8")))

mounts, mounts_fr = rdcsv("Mount.csv"), {r["ID"]: r["Name_lang"] for r in rdcsv("Mount_frFR.csv")}
pets = rdcsv("BattlePetSpecies.csv")
eff = {r["ID"]: int(r["SpellID"]) for r in rdcsv("ItemEffect.csv")}
spell_items = defaultdict(list)
for r in rdcsv("ItemXItemEffect.csv"):
    if r["ItemEffectID"] in eff:
        spell_items[eff[r["ItemEffectID"]]].append(int(r["ItemID"]))
sparse = {int(r["ID"]): r for r in rdcsv("ItemSparse.csv")}
sparse_fr = {int(r["ID"]): r["Display_lang"] for r in rdcsv("ItemSparse.frFR.csv")}
npc_fr = {}
for m in re.finditer(r'^\[(\d+)\] = \{"((?:[^"\\]|\\.)*)"', open(os.path.join(questie, "l10n", "Forever", "lookupNpcs", "frFR.lua"), encoding="utf-8").read(), re.M):
    npc_fr[int(m[1])] = m[2].replace('\\"', '"')

rect = defaultdict(list)
for r in rdcsv("UiMapAssignment.csv"):
    mp = int(r["UiMapID"])
    if int(r["OrderIndex"]) == 0 and float(r["Region_3"]) > float(r["Region_0"]) and int(r["MapID"]) in (0, 1) and mp > 1400:
        rect[int(r["MapID"])].append((mp, float(r["Region_0"]), float(r["Region_1"]), float(r["Region_3"]), float(r["Region_4"])))
def place(c, x, y):
    """(carte, x %, y %) : la plus petite carte du continent qui contient le point (une ville avant sa région)"""
    best = None
    for mp, x0, y0, x1, y1 in rect.get(c, ()):
        if x0 <= x <= x1 and y0 <= y <= y1 and mp not in (1414, 1415):
            a = (x1 - x0) * (y1 - y0)
            if not best or a < best[0]:
                best = (a, mp, round((y1 - y) / (y1 - y0) * 100, 1), round((x1 - x) / (x1 - x0) * 100, 1))
    return best and best[1:]

def side(mask):
    """« A », « H » ou « » d'après les races permises (masque du jeu, 0 ou -1 : tout le monde)"""
    mask = int(mask)
    if mask in (0, -1): return ""
    a, h = mask & 0x4D, mask & 0xB2   # (humain, nain, elfe de la nuit, gnome ; orc, mort-vivant, tauren, troll)
    return "A" if a and not h else "H" if h and not a else ""

# Les objets qui apprennent une monture ou une mascotte
wanted = set()
for m in mounts: wanted |= set(spell_items.get(int(m["SourceSpellID"]), []))
for p in pets: wanted |= set(spell_items.get(int(p["SummonSpellID"]), []))

cols, cur, ins = {}, None, None
tpl, spawn = {}, defaultdict(list)
vend, vend_tpl = defaultdict(set), defaultdict(set)            # [objet] -> personnages ; [objet] -> modèles de marchand
loot, ref, box, goloot = defaultdict(list), defaultdict(list), defaultdict(list), defaultdict(list)
quests, gos, item_names = defaultdict(list), {}, {}
ROW = re.compile(r"\(((?:[^()']|'(?:[^'\\]|\\.|'')*')*)\)")
CELL = re.compile(r"'(?:[^'\\]|\\.|'')*'|[^,]+")
txt = lambda s: s.strip("'").replace("\\'", "'").replace("''", "'").replace('\\"', '"')
for l in gzip.open(sql, "rt", encoding="utf-8", errors="replace"):
    m = re.match(r"CREATE TABLE `(\w+)`", l)
    if m:
        cur = m[1]; cols[cur] = []
        continue
    if cur:
        m = re.match(r"\s+`(\w+)` ", l)
        if m:
            cols[cur].append(m[1]); continue
        if l.startswith(")"): cur = None
    m = re.match(r"INSERT INTO `(\w+)` (?:\([^)]*\) )?VALUES", l)
    if m:
        ins = m[1]; l = l[m.end():]
    elif not l.startswith("("):
        continue
    if ins not in ("creature_template", "creature", "npc_vendor", "npc_vendor_template", "creature_loot_template", "reference_loot_template",
                   "quest_template", "item_loot_template", "gameobject_loot_template", "gameobject_template", "item_template"):
        continue
    for r in ROW.findall(l):
        f = dict(zip(cols[ins], CELL.findall(r)))
        if ins == "creature_template":
            tpl[int(f["Entry"])] = (txt(f["Name"]), int(f["LootId"]), int(f["VendorTemplateId"]), int(f["Rank"]), int(f["MaxLevel"]))
        elif ins == "creature":
            spawn[int(f["id"])].append((int(f["map"]), float(f["position_x"]), float(f["position_y"])))
        elif ins == "npc_vendor":
            if int(f["item"]) in wanted: vend[int(f["item"])].add(int(f["entry"]))
        elif ins == "npc_vendor_template":
            if int(f["item"]) in wanted: vend_tpl[int(f["item"])].add(int(f["entry"]))
        elif ins == "quest_template":
            got = [int(f[k]) for k in ("RewItemId1", "RewItemId2", "RewItemId3", "RewItemId4", "RewChoiceItemId1", "RewChoiceItemId2", "RewChoiceItemId3", "RewChoiceItemId4", "RewChoiceItemId5", "RewChoiceItemId6")]
            for it in got:
                if it in wanted: quests[it].append((int(f["entry"]), txt(f["Title"]), side(f["RequiredRaces"])))
        elif ins == "gameobject_template":
            if int(f["type"]) == 3 and int(f["data1"]) > 0: gos[int(f["data1"])] = txt(f["name"])
        elif ins == "item_template":
            item_names[int(f["entry"])] = txt(f["name"])
        else:
            row = (int(f["item"]), float(f["ChanceOrQuestChance"]), int(f["groupid"]), int(f["mincountOrRef"]), int(f["maxcount"]))
            (loot if ins == "creature_loot_template" else ref if ins == "reference_loot_template" else box if ins == "item_loot_template" else goloot)[int(f["entry"])].append(row)

def chances(rows, depth=0):
    """{objet: taux en %} d'une table de butin (groupes à parts égales ; références suivies)"""
    out, groups = defaultdict(float), defaultdict(list)
    for r in rows: groups[r[2]].append(r)
    for g, rs in groups.items():
        explicit = sum(abs(r[1]) for r in rs if r[1] != 0 and r[3] > 0)
        zero = [r for r in rs if r[1] == 0 and r[3] > 0]
        share = max(0.0, 100.0 - explicit) / len(zero) if zero and g > 0 else 0.0
        for item, ch, _, mc, mx in rs:
            if mc < 0:
                if depth < 3 and ch > 0:
                    for it, c in chances(ref.get(-mc, []), depth + 1).items():
                        out[it] += min(100.0, ch * max(1, mx)) / 100.0 * c
            elif ch != 0: out[item] += abs(ch)
            elif g > 0: out[item] += share
    return out

# Quêtes de Forever (QuestieDB, déjà dans l'addon : FORGEVER_Quetes/RecompensesData.lua) : celles que cMaNGOS n'a pas
known_q = set(q for v in quests.values() for q, _, _ in v)
for chunk in re.findall(r'^  \[\d+\] = "(.*)",$', open(os.path.join(here, "..", "FORGEVER_Quetes", "RecompensesData.lua"), encoding="utf-8").read(), re.M):
    for part in chunk.split(";"):
        f = part.split(":")
        if len(f) >= 5 and f[4]:
            for it in f[4].split(","):
                if it.isdigit() and int(it) in wanted and (int(f[0]), int(it)) not in known_q and not any(q == int(f[0]) for q, _, _ in quests[int(it)]):
                    quests[int(it)].append((int(f[0]), "", ""))

by_vendor_tpl = defaultdict(list)
for npc, t in tpl.items():
    if t[2]: by_vendor_tpl[t[2]].append(npc)
for it, ts in vend_tpl.items():
    for t in ts: vend[it] |= set(by_vendor_tpl.get(t, []))
drops = defaultdict(list)                       # [objet] -> [(taux, personnage)]
by_loot = defaultdict(list)
for npc, t in tpl.items():
    if t[1]: by_loot[t[1]].append(npc)
for lid, rows in loot.items():
    for it, c in chances(rows).items():
        if it in wanted and c > 0:
            for npc in by_loot.get(lid, []):
                if spawn.get(npc) or True: drops[it].append((c, npc))
boxes, objs = defaultdict(list), defaultdict(list)
for b, rows in box.items():
    for it, c in chances(rows).items():
        if it in wanted and c > 0: boxes[it].append((c, b))
for g, rows in goloot.items():
    for it, c in chances(rows).items():
        if it in wanted and c > 0 and g in gos: objs[it].append((c, gos[g]))

used_npc, used_inst = {}, set()
inst_en = {int(r["ID"]): r["MapName_lang"] for r in rdcsv("Map.csv")}
inst_fr = {int(r["ID"]): r["MapName_lang"] for r in rdcsv("Map.frFR.csv")}
# (les salles des officiers PvP : la table du client leur donne un nom technique)
inst_fr.update({449: "Hurlevent, salle des Champions", 450: "Orgrimmar, salle des Légendes"})
inst_en.update({449: "Stormwind, Champion's Hall", 450: "Orgrimmar, Hall of Legends"})
def npc_place(npc):
    """« personnage,carte,x,y » (carte 0 et pas de point : dans un donjon ou introuvable)"""
    pts = spawn.get(npc, [])
    for c, x, y in pts:
        p = c in (0, 1) and place(c, x, y)
        if p: return "%d,%d,%s,%s" % (npc, p[0], ("%g" % p[1]), ("%g" % p[2]))
    if pts: used_inst.add(pts[0][0])
    return "%d,%d,0,0" % (npc, -pts[0][0] if pts else 0)   # (négatif : le numéro du donjon)

def sources(item):
    out = []
    for npc in sorted(vend.get(item, []), key=lambda n: (not spawn.get(n), n))[:4]:
        if npc in tpl and spawn.get(npc):
            used_npc[npc] = tpl[npc][0]; out.append("v" + npc_place(npc))
    seen = set()
    for c, npc in sorted(drops.get(item, []), key=lambda d: (-d[0], d[1])):
        nm = tpl[npc][0]
        if nm in seen or not spawn.get(npc): continue
        seen.add(nm)
        if len(seen) > 3: break
        used_npc[npc] = nm; out.append("d" + npc_place(npc) + ",%g" % round(c, 2 if c < 1 else 1))
    # (vendue par un marchand : ses quêtes sont les échanges d'anciennes montures de Classic, pas une façon de l'obtenir)
    for q, title, sd in ([] if out else sorted(quests.get(item, []))[:3]):
        out.append("q%d,%s,%s" % (q, sd, title.replace(";", ",").replace("|", "/")))
    for c, b in sorted(boxes.get(item, []), reverse=True)[:2]:
        out.append("b%d,%g" % (b, round(c, 2 if c < 1 else 1)))
    for c, nm in sorted(objs.get(item, []), reverse=True)[:1]:
        out.append("o%s,%g" % (nm.replace(";", ",").replace("|", "/"), round(c, 1)))
    return out

def item_of(spell):
    """L'objet qui l'apprend : celui qui a une provenance d'abord, puis le plus petit numéro"""
    its = sorted(spell_items.get(spell, []))
    its.sort(key=lambda i: (not (vend.get(i) or drops.get(i) or quests.get(i) or boxes.get(i) or objs.get(i)), i))
    return its
q = lambda s: s.replace("\\", "\\\\").replace('"', '\\"')
# Montures de la vallée d'Alterac : le jeu ne limite pas l'objet par race, mais seul un camp peut gagner cette réputation
CAMP = {19029: "H", 19030: "A"}
def line(key, fr, en, spell, items, extra=""):
    it = items[0] if items else 0
    sp = sparse.get(it, {})
    src = []
    for i in items:
        src = sources(i)
        if src: it, sp = i, sparse.get(i, {}); break
    return '  [%s] = "%s|%s|%d|%d|%s|%s|%s|%s|%s|%s%s",' % (key, q(fr), q(en), spell, it, CAMP.get(it) or (side(sp.get("AllowableRace_0", 0)) if sp else ""),
        sp.get("OverallQualityID", "") if sp else "", sp.get("BuyPrice", "0") if sp else "0",
        (sp.get("MinFactionID", "0") + "," + sp.get("MinReputation", "0")) if sp and int(sp.get("MinFactionID", 0)) else "",
        sp.get("RequiredLevel", "0") if sp else "0", ";".join(src), extra), bool(src), it

out_m, out_p, stat = [], [], defaultdict(int)
for m in sorted(mounts, key=lambda r: int(r["ID"])):
    if m["Name_lang"].startswith("[PH]") or not m["Name_lang"]: stat["montures écartées ([PH])"] += 1; continue
    items = item_of(int(m["SourceSpellID"]))
    l, ok, it = line(m["ID"], mounts_fr.get(m["ID"]) or m["Name_lang"], m["Name_lang"], int(m["SourceSpellID"]), items)
    out_m.append(l); stat["montures"] += 1; stat["montures avec provenance"] += ok; stat["montures sans objet"] += not items
    if not ok: print("  monture sans provenance :", m["ID"], m["Name_lang"], items[:3])
for p in sorted(pets, key=lambda r: int(r["ID"])):
    cr = int(p["CreatureID"])
    en = tpl.get(cr, ("",))[0]
    items = item_of(int(p["SummonSpellID"]))
    if not en and items: en = sparse.get(items[0], {}).get("Display_lang", "")
    fr = npc_fr.get(cr) or (items and sparse_fr.get(items[0])) or en
    if not en and not fr: stat["mascottes écartées (sans nom)"] += 1; continue
    l, ok, it = line(p["ID"], fr or en, en or fr, int(p["SummonSpellID"]), items, "|%d" % cr)
    out_p.append(l); stat["mascottes"] += 1; stat["mascottes avec provenance"] += ok; stat["mascottes sans objet"] += not items
    if not ok: print("  mascotte sans provenance :", p["ID"], en, items[:3])

build = open(os.path.join(client, "BUILD.txt"), encoding="utf-8").read().strip() if os.path.exists(os.path.join(client, "BUILD.txt")) else "?"
with open(os.path.join(here, "..", "FORGEVER", "CollectionData.lua"), "w", encoding="utf-8", newline="\n") as f:
    f.write("local _, ns = ...\n\n")
    f.write("-- Montures et mascottes : la liste du jeu, et où obtenir chacune.\n")
    f.write("-- [numéro] = \"nom français|nom anglais|sort|objet|camp (A, H ou rien)|qualité|prix en cuivre|faction,rang|niveau|provenances\"\n")
    f.write("--   (mascottes : « |créature » en plus). Provenances, séparées par « ; » : v marchand (personnage,carte,x,y),\n")
    f.write("--   d butin (personnage,carte,x,y,taux ; carte négative : numéro du donjon), q quête (numéro,camp,titre anglais),\n")
    f.write("--   b objet qui s'ouvre (objet,taux), o objet du monde (nom anglais,taux).\n")
    f.write("-- Sources : tables du client WoW Forever %s (wago.tools) : Mount, BattlePetSpecies, ItemEffect, ItemSparse ;\n" % build)
    f.write("--   cMaNGOS classic-db (GPL-2) : marchands, butin, quêtes ; QuestieDB (GPL-3) : noms français des personnages.\n")
    f.write("-- Généré par tools/gen_collection.py : ne pas modifier à la main.\n")
    f.write('ns.COLLECTION_BUILD = "%s"\n' % build)
    f.write("ns.COLLECTION_MOUNTS = {\n" + "\n".join(out_m) + "\n}\n")
    f.write("ns.COLLECTION_PETS = {\n" + "\n".join(out_p) + "\n}\n")
    f.write("-- Personnages cités : [numéro] = \"nom français|nom anglais\"\n")
    f.write("ns.COLLECTION_NPC = {\n" + "\n".join('  [%d] = "%s|%s",' % (n, q(npc_fr.get(n, en)), q(en)) for n, en in sorted(used_npc.items())) + "\n}\n")
    f.write("-- Donjons, raids et salles cités : [numéro] = \"nom français|nom anglais\" (table Map du client)\n")
    f.write("ns.COLLECTION_INST = {\n" + "\n".join('  [%d] = "%s|%s",' % (i, q(inst_fr.get(i) or inst_en.get(i, "?")), q(inst_en.get(i, "?"))) for i in sorted(used_inst) if i in inst_en) + "\n}\n")
    bx = sorted(set(b for v in boxes.values() for _, b in v))
    f.write("-- Objets qui s'ouvrent : [numéro] = \"nom français|nom anglais\"\n")
    f.write("ns.COLLECTION_BOX = {\n" + "\n".join('  [%d] = "%s|%s",' % (b, q(sparse_fr.get(b) or item_names.get(b, "?")), q(sparse.get(b, {}).get("Display_lang") or item_names.get(b, "?"))) for b in bx) + "\n}\n")
print(dict(stat))
