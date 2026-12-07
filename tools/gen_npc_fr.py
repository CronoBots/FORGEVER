#!/usr/bin/env python3
"""Génère WowForeverOptimizer/NpcNamesFR.lua : noms français des PNJ de ns.ITEMS_NPC.
Usage : python3 tools/gen_npc_fr.py <QuestieDB>/l10n/Forever/lookupNpcs/frFR.lua"""
import re, sys
src = open('WowForeverOptimizer/ItemsData.lua', encoding='utf-8').read()
blk = src[src.index('ns.ITEMS_NPC = {'):]
blk = blk[:blk.index('\n}')]
ids = sorted(int(x) for x in re.findall(r'\[(\d+)\] =', blk))
fr = open(sys.argv[1], encoding='utf-8').read()
m = dict((int(a), b) for a, b in re.findall(r'^\[(\d+)\] = \{"((?:[^"\\]|\\.)*)"', fr, re.M))
out = [f'  [{i}] = "{m[i]}",' for i in ids if i in m]
hdr = '''local ADDON, ns = ...

-- Noms français des PNJ sources d'objets (boss, vendeurs, intendants) pour un client en français.
-- Source : QuestieDB (l10n Forever, frFR), licence GPL-3.0. Généré par tools/gen_npc_fr.py. Ne pas modifier à la main.
if not (GetLocale and GetLocale() == "frFR") then return end
ns.ITEMS_NPC_FR = {
'''
open('WowForeverOptimizer/NpcNamesFR.lua', 'w', encoding='utf-8').write(hdr + '\n'.join(out) + '\n}\n')
print(len(ids), len(out))
