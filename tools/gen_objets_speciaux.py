#!/usr/bin/env python3
"""Génère FORGEVER/ObjetsSpeciauxData.lua : ce que certains objets ont de particulier, pour l'infobulle et pour ne
jamais les proposer à jeter (24/12/2026).

  L<n>   coffret verrouillé : crochetage n
  K<id>  s'ouvre avec la clé <id>
  O      s'ouvre (contient du butin)
  M<s>   monture (sort <s>)
  C<s>   compagnon (sort <s>)
  Q<q>   lance la quête <q>

Source : tables du client WoW Forever (wago.tools, produit « wowf ») : ItemSparse (Flags, LockID, StartQuestID), Lock,
ItemXItemEffect, ItemEffect, SpellEffect. Rien n'est repris d'un autre addon.

Usage : python tools/gen_objets_speciaux.py <dossier des CSV>
"""
import csv, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "FORGEVER", "ObjetsSpeciauxData.lua")
HAS_LOOT, LOCKPICKING, MOUNTED, SUMMON, CRITTER = 0x4, 1, 78, 28, 41


def rows(d, name):
    with open(os.path.join(d, name), encoding="utf-8") as f:
        yield from csv.DictReader(f)


def main(d):
    build = open(os.path.join(d, "BUILD.txt"), encoding="utf-8").read().split()[0]
    locks = {}
    for r in rows(d, "Lock.csv"):
        skill, key = None, None
        for i in range(8):
            t, idx, need = int(r[f"Type_{i}"]), int(r[f"_Index_{i}"]), int(r[f"Skill_{i}"])
            if t == 2 and idx == LOCKPICKING:
                skill = need
            elif t == 1 and idx > 0:
                key = idx
        locks[int(r["ID"])] = (skill, key)
    mount, pet = set(), set()
    for r in rows(d, "SpellEffect.csv"):
        s = int(r["SpellID"])
        if int(r["EffectAura"]) == MOUNTED:
            mount.add(s)
        elif int(r["Effect"]) == SUMMON and int(r["EffectMiscValue_1"]) == CRITTER:
            pet.add(s)
    effect = {int(r["ID"]): int(r["SpellID"]) for r in rows(d, "ItemEffect.csv")}
    spells = {}
    for r in rows(d, "ItemXItemEffect.csv"):
        s = effect.get(int(r["ItemEffectID"]))
        if s:
            spells.setdefault(int(r["ItemID"]), []).append(s)
    out, count = [], {}
    for r in rows(d, "ItemSparse.csv"):
        i = int(r["ID"])
        name = r["Display_lang"].strip()
        if not name or name.upper().startswith(("[PH]", "OLD", "DEPRECATED", "TEST ", "MONSTER -")) or "DEPRECATED" in name.upper():
            continue
        code = None
        lock = locks.get(int(r["LockID"] or 0))
        if lock and lock[0] is not None:
            code = f"L{lock[0]}"
        elif lock and lock[1]:
            code = f"K{lock[1]}"
        elif int(r["Flags_0"]) & HAS_LOOT:
            code = "O"
        else:
            for s in spells.get(i, []):
                if s in mount:
                    code = f"M{s}"
                elif s in pet:
                    code = f"C{s}"
                if code:
                    break
            if not code and int(r["StartQuestID"] or 0) > 0:
                code = f"Q{int(r['StartQuestID'])}"
        if code:
            out.append(f"{i}{code}")
            count[code[0]] = count.get(code[0], 0) + 1
    text = ("local _, ns = ...\n\n-- Objets particuliers : coffret verrouillé (L + crochetage), s'ouvre avec une clé (K + clé), s'ouvre (O), monture\n"
            "-- (M + sort), compagnon (C + sort), lance une quête (Q + quête).\n"
            f"-- Source : tables du client WoW Forever {build} (wago.tools) : ItemSparse, Lock, ItemEffect, SpellEffect.\n"
            "-- Généré par tools/gen_objets_speciaux.py : ne pas modifier à la main.\n"
            f'ns.ITEM_SPECIAL_BUILD = "{build}"\n'
            'ns.ITEM_SPECIAL = " ' + " ".join(out) + ' "\n')
    open(OUT, "w", encoding="utf-8", newline="\n").write(text)
    print(len(out), "objets :", " ".join(f"{k}={v}" for k, v in sorted(count.items())), "·", len(text) // 1024, "Ko")


if __name__ == "__main__":
    main(sys.argv[1])
