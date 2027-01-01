"""Génère FORGEVER/CampsData.lua : ce qui change d'un camp à l'autre.

  - NPC_CAMP : les PNJ cités par l'addon (composants, recettes, réputations, sources d'objets) qui ne sont amicaux qu'envers
    un camp : l'autre ne peut rien leur acheter, et celui-ci ne peut pas les attaquer ;
  - SRC_CAMP : les pièces dont la fiche ne garde que la quête ou le marchand d'un camp : ce que l'autre camp a à la place
    (même objet en récompense, même objet en vente).
Sources : QuestieDB Forever (GPL-3.0 : champ friendlyToFaction des PNJ, camp et zone des quêtes, récompenses déjà lues
dans RecompensesData.lua) ; cmangos Classic (GPL-2.0, npc_vendor) pour les marchands jumeaux. Rien de deviné : sans
équivalent connu, la pièce n'est pas dans la liste.
Usage : python tools/gen_camps.py [dossier WOWFOREVER_sources]
"""
import collections
import gzip
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = Path(sys.argv[1] if len(sys.argv) > 1 else "C:/Users/vince/Documents/WOWFOREVER_sources")
# Les deux échangeurs de jetons d'Ahn'Qiraj et du palier de donjon (mêmes quêtes, une par camp : ConfortQuetesData.lua)
TWIN = {230317: ("H", 230319, "A", 1537), 230319: ("A", 230317, "H", 1637)}


# Zones d'un seul camp (capitales et terres de départ) : la quête jumelle a la sienne
HOME = {1519, 1537, 1657, 1637, 1638, 1497, 12, 1, 141, 14, 85, 215, 38, 40, 148, 130}


def fields(row):
    """Champs d'une ligne Lua « a,{…},"…" », sans entrer dans les tables ni les textes."""
    out, cur, deep, quote, i = [], "", 0, None, 0
    while i < len(row):
        ch = row[i]
        if quote:
            cur += ch
            if ch == "\\":
                cur += row[i + 1]
                i += 1
            elif ch == quote:
                quote = None
        elif ch in "\"'":
            quote = ch
            cur += ch
        elif ch == "," and deep == 0:
            out.append(cur)
            cur = ""
        else:
            deep += (ch == "{") - (ch == "}")
            cur += ch
        i += 1
    return out + [cur]


def read(p):
    return (ROOT / p).read_text(encoding="utf-8")


def main():
    npc = (SRC / "questiedb_2026-12-23/data/Forever/foreverNpcDB.lua").read_text(encoding="utf-8")
    side, zone = {}, {}
    for m in re.finditer(r"^\[(\d+)\] = \{'(?:[^'\\]|\\.)*',(.*)\},?$", npc, re.M):
        s = re.search(r',"(AH|A|H)"(?:,|$)', m.group(2))
        side[int(m.group(1))] = s.group(1) if s else None
        z = re.match(r"[^{]*\{\[(\d+)\]", m.group(2))
        zone[int(m.group(1))] = int(z.group(1)) if z else 0
    # PNJ propres à Forever : leur camp est dans les corrections (2e argument : une QuestieDB complète, avec src/ ; le
    # dernier fichier l'emporte : ce que des joueurs ont vu)
    fixes = Path(sys.argv[2] if len(sys.argv) > 2 else SRC / "questiedb_2026-12-23") / "src/corrections/Forever"
    for name in ("generated/foreverBaseNpc.lua", "foreverNPCFixes.lua", "traces/foreverNpcTraces.lua"):
        who = None
        for line in (fixes / name).read_text(encoding="utf-8").split("\n"):
            m = re.match(r"\s*\[(\d+)\] ?= ?\{", line)
            who = int(m.group(1)) if m else who
            m = re.search(r'npcKeys\.friendlyToFaction\] ?= ?"(AH|A|H)"', line)
            if m and who:
                side[who] = m.group(1)
    # Quêtes : camp (données de l'addon) et zone
    quest_side = {}
    for m in re.finditer(r"^(\d+)\|\d*\|\d*\|\d*\|([AH]?)\|", read("FORGEVER_Quetes/ConfortQuetesData.lua"), re.M):
        quest_side[int(m.group(1))] = m.group(2)
    quest_zone = {}
    raw = (SRC / "questiedb_2026-12-23/data/Forever/foreverQuestDB.lua").read_text(encoding="utf-8")
    for m in re.finditer(r"^\[(\d+)\] = \{(.*)\},?$", raw, re.M):
        f = fields(m.group(2))
        quest_zone[int(m.group(1))] = int(f[16]) if len(f) > 16 and re.match(r"-?\d+$", f[16]) else 0
    rewards = collections.defaultdict(list)
    for name in ("RecompensesData.lua", "RecompensesForever.lua"):
        for m in re.finditer(r'(?:^|[";])(\d+):\d+\+?:\d+:[^:;"]*:([\d,]+)', read("FORGEVER_Quetes/" + name)):
            for i in m.group(2).split(","):
                if i:
                    rewards[int(i)].append(int(m.group(1)))
        for m in re.finditer(r'\[(\d+)\] = "\d+:\d+:[^:"]*:([\d,]+)"', read("FORGEVER_Quetes/" + name)):
            for i in m.group(2).split(","):
                if i:
                    rewards[int(i)].append(int(m.group(1)))
    sql = gzip.open(SRC / "cmangos/ClassicDB_1_12_1_z2815.sql.gz", "rt", encoding="utf-8", errors="replace").read()
    sells = collections.defaultdict(set)
    for m in re.finditer(r"INSERT INTO `npc_vendor`[^;]*;", sql):
        for a, b in re.findall(r"\((\d+),(\d+),", m.group(0)):
            sells[int(b)].add(int(a))

    other = {"A": "H", "H": "A"}
    alt = {"A": {}, "H": {}}
    cited, alone = set(), []
    for m in re.finditer(r'^  \[(\d+)\] = "([^"]*)"', read("FORGEVER/ItemsData.lua"), re.M):
        f = m.group(2).split("|")
        if len(f) < 15:
            continue
        item, fac, src = int(m.group(1)), f[7], f[14]
        k = src.split(":")
        if k[0] == "v":
            cited.add(int(k[2]))
        if fac not in ("", "0"):
            continue
        if k[0] == "q" and quest_side.get(int(k[2])) in other:
            want = other[quest_side[int(k[2])]]
            c = sorted(q for q in set(rewards[item]) if quest_side.get(q) in (want, "") and q != int(k[2]))
            # (une quête de l'autre camp avant une quête commune ; la plus proche en numéro : le même palier de la même suite)
            c.sort(key=lambda q: (quest_side[q] != want, abs(q - int(k[2]))))
            if c:
                z = quest_zone.get(c[0], 0) if int(k[1] or 0) in HOME else int(k[1] or 0)
                alt[want][item] = f"q:{z}:{c[0]}"
            else:
                alone.append((item, src, quest_side[int(k[2])]))
        elif k[0] == "v":
            v = int(k[2])
            if v in TWIN:
                alt[TWIN[v][2]][item] = f"v:{TWIN[v][3]}:{TWIN[v][1]}"
                cited.add(TWIN[v][1])
            elif side.get(v) in other:
                want = other[side[v]]
                # (le jumeau d'un marchand de champ de bataille d'abord : ses ventes sont les plus proches des siennes)
                mine = {i for i, w in sells.items() if v in w}
                c = [w for w in sells[item] if side.get(w) in (want, "AH") and zone.get(w)]
                c.sort(key=lambda w: (side[w] != want, -len(mine & {i for i, x in sells.items() if w in x}), w))
                if c:
                    alt[want][item] = f"v:{zone[c[0]]}:{c[0]}"
                    cited.add(c[0])
                else:
                    alone.append((item, src, side[v]))
    for name in ("FORGEVER/ComposantsData.lua", "FORGEVER/RecipeSourcesData.lua", "FORGEVER_Quetes/ReputationsOuData.lua",
                 "FORGEVER/ReputationsOuData.lua"):
        if (ROOT / name).exists():
            t = read(name)
            for m in re.finditer(r'^  \[(\d+)\] = "[^"|]*\|[^"|]*\|[^"]*"', t, re.M):
                cited.add(int(m.group(1)))
    for m in re.finditer(r"[\";|]v(\d+),", read("FORGEVER/CollectionData.lua")):
        cited.add(int(m.group(1)))
    # Quêtes qui se prennent ou se rendent à plusieurs endroits : le camp de chaque PNJ
    spots = collections.defaultdict(set)
    who = None
    for line in read("FORGEVER_Quetes/ConfortQuetesData.lua").split("\n"):
        m = re.match(r"([!?])[\d.]+,[\d.]+,(o?\d+)(?:,([\d/]+))?$", line)
        if m:
            who = m.group(2) if m.group(1) == "!" else None
            for q in (m.group(3) or "").split("/"):
                if q:
                    spots["?" + q].add(m.group(2))
        elif who and re.match(r"\d+\|", line):
            spots["!" + line.split("|")[0]].add(who)
    for s in spots.values():
        if len(s) > 1:
            cited.update(int(w) for w in s if w.isdigit())
    camp = {"A": [], "H": []}
    for i in sorted(cited):
        s = side.get(i) or (TWIN[i][0] if i in TWIN else None)
        if s in camp:
            camp[s].append(i)
    out = ["local _, ns = ...", "",
           "-- Ce qui change d'un camp à l'autre. Généré par tools/gen_camps.py : ne pas modifier à la main.",
           "-- Sources : QuestieDB Forever (GPL-3.0) et cmangos Classic (GPL-2.0, marchands).",
           "-- PNJ amicaux envers un seul camp (A Alliance, H Horde)", "ns.NPC_CAMP_LIST = {"]
    for s in "AH":
        out.append(f'  {s} = "{",".join(map(str, camp[s]))}",')
    out += ["}", "-- [camp][objet] = la source de ce camp, quand la fiche ne donne que celle de l'autre", "ns.SRC_CAMP = {"]
    for s in "AH":
        out.append(f"  {s} = {{")
        line = ""
        for i, v in sorted(alt[s].items()):
            e = f'[{i}] = "{v}", '
            if len(line) + len(e) > 150:
                out.append("    " + line.rstrip()); line = ""
            line += e
        if line:
            out.append("    " + line.rstrip())
        out.append("  },")
    out += ["}", "-- Pièces qu'une seule quête donne, et pour un seul camp : pas pour l'autre", "ns.SRC_ONE_CAMP = {"]
    for s, n in (("A", 1), ("H", 2)):
        out.append("  " + " ".join(f"[{i}] = {n}," for i, _, c in alone if c == s))
    out.append("}")
    (ROOT / "FORGEVER/CampsData.lua").write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")
    print({s: len(camp[s]) for s in camp}, {s: len(alt[s]) for s in alt}, "sans équivalent :", len(alone))
    for a in alone:
        print("  ", a)


if __name__ == "__main__":
    main()
