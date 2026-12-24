"""Objets que le jeu refuse de désenchanter, et ceux qui donnent un butin à part.

    python tools/gen_desenchant.py <dossier des CSV wago> (Item.csv, ItemSparse.csv, BUILD.txt)

Source : tables du client WoW Forever (wago.tools). ItemSparse, Flags_0 bit 0x8000 : pas désenchantable ;
Flags_1 bit 0x40000000 : butin de désenchantement propre à l'objet. Seules les armes et armures vertes ou mieux
comptent : le reste ne se désenchante jamais. Écrit FORGEVER/DesenchantData.lua (suites de numéros regroupées).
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
    lines = ["local _, ns = ...", "",
             "-- Armes et armures que le jeu refuse de désenchanter, et celles qui donnent un butin à part.",
             "-- Source : ItemSparse et Item du client WoW Forever %s (wago.tools). Généré par tools/gen_desenchant.py," % build,
             "-- ne pas modifier. { premier numéro, dernier numéro } : toute la suite est concernée.",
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
    print("%d objets non désenchantables (%d suites), %d à butin propre, build %s" % (len(no), len(ranges(no)), len(own), build))

if __name__ == "__main__":
    main(sys.argv[1])
