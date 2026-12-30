#!/usr/bin/env python3
"""Génère FORGEVER_Quetes/QuetesMonstresData.lua : les monstres à tuer de chaque quête, objectif par objectif.

Usage : python -X utf8 tools/gen_quest_kills.py <dossier QuestieDB>
Source (GPL-3) : QuestieDB Forever, data/Forever/foreverQuestDB.lua (objectifs « creatureObjective » et
« killCreditObjective »). Sert aux quêtes du groupe dans l'infobulle d'un monstre (QuetesGroupe.lua) : le jeu ne dit
pas quelles quêtes des autres demandent ce monstre.

Une quête : ses objectifs à tuer séparés par « ; », dans l'ordre de la base ; un objectif : ses monstres séparés par
« , » (plusieurs monstres comptent pour le même objectif). Un « ? » devant : la base range ces objectifs en deux
listes (monstres simples, monstres au choix) dont l'ordre en jeu n'est pas sûr ; l'addon ne montre alors pas de chiffre."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

root = sys.argv[1]
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gen_inst_quests.py'), encoding='utf-8').read()
tools = {}
exec(compile(src[:src.index('root = sys.argv[1]')], 'gen_inst_quests.py', 'exec'), tools)  # parse_lua, rows
Q = tools['rows'](os.path.join(root, 'data/Forever/foreverQuestDB.lua'))


def ints(t):
    return [v for _, v in sorted(t.items()) if isinstance(v, int)] if isinstance(t, dict) else []


out = {}
for q, r in Q.items():
    obj = r.get(10)
    if not isinstance(obj, dict):
        continue
    simple, choice = [], []
    for _, o in sorted((obj.get(1) or {}).items()) if isinstance(obj.get(1), dict) else []:
        if isinstance(o, dict) and isinstance(o.get(1), int):
            simple.append([o[1]])
    for _, o in sorted((obj.get(5) or {}).items()) if isinstance(obj.get(5), dict) else []:
        if isinstance(o, dict):
            ids = ints(o.get(1))
            if isinstance(o.get(2), int) and o[2] not in ids:
                ids.append(o[2])
            if ids:
                choice.append(sorted(set(ids)))
    both = simple + choice
    if not both:
        continue
    unsure = bool(simple and choice)
    out[q] = ('?' if unsure else '') + ';'.join(','.join(str(i) for i in o) for o in both)

path = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'FORGEVER_Quetes', 'QuetesMonstresData.lua')
with open(path, 'w', encoding='utf-8', newline='\n') as f:
    f.write('''local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)

-- Monstres à tuer de chaque quête, objectif par objectif. Source : QuestieDB Forever (GPL-3.0).
-- Généré par tools/gen_quest_kills.py. Ne pas modifier à la main.
-- [quête] = "monstre,monstre;monstre" : « ; » entre deux objectifs, « , » entre les monstres d'un même objectif.
-- « ? » devant : l'ordre de ces objectifs en jeu n'est pas sûr, aucun chiffre n'est montré pour cette quête.
ns.QUEST_KILLS = {
''')
    for q in sorted(out):
        f.write(f'  [{q}] = "{out[q]}",\n')
    f.write('}\n')
print(len(out), 'quêtes avec des monstres à tuer ;', sum(1 for v in out.values() if v[0] == '?'), 'à l\'ordre incertain')
