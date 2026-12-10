"""Décor de la fenêtre de la guilde, en blanc, teinté par l'addon : FORGEVER/Media/motif.tga (treillis héraldique de
128 × 128 qui se répète sans raccord) et FORGEVER/Media/losange.tga (32 × 32).

Dessiné ici (formes simples, 4 × 4 échantillons par pixel) : aucune image extérieure.
Usage : python tools/art/make_motif.py
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import imgtools as T

MEDIA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "FORGEVER", "Media")
SS = 4


def draw(n, shape):
    px = []
    for y in range(n):
        row = []
        for x in range(n):
            v = sum(shape(x + (i + 0.5) / SS, y + (j + 0.5) / SS) for i in range(SS) for j in range(SS)) / SS / SS
            row.append((255, 255, 255, round(255 * min(1, max(0, v)))))
        px.append(row)
    return px


# Treillis : mailles en losange de 64 × 64, un fleuron à quatre pétales au centre de chacune, un point aux croisements
def motif(x, y):
    m = 64.0
    u, v = (x / m) % 1 - 0.5, (y / m) % 1 - 0.5        # centre d'une maille droite
    a, b = abs(u), abs(v)
    line = abs(a + b - 0.5) * m / math.sqrt(2)          # distance au losange
    best = 0.42 if line < 0.6 else 0
    # croisements : petit losange plein aux pointes
    for cx, cy in ((0.5, 0), (0, 0.5)):
        if abs(a - cx) + abs(b - cy) < 0.05:
            best = 0.9
    # fleuron au centre de la maille et de celle d'à côté (mailles en quinconce)
    for cx, cy in ((0, 0), (0.5, 0.5)):
        dx, dy = (a - cx) * m, (b - cy) * m
        r, t = math.hypot(dx, dy), math.atan2(dy, dx)
        petal = 11.5 * abs(math.cos(2 * t)) ** 0.8
        if 2.6 < r < petal:
            best = max(best, 0.75)
        if r < 1.6:
            best = 1
    return best


# Losange plein, au liseré net
def losange(x, y):
    return 1 if abs(x - 16) + abs(y - 16) < 14.5 else 0


for name, n, shape in (("motif", 128, motif), ("losange", 32, losange)):
    T.write_tga(os.path.join(MEDIA, name + ".tga"), n, n, draw(n, shape))
    print(name + ".tga")
