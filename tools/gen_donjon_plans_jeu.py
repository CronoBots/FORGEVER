"""Plans de donjon tirés des fichiers du jeu lui-même (client WoW Forever, lus sur wago.tools : produit « wowf »), pour les
donjons que les autres sources ne couvrent pas. Écrit tools/donjon/plans_jeu.lua, que tools/gen_donjon_cartes.lua reprend.

Deux sortes de donjons :
- un seul bâtiment (Profondeurs de Brassenoire) : le fichier de carte (.wdt) nomme le bâtiment, son fichier (.wmo) donne la
  boîte de chaque salle, la table WMOMinimapTexture donne les images de la mini-carte de chaque salle. Une image de n pixels
  couvre n/2 mètres ; la première part du coin de la boîte, les suivantes tous les 128 m. Règle vérifiée sur Maraudon et le
  Gouffre de Ragefeu : les 110 images tombent exactement où les plans connus les posent.
- du terrain (les cinq donjons propres à Forever) : le fichier de carte donne l'image de mini-carte de chaque carré de
  terrain (1600/3 m de côté).
Le cadre de chaque plan (la partie montrée) : la boîte des pixels dessinés pour le bâtiment ; choisi à l'œil sur l'aperçu
pour le terrain (PLANS ci-dessous, en pixels de l'aperçu, 256 par carré).
Entrée des Profondeurs de Brassenoire : table areatrigger_teleport de cMaNGOS classic-db (GPL-3.0).

Usage : python -X utf8 tools/gen_donjon_plans_jeu.py <dossier de travail>   (y télécharge ce qui manque ; demande Pillow)
"""
import csv, os, struct, subprocess, sys, time
from PIL import Image

WORK = sys.argv[1]
C = 32 * 1600 / 3
CELL = 1600 / 3
# zone, nom, carte du jeu, fichier de carte ; terrain : cadre en pixels de l'aperçu (x1, y1, x2, y2)
PLANS = [
    dict(zid=719, name="Blackfathom Deeps", map=48, wdt=780169, entrance=(-150.234, 106.594)),
    dict(zid=16550, name="The Drowned City", map=2970, wdt=6992746, box=(360, 280, 1080, 730)),
    dict(zid=16554, name="Blackmaw Hold", map=2974, wdt=7011642, box=(15, 105, 905, 655)),
    dict(zid=16620, name="Alcaz Prison", map=2994, wdt=7244526, box=(80, 80, 205, 200)),
    dict(zid=16667, name="The Shaper's Terrace", map=3001, wdt=7278158, box=(0, 175, 1024, 1024)),
    dict(zid=16842, name="Krol'dok Stronghold", map=3039, wdt=7540069, box=(175, 125, 785, 685)),
]

def fetch(fdid, ext):
    p = os.path.join(WORK, "blp" if ext == "blp" else "", "%d.%s" % (fdid, ext))
    os.makedirs(os.path.dirname(p), exist_ok=True)
    for _ in range(5):
        if os.path.exists(p) and os.path.getsize(p) > 100: return p
        subprocess.run(["curl", "-s", "-A", "generic-client", "-o", p, "https://wago.tools/api/casc/%d?download" % fdid])
        time.sleep(0.5)
    raise SystemExit("fichier %d illisible" % fdid)

def chunks(d):
    i = 0
    while i + 8 <= len(d):
        n = struct.unpack_from("<I", d, i + 4)[0]
        yield d[i:i + 4][::-1].decode("latin1"), d[i + 8:i + 8 + n]
        i += 8 + n

def num(x):
    s = "%.1f" % x
    return s[:-2] if s.endswith(".0") else s

def building(plan, wmo_id):
    c = dict(chunks(open(fetch(wmo_id, "wmo"), "rb").read()))
    groups = struct.unpack_from("<I", c["MOHD"], 4)[0]
    wmo = struct.unpack_from("<I", c["MOHD"], 32)[0]
    path = os.path.join(WORK, "WMOMinimapTexture.csv")
    if not os.path.exists(path):
        subprocess.run(["curl", "-s", "-A", "generic-client", "-o", path, "https://wago.tools/db2/WMOMinimapTexture/csv?product=wowf"])
    rows = {}
    for r in csv.DictReader(open(path, encoding="utf8")):
        if int(r["WMOID"]) == wmo: rows.setdefault(int(r["GroupNum"]), []).append((int(r["BlockX"]), int(r["BlockY"]), int(r["FileDataID"])))
    tiles, box = [], [1e9, 1e9, -1e9, -1e9]
    for g in range(groups):
        _, x1, y1, z1, x2, y2, z2, _ = struct.unpack_from("<I6fi", c["MOGI"], g * 32)
        for bx, by, f in sorted(rows.get(g, [])):
            im = Image.open(fetch(f, "blp")).convert("RGBA")
            a = im.getchannel("A").point(lambda v: 255 if v >= 32 else 0)
            lum = im.convert("L").point(lambda v: 255 if v >= 6 else 0)
            drawn = Image.composite(lum, Image.new("L", im.size, 0), a).getbbox()
            if not drawn: continue  # (image vide ou toute noire)
            w, h = im.size[0] / 2, im.size[1] / 2  # mètres : w le long du x du bâtiment, h le long de son y
            cx, cy = C + y1 + by * 128 + h / 2, C + x1 + bx * 128 + w / 2
            # (l'image est tournée d'un quart de tour : son bord gauche en haut)
            u1, v1, u2, v2 = drawn
            px1, px2 = cx - h / 2 + (im.size[1] - v2) / 2, cx - h / 2 + (im.size[1] - v1) / 2
            py1, py2 = cy - w / 2 + u1 / 2, cy - w / 2 + u2 / 2
            box = [min(box[0], px1), min(box[1], py1), max(box[2], px2), max(box[3], py2)]
            tiles.append((z2, g, f, cx, cy, w, h))
    # Étage : les salles les plus hautes dessinées par-dessus (rang de leur plafond, de -7 à 7)
    tops = sorted({t[1]: t[0] for t in tiles}.items(), key=lambda kv: kv[1])
    rank = {g: (round(-7 + 14 * i / max(1, len(tops) - 1))) for i, (g, _) in enumerate(tops)}
    t = " ".join("%d,%s,%s,%s,%s,-1.5708,%d" % (f, num(cx), num(cy), num(w), num(h), rank[g]) for _, g, f, cx, cy, w, h in sorted(tiles, key=lambda x: (x[1], x[2])))
    b = [box[0] - 15, box[1] - 15, box[2] + 15, box[3] + 15]
    e = plan.get("entrance")
    return b, 't = "%s"' % t, (C - e[1], C - e[0]) if e else None, len(tiles)

def terrain(plan, cells):
    cols, rows = [k % 64 for k in cells], [k // 64 for k in cells]
    c0, r0 = min(cols), min(rows)
    x1, y1, x2, y2 = plan["box"]
    b = [(c0 + x1 / 256) * CELL, (r0 + y1 / 256) * CELL, (c0 + x2 / 256) * CELL, (r0 + y2 / 256) * CELL]
    # (seulement les carrés qui touchent le cadre)
    keep = [k for k in sorted(cells) if (k % 64 + 1) * CELL > b[0] and (k % 64) * CELL < b[2] and (k // 64 + 1) * CELL > b[1] and (k // 64) * CELL < b[3]]
    return b, 'sol = true, s = "%s"' % " ".join("%d:%d" % (k, cells[k]) for k in keep), None, len(keep)

out = ["-- Plans tirés des fichiers du jeu (client WoW Forever, wago.tools). Généré par tools/gen_donjon_plans_jeu.py.", "return {"]
for plan in PLANS:
    d = open(fetch(plan["wdt"], "wdt"), "rb").read()
    wmo_id, cells = None, {}
    for tag, body in chunks(d):
        if tag == "MODF" and len(body) >= 64: wmo_id = struct.unpack_from("<I", body, 0)[0]
        if tag == "MAID":
            for k in range(4096):
                f = struct.unpack_from("<8I", body, k * 32)[7]
                if f: cells[k] = f
    b, data, e, n = terrain(plan, cells) if cells else building(plan, wmo_id)
    out.append('  { zid = %d, name = "%s", p = %d, b = { %s }, %s%s },' % (plan["zid"], plan["name"], plan["map"], ", ".join(num(v) for v in b),
        ("e = { %s, %s }, " % (num(e[0]), num(e[1]))) if e else "", data))
    print(plan["name"], n, "images, cadre", [round(v) for v in b])
out.append("}")
open("tools/donjon/plans_jeu.lua", "w", encoding="utf8", newline="\n").write("\n".join(out) + "\n")
