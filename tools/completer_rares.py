"""Bêtes rares : ajoute à BetesData.lua les zones d'apparition que les points n'ont pas (22/12/2026, Brèchedent).
Les contours de FamilierZonesData.lua viennent des apparitions de QuestieDB Forever : un contour sans aucun point dedans est un
lieu manquant. Son centre est ajouté avec « ~ » devant (lieu approché, la fiche le dit). Relançable sans rien doubler.
Usage : python -X utf8 tools/completer_rares.py   (après tools/gen_betes.py)
"""
import re
from pathlib import Path

MOD = Path(__file__).resolve().parent.parent / "FORGEVER_Familiers"


def inside(x, y, poly):
    c = False
    for i in range(len(poly)):
        (a, b), (p, q) = poly[i], poly[i - 1]
        if (b > y) != (q > y) and x < (p - a) * (y - b) / (q - b) + a:
            c = not c
    return c


def main():
    path = MOD / "BetesData.lua"
    raw = path.read_bytes().decode("utf8")
    zones = {int(m[1]): (m[2], [[tuple(map(float, p.split(","))) for p in t.split(";")] for t in m[3].split("|")])
             for m in re.finditer(r'\[(\d+)\] = \{ (\d+), "([^"]*)" \}', (MOD / "FamilierZonesData.lua").read_text(encoding="utf8"))}
    added = []

    def fix(m):
        n, places = int(m[2]), m[4].split("|")
        if "r" not in m[3] or n not in zones:
            return m[0]
        zmap, polys = zones[n]
        for i, p in enumerate(places):
            k, _, v = p.partition(":")
            if k != zmap:
                continue
            pts = [tuple(float(c.lstrip("~")) for c in q.split(",")) for q in v.split(";") if q]
            for t in polys:
                if any(inside(x, y, t) or min(abs(x - a) + abs(y - b) for a, b in t) < 4 for x, y in pts):
                    continue
                c = (sum(a for a, _ in t) / len(t), sum(b for _, b in t) / len(t))
                pts.append(c)
                v += (";" if v else "") + "~%.1f,%.1f" % c
                added.append((n, zmap, "%.1f, %.1f" % c))
            places[i] = k + ":" + v
        return m[1] + "|".join(places) + '"'

    out = re.sub(r'(?m)^(  \[(\d+)\] = \{ \d+, "[^"]*", \d+, \d+, "([^"]*)", .*?, "[^"]*", ")([^"]*)"', fix, raw)
    path.write_bytes(out.encode("utf8"))
    print(len(added), "lieux ajoutés", added)


main()
