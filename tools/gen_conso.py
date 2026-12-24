#!/usr/bin/env python3
"""Génère FORGEVER/ConsoData.lua : ce que rendent ou apportent les potions, bandages, parchemins et élixirs, pour
le dire dans l'infobulle en part de ta vie, de ton mana ou de tes caractéristiques (24/12/2026).

  P<vie>,<mana>            potion : rendus d'un coup (valeur moyenne)
  B<vie>,<secondes>        bandage : vie rendue en tout, et en combien de temps
  S<lettre><n>+…,<minutes> parchemin, élixir, flacon : s Force, a Agilité, e Endurance, i Intelligence, p Esprit,
                           t toutes les caractéristiques, r armure, h vie

Source : tables du client WoW Forever (wago.tools, produit « wowf ») : Item, ItemSparse, ItemXItemEffect, ItemEffect,
SpellEffect, SpellMisc, SpellDuration. Vérifié sur les infobulles du jeu (potion de soins mineure 88 à 113, bandage en
lin 84 en 6 s, parchemin d'agilité 5 pendant 30 min). Rien n'est repris d'un autre addon.

Usage : python tools/gen_conso.py <dossier des CSV>
"""
import csv, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "FORGEVER", "ConsoData.lua")
HEAL, ENERGIZE, AURA, PERIODIC_HEAL, MOD_STAT, MOD_RESIST, MOD_ARMOR, MOD_HEALTH = 10, 30, 6, 8, 29, 22, 674, 34
FOOD, BANDAGE = 5, 7
STAT = {0: "s", 1: "a", 2: "e", 3: "i", 4: "p", -1: "t"}


def rows(d, name):
    with open(os.path.join(d, name), encoding="utf-8") as f:
        yield from csv.DictReader(f)


def main(d):
    build = open(os.path.join(d, "BUILD.txt"), encoding="utf-8").read().split()[0]
    sub = {int(r["ID"]): int(r["SubclassID"]) for r in rows(d, "Item.csv") if r["ClassID"] == "0"}
    names = {int(r["ID"]): r["Display_lang"].strip() for r in rows(d, "ItemSparse.csv")}
    effect = {int(r["ID"]): r for r in rows(d, "ItemEffect.csv")}
    use = {}
    for r in rows(d, "ItemXItemEffect.csv"):
        e = effect.get(int(r["ItemEffectID"]))
        if e and int(e["TriggerType"]) == 0 and int(r["ItemID"]) in sub:
            use.setdefault(int(r["ItemID"]), []).append(int(e["SpellID"]))
    wanted = {s for l in use.values() for s in l}
    fx = {}
    for r in rows(d, "SpellEffect.csv"):
        if int(r["SpellID"]) in wanted and int(r["DifficultyID"]) == 0:
            fx.setdefault(int(r["SpellID"]), []).append(r)
    length = {int(r["ID"]): int(r["Duration"]) for r in rows(d, "SpellDuration.csv")}
    dur = {}
    for r in rows(d, "SpellMisc.csv"):
        s = int(r["ID"]) if "SpellID" not in r else int(r["SpellID"])
        if s in wanted and int(r["DifficultyID"]) == 0:
            dur[s] = length.get(int(r["DurationIndex"]), 0)
    out, count = [], {}
    for i in sorted(use):
        name = names.get(i, "")
        if not name or sub[i] == FOOD or "DEPRECATED" in name.upper() or name.upper().startswith(("OLD", "TEST", "[PH]")):
            continue
        code = None
        for s in use[i]:
            hp = mp = tick = period = 0
            stats = []
            for r in fx.get(s, []):
                e, aura, base, misc = int(r["Effect"]), int(r["EffectAura"]), float(r["EffectBasePointsF"]), int(r["EffectMiscValue_0"])
                if base <= 0:
                    continue
                if e == HEAL:
                    hp += base
                elif e == ENERGIZE and misc == 0:
                    mp += base
                elif e == AURA and aura == PERIODIC_HEAL and int(r["EffectAuraPeriod"]) > 0:
                    tick, period = base, int(r["EffectAuraPeriod"])
                elif e == AURA and aura == MOD_STAT and misc in STAT:
                    stats.append(f"{STAT[misc]}{round(base)}")
                elif e == AURA and aura in (MOD_RESIST, MOD_ARMOR) and misc == 1:
                    stats.append(f"r{round(base)}")
                elif e == AURA and aura == MOD_HEALTH:
                    stats.append(f"h{round(base)}")
            ms = dur.get(s, 0)
            if hp or mp:
                code = f"P{round(hp)},{round(mp)}"
            elif tick and sub[i] == BANDAGE and ms > 0:
                code = f"B{round(tick * ms / period)},{round(ms / 1000)}"
            elif stats and ms >= 300000:
                code = f"S{'+'.join(stats)},{round(ms / 60000)}"
            if code:
                break
        if code:
            out.append(f"{i}{code}")
            count[code[0]] = count.get(code[0], 0) + 1
    text = ("local _, ns = ...\n\n-- Potions (P vie,mana), bandages (B vie,secondes), parchemins et élixirs (S caractéristiques,minutes ; s Force,\n"
            "-- a Agilité, e Endurance, i Intelligence, p Esprit, t toutes, r armure, h vie).\n"
            f"-- Source : tables du client WoW Forever {build} (wago.tools) : Item, ItemEffect, SpellEffect, SpellMisc, SpellDuration.\n"
            "-- Généré par tools/gen_conso.py : ne pas modifier à la main.\n"
            f'ns.CONSO_BUILD = "{build}"\n'
            'ns.CONSO = " ' + " ".join(out) + ' "\n')
    open(OUT, "w", encoding="utf-8", newline="\n").write(text)
    print(len(out), "objets :", " ".join(f"{k}={v}" for k, v in sorted(count.items())), "·", len(text) // 1024, "Ko")


if __name__ == "__main__":
    main(sys.argv[1])
