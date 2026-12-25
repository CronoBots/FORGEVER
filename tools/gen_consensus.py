#!/usr/bin/env python3
"""Génère FORGEVER/BisConsensus.lua : le classement d'avant raid des 5 sources de confiance, pour les 28 spés
que traitent les guides.

Les 5 sources : WoWSims Forever (sets simulés, lus dans BisData.lua, voir tools/gen_bis.py) et les listes « meilleur
équipement d'avant raid » d'Icy Veins, Wowhead, Method et Overgear (relevées dans tools/bis_sources/*.json).
Pour chaque spé et chaque emplacement, chaque objet reçoit :
  - ses 1ers choix : les sources qui le mettent en premier (les deux premiers pour les anneaux et les bijoux ; toutes
    les pièces du set WoWSims) ;
  - ses citations : les sources qui le listent, à n'importe quelle place ;
  - sa place moyenne dans les listes qui le citent.
Les objets sont rangés par 1ers choix, puis citations, puis place moyenne. Dans le jeu, l'addon met en tête de
l'emplacement le premier de cette liste que le personnage peut porter et obtenir (camp, date d'ouverture), les deux
premiers pour les anneaux et les bijoux. Les variantes que les guides ne traitent pas (Fureur deux mains, Survie en
mêlée, Givrefeu…) gardent le set simulé par WoWSims.

Écrit aussi tools/test/bis_heads.lua (objets en tête pour les 28 spés), que contrôle tools/test/test_bis_consensus.lua.

Usage : python3 tools/gen_consensus.py [AAAA-MM-JJ]
  La date (aujourd'hui par défaut) écarte les objets pas encore ouverts en jeu (date d'ouverture de ItemsData.lua).
Mise à jour des listes : voir tools/bis_sources/README.md.
"""
import json, os, re, sys, glob, datetime
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "bis_sources"))
import check_age
from collections import defaultdict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TODAY = sys.argv[1] if len(sys.argv) > 1 else datetime.date.today().isoformat()
ADDON = os.path.join(ROOT, "FORGEVER")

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
items, worn = {}, {}
for m in re.finditer(r'\[(\d+)\] = "([^"]*)"', open(os.path.join(ADDON, "ItemsData.lua"), encoding="utf-8").read()):
    f = m.group(2).split("|")
    if len(f) != 15: continue   # autres tables du fichier (noms, sources…)
    items[int(m.group(1))] = (LOCS[int(f[0]) - 1] if f[0].isdigit() and 0 < int(f[0]) <= len(LOCS) else None, f[13])
    worn[int(m.group(1))] = tuple(int(x or 0) for x in (f[1], f[2], f[6]))  # classe d'objet, sous-classe, masque de classes

# Ensemble de donjon 2 (T0.5) : certains guides renvoient au numéro de Classic, WoW Forever a ses propres objets
ALIAS = {21996: 226863, 21997: 226862, 21998: 226861, 22000: 226859, 22002: 226832, 22004: 226830, 22005: 226829,
         22007: 226827, 22008: 226826, 22009: 226825, 22010: 226888, 22011: 226885, 22013: 226887, 22017: 226882,
         22060: 226886, 22062: 226934, 22065: 226935, 22067: 226933, 22068: 226936, 22069: 226932, 22070: 226905,
         22074: 226909, 22075: 226906, 22077: 226911, 22080: 226947, 22082: 226951, 22083: 226945, 22084: 226952,
         22085: 226946, 22095: 227001, 22097: 227002, 22099: 227006, 22101: 227003, 22102: 227004,
         # (24/12/2026) bottes du set : Beastmaster's Boots -> Treads, Boots of Heroism -> Battleboots, Darkmantle Boots ->
         # Footpads. Pas 22089 (plastron du paladin) : Forever en a trois variantes de rôle, l'alias voterait pour la mauvaise.
         22061: 226881, 21995: 226857, 22003: 226831}
# Objet en tête de la liste d'une source et absent de la base de l'addon : le suivant de cette source ne devient pas
# « premier choix » à sa place. Les cas connus sont listés ici (relus un par un) ; un nouveau cas arrête le générateur,
# pour qu'un numéro de Classic ou un objet manquant soit vu le jour même.
#   227808 : objet de Method (démonistes) qui n'existe pas dans les fichiers du jeu Forever
#   22089 : plastron du set de donjon 2 du paladin, numéro de Classic (voir ALIAS)
FIRST_UNKNOWN_OK = {227808, 22089}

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
# WoWSims : pièces des sets simulés (BisData.lua)
sims = {}
for m in re.finditer(r"^  (\w+) = \{([^}]*)\}", open(os.path.join(ADDON, "BisData.lua"), encoding="utf-8").read(), re.M):
    sims[m.group(1)] = [int(x) for x in re.findall(r"\[(\d+)\]", m.group(2))]
guides, raid_guides, pvp_guides = {}, {}, {}
for f in sorted(glob.glob(os.path.join(ROOT, "tools", "bis_sources", "*.json"))):
    d = json.load(open(f, encoding="utf-8"))
    (raid_guides if d["source"].endswith("-raid") else pvp_guides if d["source"].endswith("-pvp") else guides)[d["source"]] = d
# WoWSims : sets avec le butin de raid (BisData.lua, BIS_RAID_SETS)
raid_sims = {}
bd = open(os.path.join(ADDON, "BisData.lua"), encoding="utf-8").read()
rs = bd.split("ns.BIS_RAID_SETS = {", 1)
if len(rs) == 2:
    for m in re.finditer(r"^  (\w+) = \{([^}]*)\}", rs[1].split("\n}", 1)[0], re.M):  # (jusqu'à la fin de cette table)
        raid_sims[m.group(1)] = [int(x) for x in re.findall(r"\[(\d+)\]", m.group(2))]
    sims = {}
    for m in re.finditer(r"^  (\w+) = \{([^}]*)\}", rs[0], re.M):
        sims[m.group(1)] = [int(x) for x in re.findall(r"\[(\d+)\]", m.group(2))]
# Butin de raid : zone de raid (ns.INSTANCES = 2) ou contenu daté (ouvert avec les raids)
RAID_ZONES = {int(z) for z, k in re.findall(r"\[(-?\d+)\] = (\d)", open(os.path.join(ADDON, "ItemsData.lua"), encoding="utf-8").read().split("ns.INSTANCES = {", 1)[1].split("}", 1)[0]) if k == "2"}
src_of = {int(m.group(1)): m.group(2).split("|")[14] for m in re.finditer(r'\[(\d+)\] = "([^"]*)"', open(os.path.join(ADDON, "ItemsData.lua"), encoding="utf-8").read()) if len(m.group(2).split("|")) == 15}
def is_raid(i):
    loc, date = items.get(i, (None, ""))
    if date: return True
    z = re.match(r"d:(-?\d+):", src_of.get(i, ""))
    return bool(z and int(z.group(1)) in RAID_ZONES)

# Objet que la classe ne peut pas porter (25/12/2026) : cité par erreur (sceau du voleur chez un chaman, ceinture en mailles
# chez un druide), le jeu ne le montrait pas et le rang suivant sautait. Mêmes règles que ns.ClassCanWear (Items.lua).
_il = open(os.path.join(ADDON, "Items.lua"), encoding="utf-8").read()
def _lua_sets(name):
    part = _il.split(f"local {name} = {{", 1)[1].split("\n}", 1)[0]
    return {c: {int(x) for x in l.split(",")} for c, l in re.findall(r"(\w+) = set\{([\d, ]+)\}", part)}
CLASS_BIT = {c: int(b) for c, b in re.findall(r"(\w+) = (\d+)", _il.split("local CLASS_BIT = {", 1)[1].split("}", 1)[0])}
ARMOR_OK, WEAPON_OK = _lua_sets("ARMOR_OK"), _lua_sets("WEAPON_OK")
assert len(CLASS_BIT) == len(ARMOR_OK) == len(WEAPON_OK) == 9
not_for = set()
def wearable(i, prof):
    if i not in worn: return True   # (hors base : écarté plus loin, et compté à part)
    cls = prof.split("_")[0]
    kind, sub, mask = worn[i]
    ok = (not mask or mask & CLASS_BIT[cls]) and (kind != 4 or sub in ARMOR_OK[cls]) and (kind != 2 or sub in WEAPON_OK[cls])
    if not ok: not_for.add((prof, i))
    return bool(ok)

def group_of(i, slot):
    """Groupe de classement d'un objet listé par une source dans « slot » ; None s'il est écarté."""
    loc, date = items.get(i, (None, ""))
    if not loc: return None                      # absent de la base de l'addon
    if date and date > TODAY: return None        # pas encore ouvert en jeu
    # (24/12/2026) arme à une main qu'une source range en main gauche : elle y reste. Avant, elle était écartée et la
    # ligne « Main gauche » d'une spé à deux armes montrait en « premier choix » un objet qu'aucune source ne mettait premier.
    if loc == "INVTYPE_WEAPON" and slot == "offhand": return "oh"
    return GROUP[loc]

def hands_of(text, name):
    """{profil: (main droite, main gauche)} d'un set simulé (BisData.lua, écrit par gen_bis.py)."""
    part = text.split(f"ns.{name} = {{", 1)
    if len(part) < 2: return {}
    return {m.group(1): (int(m.group(2)), int(m.group(3))) for m in re.finditer(r"^  (\w+) = \{ (\d+), (\d+) \},", part[1].split("\n}", 1)[0], re.M)}
SIM_HANDS, RAID_SIM_HANDS = hands_of(bd, "BIS_SET_HANDS"), hands_of(bd, "BIS_RAID_SET_HANDS")

def sim_groups(ids, hands):
    """Pièces d'un set simulé par groupe ; l'arme à une main tenue en main gauche va en « oh » (et reste en « mh » si
    la même arme est aussi en main droite)."""
    tmp, lost = defaultdict(list), 0
    mh, oh = hands or (0, 0)
    for i in ids:
        g = group_of(i, None)
        if not g: lost += 1; continue
        if i == oh and g == "mh":
            tmp["oh"].append(i)
            if mh != oh: continue
        tmp[g].append(i)
    return tmp, lost

def source_lists(sd, name, strict, prof, pre=False):
    """Listes d'une source par groupe : [(objet, place dans la liste de la source)]. Un objet inconnu garde sa place :
    le suivant n'avance pas. Un objet pas encore ouvert en jeu laisse la sienne (le premier qu'on peut obtenir)."""
    tmp, pos = defaultdict(list), defaultdict(int)
    for slot, l in sd["slots"].items():
        for i in l:
            i = ALIAS.get(i, i)
            if not wearable(i, prof): continue
            # (25/12/2026) liste d'avant raid : le butin de raid que cite un guide (chevalières des Guetteurs, réputation de
            # raid) n'y est pas montré par l'addon ; il n'y prend plus un rang, qui manquait à l'écran
            if pre and i in items and is_raid(i):
                raid_in_pre.add((prof, i)); continue
            g = group_of(i, slot)
            if not g:
                skipped[name] += 1
                if i not in items:
                    # (la place perdue est comptée dans le groupe des autres objets de cet emplacement)
                    tmp[("?", slot)].append(i)
                continue
            if i not in [x for x, _ in tmp[g]]:
                # objets inconnus rencontrés avant lui dans cet emplacement de la source
                before = len(tmp.get(("?", slot), ()))
                first_unknown = tmp.get(("?", slot), [None])[0]
                if strict and before and not tmp[g] and first_unknown not in FIRST_UNKNOWN_OK:
                    unknown_first.append((name, slot, first_unknown))
                tmp[g].append((i, len(tmp[g]) + before))
    return {g: l for g, l in tmp.items() if not isinstance(g, tuple)}
unknown_first, raid_in_pre = [], set()

lists = defaultdict(dict)   # (spé, groupe) -> {source: [objets, du meilleur au moins bon]}
skipped = defaultdict(int)
for spec, prof in PROF.items():
    tmp, lost = sim_groups(sims.get(prof, []), SIM_HANDS.get(prof))
    skipped["wowsims"] += lost
    for g, l in tmp.items(): lists[(spec, g)]["wowsims"] = [(i, 0) for i in l]
    for s, d in guides.items():
        sd = d["specs"].get(spec)
        if not sd: continue
        for g, l in source_lists(sd, s, True, prof, True).items(): lists[(spec, g)][s] = l

# Classement « Raid » : les listes avec le butin de raid (WoWSims : BIS_RAID_SETS ; Wowhead : wowhead-raid.json, seulement
# pour les spés dont la page cite du butin de raid : les autres pages n'ont encore que l'avant raid)
raid_lists = defaultdict(dict)
raid_srcs = defaultdict(list)
for spec, prof in PROF.items():
    tmp, _ = sim_groups(raid_sims.get(prof, []), RAID_SIM_HANDS.get(prof))
    if tmp: raid_srcs[spec].append("wowsims")
    for g, l in tmp.items(): raid_lists[(spec, g)]["wowsims"] = [(i, 0) for i in l]
    for s_, d in raid_guides.items():
        sd = d["specs"].get(spec)
        if not sd or not any(is_raid(ALIAS.get(i, i)) for l in sd["slots"].values() for i in l): continue
        raid_srcs[spec].append(s_)
        for g, l in source_lists(sd, s_, True, prof).items(): raid_lists[(spec, g)][s_] = l

def ranking(spec, g, src=None, least=2):
    """Objets de l'emplacement, du plus soutenu au moins soutenu : [(objet, 1ers choix, sources qui classent
    l'emplacement, sources qui le citent, place moyenne)]. Rien si moins de « least » sources classent l'emplacement."""
    by = (src if src is not None else lists).get((spec, g), {})
    n = len(by)
    if n < least: return []
    k = 2 if g in PAIRED else 1
    top, cited, places = defaultdict(int), defaultdict(int), defaultdict(list)
    for s, l in by.items():
        for i, pos in l:
            cited[i] += 1
            places[i].append(1 if s == "wowsims" else pos + 1)
            if s == "wowsims" or pos < k: top[i] += 1
    # (une seule source : toute sa liste, dans son ordre)
    rows = [(i, top[i], n, cited[i], sum(places[i]) / len(places[i])) for i in cited if top[i] >= 1 or cited[i] >= 2 or n == 1]
    rows.sort(key=lambda r: (-r[1], -r[3], r[4], r[0]))
    return rows

def key_of(r): return (r[1], r[3], round(r[4], 3))

# Données de l'addon
out = ["local ADDON, ns = ...", "",
       "-- Classement d'avant raid des 5 sources de confiance (WoWSims Forever, Icy Veins, Wowhead, Method, Overgear ; voir",
       "-- NOTICE.md), pour les 28 spés que traitent les guides. Généré par tools/gen_consensus.py depuis tools/bis_sources/",
       "-- (ne pas modifier à la main). Par emplacement, du plus soutenu au moins soutenu :",
       "-- { objet, sources qui le mettent en premier (les deux premiers pour les anneaux et les bijoux), sources qui",
       "-- classent l'emplacement, sources qui le citent, rang } ; même rang : ex aequo. En tête dans le jeu : le premier",
       "-- que le personnage peut porter et obtenir (les deux premiers pour les anneaux et les bijoux), les ex aequo",
       "-- départagés par les poids de stats de la spé.",
       f'ns.BIS_CONSENSUS_DATE = "{TODAY}"',
       "-- Dernière relecture des sources (la plus ancienne des cinq)",
       f'ns.BIS_SOURCES_READ = "{min(check_age.read_dates().values())}"',
       "ns.BIS_CONSENSUS = {"]
fx = ["-- Objets en tête de chaque emplacement d'après les 5 sources de confiance, par spé (généré par tools/gen_consensus.py).",
      "-- { profil, groupe, objet, 1ers choix, sources qui classent l'emplacement, sources qui le citent }", "return {"]
report, how, ties = [], defaultdict(int), []
for spec, prof in sorted(PROF.items(), key=lambda kv: kv[1]):
    out.append(f"  {prof} = {{")
    nh = 0
    for g in ORDER:
        rows = ranking(spec, g)
        if not rows: continue
        # Rang dans les sources (ex aequo : même rang, départagés dans le jeu par les poids de stats de la spé)
        rank, prev = [], None
        for j, r in enumerate(rows):
            rank.append(rank[-1] if prev is not None and key_of(r) == prev else j + 1); prev = key_of(r)
        lk = g if g[0].isalpha() else f'["{g}"]'
        out.append(f"    {lk} = {{ " + " ".join(f"{{ {r[0]}, {r[1]}, {r[2]}, {r[3]}, {rk} }}," for r, rk in zip(rows, rank)) + " },")
        k = 2 if g in PAIRED else 1
        nxt = rows[k] if len(rows) > k else None
        for j, r in enumerate(rows[:k]):
            if nxt and key_of(r) == key_of(nxt):
                how["ex aequo (poids de stats)"] += 1; ties.append(f"{prof}/{g}/{r[0]}"); continue
            fx.append(f'  {{ "{prof}", "{g}", {r[0]}, {r[1]}, {r[2]}, {r[3]} }},'); nh += 1
            if not nxt or r[1] > nxt[1]: how["1ers choix"] += 1
            elif r[3] > nxt[3]: how["citations"] += 1
            else: how["place moyenne"] += 1
    out.append("  },")
    report.append(f"{prof}:{nh}")
out += ["}", "",
        "-- Classement « Raid » (page Meilleur équipement, choix Raid) : mêmes colonnes, depuis les listes qui comptent le",
        "-- butin de raid (WoWSims : sets de raid ; Icy Veins, Method et Wowhead : listes de raid). Une seule source suffit : la spé n'en a pas",
        "-- d'autre. Spés absentes : aucune liste de raid encore, le jeu classe par les poids de stats.",
        "ns.BIS_RAID = {"]
rreport = []
for spec, prof in sorted(PROF.items(), key=lambda kv: kv[1]):
    if not raid_srcs.get(spec): continue
    out.append(f"  {prof} = {{ -- {', '.join(raid_srcs[spec])}")
    for g in ORDER:
        rows = ranking(spec, g, raid_lists, 1)
        if not rows: continue
        rank, prev = [], None
        for j, r in enumerate(rows):
            rank.append(rank[-1] if prev is not None and key_of(r) == prev else j + 1); prev = key_of(r)
        lk = g if g[0].isalpha() else f'["{g}"]'
        out.append(f"    {lk} = {{ " + " ".join(f"{{ {r[0]}, {r[1]}, {r[2]}, {r[3]}, {rk} }}," for r, rk in zip(rows, rank)) + " },")
    out.append("  },")
    rreport.append(f"{prof}:{len(raid_srcs[spec])}")
# Variantes que les guides ne traitent pas : le set de raid de WoWSims seul (Fureur deux mains, Survie en mêlée…)
for prof in sorted(set(raid_sims) - set(PROF.values())):
    out.append(f"  {prof} = {{ -- wowsims (variante)")
    tmp, _ = sim_groups(raid_sims[prof], RAID_SIM_HANDS.get(prof))
    for g in ORDER:
        if not tmp.get(g): continue
        lk = g if g[0].isalpha() else f'["{g}"]'
        out.append(f"    {lk} = {{ " + " ".join(f"{{ {i}, 1, 1, 1, 1 }}," for i in tmp[g]) + " },")
    out.append("  },")
    rreport.append(f"{prof}:1")
out += ["}", "", "-- Sources du classement « Raid » de chaque spé", "ns.BIS_RAID_SOURCES = {"]
for spec, prof in sorted(PROF.items(), key=lambda kv: kv[1]):
    if raid_srcs.get(spec): out.append(f"  {prof} = {{ " + ", ".join(f'"{x}"' for x in raid_srcs[spec]) + " },")
for prof in sorted(set(raid_sims) - set(PROF.values())): out.append(f'  {prof} = {{ "wowsims" }},')
out += ["}", ""]

# Classement « JcJ » : la liste JcJ de ForeverDB (foreverdb-pvp.json, poids de stats JcJ propres au site), en attendant une
# vraie source JcJ (choix du 18/12/2026). Variantes : la liste de la spé de base.
PVP_PROF = dict(PROF, **{"feral-druid": "DRUID_FERAL"})
PVP_ALIAS = {"DRUID_BEAR": "DRUID_FERAL", "HUNTER_SV": "HUNTER_SV_WEAVE", "HUNTER_SV_MELEE": "HUNTER_SV_WEAVE",
             "MAGE_ARCANE_FIRE": "MAGE_ARCANE", "MAGE_FROSTFIRE": "MAGE_FROST", "MAGE_FROST_AM": "MAGE_FROST",
             "ROGUE_COMBAT_BS": "ROGUE_COMBAT", "ROGUE_COMBAT_VENOM": "ROGUE_COMBAT", "ROGUE_HEMO_SF": "ROGUE_SUB",
             "WARRIOR_FURY_2H": "WARRIOR_FURY", "WARLOCK_DEMO": "WARLOCK_DEMO_FIRE", "WARLOCK_SMRUIN": "WARLOCK_AFF",
             "PALADIN_SHOCK": "PALADIN_HOLY"}
pvp_lists, pvp_done, pvp_empty = defaultdict(dict), [], defaultdict(set)
PVP_SLOT = {"head": "head", "neck": "neck", "shoulder": "shoulder", "back": "back", "chest": "chest", "wrist": "wrist",
            "shoulders": "shoulder", "hands": "hands", "waist": "waist", "legs": "legs", "feet": "feet", "finger": "finger", "trinket": "trinket",
            "ranged": "ranged", "mainhand": "mh", "offhand": "oh", "twohand": "2h"}
for s_, d in pvp_guides.items():
    for spec, sd in d["specs"].items():
        prof = PVP_PROF.get(spec)
        if not prof: print("JcJ : spé inconnue", spec); continue
        tmp = defaultdict(list)
        for slot, l in sd["slots"].items():
            for i in l:
                if not wearable(ALIAS.get(i, i), prof): continue
                g = group_of(ALIAS.get(i, i), slot)
                if g and i not in [x for x, _ in tmp[g]]: tmp[g].append((i, len(tmp[g])))
            # (24/12/2026) emplacement que la source traite et dont aucun objet n'est encore dans le jeu : noté vide,
            # le tableau BiS le remplit par les poids JcJ au lieu de faire disparaître la ligne
            if l and not any(group_of(ALIAS.get(i, i), slot) for i in l):
                g0 = PVP_SLOT.get(slot)
                if g0: pvp_empty[prof].add(g0)
        for g, l in tmp.items(): pvp_lists[(prof, g)][s_] = l
        if tmp: pvp_done.append(prof)
out += ["-- Classement « JcJ » (page Meilleur équipement, choix JcJ) : mêmes colonnes, depuis la liste JcJ de ForeverDB",
        "-- (« Data from ForeverDB », licence GPL v3 ; poids de stats JcJ propres au site), en attendant une vraie source JcJ.",
        "-- Les variantes reprennent la liste de leur spé de base.",
        f'ns.BIS_PVP_READ = "{min((d.get("read") or "") for d in pvp_guides.values()) if pvp_guides else ""}"',
        "ns.BIS_PVP = {"]
for prof in sorted(set(pvp_done)):
    out.append(f"  {prof} = {{")
    for g in ORDER:
        rows = ranking(prof, g, pvp_lists, 1)
        if not rows:
            if g in pvp_empty[prof] and not pvp_lists.get((prof, g)):
                out.append(f"    {g if g[0].isalpha() else chr(91) + chr(34) + g + chr(34) + chr(93)} = {{}},")
            continue
        lk = g if g[0].isalpha() else f'["{g}"]'
        out.append(f"    {lk} = {{ " + " ".join(f"{{ {r[0]}, {r[1]}, {r[2]}, {r[3]}, {j + 1} }}," for j, r in enumerate(rows)) + " },")
    out.append("  },")
out.append("}")
for a, b in sorted(PVP_ALIAS.items()):
    if b in pvp_done: out.append(f"ns.BIS_PVP.{a} = ns.BIS_PVP.{b}")

# Poids de stats JcJ (22/12/2026) : les chiffres que ForeverDB publie sous « PvP stat weights », avec lesquels il range la
# liste ci-dessus. Le site compte par point ; l'addon compte le toucher, le critique, la hâte et l'expertise par 1 %
# (RATING_FALLBACK de Data.lua). 1 point d'Endurance = 10 points de vie (règle du jeu) ; en forme farouche, la puissance
# d'attaque des formes vaut la puissance d'attaque. « Bonus Armor » est compté dans l'armure ; la puissance d'attaque
# contre les humanoïdes n'est pas une stat lue par l'addon.
PVP_STAT = {"weapon DPS": "DPS", "hit": "HIT", "crit": "CRIT", "haste": "HASTE", "expertise": "EXP", "Strength": "STR",
            "Agility": "AGI", "Stamina": "STA", "Intellect": "INT", "Spirit": "SPI", "attack power": "AP",
            "ranged attack power": "RAP", "spell power": "SP", "spell damage": "SPDMG", "healing": "HEAL", "armor": "ARMOR",
            "defense": "DEF", "dodge": "DODGE", "parry": "PARRY", "block": "BLOCK", "block value": "BLOCKVAL",
            "mana per 5 sec": "MP5", "Health per 5 sec": "HP5", "Spell Penetration": "SPEN",
            "Arcane Damage Done": "SPARC", "Fire Damage Done": "SPFIRE", "Frost Damage Done": "SPFROST",
            "Holy Damage Done": "SPHOLY", "Nature Damage Done": "SPNAT", "Shadow Damage Done": "SPSHA"}
PVP_SKIP = {"Bonus Armor", "Attack Power Vs Humanoid"}
PER_PCT = {"HIT": 10, "CRIT": 14, "HASTE": 10, "EXP": 10}
out += ["", "-- Poids de stats JcJ de ForeverDB (mêmes unités que PROFILES : toucher, critique, hâte, expertise par 1 %)", "ns.PVP_WEIGHTS = {"]
pvp_w = {}
for d in pvp_guides.values():
    for spec, sd in d["specs"].items():
        if spec not in PVP_PROF or not sd.get("weights"): continue
        w = {}
        for name, v in sd["weights"].items():
            if name in PVP_SKIP: continue
            if name not in PVP_STAT: sys.exit(f"JcJ : stat inconnue « {name} » ({spec})")
            k = PVP_STAT[name]
            w[k] = round(v * PER_PCT.get(k, 1), 4)
        w["HP"] = round(w.get("STA", 0) / 10, 4)
        if spec == "feral-druid": w["FAP"] = w["AP"]
        pvp_w[PVP_PROF[spec]] = w
for prof, w in sorted(pvp_w.items()):
    out.append(f"  {prof} = {{ " + ", ".join(f"{k} = {v:g}" for k, v in sorted(w.items())) + " },")
out.append("}")
for a, b in sorted(PVP_ALIAS.items()):
    # (le Shockadin suit la liste du paladin Sacré, mais frappe en mêlée : pas ses poids de soigneur)
    if b in pvp_w and a != "PALADIN_SHOCK": out.append(f"ns.PVP_WEIGHTS.{a} = ns.PVP_WEIGHTS.{b}")
out += [""]
fx += ["}", ""]
open(os.path.join(ADDON, "BisConsensus.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(out))
open(os.path.join(ROOT, "tools", "test", "bis_heads.lua"), "w", encoding="utf-8", newline="\n").write("\n".join(fx))
print("sources :", ", ".join(["wowsims"] + sorted(guides)), "| date :", TODAY)
print("écartés (hors base, pas encore ouverts, main gauche à une main) :", dict(skipped))
print("écartés (butin de raid dans une liste d'avant raid) :", sorted(raid_in_pre))
print("écartés (la classe ne peut pas les porter) :", sorted(not_for))
print("objets en tête :", " ".join(report))
print("décidés par :", dict(how), ("| ex aequo : " + " ".join(ties)) if ties else "")
print("classement de raid (profil:sources) :", " ".join(rreport))
print("classement JcJ :", len(set(pvp_done)), "spés ; emplacements cités et encore vides :", sum(len(v) for v in pvp_empty.values()))
if unknown_first:
    sys.exit("objet inconnu en tête de la liste d'une source (numéro de Classic à mettre dans ALIAS, ou cas à relire puis à "
             "noter dans FIRST_UNKNOWN_OK) : " + ", ".join(f"{a}/{b}/{c}" for a, b, c in sorted(set(unknown_first))))
