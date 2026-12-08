#!/usr/bin/env python3
"""Génère WowForeverOptimizer_English/QuestNames.lua : nom anglais officiel de chaque quête de WoW Forever
(base de QuestieDB, licence GPL-3.0), pour l'interface en anglais quand le client du joueur est dans une autre langue.
Usage : python3 tools/i18n/gen_quest_names_en.py <QuestieDB>"""
import os, re, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
root = sys.argv[1]
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
names = {}
for line in open(os.path.join(root, 'data/Forever/foreverQuestDB.lua'), encoding='utf-8'):
    m = re.match(r'^\[(\d+)\] = \{\s*(["\'])((?:\\.|(?!\2).)*)\2', line)
    if m:
        n = m.group(3).replace('\\\'', "'").replace('\\"', '"')
        if n: names[int(m.group(1))] = n
def q(s): return '"' + s.replace('\\', '\\\\').replace('"', '\\"') + '"'
out = ["-- Forever Optimizer · English — noms anglais officiels des quêtes de WoW Forever (QuestieDB, GPL-3.0).",
       "-- Généré par tools/i18n/gen_quest_names_en.py. Ne pas modifier à la main.",
       "WFO_LOCALE = WFO_LOCALE or {}", "WFO_LOCALE.quests = {"]
for k in sorted(names): out.append(f"  [{k}] = {q(names[k])},")
out.append("}")
open(os.path.join(ROOT, 'WowForeverOptimizer_English/QuestNames.lua'), 'w', encoding='utf-8').write("\n".join(out) + "\n")
print(len(names), "quêtes")
