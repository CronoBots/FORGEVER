"""Complète FORGEVER/RecipeSourcesData.lua (RECIPE_DROPS, RECIPE_NPCS) avec les créatures et boss qui lâchent chaque
recette d'après What's Training? RecipeSources (Sveng, licence MIT, Copyright (c) 2019 ; copie des données Camelot dans
tools/wt/sources), relu le 20/12/2026. Ajoute seulement : les créatures déjà citées restent, dans leur ordre ; boss
d'abord ; le nombre connu devient le plus grand des deux. Les vols à la tire ne sont pas repris (pas du butin).
Noms français : ceux de What's Training (Names/frFR.lua), sinon « ? » (demandé au jeu).
Usage : python tools/merge_wt_drops.py [dossier WhatsTraining_RecipeSources/Camelot]   (relançable sans effet)"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
WT = ROOT / "tools" / "wt" / "sources"
NAMES = Path(sys.argv[1] if len(sys.argv) > 1 else
             "C:/Users/vince/Documents/WOWFOREVER_sources/WhatsTraining_RecipeSources-12.1.1/Camelot") / "Names" / "frFR.lua"
OUT = ROOT / "FORGEVER" / "RecipeSourcesData.lua"

src = {}
for m in re.finditer(r'^s\[(\d+)\]=\{kind="(\w+)",id=(\d+),name="((?:[^"\\]|\\.)*)"(.*)\}$', (WT / "Data.lua").read_text(encoding="utf-8"), re.M):
    i, kind, nid, name, rest = m.groups()
    if kind != "npc":
        continue
    place = re.search(r'area=(\d+)(?:,map=(\d+),pins=\{([\d.]+),([\d.]+))?', rest)
    src[int(i)] = (int(nid), name, place.groups() if place else (None, None, None, None))
fr = {}
if NAMES.exists():
    blk = re.search(r'pairs\(\{(.*?)\}\) do names\.npc', NAMES.read_text(encoding="utf-8"), re.S)
    for k, v in re.findall(r'\[(\d+)\]="((?:[^"\\]|\\.)*)"', blk.group(1) if blk else ""):
        fr[int(k)] = v

wt = {}  # recette -> (boss, autres)
for f in WT.glob("*.lua"):
    if f.name == "Data.lua":
        continue
    for m in re.finditer(r'^r\[(\d+)\]=(.*)$', f.read_text(encoding="utf-8"), re.M):
        boss, other = [], []
        for d in re.finditer(r'\{category="(boss|specific)"([^{}]*?)sources=\{([\d,]+)\}\}', m.group(2)):
            if "method=" in d.group(2):
                continue
            for i in d.group(3).split(","):
                if int(i) in src:
                    (boss if d.group(1) == "boss" else other).append(src[int(i)][0])
        if boss or other:
            wt[int(m.group(1))] = (boss, other)

text = OUT.read_text(encoding="utf-8")
nl = "\r\n" if "\r\n" in text else "\n"
text = text.replace("\r\n", "\n")
npc_blk = re.search(r"ns\.RECIPE_NPCS = \{\n(.*?)\n\}", text, re.S)
npcs = dict((int(k), v) for k, v in re.findall(r'  \[(\d+)\] = "(.*)",', npc_blk.group(1)))
drop_blk = re.search(r"ns\.RECIPE_DROPS = \{\n(.*?)\n\}", text, re.S)
drops = dict((int(k), v) for k, v in re.findall(r'  \[(\d+)\] = "(.*)",', drop_blk.group(1)))
recipes = set(int(s) for s in re.findall(r'"(\d+)\|', (ROOT / "FORGEVER" / "RecipesData.lua").read_text(encoding="utf-8")))

changed, added_npcs = 0, 0
for spell, (boss, other) in sorted(wt.items()):
    if spell not in recipes:
        continue
    old = drops.get(spell, "")
    total, rest = (old.split("|", 1) + [""])[:2] if old else ("0", "")
    items = re.findall(r"([bz]?)(\d+)", rest)
    have = {int(i): k for k, i in items}
    wb = set(boss)
    new = [((("b" if int(i) in wb else k) if k != "z" else "z"), int(i)) for k, i in items]
    for n in boss:
        if n not in have:
            have[n] = "b"; new.append(("b", n))
    for n in other:
        if n not in have:
            have[n] = ""; new.append(("", n))
    new = [e for e in new if e[0] == "b"] + [e for e in new if e[0] != "b"]
    count = max(int(total or 0), len(new))
    line = "%d|%s" % (count, ",".join(k + str(i) for k, i in new))
    if line != old:
        drops[spell] = line; changed += 1
    for k, n in new:
        if k != "z" and n not in npcs:
            nid, en, (area, mp, x, y) = next(v for v in src.values() if v[0] == n)
            name = fr.get(n, "?")
            name = "" if name == en else name
            pos = "|%s|%g|%g" % (mp, float(x), float(y)) if mp else ""
            npcs[n] = "%s|%s|%s%s" % (name.replace('"', "'").replace("|", "/"), en.replace('"', "'").replace("|", "/"), area or "", pos)
            added_npcs += 1

def body(t): return "\n".join('  [%d] = "%s",' % (k, t[k]) for k in sorted(t))
text = text[:npc_blk.start(1)] + body(npcs) + text[npc_blk.end(1):]
drop_blk = re.search(r"ns\.RECIPE_DROPS = \{\n(.*?)\n\}", text, re.S)
text = text[:drop_blk.start(1)] + body(drops) + text[drop_blk.end(1):]
# « Butin rare du monde » ou une seule créature sans numéro (n|, w) : remplacés par la liste des créatures
from_blk = re.search(r"ns\.RECIPE_FROM = \{\n(.*?)\n\}", text, re.S)
lines = [l for l in from_blk.group(1).split("\n")
         if not (re.match(r'  \[(\d+)\] = "[nw][|"]', l) and int(re.match(r"  \[(\d+)\]", l).group(1)) in wt
                 and int(re.match(r"  \[(\d+)\]", l).group(1)) in drops)]
text = text[:from_blk.start(1)] + "\n".join(lines) + text[from_blk.end(1):]
NOTE = "-- Le 20/12/2026 : créatures et boss de What's Training? RecipeSources 12.1.1 (MIT), tools/merge_wt_drops.py.\n"
if NOTE not in text:
    text = text.replace("\n\n-- PNJ : ", "\n" + NOTE + "\n-- PNJ : ", 1)
OUT.write_text(text.replace("\n", nl), encoding="utf-8", newline="")
print("%d recettes complétées, %d PNJ ajoutés" % (changed, added_npcs))
