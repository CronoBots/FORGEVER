#!/usr/bin/env python3
"""Génère FORGEVER/ObjetsSpeciauxData.lua : ce que certains objets ont de particulier, pour l'infobulle et pour ne
jamais les proposer à jeter (24/12/2026).

  L<n>   coffret verrouillé : crochetage n
  K<id>  s'ouvre avec la clé <id>
  O      s'ouvre (contient du butin)
  M<s>   monture (sort <s>)
  C<s>   compagnon (sort <s>)
  Q<q>   lance la quête <q>

Et deux autres listes :
  ns.ITEM_COMBINE   ce qui s'assemble (cartes de Sombrelune, fragments de carte, essences) : « résultat=pièce*n,pièce*n »
  ns.ITEM_CURRENCY  ce qu'un marchand peut prendre en paiement à la place de l'or

Source : tables du client WoW Forever (wago.tools, produit « wowf ») : ItemSparse (Flags, LockID, StartQuestID), Lock,
ItemXItemEffect, ItemEffect, SpellEffect, SpellReagents, ItemExtendedCost, Item. Rien n'est repris d'un autre addon.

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
    mount, pet, create = set(), set(), {}
    for r in rows(d, "SpellEffect.csv"):
        s = int(r["SpellID"])
        if int(r["Effect"]) == 24 and int(r["EffectItemType"]) > 0:
            create[s] = int(r["EffectItemType"])
        if int(r["EffectAura"]) == MOUNTED:
            mount.add(s)
        elif int(r["Effect"]) == SUMMON and int(r["EffectMiscValue_1"]) == CRITTER:
            pet.add(s)
    effect = {int(r["ID"]): int(r["SpellID"]) for r in rows(d, "ItemEffect.csv")}
    used = {int(r["ID"]) for r in rows(d, "ItemEffect.csv") if int(r["TriggerType"]) == 0}
    spells, onuse = {}, {}
    for r in rows(d, "ItemXItemEffect.csv"):
        s = effect.get(int(r["ItemEffectID"]))
        if s:
            spells.setdefault(int(r["ItemID"]), []).append(s)
            if int(r["ItemEffectID"]) in used:
                onuse.setdefault(int(r["ItemID"]), []).append(s)
    # Ce qui s'assemble : un objet dont l'usage crée un autre objet à partir de lui-même et d'autres pièces
    names = {int(r["ID"]): r["Display_lang"].strip() for r in rows(d, "ItemSparse.csv")}
    klass = {int(r["ID"]): int(r["ClassID"]) for r in rows(d, "Item.csv")}

    def real(i):
        n = names.get(i, "")
        u = n.upper()
        return bool(n) and not u.startswith(("[PH]", "OLD", "TEST ", "DEBUG", "MONSTER -")) and "DEPRECATED" not in u and "(DND)" not in u

    reagents = {}
    for r in rows(d, "SpellReagents.csv"):
        reagents[int(r["SpellID"])] = [(int(r[f"Reagent_{k}"]), int(r[f"ReagentCount_{k}"])) for k in range(8) if int(r[f"Reagent_{k}"]) > 0]
    combine = {}
    for i in sorted(onuse):
        for s in onuse[i]:
            parts = reagents.get(s)
            if s in create and parts and any(x == i for x, _ in parts) and real(i) and real(create[s]) and all(real(x) for x, _ in parts):
                combine.setdefault((create[s], tuple(parts)), None)
    # Ce qu'un marchand peut prendre en paiement
    currency = set()
    for r in rows(d, "ItemExtendedCost.csv"):
        for k in range(5):
            x = int(r[f"ItemID_{k}"])
            if x > 0 and real(x) and klass.get(x) not in (2, 4):
                currency.add(x)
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
            'ns.ITEM_SPECIAL = " ' + " ".join(out) + ' "\n'
            "-- Ce qui s'assemble : résultat=pièce*nombre,… (SpellReagents ; l'objet qui porte le sort d'assemblage est une des pièces)\n"
            'ns.ITEM_COMBINE = "' + ";".join(f"{res}=" + ",".join(f"{x}*{c}" for x, c in parts) for res, parts in sorted(combine)) + '"\n'
            "-- Ce qu'un marchand peut prendre en paiement (ItemExtendedCost), hors armes et armures\n"
            'ns.ITEM_CURRENCY = " ' + " ".join(str(x) for x in sorted(currency)) + ' "\n')
    print(len(combine), "assemblages,", len(currency), "monnaies")
    open(OUT, "w", encoding="utf-8", newline="\n").write(text)
    print(len(out), "objets :", " ".join(f"{k}={v}" for k, v in sorted(count.items())), "·", len(text) // 1024, "Ko")


if __name__ == "__main__":
    main(sys.argv[1])
