#!/usr/bin/env python3
"""Met à jour les poids des stats de FORGEVER/Data.lua avec les simulations publiées par swingtimer.com.

Usage : python3 tools/gen_weights.py <stat-weights.json>
  Source : https://swingtimer.com/data/answers/stat-weights.json (page : https://swingtimer.com/wow-forever/stat-weights/)

Ne touche que les poids simulés (Force, Agilité, Intelligence, Esprit, MP5, critique, toucher, hâte, Endurance des tanks) ;
l'expertise (préréglages de WoWSims), le DPS d'arme et les règles du jeu écrits à la main restent.

Toucher : la simulation ajoute 2 % de toucher à un équipement qui en porte déjà. Quand une partie de ces 2 % passe le
plafond de 8 % (arme à deux mains, ou une main et bouclier), elle ne compte pas : la valeur est ramenée au toucher utile.
Même règle pour les sorts, plafond de 17 %.
Au plafond, ou presque (moins de 10 % de la valeur du critique), la mesure ne dit rien du toucher sous le plafond : la
dernière valeur mesurée sous le plafond reste ; sans aucune, 0, et Data.lua prend la valeur du critique.
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILDS = {  # (spé, variante) du fichier -> profil de l'addon
    ("warrior-arms", "arms"): "WARRIOR_ARMS", ("warrior-fury", "fury"): "WARRIOR_FURY", ("warrior-fury", "fury2h"): "WARRIOR_FURY_2H",
    ("warrior-protection", "prot"): "WARRIOR_PROT",
    ("paladin-holy", "holy"): "PALADIN_HOLY", ("paladin-protection", "prot"): "PALADIN_PROT", ("paladin-retribution", "ret"): "PALADIN_RET",
    ("paladin-retribution", "shockadin"): "PALADIN_SHOCK",
    ("hunter-beast-mastery", "bm"): "HUNTER_BM", ("hunter-marksmanship", "mm"): "HUNTER_MM", ("hunter-survival", "svranged"): "HUNTER_SV",
    ("hunter-survival", "weave"): "HUNTER_SV_WEAVE", ("hunter-survival", "sv"): "HUNTER_SV_MELEE",
    ("rogue-assassination", "mut"): "ROGUE_ASSA", ("rogue-combat", "combat"): "ROGUE_COMBAT", ("rogue-combat", "combatbs"): "ROGUE_COMBAT_BS",
    ("rogue-combat", "combatvenom"): "ROGUE_COMBAT_VENOM", ("rogue-subtlety", "sub"): "ROGUE_SUB", ("rogue-subtlety", "hemosf"): "ROGUE_HEMO_SF",
    ("priest-discipline", "disc"): "PRIEST_DISC", ("priest-holy", "holy"): "PRIEST_HOLY", ("priest-shadow", "shadow"): "PRIEST_SHADOW",
    ("shaman-elemental", "ele"): "SHAMAN_ELE", ("shaman-enhancement", "enh"): "SHAMAN_ENH", ("shaman-restoration", "resto"): "SHAMAN_RESTO",
    ("mage-arcane", "arcane"): "MAGE_ARCANE", ("mage-arcane", "arcanefire"): "MAGE_ARCANE_FIRE", ("mage-fire", "fire"): "MAGE_FIRE",
    ("mage-fire", "frostfire"): "MAGE_FROSTFIRE", ("mage-frost", "frost"): "MAGE_FROST", ("mage-frost", "frostmed"): "MAGE_FROST_AM",
    ("warlock-affliction", "aff"): "WARLOCK_AFF", ("warlock-affliction", "smruin"): "WARLOCK_SMRUIN", ("warlock-demonology", "demoshadow"): "WARLOCK_DEMO",
    ("warlock-demonology", "demo"): "WARLOCK_DEMO_FIRE", ("warlock-destruction", "destro"): "WARLOCK_DESTRO",
    ("druid-balance", "balance"): "DRUID_BALANCE", ("druid-feral-dps", "cat"): "DRUID_FERAL", ("druid-feral-tank", "bear"): "DRUID_BEAR",
    ("druid-restoration", "resto"): "DRUID_RESTO",
}
STAT = {"str": "STR", "agi": "AGI", "int": "INT", "spi": "SPI", "mp5": "MP5", "crit": "CRIT", "spellCrit": "CRIT", "hit": "HIT",
        "spellHit": "HIT", "haste": "HASTE", "sta": "STA"}
ORDER = ["HEAL", "SP", "SPDMG", "SPARC", "SPFIRE", "SPFROST", "SPHOLY", "SPNAT", "SPSHA", "RAP", "AP", "FAP", "STR", "AGI", "INT",
         "MP5", "CRIT", "HIT", "HASTE", "SPI", "STA", "EXP", "DPS"]
HAND_INT = {"PALADIN_RET", "PALADIN_SHOCK", "SHAMAN_ENH"}
STEP, CAP = 2, 8  # % de toucher ajoutés par la simulation ; plafond en mêlée
SPELL_CAP = 17  # plafond des sorts (ns.DEFAULT_CAPS.spell de Data.lua)


def main(path):
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    new = {}
    for b in data["builds"]:
        key = BUILDS.get((b["specId"], b["variantId"]))
        if not key:
            print("ignoré :", b["specId"], b["variantId"])
            continue
        w = {}
        for x in b["weights"]:
            k = STAT.get(x["key"])
            if k:
                w[k] = max(0, x["relative"])
        sheet = b["sheet"]
        if "hit" in {x["key"] for x in b["weights"]} and w.get("HIT") and sheet.get("oh") in (None, "—") or key == "WARRIOR_PROT":
            useful = CAP - sheet["hit"]
            if 0 < useful < STEP:
                w["HIT"] = w["HIT"] * STEP / useful
        # (29/12/2026) pareil pour les sorts : équipement simulé à 16,5 % de toucher, seul 0,5 % des 2 % ajoutés sert
        if "spellHit" in {x["key"] for x in b["weights"]} and w.get("HIT"):
            useful = SPELL_CAP - sheet["spellHit"]
            if 0 < useful < STEP:
                w["HIT"] = w["HIT"] * STEP / useful
        new[key] = w
    miss = set(BUILDS.values()) - set(new)
    assert not miss, miss
    p = os.path.join(ROOT, "FORGEVER", "Data.lua")
    with open(p, encoding="utf-8", newline="") as f:
        s = f.read()
    for key, w in new.items():
        # (une deuxième ligne, écrite à la main, suit parfois : puissance des sorts et Intelligence des spés à deux
        # écoles ; elle reste telle quelle, et ses stats ne sont pas réécrites sur la première)
        m = re.search(r"(P\.%s = .*?\r?\n  w = \{ )(.*?)( \} \}|,\r?\n    (.*?) \} \})" % key, s)
        assert m, key
        hand = set(re.findall(r"(\w+) = [\d.]+", m[4] or ""))
        w = {k: v for k, v in w.items() if k not in hand}
        old = dict((a, float(v)) for a, v in re.findall(r"(\w+) = ([\d.]+)", m[2]))
        # (Vindicte, Shockadin, Amélioration : l'Intelligence vient des préréglages de WoWSims, swingtimer ne la mesure pas)
        res = {k: v for k, v in old.items() if k not in STAT.values() or (k == "INT" and key in HAND_INT and "INT" not in w)}
        for k, v in w.items():
            if v >= 0.005 or k in ("HIT", "INT"):
                res[k] = v
        res["HIT"] = res.get("HIT", 0)
        if res["HIT"] < 0.1 * res.get("CRIT", 0): res["HIT"] = old.get("HIT", 0)
        if "HIT" not in old:
            res.pop("HIT")
        txt = ", ".join("%s = %s" % (k, ("%.3f" % res[k]).rstrip("0").rstrip(".")) for k in ORDER if k in res)
        assert set(res) <= set(ORDER), set(res) - set(ORDER)
        s = s[:m.start(2)] + txt + s[m.end(2):]
        gone = [k for k in old if k not in res]
        print(key, " ".join("%s %s→%s" % (k, old.get(k, "—"), round(res.get(k, 0), 2)) for k in ORDER if k in res and abs(old.get(k, 0) - res[k]) > 0.15 * max(old.get(k, 0), 0.5)),
              ("retirés : %s" % gone) if gone else "")
    with open(p, "w", encoding="utf-8", newline="") as f:
        f.write(s)


if __name__ == "__main__":
    main(sys.argv[1])
