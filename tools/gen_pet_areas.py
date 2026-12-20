# Zone où vit chaque bête à apprivoiser (contour de ses apparitions) : FORGEVER_Familiers/FamilierZonesData.lua
# Contours calculés par l'addon OneForAll - Forever (Smoergi, licence GPL-3.0-or-later, Data/HunterPetTames.lua,
# PET_TAME_AREAS) à partir des apparitions de QuestieDB Forever (GPL-3.0) ; seuls les nombres sont repris, et seulement
# pour les bêtes que FORGEVER montre (FamiliersData.lua, ConfortFamilierData.lua).
# Usage : python -I tools/gen_pet_areas.py <dossier de OneForAll>
import os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = open(os.path.join(sys.argv[1], "Data", "HunterPetTames.lua"), encoding="utf-8").read()
blk = src[src.index("FLT.PET_TAME_AREAS = {"):]
blk = blk[:blk.index("\n}")]
areas = {int(n): (int(m), poly) for n, m, poly in re.findall(r'\[(\d+)\] = \{ (\d+), "([\d.,;|]+)" \}', blk)}
ours = set()
for f in ("FamiliersData.lua", "ConfortFamilierData.lua"):
    ours |= {int(x) for x in re.findall(r'\d+', open(os.path.join(ROOT, "FORGEVER_Familiers", f), encoding="utf-8").read())}
keep = sorted(n for n in areas if n in ours)
lines = ['local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Familiers : la table partagée de FORGEVER, Data.lua)', "",
         "-- Zone où vit une bête : [pnj] = { carte, \"x,y;x,y;…|…\" } (contours de ses apparitions, de 0 à 100). Contours",
         "-- calculés par l'addon OneForAll - Forever (Smoergi, GPL-3.0-or-later) d'après les apparitions de QuestieDB Forever.",
         "-- Généré par tools/gen_pet_areas.py. Ne pas modifier à la main.",
         "ns.PET_AREAS = {"]
for n in keep:
    m, poly = areas[n]
    lines.append('  [%d] = { %d, "%s" },' % (n, m, poly))
lines.append("}")
path = os.path.join(ROOT, "FORGEVER_Familiers", "FamilierZonesData.lua")
open(path, "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
print(path, "%d bêtes sur %d contours" % (len(keep), len(areas)))
