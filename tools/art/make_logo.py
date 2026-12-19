"""Logo FORGEVER (PNG à fond transparent, celui de la page CurseForge) → deux textures du jeu, origine en bas :
Media/logo.tga 64 × 64 (petites tailles : liste des addons, à côté des membres qui ont l'addon, bouton de la minicarte)
et Media/logo_big.tga 128 × 128 (en-tête de la fenêtre, fenêtre des nouveautés).
Le médaillon du PNG est opaque à 99 % (alpha 253) : tout ce qui dépasse 250 devient pleinement opaque, pour que
l'icône ne laisse pas voir le fond. Réduction par moyenne de surface, couleurs pondérées par l'opacité (imgtools).

    python -X utf8 tools/art/make_logo.py tools/art/logo_forgever.png FORGEVER/Media apercu.png
"""
import sys
import imgtools as T

src, media, preview = sys.argv[1], sys.argv[2], sys.argv[3]
N = 128
w, h, px = T.read_png(src)
px = [[(r, g, b, 255 if a >= 250 else a) for (r, g, b, a) in row] for row in px]
small = T.scale(px, w, h, N, N)
T.write_tga(media + "/logo_big.tga", N, N, small)
T.write_tga(media + "/logo.tga", 64, 64, T.scale(px, w, h, 64, 64))
# Aperçus sur fond sombre : taille du fichier ×2, en-tête de la fenêtre (60 px), liste des addons (~20 px),
# liste des membres (14 px)
T.write_png(preview, N * 2, N * 2, [[small[y // 2][x // 2] for x in range(N * 2)] for y in range(N * 2)], bg=(20, 22, 30))
for n in (14, 20, 60):
    s = T.scale(px, w, h, n, n)
    z = 8 if n < 30 else 4
    T.write_png(preview.replace(".png", "_%d.png" % n), n * z, n * z, [[s[y // z][x // z] for x in range(n * z)] for y in range(n * z)], bg=(20, 22, 30))
# Bouton de la minicarte (19/12/2026 : « le logo n'est toujours pas bien affiché ») : à 22 px, l'anneau de bronze du
# médaillon doublait l'anneau doré du jeu et rapetissait le F ; le globe seul (centre 626, 608, rayon 445 dans le PNG
# de 1254 px), coupé en rond avec un bord adouci, l'anneau du jeu faisant le cadre
cx, cy, R = round(626 * w / 1254), round(608 * h / 1254), round(445 * w / 1254)
crop = [[px[y][x] for x in range(cx - R, cx + R)] for y in range(cy - R, cy + R)]
sm = T.scale(crop, 2 * R, 2 * R, 64, 64)
mini = [[(lambda p, d: (p[0], p[1], p[2], int(255 * max(0.0, min(1.0, 32 - d)))))(sm[y][x], ((x + 0.5 - 32) ** 2 + (y + 0.5 - 32) ** 2) ** 0.5)
         for x in range(64)] for y in range(64)]
T.write_tga(media + "/logo_mini.tga", 64, 64, mini)
print("ok", media + "/logo.tga (64) et logo_big.tga (128), logo_mini.tga (64)")
