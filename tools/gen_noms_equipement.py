#!/usr/bin/env python3
"""Génère FORGEVER/NomsEquipementData.lua : le nom français des pièces d'équipement de la base (ItemsData.lua).

Demandé le 24/12/2026 (« les noms en anglais dans mon addon français ? ») : tant que le jeu n'a pas chargé un objet,
la fenêtre montrait le nom anglais de la base. Elle montre maintenant le nom français ; dès que le jeu répond, c'est
son nom à lui qui s'affiche.

Sources (tables du jeu, wago.tools) :
- ItemSparse du client Forever (product=wowf), en français : les objets que Forever définit lui-même ;
- ItemSparse de WoW Classic (product=wow_classic_era), en français et en anglais : les objets d'origine, repris
  seulement quand leur nom anglais est celui de notre base (à la casse près) ; un objet que Forever a renommé garde
  son nom anglais plutôt qu'une traduction qui ne serait plus la sienne.

Usage : python tools/gen_noms_equipement.py <dossier des CSV> <build Forever> <build Classic>
  (ItemSparse.csv, ItemSparse.frFR.csv, ItemSparse.era.csv, ItemSparse.era.frFR.csv)
"""
import csv, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "FORGEVER", "NomsEquipementData.lua")


def table(p):
    with open(p, encoding="utf-8") as f:
        return {int(x["ID"]): x["Display_lang"].strip() for x in csv.DictReader(f)}


def main(folder, build, era_build):
    en, fr = table(os.path.join(folder, "ItemSparse.csv")), table(os.path.join(folder, "ItemSparse.frFR.csv"))
    een, efr = table(os.path.join(folder, "ItemSparse.era.csv")), table(os.path.join(folder, "ItemSparse.era.frFR.csv"))
    src = open(os.path.join(ROOT, "FORGEVER", "ItemsData.lua"), encoding="utf-8").read()
    body = src.split("ns.ITEMS_NAME = {", 1)[1].split("\n}", 1)[0]
    ours = {int(a): b.replace('\\"', '"') for a, b in re.findall(r'\[(\d+)\] = "((?:[^"\\]|\\.)*)"', body)}
    rows, left = [], 0
    for i in sorted(ours):
        n, f = ours[i], None
        if fr.get(i) and en.get(i, "").lower() == n.lower(): f = fr[i]
        elif efr.get(i) and een.get(i, "").lower() == n.lower(): f = efr[i]
        if not f or f == n:
            left += 0 if f else 1
            continue
        assert "\n" not in f and "]]" not in f and "=" not in f, (i, f)
        rows.append(f"{i}={f}")
    text = ("local ADDON, ns = ...\n\n-- Nom français des pièces d'équipement, pour l'attente du jeu : numéro=nom, une ligne par objet.\n"
            f"-- Source : ItemSparse du client Forever {build} et de WoW Classic {era_build} (wago.tools).\n"
            "-- Généré par tools/gen_noms_equipement.py, ne pas modifier.\n"
            f'ns.ITEMS_NAME_FR_BUILD = "{build}"\n'
            "ns.ITEMS_NAME_FR = [[\n" + "\n".join(rows) + "\n]]\n")
    open(OUT, "w", encoding="utf-8", newline="\n").write(text)
    print(len(rows), "noms français sur", len(ours), ";", left, "sans nom sûr ;", len(text.encode("utf-8")) // 1024, "Ko")


if __name__ == "__main__":
    main(*sys.argv[1:4])
