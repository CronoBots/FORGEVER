#!/usr/bin/env python3
"""Génère FORGEVER/MetierPorterData.lua : le métier exigé pour PORTER un objet de l'addon (lunettes d'ingénieur…).

Source : fichiers du jeu WoW Forever (wago.tools, produit wowf), ItemSparse.csv (RequiredSkill, RequiredSkillRank) et
SkillLine.csv (métier d'une spécialisation).
Usage : python3 -I tools/gen_metier_porter.py <dossier wago_csv>   (BUILD.txt : numéro du build)
"""
import csv, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WAGO = sys.argv[1]
build = open(os.path.join(WAGO, "BUILD.txt"), encoding="utf-8").read().strip()
ours = {int(m.group(1)) for m in re.finditer(r'^  \[(\d+)\] = "', open(os.path.join(ROOT, "FORGEVER", "ItemsData.lua"), encoding="utf-8").read().split("ns.ITEMS_NPC")[0], re.M)}
# Une spécialisation (ingénieur gobelin, fabricant d'armes…) est ramenée à son métier : c'est lui que l'addon sait lire
parent = {int(r["ID"]): int(r["ParentSkillLineID"] or 0) for r in csv.DictReader(open(os.path.join(WAGO, "SkillLine.csv"), encoding="utf-8"))}
def base(s):
    while parent.get(s): s = parent[s]
    return s
rows = {}
for r in csv.DictReader(open(os.path.join(WAGO, "ItemSparse.csv"), encoding="utf-8")):
    if int(r["RequiredSkill"] or 0) and int(r["ID"]) in ours and int(r["InventoryType"]) not in (0, 18):
        rows[int(r["ID"])] = (base(int(r["RequiredSkill"])), int(r["RequiredSkillRank"] or 0))
out = ["local ADDON, ns = ...", "",
       "-- Métier exigé pour porter un objet (généré par tools/gen_metier_porter.py depuis les fichiers du jeu, build " + build + " ;",
       "-- ne pas modifier à la main) : [objet] = { métier (ligne de compétence du jeu), points demandés }",
       "ns.WEAR_SKILL = {"]
out += [f"  [{i}] = {{ {rows[i][0]}, {rows[i][1]} }}," for i in sorted(rows)] + ["}"]
open(os.path.join(ROOT, "FORGEVER", "MetierPorterData.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(out) + "\n")
print(len(rows), "objets")
