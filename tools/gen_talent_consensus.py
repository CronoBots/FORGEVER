#!/usr/bin/env python3
"""Consensus des builds de talents : comme le consensus des équipements (gen_consensus.py), on compare les guides
fiables et on garde, point par point, ce qui revient le plus souvent.

Sources (tools/talent_sources/*.txt, un build principal par spécialisation et par guide, relevé du 10/12/2026) :
Icy Veins, Wowhead, Method, Warcraft Tavern, WoWSims Forever (simulateur), plus ForeverDB (tools/talent_builds).
Chaque build est décodé sur les arbres actuels du jeu puis vérifié : rangs, 40 à 51 points,
paliers de points et prérequis. Un build qui ne passe pas est écarté (rapport).

Consensus d'une spécialisation : chaque guide « vote » pour chacun de ses points (talent T au rang r). On cherche le
build légal de 51 points qui recoupe le plus de votes (pose gloutonne du point permis le plus voté, puis échanges
tant qu'ils gagnent des votes). Égalités : le choix du guide le plus proche de l'avis général, puis l'arbre de la
spécialisation. C'est aussi le build qui a, en moyenne, le plus de points en commun avec les guides.

Arbres : tools/talent_sources/trees.txt (arbres actuels d'après WoWSims Forever ; la fixture 1.60.1 des tests est
antérieure à la refonte des talents). Écrit FORGEVER/TalentConsensusData.lua (talents par sort, comme dans le jeu)
et affiche le rapport.
"""
import os, re, sys
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools", "talent_sources")

POINTS = 51
MIN_POINTS = 40

SOURCES = [  # nom affiché, fichier
    ("Icy Veins", "icyveins"), ("Wowhead", "wowhead"), ("Method", "method"),
    ("Warcraft Tavern", "warcrafttavern"), ("WoWSims", "wowsims"),
]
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


def load_class(cls):
    """Arbres à jour (tools/talent_sources/trees.txt, d'après WoWSims Forever). Talent repéré par son sort (rang 1),
    comme dans le jeu. Palier : 5 points par rangée au-dessus ; prérequis : talent à son rang max."""
    nodes = []
    for line in open(os.path.join(SRC, "trees.txt"), encoding="utf-8"):
        if line.startswith("#"): continue
        c, tr, r, co, sp, df, mx, pre, name = line.rstrip("\n").split("|")
        if c != cls: continue
        nodes.append(dict(id=int(sp), tree=int(tr), row=int(r), col=int(co), spell=int(sp), defn=int(df), max=int(mx),
                          gate=int(r) * 5, pre=tuple(map(int, pre.split(","))) if pre else None, name=name))
    bypos = {(n["tree"], n["row"], n["col"]): n for n in nodes}
    byid = {n["id"]: n for n in nodes}
    assert len(byid) == len(nodes), f"{cls} : sort en double"
    prereq = defaultdict(list)
    for n in nodes:
        if n["pre"]: prereq[n["id"]].append(bypos[(n["tree"],) + n["pre"]]["id"])
    order = {t: sorted([n for n in nodes if n["tree"] == t], key=lambda n: (n["row"], n["col"])) for t in (1, 2, 3)}
    method = {}
    for line in open(os.path.join(SRC, "method_nodes.txt"), encoding="utf-8"):
        c, pairs = line.strip().split("=", 1)
        if c == cls:
            bydef = {n["defn"]: n for n in nodes}
            method = {int(a): bydef[int(d)]["id"] for a, d in (p.split(":") for p in pairs.split(",")) if int(d) in bydef}
    return dict(nodes=nodes, byid=byid, order=order, prereq=prereq, method=method, bypos=bypos,
                byspell={n["spell"]: n for n in nodes})


# --- Décodage des formats des guides -> { nœud: rang } ---
def dec_digits(C, code):
    out = {}
    body = code.split(".", 1)[1] if "." in code else code
    for ti, part in enumerate(body.split("-")):
        if ti > 2 and part: raise ValueError("plus de 3 arbres")
        ns = C["order"].get(ti + 1, [])
        if len(part) > len(ns): raise ValueError(f"arbre {ti+1} : {len(part)} chiffres pour {len(ns)} talents")
        for i, ch in enumerate(part):
            if ch != "0": out[ns[i]["id"]] = int(ch)
    return out


# Talent renommé par le jeu, resté sur la même case avec autant de rangs : ancien sort -> sort actuel
RENAMED = {16896: 408258}  # Druide, Équilibre rangée 6 : Moonfury devenue Dreamstate (Icy Veins)


def dec_spells(C, code):
    out = {}
    for it in code.split(","):
        s, r = it.split(":")
        n = C["byspell"].get(RENAMED.get(int(s), int(s)))
        if not n: raise ValueError(f"sort {s} absent de l'arbre")
        out[n["id"]] = int(r)
    return out


def dec_nodes(C, code):
    """Method : nœud du jeu -> définition (method_nodes.txt) -> talent."""
    out = {}
    for it in code.split(","):
        a, r = it.split(":")
        if int(a) not in C["method"]: raise ValueError(f"nœud {a} inconnu")
        out[C["method"][int(a)]] = int(r)
    return out


def dec_wt(C, code):
    """Warcraft Tavern : lettre A/B/C = arbre, puis un caractère par point (base 36) = case rangée*4 + colonne."""
    out, tree = defaultdict(int), None
    for ch in code:
        if ch in "ABC": tree = "ABC".index(ch) + 1; continue
        k = int(ch, 36)
        n = C["bypos"].get((tree, k // 4, k % 4))
        if not n: raise ValueError(f"case {ch} de l'arbre {tree} vide")
        out[n["id"]] += 1
    return dict(out)


DECODERS = {"digits": dec_digits, "spells": dec_spells, "nodes": dec_nodes, "wt": dec_wt}


# --- Règles de l'arbre ---
def check(C, build, points=POINTS):
    """Problèmes d'un build complet : rang max, total, paliers (points posés plus haut dans l'arbre), prérequis."""
    errs = []
    tot = sum(build.values())
    if tot != points: errs.append(f"{tot} points")
    for a, r in build.items():
        n = C["byid"][a]
        if r > n["max"]: errs.append(f"{n['name']} {r}/{n['max']}")
        below = sum(rr for b, rr in build.items() if C["byid"][b]["tree"] == n["tree"] and C["byid"][b]["gate"] < n["gate"])
        if below < n["gate"]: errs.append(f"{n['name']} : {below}/{n['gate']} points avant")
        for p in C["prereq"][a]:
            if build.get(p, 0) < C["byid"][p]["max"]: errs.append(f"{n['name']} sans {C['byid'][p]['name']} au max")
    return errs


def can_add(C, build, a):
    n = C["byid"][a]
    r = build.get(a, 0) + 1
    if r > n["max"]: return False
    below = sum(rr for b, rr in build.items() if C["byid"][b]["tree"] == n["tree"] and C["byid"][b]["gate"] < n["gate"])
    if below < n["gate"]: return False
    return all(build.get(p, 0) >= C["byid"][p]["max"] for p in C["prereq"][a])


def score(build, votes):
    return sum(votes.get((a, r), 0) for a, rk in build.items() for r in range(1, rk + 1))


def consensus(C, spec, builds):
    """builds : [(nom, {nœud: rang})]. Rend le build légal de 51 points qui recoupe le plus de votes."""
    votes = defaultdict(int)
    for _, b in builds:
        for a, rk in b.items():
            for r in range(1, rk + 1): votes[(a, r)] += 1
    # Guide le plus proche de l'avis général : départage les égalités
    def overlap(x, y): return sum(min(r, y.get(a, 0)) for a, r in x.items())
    medoid = max(builds, key=lambda nb: sum(overlap(nb[1], o) for _, o in builds))[1]

    def key(a, r):
        n = C["byid"][a]
        return (votes.get((a, r), 0), 1 if medoid.get(a, 0) >= r else 0, 1 if n["tree"] == spec else 0, -n["row"], -n["col"])

    cur = {}
    for _ in range(POINTS):
        cands = [a for a in C["byid"] if can_add(C, cur, a)]
        a = max(cands, key=lambda a: key(a, cur.get(a, 0) + 1))
        cur[a] = cur.get(a, 0) + 1
    # Échanges : retirer un point (sans casser l'arbre) pour en poser un plus voté
    improved = True
    while improved:
        improved = False
        base = score(cur, votes)
        tops = sorted([a for a in cur], key=lambda a: key(a, cur[a]))
        for a in tops:
            trial = dict(cur)
            trial[a] -= 1
            if trial[a] == 0: del trial[a]
            if check(C, trial, POINTS - 1): continue
            best = None
            for b in C["byid"]:
                if b == a or not can_add(C, trial, b): continue
                t2 = dict(trial); t2[b] = t2.get(b, 0) + 1
                if check(C, t2): continue
                gain = score(t2, votes) - base
                if gain > 0 and (best is None or gain > best[0]): best = (gain, t2)
            if best:
                cur, improved = best[1], True
                break
    return cur, votes, medoid


def write_fixture(classes):
    """tools/test/fixture_trees_live.lua : arbres actuels au format de fixture_trees.lua (nœud du jeu, rangs max,
    sort, arbre, rangée, colonne, nom ; paliers ; prérequis), pour tester le consensus sur l'arbre d'aujourd'hui."""
    out = ["-- Généré par tools/gen_talent_consensus.py : arbres de talents actuels (tools/talent_sources/trees.txt, d'après",
           "-- WoWSims Forever ; nœuds du jeu relevés sur Method). Même format que fixture_trees.lua (client 1.60.1, avant la",
           "-- refonte des talents) : nœud, rangs max, sort, arbre, rangée, colonne, nom anglais.", "return {"]
    for cls in sorted(classes):
        C = classes[cls]
        node = {t: a for a, t in C["method"].items()}
        miss = [n["name"] for n in C["nodes"] if n["id"] not in node]
        assert not miss, f"{cls} : nœud du jeu inconnu pour {miss}"
        out.append(f" {cls} = {{ nodes = {{")
        for t in (1, 2, 3):
            for n in C["order"][t]:
                out.append(f'  {{ {node[n["id"]]}, {n["max"]}, {n["spell"]}, {t}, {n["row"] + 1}, {n["col"] + 1}, "{n["name"]}" }},')
        out.append(" }, gates = {")
        for t in (1, 2, 3):
            for n in C["order"][t]:
                if n["gate"]: out.append(f'  [{node[n["id"]]}] = {n["gate"]},')
        out.append(" }, edges = {")
        for n in C["nodes"]:
            for p in C["prereq"][n["id"]]: out.append(f"  {{ {node[p]}, {node[n['id']]} }},")
        out.append(" } },")
    out.append("}")
    with open(os.path.join(ROOT, "tools/test/fixture_trees_live.lua"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out) + "\n")


def read_sources():
    rows = defaultdict(list)  # (classe, seau) -> [(source, titre, fmt, code, url)]
    for label, f in SOURCES:
        for line in open(os.path.join(SRC, f + ".txt"), encoding="utf-8"):
            line = line.rstrip("\n")
            if not line: continue
            cls, bucket, title, fmt, code, url = line.split("|")
            rows[(cls, bucket)].append((label, title, fmt, code, url))
    for path in sorted(os.listdir(os.path.join(ROOT, "tools/talent_builds"))):
        cls = path[:-4]
        for line in open(os.path.join(ROOT, "tools/talent_builds", path), encoding="utf-8"):
            p = line.strip().split("|")
            if len(p) == 4 and p[1] in ("group", "heal", "tank") and p[2] == "60":
                rows[(cls, p[0] + "-" + p[1])].append(("ForeverDB", "build " + p[1] + " niveau 60", "digits", p[3],
                    "https://foreverdb.net/class/" + cls.capitalize() + "/talents"))
    return rows


def main():
    rows = read_sources()
    classes = {}
    lua = ["-- Généré par tools/gen_talent_consensus.py : ne pas modifier à la main.",
           "-- Consensus des builds de talents : un build principal par spécialisation dans chaque guide (Icy Veins, Wowhead,",
           "-- Method, Warcraft Tavern, WoWSims Forever, ForeverDB ; relevé du 10/12/2026, détail dans tools/talent_sources).",
           "-- build : le build de 51 points qui recoupe le plus de points avec les guides, « sort:rang » (sort du rang 1, comme",
           "-- dans le jeu), dans l'ordre de pose. votes : « sort:n », combien de guides prennent ce talent au rang du build (au",
           "-- moins 1 point s'il n'est pas pris). n : guides retenus. agree : points communs moyens avec chaque guide, en %.",
           "local ADDON, ns = ...", "ns.TALENT_CONSENSUS = {"]
    report = []
    by_class = defaultdict(list)
    for (cls, bucket) in rows: by_class[cls].append(bucket)
    for cls in sorted(by_class):
        C = classes.setdefault(cls, load_class(cls))
        lua.append(f" {cls} = {{")
        def bkey(bk):
            sp, role = bk.rsplit("-", 1)
            return (SPEC_FR[cls][sp][0], role)
        for bucket in sorted(by_class[cls], key=bkey):
            sp, role = bucket.rsplit("-", 1)
            spec = SPEC_FR[cls][sp][0]
            ok, names = [], []
            for label, title, fmt, code, url in rows[(cls, bucket)]:
                try:
                    b = DECODERS[fmt](C, code)
                except ValueError as e:
                    report.append(f"  écarté {cls} {bucket} {label} : {e}"); continue
                errs = check(C, b, sum(b.values()))
                tot = sum(b.values())
                # Un guide peut ne donner que le cœur du build (40 points ou plus) : il ne vote que pour ceux-là
                if errs or not MIN_POINTS <= tot <= POINTS:
                    report.append(f"  écarté {cls} {bucket} {label} ({tot} pts) : {'; '.join(errs[:3]) or 'total'}"); continue
                ok.append((label, b)); names.append(label)
            if len(ok) < 2:
                report.append(f"  {cls} {bucket} : {len(ok)} source(s), pas de consensus"); continue
            cons, votes, _ = consensus(C, spec, ok)
            assert not check(C, cons), (cls, bucket, check(C, cons))
            agree = sum(sum(min(r, b.get(a, 0)) for a, r in cons.items()) for _, b in ok) / (POINTS * len(ok)) * 100
            v = {a["id"]: votes.get((a["id"], max(1, cons.get(a["id"], 0))), 0) for a in C["nodes"]}
            unanimous = sum(1 for a, r in cons.items() for rr in range(1, r + 1) if votes.get((a, rr), 0) == len(ok))
            per = [sum(r for a, r in cons.items() if C["byid"][a]["tree"] == t) for t in (1, 2, 3)]
            # Ordre de pose en montée de niveau : l'arbre de la spécialisation d'abord, puis rangée et colonne
            seq = sorted(cons, key=lambda a: (C["byid"][a]["tree"] != spec, C["byid"][a]["tree"], C["byid"][a]["row"], C["byid"][a]["col"]))
            build = ",".join(f"{a}:{cons[a]}" for a in seq)
            vt = ",".join(f"{n['id']}:{v[n['id']]}" for t in (1, 2, 3) for n in C["order"][t] if v[n["id"]] > 0)
            lua.append(f'  {{ key = "{bucket}", spec = {spec}, split = "{"/".join(map(str, per))}", n = {len(ok)}, agree = {agree:.0f}, '
                       f'from = "{", ".join(names)}",\n    build = "{build}",\n    votes = "{vt}" }},')
            each = ", ".join(f"{lb} {sum(min(r, b.get(a, 0)) for a, r in cons.items())}" for lb, b in ok)
            report.append(f"{cls:8} {bucket:20} {'/'.join(map(str, per)):9} {len(ok)} guides, accord {agree:.0f} %, "
                          f"unanimes {unanimous}/51 · {each}")
        lua.append(" },")
    lua.append("}")
    with open(os.path.join(ROOT, "FORGEVER/TalentConsensusData.lua"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lua) + "\n")
    write_fixture(classes)
    print("\n".join(report))


if __name__ == "__main__":
    main()
