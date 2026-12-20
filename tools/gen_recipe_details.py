#!/usr/bin/env python3
"""Composants, paliers de couleur, catégorie et quantité de chaque recette de métier de WoW Forever.

Source : les tables du client Forever lui-même (wago.tools, produit « wowf ») : SpellReagents, SkillLineAbility,
SpellEffect et TradeSkillCategory (noms français et anglais), plus les correctifs de composants (08/12/2026 : coûts
baissés, news.blizzard.com/en-us/article/24315281). Contrôle facultatif : les recettes de l'addon
OneForAll (GPL-3.0-or-later), si son dossier est donné en second argument ; les écarts sont affichés, et les
recettes du client qu'il connaît en plus de « What's Training? » sont ajoutées.

Usage : python tools/gen_recipe_details.py <dossier des CSV> [dossier de OneForAll]
  CSV : https://wago.tools/db2/<Table>/csv?build=<build> → <Table>.csv
        TradeSkillCategory en deux langues : cat_frFR.csv et cat_enUS.csv (&locale=frFR, &locale=enUS)
"""
import csv
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = "1.60.1.71542"
# Lignes de compétence des métiers (les sous-lignes du client, 2937 à 2950, n'apparaissent que dans les catégories)
# Recettes de Forever absentes de « What's Training? » mais vendues en jeu (relevé de OneForAll, noms vérifiés sur
# Wowhead Forever) : zone du jeu et noms des vendeurs
AREAS = {"Mount Hyjal": 616, "Desolace": 405}
NPC_FR = {264797: "Aisarra Noctepré", 253139: "Gorhak", 253140: "Molkar"}
PROFS = {129, 164, 165, 171, 182, 185, 186, 197, 202, 333, 356, 393}
# Recettes du client absentes de « What's Training? » et sans vendeur connu (relevé de OneForAll 6.19, 20/12/2026) :
# ajoutées au livre avec leurs composants, source inconnue. Crystal Infused Bandage (30021) laissé de côté : son
# composant 23567 est un objet retiré du jeu (« DEPRECATED »).
NO_SOURCE = {22430: (17967, 300), 19106: (15141, 300), 1255241: (252683, 1)}  # objet créé, compétence exigée (OneForAll)


def rows(folder, name):
    with open(os.path.join(folder, name + ".csv"), encoding="utf-8") as f:
        yield from csv.DictReader(f)


def main():
    folder = sys.argv[1]
    ofa = sys.argv[2] if len(sys.argv) > 2 else None

    ours = {}
    line = None
    with open(os.path.join(ROOT, "FORGEVER", "RecipesData.lua"), encoding="utf-8") as f:
        for raw in f:
            m = re.match(r"\s*\[(\d+)\] = \{", raw)
            if m:
                line = int(m[1])
            m = re.match(r'\s*"(\d+)\|', raw)
            if m:
                ours[int(m[1])] = line

    reag = {}
    for r in rows(folder, "SpellReagents"):
        out = {}
        for i in range(8):
            item, n = int(r["Reagent_%d" % i]), int(r["ReagentCount_%d" % i])
            if item > 0 and n > 0:
                out[item] = out.get(item, 0) + n
        if out:
            reag[int(r["SpellID"])] = out
    # Correctifs envoyés par Blizzard après le build (https://wago.tools/hotfixes?search=<build>+spellreagents) : ils
    # remplacent les composants de la table. Fichier : { n° de ligne: { "push": n, "st": 1, "d": [ID, sort, objets, nombres, …] } }
    fixes = os.path.join(folder, "hotfix_SpellReagents.json")
    if os.path.exists(fixes):
        with open(fixes, encoding="utf-8") as f:
            for v in sorted(json.load(f).values(), key=lambda x: x["push"]):
                if v["st"] == 1 and v["d"][1] in reag:
                    reag[v["d"][1]] = {i: n for i, n in zip(v["d"][2], v["d"][3]) if i > 0 and n > 0}
    skill = {}
    for r in rows(folder, "SkillLineAbility"):
        if int(r["SkillLine"]) in PROFS:
            skill.setdefault(int(r["Spell"]), r)
    made = {}
    for r in rows(folder, "SpellEffect"):
        if r["Effect"] == "24":
            s = int(r["SpellID"])
            n = int(float(r["EffectBasePointsF"] or 0))
            made.setdefault(s, max(1, n))

    want = dict(ours)
    extra, npcs = {}, {}
    if ofa:
        seen, bad_r, bad_t = 0, [], []
        for path in glob.glob(os.path.join(ofa, "Data", "Professions", "*.lua")):
            with open(path, encoding="utf-8") as f:
                t = f.read()
            for m in re.finditer(r"\{s=(\d+),(.*?)\},?[ \t]*\r?\n", t):
                s, body = int(m[1]), m[2]
                seen += 1
                rr = re.search(r"r=\{(.*?\})\}", body)
                theirs = {int(a): int(n) for a, n in re.findall(r"\{(\d+),(\d+),", rr[1])} if rr else {}
                if theirs != reag.get(s, {}):
                    bad_r.append(s)
                lo, hi = re.search(r"\by=(\d+)", body), re.search(r"\bgr=(\d+)", body)
                if s in skill and lo and hi:
                    if int(lo[1]) != int(skill[s]["TrivialSkillLineRankLow"]) or int(hi[1]) != int(skill[s]["TrivialSkillLineRankHigh"]):
                        bad_t.append(s)
                sellers = re.findall(r'\{(\d+), "([^"]+)", "([^"]+)"[^{}]*?(?:fac="([AH])")?\}', body.split("src=", 1)[1]) if "src={v=" in body else []
                if s not in want and s in skill and s in reag and sellers:
                    want[s] = int(skill[s]["SkillLine"])
                    g = lambda key: (re.search(r"\b%s=(\d+)" % key, body) or [0, ""])[1]
                    v = []
                    for npc, nm, zone, fac in sellers:
                        npcs[int(npc)] = nm
                        v.append("%s:%s:%s" % (npc, AREAS[zone], fac))
                    extra.setdefault(want[s], []).append(
                        (s, "%d|%s|%s|%s|v||%s||||||%s||" % (s, g("req"), g("i"), g("ri"), g("lv"), ",".join(v))))
        print("OneForAll : %d recettes, composants différents : %s, paliers différents : %s" % (seen, bad_r, bad_t))

    for s, (item, req) in NO_SOURCE.items():
        if s not in want and s in skill and s in reag:
            want[s] = int(skill[s]["SkillLine"])
            extra.setdefault(want[s], []).append((s, "%d|%d|%d||||||||||||" % (s, req, item)))
    cats = {}
    names = {}
    for loc in ("frFR", "enUS"):
        with open(os.path.join(folder, "cat_%s.csv" % loc), encoding="utf-8") as f:
            for r in csv.DictReader(f):
                names.setdefault(int(r["ID"]), {})[loc] = (r["Name_lang"], int(r["OrderIndex"]))

    by = {}
    for s in want:
        if s not in reag:
            continue  # rangs de métier (Compagnon, Expert…) : aucun composant
        k = skill.get(s)
        cat = int(k["TradeSkillCategoryID"]) if k else 0
        if cat in names and names[cat]["enUS"][0].upper().startswith("SEASON OF"):
            cat = 0
        if cat not in names:
            cat = 0
        if cat:
            cats[cat] = names[cat]
        # Fils de récolte sans palier : rien à afficher
        lo = int(k["TrivialSkillLineRankLow"]) if k else 0
        hi = int(k["TrivialSkillLineRankHigh"]) if k else 0
        rs = ",".join("%d:%d" % (i, n) for i, n in reag[s].items())
        by.setdefault(want[s], []).append((s, "%d|%d|%d|%d|%d|%s" % (s, cat, lo, hi, made.get(s, 1), rs)))

    out = ["local ADDON, ns = ...", "",
           "-- Composants, paliers de couleur, catégorie et quantité fabriquée de chaque recette de métier.",
           "-- Source : tables du client WoW Forever %s (wago.tools) : SpellReagents, SkillLineAbility, SpellEffect," % BUILD,
           "-- TradeSkillCategory, et correctifs de composants de Blizzard (08/12/2026) ; contrôlées avec les recettes de",
           "-- OneForAll (GPL-3.0-or-later).",
           "-- Généré par tools/gen_recipe_details.py. Ne pas modifier à la main.",
           "-- Champs : sort|catégorie|jaune à|gris à|quantité|composant:nombre,…",
           "ns.RECIPE_DETAILS = {"]
    total = 0
    for line in sorted(by):
        out.append("  [%d] = {" % line)
        for _, t in sorted(by[line]):
            out.append('    "%s",' % t)
            total += 1
        out.append("  },")
    out.append("}")
    out.append("-- Catégories de la fenêtre de métier du jeu : { nom français, rang d'affichage }")
    out.append("ns.RECIPE_CATS = {")
    for c in sorted(cats):
        out.append('  [%d] = { "%s", %d },' % (c, cats[c]["frFR"][0].replace('"', '\\"'), cats[c]["frFR"][1]))
    out.append("}")
    if extra:
        out.append("-- Recettes vendues sur Forever que « What's Training? » n'a pas (relevé de OneForAll) : même format que RecipesData")
        out.append("for line, rows in pairs({")
        for line in sorted(extra):
            out.append("  [%d] = {" % line)
            for _, t in sorted(extra[line]):
                out.append('    "%s",' % t)
            out.append("  },")
        out.append("}) do")
        out.append("  local t = ns.RECIPES and ns.RECIPES[line]")
        out.append('  if t then')
        out.append("    -- (seulement celles que What's Training n'a toujours pas : la 12.1.0 en a repris la plupart)")
        out.append('    local have = {}')
        out.append('    for _, r in ipairs(t) do have[r:match("^(%d+)|") or ""] = true end')
        out.append('    for _, r in ipairs(rows) do if not have[r:match("^(%d+)|") or ""] then t[#t + 1] = r end end')
        out.append('  end')
        out.append("end")
        out.append("-- Leurs vendeurs (noms officiels, Wowhead Forever)")
        for n in sorted(npcs):
            out.append('if ns.ITEMS_NPC and not ns.ITEMS_NPC[%d] then ns.ITEMS_NPC[%d] = "%s" end' % (n, n, npcs[n]))
            out.append('if ns.ITEMS_NPC_FR and not ns.ITEMS_NPC_FR[%d] then ns.ITEMS_NPC_FR[%d] = "%s" end' % (n, n, NPC_FR[n]))
        print("%d recettes vendues ajoutées" % sum(len(x) for x in extra.values()))
    with open(os.path.join(ROOT, "FORGEVER", "RecipeDetailsData.lua"), "w", encoding="utf-8", newline="\r\n") as f:
        f.write("\n".join(out) + "\n")
    # Traductions anglaises des catégories : ajoutées à tools/i18n/en.json (sans écraser une traduction existante)
    p = os.path.join(ROOT, "tools", "i18n", "en.json")
    with open(p, encoding="utf-8") as f:
        raw = f.read()
    en = json.loads(raw)
    added = 0
    for c in cats:
        fr, e = cats[c]["frFR"][0], cats[c]["enUS"][0]
        if fr not in en and fr != e:
            en[fr] = e
            added += 1
    with open(p, "w", encoding="utf-8", newline="") as f:
        f.write(json.dumps(en, ensure_ascii=False, sort_keys=True) + ("\n" if raw.endswith("\n") else ""))
    print("%d recettes, %d catégories, %d traductions ajoutées" % (total, len(cats), added))


if __name__ == "__main__":
    main()
