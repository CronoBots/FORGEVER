"""Nouveau logo CurseForge (PNG sur fond noir) → Media/logo.tga 64 × 64, fond transparent.
Détourage : le fond est noir pur ; hors du disque de l'emblème, l'opacité suit la luminosité (pointes dorées),
puis les couleurs sont « dé-mélangées » du noir (couleur / opacité) pour éviter un liseré sombre."""
import sys, math
import imgtools as T

# Usage : python -X utf8 tools/art/make_logo.py tools/art/logo_curseforge.png WowForeverOptimizer/Media/logo.tga apercu.png
src, dst, preview = sys.argv[1], sys.argv[2], sys.argv[3]
w, h, px = T.read_png(src)
cx, cy = (w - 1) / 2, (h - 1) / 2
R_IN = 0.75 * w / 2          # disque bleu + anneau : toujours opaque
LO, HI = 10, 60              # seuils de luminosité du fond noir
out = []
for y in range(h):
    row = []
    for x in range(w):
        r, g, b, _ = px[y][x]
        d = math.hypot(x - cx, y - cy)
        if d <= R_IN:
            a = 1.0
        else:
            m = max(r, g, b)
            a = min(1.0, max(0.0, (m - LO) / (HI - LO)))
        if a <= 0:
            row.append((0, 0, 0, 0)); continue
        if a < 1:
            r, g, b = (min(255, round(c / a)) for c in (r, g, b))
        row.append((r, g, b, round(a * 255)))
    out.append(row)
small = T.scale(out, w, h, 64, 64)
T.write_tga(dst, 64, 64, small)
big = [[small[y // 4][x // 4] for x in range(256)] for y in range(256)]
T.write_png(preview, 256, 256, big, bg=(40, 40, 48))
# Aperçu à la taille réelle de la liste des membres (14 px) et de la liste des addons (~20 px)
for n in (14, 20, 32):
    s = T.scale(out, w, h, n, n)
    z = 8 if n < 30 else 4
    T.write_png(preview.replace(".png", "_%d.png" % n), n * z, n * z, [[s[y // z][x // z] for x in range(n * z)] for y in range(n * z)], bg=(20, 20, 24))
print("ok")
