#!/usr/bin/env python3
"""Génère FORGEVER/ItemResistData.lua : résistances des objets de la base (ItemsData.lua).

Ces bonus ne comptent pas dans le score des objets (les poids des spés les ignorent) : ils servent au filtre
« Avec » de la page « Tous les objets » (équipement de résistance au feu, d'ombre… pour les raids). La compétence
d'arme est déjà dans ItemsData.lua (EXP). Demandé le 20/12/2026 (relecture avant suppression de l'ancien journal des donjons, « Oui »).

Source : base de WoWSims Forever (fichiers du jeu), la même que tools/gen_items.py ; stats 32 à 36 : résistances aux
arcanes, au feu, au givre, à la nature, à l'ombre.
Usage : python3 tools/gen_item_resist.py chemin/vers/db.json"""
import json, re, sys

KEYS = {32: "RESARC", 33: "RESFIRE", 34: "RESFROST", 35: "RESNAT", 36: "RESSHA"}
db = json.load(open(sys.argv[1], encoding="utf-8"))
items = open("FORGEVER/ItemsData.lua", encoding="utf-8").read()
blk = items[items.index("ns.ITEMS_DB = {"):]
known = {int(x) for x in re.findall(r"^  \[(\d+)\] = ", blk[:blk.index("\n}")], re.M)}
out = {}
for it in db["items"]:
    if it["id"] not in known:
        continue
    st = ((it.get("scalingOptions") or {}).get("0") or {}).get("stats") or {}
    vals = [(KEYS[int(k)], int(round(v))) for k, v in st.items() if int(k) in KEYS and v]
    if vals:
        out[it["id"]] = ",".join(f"{k}={v}" for k, v in sorted(vals))
lines = ["local _, ns = ...", "",
         "-- Résistances des objets (filtre « Avec » de « Tous les objets ») : hors du score des objets.",
         "-- Source : base de WoWSims Forever (fichiers du jeu). Généré par tools/gen_item_resist.py. Ne pas modifier à la main.",
         "ns.ITEM_RESIST = {"]
for i in sorted(out):
    lines.append(f'  [{i}] = "{out[i]}",')
lines.append("}")
open("FORGEVER/ItemResistData.lua", "w", encoding="utf-8").write("\n".join(lines) + "\n")
print(len(out), "objets avec une résistance")
