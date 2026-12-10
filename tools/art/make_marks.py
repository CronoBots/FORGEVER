"""Petites marques blanches de la page Métiers (coche, drapeau, étoile), teintées par l'addon : FORGEVER/Media/mark_*.tga, 32 × 32.

Dessinées ici (formes simples, 8 × 8 échantillons par pixel) : aucune image extérieure.
Usage : python tools/art/make_marks.py
"""
import math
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


def star(cx, cy, r, k=0.42):
    return [(cx + (r if i % 2 == 0 else r * k) * math.sin(math.pi * i / 5), cy - (r if i % 2 == 0 else r * k) * math.cos(math.pi * i / 5)) for i in range(10)]


SHAPES = {
    # coche : un trait épais en deux segments
    "check": [[(4, 17), (8, 13), (13, 18), (24, 6), (28, 10), (13, 26)]],
    # drapeau : hampe et voile fendue
    "flag": [[(5, 3), (8.5, 3), (8.5, 29), (5, 29)], [(8.5, 4), (28, 4), (22.5, 10.5), (28, 17), (8.5, 17)]],
    "star": [star(16, 17, 14.5)],
}

for name, polys in SHAPES.items():
    px = []
    for y in range(N):
        row = []
        for x in range(N):
            hit = sum(any(inside(p, x + (i + 0.5) / SS, y + (j + 0.5) / SS) for p in polys) for i in range(SS) for j in range(SS))
            row.append((255, 255, 255, round(255 * hit / SS / SS)))
        px.append(row)
    T.write_tga(os.path.join(MEDIA, "mark_" + name + ".tga"), N, N, px)
    print("mark_" + name + ".tga")
