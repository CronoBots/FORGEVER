#!/usr/bin/env python3
"""Génère FORGEVER/EncounterData.lua : les combats numérotés par le jeu et le boss de la base qui va avec.

Le jeu annonce la fin d'un combat par son numéro et un nom, dans la langue du joueur, qui n'est pas toujours celui du boss
(« Balnazzar » pour le grand croisé Dathrohan) ni celui de la base (« Hearthsinger Forresten » pour « Chanteloge Forrestin »).
Signalé le 11/12/2026, capture à l'appui : Forrestin vaincu, mais pas coché dans la fenêtre du donjon.

Source : table DungeonEncounter du client WoW Forever (wago.tools, produit « wowf », build 1.60.1.71619), en anglais et en
français : https://wago.tools/db2/DungeonEncounter/csv?build=1.60.1.71619&locale=enUS (puis frFR)
Les raids ajoutés par Forever n'y sont pas encore : leurs numéros sont dans Instances.lua.

Usage : python3 tools/gen_encounters.py <enUS.csv> <frFR.csv>"""
import csv, re, sys, unicodedata
from collections import defaultdict

BUILD = "1.60.1.71619"
# Carte du jeu → zone de la base
ZONES = {33: 209, 34: 717, 36: 1581, 43: 718, 47: 491, 48: 719, 70: 1337, 90: 721, 109: 1477, 129: 722, 189: 796, 209: 1176, 229: 1583,
         230: 1584, 249: 2159, 289: 2057, 309: 1977, 329: 2017, 349: 2100, 389: 2437, 409: 2717, 429: 2557, 469: 2677, 509: 3429, 531: 3428,
         533: 3456, 2959: 16544, 2970: 16550, 2974: 16554, 2994: 16620, 2998: 16732, 2999: 16611, 3001: 16667, 3039: 16842, 3065: 16919}
# Combats dont le nom ne suffit pas, ou qui comptent plusieurs boss (le premier donne son rang dans la liste)
HAND = {238: [9537], 243: [9034], 367: [14324], 450: [3977, 3976], 548: [6906, 6908, 6907], 600: [7267, 7797], 710: [15543], 715: [15275], 2742: [643, 642],
        2763: [6243], 2914: [6243], 2805: [10506], 2810: [10508], 2957: [5710, 5711], 3063: [10429, 10339]}
# Nom de groupe, d'un autre personnage du combat, ou raccourci : pas celui du boss
NOT_A_NAME = {478, 715, 1121, 243, 367, 548, 710, 2763, 2914, 2957, 2805, 2810}


def fold(s):
    s = unicodedata.normalize("NFD", s.lower().replace("œ", "oe").replace("’", "'"))
    return re.sub(r"[^a-z0-9]", "", "".join(c for c in s if not unicodedata.combining(c)))


items = open("FORGEVER/ItemsData.lua", encoding="utf-8").read()
blk = items[items.index("ns.ITEMS_NPC = {"):]
EN = {int(a): b.strip() for a, b in re.findall(r'\[(\d+)\] = "([^"]*)"', blk[:blk.index("\n}")])}
BOSSES = defaultdict(set)
for z, n in re.findall(r"\|d:(\d+):(\d+)", items):
    if n != "0":
        BOSSES[int(z)].add(int(n))
npcfr = open("FORGEVER/NpcNamesFR.lua", encoding="utf-8").read()
FR = {int(a): b for a, b in re.findall(r'\[(\d+)\] = "([^"]*)"', npcfr)}

en = list(csv.DictReader(open(sys.argv[1], encoding="utf-8")))
fr = {int(r["ID"]): r["Name_lang"].replace("’", "'").strip() for r in csv.DictReader(open(sys.argv[2], encoding="utf-8"))}
lines, names, total, left = [], {}, 0, []
for m, zone in ZONES.items():
    row = []
    for r in sorted((r for r in en if int(r["MapID"]) == m), key=lambda r: (int(r["OrderIndex"]), int(r["ID"]))):
        enc = int(r["ID"])
        npcs = HAND.get(enc) or [n for n in sorted(BOSSES[zone]) if fold(EN.get(n, "")) == fold(r["Name_lang"])]
        npcs = [n for n in npcs if n in BOSSES[zone]]
        if not npcs:
            left.append("%d %s" % (enc, r["Name_lang"]))
            continue
        row.append("%d:%s" % (enc, ",".join(map(str, npcs))))
        total += 1
        if enc not in NOT_A_NAME and fr.get(enc) and fold(fr[enc]) != fold(FR.get(npcs[0], "")):
            names[npcs[0]] = fr[enc]
    if row:
        lines.append("  " + " ".join(row))
out = """local _, ns = ...

-- Combats numérotés par le jeu -> boss de la base, par donjon et dans l'ordre du jeu (« combat:boss » ; plusieurs boss : le
-- premier donne son rang). Noms français officiels des boss que la base connaît sous un autre nom.
-- Source : table DungeonEncounter du client WoW Forever (wago.tools, produit « wowf », build %s).
-- Généré par tools/gen_encounters.py. Ne pas modifier à la main.
ns.ENCOUNTERS = [[
%s
]]
if not (GetLocale and GetLocale() == "frFR" and ns.ITEMS_NPC_FR) then return end
for id, name in pairs({
%s
}) do ns.ITEMS_NPC_FR[id] = name end
""" % (BUILD, "\n".join(lines), "\n".join('  [%d] = "%s",' % (n, names[n]) for n in sorted(names)))
open("FORGEVER/EncounterData.lua", "w", encoding="utf-8", newline="\n").write(out)
print(total, "combats reliés,", len(names), "noms français")
print("sans boss dans la base :", "; ".join(left))
