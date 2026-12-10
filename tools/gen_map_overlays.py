#!/usr/bin/env python3
"""Génère FORGEVER/ConfortBrouillardData.lua : les morceaux de carte que le jeu ne dessine qu'une fois explorés
(page Confort, « Voir les zones pas encore explorées »).

Usage : python -X utf8 tools/gen_map_overlays.py <dossier des tables>
Source : tables du client WoW Forever exportées par wago.tools (produit wowf) : UiMapXMapArt.csv, WorldMapOverlay.csv,
WorldMapOverlayTile.csv. Seules les cartes du client sont gardées."""
import csv, math, os, sys

def table(name): return list(csv.DictReader(open(os.path.join(sys.argv[1], name + '.csv'), encoding='utf-8')))

arts = {}
for r in table('UiMapXMapArt'):
    if r['PhaseID'] == '0': arts[int(r['UiMapArtID'])] = int(r['UiMapID'])
tiles = {}
for r in table('WorldMapOverlayTile'):
    if r['LayerIndex'] == '0': tiles.setdefault(int(r['WorldMapOverlayID']), []).append((int(r['RowIndex']), int(r['ColIndex']), int(r['FileDataID'])))
out, skipped = {}, 0
for r in table('WorldMapOverlay'):
    art = int(r['UiMapArtID'])
    if art not in arts: continue
    w, h = int(r['TextureWidth']), int(r['TextureHeight'])
    t = [f for _, _, f in sorted(tiles.get(int(r['ID']), []))]
    # Une image absente décalerait toutes les suivantes : le morceau entier est laissé de côté
    if w <= 0 or h <= 0 or len(t) != math.ceil(w / 256) * math.ceil(h / 256): skipped += 1; continue
    ids = [str(t[0])]
    for a, b in zip(t, t[1:]): ids.append('+' if b == a + 1 else ':' + str(b))
    out.setdefault(art, []).append(f"{w},{h},{r['OffsetX']},{r['OffsetY']},{''.join(ids)}")

path = 'FORGEVER/ConfortBrouillardData.lua'
with open(path, 'w', encoding='utf-8', newline='\n') as f:
    f.write('''local ADDON, ns = ...

-- Page Confort : morceaux de carte cachés tant que la zone n'est pas explorée. Tables du client WoW Forever
-- (WorldMapOverlay), générées par tools/gen_map_overlays.py. Ne pas modifier à la main.
-- [dessin de la carte] = "largeur,hauteur,gauche,haut,images;…" : images ligne par ligne, « + » : la suivante.
ns.CONFORT_FOG = {
''')
    for a in sorted(out): f.write(f'  [{a}] = "{";".join(out[a])}",\n')
    f.write('}\n')
print('cartes', len(out), 'morceaux', sum(len(v) for v in out.values()), 'laissés', skipped, 'taille', os.path.getsize(path))
