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
  ns.ITEM_KEYS      les clés (classe d'objet 13) et les objets divers qu'une serrure demande (Lock, type 1)

Source : tables du client WoW Forever (wago.tools, produit « wowf ») : ItemSparse (Flags, LockID, StartQuestID), Lock,
ItemXItemEffect, ItemEffect, SpellEffect, SpellReagents, ItemExtendedCost, Item. Rien n'est repris d'un autre addon.

Usage : python tools/gen_objets_speciaux.py <dossier des CSV>
"""
import csv, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "FORGEVER", "ObjetsSpeciauxData.lua")
HEARTHSTONE = 6948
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
    # (charges négatives : l'objet utilisé se consomme, en plus des composants de son sort)
    spent = {int(r["ID"]) for r in rows(d, "ItemEffect.csv") if int(r["Charges"]) < 0}
    burns = set()
    used = {int(r["ID"]) for r in rows(d, "ItemEffect.csv") if int(r["TriggerType"]) == 0}
    spells, onuse = {}, {}
    for r in rows(d, "ItemXItemEffect.csv"):
        s = effect.get(int(r["ItemEffectID"]))
        if s:
            spells.setdefault(int(r["ItemID"]), []).append(s)
            if int(r["ItemEffectID"]) in used:
                onuse.setdefault(int(r["ItemID"]), []).append(s)
                if int(r["ItemEffectID"]) in spent:
                    burns.add((int(r["ItemID"]), s))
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
                # (25/12/2026) l'objet utilisé et consommé s'ajoute aux composants : 2 essences demandées par le sort, plus
                # celle qu'on utilise, font 3 ; de même 39 + 1 éclats pour Atiesh
                parts = [(x, c + 1 if x == i and (i, s) in burns else c) for x, c in parts]
                combine.setdefault((create[s], tuple(parts)), None)
    # Ce qu'un marchand peut prendre en paiement. ItemExtendedCost liste tous les coûts prévus par le client, sans dire
    # si un marchand s'en sert : les objets ordinaires (consommables, sacs, munitions, recettes, matériaux de Classic,
    # montures, pierre de foyer) n'y sont pas gardés, rien ne montre qu'un marchand de Forever les prenne (25/12/2026).
    kind = {int(r["ID"]): (int(r["ClassID"]), int(r["SubclassID"])) for r in rows(d, "Item.csv")}

    def ordinary(x):
        c, s = kind.get(x, (15, 0))
        return (c in (1, 6, 9) or (c == 0 and s != 8) or (c == 7 and x < 200000) or (c, s) == (15, 5) or x == HEARTHSTONE
                or any(q in mount for q in spells.get(x, [])))

    currency = set()
    for r in rows(d, "ItemExtendedCost.csv"):
        for k in range(5):
            x = int(r[f"ItemID_{k}"])
            if x > 0 and real(x) and klass.get(x) not in (2, 4) and not ordinary(x):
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
            "-- Ce qui s'assemble : résultat=pièce*nombre,… (SpellReagents ; l'objet qui porte le sort d'assemblage est une des pièces,\n"
            "-- et compte une fois de plus quand l'utiliser le consomme : ItemEffect, charges)\n"
            'ns.ITEM_COMBINE = "' + ";".join(f"{res}=" + ",".join(f"{x}*{c}" for x, c in parts) for res, parts in sorted(combine)) + '"\n'
            "-- Ce qu'un marchand peut prendre en paiement (ItemExtendedCost), hors équipement et objets ordinaires\n"
            'ns.ITEM_CURRENCY = " ' + " ".join(str(x) for x in sorted(currency)) + ' "\n')
    # (classe 13 sans serrure et sans « key » dans le nom : objets que Forever range au trousseau, pas des clés)
    # Clés : la classe « clé » du jeu, plus les objets divers (classe 15) qu'une serrure demande. Les objets de quête
    # (classe 12) ont déjà leur ligne, et une étoffe ou un cuissot qu'une « serrure » consomme n'est pas une clé.
    klass = {int(r["ID"]): int(r["ClassID"]) for r in rows(d, "Item.csv")}
    names = {int(r["ID"]): r["Display_lang"] for r in rows(d, "ItemSparse.csv")}
    opener = set()
    for r in rows(d, "Lock.csv"):
        for i in range(8):
            if int(r[f"Type_{i}"]) == 1:
                opener.add(int(r[f"_Index_{i}"]))
    dead = ("deprecated", "(old)", "unused", "pvp - ", "nyi", "test")
    keys = sorted(i for i, n in names.items()
                  if ((klass.get(i) == 13 and (i in opener or "key" in n.lower())) or (klass.get(i) == 15 and i in opener))
                  and not any(w in n.lower() for w in dead))
    text += ("-- Clés et objets qu'une serrure demande (Item : classe 13 ; Lock : type 1, classe 15)\n"
             'ns.ITEM_KEYS = " ' + " ".join(str(x) for x in keys) + ' "\n')
    print(len(combine), "assemblages,", len(currency), "monnaies,", len(keys), "clés")
    open(OUT, "w", encoding="utf-8", newline="\n").write(text)
    print(len(out), "objets :", " ".join(f"{k}={v}" for k, v in sorted(count.items())), "·", len(text) // 1024, "Ko")


if __name__ == "__main__":
    main(sys.argv[1])
