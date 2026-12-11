"""Dessins des petits boutons à l'écran (vol, farm) : FORGEVER/Media/bouton_*.tga, 32 × 32.

Forme blanche sur fond transparent, que l'addon teinte. Dessinés ici (formes simples, 8 × 8 échantillons par pixel) :
aucune image extérieure.
Usage : python tools/art/make_boutons.py [aperçu.png]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import imgtools as T

N, SS = 32, 8
MEDIA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "FORGEVER", "Media")


def inside(poly, x, y):
    ok, j = False, len(poly) - 1
    for i in range(len(poly)):
        (xi, yi), (xj, yj) = poly[i], poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            ok = not ok
        j = i
    return ok


SHAPES = {
    # se poser au prochain arrêt : une flèche vers le sol
    "atterrir": [[(13.5, 4), (18.5, 4), (18.5, 13), (25, 13), (16, 22.5), (7, 13), (13.5, 13)], [(6, 25), (26, 25), (26, 28.5), (6, 28.5)]],
    "pause": [[(8, 6), (13.5, 6), (13.5, 26), (8, 26)], [(18.5, 6), (24, 6), (24, 26), (18.5, 26)]],
    "lecture": [[(9, 5), (26, 16), (9, 27)]],
    # tout le plan : une liste
    "plan": [[(5, 7), (9, 7), (9, 11), (5, 11)], [(12, 7), (27, 7), (27, 11), (12, 11)], [(5, 14), (9, 14), (9, 18), (5, 18)], [(12, 14), (27, 14), (27, 18), (12, 18)],
             [(5, 21), (9, 21), (9, 25), (5, 25)], [(12, 21), (22, 21), (22, 25), (12, 25)]],
}

sheet = []
for name, polys in SHAPES.items():
    px = []
    for y in range(N):
        row = []
        for x in range(N):
            hit = sum(any(inside(p, x + (i + 0.5) / SS, y + (j + 0.5) / SS) for p in polys) for i in range(SS) for j in range(SS))
            row.append((255, 255, 255, round(255 * hit / SS / SS)))
        px.append(row)
    T.write_tga(os.path.join(MEDIA, "bouton_" + name + ".tga"), N, N, px)
    sheet.append(px)
    print("bouton_" + name + ".tga")
if len(sys.argv) > 1:
    T.write_png(sys.argv[1], N * len(sheet), N, [sum((s[y] for s in sheet), []) for y in range(N)], bg=(40, 44, 52))
