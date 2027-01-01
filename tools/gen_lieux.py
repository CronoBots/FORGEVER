#!/usr/bin/env python3
"""Génère FORGEVER/LieuxData.lua : entrées des donjons, maîtres de vol, quais et horaires, passages entre zones,
livres de bibliothèque, lignes telluriques et longueur des trajets de vol.

Sources (toutes GPL-3 ou MIT, voir NOTICE.md) :
  - addon OneForAll (GPL-3.0-or-later), qui les tient lui-même de : QuestieDB Forever (maîtres de vol et de zeppelin,
    GPL-3), Carbonite (passages, GPL-3), Azeroth Tripview (horaires des transports, GPL-3), « Skyborne Leyline &
    Convergence Marker » de tr0tsky (lignes telluriques, MIT), tables TaxiPath du client (longueur des vols) ;
    livres et entrées des cinq donjons propres à Forever : relevés de OneForAll et de ses joueurs ;
  - QuestieDB Forever, support/Forever/Zones/dungeons.lua (GPL-3) : entrées des autres donjons et des raids ;
  - tables AreaTable et ItemSparse du client Forever (wago.tools, produit « wowf ») : noms français et anglais.

Usage : python -X utf8 tools/gen_lieux.py <OneForAll> <AreaTable en.csv> <AreaTable fr.csv> <ItemSparse fr.csv>
"""
import csv
import os
import re
import sys

csv.field_size_limit(10 ** 9)
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Entrées : carte, x, y, instances (numéros de ns.INSTANCE_INFO ; 9000000 + zone × 10 + aile pour une aile)
W = lambda zone, n: 9000000 + zone * 10 + n
ENTRIES = [
    (1454, 52.6, 49.0, [2437]), (1455, 27.63, 47.83, [16919]), (1458, 72.48, 11.33, [16611]),
    (1436, 42.5, 71.7, [1581]), (1413, 46.0, 36.5, [718]), (1421, 44.8, 67.8, [209]), (1440, 14.5, 14.2, [719]),
    (1437, 47.79, 56.16, [16732]), (1453, 52.41, 70.01, [717]), (1416, 8.46, 59.21, [16544]), (1426, 24.3, 39.8, [721]),
    (1413, 42.9, 90.2, [491]), (1413, 49.0, 93.9, [722]), (1420, 82.6, 33.8, [W(796, n) for n in (1, 2, 3, 4)]),
    (1434, 21.4, 27.9, [16550]), (2548, 37.5, 39.0, [16842]), (1418, 44.6, 12.1, [1337]), (1418, 65.2, 43.5, [1337]),
    (1446, 38.7, 20.1, [1176]), (1443, 29.1, 62.5, [2100]), (1445, 75.5, 13.7, [16620]), (1435, 69.9, 53.5, [1477]),
    (1427, 34.8, 85.3, [1584, W(1583, 1), W(1583, 2), 2717, 2677]),
    (1428, 29.4, 38.3, [1584, W(1583, 1), W(1583, 2), 2717, 2677]),
    (1444, 59.2, 45.1, [W(2557, n) for n in (1, 2, 3)]), (1447, 38.4, 32.6, [16554]), (1422, 69.7, 73.2, [2057]),
    # Stratholme : porte principale (côté vivant, qui mène aussi à l'autre) et porte de service (côté mort-vivant)
    (1423, 26.52, 10.36, [W(2017, 1), W(2017, 2)]), (1423, 41.45, 17.74, [W(2017, 2)]),
    (1449, 48.1, 6.1, [16667]), (1445, 52.6, 76.8, [2159]),
    (1434, 53.89, 17.6, [1977]), (1451, 28.6, 92.3, [3429, 3428]), (1423, 34.25, 19.45, [3456]),
    # Raids de Forever (palier 1) : « /way » des guides de Wowhead Forever (hyjal-summit-overview, barrow-deeps-overview),
    # repris de ForeverDungeons 0.24.1 (MIT) ; Profondeurs des Saisons : sa porte du mont Hyjal et celle du Berceau-de-l'Hiver
    # (corrigées le 01/01/2027 : 52.8, 40.4 est le camp des Guetteurs, pas la porte ; quatre guides la placent vers 50, 47)
    (2482, 89.0, 32.0, [16597]), (2482, 68.9, 62.5, [16871]), (1452, 49.8, 47.2, [16871]),
]

# Maîtres de vol : PNJ de QuestieDB → numéro du point de vol du jeu (TaxiNodes), lieu (AreaTable), druides seulement
MASTERS = {
    "Bragok": (80, 392), "Devrak": (25, 380), "Omusa Thunderhorn": (77, 378), "Cedrik Prose": (16, 320), "Urda": (17, 321),
    "Gorrik": (21, 340), "Alexandra Constantine": (45, 1438), "Karos Razok": (10, 228), "Bibilfaz Featherwhistle": (66, 3197),
    "Georgia": (68, 2268), "Khaelyn Steelwing": (67, 2268), "Darla Harris": (14, 271), "Zarise": (13, 272),
    "Gorkas": (76, 3317), "Guthrum Thunderfist": (43, 348), "Grisha": (75, 1446), "Lanie Reed": (74, 1446),
    "Borgus Stoutarm": (71, 2418), "Vahgruk": (70, 251), "Felicia Maline": (12, 42), "Thorgrum Borrelson": (8, 144),
    "Ariena Stormfeather": (5, 69), "Gringer": (18, 35), "Gyll": (19, 35), "Thysta": (20, 117), "Breyk": (56, 75),
    "Thor": (4, 108), "Shellei Brondir": (7, 150), "Vesprystus": (27, 702), "Caylais Moonfeather": (26, 442),
    "Andruk": (58, 2897), "Daelyshia": (28, 415), "Vhulgra": (61, 431), "Nyse": (30, 484), "Teloren": (33, 467),
    "Tharm": (29, 460), "Baritanas Skyriver": (37, 608), "Thalon": (38, 2408), "Fyldren Moonfeather": (41, 1116),
    "Shyn": (42, 1099), "Thyssiana": (31, 489), "Baldruc": (32, 513), "Shardi": (55, 496), "Bera Stonehammer": (39, 976),
    "Bulkrek Ragefist": (40, 976), "Jarrodenus": (64, 3137), "Kroum": (44, 1237), "Brakkar": (48, 1997),
    "Mishellena": (65, 1998), "Gryfe": (79, 541), "Faustron": (69, 2361), "Sindrayl": (49, 2361),
    "Cloud Skydancer": (73, 3425), "Runk Windtamer": (72, 3425), "Maethrya": (52, 2255), "Yugrek": (53, 2255),
    "Dungar Longdrink": (2, 1519), "Doras": (23, 1637), "Gryth Thurden": (6, 1537), "Tal": (22, 1638),
    "Michael Garrett": (11, 1497), "Bluebell": (3242, 16853), "Fayran Elthas": (559, 16849), "Grakna": (3203, 16743),
    "Gretchen Mayberry": (3276, 16724),
    # Reflet-de-Lune : ces deux-là ne transportent que les druides, vers la capitale de leur camp
    "Bunthen Plainswind": (63, 2361, "H"), "Silva Fil'naveth": (62, 2361, "A"),
}

# Destinations des transports : nom dans OneForAll → clé, lieu (AreaTable), carte où l'on arrive
PLACES = {
    "Orgrimmar": ("OG", 1637, 1411), "Undercity": ("UC", 1497, 1420), "Grom'gol, Stranglethorn Vale": ("GG", 117, 1434),
    "Theramore Isle, Dustwallow Marsh": ("TH", 513, 1445), "Southshore, Hillsbrad Foothills": ("SS", 271, 1424),
    "Auberdine, Darkshore": ("AU", 442, 1439), "Menethil Harbor, Wetlands": ("MH", 150, 1437),
    "Rut'theran Village, Teldrassil": ("RT", 702, 1438), "Stormwind Harbor, Stormwind City": ("SH", 17203, 1453),
    "Forgotten Coast, Feralas": ("FC", 1108, 1444), "Feathermoon Stronghold, Feralas": ("FM", 1116, 1444),
    "Ratchet, The Barrens": ("RA", 392, 1413), "Booty Bay, Stranglethorn Vale": ("BB", 35, 1434),
    "Powderfuse Port, Riverglades": ("PF", 16727, 2548), "Steamwheedle Port, Tanaris": ("SP", 977, 1446),
    "Dalaran, Alterac Mountains": ("DA", 279, 1416), "Valanaar, Zephras Isle": ("VA", 16638, 2665),
    "Skywatcher Plateau, Mulgore": ("SK", 17045, 1412), "Ironforge": ("IF", 1537, 1455), "Stormwind City": ("SW", 1519, 1453),
}

# Où chercher chaque livre (quête du livre) : phrases écrites pour FORGEVER
BOOKS = {
    79092: ("Tour d'Azora, sur une table à mi-hauteur", "Tower of Azora, on a table halfway up"),
    79091: ("Hall des explorateurs, sur une table au milieu de la salle", "Hall of Explorers, on a table in the middle of the hall"),
    78142: ("Ruisselune, dans une maison", "Moonbrook, inside a house"),
    79093: ("Thelsamar, dans l'auberge", "Thelsamar, inside the inn"),
    78147: ("Colline-aux-Corbeaux, catacombes du Bois-de-l'Aube", "Raven Hill, Dawning Wood Catacombs"),
    78148: ("Bastion des Mo'grosh, dans le camp d'ogres", "Mo'grosh Stronghold, in the ogre camp"),
    78146: ("Excavations de Whelgar", "Whelgar's Excavation Site"),
    78127: ("Moulin-de-l'Ambre, dans l'hôtel de ville", "Ambermill, inside the town hall"),
    79095: ("Brill, sur une étagère près de l'apothicaire Johaan", "Brill, on a shelf next to Apothecary Johaan"),
    79096: ("Le Sépulcre", "The Sepulcher"),
    78124: ("Ruines de Mathystra", "Ruins of Mathystra"),
    78145: ("La Videfange, salle de contrôle de la plate-forme", "The Sludge Fen, control room of the oil platform"),
    79097: ("Cabestan, à côté de Gazlowe", "Ratchet, next to Gazlowe"),
    78143: ("Cavernes des Lamentations : dans la grotte, près du portail du donjon", "Wailing Caverns: inside the cave, near the dungeon portal"),
    78149: ("Camp Aparaje", "Camp Aparaje"),
    79094: ("Vallée des Esprits : clique sur la grande tablette de pierre", "Valley of Spirits: click the large stone tablet"),
    79535: ("Mine aux cristaux, sur une plate-forme dehors", "Crystalvein Mine, outside on a platform"),
    79948: ("Ruines d'Alterac, dans une tour", "Ruins of Alterac, inside a tower"),
    79949: ("Village des Fanécorces", "Witherbark Village"),
    79951: ("Dans la crypte, accès par le sud", "Inside the crypt, from the south side"),
    79947: ("Cime de Noir-nuage, dans une hutte", "Darkcloud Pinnacle, inside a hut"),
    79950: ("Forteresse de Hache-Tonnerre, sur un banc du grand bâtiment", "Thunder Axe Fortress, on a bench in the large building"),
    79952: ("Colline des sorcières, par terre au bord du camp de murlocs", "Witch Hill, on the ground by the murloc camp"),
    81947: ("Au sommet du temple, hors du donjon", "On top of the temple, outside the dungeon"),
    81953: ("Mont Rochenoire, sur l'autel du tombeau, hors du donjon", "Blackrock Mountain, on the altar of the tomb, outside the dungeon"),
    81954: ("Shadra'Alor", "Shadra'Alor"),
    81955: ("Le Chaudron", "The Cauldron"),
    81956: ("", ""),
    81949: ("Crique des Gréements, sur une étagère d'un bâtiment pirate", "Lost Rigger Cove, on a bookshelf in a pirate building"),
    81952: ("Campement des Haldarr, sur une caisse près d'une hutte", "Haldarr Encampment, on a crate next to a hut"),
    84395: ("Champ de Felstone, dans la ferme", "Felstone Field, inside the farmhouse"),
    84402: ("Caer Darrow, sur une table du bâtiment en ruine", "Caer Darrow, on a table in the ruined building"),
    84398: ("Chapelle de l'Espoir de Lumière", "Light's Hope Chapel"),
    84400: ("Lac de Noirbois", "Blackwood Lake"),
    84401: ("Devant l'entrée de Stratholme", "By the Stratholme entrance"),
    84396: ("Mont Rochenoire, près d'un brasero sur le chemin des Profondeurs", "Blackrock Mountain, by a brazier on the way to the Depths"),
    84397: ("Dans le tunnel des Grumegueules", "Inside the Timbermaw tunnel"),
    84399: ("Long-Guet, sur une étagère derrière le vendeur d'alchimie", "Everlook, on a shelf behind the alchemy vendor"),
}


def q(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def num(v):
    return ("%.2f" % float(v)).rstrip("0").rstrip(".")


def lines(items, indent="    ", width=150):
    """Regroupe de petites tables sur des lignes d'une longueur raisonnable."""
    out, cur = [], indent
    for it in items:
        if len(cur) + len(it) > width and cur.strip():
            out.append(cur.rstrip())
            cur = indent
        cur += it + ", "
    if cur.strip():
        out.append(cur.rstrip())
    return out


def main():
    ofa, area_en, area_fr, item_fr = sys.argv[1:5]
    read = lambda p: open(os.path.join(ofa, p), encoding="utf-8").read()
    clean = lambda s: (s or "").replace("’", "'").replace(" ", " ").strip()
    en = {int(r["ID"]): clean(r["AreaName_lang"]) for r in csv.DictReader(open(area_en, encoding="utf-8"))}
    fr = {int(r["ID"]): clean(r["AreaName_lang"]) for r in csv.DictReader(open(area_fr, encoding="utf-8"))}
    fr[513] = "Île de Theramore"  # (sans accent dans la table du client)
    item = {int(r["ID"]): clean(r["Display_lang"]) for r in csv.DictReader(open(item_fr, encoding="utf-8")) if r["ID"].isdigit()}

    out = ["local ADDON, ns = ...", "",
           "-- Lieux de WoW Forever pour la page Confort (ConfortLieux.lua). Généré par tools/gen_lieux.py, ne pas modifier à la main.",
           "-- Positions en pour cent de la carte. Sources et licences : en tête du script et NOTICE.md.",
           "ns.LIEUX = {"]

    out += ["  -- Entrées : { carte, x, y, instance… }", "  entrees = {"]
    out += lines(["{" + ",".join([str(m), num(x), num(y)] + [str(i) for i in ids]) + "}" for m, x, y, ids in ENTRIES])
    out += ["  },"]

    land = read("Data/MapLandmarks.lua")
    block = lambda name: re.search(r"\n  %s = \{\n(.*?)\n  \}," % name, land, re.S)[1]
    out += ["  -- Maîtres de vol : { point de vol du jeu, carte, x, y, camps, lieu, nom français, nom anglais, druides seulement }", "  vols = {"]
    seen = set()
    for m, x, y, side, name in re.findall(r'\{(\d+),([\d.]+),([\d.]+),"(\w+)","([^"]+)"\}', block("flight")):
        node = MASTERS[name]
        seen.add(name)
        out.append("    {%d,%s,%s,%s,%s,%d,%s,%s%s}," % (node[0], m, num(x), num(y), q(node[2] if len(node) > 2 else side), node[1],
                                                     q(fr[node[1]]), q(en[node[1]]), ",true" if len(node) > 2 else ""))
    missing = set(MASTERS) - seen
    if missing:
        raise SystemExit("maîtres de vol absents de la source : " + ", ".join(sorted(missing)))
    out += ["  },"]

    times = read("Data/TransportTimes.lua")
    routes = re.findall(r"^    (\w+) = \{ period = ([\d.]+), q = (\d+), (\{.*\}) \},$", times, re.M)
    at = {}
    for m, dest, rest in re.findall(r'\["(\d+):([^"]+)"\] = \{ map = \d+, (.*?) \},\n', times):
        at[(int(m), dest)] = re.findall(r'\{ "(\w+)", (\d) \}', rest)
    out += ["  -- Destinations : { lieu, carte où l'on arrive, nom français, nom anglais }", "  places = {"]
    out += ["    %s = {%d,%d,%s,%s}," % (k, a, m, q(fr[a]), q(en[a])) for k, a, m in PLACES.values()]
    out += ["  },", "  -- Quais : { genre, carte, x, y, camps, { destination, trajet, arrêt, … }… } (deux rames pour le tram)", "  quais = {"]
    for kind, name in (("zeppelin", "zeppelin"), ("ship", "bateau"), ("air", "zeppelin"), ("tram", "tram")):
        for row in re.findall(r"\{(\d+),([\d.]+),([\d.]+),(.*?)\}", block(kind)):
            words = re.findall(r'"([^"]+)"', row[3])
            side = "H" if kind == "zeppelin" else "AH"
            if kind in ("ship", "air"):
                side, words = words[0], words[1:]
            if kind == "tram":
                side = "A"
            dests = []
            for w in words:
                legs = at.get((int(row[0]), w))
                if not legs:
                    raise SystemExit("horaire absent : %s vers %s" % (row[0], w))
                dests.append("{" + ",".join([q(PLACES[w][0])] + [q(r) + "," + s for r, s in legs]) + "}")
            out.append("    {%s,%s,%s,%s,%s,%s}," % (q(name), row[0], num(row[1]), num(row[2]), q(side), ",".join(dests)))
    out += ["  },", "  -- Boucles des transports : { durée de la boucle, écart possible, { arrivée, départ } par arrêt }, en secondes", "  trajets = {"]
    for name, period, gap, stops in routes:
        s = ",".join("{%s,%s}" % (a.rstrip("0").rstrip("."), b.rstrip("0").rstrip(".")) for a, b in re.findall(r"\{ ([\d.]+), ([\d.]+) \}", stops))
        out.append("    %s = {%s,%s,%s}," % (name, period, gap, s))
    out += ["  },", "  -- Passages entre deux zones : { carte, x, y, carte voisine }", "  passages = {"]
    trans = re.findall(r"\{(\d+),([\d.]+),([\d.]+),(\d+)\}", read("Data/ZoneTransitions.lua"))
    edge = lambda v: num(min(max(float(v), 1.5), 98.5))  # (une icône posée sur le bord serait coupée)
    out += lines(["{%s,%s,%s,%s}" % (m, edge(x), edge(y), t) for m, x, y, t in trans])
    # Zones de Forever (01/01/2027) : là où le relief du jeu installé fait passer d'une zone à l'autre (tools/relief), recoupé
    # avec les guides : gorge du Sombre murmure → mont Hyjal ; Carmines (deux routes) et Terres ingrates → Rives Claires
    out += lines(["{1452,51.3,84.1,2482}", "{2482,85.8,74,1452}", "{2548,15.7,69.2,1433}", "{1433,46.6,9.2,2548}", "{2548,25.3,72.8,1433}",
                  "{1433,66.4,18.6,2548}", "{2548,31.6,30.7,1418}", "{1418,54.1,94.6,2548}"])

    out += ["  },", "  -- Livres de bibliothèque : { quête, objet, carte, x, y, titre français, titre anglais, où français, où anglais }", "  livres = {"]
    data = read("Data.lua")
    maps = dict(re.findall(r'\["([^"]+)"\] = (\d+),', data))
    n = 0
    for name, quest, it, zone, rest in re.findall(r'\{set="\w+",name="((?:[^"\\]|\\.)*)",questId=(\d+),itemId=(\d+),zone="([^"]+)"(.*?)\}', data):
        if 'status="not-in-forever"' in rest:
            continue  # (introuvables sur Forever)
        x, y = re.search(r"x=([\d.]+),y=([\d.]+)", rest).groups()
        w = BOOKS[int(quest)]
        out.append("    {%s,%s,%s,%s,%s,%s,%s,%s,%s}," % (quest, it, maps[zone], num(x), num(y), q(item[int(it)]), q(name), q(w[0]), q(w[1])))
        n += 1
    if n != len(BOOKS):
        raise SystemExit("%d livres lus, %d attendus" % (n, len(BOOKS)))

    sky = read("Data/SkyborneSpots.lua")
    out += ["  },", "  -- Célestins : lignes telluriques (Alliance) et convergences élémentaires (Horde), { carte, x, y }", "  celestins = {"]
    for key, src in (("A", "ley"), ("H", "conv")):
        spots = re.findall(r"\{(\d+),([\d.]+),([\d.]+)\}", re.search(r"\n  %s = \{(.*?)\}\},?\n" % src, sky, re.S)[1] + "}")
        out += ["    %s = {" % key] + lines(["{%s,%s,%s}" % (m, num(x), num(y)) for m, x, y in spots], "      ") + ["    },"]

    out += ["  },", "  -- Longueur des vols directs, en mètres du jeu : [départ] = { [arrivée] = longueur }", "  chemins = {"]
    paths = re.search(r"FLIGHT_PATHS = \{\n(.*?)\n\}", read("Data/FlightPaths.lua"), re.S)[1]
    known = {v[0] for v in MASTERS.values()}
    for a, rest in re.findall(r"^  \[(\d+)\]=\{(.*)\},$", paths, re.M):
        legs = [(b, v) for b, v in re.findall(r"\[(\d+)\]=(\d+)", rest) if int(b) in known]
        if int(a) in known and legs:
            out.append("    [%s] = {%s}," % (a, ",".join("[%s]=%s" % bv for bv in legs)))
    out += ["  },", "}", ""]

    path = os.path.join(ROOT, "FORGEVER", "LieuxData.lua")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out))
    print("%s : %d octets ; %d entrées, %d maîtres de vol, %d passages, %d livres" % (path, os.path.getsize(path), len(ENTRIES), len(seen), len(trans), n))


if __name__ == "__main__":
    main()
