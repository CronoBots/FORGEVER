#!/usr/bin/env python3
"""Copie dans FORGEVER/Media/Cartes les masques et images que DonjonCartesData.lua cite (liste : tools/donjon_cartes_images.txt).

Les masques .tga de plus de 256 points sont réduits de moitié (un masque flou n'a pas besoin de plus).
Lancer : python tools/gen_donjon_cartes_images.py <dossier de OneForAll>
"""
import pathlib, shutil, struct, sys
ROOT = pathlib.Path(__file__).resolve().parents[1]
src = pathlib.Path(sys.argv[1]) / "Assets/Maps"
dst = ROOT / "FORGEVER/Media/Cartes"; dst.mkdir(parents=True, exist_ok=True)
total = 0
for name in (ROOT / "tools/donjon_cartes_images.txt").read_text().split():
    f = next((p for p in (src / (name + ".blp"), src / (name + ".tga")) if p.exists()), None)
    assert f, "image absente : " + name
    out = dst / f.name
    if f.suffix == ".tga":
        d = f.read_bytes(); w, h = struct.unpack("<HH", d[12:16]); n = d[16] // 8
        assert d[2] in (2, 3), "tga compressé"
        px = d[18 + d[0]:18 + d[0] + w * h * n]
        while w > 256:
            px = b"".join(bytes((px[(y*w+x)*n+c] + px[(y*w+x+1)*n+c] + px[((y+1)*w+x)*n+c] + px[((y+1)*w+x+1)*n+c]) // 4 for c in range(n))
                          for y in range(0, h, 2) for x in range(0, w, 2)); w //= 2; h //= 2
        out.write_bytes(bytes([0]) + d[1:12] + struct.pack("<HH", w, h) + d[16:18] + px)
    else: shutil.copyfile(f, out)
    total += out.stat().st_size
print(total // 1024, "Ko")
