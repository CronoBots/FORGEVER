"""Génère FORGEVER/TalentClassesData.lua : arbres de talents de toutes les classes (planificateur de la page Talents).

Source : talentsforever.com (données publiées sous licence CC BY 4.0, https://talentsforever.com/data.json), dans la
forme reprise par l'addon OneForAll - Forever (Smoergi, GPL-3.0-or-later) : TalentData.lua (arbre, rangée, colonne,
rangs, prérequis) et TalentSpellIDs.lua (sort de chaque talent, lu dans le client Forever) ; noms français des arbres
de Locales/frFR.lua. Les noms, icônes et descriptions des talents viennent du jeu (par le sort), dans sa langue.
Le sort de chaque talent est ensuite repris de tools/talent_sources/trees.txt (arbres de WoWSims Forever, les mêmes que
ceux du consensus), case par case (classe, arbre, rangée, colonne) : la table de sorts par nom donnait un mauvais sort à
11 talents (homonymes, talents renommés : « Dreamstate » portait le sort de « Moonfury », 24/12/2026). Le générateur
s'arrête si une case manque dans trees.txt, si les rangs diffèrent, ou si un sort n'est pas dans SpellName.csv du jeu.
Usage : python tools/gen_talent_classes.py [dossier de OneForAll] [dossier wago_csv]
"""
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gen_pet_catalog import locale, q  # noqa: E402

OFA = Path(sys.argv[1] if len(sys.argv) > 1 else
           r"C:/Users/vince/Documents/WOWFOREVER_sources/OneForAll-6.19.1")
WAGO = Path(sys.argv[2] if len(sys.argv) > 2 else r"C:/Users/vince/Documents/WOWFOREVER_sources/wago_csv")
OUT = Path(__file__).resolve().parent.parent / "FORGEVER" / "TalentClassesData.lua"
# Rangs changés par le jeu depuis cette source (TraitNodeEntry des fichiers du jeu, comparé à chaque nouveau build)
RANKS = {12962: 3}  # Volonté de fer (Guerrier, Protection) : 5 → 3, build 1.60.1.71542 du 18/12/2026
CHECKED = "1.60.1.71619 (2026-12-23)"
ORDER = ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"]


def tree_spells():
    """(classe, arbre, rangée, colonne) -> (sort, rangs), numérotés comme dans l'addon (à partir de 1)."""
    out = {}
    for line in (Path(__file__).resolve().parent / "talent_sources" / "trees.txt").read_text(encoding="utf8").splitlines():
        if not line or line.startswith("#"): continue
        f = line.split("|")
        out[(f[0], int(f[1]), int(f[2]) + 1, int(f[3]) + 1)] = (int(f[4]), int(f[6]), f[8])
    return out


def known_spells():
    import csv
    p = WAGO / "SpellName.csv"
    if not p.exists(): return None
    return {int(r["ID"]) for r in csv.DictReader(open(p, encoding="utf8"))}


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
    ref, known, fixed, errors = tree_spells(), known_spells(), [], []
    for token in ORDER:
        cid, tnames, tal = classes[token]
        tal.sort(key=lambda t: (t[0], t[1], t[2]))
        index = {t[4]: i + 1 for i, t in enumerate(tal)}
        trees = ", ".join(q(fr.get(n, n) + "|" + n) for n in tnames)
        out.append(f"  {token} = {{ id = {cid}, trees = {{ {trees} }}, t = {{")
        for t in tal:
            sid = spells.get(cid, {}).get(t[4], 0)
            r = ref.get((token, t[0], t[1], t[2]))
            if not r:
                errors.append(f"{token} {t[0]}/{t[1]}/{t[2]} « {t[4]} » : case absente de trees.txt")
            else:
                if r[0] != sid: fixed.append(f"{token} {t[0]}/{t[1]}/{t[2]} « {t[4]} » : {sid} → {r[0]} ({r[2]})")
                sid = r[0]
                if r[1] != RANKS.get(sid, t[3]): errors.append(f"{token} « {t[4]} » : {RANKS.get(sid, t[3])} rangs ici, {r[1]} dans trees.txt")
            if known is not None and sid not in known: errors.append(f"{token} « {t[4]} » : sort {sid} absent de SpellName.csv")
            if not sid:
                missing += 1
            pre = index.get(t[5], 0) if t[5] else 0
            out.append(f"    {{ {t[0]}, {t[1]}, {t[2]}, {RANKS.get(sid, t[3])}, {sid}, {q(t[4])}, {pre} }},")
        out.append("  } },")
    out.append("}")
    for x in fixed: print("sort repris de trees.txt :", x)
    if errors or missing:
        sys.exit("ARRÊT : " + " ; ".join(errors or ["talent sans sort"]))
    OUT.write_text("\n".join(out) + "\n", encoding="utf8", newline="\n")
    n = sum(len(c[2]) for c in classes.values())
    print(f"{OUT.name} : {len(ORDER)} classes, {n} talents, {missing} sans sort")


if __name__ == "__main__":
    main()
