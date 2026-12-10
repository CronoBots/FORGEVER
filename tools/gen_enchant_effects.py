#!/usr/bin/env python3
"""Effet de chaque enchantement de métier, en français et en anglais → FORGEVER/EnchantEffectsData.lua

Source : les tables du client WoW Forever (wago.tools, produit « wowf ») : SpellEffect (effet 53 : enchantement posé),
SpellItemEnchantment (texte officiel de l'enchantement, frFR et enUS) et SkillLineAbility (sorts de métier).

Usage : python tools/gen_enchant_effects.py <dossier des CSV>
  SpellEffect.csv, SkillLineAbility.csv : https://wago.tools/db2/<Table>/csv?build=<build>
  sie_frFR.csv, sie_enUS.csv : https://wago.tools/db2/SpellItemEnchantment/csv?build=<build>&locale=<langue>
"""
import csv
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = "1.60.1.71346"
PROFS = {"129", "164", "165", "171", "182", "185", "186", "197", "202", "333", "356", "393"}


def rows(folder, name):
    with open(os.path.join(folder, name + ".csv"), encoding="utf-8") as f:
        yield from csv.DictReader(f)


POINTS = {}  # (sort, effet 1 à 3) : valeur, pour les textes qui citent un autre sort


def clean(row, french=False):
    t = row["Name_lang"]
    t = re.sub(r"\$(\d+)[sSmM]([123])", lambda m: POINTS.get((m[1], m[2]), m[0]), t)
    t = re.sub(r"\$k([123])", lambda m: row["EffectPointsMin_%d" % (int(m[1]) - 1)], t)
    t = re.sub(r"\s+", " ", t.replace("\xa0", " ")).strip()
    # « Esprit +5 » → « +5 Esprit » : comme les autres gains de l'addon
    m = re.match(r"^([^+\d]+?) ?\+ ?(\d+ ?%?)$", t)
    t = "+%s %s" % (m[2], m[1]) if m else t
    # « +9 à l’Agilité » → « +9 Agilité », « +10 à la résistance au feu » → « +10 Résistance au feu », « +2% » → « +2 % »
    m = re.match(r"^(\+\d+) à (?:la |l[’'])(\w)(.*)$", t)
    t = m[1] + " " + m[2].upper() + m[3] if m and " et " not in t else t
    return re.sub(r"(\d)%", r"\1 %", t) if french else t


def main():
    folder = sys.argv[1]
    spells = {int(r["Spell"]) for r in rows(folder, "SkillLineAbility") if r["SkillLine"] in PROFS}
    with open(os.path.join(ROOT, "FORGEVER", "RecipesData.lua"), encoding="utf-8") as f:
        spells |= {int(x) for x in re.findall(r'"(\d+)\|', f.read())}
    fr = {r["ID"]: r for r in rows(folder, "sie_frFR")}
    en = {r["ID"]: r for r in rows(folder, "sie_enUS")}
    for r in rows(folder, "SpellEffect"):
        POINTS[(r["SpellID"], str(int(r["EffectIndex"]) + 1))] = "%g" % float(r["EffectBasePointsF"] or 0)
    out = {}
    for r in rows(folder, "SpellEffect"):
        s, e = int(r["SpellID"]), r["EffectMiscValue_0"]
        if r["Effect"] == "53" and s in spells and e in fr and e in en:
            a, b = clean(fr[e], True), clean(en[e])
            if a and "$" not in a + b and "|" not in a + b:
                out[s] = (a, b)
            else:
                print("écarté :", s, a, b)
    path = os.path.join(ROOT, "FORGEVER", "EnchantEffectsData.lua")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("local ADDON, ns = ...\n\n")
        f.write("-- Effet officiel de chaque enchantement de métier : sort = « français|anglais ». Généré par\n")
        f.write("-- tools/gen_enchant_effects.py depuis les tables du client WoW Forever (wago.tools, build %s).\n" % BUILD)
        f.write("ns.ENCHANT_EFFECTS = {\n")
        for s in sorted(out):
            f.write('  [%d] = "%s|%s",\n' % (s, out[s][0].replace('"', "'"), out[s][1].replace('"', "'")))
        f.write("}\n")
    print(len(out), "enchantements")


main()
