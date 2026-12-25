# Écrit FORGEVER/CaissesData.lua : les caisses détournées (lots acceptés) et les commissions d'artisan (objet demandé).
#   python tools/gen_caisses.py <ItemSparse_en.csv> <ItemSparse_fr.csv> <ItemEffect.csv> <ItemXItemEffect.csv> <SpellEffect.csv>
# Tables du client de WoW Forever (wago.tools, produit wowf), relevées le 11/12/2026 :
#   * ItemSparse : noms, quêtes lancées par les commissions ; SpellEffect : quantités des lots de chaque caisse (contrôle).
# Lots de chaque caisse (texte de la caisse en jeu) : theforeverera.com et zockify.com, identiques.
# Faveurs marchandes par rang et qualité : zockify.com, timesaver.gg (d'après wow-professions.com), mobalytics.gg.
# Réputation des commissions : correctif de Blizzard du 08/12/2026 (175, 225, 300) ; quantités demandées : metaforge.app.
import csv, os, re, sys
sparse, french, effects, links, spells = sys.argv[1:6]
BUILD = open(os.path.join(os.path.dirname(sparse), "BUILD.txt"), encoding="utf8").read().split()[0]  # (à côté de la table)
def load(p): return list(csv.DictReader(open(p, encoding="utf8")))
items = load(sparse)
def key(n): return re.sub(r"[^a-z0-9]", "", n.lower())
by = {}
for r in items:
    if re.search(r"\bOLD\b|deprecated|\(test\)|^zz|^test ", r["Display_lang"], re.I): continue
    by.setdefault(key(r["Display_lang"]), []).append(int(r["ID"]))
# Noms écrits autrement sur la commission que sur l'objet
ALIAS = {"elixirofogresstrength": "elixirofogrestrength", "gyromaticmicroadjuster": "gyromaticmicroadjustor", "potionofdemonslaying": "potionofdemonslaying"}
def item(n):
    l = by.get(key(n)) or by.get(ALIAS.get(key(n), "")) or []
    if not l: raise SystemExit("objet introuvable : " + n)
    return min(l)
CRATES = [l.split("|") for l in """
248682|1|1|Peacebloom 20, Silverleaf 20, Earthroot 10, Mageroyal 10, Briarthorn 10
248683|1|1|Copper Ore 20, Tin Ore 20
248684|1|1|Linen Cloth 40, Light Leather 20
248685|1|1|Strange Dust 20, Greater Magic Essence 4, Small Glimmering Shard 6, Large Glimmering Shard 2
248702|1|2|Cured Light Hide 2, Bolt of Linen Cloth 20
248703|1|2|Copper Bar 20, Tin Bar 20, Bronze Bar 10
248704|1|2|Handful of Copper Bolts 16, Copper Tube 16, Copper Modulator 4
248686|2|1|Stranglekelp 10, Bruiseweed 10, Wild Steelbloom 10, Grave Moss 10, Kingsblood 10
248687|2|1|Silver Ore 10, Iron Ore 20
248688|2|1|Wool Cloth 20, Silk Cloth 40, Medium Leather 20
248689|2|1|Soul Dust 20, Greater Astral Essence 4, Small Glowing Shard 6, Large Glowing Shard 2
248705|2|2|Bolt of Woolen Cloth 6, Bolt of Silk Cloth 10, Cured Medium Hide 2
248706|2|2|Silver Bar 10, Iron Bar 20
248707|2|2|Bronze Tube 8, Whirring Bronze Gizmo 7, Bronze Framework 4, Gold Power Core 45
248690|3|1|Liferoot 20, Fadeleaf 10, Goldthorn 10, Khadgar's Whisker 10
248691|3|1|Wintersbite 10, Firebloom 10, Purple Lotus 20, Arthas' Tears 10
248692|3|1|Gold Ore 10, Mithril Ore 20
248693|3|1|Mageweave Cloth 40, Heavy Leather 20
248694|3|1|Vision Dust 20, Greater Mystic Essence 4, Small Radiant Shard 6, Large Radiant Shard 2
248708|3|2|Bolt of Mageweave 8, Cured Heavy Hide 2
248709|3|2|Mithril Bar 20, Steel Bar 15, Gold Bar 10
248710|3|2|Iron Strut 8, Mithril Tube 5, Unstable Trigger 12, Mithril Casing 5
248695|4|1|Golden Sansam 10, Sungrass 20, Blindweed 10, Ghost Mushroom 10, Gromsblood 10
248696|4|1|Dreamfoil 20, Mountain Silversage 20, Plaguebloom 20, Icecap 20
248697|4|1|Truesilver Ore 10, Thorium Ore 20, Dark Iron Ore 20
248698|4|1|Runecloth 40, Thick Leather 20, Rugged Leather 20
248699|4|1|Dream Dust 20, Greater Nether Essence 4, Small Brilliant Shard 6, Large Brilliant Shard 2
248711|4|2|Bolt of Runecloth 8, Cured Thick Hide 2
248712|4|2|Dark Iron Bar 2, Truesilver Bar 10, Thorium Bar 20
248713|4|2|Thorium Widget 5, Truesilver Transformer 5, Thorium Tube 2
""".strip().split("\n")]
name = {int(r["ID"]): r["Display_lang"] for r in items}
fr = {int(r["ID"]): r["Display_lang"] for r in load(french)}
names = []
eff = {r["ID"]: r["SpellID"] for r in load(effects)}
spell = {}
for r in load(links):
    if r["ItemEffectID"] in eff: spell[int(r["ItemID"])] = eff[r["ItemEffectID"]]
want = {s: [] for s in spell.values()}
for r in load(spells):
    if r["Effect"] == "3" and r["SpellID"] in want and float(r["EffectBasePointsF"]) > 1: want[r["SpellID"]].append((int(r["EffectIndex"]), int(float(r["EffectBasePointsF"]))))
out = []
for cid, rank, q, lots in CRATES:
    assert name[int(cid)].startswith("Waylaid Crate: " + ["", "Apprentice", "Journeyman", "", ""][int(rank)]), name[int(cid)]
    l = [re.match(r"(.+) (\d+)$", x.strip()).groups() for x in lots.split(",")]
    seen = sorted(n for _, n in want[spell[int(cid)]]); have = sorted(int(n) for _, n in l)
    for n in seen: # (chaque quantité écrite dans le sort de la caisse se retrouve dans nos lots)
        assert n in have, (name[int(cid)], seen, have)
        have.remove(n)
    n = re.split(r"\s*:\s*", fr[int(cid)])[1]
    names.append("%s=%s|%s" % (cid, (n[0].upper() + n[1:]).replace("\u2019", "'"), name[int(cid)][15:]))
    out.append("%s=%s%s:%s" % (cid, rank, q, ",".join("%dx%s" % (item(n), c) for n, c in l)))
writs, COUNT = [], {"Crafted Solid Shot": 200}
for r in items:
    if not r["Display_lang"].startswith("Craftsman's Writ:"): continue
    i, what = int(r["ID"]), r["Display_lang"][18:]
    rank = 2 if i <= 264055 else 3 if i <= 264115 else 4
    writs.append("%d=%d:%s:%dx%d" % (i, rank, r["StartQuestID"], item(what), COUNT.get(what, 1)))
assert len(out) == 30 and len(writs) == 150
def block(l, w=6): return "\n".join("  " + " ".join(l[i:i + w]) for i in range(0, len(l), w))
open("FORGEVER/CaissesData.lua", "w", encoding="utf8", newline="\n").write("""-- Fichier généré par tools/gen_caisses.py : ne pas modifier à la main.
-- Caisses détournées et commissions d'artisan de WoW Forever. Sources : tables du client (wago.tools, build %s), theforeverera.com
-- et zockify.com (lots et faveurs), correctif de Blizzard du 08/12/2026 (réputation), metaforge.app (quantités demandées).
local _, ns = ...
-- caisse=rang qualité:objet x quantité, … (un seul lot la remplit)
ns.CRATES = [[
%s
]]
-- Ce que contient chaque caisse, en français et en anglais (noms du jeu)
ns.CRATE_NAMES = [[
%s
]]
-- commission=rang:quête:objet demandé x quantité
ns.WRITS = [[
%s
]]
""" % (BUILD, block(out, 2), "\n".join(names), block(writs)))
print(len(out), "caisses,", len(writs), "commissions")
