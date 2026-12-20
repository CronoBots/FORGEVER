#!/usr/bin/env python3
"""Génère les données de la page Confort (lot « outils ») à partir de l'addon OneForAll - Forever (Smoergi, GPL-3) :
  FORGEVER_Familiers/ConfortFamilierData.lua : techniques de familier, familles qui les apprennent, sort de chaque rang (client
    WoW Forever, wago.tools) et bêtes qui les enseignent (wow-petopia.com/forever et QuestieDB, GPL-3) ;
  FORGEVER/ConfortSacsData.lua : objets de quête donnés par les monstres et leurs quêtes (QuestieDB Forever, GPL-3).
Usage : python -X utf8 tools/gen_confort_data.py <dossier OneForAll>"""
import os, re, sys

src = sys.argv[1]
def read(name): return open(os.path.join(src, "Data", name), encoding="utf-8").read()
HEAD = "local ADDON, ns = ...\n-- Généré par tools/gen_confort_data.py : ne pas modifier à la main.\n"
# Dossier de chaque fichier : FORGEVER, ou le module qui s'en sert (FORGEVER_Familiers depuis le 18/12/2026)
FOLDER = {"ConfortFamilierData.lua": "FORGEVER_Familiers"}
def write(name, text):
    # (fichier d'un module : la table partagée de FORGEVER, comme les autres fichiers du module)
    head = HEAD if name not in FOLDER else HEAD.replace("local ADDON, ns = ...", 'local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Familiers : la table partagée de FORGEVER, Data.lua)')
    with open(os.path.join(FOLDER.get(name, "FORGEVER"), name), "w", encoding="utf-8", newline="\n") as f: f.write(head + text)

# Techniques de familier
spells = {}
for sid, name, rank in re.findall(r'\[(\d+)\] = \{ "([^"]+)", (\d+) \}', read("HunterPetSpells.lua")):
    spells.setdefault(name, {})[int(rank)] = int(sid)
# Sorts que la liste de OneForAll n'a pas : Explosion sonique, rangs 1 à 5 (infobulles de Wowhead Forever, 20/12/2026 ;
# 1264485 n'existe pas dans le client)
for r, sid in enumerate((1264483, 1264484, 1264486, 1264487, 1264488), 1): spells.setdefault("Sonic Blast", {}).setdefault(r, sid)
pets = read("HunterPets.lua")
pets = pets[pets.index("FLT.PET_ABILITIES"):pets.index("FLT.PET_RARES")]
rows, beasts = [], {}
for part in re.split(r'\n  \{name="', pets)[1:]:
    name, icon, source = re.match(r'([^"]+)", icon="([^"]+)", source="([^"]+)"', part).groups()
    if source != "wild": continue
    fams = re.findall(r'"([^"]+)"', re.search(r'families=\{(.*?)\}', part).group(1))
    top = max(spells[name])
    assert sorted(spells[name]) == list(range(1, top + 1)), name
    rows.append((name, icon, "*" if "All families" in fams else ",".join(fams), ",".join(str(spells[name][r]) for r in range(1, top + 1))))
    i = len(rows)
    for rank in re.split(r'\{rank=', part)[1:]:
        r = int(re.match(r'\d+', rank).group(0))
        if r > top: print("rang inconnu du client, laissé de côté :", name, r); continue
        for npc in re.findall(r'npcID=(\d+)', rank):
            beasts.setdefault(int(npc), []).append("%d:%d" % (i, r))
# Bêtes ajoutées à part par OneForAll (FLT.PET_TEACHERS_EXTRA, HunterPetTames.lua) : technique -> rang -> bêtes
tames = read("HunterPetTames.lua")
tames = tames[tames.index("FLT.PET_TEACHERS_EXTRA"):]
index = {r[0]: i for i, r in enumerate(rows, 1)}
for part in re.split(r'\n  \["', tames)[1:]:
    name = part[:part.index('"')]
    if name not in index: continue
    for rank in re.split(r'\n    \[', part)[1:]:
        r = int(re.match(r'\d+', rank).group(0))
        if r > len(rows[index[name] - 1][3].split(",")): print("rang inconnu du client, laissé de côté :", name, r); continue
        for npc in re.findall(r'npcID=(\d+)', rank):
            beasts.setdefault(int(npc), []).append("%d:%d" % (index[name], r))
out = ["""-- Techniques de familier apprises en apprivoisant une bête : { clé, icône, familles (« * » : toutes), sort de chaque rang }
-- et, par numéro de bête, ce qu'elle enseigne (« technique:rang »). Sources : wow-petopia.com/forever et QuestieDB (GPL-3)
-- pour les bêtes, tables du client WoW Forever (wago.tools) pour les sorts, par l'addon OneForAll - Forever (GPL-3).
ns.PET_TEACH = {"""]
out += ['  { "%s", "%s", "%s", "%s" },' % r for r in rows]
out += ["}", "ns.PET_TEACHERS = {"]
line = " "
for npc in sorted(beasts):
    e = ' [%d]="%s",' % (npc, ",".join(dict.fromkeys(beasts[npc])))
    if len(line) + len(e) > 140: out.append(line); line = " "
    line += e
out += [line, "}", ""]
write("ConfortFamilierData.lua", "\n".join(out))

# Objets de quête
items = {}
for q, i in re.findall(r'(\d+):(\d+)', read("QuestDrops.lua")): items.setdefault(int(i), set()).add(int(q))
out = ["""-- Objets de quête donnés par les monstres : objet = les quêtes qui le demandent. Source : QuestieDB Forever (GPL-3),
-- par l'addon OneForAll - Forever (GPL-3).
ns.QUEST_ITEMS = {"""]
line = " "
for i in sorted(items):
    e = ' [%d]="%s",' % (i, ",".join(str(q) for q in sorted(items[i])))
    if len(line) + len(e) > 140: out.append(line); line = " "
    line += e
out += [line, "}", ""]
write("ConfortSacsData.lua", "\n".join(out))
print(len(rows), "techniques,", len(beasts), "bêtes,", len(items), "objets de quête")
