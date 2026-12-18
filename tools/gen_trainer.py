#!/usr/bin/env python3
"""Sorts du maître de classe par niveau (WoW Forever) -> FORGEVER/TrainerData.lua.

Données : addon What's Training? (Classes/Camelot, version Forever), licence MIT, Copyright (c) 2019.
Usage : python3 tools/gen_trainer.py <dossier Classes/Camelot de WhatsTraining>
"""
import re, sys, pathlib
src = pathlib.Path(sys.argv[1])
out = ["local ADDON, ns = ...", "",
       "-- Sorts du maître de classe par niveau dans WoW Forever : niveau|sort|coût (pc)|sorts requis|talent requis|faction|race[|compétence:niveau]",
       "-- Source : addon « What's Training? » (Classes/Camelot), licence MIT, Copyright (c) 2019. Généré par tools/gen_trainer.py.",
       "ns.TRAINER = {"]
total = 0
skill_spells = {}
for f in sorted(src.glob("*.lua")):
    m = re.search(r'wt\.forClass\("(\w+)"\)', f.read_text(encoding="utf-8"))
    if not m: continue
    cls, text = m.group(1), f.read_text(encoding="utf-8")
    if "class.spellsByLevel" not in text: continue  # (HunterPets.lua : techniques de familier, lues ailleurs)
    sk = re.search(r"class\.skillNameSpells = \{([^}]*)\}", text)
    if sk:
        for a, b in re.findall(r"\[(\d+)\]\s*=\s*(\d+)", sk.group(1)): skill_spells[int(a)] = int(b)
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
            skl = re.search(r"skills = \{\{skill = (\d+), level = (\d+)\}", rest)
            rows.append(f"{lvl}|{e.group(1)}|{e.group(2)}|{'/'.join(x.strip() for x in req.group(1).split(',') if x.strip()) if req else ''}|"
                        f"{tal.group(1) if tal else ''}|{fac.group(1)[0] if fac else ''}|{race.group(1) if race else ''}"
                        + (f"|{skl.group(1)}:{skl.group(2)}" if skl else ""))
    total += len(rows)
    out.append(f'  {cls} = "' + ";".join(rows) + '",')
out.append("}")
# Compétence demandée par un sort (8e champ « compétence:niveau », Poisons du voleur) : son nom est celui de ce sort
out.append("ns.TRAINER_SKILL_SPELL = { " + ", ".join(f"[{k}] = {v}" for k, v in sorted(skill_spells.items())) + " }")
dest = pathlib.Path(__file__).resolve().parents[1] / "FORGEVER/TrainerData.lua"
dest.write_text("\n".join(out) + "\n", encoding="utf-8")
print(f"{total} sorts écrits dans {dest}")
