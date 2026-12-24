#!/usr/bin/env python3
"""Génère FORGEVER/ItemLimitsData.lua : les familles « Unique - Équipé : <famille> (1) » des objets de l'addon.

Le jeu refuse de porter deux objets de la même famille (deux chevalières des Guetteurs, deux bijoux de Terremine…),
même s'ils n'ont pas le même numéro. Le drapeau « unique » de ItemsData.lua ne couvre que le même objet porté deux fois.
Sources : fichiers du jeu (wago.tools, produit wowf) ItemSparse.csv (colonne LimitCategory) et ItemLimitCategory.csv
(Quantity ; Flags 1 = limite sur ce qui est porté, 0 = limite sur ce qu'on transporte, qui ne nous concerne pas).

Usage : python3 -I tools/gen_item_limits.py <dossier wago_csv>
"""
import csv, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WAGO = sys.argv[1]
build = open(os.path.join(WAGO, "BUILD.txt"), encoding="utf-8").read().strip() if os.path.exists(os.path.join(WAGO, "BUILD.txt")) else "?"
ours = {int(m.group(1)) for m in re.finditer(r'^  \[(\d+)\] = "', open(os.path.join(ROOT, "FORGEVER", "ItemsData.lua"), encoding="utf-8").read().split("ns.ITEMS_NPC")[0], re.M)}
cats = {}
for r in csv.DictReader(open(os.path.join(WAGO, "ItemLimitCategory.csv"), encoding="utf-8")):
    if int(r["Flags"] or 0) & 1 and int(r["Quantity"] or 0) > 0:
        cats[int(r["ID"])] = (int(r["Quantity"]), r["Name_lang"])
items, ranks = {}, {}
for r in csv.DictReader(open(os.path.join(WAGO, "ItemSparse.csv"), encoding="utf-8")):
    c = int(r["LimitCategory"] or 0)
    if c in cats and int(r["ID"]) in ours:
        items[int(r["ID"])] = c
    # (colonne RequiredPVPRank : rang + 4, comme dans le jeu d'origine)
    pr = int(r["RequiredPVPRank"] or 0)
    if pr > 4 and int(r["ID"]) in ours: ranks[int(r["ID"])] = pr - 4
used = sorted(set(items.values()))
out = ["local ADDON, ns = ...", "",
       "-- Familles « Unique - Équipé » (généré par tools/gen_item_limits.py depuis les fichiers du jeu, build " + build + " ;",
       "-- ne pas modifier à la main). Deux objets d'une même famille ne se portent pas ensemble au-delà du nombre permis.",
       "-- Nombre permis par famille :",
       "ns.ITEM_LIMIT_MAX = { " + ", ".join(f"[{c}] = {cats[c][0]}" for c in used) + " }",
       "-- " + " ; ".join(f"{c} {cats[c][1]}" for c in used),
       "-- Objet -> famille",
       "ns.ITEM_LIMIT = {"]
line = []
for i in sorted(items):
    line.append(f"[{i}] = {items[i]},")
    if len(line) == 10: out.append("  " + " ".join(line)); line = []
if line: out.append("  " + " ".join(line))
out += ["}", "", "-- Rang JcJ demandé par l'objet lui-même (fichiers du jeu ; les pièces de rang de Forever n'en portent pas : leur rang",
        "-- vient du vendeur). Objet -> rang", "ns.ITEM_PVP_RANK = {"]
line = []
for i in sorted(ranks):
    line.append(f"[{i}] = {ranks[i]},")
    if len(line) == 10: out.append("  " + " ".join(line)); line = []
if line: out.append("  " + " ".join(line))
out += ["}", ""]
open(os.path.join(ROOT, "FORGEVER", "ItemLimitsData.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(out))
print(len(items), "objets dans", len(used), "familles ;", len(ranks), "objets avec un rang JcJ")
