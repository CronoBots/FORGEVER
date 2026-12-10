"""Repères de la carte du monde (page Confort) : FORGEVER/Media/lieu_*.tga, 64 × 64.

Un disque sombre, un anneau et un dessin blancs que l'addon teinte (rouge : maître de vol pas encore appris).
Dessinés ici (formes simples, 4 × 4 échantillons par pixel) : aucune image extérieure.
Usage : python tools/art/make_lieux.py [aperçu.png]
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import imgtools as T

N, SS = 64, 4
MEDIA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "FORGEVER", "Media")
DARK = (16, 21, 38)


def inside(poly, x, y):
    ok, j = False, len(poly) - 1
    for i in range(len(poly)):
        (xi, yi), (xj, yj) = poly[i], poly[j]
        if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
            ok = not ok
        j = i
    return ok


def ellipse(cx, cy, rx, ry, a0=0, a1=360, n=40):
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def spark(cx, cy, r, k):
    return [(cx + (r if i % 2 == 0 else k) * math.sin(math.pi * i / 4), cy - (r if i % 2 == 0 else k) * math.cos(math.pi * i / 4)) for i in range(8)]


# dessin = formes pleines, puis formes creusées
SHAPES = {
    # porte de donjon : une arche et son seuil
    "porte": ([ellipse(32, 29, 14, 14, 180, 360) + [(46, 46), (18, 46)], [(15, 46), (49, 46), (49, 50), (15, 50)]],
              [ellipse(32, 30, 8, 8, 180, 360) + [(40, 46), (24, 46)]]),
    # aile du maître de vol : trois plumes
    "vol": ([[(13, 20), (30, 18), (50, 13), (44, 23), (26, 29), (16, 27)], [(18, 29), (30, 30), (46, 25), (40, 34), (27, 37), (21, 34)],
             [(23, 38), (31, 38), (41, 35), (36, 43), (28, 50)]], []),
    "zeppelin": ([ellipse(31, 27, 18, 9), [(44, 22), (53, 17), (53, 37), (44, 32)], [(23, 41), (39, 41), (36, 47), (26, 47)],
                  [(25, 34), (27, 34), (27, 42), (25, 42)], [(35, 34), (37, 34), (37, 42), (35, 42)]], []),
    "bateau": ([[(12, 39), (52, 39), (45, 49), (19, 49)], [(31, 12), (34, 12), (34, 39), (31, 39)], [(36, 15), (49, 35), (36, 35)], [(29, 19), (29, 35), (17, 35)]], []),
    "tram": ([[(19, 14), (45, 14), (49, 19), (49, 43), (15, 43), (15, 19)], ellipse(23, 47, 4, 4), ellipse(41, 47, 4, 4)],
             [[(20, 20), (30, 20), (30, 31), (20, 31)], [(34, 20), (44, 20), (44, 31), (34, 31)]]),
    # panneau à deux flèches : passage entre deux zones
    "passage": ([[(30, 12), (34, 12), (34, 52), (30, 52)], [(20, 16), (43, 16), (50, 21.5), (43, 27), (20, 27)], [(44, 30), (21, 30), (14, 35.5), (21, 41), (44, 41)]], []),
    "livre": ([[(31, 20), (22, 16), (11, 17), (11, 43), (22, 42), (31, 46)], [(33, 20), (42, 16), (53, 17), (53, 43), (42, 42), (33, 46)]],
              [[(15, 23), (26, 24), (26, 27), (15, 26)], [(15, 31), (26, 32), (26, 35), (15, 34)], [(49, 23), (38, 24), (38, 27), (49, 26)], [(49, 31), (38, 32), (38, 35), (49, 34)]]),
    # ligne tellurique : un éclat à quatre branches
    "ligne": ([spark(31, 34, 19, 5), spark(47, 19, 7, 2)], []),
}


def draw(full, holes):
    px = []
    for y in range(N):
        row = []
        for x in range(N):
            disc = white = 0
            for i in range(SS):
                for j in range(SS):
                    sx, sy = x + (i + 0.5) / SS, y + (j + 0.5) / SS
                    d = math.hypot(sx - 32, sy - 32)
                    if d > 31:
                        continue
                    disc += 1
                    ring = 27.5 < d < 30.5
                    glyph = any(inside(p, sx, sy) for p in full) and not any(inside(p, sx, sy) for p in holes)
                    white += ring or glyph
            k = white / disc if disc else 0
            row.append(tuple(round(c + (255 - c) * k) for c in DARK) + (round(255 * disc / SS / SS),))
        px.append(row)
    return px


sheet = []
for name, (full, holes) in SHAPES.items():
    px = draw(full, holes)
    T.write_tga(os.path.join(MEDIA, "lieu_" + name + ".tga"), N, N, px)
    sheet.append(px)
    print("lieu_" + name + ".tga")
if len(sys.argv) > 1:
    T.write_png(sys.argv[1], N * len(sheet), N, [sum((s[y] for s in sheet), []) for y in range(N)], bg=(150, 135, 100))
