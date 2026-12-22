"""Génère FORGEVER/TalentClassesData.lua : arbres de talents de toutes les classes (planificateur de la page Talents).

Source : talentsforever.com (données publiées sous licence CC BY 4.0, https://talentsforever.com/data.json), dans la
forme reprise par l'addon OneForAll - Forever (Smoergi, GPL-3.0-or-later) : TalentData.lua (arbre, rangée, colonne,
rangs, prérequis) et TalentSpellIDs.lua (sort de chaque talent, lu dans le client Forever) ; noms français des arbres
de Locales/frFR.lua. Les noms, icônes et descriptions des talents viennent du jeu (par le sort), dans sa langue.
Usage : python tools/gen_talent_classes.py [dossier de OneForAll]
"""
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gen_pet_catalog import locale, q  # noqa: E402

OFA = Path(sys.argv[1] if len(sys.argv) > 1 else
           r"C:/Users/vince/Documents/WOWFOREVER_sources/OneForAll-6.19.1")
OUT = Path(__file__).resolve().parent.parent / "FORGEVER" / "TalentClassesData.lua"
# Rangs changés par le jeu depuis cette source (TraitNodeEntry des fichiers du jeu, comparé à chaque nouveau build)
RANKS = {12962: 3}  # Volonté de fer (Guerrier, Protection) : 5 → 3, build 1.60.1.71542 du 18/12/2026
CHECKED = "1.60.1.71542 (2026-12-18)"
ORDER = ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"]


def main():
    fr = locale(OFA / "Locales" / "frFR.lua", "FLT.LOCALES.frFR")
    data = (OFA / "TalentData.lua").read_text(encoding="utf8")
    build = re.search(r'FLT\.TALENT_DATA_BUILD\s*=\s*"([^"]+)"', data).group(1)
    classes = {}
    for m in re.finditer(r'\[(\d+)\]\s*=\s*\{\s*token="(\w+)",\s*name="[^"]*",\s*trees=\{([^}]*)\},\s*talents=\{(.*?)\n\s*\}\s*\}', data, re.S):
        cid, token, trees, body = int(m.group(1)), m.group(2), m.group(3), m.group(4)
        tnames = re.findall(r'"([^"]+)"', trees)
        tal = []
        for t in re.finditer(r'\{(\d+),(\d+),(\d+),(\d+),"([^"]+)"(?:,"([^"]+)")?\}', body):
            tal.append((int(t.group(1)), int(t.group(2)), int(t.group(3)), int(t.group(4)), t.group(5), t.group(6)))
        classes[token] = (cid, tnames, tal)
    spells = {}
    sdata = (OFA / "TalentSpellIDs.lua").read_text(encoding="utf8")
    for m in re.finditer(r'\[(\d+)\]\s*=\s*\{[^\n]*\n(.*?)\n\s*\},', sdata, re.S):
        cid, body = int(m.group(1)), m.group(2)
        by = spells.setdefault(cid, {})
        for s in re.finditer(r'\[(\d+)\]\s*=\s*"([^"]+)"', body):
            # (le plus petit identifiant : le rang 1)
            name, sid = s.group(2), int(s.group(1))
            if name not in by or sid < by[name]:
                by[name] = sid
    out = [
        "local _, ns = ...",
        "",
        "-- Arbres de talents de toutes les classes (page Talents › Planifier). Généré par tools/gen_talent_classes.py :",
        "-- ne pas modifier à la main. Source : talentsforever.com (CC BY 4.0), dans la forme de OneForAll - Forever",
        f"-- (Smoergi, GPL-3.0-or-later). Version des arbres : {build}, revus sur {CHECKED}.",
        "-- Talent, dans l'ordre des codes de build (arbre, rangée, colonne) : { arbre, rangée, colonne, rangs, sort,",
        "--   « nom anglais », prérequis (numéro du talent dans cette liste) } ; noms affichés : ceux du jeu, par le sort.",
        f"ns.TALENT_CLASSES_BUILD = {q(CHECKED)}",
        "ns.TALENT_CLASSES = {",
    ]
    missing = 0
    for token in ORDER:
        cid, tnames, tal = classes[token]
        tal.sort(key=lambda t: (t[0], t[1], t[2]))
        index = {t[4]: i + 1 for i, t in enumerate(tal)}
        trees = ", ".join(q(fr.get(n, n) + "|" + n) for n in tnames)
        out.append(f"  {token} = {{ id = {cid}, trees = {{ {trees} }}, t = {{")
        for t in tal:
            sid = spells.get(cid, {}).get(t[4], 0)
            if not sid:
                missing += 1
            pre = index.get(t[5], 0) if t[5] else 0
            out.append(f"    {{ {t[0]}, {t[1]}, {t[2]}, {RANKS.get(sid, t[3])}, {sid}, {q(t[4])}, {pre} }},")
        out.append("  } },")
    out.append("}")
    OUT.write_text("\n".join(out) + "\n", encoding="utf8", newline="\n")
    n = sum(len(c[2]) for c in classes.values())
    print(f"{OUT.name} : {len(ORDER)} classes, {n} talents, {missing} sans sort")


if __name__ == "__main__":
    main()
