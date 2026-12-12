"""Génère FORGEVER/LevelWeightsData.lua : la forme des poids de stats pendant la montée de niveau (sous 60).

Source : Data/GearWeights.lua de l'addon OneForAll - Forever (Smoergi, GPL-3.0-or-later), elle-même tirée de
Geared Forever 1.4 (fistedwaffles05, GPL-3.0). Pour chaque arbre de talents : les poids « raid » (niveau 60) et des
points de passage { niveau, poids } ; FORGEVER garde ses propres poids au niveau 60 (simulations WoWSims) et n'en
prend que la forme : rapport niveau / raid de chaque stat, et ce qui compte en plus pendant la montée (Endurance,
Esprit…). Usage : python tools/gen_level_weights.py [chemin de GearWeights.lua]
"""
import re
import sys
from pathlib import Path

SRC = Path(sys.argv[1] if len(sys.argv) > 1 else
           r"C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/OneForAll/Data/GearWeights.lua")
OUT = Path(__file__).resolve().parent.parent / "FORGEVER" / "LevelWeightsData.lua"

# Stats de OneForAll → stats de FORGEVER (le DPS d'arme reste à 14 chez FORGEVER : règle du jeu, pas une estimation)
KEYS = {
    "agi": "AGI", "str": "STR", "sta": "STA", "int": "INT", "spi": "SPI", "ap": "AP", "rap": "RAP", "fap": "FAP",
    "crit": "CRIT", "hit": "HIT", "haste": "HASTE", "exp": "EXP", "armor": "ARMOR", "block": "BLOCK", "bv": "BLOCKVAL",
    "def": "DEF", "dodge": "DODGE", "parry": "PARRY", "heal": "HEAL", "sp": "SPDMG", "mp5": "MP5",
    "arcane": "SPARC", "fire": "SPFIRE", "frost": "SPFROST", "holy": "SPHOLY", "nature": "SPNAT", "shadow": "SPSHA",
}


def table(body):
    out = {}
    for k, v in re.findall(r"([a-z0-9]+)=(-?[\d.]+)", body):
        if k in KEYS:
            out[KEYS[k]] = float(v)
    return out


def lua(t):
    return "{ " + ", ".join(f"{k} = {('%g' % v)}" for k, v in sorted(t.items())) + " }"


def main():
    src = SRC.read_text(encoding="utf8")
    body = src[src.index("FLT.GEAR_WEIGHTS"):]
    classes = re.split(r"\n  ([A-Z]+) = \{\n", body)
    lines = [
        "local _, ns = ...",
        "",
        "-- Forme des poids de stats pendant la montée de niveau, par arbre de talents (ordre des onglets du jeu ; le druide a",
        "-- un 4e : Farouche en ours). Généré par tools/gen_level_weights.py d'après OneForAll - Forever (Smoergi,",
        "-- GPL-3.0-or-later), Data/GearWeights.lua, tirée de Geared Forever 1.4 (fistedwaffles05, GPL-3.0). Ne pas modifier",
        "-- à la main. raid : poids au niveau 60 ; k : { niveau, poids } ; lev : sans talents (avant le niveau 10).",
        "ns.LEVEL_WEIGHTS = {",
    ]
    for i in range(1, len(classes), 2):
        cls, block = classes[i], classes[i + 1]
        specs = re.findall(r'\{ name = "([^"]+)", raid = \{([^}]*)\}, curve = "([^"]+)" \}', block)
        curves = {}
        for name, cbody in re.findall(r'\["([^"]+)"\] = \{\n(.*?)\n      \},', block, re.S):
            curves[name] = [(int(lv), table(w)) for lv, w in re.findall(r"\{(\d+),\{([^}]*)\}\}", cbody)]
        lines.append(f"  {cls} = {{")
        for name, raid, curve in specs:
            keys = ", ".join(f"{{ {lv}, {lua(w)} }}" for lv, w in curves.get(curve, []))
            lines.append(f"    {{ raid = {lua(table(raid))}, k = {{ {keys} }} }}, -- {name}")
        if "Leveling" in curves:
            keys = ", ".join(f"{{ {lv}, {lua(w)} }}" for lv, w in curves["Leveling"])
            lines.append(f"    lev = {{ {keys} }},")
        lines.append("  },")
    lines.append("}")
    OUT.write_text("\n".join(lines) + "\n", encoding="utf8", newline="\n")
    print(f"{OUT.name} : {len(classes) // 2} classes")


if __name__ == "__main__":
    main()
