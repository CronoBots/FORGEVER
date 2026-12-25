#!/usr/bin/env python3
"""Génère FORGEVER/ConsoData.lua : ce que rendent ou apportent les potions, bandages, parchemins et élixirs, pour
le dire dans l'infobulle en part de ta vie, de ton mana ou de tes caractéristiques (24/12/2026).

  P<vie>,<mana>            potion : rendus d'un coup (valeur moyenne)
  B<vie>,<secondes>        bandage : vie rendue en tout, et en combien de temps
  S<lettre><n>+…,<minutes> parchemin, élixir, flacon : s Force, a Agilité, e Endurance, i Intelligence, p Esprit,
                           t toutes les caractéristiques, r armure, h vie
  W<lettre><n>+…,<minutes> repas « bien nourri » : les mêmes lettres, plus d dégâts des sorts, g soins, k puissance
                           d'attaque, m mana toutes les 5 secondes, v vie toutes les 5 secondes, c % de critique. Le repas lance un
                           effet périodique (aura 227) qui porte la valeur et déclenche le sort « bien nourri ».

Source : tables du client WoW Forever (wago.tools, produit « wowf ») : Item, ItemSparse, ItemXItemEffect, ItemEffect,
SpellEffect, SpellMisc, SpellDuration. Vérifié sur les infobulles du jeu (potion de soins mineure 88 à 113, bandage en
lin 84 en 6 s, parchemin d'agilité 5 pendant 30 min ; steak de coyote 3 Agilité, soupe de sombrenageoire 22 dégâts des
sorts, omelette de monstre 15 Endurance, 15 min). Rien n'est repris d'un autre addon.

Usage : python tools/gen_conso.py <dossier des CSV>
"""
import csv, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "FORGEVER", "ConsoData.lua")
HEAL, ENERGIZE, AURA, PERIODIC_HEAL, MOD_STAT, MOD_RESIST, MOD_ARMOR, MOD_HEALTH = 10, 30, 6, 8, 29, 22, 674, 34
FOOD, BANDAGE = 5, 7
FED, MOD_DAMAGE, MOD_HEALING, MOD_AP, MOD_POWER_REGEN, MOD_REGEN = 227, 13, 135, 99, 85, 161
MOD_RANGED_AP, MOD_SKILL, MOD_CRIT = 124, 30, 290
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
    all_fx = [r for r in rows(d, "SpellEffect.csv") if int(r["DifficultyID"]) == 0]
    for r in all_fx:
        if int(r["SpellID"]) in wanted:
            fx.setdefault(int(r["SpellID"]), []).append(r)
    # (les sorts « bien nourri » déclenchés par un repas)
    fed = {int(r["EffectTriggerSpell"]) for l in fx.values() for r in l if int(r["EffectAura"]) == FED and int(r["EffectTriggerSpell"]) > 0}
    for r in all_fx:
        if int(r["SpellID"]) in fed:
            fx.setdefault(int(r["SpellID"]), []).append(r)
    wanted |= fed
    length = {int(r["ID"]): int(r["Duration"]) for r in rows(d, "SpellDuration.csv")}
    dur = {}
    for r in rows(d, "SpellMisc.csv"):
        s = int(r["ID"]) if "SpellID" not in r else int(r["SpellID"])
        if s in wanted and int(r["DifficultyID"]) == 0:
            dur[s] = length.get(int(r["DurationIndex"]), 0)
    out, count, unknown = [], {}, {}
    for i in sorted(use):
        name = names.get(i, "")
        if not name or "DEPRECATED" in name.upper() or name.upper().startswith(("OLD", "TEST", "[PH]")):
            continue
        code = None
        if sub[i] == FOOD:
            for s in use[i]:
                for r in fx.get(s, []):
                    t, val = int(r["EffectTriggerSpell"]), float(r["EffectBasePointsF"])
                    if int(r["EffectAura"]) != FED or t <= 0 or val <= 0:
                        continue
                    stats = []
                    for q in fx.get(t, []):
                        aura, misc = int(q["EffectAura"]), int(q["EffectMiscValue_0"])
                        if int(q["Effect"]) != AURA:
                            continue
                        letter = (STAT.get(misc) if aura == MOD_STAT else "d" if aura == MOD_DAMAGE and misc & 126 else "g" if aura == MOD_HEALING
                                  else "k" if aura == MOD_AP else "m" if aura == MOD_POWER_REGEN and misc == 0 else "v" if aura == MOD_REGEN
                                  else "r" if aura in (MOD_RESIST, MOD_ARMOR) and misc == 1 else "h" if aura == MOD_HEALTH else None)
                        if aura == MOD_RANGED_AP and not any(x[0] == "k" for x in stats):
                            letter = "k"
                        elif aura == MOD_RANGED_AP or aura == MOD_SKILL:
                            continue
                        if aura == MOD_CRIT:
                            letter = "c"
                        if letter:
                            stats.append(f"{letter}{round(val)}")
                        else:
                            unknown[aura] = unknown.get(aura, 0) + 1
                    ms = dur.get(t, 0)
                    if stats and ms >= 300000:
                        code = f"W{'+'.join(stats)},{round(ms / 60000)}"
            if code:
                out.append(f"{i}{code}")
                count["W"] = count.get("W", 0) + 1
            continue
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
                    # (25/12/2026) le même gain donné à toi et à ta cible (boisson pétillante, 23164) : deux effets, un seul gain
                    if f"{STAT[misc]}{round(base)}" not in stats:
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
            "-- a Agilité, e Endurance, i Intelligence, p Esprit, t toutes, r armure, h vie), repas « bien nourri » (W, mêmes\n"
            "-- lettres, plus d dégâts des sorts, g soins, k puissance d'attaque, m mana et v vie toutes les 5 secondes, c % de critique).\n"
            f"-- Source : tables du client WoW Forever {build} (wago.tools) : Item, ItemEffect, SpellEffect, SpellMisc, SpellDuration.\n"
            "-- Généré par tools/gen_conso.py : ne pas modifier à la main.\n"
            f'ns.CONSO_BUILD = "{build}"\n'
            'ns.CONSO = " ' + " ".join(out) + ' "\n')
    open(OUT, "w", encoding="utf-8", newline="\n").write(text)
    if unknown:
        print("effets « bien nourri » non repris (aura : nombre) :", unknown)
    print(len(out), "objets :", " ".join(f"{k}={v}" for k, v in sorted(count.items())), "·", len(text) // 1024, "Ko")


if __name__ == "__main__":
    main(sys.argv[1])
