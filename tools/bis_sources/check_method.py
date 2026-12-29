#!/usr/bin/env python3
"""Relit les pages de Method (WoW: Forever) et montre celles dont la date a changé depuis le relevé de method.json.

Method se télécharge normalement ; Icy Veins, Wowhead et Overgear se relisent dans un navigateur (voir README.md).
Le tableau « Pre-Raid BIS » donne le meilleur objet de chaque emplacement, « Alternatives » les suivants ; les autres
tableaux de la page (bijoux classés) complètent la fin de la liste. Le report dans method.json se fait à la main : deux
objets réservés chacun à un camp comptent pour un seul, les listes complètes passent avant les listes abordables.
Le script prévient aussi quand une page reçoit enfin sa liste de raid.

Usage : python3 tools/bis_sources/check_method.py
"""
import json, os, re, subprocess, time

HERE = os.path.dirname(os.path.abspath(__file__))
PATH = os.path.join(HERE, "method.json")
SLOT = {"head": "head", "helm": "head", "neck": "neck", "shoulder": "shoulders", "shoulders": "shoulders", "cloak": "back",
        "back": "back", "chest": "chest", "wrist": "wrist", "wrists": "wrist", "bracers": "wrist", "hands": "hands",
        "gloves": "hands", "waist": "waist", "belt": "waist", "legs": "legs", "feet": "feet", "boots": "feet",
        "ring": "finger", "rings": "finger", "trinket": "trinket", "trinkets": "trinket", "main hand": "mainhand",
        "main-hand": "mainhand", "one-hand": "mainhand", "off hand": "offhand", "off-hand": "offhand", "shield": "offhand",
        "weapon": "weapon", "two-hand": "weapon", "two hand": "weapon", "2h weapon": "weapon", "2h weapons": "weapon", "staff": "weapon", "1h weapon": "mainhand", "main-hand weapon": "mainhand",
        "finger": "finger", "bracer": "wrist", "1h": "mainhand", "2h": "weapon", "oh": "offhand", "idol": "ranged",
        "totem": "ranged", "libram": "ranged", "relic": "ranged", "wand": "ranged", "ranged": "ranged",
        "ranged weapon": "ranged", "bow": "ranged", "gun": "ranged"}

def text(h): return re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", h)).strip()

def read(url):
    r = subprocess.run(["curl", "-sL", "--fail", "-m", "40", "-A", "Mozilla/5.0", url], capture_output=True)
    return r.stdout.decode("utf-8", "replace") if r.returncode == 0 else None

def parse(html):
    """(date de la page, {emplacement: [objets]}, rangées non reconnues, objets de la partie « BIS Gear » de raid)"""
    date = re.search(r"[Uu]pdated[: ]*(?:on )?(\d{1,2}(?:st|nd|rd|th) \w+,? \d{4})", text(html))
    i = html.find('id="preraid-bis"')
    body = html[i:] if i >= 0 else ""
    cut = re.search(r"<h2[^>]*>\s*BIS Gear\s*</h2>", body, re.I)
    raid = body[cut.start():] if cut else ""
    raid = raid[:re.search(r"<h2[^>]*>\s*(?:Tier Sets|Trinkets)", raid, re.I).start()] if re.search(r"<h2[^>]*>\s*(?:Tier Sets|Trinkets)", raid, re.I) else raid[:20000]
    if cut: body = body[:cut.start()]
    slots, unknown = {}, []
    for tr in re.findall(r"(?s)<tr[^>]*>(.*?)</tr>", body):
        td = re.findall(r"(?s)<t[dh][^>]*>(.*?)</t[dh]>", tr)
        ids = [int(x) for x in re.findall(r"item=(\d+)", td[1])] if len(td) > 1 else []
        if not ids: continue
        g = SLOT.get(re.sub(r"\s*-\s*", "-", re.sub(r"\s*\d$", "", text(td[0]).strip("* :").lower())))
        if not g: unknown.append(text(td[0])); continue
        cur = slots.setdefault(g, [])
        cur += [x for x in ids if x not in cur]
    return date and date.group(1), slots, unknown, re.findall(r"item=(\d+)", raid)

# Nouvelle mise en page (druide Équilibre le 23/12/2026, les trois guerriers le 26) : un équipement complet (« Loadout »)
# puis un onglet par emplacement, pour le raid (« guide-bis ») et l'avant raid (« guide-pre-raid-bis »). L'objet de
# l'équipement complet passe en tête de son emplacement, le classement de l'onglet suit. « Main Hand » d'une spé à deux
# mains se range sous « twohand » dans method.json, à la main.
NEW_KEY = {"shoulder": "shoulders", "main_hand": "mainhand", "off_hand": "offhand", "two_hand": "twohand"}
NEW_LABEL = {"Head": "head", "Necklace": "neck", "Shoulders": "shoulders", "Back": "back", "Chest": "chest", "Wrists": "wrist",
             "Hands": "hands", "Waist": "waist", "Legs": "legs", "Feet": "feet", "Ring 1": "finger", "Ring 2": "finger",
             "Trinket 1": "trinket", "Trinket 2": "trinket", "Main Hand": "mainhand", "Off Hand": "offhand", "Two Hand": "twohand",
             "Ranged": "ranged", "Relic": "ranged"}

def parse_new(html):
    """{"pre": {emplacement: [objets]}, "raid": {…}} de la nouvelle mise en page ; vide si la page n'en est pas."""
    out = {}
    for kind, pref in (("pre", "guide-pre-raid-bis"), ("raid", "guide-bis")):
        slots = {}
        for m in re.finditer(r'(?s)<div[^>]*id="%s-ranking-([a-z_]+)"[^>]*role="tabpanel".*?</table>' % pref, html):
            cur = slots.setdefault(NEW_KEY.get(m.group(1), m.group(1)), [])
            cur += [int(x) for x in re.findall(r"item=(\d+)", m.group(0)) if int(x) not in cur]
        lm = re.search(r'(?s)<h3[^>]*id="%s-loadout-heading".*?(?=<h3)' % pref, html)
        first = {}
        for li in re.findall(r"(?s)<li.*?</li>", lm.group(0)) if lm else []:
            lab = re.search(r"(?s)<span[^>]*>\s*<span[^>]*>(.*?)</span>", li)
            it = re.search(r"(?s)<strong[^>]*>\s*<a[^>]*item=(\d+)", li)
            g = lab and NEW_LABEL.get(text(lab.group(1)))
            if g and it: first.setdefault(g, []).append(int(it.group(1)))
        for g, ids in first.items():
            slots[g] = ids + [x for x in slots.get(g, []) if x not in ids]
        if slots: out[kind] = slots
    return out

if __name__ == "__main__":
    J = json.load(open(PATH, encoding="utf-8"))
    changed = 0
    for spec, v in J["specs"].items():
        html = read(v["url"]); time.sleep(0.5)
        if not html: print("ILLISIBLE ", spec, v["url"]); continue
        date, slots, unknown, raid = parse(html)
        if raid: print("RAID      ", spec, ": la page a maintenant", len(set(raid)), "objets dans sa liste de raid")
        if unknown: print("NON LU    ", spec, unknown)
        if date == v["updated"]: continue
        changed += 1
        print("CHANGÉE   ", spec, v["updated"], "->", date)
        print("   ", json.dumps(slots))
        new = parse_new(html)
        if new: print("    nouvelle mise en page :", json.dumps(new))
    print(changed, "page(s) changée(s) depuis le relevé du", J["read"])
