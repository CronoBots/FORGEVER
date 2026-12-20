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
# Bouton de la minicarte : le globe et son F seuls (logo fourni le 20/12/2026 : logo_forgever_globe.png, même dossier,
# cercle centré en 618, 622, rayon 520 dans 1254 px), coupé en rond avec un bord adouci, pour l'anneau doré du jeu
import os
gw, gh, gpx = T.read_png(os.path.join(os.path.dirname(os.path.abspath(src)), "logo_forgever_globe.png"))
cx, cy, R = round(618 * gw / 1254), round(622 * gh / 1254), round(520 * gw / 1254)
crop = [[gpx[y][x] for x in range(cx - R, cx + R)] for y in range(cy - R, cy + R)]
sm = T.scale(crop, 2 * R, 2 * R, 64, 64)
globe = [[(lambda p, d: (p[0], p[1], p[2], int(min(p[3], 255 * max(0.0, min(1.0, 32 - d))))))(sm[y][x], ((x + 0.5 - 32) ** 2 + (y + 0.5 - 32) ** 2) ** 0.5)
          for x in range(64)] for y in range(64)]
T.write_tga(media + "/logo_globe.tga", 64, 64, globe)
print("ok", media + "/logo.tga (64), logo_big.tga (128) et logo_globe.tga (64)")
