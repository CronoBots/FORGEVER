# Chances de butin des objets de quête : tables de QuestieDB (GPL-3.0) -> FORGEVER_Quetes/ConfortButinQuetesData.lua
# Deux relevés, comme dans QuestieDB : ses corrections faites à la main d'abord, puis la base des serveurs CMaNGOS, puis
# les observations de Wowhead (plus basses quand le monstre a aussi été tué par des joueurs sans la quête). Seuls les
# monstres de ns.CONFORT_QUEST_DROPS (ConfortQuetesData.lua) y figurent.
# Fichiers à prendre dans le dépôt Questie/Questie-db, dossier support/Forever/DropTables : classicItemDrops.lua et
# itemDropCorrections.lua.
# Usage : python -X utf8 tools/gen_quest_drops.py dossier
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PINS = os.path.join(ROOT, "FORGEVER_Quetes", "ConfortQuetesData.lua")
OUT = os.path.join(ROOT, "FORGEVER_Quetes", "ConfortButinQuetesData.lua")


def table(text):
    out, cur = {}, None
    for line in text.split("\n"):
        m = re.match(r"\s*\[(\d+)\] = \{", line)
        if m:
            cur = out.setdefault(int(m.group(1)), {})
            continue
        m = re.match(r"\s*\[(\d+)\] = (-?[\d.]+|DropKeys\.\w+)", line)
        if m and cur is not None:
            v = m.group(2)
            cur[int(m.group(1))] = v[9:] if v.startswith("DropKeys.") else abs(float(v))
    return out


def ranges(ids):
    out, ids = [], sorted(ids)
    i = 0
    while i < len(ids):
        j = i
        while j + 1 < len(ids) and ids[j + 1] == ids[j] + 1:
            j += 1
        out.append(str(ids[i]) if i == j else "%d-%d" % (ids[i], ids[j]))
        i = j + 1
    return ",".join(out)


def main():
    folder = sys.argv[1]
    text = open(os.path.join(folder, "classicItemDrops.lua"), encoding="utf-8").read()
    source = {}
    for name in ("wowheadData", "cmangosData"):
        m = re.search(r"QuestieClassicItemDrops\.%s = \[\[return (.*?)\]\]" % name, text, re.S)
        source[name] = table(m.group(1))
    fixes = open(os.path.join(folder, "itemDropCorrections.lua"), encoding="utf-8").read()
    fixes = table(re.search(r"QuestieItemDropCorrections\.Era = \{(.*?)\n\}", fixes, re.S).group(1))

    pins = open(PINS, encoding="utf-8").read()
    want = {}
    for m in re.finditer(r'\[\d+\] = "([^"]+)"', pins[pins.index("ns.CONFORT_QUEST_DROPS"):]):
        for part in m.group(1).split(";"):
            item, npcs = part.split(":")
            for r in npcs.split(","):
                a, _, b = r.partition("-")
                want.setdefault(int(item), set()).update(range(int(a), int(b or a) + 1))

    def chance(item, npc):
        fix = fixes.get(item, {}).get(npc)
        wow, mangos = source["wowheadData"].get(item, {}).get(npc), source["cmangosData"].get(item, {}).get(npc)
        if isinstance(fix, float):
            return fix
        if fix == "WOWHEAD":
            return wow
        if fix == "CMANGOS":
            return mangos
        return mangos if mangos else wow

    rows, pairs = {}, 0
    for item in want:
        groups = {}
        for npc in want[item]:
            p = chance(item, npc)
            if not p or p > 100:
                continue
            # Assez précis pour choisir quoi tuer : entier à partir de 1 %, un chiffre après la virgule en dessous
            p = round(p) if p >= 1 else max(0.1, round(p, 1))
            groups.setdefault(p, []).append(npc)
            pairs += 1
        if groups:
            rows[item] = ";".join("%g:%s" % (p, ranges(groups[p])) for p in sorted(groups, reverse=True))
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("local _, ns = ...\n\n-- Chance, en pour cent, qu'un monstre donne un objet de quête. Source : QuestieDB (GPL-3.0), d'après CMaNGOS et Wowhead.\n"
                "-- Généré par tools/gen_quest_drops.py, ne pas modifier à la main. [objet] = \"chance:monstres;chance:monstres\" (12-15 : de 12 à 15)\n"
                "ns.CONFORT_DROP_CHANCES = {\n")
        line = " "
        for item in sorted(rows):
            s = ' [%d]="%s",' % (item, rows[item])
            if len(line) + len(s) > 180 and line.strip():
                f.write(line + "\n")
                line = " "
            line += s
        f.write(line + "\n}\n")
    total = sum(map(len, want.values()))
    print("%s : %d octets ; %d objets sur %d, %d couples objet et monstre sur %d" % (OUT, os.path.getsize(OUT), len(rows), len(want), pairs, total))


main()
