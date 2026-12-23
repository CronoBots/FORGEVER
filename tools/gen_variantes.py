#!/usr/bin/env python3
"""Génère FORGEVER/VariantesData.lua : les variantes des objets à enchantement aléatoire (« de la chouette », « de l'ours »…),
avec les caractéristiques que chacune donne.

Dans WoW Forever, une variante est une liste de bonus de l'objet : un nom (ItemBonus type 5, numéro du nom dans
ItemNameDescription) et, par caractéristique (ItemBonus type 2), une part en dix-millièmes du budget de l'objet. Le
budget se lit dans RandPropPoints : ligne = niveau d'objet, colonne = qualité et sorte d'emplacement. La valeur est
arrondie au plus proche. Le fichier donne l'arbre de variantes de chaque objet et la table des budgets ; l'addon calcule
la valeur avec le niveau, la qualité et l'emplacement de l'objet (sa base, sinon le jeu). Les objets dont le niveau suit
celui du joueur (courbe de niveau) et ceux de niveau 1 sont laissés de côté : leur budget n'est pas fixe.

Source : tables du client WoW Forever sur wago.tools (product=wowf), au format CSV : ItemXBonusTree, ItemBonusTreeNode,
ItemBonus, ItemNameDescription (+ ItemNameDescription.frFR.csv pour les noms français), RandPropPoints, Item, ItemSparse
(incomplète sur wago.tools : niveau et qualité viennent sinon de FORGEVER/ItemsData.lua, puis de Wowhead pour le contrôle).
Vérification : `--verifie N` compare N variantes tirées au sort avec l'infobulle de Wowhead Forever
(nether.wowhead.com/forever/tooltip/item/<objet>?bonus=<liste>) ; les résistances n'y figurent pas, elles ne sont pas
comparées.

Usage : python tools/gen_variantes.py <dossier des CSV> [--verifie N [--listes liste,liste…]]"""
import collections, csv, json, math, os, random, re, sys, time, urllib.request

SRC = sys.argv[1]
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "FORGEVER/VariantesData.lua")


def rows(t):
    return list(csv.DictReader(open(os.path.join(SRC, t + ".csv"), encoding="utf8")))


# Caractéristique du jeu → clé de la base (ItemsData.lua). 46 : vie rendue toutes les 5 s, hors des poids (HP5).
STAT = {3: "AGI", 4: "STR", 5: "INT", 6: "SPI", 7: "STA", 12: "DEF", 38: "AP", 41: "HEAL", 42: "SPDMG", 43: "MP5", 45: "SP",
        46: "HP5", 51: "RESFIRE", 52: "RESFROST", 54: "RESSHA", 55: "RESNAT", 56: "RESARC", 84: "SPHOLY", 85: "SPFIRE",
        86: "SPNAT", 87: "SPFROST", 88: "SPSHA", 89: "SPARC"}
# Emplacement (InventoryType) → colonne du budget : 0 tête, torse, jambes, robe, arme à deux mains ; 1 épaules, taille,
# pieds, mains, bijou ; 2 cou, poignets, doigt, dos, bouclier, objet tenu en main gauche ; 3 arme à une main ; 4 distance
COL = {1: 0, 5: 0, 7: 0, 20: 0, 17: 0, 3: 1, 6: 1, 8: 1, 10: 1, 12: 1, 2: 2, 9: 2, 11: 2, 16: 2, 14: 2, 23: 2, 13: 3, 21: 3,
       22: 3, 15: 4, 25: 4, 26: 4, 28: 4}
QUAL = {2: "Good", 3: "Superior", 4: "Epic"}

tree_of = {r["ItemID"]: r["ItemBonusTreeID"] for r in rows("ItemXBonusTree")}
kids = collections.defaultdict(list)
for r in rows("ItemBonusTreeNode"):
    kids[r["ParentItemBonusTreeID"]].append(r)
bonus = collections.defaultdict(list)
for r in rows("ItemBonus"):
    bonus[r["ParentItemBonusListID"]].append(r)
sparse = {r["ID"]: r for r in rows("ItemSparse")}
inv_of = {r["ID"]: int(r["InventoryType"]) for r in rows("Item")}
ours = {}  # objet → (niveau d'objet, qualité) de notre base
_txt = open(os.path.join(ROOT, "FORGEVER/ItemsData.lua"), encoding="utf-8").read()
for m in re.finditer(r'^  \[(\d+)\] = "[^|]*\|[^|]*\|[^|]*\|[^|]*\|(\d*)\|(\d*)\|', _txt, re.M):
    if m.group(2) and m.group(3):
        ours[m.group(1)] = (int(m.group(2)), int(m.group(3)))
points = {r["ID"]: r for r in rows("RandPropPoints")}
name_en = {r["ID"]: r["Description_lang"] for r in rows("ItemNameDescription")}
name_fr = {r["ID"]: r["Description_lang"].replace("’", "'") for r in rows("ItemNameDescription.frFR")}


def lists_of(tree, seen=()):
    """Listes de bonus d'un arbre, sous-arbres compris, dans l'ordre des tables."""
    out = []
    for r in sorted(kids[tree], key=lambda r: int(r["ID"])):
        if r["ChildItemBonusListID"] != "0":
            out.append(r["ChildItemBonusListID"])
        child = r["ChildItemBonusTreeID"]
        if child != "0" and child not in seen:
            out += lists_of(child, seen + (tree,))
    return out


def variant(lst):
    """(numéro du nom, [(clé, part)]) d'une liste de bonus ; None si ce n'est pas une variante à caractéristiques connues."""
    name, stats = None, []
    for e in sorted(bonus[lst], key=lambda e: int(e["OrderIndex"])):
        if e["Type"] == "5":
            name = e["Value_0"]
        elif e["Type"] == "2":
            key = STAT.get(int(e["Value_0"]))
            if not key:
                return None
            stats.append((key, int(e["Value_1"])))
        elif e["Type"] != "54":  # (54 : marque sans valeur, portée par les variantes de soins des armes)
            return None
    if not name or not stats or name not in name_en:
        return None
    return name, stats


def level_quality(item):
    """(niveau d'objet, qualité) connus hors du jeu ; None sinon ; False pour un objet à laisser de côté."""
    it = sparse.get(item)
    if it:
        if it["PlayerLevelToItemLevelCurveID"] != "0" or it["ItemLevelOffsetCurveID"] != "0" or int(it["ItemLevel"]) < 2:
            return False
        return int(it["ItemLevel"]), int(it["OverallQualityID"])
    return ours.get(item)


def budget_for(ilvl, q, inv):
    row, qn, col = points.get(str(ilvl)), QUAL.get(q), COL.get(inv)
    if not row or not qn or col is None:
        return None
    b = int(row["%s_%d" % (qn, col)])
    return b if b > 0 else None


def budget(item):
    lq = level_quality(item)
    return budget_for(lq[0], lq[1], inv_of.get(item)) if lq else None


def value(part, b):
    return int(math.floor(part * b / 10000 + 0.5))


trees, items, unknown = {}, {}, collections.Counter()
for item, tree in sorted(tree_of.items(), key=lambda kv: int(kv[0])):
    if level_quality(item) is False or COL.get(inv_of.get(item)) is None:
        unknown["niveau variable ou emplacement sans budget"] += 1
        continue
    if tree not in trees:
        vs, seen = [], set()
        for lst in lists_of(tree):
            v = variant(lst)
            if v and lst not in seen:
                seen.add(lst)
                vs.append((lst, v[0], v[1]))
        trees[tree] = vs
    if trees[tree]:
        items[item] = tree
    else:
        unknown["arbre sans variante"] += 1
used = set(items.values())
names = sorted({v[1] for t in used for v in trees[t]}, key=int)


def check(n):
    """Compare n variantes tirées au sort avec l'infobulle de Wowhead Forever."""
    random.seed(20261223)
    pairs = [(i, v) for i, t in items.items() for v in trees[t]]
    # d'abord une variante par caractéristique et par colonne de budget, puis le reste au sort
    first, seen = [], set()
    random.shuffle(pairs)
    for i, v in pairs:
        ks = {(k, COL[inv_of[i]]) for k, _ in v[2]} - seen
        if ks:
            seen |= ks
            first.append((i, v))
    sample = (first + pairs)[:n]
    if "--listes" in sys.argv:  # seulement ces listes de bonus (contrôle ciblé)
        want = set(sys.argv[sys.argv.index("--listes") + 1].split(","))
        sample = [p for p in pairs if p[1][0] in want][:n]
    bad = cmp = outside = 0
    pats = [(r"\+(\d+) Strength", "STR"), (r"\+(\d+) Agility", "AGI"), (r"\+(\d+) Stamina", "STA"), (r"\+(\d+) Intellect", "INT"),
            (r"\+(\d+) Spirit", "SPI"), (r"\+(\d+) Attack Power", "AP"), (r"Increased Defense \+(\d+)", "DEF"),
            (r"Restores \+? ?(\d+) mana per 5", "MP5"), (r"Restores \+? ?(\d+) health (?:per|every) 5", "HP5"),
            (r"Increases healing done by up to (\d+) and damage done by up to \d+", "HEAL"),
            (r"Increases healing done by up to \d+ and damage done by up to (\d+)", "SPDMG"),
            (r"Increases damage and healing done by magical spells and effects by up to (\d+)", "SP")]
    for sch, key in (("Holy", "SPHOLY"), ("Fire", "SPFIRE"), ("Nature", "SPNAT"), ("Frost", "SPFROST"), ("Shadow", "SPSHA"), ("Arcane", "SPARC")):
        pats.append((r"Increases damage done by %s spells and effects by up to (\d+)" % sch, key))
    for item, (lst, name, stats) in sample:
        try:
            req = urllib.request.Request("https://nether.wowhead.com/forever/tooltip/item/%s?bonus=%s" % (item, lst), headers={"User-Agent": "addon-research"})
            d = json.load(urllib.request.urlopen(req, timeout=30))
        except Exception as e:  # noqa: BLE001
            print("  lecture impossible", item, lst, e)
            continue
        text = re.sub(r"\s+", " ", re.sub(r"<[^>]+>", "", d.get("tooltip", "")))
        real = {}
        for pat, key in pats:
            m = re.search(pat, text)
            if m:
                real[key] = int(m.group(1))
        lq = level_quality(item)
        if not lq:  # hors de nos tables : niveau et qualité lus sur Wowhead
            m = re.search(r"Item Level (\d+)", text)
            lq = (int(m.group(1)), int(d.get("quality", 0))) if m else None
            outside += 1
        b = lq and budget_for(lq[0], lq[1], inv_of[item])
        if not b:
            print("  budget inconnu", item, lq)
            continue
        for key, part in stats:
            if key.startswith("RES"):
                continue
            want, got = value(part, b), real.get(key)
            cmp += 1
            if want != got and not (want == 0 and got is None):
                bad += 1
                print("  ÉCART objet %s liste %s (%s) %s : calculé %s, Wowhead %s · emplacement %s niveau %s budget %s part %s"
                      % (item, lst, name_en[name], key, want, got, inv_of[item], lq[0], b, part))
        time.sleep(0.5)
    print("vérification : %d valeurs comparées sur %d variantes (%d d'objets hors de nos tables), %d écart(s)" % (cmp, len(sample), outside, bad))
    return bad


if "--verifie" in sys.argv:
    sys.exit(1 if check(int(sys.argv[sys.argv.index("--verifie") + 1])) else 0)

build = open(os.path.join(SRC, "BUILD.txt"), encoding="utf8").read().strip() if os.path.exists(os.path.join(SRC, "BUILD.txt")) else "?"
L = ["local _, ns = ...", "",
     "-- Variantes des objets à enchantement aléatoire (« de la chouette », « de l'ours »…) : GÉNÉRÉ par tools/gen_variantes.py,",
     "-- ne pas modifier à la main. Source : tables du client WoW Forever %s lues sur wago.tools (ItemXBonusTree," % build,
     "-- ItemBonusTreeNode, ItemBonus, ItemNameDescription, RandPropPoints, ItemSparse) ; valeurs contrôlées sur Wowhead Forever.",
     "-- VARIANT_ITEMS[objet] = arbre. VARIANT_TREES[arbre] = variantes séparées par « ; », chacune",
     "-- « liste de bonus:numéro du nom:CLÉ=part,… » (part en dix-millièmes du budget, valeur arrondie au plus proche).",
     "-- VARIANT_BUDGET[qualité * 10 + colonne] = budgets par niveau d'objet, du niveau 1 au dernier, séparés par des virgules",
     "-- (colonne : 0 tête, torse, jambes, arme à deux mains ; 1 épaules, taille, pieds, mains, bijou ; 2 cou, poignets, doigt,",
     "-- dos, bouclier, main gauche ; 3 arme à une main ; 4 arme à distance). VARIANT_NAMES[numéro du nom] = \"anglais|français\".",
     "ns.VARIANT_COUNT = %d" % len(items), "ns.VARIANT_TREES = {"]
for t in sorted(used, key=int):
    L.append('  [%s] = "%s",' % (t, ";".join("%s:%s:%s" % (lst, nm, ",".join("%s=%d" % kv for kv in st)) for lst, nm, st in trees[t])))
L += ["}", "ns.VARIANT_ITEMS = {"]
line = " "
for item in sorted(items, key=int):
    cell = " [%s]=%s," % (item, items[item])
    if len(line) + len(cell) > 150:
        L.append(line)
        line = " "
    line += cell
L += [line, "}", "ns.VARIANT_BUDGET = {"]
top = max(int(k) for k in points)
for q in sorted(QUAL):
    for col in range(5):
        L.append('  [%d] = "%s",' % (q * 10 + col, ",".join(points[str(i)]["%s_%d" % (QUAL[q], col)] if str(i) in points else "0" for i in range(1, top + 1))))
L += ["}", "ns.VARIANT_NAMES = {"]
for nm in names:
    L.append('  [%s] = "%s|%s",' % (nm, name_en[nm], name_fr.get(nm, name_en[nm])))
L += ["}", ""]
open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(L))
print("objets à variantes : %d (laissés de côté : %s) ; arbres : %d ; noms : %d ; %d Ko"
      % (len(items), dict(unknown), len(used), len(names), os.path.getsize(OUT) // 1024))
