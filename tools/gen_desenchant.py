"""Objets que le jeu refuse de désenchanter, et ceux qui donnent un butin à part.

    python tools/gen_desenchant.py <dossier des CSV wago> (Item.csv, ItemSparse.csv, BUILD.txt)

Source : tables du client WoW Forever (wago.tools). ItemSparse, Flags_0 bit 0x8000 : pas désenchantable ;
Flags_1 bit 0x40000000 : butin de désenchantement propre à l'objet. Seules les armes et armures vertes ou mieux
comptent : le reste ne se désenchante jamais. Écrit FORGEVER/DesenchantData.lua (suites de numéros regroupées).
Le fichier ItemSparse du produit Forever ne contient pas tous les objets du jeu (19 470 lignes pour 32 080 objets : le
reste arrive par correctifs). Pour les armes et armures d'Item.csv absentes d'ItemSparse.csv, le drapeau est repris
d'ItemSparse.era.csv (le jeu d'origine) quand ce fichier est là : c'est une déduction, comptée à part dans l'en-tête
(vérifié le 24/12/2026 sur les pièces présentes dans les deux fichiers : même drapeau pour 3 314 sur 3 317).
L'idée de lire ces deux drapeaux vient de l'addon « Disenchant Forever » d'aur3o (MIT, voir NOTICE.md).
"""
import csv, os, sys

def ranges(ids):
    out, start, prev = [], None, None
    for i in sorted(ids):
        if start is None: start = prev = i
        elif i == prev + 1: prev = i
        else: out.append((start, prev)); start = prev = i
    if start is not None: out.append((start, prev))
    return out

def main(folder):
    build = open(os.path.join(folder, "BUILD.txt"), encoding="utf-8").read().strip()
    gear = {}
    for r in csv.DictReader(open(os.path.join(folder, "Item.csv"), encoding="utf-8")):
        if r["ClassID"] in ("2", "4"): gear[int(r["ID"])] = True
    no, own = [], []
    for r in csv.DictReader(open(os.path.join(folder, "ItemSparse.csv"), encoding="utf-8")):
        i = int(r["ID"])
        if i not in gear or int(r["OverallQualityID"]) < 2: continue
        if int(r["Flags_0"]) & 0x8000: no.append(i)
        if int(r["Flags_1"]) & 0x40000000: own.append(i)
    # Pièces absentes du fichier de Forever : drapeau du jeu d'origine
    seen = set()
    for r in csv.DictReader(open(os.path.join(folder, "ItemSparse.csv"), encoding="utf-8")): seen.add(int(r["ID"]))
    era_no, era_own = [], []
    era = os.path.join(folder, "ItemSparse.era.csv")
    if os.path.exists(era):
        for r in csv.DictReader(open(era, encoding="utf-8")):
            i = int(r["ID"])
            if i in seen or i not in gear or int(r["OverallQualityID"]) < 2: continue
            if int(r["Flags_0"]) & 0x8000: era_no.append(i)
            if int(r["Flags_1"]) & 0x40000000: era_own.append(i)
    direct = len(no)
    no, own = no + era_no, own + era_own
    lines = ["local _, ns = ...", "",
             "-- Armes et armures que le jeu refuse de désenchanter, et celles qui donnent un butin à part.",
             "-- Source : ItemSparse et Item du client WoW Forever %s (wago.tools). Généré par tools/gen_desenchant.py," % build,
             "-- ne pas modifier. { premier numéro, dernier numéro } : toute la suite est concernée.",
             "-- %d objets lus dans les fichiers de Forever ; %d autres, absents de ces fichiers (ils arrivent par correctifs)," % (direct, len(era_no)),
             "-- repris du même drapeau dans les fichiers du jeu d'origine (déduction).",
             "ns.DISENCHANT_BUILD = \"%s\"" % build, "local NO = {"]
    row = []
    for a, b in ranges(no):
        row.append("{%d,%d}" % (a, b) if b > a else "{%d}" % a)
        if len(row) == 12: lines.append("  " + ",".join(row) + ","); row = []
    if row: lines.append("  " + ",".join(row) + ",")
    lines += ["}", "ns.NO_DISENCHANT = {}",
              "for _, r in ipairs(NO) do for i = r[1], r[2] or r[1] do ns.NO_DISENCHANT[i] = true end end",
              "-- Butin de désenchantement propre à l'objet : aucune estimation possible",
              "ns.DISENCHANT_OWN_LOOT = { " + ", ".join("[%d] = true" % i for i in sorted(own)) + " }", ""]
    path = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "FORGEVER", "DesenchantData.lua")
    open(path, "w", encoding="utf-8", newline="\n").write("\n".join(lines))
    print("%d objets non désenchantables (%d suites) dont %d déduits du jeu d'origine, %d à butin propre, build %s" % (len(no), len(ranges(no)), len(era_no), len(own), build))

if __name__ == "__main__":
    main(sys.argv[1])
