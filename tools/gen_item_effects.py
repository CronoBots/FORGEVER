#!/usr/bin/env python3
"""Génère FORGEVER/ItemEffectsData.lua : les effets d'objets chiffrés (24/12/2026).

Jusqu'ici un effet sans stat (« Chances quand vous touchez : 300 points de dégâts de nature », attaque en plus de la
Main de justice) ne comptait pas dans la note d'un objet. Ici il devient un nombre de dégâts par seconde, la clé PROC,
que la note compte comme du DPS d'arme (Core.lua, ns:ScoreItem).

Sources (aucun code repris, des données seulement) :
- la base de WoWSims Forever (assets/database/db.json) : pour chaque objet, le sort déclenché, sa fréquence
  (« ppm » : fois par minute, ou chance par coup), son temps de recharge interne ;
- les tables du jeu Forever (wago.tools, product=wowf) : SpellEffect (dégâts, dégâts sur la durée, attaques en plus,
  hâte), SpellMisc + SpellDuration (durée, école), SpellAuraOptions (ce qui déclenche l'effet), ItemEffect (charges).

Ce qui est compté, et comment :
- dégâts directs : moyenne du sort × fois par minute ÷ 60 ;
- dégâts sur la durée : dégâts par seconde du sort × part du temps où il est posé (un nouveau coup le relance) ;
- drain de vie : comme des dégâts directs ;
- attaque en plus : chance × coups × un coup blanc de main droite ;
- hâte de mêlée (à l'usage ou au coup) : % × part du temps actif, en hâte (10 par %).
Hypothèses, les mêmes pour tous les objets (une note sert à comparer) :
- une arme touche 60 ÷ vitesse × 1,15 fois par minute (les techniques comptent pour 15 %) ;
- un objet qui n'est pas une arme voit 30 coups par minute ;
- le résultat se lit comme du DPS d'arme : dégâts magiques × 1, dégâts physiques d'un sort × 0,8 (armure, sans critique) ;
- pas de puissance des sorts ajoutée : ces sorts n'en profitent pas.
Laissé de côté (reste « effet non noté ») : étourdissements, ralentissements, baisses d'armure ou de stats sur la
cible, soins, mana, rage, invocations, effets « quand on te frappe », objets à charges.

Usage : python tools/gen_item_effects.py <db.json WoWSims> <dossier des CSV wago>
"""
import csv, json, math, os, re, sys, collections

HITS_OTHER = 30.0       # coups par minute vus par un objet qui n'est pas une arme
SPECIALS = 1.15         # techniques en plus des coups blancs
PHYS, MAGIC = 0.8, 1.0  # par rapport à un point de DPS d'arme (lui aussi réduit par l'armure, mais porté par les critiques)
# Coups « donnés » dans le masque de déclenchement (mêlée, technique de mêlée, distance, technique à distance)
DONE = 0x4 | 0x10 | 0x40 | 0x100
TAKEN = 0x8 | 0x20 | 0x80 | 0x200 | 0x2000 | 0x20000


def load(db_path, wago):
    db = json.load(open(db_path, encoding="utf-8"))
    def rows(name): return csv.DictReader(open(os.path.join(wago, name + ".csv"), encoding="utf-8"))
    eff = collections.defaultdict(list)
    for r in rows("SpellEffect"): eff[int(r["SpellID"])].append(r)
    dur = {int(r["ID"]): int(r["Duration"]) for r in rows("SpellDuration")}
    misc = {}
    for r in rows("SpellMisc"):
        if int(r["DifficultyID"]) == 0: misc[int(r["SpellID"])] = (dur.get(int(r["DurationIndex"]), 0), int(r["SchoolMask"]))
    mask = {int(r["SpellID"]): int(r["ProcTypeMask_0"]) for r in rows("SpellAuraOptions") if int(r["DifficultyID"]) == 0}
    charges = collections.defaultdict(int)
    ie = {int(r["ID"]): r for r in rows("ItemEffect")}
    for r in rows("ItemXItemEffect"):
        e = ie.get(int(r["ItemEffectID"]))
        if e and int(e["Charges"]) != 0: charges[(int(r["ItemID"]), int(e["SpellID"]))] = int(e["Charges"])
    return db, eff, misc, mask, charges


def spell_damage(sid, eff, misc, depth=0):
    """(dégâts directs, dégâts par seconde sur la durée, durée en s) du sort, sorts déclenchés compris (un niveau)."""
    d, school = misc.get(sid, (0, 1))
    k = PHYS if school == 1 else MAGIC
    direct, dot = 0.0, 0.0
    for r in eff.get(sid, []):
        e, a, bp = int(r["Effect"]), int(r["EffectAura"]), float(r["EffectBasePointsF"])
        if e in (2, 9) and bp > 0: direct += bp * k           # dégâts d'école, drain de vie
        elif e == 6 and a == 3 and bp > 0 and int(r["EffectAuraPeriod"]) > 0 and d > 0:
            dot += bp / (int(r["EffectAuraPeriod"]) / 1000.0) * k
        elif e == 64 and depth == 0 and int(r["EffectTriggerSpell"]):
            d2, t2, _ = spell_damage(int(r["EffectTriggerSpell"]), eff, misc, 1)
            direct += d2  # (dégâts sur la durée d'un sort déclenché : laissés, durée incertaine)
    return direct, dot, (d / 1000.0 if d > 0 else 0)


def per_minute(e, it):
    """Déclenchements par minute d'un effet au coup ; None quand la base ne donne pas de fréquence."""
    p = e.get("proc") or {}
    speed = it.get("weaponSpeed") or 0
    is_weapon = it.get("type") in (13, 14) and speed > 0
    hits = (60.0 / speed * SPECIALS) if is_weapon else HITS_OTHER
    if p.get("ppm"): n = p["ppm"] if is_weapon else p["ppm"]
    elif p.get("procChance"): n = hits * p["procChance"]
    else: return None, hits, is_weapon
    if p.get("icdMs"): n = min(n, 60000.0 / p["icdMs"])
    return n, hits, is_weapon


def main(db_path, wago):
    db, eff, misc, mask, charges = load(db_path, wago)
    out, left = {}, collections.Counter()
    for it in db["items"]:
        if it.get("quality", 0) < 2: continue
        so = it.get("scalingOptions", {}).get("0", {})
        proc, haste, why = 0.0, 0.0, []
        for e in it.get("itemEffects") or []:
            if (e.get("scalingOptions") or {}).get("0", {}).get("stats"): continue  # (déjà dans les stats de la base)
            sid = e.get("buffId")
            if not sid or charges.get((it["id"], sid)): continue
            m = re.search(r"\((\d+)\)\s*$", e.get("buffName") or "")
            aura = int(m.group(1)) if m else None
            trig = mask.get(aura, 0) if aura else 0
            if trig and not (trig & DONE): left["quand on te frappe"] += 1; continue
            rows = eff.get(sid, [])
            if e.get("proc"):
                n, hits, is_weapon = per_minute(e, it)
                if not n: continue
                direct, dot, d = spell_damage(sid, eff, misc)
                v = direct * n / 60.0
                if dot and d: v += dot * (1 - math.exp(-n * d / 60.0))
                for r in rows:
                    if int(r["Effect"]) == 19:  # attaque en plus : un coup blanc de main droite
                        if is_weapon and so.get("weaponDamageMin"):
                            swing = (so["weaponDamageMin"] + so["weaponDamageMax"]) / 2.0 * 1.6
                        else:
                            lvl = it.get("reqLvl") or 60
                            swing = 50.0 * lvl / 60 * 2.6 * 1.6  # arme de référence : 50 DPS au niveau 60, vitesse 2,6
                        v += n * float(r["EffectBasePointsF"]) * swing / 60.0
                    elif int(r["Effect"]) == 6 and int(r["EffectAura"]) == 319 and float(r["EffectBasePointsF"]) > 0:
                        dd = (e.get("effectDurationMs") or 0) / 1000.0
                        if dd: haste += float(r["EffectBasePointsF"]) * (1 - math.exp(-n * dd / 60.0)) * 10
                if v > 0: proc += v
                elif not haste: left["au coup, autre"] += 1
            elif e.get("onUse"):
                cd = (e["onUse"].get("cooldownMs") or 0) / 1000.0
                dd = (e.get("effectDurationMs") or 0) / 1000.0
                got = False
                for r in rows:
                    if int(r["Effect"]) == 6 and int(r["EffectAura"]) == 319 and float(r["EffectBasePointsF"]) > 0 and cd and dd:
                        haste += float(r["EffectBasePointsF"]) * min(1, dd / max(dd, cd)) * 10; got = True
                if not got: left["à l'usage, autre"] += 1
            else: left["équipé, autre"] += 1
        parts = []
        if round(proc, 1) > 0: parts.append("PROC=%g" % round(proc, 1))
        if round(haste, 1) > 0: parts.append("HASTE=%g" % round(haste, 1))
        if parts: out[it["id"]] = (",".join(parts), it["name"])
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "FORGEVER", "ItemEffectsData.lua")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("local ADDON, ns = ...\n-- Fichier généré par tools/gen_item_effects.py (base de WoWSims Forever + tables du jeu Forever, wago.tools) :\n"
                "-- ne pas modifier à la main. Effets d'objets chiffrés : PROC = dégâts par seconde de l'effet (compté comme du DPS\n"
                "-- d'arme), HASTE = hâte moyenne (10 par %). Hypothèses : tools/gen_item_effects.py.\n")
        f.write('ns.ITEM_EFFECTS_BUILD = "%s"\n' % open(os.path.join(wago, "BUILD.txt")).read().strip())
        f.write("ns.ITEM_EFFECTS = {\n")
        for i in sorted(out): f.write('  [%d] = "%s", -- %s\n' % (i, out[i][0], out[i][1]))
        f.write("}\n")
    print(len(out), "objets chiffrés ; laissés :", dict(left))
    return out


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
