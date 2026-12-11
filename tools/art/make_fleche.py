"""Flèche à l'écran vers la destination : FORGEVER/Media/fleche.tga, 128 × 128.

Pointe vers le haut (le nord de l'écran), blanche avec un côté plus sombre pour le relief et un contour noir : l'addon la
teinte et la tourne. Dessinée ici (formes simples, 6 × 6 échantillons par pixel) : aucune image extérieure.
Usage : python tools/art/make_fleche.py [aperçu.png]
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import imgtools as T

N, SS, EDGE = 128, 6, 4.0
MEDIA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "FORGEVER", "Media")
# Pointe, aile droite, creux, aile gauche. Tient dans le cercle qui touche les bords : rien n'est coupé en tournant.
SHAPE = [(64, 12), (104, 104), (64, 82), (24, 104)]


def inside(poly, x, y):
    ok, j = False, len(poly) - 1
    for i in range(len(poly)):
        (xi, yi), (xj, yj) = poly[i], poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            ok = not ok
        j = i
    return ok


def near(poly, x, y):
    best = 1e9
    for i in range(len(poly)):
        (ax, ay), (bx, by) = poly[i], poly[(i + 1) % len(poly)]
        t = max(0, min(1, ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2)))
        best = min(best, math.hypot(x - ax - t * (bx - ax), y - ay - t * (by - ay)))
    return best


px = []
for y in range(N):
    row = []
    for x in range(N):
        light = alpha = 0
        for i in range(SS):
            for j in range(SS):
                u, v = x + (i + 0.5) / SS, y + (j + 0.5) / SS
                if inside(SHAPE, u, v):
                    alpha += 1
                    light += 1.0 if u < 64 else 0.74 # (deux pans : la lumière vient de la gauche)
                elif near(SHAPE, u, v) <= EDGE:
                    alpha += 1
        c = round(255 * light / alpha) if alpha else 0
        row.append((c, c, c, round(255 * alpha / SS / SS)))
    px.append(row)
T.write_tga(os.path.join(MEDIA, "fleche.tga"), N, N, px)
print("fleche.tga")
if len(sys.argv) > 1:
    T.write_png(sys.argv[1], N, N, px, bg=(60, 70, 60))
