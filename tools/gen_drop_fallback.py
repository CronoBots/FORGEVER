# Chances de butin de secours : quand le relevé de Wowhead Forever (DropRatesData.lua) n'a rien pour un objet de boss ou
# de monstre de donjon, la chance relevée par l'addon OneForAll - Forever (Smoergi, licence GPL-3.0-or-later,
# Data/DungeonDropChance.lua) : chance Classic des tables de foreverchanges.pro (d'après Wowhead), ou chance mesurée sur
# Forever (fiches PNJ de Wowhead Forever) quand il la note. Seuls les nombres sont repris, pas le code.
# Un objet n'est gardé que si le boss de cette table est celui de notre base (même nom anglais), ou « Trash » pour un
# objet des monstres du donjon.
# Usage : python -I tools/gen_drop_fallback.py <dossier de OneForAll>
import os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = open(os.path.join(sys.argv[1], "Data", "DungeonDropChance.lua"), encoding="utf-8").read()
items = open(os.path.join(ROOT, "FORGEVER", "ItemsData.lua"), encoding="utf-8").read()
rates = open(os.path.join(ROOT, "FORGEVER", "DropRatesData.lua"), encoding="utf-8").read()

# Notre base : source « d:zone:pnj:… » de chaque objet, noms anglais des PNJ
db = items[items.index("ns.ITEMS_DB = {"):items.index("ns.ITEMS_NPC = {")]
npcblk = items[items.index("ns.ITEMS_NPC = {"):items.index("ns.NPC_LOOT = {")]
SRC = {int(i): s for i, s in re.findall(r'\[(\d+)\] = "[^"\n]*\|(d:[\d:-]+)",', db)}
NPC = {int(i): n.replace('\\"', '"') for i, n in re.findall(r'\[(\d+)\] = "((?:[^"\\]|\\.)*)",', npcblk)}
# Relevé de Wowhead Forever déjà connu (assez de victoires : ns.DropChance, 20 au moins)
KNOWN = set()
for npc, n, lst in re.findall(r'\[(\d+)\] = "(\d+)\|([^"]*)"', rates):
    if int(n) >= 20:
        for it in re.findall(r'(\d+):\d+', lst): KNOWN.add((int(npc), int(it)))

# Table de OneForAll : instance > boss > { [objet] = chance }, puis les lignes mesurées sur Forever
main = src[src.index("FLT.DUNGEON_DROP_CHANCE = {"):src.index("FLT.DUNGEON_DROP_FOREVER = {")]
forever = src[src.index("FLT.DUNGEON_DROP_FOREVER = {"):]
FOREVER = {(d, b, int(i)) for d, b, i in re.findall(r'\{"((?:[^"\\]|\\.)*)", "((?:[^"\\]|\\.)*)", (\d+), \d+', forever)}
rows, inst = [], None
for line in main.split("\n"):
    m = re.match(r'\s*\["((?:[^"\\]|\\.)*)"\] = \{\s*$', line)
    if m: inst = m.group(1); continue
    m = re.match(r'\s*\["((?:[^"\\]|\\.)*)"\] = \{(.*)\},', line)
    if m and inst:
        boss = m.group(1).replace('\\"', '"')
        for it, c in re.findall(r'\[(\d+)\]=([\d.]+)', m.group(2)):
            rows.append((inst, boss, int(it), float(c)))

out, why = {}, {"pas dans la base": 0, "autre boss": 0, "déjà relevé": 0, "gardé": 0}
for inst, boss, it, c in rows:
    s = SRC.get(it)
    if not s: why["pas dans la base"] += 1; continue
    npc = int(s.split(":")[2])
    # (boss double de la table, « Izha'Rel and Tor'Rel » : l'un des deux ; espace en trop dans nos noms)
    ok = (boss == "Trash" and npc <= 0) or (npc > 0 and (NPC.get(npc) or "").strip() in [boss] + boss.split(" and "))
    if not ok: why["autre boss"] += 1; continue
    if (npc, it) in KNOWN: why["déjà relevé"] += 1; continue
    if it in out: continue
    c = round(c, 2) if c < 1 else round(c, 1)
    out[it] = ("%g" % c) + ("f" if (inst, boss, it) in FOREVER else "")
    why["gardé"] += 1

path = os.path.join(ROOT, "FORGEVER", "DropFallbackData.lua")
lines = ["local ADDON, ns = ...",
         "-- Chances de butin de secours, quand le relevé de Wowhead Forever (DropRatesData.lua) n'a rien : [objet] = \"chance\"",
         "-- (pour cent ; « f » : mesurée sur Forever, sinon chance de Classic, qui peut différer). Nombres relevés par l'addon",
         "-- OneForAll - Forever (Smoergi, GPL-3.0-or-later) d'après foreverchanges.pro et Wowhead. Généré par",
         "-- tools/gen_drop_fallback.py. Ne pas modifier à la main.",
         "ns.DROP_FALLBACK = {"]
ids = sorted(out)
for i in range(0, len(ids), 8):
    lines.append("  " + " ".join('[%d]="%s",' % (x, out[x]) for x in ids[i:i + 8]))
lines.append("}")
open(path, "w", encoding="utf-8", newline="\n").write("\n".join(lines) + "\n")
print(path, len(out), why)
