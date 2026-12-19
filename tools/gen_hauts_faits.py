"""Écrit FORGEVER_HautsFaits/HautsFaitsData.lua : la collection de hauts faits d'origine de WoW (Général, Quêtes,
Exploration, JcJ, Donjons et raids, Métiers, Réputation, Tours de force), recréée par FORGEVER pour Forever.

Sources (wago.tools, tables du client, en anglais et en français) :
  - noms, descriptions, points et icônes d'origine : produit wow_classic, build 5.5.4.71317 (Achievement,
    Achievement_Category) ;
  - ce qui existe sur Forever : produit wowf, build 1.60.1.71542 (Achievement : hauts faits d'exploration et
    statistiques du serveur, Faction).
Seuls les hauts faits que FORGEVER peut suivre sur Forever sont gardés ; les descriptions des donjons reprennent le boss
de fin de Forever (nom lu dans la statistique « Morts de … » du serveur), pas celui des versions suivantes.

Usage : python tools/gen_hauts_faits.py <dossier des CSV>
  (mop_Achievement.csv, mop_Achievement_fr.csv, mop_Achievement_Category.csv, mop_Achievement_Category_fr.csv,
   wowf_Achievement.csv, wowf_Achievement_fr.csv ; téléchargés de https://wago.tools/db2/<Table>/csv?build=…[&locale=frFR])
"""
import csv
import os
import re
import sys

SRC = sys.argv[1] if len(sys.argv) > 1 else "."
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "FORGEVER_HautsFaits", "HautsFaitsData.lua")


def load(name):
    with open(os.path.join(SRC, name), encoding="utf8") as f:
        return {r["ID"]: r for r in csv.DictReader(f)}


MOP, MOPF = load("mop_Achievement.csv"), load("mop_Achievement_fr.csv")
WF, WFF = load("wowf_Achievement.csv"), load("wowf_Achievement_fr.csv")


def clean(s):
    return (s or "").replace(" ", " ").replace(" ", " ").strip()


def lua(s):
    return '"' + clean(s).replace("\\", "\\\\").replace('"', '\\"') + '"'


ENTRIES = []


def orig(aid, cat, t, desc=None, **kw):
    """Un haut fait d'origine : nom, description, points et icône du jeu d'origine."""
    a, f = MOP[str(aid)], MOPF[str(aid)]
    e = {"id": aid, "cat": cat, "t": t, "n": (f["Title_lang"], a["Title_lang"]),
         "d": desc or (f["Description_lang"], a["Description_lang"]), "pts": int(a["Points"]), "icon": int(a["IconFileID"]),
         "fac": int(a["Faction"])}
    e.update(kw)
    ENTRIES.append(e)
    return e


def own(key, cat, t, name, desc, icon, pts=10, **kw):
    """Un haut fait de Forever (contenu sans équivalent d'origine), nommé comme ceux d'origine."""
    e = {"id": key, "cat": cat, "t": t, "n": name, "d": desc, "pts": pts, "icon": icon, "fac": -1}
    e.update(kw)
    ENTRIES.append(e)
    return e


def stat_boss(sid):
    """Boss d'une statistique « Morts de X (donjon) » / « X kills (Dungeon) » du serveur Forever."""
    fr = clean(WFF[str(sid)]["Title_lang"])
    en = clean(WF[str(sid)]["Title_lang"])
    bfr = re.match(r"Morts (?:de |du |des |d’|d')(.*?) \(", fr)
    pre = re.match(r"Morts (de |du |des |d’|d')", fr).group(1)
    art = {"du ": "le ", "des ": "les "}.get(pre, "")
    boss_fr = art + bfr.group(1)
    boss_en = re.match(r"(.*?) [Kk]ills \(", en).group(1)
    place_fr = re.search(r"\((.*)\)", fr).group(1)
    place_en = re.search(r"\((.*)\)", en).group(1)
    return boss_fr, boss_en, place_fr, place_en


def defeat(sid):
    bfr, ben, _, _ = stat_boss(sid)
    ben = re.sub(r"^The ", "the ", ben)
    if ben.startswith("Shade of"):
        ben = "the " + ben
    return ("Vaincre " + bfr + ".", "Defeat " + ben + ".")


# --- Général ---------------------------------------------------------------------------------------------------
for aid, lvl in ((6, 10), (7, 20), (8, 30), (9, 40), (10, 50), (11, 60)):
    orig(aid, "general", "lvl", v=lvl)
for aid, g in ((1176, 100), (1177, 1000), (1178, 5000), (1180, 10000), (1181, 25000)):
    orig(aid, "general", "money", s=333, v=g)  # statistique « Argent ramassé »
orig(621, "general", "tabard")
orig(2141, "general", "stat", s=339, v=10)  # « Montures possédées »
orig(2142, "general", "stat", s=339, v=25)
orig(1017, "general", "stat", s=338, v=1)   # « Mascottes possédées »
orig(15, "general", "stat", s=338, v=15)
orig(1248, "general", "stat", s=338, v=25)
orig(1250, "general", "stat", s=338, v=50)

# --- Quêtes ----------------------------------------------------------------------------------------------------
for aid, n in ((503, 50), (504, 100), (505, 250), (506, 500), (507, 1000), (508, 1500), (32, 2000), (978, 3000)):
    orig(aid, "quetes", "stat", s=98, v=n)  # « Quêtes achevées »
orig(940, "quetes", "quest", q=[208])  # « Big Game Hunter » (critère d'origine)

# --- Exploration : les hauts faits d'exploration du serveur Forever (mêmes numéros que ceux d'origine) -------------
zones = {"ek": [], "kal": []}
for aid, a in sorted(WF.items(), key=lambda x: (x[1]["Category"], int(x[1]["Ui_order"]))):
    cat = a["Category"]
    if cat not in ("14777", "14778") or int(a["Flags"]) & 1:
        continue
    f = WFF[aid]
    m = MOP.get(aid)
    e = {"id": int(aid), "cat": "exploration", "t": "game", "g": int(aid), "n": (f["Title_lang"], a["Title_lang"]),
         "d": (f["Description_lang"], a["Description_lang"]), "pts": int(m["Points"]) if m else 10,
         "icon": int(a["IconFileID"]), "fac": int(a["Faction"]), "sub": "ek" if cat == "14777" else "kal"}
    ENTRIES.append(e)
    zones[e["sub"]].append(int(aid))
orig(42, "exploration", "all", ids=zones["ek"], sub="ek")
orig(43, "exploration", "all", ids=zones["kal"], sub="kal")

# --- Joueur contre joueur --------------------------------------------------------------------------------------
for aid, n in ((238, 1), (513, 100), (515, 500), (516, 1000), (512, 5000), (509, 10000), (239, 25000), (869, 50000), (870, 100000)):
    orig(aid, "jcj", "hk", v=n)
orig(1157, "jcj", "stat", s=319, v=1)  # « Duels gagnés »
orig(218, "jcj", "stat", s=49, v=1, sub="av")
orig(219, "jcj", "stat", s=49, v=100, sub="av")
orig(222, "jcj", "stat", s=393, v=50, sub="av")  # « Tours de la vallée d'Alterac défendues »
orig(708, "jcj", "rep", f=729, sub="av")
orig(709, "jcj", "rep", f=730, sub="av")
orig(154, "jcj", "stat", s=51, v=1, sub="ab")
orig(155, "jcj", "stat", s=51, v=100, sub="ab")
orig(711, "jcj", "rep", f=509, sub="ab")
orig(710, "jcj", "rep", f=510, sub="ab")
orig(166, "jcj", "stat", s=105, v=1, sub="wsg")
orig(167, "jcj", "stat", s=105, v=100, sub="wsg")
orig(199, "jcj", "stat", s=395, v=1, sub="wsg")  # « Drapeaux du goulet des Chanteguerres capturés »
orig(712, "jcj", "rep", f=889, sub="wsg")
orig(713, "jcj", "rep", f=890, sub="wsg")
# Îles des Sombrelances (champ de bataille de Forever) : sur le modèle des trois autres
DS_ICON = int(WF["64176"]["IconFileID"])
own("ds1", "jcj", "stat", ("Victoire aux îles des Sombrelances", "Darkspear Islands Victory"), ("Gagner aux îles des Sombrelances.", "Win Darkspear Islands."), DS_ICON, s=64176, v=1, sub="ds")
own("ds100", "jcj", "stat", ("Vétéran des îles des Sombrelances", "Darkspear Islands Veteran"), ("Remporter 100 victoires aux îles des Sombrelances.", "Complete 100 victories in Darkspear Islands."), DS_ICON, s=64176, v=100, sub="ds")
own("dsflag", "jcj", "stat", ("Le drapeau des îles", "Island Flag"), ("Capturer un drapeau aux îles des Sombrelances.", "Capture a flag in Darkspear Islands."), DS_ICON, s=64352, v=1, sub="ds")
own("dsrepH", "jcj", "rep", ("Héros des chevaucheurs sombrelances", "Hero of the Darkspear Raiders"), ("Être exalté auprès des chevaucheurs sombrelances.", "Gain exalted reputation with the Darkspear Raiders."), DS_ICON, f=2798, sub="ds", fac=0)
own("dsrepA", "jcj", "rep", ("Héros de la troupe de Theramore", "Hero of the Theramore Force"), ("Être exalté auprès de la troupe d'intervention de Theramore.", "Gain exalted reputation with the Theramore Expeditionary Force."), DS_ICON, f=2799, sub="ds", fac=1)

# --- Donjons et raids : boss de fin de Forever, comptés par le serveur (statistiques « Morts de … ») --------------
for aid, sid in ((629, 15027), (628, 63570), (630, 15028), (631, 1092), (632, 6137), (633, 15029), (634, 6140),
                 (635, 6139), (636, 6141), (637, 1093), (638, 6142), (639, 1094), (640, 6143), (641, 6144), (642, 1095),
                 (643, 6145), (1307, 1096), (644, 6146), (645, 15030), (646, 1097)):
    orig(aid, "donjons", "stat", desc=defeat(sid), s=sid, v=1, sub="donjon")
# Donjons de Forever
for key, sid in (("lordaeron", 63571), ("thanes", 63573), ("dalaran", 63572), ("alcaz", 63575), ("faconneur", 63574)):
    bfr, ben, pfr, pen = stat_boss(sid)
    pfr = pfr[0].upper() + pfr[1:]
    own("d_" + key, "donjons", "stat", (pfr, pen), defeat(sid), int(WF[str(sid)]["IconFileID"]) or 236434, s=sid, v=1, sub="donjon")
# Raids
orig(684, "donjons", "stat", desc=defeat(1098), s=1098, v=1, sub="raid", pts=10)
for key, sid in (("hyjal", 63580), ("saisons", 63581)):
    bfr, ben, pfr, pen = stat_boss(sid)
    pfr = pfr[0].upper() + pfr[1:]
    own("r_" + key, "donjons", "stat", (pfr, pen), defeat(sid), int(WF[str(sid)]["IconFileID"]) or 236434, s=sid, v=1, sub="raid")
# Raids d'origine pas encore comptés par le serveur : victoire notée par FORGEVER (fin de rencontre réussie)
orig(686, "donjons", "enc", e=[672], sub="raid")   # Ragnaros
orig(685, "donjons", "enc", e=[617], sub="raid")   # Nefarian
orig(688, "donjons", "enc", e=[793], sub="raid", pts=10)   # Hakkar
orig(689, "donjons", "enc", e=[723], sub="raid")   # Ossirian
orig(687, "donjons", "enc", e=[717], sub="raid")   # C'Thun

# --- Métiers ---------------------------------------------------------------------------------------------------
orig(116, "metiers", "prof", v=150)
orig(731, "metiers", "prof", v=225)
orig(732, "metiers", "prof", v=300)
for ids, sid, sub in (((121, 122, 123), 1524, "cuisine"), ((126, 127, 128), 1519, "peche"), ((131, 132, 133), 281, "secourisme")):
    for aid, v in zip(ids, (150, 225, 300)):
        orig(aid, "metiers", "stat", s=sid, v=v, sub=sub)
for aid, v in ((1795, 25), (1796, 50), (1797, 75), (1798, 100)):
    orig(aid, "metiers", "stat", s=1745, v=v, sub="cuisine")  # « Recettes de cuisine connues »
for aid, v in ((1556, 25), (1557, 50), (1558, 100), (1559, 250), (1560, 500), (1561, 1000)):
    orig(aid, "metiers", "stat", s=1456, v=v, sub="peche")  # « Poissons et autres objets pêchés »

# --- Réputation ------------------------------------------------------------------------------------------------
for aid, v in ((522, 1), (523, 5), (524, 10), (521, 15), (520, 20), (519, 25)):
    orig(aid, "reputation", "stat", s=377, v=v)  # « Plus grand nombre de réputations exaltées »
# Ambassadeurs : les capitales de Forever (quatre par camp)
orig(948, "reputation", "reps", f=[72, 47, 69, 54],
     desc=("Être exalté auprès de Hurlevent, Forgefer, Darnassus et des exilés de Gnomeregan.", "Earn Exalted reputation with Stormwind, Ironforge, Darnassus and the Gnomeregan Exiles."))
orig(762, "reputation", "reps", f=[76, 81, 68, 530],
     desc=("Être exalté auprès d'Orgrimmar, des Pitons-du-Tonnerre, de Fossoyeuse et des trolls Sombrelance.", "Earn Exalted reputation with Orgrimmar, Thunder Bluff, Undercity and the Darkspear Trolls."))
orig(946, "reputation", "rep", f=529)
orig(944, "reputation", "rep", f=576)
orig(953, "reputation", "rep", f=609, desc=("Être exalté auprès du Cercle cénarien.", "Earn Exalted status with the Cenarion Circle."))
orig(955, "reputation", "rep", f=749)
orig(956, "reputation", "rep", f=910)

# --- Tours de force (0 point, comme à l'origine) ---------------------------------------------------------------
orig(957, "exploits", "rep", f=270)
orig(871, "exploits", "item", i=[12185])
orig(880, "exploits", "item", i=[19902], sp=[24252])
orig(881, "exploits", "item", i=[19872], sp=[24242])
orig(428, "exploits", "item", i=[19019])
orig(429, "exploits", "item", i=[17182])
orig(425, "exploits", "item", i=[22589, 22630, 22631, 22632])
# Titres JcJ : rang atteint (l'Alliance d'un côté, la Horde de l'autre)
ALLI = (442, 470, 471, 441, 440, 439, 472, 438, 437, 436, 435, 473, 434, 433)
HORDE = (454, 468, 453, 450, 452, 451, 449, 469, 448, 447, 444, 446, 445, 443)
for r, aid in enumerate(ALLI, 1):
    orig(aid, "exploits", "rank", v=r, sub="rang")
for r, aid in enumerate(HORDE, 1):
    orig(aid, "exploits", "rank", v=r, sub="rang")

# --- Écriture --------------------------------------------------------------------------------------------------
CAT_IDS = {"general": "92", "quetes": "96", "exploration": "97", "jcj": "95", "donjons": "168", "metiers": "169",
           "reputation": "201", "exploits": "81"}
CATS = load("mop_Achievement_Category.csv")
CATSF = load("mop_Achievement_Category_fr.csv")


def val(v):
    if isinstance(v, (list, tuple)):
        return "{ " + ", ".join(str(x) for x in v) + " }"
    if isinstance(v, str):
        return lua(v)
    return str(v)


seen = set()
lines = []
for e in ENTRIES:
    assert e["id"] not in seen, e["id"]
    seen.add(e["id"])
    parts = ["id = %s" % (lua(e["id"]) if isinstance(e["id"], str) else e["id"]), "cat = %s" % lua(e["cat"]),
             "n = { %s, %s }" % (lua(e["n"][0]), lua(e["n"][1])), "d = { %s, %s }" % (lua(e["d"][0]), lua(e["d"][1])),
             "pts = %d" % e["pts"], "icon = %d" % e["icon"], "t = %s" % lua(e["t"])]
    if e.get("fac", -1) in (0, 1):
        parts.append("fac = %d" % e["fac"])
    for k in ("sub", "s", "v", "g", "f", "q", "e", "i", "sp", "ids"):
        if k in e:
            parts.append("%s = %s" % (k, val(e[k])))
    lines.append("  { " + ", ".join(parts) + " },")

cats = []
for key, cid in CAT_IDS.items():
    cats.append('  { key = "%s", n = { %s, %s } },' % (key, lua(CATSF[cid]["Name_lang"]), lua(CATS[cid]["Name_lang"])))

with open(OUT, "w", encoding="utf8", newline="\n") as f:
    f.write("-- FORGEVER — Hauts faits : la collection d'origine de WoW, recréée pour Forever. Fichier écrit par\n")
    f.write("-- tools/gen_hauts_faits.py (ne pas modifier à la main) ; sources : tables du client (wago.tools, wow_classic\n")
    f.write("-- 5.5.4.71317 pour les noms, descriptions, points et icônes d'origine ; wowf 1.60.1.71542 pour ce qui existe sur Forever).\n")
    f.write("-- t : lvl (niveau v), money (statistique s, v pièces d'or), stat (statistique s >= v), quest (quêtes q finies),\n")
    f.write("-- game (haut fait g du jeu obtenu par ce personnage), all (tous les hauts faits ids), hk (victoires honorables v),\n")
    f.write("-- rep (exalté auprès de f), reps (exalté auprès de chaque f), prof (un métier à v), item (objet i ou sort sp),\n")
    f.write("-- rank (rang JcJ v atteint), enc (rencontre e gagnée, notée par FORGEVER), tabard (un tabard porté).\n")
    f.write("-- fac : 0 Horde, 1 Alliance (montré à ce camp seulement).\n")
    f.write("local ADDON, ns = \"FORGEVER\", FORGEVER_NS -- (module Hauts faits : la table partagée de FORGEVER, Data.lua)\n")
    f.write("ns.ACH_CATS = {\n" + "\n".join(cats) + "\n}\n")
    f.write("ns.ACH_DATA = {\n" + "\n".join(lines) + "\n}\n")
print(len(ENTRIES), "hauts faits ->", OUT)
