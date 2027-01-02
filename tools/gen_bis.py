#!/usr/bin/env python3
"""Génère FORGEVER/BisData.lua : les pièces des sets « meilleur équipement » simulés par WoWSims Forever
(ui/specs/<classe>/<spé>/gear_sets), par profil de l'addon. Elles viennent de simulations complètes (effets spéciaux et
bonus d'ensemble compris). Pour les 28 spés des guides, le set est l'une des 5 sources du classement
(tools/gen_consensus.py) ; pour les variantes que les guides ne traitent pas, ses pièces passent en tête.

Usage : python3 tools/gen_bis.py chemin/vers/wowsims-forever
"""
import datetime, json, re, subprocess, sys, glob, os

ROOT = sys.argv[1]
db = json.load(open(os.path.join(ROOT, "assets/database/db.json"), encoding="utf-8"))
def slug(n): return re.sub(r"[^a-z0-9]+", "_", n.lower().replace("'", "")).strip("_")
# Plusieurs objets du même nom (niveaux d'objet différents) : « nom_ilvl65 » choisit le bon
byslug = {}
for it in db["items"]: byslug.setdefault(slug(it["name"]), []).append((it.get("scalingOptions", {}).get("0", {}).get("ilvl", 0), it["id"]))
# Nom écrit autrement dans les sets que dans la base
RENAMED = {"horn_of_veho": "horn_of_vehan"}
byid = {it["id"] for it in db["items"]}
def resolve(s):
    s = RENAMED.get(s, s)
    m = re.match(r".*_(\d{4,6})$", s)   # numéro de l'objet à la fin du nom (objets de même nom)
    if m and int(m.group(1)) in byid: return int(m.group(1))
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
    "rogue/dps/backstab/backstab_preraid": ["ROGUE_COMBAT_BS"], "rogue/dps/sinister/sinister_preraid": ["ROGUE_COMBAT", "ROGUE_COMBAT_VENOM"],
    "rogue/dps/hemo/hemo_preraid": ["ROGUE_HEMO_SF", "ROGUE_SUB"], "rogue/dps/muti/muti_preraid": ["ROGUE_ASSA"],
    "priest/healer/preraid": ["PRIEST_HOLY", "PRIEST_DISC"],
    "paladin/protection/balanced_prebis": ["PALADIN_PROT"], "paladin/retribution/default": ["PALADIN_RET"],
    "paladin/retribution/holy_shock": ["PALADIN_SHOCK"], "paladin/holy/default": ["PALADIN_HOLY"],
    "hunter/dps/prebis_melee": ["HUNTER_SV_MELEE"], "hunter/dps/prebis_weave": ["HUNTER_SV_WEAVE"],
    "hunter/dps/prebis_turret": ["HUNTER_BM", "HUNTER_MM", "HUNTER_SV"],
    "warrior/protection/prebis_balanced": ["WARRIOR_PROT"], "warrior/dps/prebis_fury": ["WARRIOR_FURY"],
    "warrior/dps/prebis_fury_2h": ["WARRIOR_FURY_2H"], "warrior/dps/prebis_arms": ["WARRIOR_ARMS"],
    "druid/feralcat/cat": ["DRUID_FERAL"], "druid/feralbear/bear": ["DRUID_BEAR"],
    # (SM/Ruin n'a plus son propre set depuis le 22/12/2026 : WoWSims lui donne celui d'Affliction)
    "warlock/dps/aff_wrack_preraid": ["WARLOCK_AFF", "WARLOCK_SMRUIN"],
    "warlock/dps/demo_shadow_brand_preraid": ["WARLOCK_DEMO"], "warlock/dps/demo_fire_brand_preraid": ["WARLOCK_DEMO_FIRE"],
    "warlock/dps/destro_preraid": ["WARLOCK_DESTRO"], "shaman/elemental/pre_raid": ["SHAMAN_ELE"],
    "shaman/enhancement/pre_raid": ["SHAMAN_ENH"], "druid/balance/pre_raid": ["DRUID_BALANCE"], "priest/dps/pre_raid": ["PRIEST_SHADOW"],
}
# Sets avec le butin de raid (Sommet d'Hyjal, Onyxia) -> profils : deuxième classement, « Raid » (les sets p1 du guerrier
# reprennent encore des objets de Classic : écartés)
RAID_MAP = {
    "mage/dps/raidArcane": ["MAGE_ARCANE", "MAGE_ARCANE_FIRE"], "mage/dps/raidFire": ["MAGE_FIRE", "MAGE_FROSTFIRE"],
    "mage/dps/raidFrost": ["MAGE_FROST", "MAGE_FROST_AM"],
    "hunter/dps/bis_turret": ["HUNTER_BM", "HUNTER_MM", "HUNTER_SV"], "hunter/dps/bis_weave": ["HUNTER_SV_WEAVE"],
    "hunter/dps/bis_melee": ["HUNTER_SV_MELEE"],
    "rogue/dps/backstab/backstab": ["ROGUE_COMBAT_BS"], "rogue/dps/sinister/sinister_ar": ["ROGUE_COMBAT"],
    "rogue/dps/sinister/sinister_venom": ["ROGUE_COMBAT_VENOM"], "rogue/dps/hemo/hemo": ["ROGUE_HEMO_SF", "ROGUE_SUB"],
    "rogue/dps/muti/muti": ["ROGUE_ASSA"],
    "warrior/dps/bis_arms": ["WARRIOR_ARMS"], "warrior/dps/bis_fury": ["WARRIOR_FURY"], "warrior/dps/bis_fury_2h": ["WARRIOR_FURY_2H"],
    "paladin/retribution/p1_unsealed_wrath": ["PALADIN_RET"], "warrior/protection/bis_balanced": ["WARRIOR_PROT"],
    "warlock/dps/aff_wrack": ["WARLOCK_AFF", "WARLOCK_SMRUIN"], "warlock/dps/demo_shadow_brand": ["WARLOCK_DEMO"],
    "warlock/dps/demo_fire_brand": ["WARLOCK_DEMO_FIRE"], "warlock/dps/destro": ["WARLOCK_DESTRO"],
    # (depuis le 02/01/2027, « balanced_bis » est le set de raid ; l'avant raid s'appelle « balanced_prebis »)
    "paladin/protection/balanced_bis": ["PALADIN_PROT"], "druid/feralcat/phase_1": ["DRUID_FERAL"],
}

out, raid_out, missing, checks = {}, {}, [], []
hands, raid_hands = {}, {}  # profil -> (main droite, main gauche) du set : la main gauche garde sa place dans les classements
for f in sorted(glob.glob(os.path.join(ROOT, "ui/specs/**/gear_sets/**/*.gear.*"), recursive=True)):
    key = f.replace(os.sep, "/").split("ui/specs/")[1].replace("/gear_sets", "").split(".gear")[0]
    profs = MAP.get(key)
    dest = out
    if not profs: profs, dest = RAID_MAP.get(key), raid_out
    if not profs: continue
    worn = []
    if f.endswith(".json"):
        worn = [(s, x["id"]) for s, x in zip(SLOTS, json.load(open(f, encoding="utf-8"))["items"]) if x.get("id")]
    else:
        for line in open(f, encoding="utf-8"):
            m = re.match(r"(\w+)\s+([a-z0-9_]+)", line)
            if m and m.group(1) in SLOTS:
                i = resolve(m.group(2))
                if i: worn.append((m.group(1), i))
                else: missing.append((key, m.group(2)))
    w = dict(worn)
    for p in profs:
        if w.get("off_hand"): (hands if dest is out else raid_hands)[p] = (w.get("main_hand", 0), w["off_hand"])
        dest.setdefault(p, set()).update(i for _, i in worn)
        if dest is out: checks += [(p, key, s, i) for s, i in worn]
# Un set renommé ou retiré par WoWSims se voit ici : son profil perdrait sa source sans bruit
found = {f.replace(os.sep, "/").split("ui/specs/")[1].replace("/gear_sets", "").split(".gear")[0]
         for f in glob.glob(os.path.join(ROOT, "ui/specs/**/gear_sets/**/*.gear.*"), recursive=True)}
lost = sorted((set(MAP) | set(RAID_MAP)) - found)
if lost: sys.exit("sets introuvables chez WoWSims (renommés ?), à corriger dans MAP / RAID_MAP : " + ", ".join(lost))
lines = ["local ADDON, ns = ...", "",
         "-- Pièces des sets « meilleur équipement » simulés par WoWSims Forever, par profil (généré par tools/gen_bis.py,",
         "-- ne pas modifier à la main). L'une des 5 sources du classement (BisConsensus.lua) ; en tête pour les variantes que",
         "-- les guides ne traitent pas.", "ns.BIS_SETS = {"]
for p in sorted(out):
    lines.append(f"  {p} = {{ {', '.join(f'[{i}] = true' for i in sorted(out[p]))} }},")
lines += ["}", "", "-- Sets avec le butin de raid (classement « Raid ») : l'une des sources du classement de raid (BisConsensus.lua)",
          "ns.BIS_RAID_SETS = {"]
for p in sorted(raid_out):
    lines.append(f"  {p} = {{ {', '.join(f'[{i}] = true' for i in sorted(raid_out[p]))} }},")
lines += ["}", "", "-- Main droite et main gauche de ces sets (24/12/2026) : une arme à une main tenue en main gauche garde sa place",
          "-- dans les classements et dans le tableau BiS. { main droite, main gauche }", "ns.BIS_SET_HANDS = {"]
for p in sorted(hands): lines.append(f"  {p} = {{ {hands[p][0]}, {hands[p][1]} }},")
lines += ["}", "ns.BIS_RAID_SET_HANDS = {"]
for p in sorted(raid_hands): lines.append(f"  {p} = {{ {raid_hands[p][0]}, {raid_hands[p][1]} }},")
lines += ["}", ""]
open("FORGEVER/BisData.lua", "w", encoding="utf-8", newline="\n").write("\n".join(lines))
# Mêmes sets, emplacement par emplacement, pour le contrôle des rangs (tools/test/test_rank_pair.lua)
open("tools/rank_check/bis.lua", "w", encoding="utf-8", newline="\n").write(
    "-- Écrit par tools/gen_bis.py, ne pas modifier à la main\nreturn {\n"
    + "".join(f'{{"{p}","{k}","{s}",{i}}},\n' for p, k, s, i in sorted(checks, key=lambda c: (c[0], c[1], SLOTS.index(c[2])))) + "}\n")
# Relevé daté, contrôlé avant chaque publication (tools/bis_sources/check_age.py)
git = subprocess.run(["git", "-C", ROOT, "log", "-1", "--format=%h du %cs"], capture_output=True, text=True).stdout.strip()
open("tools/bis_sources/wowsims.txt", "w", encoding="utf-8", newline=chr(10)).write(
    "Sets simulés de WoWSims Forever (https://github.com/wowsims/forever, ui/specs), repris par tools/gen_bis.py." + chr(10)
    + f"relevé : {datetime.date.today().isoformat()}" + chr(10) + f"version : {git or 'inconnue'}" + chr(10))
print(len(out), "profils ;", sum(len(v) for v in out.values()), "pièces ; introuvables :", missing)
