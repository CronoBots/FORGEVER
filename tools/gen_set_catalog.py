"""Génère FORGEVER/EnsemblesData.lua : tous les ensembles d'objets de WoW Forever (page Équipement › Ensembles).

Source : Data/Armory.lua de l'addon OneForAll - Forever (Smoergi, GPL-3.0-or-later), tirée des tables du client WoW
Forever (wago.tools), de Wowhead Forever et de QuestieDB. On n'en garde que les faits : pièces, classes, type d'armure,
paliers des bonus, origine et disponibilité. Les noms et le texte des bonus viennent du jeu, dans sa langue.
Usage : python tools/gen_set_catalog.py [chemin de Armory.lua]
"""
import re
import sys
from pathlib import Path

SRC = Path(sys.argv[1] if len(sys.argv) > 1 else
           r"C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/OneForAll/Data/Armory.lua")
OUT = Path(__file__).resolve().parent.parent / "FORGEVER" / "EnsemblesData.lua"

# Origine en français (noms des instances : ceux du jeu en français)
SUB = {
    "Alcaz Prison": "Prison d'Alcaz", "Arathi Basin reputation": "Réputation du bassin Arathi",
    "Blackrock Depths": "Profondeurs de Rochenoire", "Blacksmithing": "Forge", "City of Dalaran": "Cité de Dalaran",
    "Dungeon Set 1": "Ensemble de donjon 1", "Dungeon Set 2": "Ensemble de donjon 2",
    "Forever Tier 1": "Palier 1 de Forever", "Forever": "Forever", "Krol'dok Stronghold": "Bastion Krol'dok",
    "Leatherworking": "Travail du cuir", "Lower Blackrock Spire": "Pic Rochenoire inférieur",
    "Molten Core and world bosses": "Cœur du Magma et boss du monde", "Onyxia's Lair": "Repaire d'Onyxia",
    "Rank 12-13 (epic)": "Rangs 12 et 13 (épique)", "Rank 14 weapons": "Armes du rang 14",
    "Rank 7-10 (rare)": "Rangs 7 à 10 (rare)", "Ruins of Ahn'Qiraj": "Ruines d'Ahn'Qiraj",
    "Ruins of Lordaeron": "Ruines de Lordaeron",
    "Scarlet Monastery: Cathedral, Scarlet Monastery: Graveyard": "Monastère Écarlate : cathédrale et cimetière",
    "Scholomance": "Scholomance", "Scourge Invasion": "Invasion du Fléau",
    "Silithus (Twilight's Hammer)": "Silithus (Marteau du crépuscule)", "Stratholme: Living": "Stratholme (côté vivant)",
    "Tailoring": "Couture", "Temple of Ahn'Qiraj": "Temple d'Ahn'Qiraj", "The Deadmines": "Les Mortemines",
    "Tier 1 - Molten Core": "Palier 1 · Cœur du Magma", "Tier 2 - Blackwing Lair": "Palier 2 · Repaire de l'Aile noire",
    "Tier 3 - Naxxramas": "Palier 3 · Naxxramas", "Timbermaw Hold": "Réputation des Grumegueules",
    "Upper Blackrock Spire": "Pic Rochenoire supérieur",
    "Upper Blackrock Spire, Lower Blackrock Spire": "Pic Rochenoire supérieur et inférieur",
    "Wailing Caverns": "Cavernes des Lamentations", "Zul'Gurub": "Zul'Gurub",
}
VAR = {"Balance": "Équilibre", "Elemental": "Élémentaire", "Enhancement DPS": "Amélioration", "Feral DPS": "Farouche (dégâts)",
       "Feral Tank": "Farouche (tank)", "Healer": "Soins", "Holy": "Sacré", "Melee DPS": "Mêlée", "Protection": "Protection",
       "Restoration": "Restauration", "Retribution": "Vindicte", "Shadow": "Ombre"}
ARM = {"Cloth": 1, "Leather": 2, "Mail": 3, "Plate": 4}
# Groupes sans numéro d'ensemble du jeu (armes du rang 14) : leur nom
NAME = {90001: "Armes de Grand seigneur de guerre", 90002: "Armes de Grand maréchal"}


def q(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    src = SRC.read_text(encoding="utf8")
    body = src[src.index("FLT.ARMORY_SETS"):src.index("FLT.ARMORY_REPUTATION")]
    out = [
        "local _, ns = ...",
        "",
        "-- Tous les ensembles d'objets de WoW Forever (page Équipement › Ensembles). Généré par tools/gen_set_catalog.py",
        "-- d'après OneForAll - Forever (Smoergi, GPL-3.0-or-later), Data/Armory.lua (tables du client sur wago.tools,",
        "-- Wowhead Forever, QuestieDB). Ne pas modifier à la main. Noms et bonus : ceux du jeu, dans sa langue.",
        "-- { id, g = raid|dungeon|pvp|crafted|world, sub = origine, var = version (spé), cls = classes, arm = 1 tissu…4 plaques,",
        "--   side = A|H, st = 1 obtenable · 2 source pas encore connue · 0 pas encore dans Forever, lv, bt = paliers des bonus,",
        "--   i = pièces, name = nom quand le jeu n'en a pas }",
        "ns.SET_CATALOG = {",
    ]
    n = 0
    for line in body.splitlines():
        m = re.match(r"\s*\{id=(\d+), n=\"([^\"]*)\"(.*)$", line)
        if not m:
            continue
        sid, rest = int(m.group(1)), m.group(3)
        g = re.search(r'g="(\w+)"', rest).group(1)
        st = int(re.search(r"st=(\d)", rest).group(1))
        sub = re.search(r'sub="([^"]*)"', rest)
        sub = SUB.get(sub.group(1), sub.group(1)) if sub else ""
        var = re.search(r'var="([^"]*)"', rest)
        side = re.search(r'side="([AH])"', rest)
        arm = re.search(r'arm="(\w+)"', rest)
        lv = re.search(r"lv=(\d+)", rest)
        cls = re.search(r"cls=\{([^}]*)\}", rest)
        cls = ",".join(re.findall(r'"(\w+)"', cls.group(1))) if cls else ""
        bt = sorted({int(x) for x in re.findall(r"\{(\d+),\"", rest.split("i={{")[0])})
        items = [int(x) for x in re.findall(r"\{(\d+),(?:\"|nil)", "i={{" + rest.split("i={{", 1)[1])] if "i={{" in rest else []
        parts = [f"id = {sid}", f'g = "{g}"', f"st = {st}"]
        if sub:
            parts.append(f"sub = {q(sub)}")
        if var:
            parts.append(f"var = {q(VAR.get(var.group(1), var.group(1)))}")
        if cls:
            parts.append(f'cls = "{cls}"')
        if arm:
            parts.append(f"arm = {ARM[arm.group(1)]}")
        if side:
            parts.append(f'side = "{side.group(1)}"')
        if lv:
            parts.append(f"lv = {lv.group(1)}")
        if bt:
            parts.append("bt = { " + ", ".join(map(str, bt)) + " }")
        if sid in NAME:
            parts.append(f"name = {q(NAME[sid])}")
        parts.append("i = { " + ", ".join(map(str, items)) + " }")
        out.append("  { " + ", ".join(parts) + " },")
        n += 1
    out.append("}")
    OUT.write_text("\n".join(out) + "\n", encoding="utf8", newline="\n")
    missing = sorted({s for s in re.findall(r'sub="([^"]*)"', body)} - set(SUB))
    print(f"{OUT.name} : {n} ensembles" + (f" ; origines sans traduction : {missing}" if missing else ""))


if __name__ == "__main__":
    main()
