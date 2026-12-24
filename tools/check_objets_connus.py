#!/usr/bin/env python3
"""Vérifie FORGEVER/ObjetsConnusData.lua contre les tables du jeu : chaque numéro doit porter le nom anglais écrit à
côté de son explication (ItemSparse du client WoW Forever, wago.tools). À relancer après chaque ajout.

Usage : python tools/check_objets_connus.py <dossier des CSV>
"""
import csv, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main(d):
    csv.field_size_limit(10 ** 9)
    names = {}
    for f in ("ItemSparse.era.csv", "ItemSparse.csv"):
        p = os.path.join(d, f)
        if os.path.exists(p):
            for r in csv.DictReader(open(p, encoding="utf-8")):
                names[int(r["ID"])] = r["Display_lang"]
    text = open(os.path.join(ROOT, "FORGEVER", "ObjetsConnusData.lua"), encoding="utf-8").read()
    rows = re.findall(r'\[(\d+)\] = \{ "([kas])", "((?:[^"\\]|\\.)*)", "((?:[^"\\]|\\.)*)", "((?:[^"\\]|\\.)*)" \}', text)
    bad = [f"{i} : attendu « {n} », le jeu dit « {names.get(int(i))} »" for i, _, _, _, n in rows if names.get(int(i)) != n]
    print(len(rows), "objets expliqués,", len(bad), "nom(s) qui ne correspondent pas")
    for b in bad:
        print("ÉCHEC ", b)
    return 1 if bad or not rows else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
