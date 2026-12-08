#!/usr/bin/env python3
"""Génère WowForeverOptimizer/BisData.lua : les pièces des sets « meilleur équipement » simulés par WoWSims Forever
(ui/specs/<classe>/<spé>/gear_sets), par profil de l'addon. Elles viennent de simulations complètes (effets spéciaux et
bonus d'ensemble compris). Pour les 28 spés des guides, le set est l'une des 5 sources du classement
(tools/gen_consensus.py) ; pour les variantes que les guides ne traitent pas, ses pièces passent en tête.

Usage : python3 tools/gen_bis.py chemin/vers/wowsims-forever
"""
import json, re, sys, glob, os

ROOT = sys.argv[1]
db = json.load(open(os.path.join(ROOT, "assets/database/db.json"), encoding="utf-8"))
def slug(n): return re.sub(r"[^a-z0-9]+", "_", n.lower().replace("'", "")).strip("_")
# Plusieurs objets du même nom (niveaux d'objet différents) : « nom_ilvl65 » choisit le bon
byslug = {}
for it in db["items"]: byslug.setdefault(slug(it["name"]), []).append((it.get("scalingOptions", {}).get("0", {}).get("ilvl", 0), it["id"]))
def resolve(s):
    m = re.match(r"(.*)_ilvl(\d+)$", s)
    base, lvl = (m.group(1), int(m.group(2))) if m else (s, None)
    c = byslug.get(base)
    if not c: return None
    if lvl is not None:
        exact = [i for l, i in c if l == lvl]
        if exact: return exact[0]
    return sorted(c)[-1][1] if len(c) > 1 and lvl is None else c[0][1]
SLOTS = ["head", "neck", "shoulder", "back", "chest", "wrist", "hands", "waist", "legs", "feet", "finger1", "finger2",
         "trinket1", "trinket2", "main_hand", "off_hand", "ranged"]
# Set de WoWSims -> profils de l'addon (les sets « bon marché » ne sont pas repris)
MAP = {
    "mage/dps/preraid": ["MAGE_ARCANE", "MAGE_ARCANE_FIRE"], "mage/dps/preraidFire": ["MAGE_FIRE", "MAGE_FROSTFIRE"],
    "mage/dps/preraidFrost": ["MAGE_FROST", "MAGE_FROST_AM"],
    "rogue/dps/backstab": ["ROGUE_COMBAT_BS"], "rogue/dps/sinister": ["ROGUE_COMBAT", "ROGUE_COMBAT_VENOM"],
    "rogue/dps/hemo": ["ROGUE_HEMO_SF", "ROGUE_SUB"], "rogue/dps/muti": ["ROGUE_ASSA"],
    "priest/healer/preraid": ["PRIEST_HOLY", "PRIEST_DISC"],
    "paladin/protection/balanced_bis": ["PALADIN_PROT"], "paladin/retribution/default": ["PALADIN_RET"],
    "paladin/retribution/holy_shock": ["PALADIN_SHOCK"], "paladin/holy/default": ["PALADIN_HOLY"],
    "hunter/dps/prebis_melee": ["HUNTER_SV_MELEE"], "hunter/dps/prebis_weave": ["HUNTER_SV_WEAVE"],
    "hunter/dps/prebis_turret": ["HUNTER_BM", "HUNTER_MM", "HUNTER_SV"],
    "warrior/protection/prebis_balanced": ["WARRIOR_PROT"], "warrior/dps/prebis_fury": ["WARRIOR_FURY"],
    "warrior/dps/prebis_fury_2h": ["WARRIOR_FURY_2H"], "warrior/dps/prebis_arms": ["WARRIOR_ARMS"],
    "druid/feralcat/cat": ["DRUID_FERAL"], "druid/feralbear/bear": ["DRUID_BEAR"],
    "warlock/dps/aff_wrack": ["WARLOCK_AFF"], "warlock/dps/sm_ruin": ["WARLOCK_SMRUIN"],
    "warlock/dps/demo_shadow_brand": ["WARLOCK_DEMO"], "warlock/dps/demo_fire_brand": ["WARLOCK_DEMO_FIRE"],
    "warlock/dps/destro": ["WARLOCK_DESTRO"], "shaman/elemental/budget": ["SHAMAN_ELE"],
}
out, missing = {}, []
for f in sorted(glob.glob(os.path.join(ROOT, "ui/specs/**/gear_sets/*.gear.*"), recursive=True)):
    key = f.split("ui/specs/")[1].replace("/gear_sets", "").split(".gear")[0]
    profs = MAP.get(key)
    if not profs: continue
    ids = []
    if f.endswith(".json"):
        ids = [x["id"] for x in json.load(open(f))["items"] if x.get("id")]
    else:
        for line in open(f, encoding="utf-8"):
            m = re.match(r"(\w+)\s+([a-z0-9_]+)", line)
            if m and m.group(1) in SLOTS:
                i = resolve(m.group(2))
                if i: ids.append(i)
                else: missing.append((key, m.group(2)))
    for p in profs: out.setdefault(p, set()).update(ids)
lines = ["local ADDON, ns = ...", "",
         "-- Pièces des sets « meilleur équipement » simulés par WoWSims Forever, par profil (généré par tools/gen_bis.py,",
         "-- ne pas modifier à la main). L'une des 5 sources du classement (BisConsensus.lua) ; en tête pour les variantes que",
         "-- les guides ne traitent pas.", "ns.BIS_SETS = {"]
for p in sorted(out):
    lines.append(f"  {p} = {{ {', '.join(f'[{i}] = true' for i in sorted(out[p]))} }},")
lines += ["}", ""]
open("WowForeverOptimizer/BisData.lua", "w", encoding="utf-8").write("\n".join(lines))
print(len(out), "profils ;", sum(len(v) for v in out.values()), "pièces ; introuvables :", missing)
