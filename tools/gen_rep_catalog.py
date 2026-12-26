"""Génère FORGEVER_Quetes/ReputationsData.lua : les factions de WoW Forever, leurs intendants et ce qu'ils vendent à chaque rang
(page Persos › Réputations).

Source : Data/Armory.lua de l'addon OneForAll - Forever (Smoergi, GPL-3.0-or-later), FLT.ARMORY_REPUTATION, tirée de
Wowhead Forever (objets, rangs, vendeurs) et de QuestieDB (positions des vendeurs). Noms des factions, des objets et des
PNJ : ceux du jeu, dans sa langue (le nom anglais ne sert que tant que le jeu ne l'a pas donné).
Usage : python tools/gen_rep_catalog.py [chemin de Armory.lua]
"""
import re
import sys
from pathlib import Path

SRC = Path(sys.argv[1] if len(sys.argv) > 1 else
           r"C:/Users/vince/Documents/WOWFOREVER_sources/OneForAll-6.19.1/Data/Armory.lua")
OUT = Path(__file__).resolve().parent.parent / "FORGEVER_Quetes" / "ReputationsData.lua"
KIND = {"gear": "g", "recipe": "r", "other": "o"}


def q(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def split_top(s):
    """Découpe « {..},{..} » en morceaux de premier niveau."""
    out, depth, cur = [], 0, ""
    for ch in s:
        if ch == "{":
            depth += 1
            if depth == 1:
                cur = ""
                continue
        elif ch == "}":
            depth -= 1
            if depth == 0:
                out.append(cur)
                continue
        if depth >= 1:
            cur += ch
    return out


def main():
    src = SRC.read_text(encoding="utf8")
    body = src[src.index("FLT.ARMORY_REPUTATION"):]
    out = [
        "local ADDON, ns = \"FORGEVER\", FORGEVER_NS -- (module Quêtes et réputations : la table partagée de FORGEVER, Data.lua)",
        "",
        "-- Factions de WoW Forever, leurs intendants et ce qu'ils vendent à chaque rang (page Persos › Réputations).",
        "-- Généré par tools/gen_rep_catalog.py d'après OneForAll - Forever (Smoergi, GPL-3.0-or-later), Data/Armory.lua",
        "-- (Wowhead Forever, QuestieDB). Ne pas modifier à la main. Noms : ceux du jeu ; « en » tant que le jeu ne l'a pas donné.",
        "-- { id = faction, en, side = A|H, st = 0 pas encore dans Forever, v = { { pnj, carte, x, y, en } },",
        "--   i = { { objet, rang (4 neutre · 5 amical · 6 honoré · 7 révéré · 8 exalté), g|r|o (équipement, recette, autre) } } }",
        "ns.REP_CATALOG = {",
    ]
    n = 0
    for line in body.splitlines():
        m = re.match(r"\s*\{id=(\d+), n=\"([^\"]*)\", st=(\d)(.*)$", line)
        if not m:
            continue
        fid, en, st, rest = int(m.group(1)), m.group(2), int(m.group(3)), m.group(4)
        side = re.search(r'side="([AH])"', rest)
        vpart = rest[rest.index("v={") + 3:rest.index("}, i={")] if "v={" in rest else ""
        ipart = rest[rest.index("i={") + 3:] if "i={" in rest else ""
        vendors = []
        for v in split_top(vpart):
            f = re.match(r'(\d+),"((?:[^"\\]|\\.)*)"(?:,(\d+),([\d.]+),([\d.]+))?', v)
            if f:
                vendors.append("{ " + ", ".join([f.group(1), f.group(3) or "0", f.group(4) or "0", f.group(5) or "0", q(f.group(2))]) + " }")
        items = []
        for it in split_top(ipart):
            f = re.match(r'(\d+),(?:"(?:[^"\\]|\\.)*"|nil),(?:"[^"]*"|nil),(\d+),(?:"[^"]*"|\d+),(\d+),"(\w+)"', it)
            if f:
                # (rang de OneForAll : 4 amical … 7 exalté, un cran sous celui du jeu : 5 amical … 8 exalté)
                items.append(f"{{ {f.group(1)}, {int(f.group(3)) + 1}, \"{KIND.get(f.group(4), 'o')}\" }}")
        parts = [f"id = {fid}", f"en = {q(en)}"]
        if side:
            parts.append(f'side = "{side.group(1)}"')
        if st == 0:
            parts.append("st = 0")
        parts.append("v = { " + ", ".join(vendors) + " }")
        parts.append("i = { " + ", ".join(items) + " }")
        out.append("  { " + ", ".join(parts) + " },")
        n += 1
    out.append("}")
    OUT.write_text("\n".join(out) + "\n", encoding="utf8", newline="\n")
    print(f"{OUT.name} : {n} factions")


if __name__ == "__main__":
    main()
