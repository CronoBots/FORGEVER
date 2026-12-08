#!/usr/bin/env python3
"""Génère WowForeverOptimizer/BisConsensus.lua : le classement d'avant raid des 5 sources de confiance, pour les spés
que WoWSims Forever ne simule pas ou simule mal (soigneurs, chamans, druide Équilibre, prêtre Ombre).

Les 5 sources : WoWSims Forever (sets simulés, lus dans BisData.lua, voir tools/gen_bis.py) et les listes « meilleur
équipement d'avant raid » d'Icy Veins, Wowhead, Method et Overgear (relevées dans tools/bis_sources/*.json).
Pour chaque spé et chaque emplacement, on compte les sources qui mettent un objet en premier (les deux premiers pour
les anneaux et les bijoux ; toutes les pièces du set WoWSims). Un objet mis en premier par la majorité des sources
qui classent l'emplacement (au moins 3 sources) passe en tête du classement de l'addon. Le reste suit les poids de stats.

Écrit aussi tools/test/bis_majority.lua (objets de la majorité pour les 28 spés), que contrôle
tools/test/test_bis_consensus.lua.

Usage : python3 tools/gen_consensus.py [AAAA-MM-JJ]
  La date (aujourd'hui par défaut) écarte les objets pas encore ouverts en jeu (date d'ouverture de ItemsData.lua).
Mise à jour des listes : voir tools/bis_sources/README.md.
"""
import json, os, re, sys, glob, datetime
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TODAY = sys.argv[1] if len(sys.argv) > 1 else datetime.date.today().isoformat()
ADDON = os.path.join(ROOT, "WowForeverOptimizer")

# Base d'objets de l'addon : emplacement et date d'ouverture
LOCS = ["INVTYPE_HEAD", "INVTYPE_NECK", "INVTYPE_SHOULDER", "INVTYPE_CLOAK", "INVTYPE_CHEST", "INVTYPE_WRIST",
        "INVTYPE_HAND", "INVTYPE_WAIST", "INVTYPE_LEGS", "INVTYPE_FEET", "INVTYPE_FINGER", "INVTYPE_TRINKET",
        "INVTYPE_WEAPON", "INVTYPE_WEAPONMAINHAND", "INVTYPE_WEAPONOFFHAND", "INVTYPE_2HWEAPON", "INVTYPE_SHIELD",
        "INVTYPE_HOLDABLE", "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN", "INVTYPE_RELIC"]
# Groupes de classement de l'addon (RANK_GROUPS de Items.lua)
GROUP = {"INVTYPE_HEAD": "head", "INVTYPE_NECK": "neck", "INVTYPE_SHOULDER": "shoulder", "INVTYPE_CLOAK": "back",
         "INVTYPE_CHEST": "chest", "INVTYPE_WRIST": "wrist", "INVTYPE_HAND": "hands", "INVTYPE_WAIST": "waist",
         "INVTYPE_LEGS": "legs", "INVTYPE_FEET": "feet", "INVTYPE_FINGER": "finger", "INVTYPE_TRINKET": "trinket",
         "INVTYPE_2HWEAPON": "2h", "INVTYPE_WEAPON": "mh", "INVTYPE_WEAPONMAINHAND": "mh", "INVTYPE_WEAPONOFFHAND": "oh",
         "INVTYPE_SHIELD": "oh", "INVTYPE_HOLDABLE": "oh", "INVTYPE_RANGED": "ranged", "INVTYPE_RANGEDRIGHT": "ranged",
         "INVTYPE_THROWN": "ranged", "INVTYPE_RELIC": "ranged"}
ORDER = ["head", "neck", "shoulder", "back", "chest", "wrist", "hands", "waist", "legs", "feet", "finger", "trinket",
         "2h", "mh", "oh", "ranged"]
PAIRED = ("finger", "trinket")
items = {}
for m in re.finditer(r'\[(\d+)\] = "([^"]*)"', open(os.path.join(ADDON, "ItemsData.lua"), encoding="utf-8").read()):
    f = m.group(2).split("|")
    if len(f) != 15: continue   # autres tables du fichier (noms, sources…)
    items[int(m.group(1))] = (LOCS[int(f[0]) - 1] if f[0].isdigit() and 0 < int(f[0]) <= len(LOCS) else None, f[13])

# Ensemble de donjon 2 (T0.5) : certains guides renvoient au numéro de Classic, WoW Forever a ses propres objets
ALIAS = {21996: 226863, 21997: 226862, 21998: 226861, 22000: 226859, 22002: 226832, 22004: 226830, 22005: 226829,
         22007: 226827, 22008: 226826, 22009: 226825, 22010: 226888, 22011: 226885, 22013: 226887, 22017: 226882,
         22060: 226886, 22062: 226934, 22065: 226935, 22067: 226933, 22068: 226936, 22069: 226932, 22070: 226905,
         22074: 226909, 22075: 226906, 22077: 226911, 22080: 226947, 22082: 226951, 22083: 226945, 22084: 226952,
         22085: 226946, 22097: 227002, 22102: 227004}

# Les 28 spés des guides -> profil de l'addon
PROF = {"affliction-warlock": "WARLOCK_AFF", "arcane-mage": "MAGE_ARCANE", "arms-warrior": "WARRIOR_ARMS",
        "assassination-rogue": "ROGUE_ASSA", "balance-druid": "DRUID_BALANCE", "beast-mastery-hunter": "HUNTER_BM",
        "combat-rogue": "ROGUE_COMBAT", "demonology-warlock": "WARLOCK_DEMO_FIRE", "destruction-warlock": "WARLOCK_DESTRO",
        "discipline-priest": "PRIEST_DISC", "elemental-shaman": "SHAMAN_ELE", "enhancement-shaman": "SHAMAN_ENH",
        "feral-dps-druid": "DRUID_FERAL", "feral-tank-druid": "DRUID_BEAR", "fire-mage": "MAGE_FIRE",
        "frost-mage": "MAGE_FROST", "fury-warrior": "WARRIOR_FURY", "holy-paladin": "PALADIN_HOLY",
        "holy-priest": "PRIEST_HOLY", "marksmanship-hunter": "HUNTER_MM", "protection-paladin": "PALADIN_PROT",
        "protection-warrior": "WARRIOR_PROT", "restoration-druid": "DRUID_RESTO", "restoration-shaman": "SHAMAN_RESTO",
        "retribution-paladin": "PALADIN_RET", "shadow-priest": "PRIEST_SHADOW", "subtlety-rogue": "ROGUE_SUB",
        "survival-hunter": "HUNTER_SV_WEAVE"}
# Spés classées par la majorité des sources : pas de set WoWSims (Équilibre, druide Restauration, Ombre, Amélioration,
# chaman Restauration), ou un set que la majorité des guides contredit (set « soigneur » commun aux prêtres Sacré et
# Discipline, set « budget » Élémentaire, paladin Sacré)
CONSENSUS = ["DRUID_BALANCE", "DRUID_RESTO", "PALADIN_HOLY", "PRIEST_DISC", "PRIEST_HOLY", "PRIEST_SHADOW",
             "SHAMAN_ELE", "SHAMAN_ENH", "SHAMAN_RESTO"]

# WoWSims : pièces des sets simulés (BisData.lua)
sims = {}
for m in re.finditer(r"(\w+) = \{([^}]*)\}", open(os.path.join(ADDON, "BisData.lua"), encoding="utf-8").read()):
    sims[m.group(1)] = [int(x) for x in re.findall(r"\[(\d+)\]", m.group(2))]
guides = {}
for f in sorted(glob.glob(os.path.join(ROOT, "tools", "bis_sources", "*.json"))):
    d = json.load(open(f, encoding="utf-8")); guides[d["source"]] = d

def group_of(i, slot):
    """Groupe de classement d'un objet listé par une source dans « slot » ; None s'il est écarté."""
    loc, date = items.get(i, (None, ""))
    if not loc: return None                      # absent de la base de l'addon
    if date and date > TODAY: return None        # pas encore ouvert en jeu
    if loc == "INVTYPE_WEAPON" and slot == "offhand": return None  # arme à une main tenue en main gauche
    return GROUP[loc]

lists = defaultdict(dict)   # (spé, groupe) -> {source: [objets, du meilleur au moins bon]}
skipped = defaultdict(int)
for spec, prof in PROF.items():
    tmp = defaultdict(list)
    for i in sims.get(prof, []):
        g = group_of(i, None)
        if g: tmp[g].append(i)
        else: skipped["wowsims"] += 1
    for g, l in tmp.items(): lists[(spec, g)]["wowsims"] = l
    for s, d in guides.items():
        sd = d["specs"].get(spec)
        if not sd: continue
        tmp = defaultdict(list)
        for slot, l in sd["slots"].items():
            for i in l:
                i = ALIAS.get(i, i)
                g = group_of(i, slot)
                if not g: skipped[s] += 1; continue
                if i not in tmp[g]: tmp[g].append(i)
        for g, l in tmp.items(): lists[(spec, g)][s] = l

def votes(spec, g):
    """{objet: (sources qui le mettent en premier, sources qui classent l'emplacement)}"""
    by = lists.get((spec, g), {})
    k = 2 if g in PAIRED else 1
    top = defaultdict(int)
    for s, l in by.items():
        for i in (l if s == "wowsims" else l[:k]): top[i] += 1
    return {i: (t, len(by)) for i, t in top.items()}

def majority(t, n): return n >= 3 and t * 2 > n

# Données de l'addon
out = ["local ADDON, ns = ...", "",
       "-- Classement d'avant raid des 5 sources de confiance (WoWSims Forever, Icy Veins, Wowhead, Method, Overgear ; voir",
       "-- NOTICE.md) pour les spés que WoWSims ne simule pas ou simule mal. Généré par tools/gen_consensus.py depuis",
       "-- tools/bis_sources/ (ne pas modifier à la main).",
       "-- [objet] = { sources qui le mettent en premier, sources qui classent son emplacement } (les deux premiers pour",
       "-- les anneaux et les bijoux). Mis en premier par la majorité (au moins 3 sources) : en tête de son emplacement.",
       f'ns.BIS_CONSENSUS_DATE = "{TODAY}"',
       "ns.BIS_CONSENSUS = {"]
spec_of = {p: s for s, p in PROF.items()}
for prof in CONSENSUS:
    spec = spec_of[prof]
    out.append(f"  {prof} = {{")
    for g in ORDER:
        v = votes(spec, g)
        if not v: continue
        cells = sorted(v.items(), key=lambda kv: (-kv[1][0], kv[0]))
        out.append("    " + " ".join(f"[{i}] = {{ {t}, {n} }}," for i, (t, n) in cells) + f" -- {g}")
    out.append("  },")
out += ["}", ""]
open(os.path.join(ADDON, "BisConsensus.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(out))

# Objets de la majorité pour les 28 spés (contrôle de l'addon)
fx = ["-- Objets mis en premier par la majorité des 5 sources de confiance, par spé (généré par tools/gen_consensus.py).",
      "-- { profil, groupe, objet, sources qui le mettent en premier, sources qui classent l'emplacement }", "return {"]
report = []
for spec, prof in sorted(PROF.items(), key=lambda kv: kv[1]):
    n = 0
    for g in ORDER:
        for i, (t, m) in sorted(votes(spec, g).items()):
            if majority(t, m): fx.append(f'  {{ "{prof}", "{g}", {i}, {t}, {m} }},'); n += 1
    report.append(f"{prof}:{n}")
fx += ["}", ""]
open(os.path.join(ROOT, "tools", "test", "bis_majority.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(fx))
print("sources :", ", ".join(["wowsims"] + sorted(guides)), "| date :", TODAY)
print("écartés (hors base, pas encore ouverts, main gauche à une main) :", dict(skipped))
print("objets de la majorité :", " ".join(report))
