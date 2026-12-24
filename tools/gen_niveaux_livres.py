#!/usr/bin/env python3
"""Niveau de compétence demandé par les livres de recettes de WoW Forever (plans, patrons, formules…).

    python -I tools/gen_niveaux_livres.py <dossier des CSV wago>   (ItemSparse.csv, ItemSparse.era.csv, BUILD.txt)

Écrit tools/wt/niveaux_livres.lua, relu par tools/gen_recipes.lua. Constat du 24/12/2026 : pour 66 recettes, la
compétence affichée était celle du jeu d'origine alors que l'objet de Forever en demande une autre (les plans de forge
surtout : 25 points de moins ; l'infobulle du jeu dit « Forge (215) », l'addon disait 240).
Règle : la valeur de l'objet de Forever (ItemSparse.RequiredSkillRank, avec RequiredSkill = le métier) est retenue
quand Forever l'a changée par rapport au jeu d'origine, ou quand le livre n'existe que sur Forever. Quand les deux jeux
portent la même valeur, la recette garde la sienne (bottes-fusées gobelines : l'objet dit 130 dans les deux jeux, la
vraie condition est la spécialité, à 225)."""
import csv, os, sys

def main(folder):
    build = open(os.path.join(folder, "BUILD.txt"), encoding="utf-8").read().strip()
    era = {}
    for r in csv.DictReader(open(os.path.join(folder, "ItemSparse.era.csv"), encoding="utf-8")):
        if int(r["RequiredSkill"]): era[int(r["ID"])] = (int(r["RequiredSkill"]), int(r["RequiredSkillRank"]))
    out = []
    for r in csv.DictReader(open(os.path.join(folder, "ItemSparse.csv"), encoding="utf-8")):
        i, line, rank = int(r["ID"]), int(r["RequiredSkill"]), int(r["RequiredSkillRank"])
        if not line or rank <= 0: continue
        if i in era and era[i] == (line, rank): continue
        out.append((i, line, rank))
    out.sort()
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "wt", "niveaux_livres.lua")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("-- Généré par tools/gen_niveaux_livres.py (client WoW Forever %s, wago.tools) : ne pas modifier.\n" % build)
        f.write("-- [livre] = { métier (ligne de compétence), compétence demandée } : objets dont Forever a changé la valeur,\n-- ou propres à Forever.\nreturn {\n")
        for i, line, rank in out: f.write("  [%d] = { %d, %d },\n" % (i, line, rank))
        f.write("}\n")
    print("%d objets à compétence propre à Forever, build %s" % (len(out), build))

if __name__ == "__main__":
    main(sys.argv[1])
