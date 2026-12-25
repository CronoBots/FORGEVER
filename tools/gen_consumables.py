#!/usr/bin/env python3
"""Génère FORGEVER/ConsommablesData.lua : plats « Bien nourri », élixirs, flacons, huiles, pierres et poisons de WoW Forever,
avec le buff qu'ils donnent et leurs caractéristiques.

Source : tables du client WoW Forever sur wago.tools (product=wowf) : Item, ItemSparse, ItemEffect, ItemXItemEffect,
SpellEffect, SpellMisc, SpellDuration, SpellItemEnchantment, SpellEquippedItems, au format CSV.
Usage : python tools/gen_consumables.py <dossier des CSV>"""
import collections, csv, os, sys
SRC = sys.argv[1]
BUILD = open(os.path.join(SRC, "BUILD.txt"), encoding="utf8").read().split()[0]
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "FORGEVER/ConsommablesData.lua")
def rows(t): return csv.DictReader(open(os.path.join(SRC, t + ".csv"), encoding="utf8"))
def num(v):
    try: return float(v)
    except ValueError: return 0.0
effects = {r["ID"]: r for r in rows("ItemEffect")}
use = collections.defaultdict(list)
for r in rows("ItemXItemEffect"):
    e = effects.get(r["ItemEffectID"])
    if e and e["TriggerType"] == "0": use[int(r["ItemID"])].append(int(e["SpellID"]))
item = {int(r["ID"]): r for r in rows("Item")}
sparse = {int(r["ID"]): r for r in rows("ItemSparse")}
spell = collections.defaultdict(list)
for r in rows("SpellEffect"): spell[int(r["SpellID"])].append(r)
duration = {r["ID"]: int(r["Duration"]) for r in rows("SpellDuration")}
lasts = {int(r["SpellID"]): duration.get(r["DurationIndex"], 0) for r in rows("SpellMisc")}
enchant = {int(r["ID"]): r for r in rows("SpellItemEnchantment")}
worn = {int(r["SpellID"]): r for r in rows("SpellEquippedItems")}

STAT = {0: "STR", 1: "AGI", 2: "STA", 3: "INT", 4: "SPI"}
SCHOOL = {2: "SPHOLY", 4: "SPFIRE", 8: "SPNAT", 16: "SPFROST", 32: "SPSHA", 64: "SPARC"}
def stats(s, scale=1):
    """Caractéristiques données par un buff (clés de l'addon, voir Data.lua)"""
    out = collections.OrderedDict()
    def add(k, v):
        if v: out[k] = out.get(k, 0) + v * scale
    for e in spell[s]:
        if e["Effect"] != "6": continue
        a, misc, v = int(e["EffectAura"]), int(e["EffectMiscValue_0"]), num(e["EffectBasePointsF"])
        if a == 29: add(STAT.get(misc), v) if misc in STAT else None
        elif a == 99: add("AP", v)
        elif a == 124: add("RAP", v)
        elif a == 13: add(SCHOOL.get(misc, "SPDMG" if misc in (126, 127) else None), v) if misc in SCHOOL or misc in (126, 127) else None
        elif a == 135: add("HEAL", v)
        elif a == 85: add("MP5", v)
        elif a in (290, 52, 57): add("CRIT", v)
        elif a in (54, 55): add("HIT", v)
        elif a == 674: add("ARMOR", v)
        elif a == 34: add("STA", v / 10)      # 10 points de vie : 1 Endurance
        elif a == 418: add("INT", v / 15)     # 15 points de mana : 1 Intelligence
    return out
def fmt(st): return ",".join("%s=%g" % (k, round(v, 2)) for k, v in st.items() if k)

EXTRA = {8410, 8411, 8412, 8423, 8424, 12451, 12455, 12457, 12458, 12460, 20079}  # Terres foudroyées, jujus, Zanza
out = []
for i, spells in sorted(use.items()):
    it, sp = item.get(i), sparse.get(i)
    if not it or not sp: continue
    name, cl, sub = sp["Display_lang"], it["ClassID"], it["SubclassID"]
    if "PÉRIMÉ" in name or "UNUSED" in name or "Test" in name or " OLD" in name: continue
    req = int(sp["RequiredLevel"])
    for s in spells:
        # Huiles, pierres, poisons : enchantement temporaire d'une arme (classe d'objet 2)
        ench = next((e for e in spell[s] if e["Effect"] in ("54", "360")), None)
        if ench and cl == "0" and sub == "8":
            w = worn.get(s)
            if not w or w["EquippedItemClass"] != "2": break
            e = enchant.get(int(ench["EffectMiscValue_0"])) or {}
            st = collections.OrderedDict()
            for k in range(3):
                kind, arg = e.get("Effect_%d" % k), int(e.get("EffectArg_%d" % k) or 0)
                if kind == "2": st["WDMG"] = st.get("WDMG", 0) + num(e["EffectPointsMin_%d" % k])
                elif kind == "3":
                    for a, v in stats(arg).items(): st[a] = st.get(a, 0) + v
            mask = int(w["EquippedItemSubclass"]) or 0
            rogue = sp.get("AllowableClass") == "8"
            if int(w["EquippedItemInvTypes"] or 0) & 0x2000 and not mask: mask = 0
            if not any(v for v in (mask, st)) and not rogue: break
            if mask == 1 << 20: break  # cannes à pêche
            out.append((i, "p" if rogue else "w", s, fmt(st), req, mask))
            break
        # Plats : le buff arrive après quelques secondes ; sa valeur est celle du plat
        fed, value = None, 1
        for e in spell[s]:
            t = int(e["EffectTriggerSpell"] or 0)
            if not t: continue
            if e["Effect"] == "6" and e["EffectAura"] in ("23", "227"):
                if lasts.get(t, 0) >= 540000: fed, value = t, num(e["EffectBasePointsF"]) if e["EffectAura"] == "227" else 1
                for f in spell[t]:
                    u = int(f["EffectTriggerSpell"] or 0)
                    if u and lasts.get(u, 0) >= 540000: fed = u
            elif e["Effect"] == "64" and sub == "5" and lasts.get(t, 0) >= 540000: fed = t
        if cl == "0" and fed:
            base = stats(fed)
            st = collections.OrderedDict((k, value if v == 1 and value > 1 else v) for k, v in base.items())
            if st: out.append((i, "f", fed, fmt(st), req, 0))
            break
        if (cl == "0" and sub in ("2", "3")) or i in EXTRA:
            if 540000 <= lasts.get(s, 0) <= 7200000:
                st = stats(s)
                if st: out.append((i, "l" if sub == "3" and cl == "0" else "e", s, fmt(st), req, 0))
            break
with open(OUT, "w", encoding="utf8", newline="\n") as f:
    f.write("local ADDON, ns = ...\n\n-- Consommables de WoW Forever : GÉNÉRÉ par tools/gen_consumables.py, ne pas modifier à la main.\n"
            "-- Source : tables du client WoW Forever " + BUILD + " lues sur wago.tools.\n"
            "-- Champs : f plat, e élixir, l flacon, w huile ou pierre, p poison | sort du buff | caractéristiques (CRIT et HIT en %, WDMG :\n"
            "-- dégâts de l'arme) | niveau | types d'arme permis (masque des sous-classes, 0 : toutes)\n"
            "ns.CONSUMABLES = {\n")
    for x in out: f.write('  [%d] = "%s|%d|%s|%d|%d",\n' % x)
    f.write("}\n")
print(len(out), collections.Counter(x[1] for x in out))
