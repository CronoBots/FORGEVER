#!/usr/bin/env python3
"""Sorts du maître de classe par niveau (WoW Forever) -> WowForeverOptimizer/TrainerData.lua.

Données : addon What's Training? (Classes/Camelot, version Forever), licence MIT, Copyright (c) 2019.
Usage : python3 tools/gen_trainer.py <dossier Classes/Camelot de WhatsTraining>
"""
import re, sys, pathlib
src = pathlib.Path(sys.argv[1])
out = ["local ADDON, ns = ...", "",
       "-- Sorts du maître de classe par niveau dans WoW Forever : niveau|sort|coût (pc)|sorts requis|talent requis|faction|race",
       "-- Source : addon « What's Training? » (Classes/Camelot), licence MIT, Copyright (c) 2019. Généré par tools/gen_trainer.py.",
       "ns.TRAINER = {"]
total = 0
for f in sorted(src.glob("*.lua")):
    m = re.search(r'wt\.forClass\("(\w+)"\)', f.read_text(encoding="utf-8"))
    if not m: continue
    cls, text = m.group(1), f.read_text(encoding="utf-8")
    body = text[text.index("class.spellsByLevel"):]
    rows = []
    body = body[:body.index("\n}")]  # fin de spellsByLevel
    parts = re.split(r"\n\t\[(\d+)\]\s*=", body)
    for lvl, block in zip(parts[1::2], parts[2::2]):
        lvl = int(lvl)
        for e in re.finditer(r"\{id = (\d+), cost = (\d+)([^{}]*(?:\{[^}]*\}[^{}]*)*)\}", block):
            rest = e.group(3)
            req = re.search(r"requiredIds = \{([\d,\s]+)\}", rest)
            tal = re.search(r"requiredTalentId = (\d+)", rest)
            fac = re.search(r'faction = "(\w+)"', rest)
            race = re.search(r'race = "?(\w+)"?', rest)
            rows.append(f"{lvl}|{e.group(1)}|{e.group(2)}|{'/'.join(x.strip() for x in req.group(1).split(',') if x.strip()) if req else ''}|"
                        f"{tal.group(1) if tal else ''}|{fac.group(1)[0] if fac else ''}|{race.group(1) if race else ''}")
    total += len(rows)
    out.append(f'  {cls} = "' + ";".join(rows) + '",')
out.append("}")
dest = pathlib.Path(__file__).resolve().parents[1] / "WowForeverOptimizer/TrainerData.lua"
dest.write_text("\n".join(out) + "\n", encoding="utf-8")
print(f"{total} sorts écrits dans {dest}")
