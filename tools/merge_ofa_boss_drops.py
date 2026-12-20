"""Complète FORGEVER/RecipeSourcesData.lua (RECIPE_DROPS) avec TOUS les boss qui lâchent chaque recette de donjon, d'après
la table RECIPE_BOSS_DROPS de OneForAll - Forever (Data/Professions/BossDrops.lua, fiches « Lâché par » de Wowhead
Forever ; données seulement, pas de code). tools/gen_recipe_sources.lua n'en garde que 4 par recette (MAX_BOSS) : une page
de boss ne montrait donc pas toutes ses recettes (relecture avant suppression de l'ancien journal des donjons, 20/12/2026).
Ajoute seulement : les créatures déjà citées restent ; boss d'abord ; le nombre connu devient le plus grand des deux.
Usage : python tools/merge_ofa_boss_drops.py [dossier OneForAll]   (relançable sans effet)"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OFA = Path(sys.argv[1] if len(sys.argv) > 1 else "C:/Users/vince/Documents/WOWFOREVER_sources/OneForAll-6.19.1")
OUT = ROOT / "FORGEVER" / "RecipeSourcesData.lua"

boss_of = {}  # objet recette -> [boss]
blk = (OFA / "Data" / "Professions" / "BossDrops.lua").read_text(encoding="utf-8")
blk = blk[blk.index("FLT.RECIPE_BOSS_DROPS = {"):]
blk = blk[:blk.index("\n}")]
for npc, ids in re.findall(r"\[(\d+)\] = \{([\d, ]*)\}", blk):
    for i in ids.split(","):
        if i.strip():
            boss_of.setdefault(int(i), []).append(int(npc))
# Sort -> objet qui l'apprend (4e champ de RecipesData)
spells = {}
for s, item in re.findall(r'"(\d+)\|\d*\|\d*\|(\d+)\|', (ROOT / "FORGEVER" / "RecipesData.lua").read_text(encoding="utf-8")):
    spells.setdefault(int(item), []).append(int(s))
# Boss connus de l'addon (instance de leur butin) : seuls ceux-là sont ajoutés, avec leur nom
items = (ROOT / "FORGEVER" / "ItemsData.lua").read_text(encoding="utf-8")
zone = {int(n): z for z, n in re.findall(r"\|d:(\d+):(\d+):", items)}
names = dict((int(k), v) for k, v in re.findall(r'\[(\d+)\] = "([^"|]*)"', items[items.index("ns.ITEMS_NPC = {"):items.index("ns.NPC_LOOT = {")]))

text = OUT.read_text(encoding="utf-8")
nl = "\r\n" if "\r\n" in text else "\n"
text = text.replace("\r\n", "\n")
npc_blk = re.search(r"ns\.RECIPE_NPCS = \{\n(.*?)\n\}", text, re.S)
npcs = dict((int(k), v) for k, v in re.findall(r'  \[(\d+)\] = "(.*)",', npc_blk.group(1)))
drop_blk = re.search(r"ns\.RECIPE_DROPS = \{\n(.*?)\n\}", text, re.S)
drops = dict((int(k), v) for k, v in re.findall(r'  \[(\d+)\] = "(.*)",', drop_blk.group(1)))

changed, added, skipped = 0, 0, set()
for item, bosses in sorted(boss_of.items()):
    for spell in spells.get(item, []):
        old = drops.get(spell, "")
        total, rest = (old.split("|", 1) + [""])[:2] if old else ("0", "")
        cur = re.findall(r"([bz]?)(\d+)", rest)
        have = {int(i) for k, i in cur if k != "z"}
        new = [(("b" if int(i) in bosses and k != "z" else k), int(i)) for k, i in cur]
        for n in bosses:
            if n in have:
                continue
            if n not in npcs:
                if n not in names or n not in zone:
                    skipped.add(n)
                    continue
                npcs[n] = "?|%s|%s" % (names[n].strip().replace('"', "'"), zone[n])
                added += 1
            have.add(n)
            new.append(("b", n))
        new = [e for e in new if e[0] == "b"] + [e for e in new if e[0] != "b"]
        line = "%d|%s" % (max(int(total or 0), len(new)), ",".join(k + str(i) for k, i in new))
        if new and line != old:
            drops[spell] = line
            changed += 1

def body(t): return "\n".join('  [%d] = "%s",' % (k, t[k]) for k in sorted(t))
text = text[:npc_blk.start(1)] + body(npcs) + text[npc_blk.end(1):]
drop_blk = re.search(r"ns\.RECIPE_DROPS = \{\n(.*?)\n\}", text, re.S)
text = text[:drop_blk.start(1)] + body(drops) + text[drop_blk.end(1):]
NOTE = "-- Le 20/12/2026 : tous les boss de chaque recette (OneForAll BossDrops, Wowhead Forever), tools/merge_ofa_boss_drops.py.\n"
if NOTE not in text:
    text = text.replace("\n\n-- PNJ : ", "\n" + NOTE + "\n-- PNJ : ", 1)
OUT.write_text(text.replace("\n", nl), encoding="utf-8", newline="")
print("%d recettes complétées, %d PNJ ajoutés, boss inconnus de l'addon : %s" % (changed, added, sorted(skipped)))
