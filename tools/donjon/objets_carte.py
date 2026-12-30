"""Portes, leviers, coffres et autels d'une carte de donjon, avec leur place dans le repère des plans de FORGEVER.
Sert à écrire les passages du donjon étape par étape (FORGEVER/DonjonTrajet.lua) : chaque passage y cite le numéro de
son objet. Source : cMaNGOS classic-db (GPL-3.0, github.com/cmangos/classic-db), tables « gameobject » et
« gameobject_template ».

Usage : python -I -X utf8 tools/donjon/objets_carte.py <ClassicDB_1_12_1_*.sql.gz> <carte> [<carte> …]
        (carte : numéro de la carte du serveur, par exemple 36 Mortemines, 209 Zul'Farrak, 70 Uldaman)
Sortie : numéro de l'objet, sorte, nom, x, y du plan (x vers l'est, y vers le sud), hauteur.
Places du serveur : x vers le nord, y vers l'ouest, depuis le centre du monde ; plans : depuis leur coin, 32 carrés de
1600/3 (même calcul que tools/gen_donjon_cartes.lua pour les boss)."""
import sys, gzip, re

KINDS = {0: "porte", 1: "bouton", 2: "donneur de quête", 3: "coffre", 10: "à utiliser", 18: "autel (rituel)", 22: "lanceur de sort"}
C = 32 * 1600 / 3


def fields(row):
    out, cur, quoted, i = [], "", False, 0
    while i < len(row):
        ch = row[i]
        if quoted:
            if ch == "\\":
                cur += row[i:i + 2]; i += 2; continue
            if ch == "'":
                quoted = False
            cur += ch
        elif ch == "'":
            quoted = True; cur += ch
        elif ch == ",":
            out.append(cur.strip()); cur = ""
        else:
            cur += ch
        i += 1
    out.append(cur.strip())
    return out


def rows(text):
    depth, quoted, start, i = 0, False, None, 0
    while i < len(text):
        ch = text[i]
        if quoted:
            if ch == "\\":
                i += 2; continue
            if ch == "'":
                quoted = False
        elif ch == "'":
            quoted = True
        elif ch == "(":
            if depth == 0:
                start = i + 1
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                yield fields(text[start:i])
        i += 1


def main():
    maps = {int(x) for x in sys.argv[2:]}
    cols, table, ins = {}, None, None
    names, spawns = {}, []
    for line in gzip.open(sys.argv[1], "rt", encoding="utf8", errors="replace"):
        m = re.match(r"CREATE TABLE `(\w+)` \(", line)
        if m:
            table = m[1]; cols[table] = []; continue
        if table:
            m = re.match(r"\s+`(\w+)`", line)
            if m:
                cols[table].append(m[1])
            elif line.startswith(")"):
                table = None
            continue
        m = re.match(r"INSERT INTO `(\w+)`", line)
        if m:
            ins = m[1]
        if ins in ("gameobject", "gameobject_template") and (m or line.startswith("(")) and "(" in line:
            c = cols[ins]
            for v in rows(line[line.index("("):]):
                try:
                    if ins == "gameobject":
                        if int(v[c.index("map")]) in maps:
                            spawns.append((int(v[c.index("map")]), int(v[c.index("id")]), float(v[c.index("position_x")]),
                                           float(v[c.index("position_y")]), float(v[c.index("position_z")])))
                    else:
                        names[int(v[c.index("entry")])] = (int(v[c.index("type")]), v[c.index("name")].strip("'").replace("\\'", "'"))
                except (ValueError, IndexError):
                    pass
        if line.rstrip().endswith(";"):
            ins = None
    seen = set()
    for mp, entry, x, y, z in sorted(spawns):
        kind, name = names.get(entry, (None, ""))
        key = (entry, round(x), round(y))
        if kind not in KINDS or not name or name.startswith("Doodad") or key in seen:
            continue
        seen.add(key)
        print(f"{mp}\t{entry}\t{KINDS[kind]}\t{name}\t{C - y:.1f}\t{C - x:.1f}\t{z:.1f}")


if __name__ == "__main__":
    main()
