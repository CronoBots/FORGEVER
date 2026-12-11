#!/usr/bin/env python3
"""Âge des listes « meilleur équipement » : les quatre guides (champ « read » des fichiers JSON) et les sets de WoWSims
(wowsims.txt, écrit par tools/gen_bis.py).

Usage : python3 tools/bis_sources/check_age.py [--max JOURS] [--date AAAA-MM-JJ]
  Sans --max : affiche les âges ; échoue seulement si une date manque ou si l'addon annonce une autre date.
  Avec --max : échoue aussi quand une source n'a pas été relue depuis plus de JOURS jours. La publication
  (.github/workflows/release.yml) s'en sert : une version ne part jamais avec des listes qui ont vieilli.
"""
import datetime, glob, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))

def arg(name):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else None

def read_dates(here=HERE):
    """{source: date du dernier relevé}"""
    out = {}
    for f in sorted(glob.glob(os.path.join(here, "*.json"))):
        d = json.load(open(f, encoding="utf-8"))
        out[d["name"]] = d.get("read") or ""
    p = os.path.join(here, "wowsims.txt")
    m = re.search(r"^relevé : (\S+)", open(p, encoding="utf-8").read(), re.M) if os.path.exists(p) else None
    out["WoWSims Forever"] = m.group(1) if m else ""
    return out

if __name__ == "__main__":
    today = datetime.date.fromisoformat(arg("--date") or datetime.date.today().isoformat())
    limit = int(arg("--max")) if arg("--max") else None
    bad, dates = [], read_dates()
    for name, d in dates.items():
        if not re.fullmatch(r"\d{4}-\d\d-\d\d", d): bad.append(f"{name} : date de relevé absente"); continue
        age = (today - datetime.date.fromisoformat(d)).days
        print(f"{name} : relu le {d} ({age} j)")
        if limit is not None and age > limit: bad.append(f"{name} : relu il y a {age} jours (au plus {limit})")
    # L'addon annonce la plus vieille des dates
    s = open(os.path.join(ROOT, "FORGEVER", "BisConsensus.lua"), encoding="utf-8").read()
    m = re.search(r'ns\.BIS_SOURCES_READ = "([^"]+)"', s)
    if not m or m.group(1) != min(dates.values()):
        bad.append("BisConsensus.lua n'est pas à jour des relevés : relancer tools/gen_consensus.py")
    for b in bad: print("ÉCHEC", b)
    if bad and limit is not None: print("Relire les guides avant de publier : tools/bis_sources/README.md")
    sys.exit(1 if bad else 0)
