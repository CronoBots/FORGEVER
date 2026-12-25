#!/usr/bin/env python3
"""Génère FORGEVER/NomsObjetsData.lua : le nom français et anglais des objets que l'addon cite sans être de
l'équipement (composants, recettes, campement, caisses, quêtes…), quand le serveur du jeu ne répond pas.

Demandé le 22/12/2026 (« il y a encore des objets indiqués par leurs numéros »).
Source : table ItemSparse du client Forever (wago.tools, produit « wowf »), en anglais et en français.
Retenus : tous les objets cités par les fichiers de métiers, et les objets propres à Forever (numéro 240000 et plus)
cités par les autres fichiers de données ; pas ceux déjà nommés dans ItemsData.lua, sauf les objets de Forever.

Usage : python tools/gen_noms_objets.py <ItemSparse_en.csv> <ItemSparse_fr.csv> <build>
"""
import csv, glob, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "FORGEVER", "NomsObjetsData.lua")
METIERS = {"RecipesData.lua", "CampementData.lua", "PlanStationData.lua", "CaissesData.lua", "PrixMarchandsData.lua",
           "ComposantsData.lua", "RecipeDetailsData.lua"}


def table(p):
    with open(p, encoding="utf-8") as f:
        return {int(x["ID"]): x["Display_lang"].strip() for x in csv.DictReader(f)}


def dead(n):
    """Objet retiré du jeu ou d'essai (même tri que gen_objets_speciaux.py) : jamais proposé à la recherche (25/12/2026)."""
    u = n.upper()
    return (n.startswith("OLD") or u.startswith(("[PH]", "DEBUG", "MONSTER -")) or "DEPRECATED" in u or "DEPRICATED" in u or "(DND)" in u
            or "(OLD)" in u or re.search(r"\bTEST\b", u) is not None)


def main(en, fr, build):
    en, fr = table(en), table(fr)
    src = open(os.path.join(ROOT, "FORGEVER", "ItemsData.lua"), encoding="utf-8").read()
    known = {int(x) for x in re.findall(r'\[(\d+)\] = "', src.split("ns.ITEMS_NAME = {", 1)[1].split("\n}", 1)[0])}
    ids = set()
    for p in glob.glob(os.path.join(ROOT, "FORGEVER*", "*Data.lua")):
        if os.path.abspath(p) == OUT:
            continue
        got = {int(x) for x in re.findall(r"(?<![\d.])(\d{3,6})(?![\d.])", open(p, encoding="utf-8").read())} & set(en)
        ids |= {i for i in got if i >= 240000 or (os.path.basename(p) in METIERS and i not in known)}
    rows, lost = [], [i for i in ids if dead(en[i])]
    for i in sorted(ids.difference(lost)):
        e, f = en[i], fr.get(i) or en[i]
        assert e and "|" not in e + f and "\n" not in e + f and "]]" not in e + f, (i, e, f)
        rows.append(f"{i}={f}|{e}" if f != e else f"{i}={e}")
    text = ("local ADDON, ns = ...\n\n-- Noms des objets que le serveur du jeu ne donne pas toujours : numéro=français|anglais (un seul nom : le même).\n"
            f"-- Source : ItemSparse du client Forever {build} (wago.tools). Généré par tools/gen_noms_objets.py, ne pas modifier.\n"
            "ns.OBJETS_NOMS = [[\n" + "\n".join(rows) + "\n]]\n")
    open(OUT, "w", encoding="utf-8", newline="\n").write(text)
    print(len(rows), "noms,", len(lost), "objets retirés du jeu écartés,", len(text.encode("utf-8")) // 1024, "Ko")


if __name__ == "__main__":
    main(*sys.argv[1:4])
