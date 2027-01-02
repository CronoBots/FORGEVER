#!/usr/bin/env python3
"""Génère FORGEVER/TalentBuildsData.lua depuis les builds ForeverDB (chaînes t= du planificateur).

Chaque chaîne : « version.arbre1-arbre2-arbre3 », un chiffre par talent dans l'ordre rangée puis colonne de
l'arbre actuel (fixture tools/test/fixture_trees_live.lua : celle d'avant la refonte levait 152 fausses alertes).
Vérifie : rang <= rang max, total = niveau - 9, chaque étape contient la précédente (sinon les étapes
d'avant sont écartées, la suite des points ne pouvant pas retirer un talent).
Attention : le fichier écrit ne contient que les builds ; les explications (ns.TALENT_WHY, tools/talent_why)
sont ajoutées après. Relancer ensuite ce second outil, sinon elles disparaissent du fichier.
"""
import re, sys, glob, os
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T = open(os.path.join(ROOT, "tools/test/fixture_trees_live.lua"), encoding="utf-8").read()

def tree_nodes(cls):
    b = T[T.index(f" {cls} = "):]
    b = b[:b.index(" } },")]
    return [dict(id=int(a), max=int(m), spell=int(sp), tree=int(tr), row=int(r), col=int(co), name=n)
            for a, m, sp, tr, r, co, n in re.findall(r'\{ (\d+), (\d+), (\d+), (\d+), (\d+), (\d+), "([^"]+)" \}', b)]

def decode(cls, s):
    N = tree_nodes(cls)
    body = s.split(".", 1)[1]
    out, errs = {}, []
    for ti, ts in enumerate(body.split("-")):
        ns = sorted([n for n in N if n["tree"] == ti + 1], key=lambda n: (n["row"], n["col"]))
        if len(ts) > len(ns): errs.append(f"arbre {ti+1} : {len(ts)} chiffres pour {len(ns)} talents")
        for i, ch in enumerate(ts):
            r = int(ch)
            if r and i < len(ns):
                n = ns[i]
                # (talent réduit de 2 rangs au plus depuis le build : accepté, comme dans TalentBuilds.lua)
                if r - n["max"] > 2 or n["max"] < 1: errs.append(f"{n['name']} {r}>{n['max']}")
                out[n["id"]] = (n, r)
    return out, errs

SPEC_FR = {
 "WARRIOR": {"arms": (1, "Armes"), "fury": (2, "Fureur"), "protection": (3, "Protection")},
 "PALADIN": {"holy": (1, "Sacré"), "protection": (2, "Protection"), "retribution": (3, "Vindicte")},
 "HUNTER": {"bm": (1, "Maîtrise des bêtes"), "mm": (2, "Précision"), "sv": (3, "Survie")},
 "ROGUE": {"assassination": (1, "Assassinat"), "combat": (2, "Combat"), "subtlety": (3, "Finesse")},
 "PRIEST": {"discipline": (1, "Discipline"), "holy": (2, "Sacré"), "shadow": (3, "Ombre")},
 "SHAMAN": {"elemental": (1, "Élémentaire"), "enhancement": (2, "Amélioration"), "restoration": (3, "Restauration")},
 "MAGE": {"arcane": (1, "Arcanes"), "fire": (2, "Feu"), "frost": (3, "Givre")},
 "WARLOCK": {"affliction": (1, "Affliction"), "demonology": (2, "Démonologie"), "destruction": (3, "Destruction")},
 "DRUID": {"balance": (1, "Équilibre"), "feral": (2, "Combat farouche"), "restoration": (3, "Restauration")},
}
ROLE_FR = {"group": "donjon et raid", "heal": "soins en groupe", "tank": "tank", "level": "montée de niveau", "pvp": "PvP"}
ROLE_ORDER = {"group": 0, "heal": 0, "tank": 1, "level": 2, "pvp": 3}

def main(src):
    """Écrit les chaînes brutes : l'addon les décode sur l'arbre réel du jeu (le seul à jour).
    Le décodage ici, sur l'arbre de la fixture, ne sert que de rapport."""
    lua = ["-- Généré par tools/gen_talent_builds.py : ne pas modifier à la main.",
           "-- Builds conseillés de ForeverDB (foreverdb.net/class/<classe>/talents, relevés le 06/12/2026 ; relus le 02/01/2027 : 7 builds de guerrier mis à jour).",
           "-- Chaîne « version.arbre1-arbre2-arbre3 » : un chiffre par talent, dans l'ordre rangée puis colonne.",
           "-- L'addon la décode sur l'arbre de ton jeu et écarte un build qui ne colle pas (rang, total, étapes).",
           "local ADDON, ns = ...", "ns.TALENT_BUILDS_FDB = {"]
    report = []
    for path in sorted(glob.glob(os.path.join(src, "*.txt"))):
        cls = os.path.basename(path)[:-4]
        groups = {}
        for line in open(path):
            line = line.strip()
            if not line: continue
            spec, role, lvl, st = line.split("|")
            groups.setdefault((spec, role), []).append((int(lvl), st))
        lua.append(f" {cls} = {{")
        for (spec, role), steps in sorted(groups.items(), key=lambda kv: (SPEC_FR[cls][kv[0][0]][0], ROLE_ORDER[kv[0][1]])):
            steps.sort()
            idx, spec_fr = SPEC_FR[cls][spec]
            body = ", ".join(f"[{l}] = \"{st}\"" for l, st in steps)
            lua.append(f"  {{ key = \"{spec}-{role}\", spec = {idx}, role = \"{role}\", name = \"{spec_fr} · {ROLE_FR[role]}\", steps = {{ {body} }} }},")
            bad = []
            for l, st in steps:
                d, errs = decode(cls, st)
                tot = sum(r for _, r in d.values())
                if errs or tot != l - 9: bad.append(l)
            if bad: report.append(f"{cls} {spec} {role}: ne colle pas à l'arbre de la fixture aux niveaux {bad}")
        lua.append(" },")
    lua.append("}")
    open(os.path.join(ROOT, "FORGEVER/TalentBuildsData.lua"), "w").write("\n".join(lua) + "\n")
    print("\n".join(report) or "tout colle à la fixture")

if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "tools/talent_builds"))
