"""Génère FORGEVER_Familiers/BetesData.lua : chaque bête à apprivoiser (famille, niveau, rare ou élite, vitesse d'attaque,
apparence 3D, ce qu'elle enseigne, ses lieux), pour la page Familiers.

Sources, toutes libres (licences dans la copie du dossier) : fichiers de données Forever/Beasts.lua et Data.lua de Hunter's
Field Guide (hors de la réserve de son auteur, d'après sa LICENSE) : cMaNGOS classic-db (GPL-3.0), pfQuest (MIT, Shagu),
QuestieDB (GPL-3.0), EG Link d'Efficient Games (CC BY 4.0), warcraft.wiki.gg (CC BY-SA 4.0), tables du client ; seul le
contenu de ces fichiers de données est lu, jamais son code. Complété par FamiliersData.lua et ConfortFamilierData.lua.
Apparences : CreatureDisplayInfo du client (wago.tools) ; deux numéros au même modèle et aux mêmes textures = une apparence.
Usage : python -X utf8 tools/gen_betes.py <dossier de données, avec reapparition.json> <CreatureDisplayInfo.csv>
                                           [niveaux_forever.json, écrit par tools/gen_rares.py]
Puis : python -X utf8 tools/completer_rares.py

Accord entre les tables (24/12/2026) :
  * Techniques : trois sources (ce fichier de bêtes, ns.PET_TEACHERS, les listes « f » de FamiliersData.lua). Une
    technique que la famille de la bête ne peut pas apprendre est écartée. Quand les sources donnent des rangs
    différents : le rang que le niveau de la bête permet, le plus cité, sinon le plus haut ; tout est imprimé.
    Un rang au-dessus du niveau de la bête, donné par une seule source, est gardé et imprimé « à vérifier en jeu ».
  * Niveau : celui du fichier de bêtes ; vide, il est repris de QuestieDB Forever (ou de FamiliersData.lua) ; quand
    QuestieDB et FamiliersData.lua disent la même chose et pas lui, c'est eux (faute de frappe : Panther 32-43).
    Une bête rare prend le niveau et le rang de QuestieDB Forever, comme la page Rares : les deux pages disent pareil.
"""
import csv
import json
import math
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MOD = ROOT / "FORGEVER_Familiers"
sys.path.insert(0, str(ROOT / "tools"))
ARGS, sys.argv = sys.argv[1:], sys.argv[:1]  # (gen_pet_catalog lit aussi un dossier sur la ligne de commande)
from gen_pet_catalog import ZONE_AREA, parse, q  # noqa: E402

# Vitesses de bêtes nouvelles que les bases n'ont pas, relevées une par une à la main le 22/12/2026 (wow-petopia.com/forever)
SPEED = {250926: 2.5, 250937: 2.5, 251115: 2.5, 250928: 2.5, 250927: 2, 256492: 1.3, 255887: 1.5}
MAX_SPOTS = 12  # points gardés par zone, les plus éloignés les uns des autres
AREA = {**ZONE_AREA, "Sunken Temple": 1477, "Dalaran": 16558, "Blackmaw Hold": 16554, "Krol'dok Stronghold": 16842}  # (AreaTable)


def block(src, name):
    i = src.index(name + " = {") + len(name) + 3
    depth, j, instr = 0, i, False
    while True:
        c = src[j]
        if instr:
            if c == "\\":
                j += 1
            elif c == '"':
                instr = False
        elif c == '"':
            instr = True
        elif c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return src[i:j + 1]
        j += 1


def spread(pts, n):
    """n points au plus, bien répartis (le plus central d'abord, puis à chaque fois le plus loin des choisis)."""
    pts = [(p[0] * 100, p[1] * 100) for p in pts]
    if not pts:
        return []
    cx, cy = sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)
    out = [min(pts, key=lambda p: math.dist(p, (cx, cy)))]
    while len(out) < min(n, len(pts)):
        far = max(pts, key=lambda p: min(math.dist(p, o) for o in out))
        if min(math.dist(far, o) for o in out) < 1.5:
            break
        out.append(far)
    return out


def main():
    src, disp = Path(ARGS[0]), Path(ARGS[1])
    beasts = (src / "Forever" / "Beasts.lua").read_text(encoding="utf8")
    data = (src / "Forever" / "Data.lua").read_text(encoding="utf8")
    rows = parse(block(beasts, "PD.BeastList"))
    spots = parse(block(beasts, "PD.Spots"))
    maps = parse(block(data, "PD.ZoneMaps"))
    banned = set(parse(block(data, "PD.NotTameable")))
    ours = (MOD / "FamiliersData.lua").read_text(encoding="utf8")
    fams = re.findall(r'^  \{ "([^"]+)", "[^"]+", "[odg]",', ours, re.M)
    teach_src = (MOD / "ConfortFamilierData.lua").read_text(encoding="utf8")
    keys = re.findall(r'^  \{ "([^"]+)",', teach_src[teach_src.index("ns.PET_TEACH = {"):teach_src.index("ns.PET_TEACHERS")], re.M)
    nranks = dict(zip(keys, (len(x.split(",")) for x in re.findall(r'"([\d,]+)" \},', teach_src))))
    teachers = {int(n): [tuple(map(int, t.split(":"))) for t in v.split(",")]
                for n, v in re.findall(r'\[(\d+)\]="([\d:,]+)"', teach_src)}
    # Familles qui peuvent apprendre chaque technique (« * » : toutes)
    can = dict(re.findall(r'^  \{ "([^"]+)", "[^"]*", "([^"]*)",', teach_src[teach_src.index("ns.PET_TEACH = {"):teach_src.index("ns.PET_TEACHERS")], re.M))
    # Niveau du familier demandé par chaque rang, et bêtes citées par rang (listes « f » de FamiliersData.lua)
    need, cited = {}, {}
    for m in re.finditer(r'^  \{ "([^"]+)", "[^"]*", "[a-z]", "[^"]*", "(?:[^"\\]|\\.)*",\n    r = \{(.*)$', ours, re.M):
        ranks = re.split(r'(?=\{ \d+, \d+, "(?:[^"\\]|\\.)*", \d+, f = \{)', m[2])[1:]
        need[m[1]] = [int(re.match(r"\{ (\d+),", x)[1]) for x in ranks]
        for rk, x in enumerate(ranks, 1):
            for b in re.findall(r'\{ (\d+), "[^"]*", \d+, [\d.]+, [\d.]+, \d+, "', x[x.index("f = {"):]):
                cited.setdefault((int(b), m[1]), set()).add(rk)
    levels = json.loads(Path(ARGS[2]).read_text(encoding="utf8")) if len(ARGS) > 2 else {}
    if not levels:
        print("ATTENTION : sans niveaux_forever.json, les niveaux ne sont pas recoupés avec QuestieDB Forever")
    # Réapparition (tools/gen_reapparition.py), en secondes
    back = json.loads((src / "reapparition.json").read_text(encoding="utf8"))
    # Apparence : le plus petit numéro du même modèle et des mêmes textures
    look, first = {}, {}
    for r in csv.DictReader(disp.open(encoding="utf8")):
        k = (r["ModelID"],) + tuple(r["TextureVariationFileDataID_%d" % i] for i in range(4))
        n = int(r["ID"])
        first[k] = min(first.get(k, n), n)
        look[n] = k
    # Ce que FORGEVER sait déjà : famille, niveau, repère et vitesse
    known = {}
    for f_name, body in re.findall(r'^  \{ "([^"]+)", "[^"]+", "[odg]".*\n    t = \{(.*)\} \},', ours, re.M):
        for m in re.finditer(r'\{ (\d+), "([^"]*)", (\d+), ([\d.]+), ([\d.]+), (\d+), "([^"]*)" \}', body):
            known[int(m[1])] = (f_name, m[2], int(m[3]), float(m[4]), float(m[5]), int(m[6]), m[7], 0)
    for m in re.finditer(r'\{ (\d+), "([^"]*)", (\d+), ([\d.]+), ([\d.]+), (\d+), "([^"]*)", "([^"]+)"(?:, ([\d.]+), "[^"]*")? \}', ours):
        n, sp = int(m[1]), float(m[9] or 0)
        if n not in known or sp:
            known[n] = (m[8], m[2], int(m[3]), float(m[4]), float(m[5]), int(m[6]), m[7], sp)
    listed = {r["id"] for r in rows}
    for n, k in known.items():
        if n not in listed and n not in banned and k[0] in fams:
            rows.append({"id": n, "n": k[6], "f": k[0], "l": re.sub(r"[^\d-].*", "", k[1]), "z": [],
                         "rare": "Rare" in k[1], "elite": "Elite" in k[1], "new": n > 200000})
    out, warn, clash, stats = [], set(), [], {"look": set(), "speed": 0, "spot": 0, "teach": 0}
    check, lvfix = [], []
    for r in sorted(rows, key=lambda r: r["id"]):
        n = r["id"]
        if n in banned or r["f"] not in fams:
            warn.add("écartée : %s %s" % (n, r["n"]))
            continue
        lv = [int(x) for x in re.findall(r"\d+", str(r["l"]))] or [0]
        rank = ("r" if r.get("rare") else "") + ("e" if r.get("elite") else "")
        k = known.get(n)
        # Niveau et rang : recoupés (voir en tête)
        fg = (lv[0], lv[-1])
        qd = levels.get(str(n))
        qv = (qd[0], qd[1]) if qd else None
        kl = [int(x) for x in re.findall(r"\d+", k[1])] if k else []
        kv = (kl[0], kl[-1]) if kl else None
        new = fg
        if qd and qd[2] in (2, 4):  # (rare : comme la page Rares)
            new, rank = qv, ("r" if qd[2] in (2, 4) else "") + ("e" if qd[2] == 2 else "")
        elif not fg[0]:
            new = qv or kv or fg
            if qd and not rank:
                rank = {1: "e", 2: "re", 4: "r"}.get(qd[2], "")
        elif qv and kv and qv == kv and qv != fg:
            new = qv
        if new != fg:
            lvfix.append("%d %s : %s → %s" % (n, r["n"], "%d-%d" % fg, "%d-%d" % new))
        elif (qv and qv != fg) or (kv and kv != fg):
            warn.add("niveau à vérifier en jeu : %d %s, ici %d-%d, QuestieDB %s, FamiliersData %s" % (n, r["n"], fg[0], fg[1], qv, kv))
        lv = list(new)
        speed = r.get("s") or (k and k[7]) or SPEED.get(n, 0)
        d = r.get("m") or 0
        lk = first[look[d]] if d in look else 0
        # Techniques : les deux sources réunies ; en désaccord, celle du client (chaque rang n'est qu'un des deux)
        votes = {}
        for a, rk in teachers.get(n, []):
            votes.setdefault(a, []).append(rk)
        for name, rk in (r.get("t") or {}).items():
            if name in keys and rk <= nranks[name]:
                votes.setdefault(keys.index(name) + 1, []).append(rk)
        for a, name in enumerate(keys, 1):
            for rk in cited.get((n, name), ()):
                if a in votes:  # (les listes « f » ne font que départager : une bête qu'elles seules citent n'est pas ajoutée ici)
                    votes[a].append(rk)
        t = {}
        for a, rks in sorted(votes.items()):
            name = keys[a - 1]
            if can.get(name, "*") != "*" and r["f"] not in can[name].split(","):
                warn.add("technique écartée (famille) : %d %s (%s) ne peut pas apprendre %s" % (n, r["n"], r["f"], name))
                continue
            lvl = lambda rk: need.get(name, [0] * 99)[rk - 1] if rk <= len(need.get(name, [])) else 0
            kinds = sorted(set(rks))
            pick = kinds[0]
            if len(kinds) > 1:
                fit = [x for x in kinds if not lv[-1] or lvl(x) <= lv[-1]] or kinds[:1]
                pick = max(fit, key=lambda x: (rks.count(x), x))
                clash.append((n, r["n"], name, kinds, pick))
            if lv[-1] and lvl(pick) > lv[-1]:
                check.append("%d %s (niveau %d) : %s %d demande le niveau %d" % (n, r["n"], lv[-1], name, pick, lvl(pick)))
            t[a] = pick
        # Lieux : carte et points ; donjon : numéro de zone
        places, seen = [], set()
        zs = r.get("z") or []
        by = spots.get(r["n"], {}) if not r.get("v") else {}
        own = r.get("a") or {}
        for z in zs:
            z = z.split("#")[0]
            if z in seen:
                continue
            seen.add(z)
            if z in maps:
                pts = spread(own.get(z) or by.get(z) or [], MAX_SPOTS)
                if not pts and k and k[2] == maps[z]:
                    pts = [(k[3], k[4])]
                places.append("%d:%s" % (maps[z], ";".join("%.1f,%.1f" % p for p in pts)))
            elif z in AREA:
                places.append("z%d:" % AREA[z])
            else:
                warn.add("zone inconnue : " + z)
        if not places and k and (k[2] or k[5]):
            places.append("%d:%.1f,%.1f" % (k[2], k[3], k[4]) if k[2] else "z%d:" % k[5])
        if not places and not lv[0]:  # (ni niveau ni lieu : rien d'utile à montrer)
            warn.add("sans niveau ni lieu : %s %s" % (n, r["n"]))
            continue
        stats["look"].add(lk)
        stats["speed"] += speed > 0
        stats["spot"] += any(p.split(":")[1] for p in places)
        stats["teach"] += bool(t)
        out.append("  [%d] = { %d, %s, %d, %d, %s, %s, %d, %d, %s, %s, %s%s }," % (
            n, fams.index(r["f"]) + 1, q(r["n"]), lv[0], lv[-1], q(rank), ("%g" % speed), d if d in look else 0, lk,
            "true" if r.get("new") else "false",
            q(",".join("%d:%d" % x for x in sorted(t.items()))), q("|".join(places)),
            ', "%d:%d"' % tuple(back[str(n)][:2]) if str(n) in back else ""))
    # Noms français que FamiliersData.lua n'a pas
    fr = (src / "Forever" / "Locales" / "frFR.lua").read_text(encoding="utf8")
    names = {k: v.replace("\\'", "'") for k, v in parse(block(fr, "  beasts")).items()}
    have = set(re.findall(r"^  \[(\d+)\] = \"", ours[ours.index("ns.PET_NPC_FR"):], re.M))
    frl = ["  [%d] = %s," % (r["id"], q(names[r["id"]])) for r in sorted(rows, key=lambda r: r["id"])
           if str(r["id"]) not in have and names.get(r["id"]) and names[r["id"]] != r["n"] and r["id"] not in banned]
    head = [
        'local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Familiers : la table partagée de FORGEVER, Data.lua)', "",
        "-- Bêtes à apprivoiser. Généré par tools/gen_betes.py : ne pas modifier à la main.",
        "-- Sources : cMaNGOS classic-db (GPL-3.0, github.com/cmangos/classic-db), pfQuest (MIT, Copyright (c) 2017-2021 Eric",
        "-- Mauser / Shagu, github.com/shagu/pfQuest), QuestieDB (GPL-3.0), EG Link d'Efficient Games (CC BY 4.0, efficient.games),",
        "-- warcraft.wiki.gg (CC BY-SA 4.0), réunis dans les fichiers de données ouverts de Hunter's Field Guide 1.6.6 ; converties",
        "-- au format de FORGEVER. Apparences : tables du client (wago.tools).",
        "-- [pnj] = { famille (rang dans ns.PET_FAMILIES), nom anglais, niveau min, niveau max, « r » rare « e » élite,",
        "--   vitesse d'attaque (0 inconnue), numéro d'affichage 3D (0 inconnu), apparence (même numéro = même allure),",
        "--   nouvelle dans Forever, « technique:rang » (ns.PET_TEACH), lieux « carte:x,y;x,y|z<zone>: », réapparition en",
        "--   secondes « min:max » (serveurs Classic) }",
        "ns.PET_BEASTS = {"]
    end = ["}", "-- Noms français absents de FamiliersData.lua", 'if GetLocale and GetLocale() == "frFR" and ns.PET_NPC_FR then',
           "  for id, name in pairs({"] + ["  " + x for x in frl] + ["  }) do ns.PET_NPC_FR[id] = ns.PET_NPC_FR[id] or name end", "end"]
    (MOD / "BetesData.lua").write_text("\n".join(head + out + end) + "\n", encoding="utf8", newline="\n")
    print("%d bêtes, %d apparences, %d vitesses, %d avec repère, %d enseignent, %d noms français ajoutés" % (
        len(out), len(stats["look"] - {0}), stats["speed"], stats["spot"], stats["teach"], len(frl)))
    print("désaccords sur un rang (bête, technique, rangs cités, rang gardé) :", len(clash), clash[:40])
    print("rangs au-dessus du niveau de la bête, à vérifier en jeu :", len(check))
    print("\n".join("  " + x for x in check))
    print("niveaux corrigés :", len(lvfix))
    print("\n".join("  " + x for x in lvfix))
    print("\n".join(sorted(warn)))


if __name__ == "__main__":
    main()
