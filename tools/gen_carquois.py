#!/usr/bin/env python3
"""Génère FORGEVER_Bis/CarquoisData.lua : les carquois, les gibernes et les munitions du chasseur, pour les lignes
« Carquois » et « Munitions » de ses tableaux BiS (28/12/2026, « on peut aussi inclure le carquois dans les bis »).

Tout vient des tables du client de WoW Forever (wago.tools, produit wowf) :
  Item (classe 11 : carquois 2, giberne 3 ; classe 6 : flèche 2, balle 3), ItemSparse (+ .frFR) : nom, cases, niveau, qualité ;
  ItemXItemEffect, ItemEffect, SpellEffect : le bonus de vitesse d'attaque à distance (aura 557) ;
  ItemDamageAmmo : les dégâts par seconde d'une munition, d'après son niveau d'objet et sa qualité.

Usage : python3 tools/gen_carquois.py chemin/vers/wago_csv
"""
import csv, os, re, sys

SRC = sys.argv[1]
def table(name):
    with open(os.path.join(SRC, name + ".csv"), encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))
item = {x["ID"]: x for x in table("Item")}
sparse = {x["ID"]: x for x in table("ItemSparse")}
fr = {x["ID"]: x["Display_lang"] for x in table("ItemSparse.frFR")}
effects = {}
for x in table("ItemXItemEffect"): effects.setdefault(x["ItemID"], []).append(x["ItemEffectID"])
spell_of = {x["ID"]: x["SpellID"] for x in table("ItemEffect")}
haste = {}  # sort -> bonus de vitesse à distance en %
for x in table("SpellEffect"):
    if x["EffectAura"] == "557": haste[x["SpellID"]] = int(float(x["EffectBasePointsF"]))
ammo_dps = {x["ItemLevel"]: x for x in table("ItemDamageAmmo")}
# Objets de test, périmés ou réservés aux monstres : jamais entre les mains d'un joueur
JUNK = re.compile(r"deprecated|depricated|test|monster|périmé", re.I)
def lua(s): return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

quivers, ammo = [], []
for i, it in item.items():
    s = sparse.get(i)
    if not s or JUNK.search(s["Display_lang"]) or JUNK.search(fr.get(i, "")): continue
    name_fr = fr.get(i) or s["Display_lang"]
    if it["ClassID"] == "11" and it["SubclassID"] in ("2", "3"):
        h = max([haste.get(spell_of.get(e, ""), 0) for e in effects.get(i, [])] or [0])
        if h <= 0: continue
        quivers.append((int(i), 1 if it["SubclassID"] == "2" else 2, int(s["ContainerSlots"]), h, int(s["RequiredLevel"]),
                        int(s["OverallQualityID"]), s["Display_lang"], name_fr))
    elif s["InventoryType"] == "24" and it["SubclassID"] in ("2", "3"):
        row = ammo_dps.get(s["ItemLevel"])
        if not row: continue
        dps = float(row["Quality_" + s["OverallQualityID"]])
        ammo.append((int(i), 1 if it["SubclassID"] == "2" else 2, round(dps * 10), int(s["RequiredLevel"]),
                     int(s["OverallQualityID"]), s["Display_lang"], name_fr))
quivers.sort(key=lambda q: (-q[3], -q[2], q[1], q[0]))
ammo.sort(key=lambda a: (-a[2], a[1], a[0]))
build = open(os.path.join(SRC, "BUILD.txt"), encoding="utf-8").read().strip()
out = ['local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module BiS : la table partagée de FORGEVER, Data.lua)', "",
       "-- Carquois, gibernes et munitions du chasseur. Généré par tools/gen_carquois.py : ne pas modifier à la main.",
       "-- Source : tables du client de WoW Forever (wago.tools, produit wowf, version " + build + ").",
       "-- { objet, sorte (1 carquois, 2 giberne), cases, vitesse d'attaque à distance en %, niveau requis, qualité, nom anglais, nom français }",
       "ns.BIS_QUIVERS = {"]
for q in quivers: out.append("  { %d, %d, %d, %d, %d, %d, %s, %s }," % (q[0], q[1], q[2], q[3], q[4], q[5], lua(q[6]), lua(q[7])))
out += ["}", "-- { objet, sorte (1 flèche, 2 balle), dégâts par seconde × 10, niveau requis, qualité, nom anglais, nom français }", "ns.BIS_AMMO = {"]
for a in ammo: out.append("  { %d, %d, %d, %d, %d, %s, %s }," % (a[0], a[1], a[2], a[3], a[4], lua(a[5]), lua(a[6])))
out += ["}", ""]
with open("FORGEVER_Bis/CarquoisData.lua", "w", encoding="utf-8", newline="\n") as f: f.write("\n".join(out))
print("carquois et gibernes : %d ; munitions : %d" % (len(quivers), len(ammo)))
