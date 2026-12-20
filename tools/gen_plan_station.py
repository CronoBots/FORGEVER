"""Génère FORGEVER/PlanStationData.lua : l'atelier de campement que demande chaque recette « à un atelier particulier ».
Sources : tables SpellCastingRequirements et SpellFocusObject du client WoW Forever (wago.tools, produit « wowf »,
build 1.60.1.71542) ; l'objet de campement qui pose chaque atelier et sa compétence : FORGEVER/CampementData.lua (lu en jeu).
Usage : python tools/gen_plan_station.py <dossier des deux tables>"""
import csv, os, re, sys

CSV = sys.argv[1]
# Atelier (nom du jeu) → objet de campement qui le pose (sa compétence et son sort de campement sont lus dans CampementData)
ITEM = {"Fermenter": 279970, "Alchemy Lab": 279990, "Master Forge": 279955, "Arcane Forge": 279987,
        "Anarchist's Workbench": 279989, "Tanning Rack": 279941, "Sewing Machine": 279945, "Spinning Wheel": 279943,
        "Loom": 279959, "Iron Oven": 279982}
camp = {}
for m in re.finditer(r'"(\d+)\|\d*\|(\d+)\|(\d+)\|', open("FORGEVER/CampementData.lua", encoding="utf-8").read()):
    camp[int(m.group(1))] = (int(m.group(2)), int(m.group(3)))
assert all(i in camp for i in ITEM.values()), "objet de campement absent de CampementData"
mine = set()
for line in open("FORGEVER/RecipeDetailsData.lua", encoding="utf-8"):
    mine.update(int(s) for s in re.findall(r'"(\d+)\|\d+\|\d+\|\d+\|\d+\|', line))
assert len(mine) > 2000
focus = {r["ID"]: r["Name_lang"] for r in csv.DictReader(open(os.path.join(CSV, "SpellFocusObject.csv"), encoding="utf-8"))}
by = {}
for r in csv.DictReader(open(os.path.join(CSV, "SpellCastingRequirements.csv"), encoding="utf-8")):
    s, f = int(r["SpellID"]), r["RequiresSpellFocus"]
    name = focus.get(f)
    if s in mine and name in ITEM: by.setdefault(name, []).append(s)
out = ["local _, ns = ...", "",
       "-- Fichier généré par tools/gen_plan_station.py : ne pas modifier à la main.",
       "-- Atelier de campement demandé par une recette (tables SpellCastingRequirements et SpellFocusObject du client WoW Forever,",
       "-- wago.tools, build 1.60.1.71542) ; l'objet qui le pose, sa compétence et son sort de campement : CampementData.lua.",
       "-- { nom du jeu (anglais), objet qui le pose (son nom français vient du jeu), compétence, sort de campement, recettes }",
       "ns.PLAN_STATIONS = {"]
for name in sorted(by):
    item = ITEM[name]; skill, spell = camp[item]
    out.append('  { "%s", %d, %d, %d, "%s" },' % (name.replace('"', '\\"'), item, skill, spell, " ".join(map(str, sorted(by[name])))))
out.append("}")
open("FORGEVER/PlanStationData.lua", "w", encoding="utf-8", newline="\r\n").write("\n".join(out) + "\n")
print({k: len(v) for k, v in sorted(by.items())})
