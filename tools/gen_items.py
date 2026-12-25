#!/usr/bin/env python3
"""Génère FORGEVER/ItemsData.lua à partir de la base de WoWSims Forever (fichiers du jeu).

Usage : python3 tools/gen_items.py chemin/vers/db.json

Garde les objets équipables disponibles en jeu (phase 1) et ceux des prochaines mises à jour (phase 2, date 9999-12-31), de qualité Bonne (verte) ou mieux,
avec : emplacement, type d'armure/arme, niveau requis, niveau d'objet, qualité, classes, faction,
stats (+ valeur moyenne des effets « Utiliser » et des procs à N par minute), DPS, vitesse,
ensemble, objet unique, date d'ouverture (contenu annoncé) et la première source.
WoWSims 55cd345 (23/12/2026) a perdu les vendeurs JcJ (prix, camp, rang) de 276 pièces : comparer avant de remplacer le fichier.
Le butin des raids que la base ne situe pas encore vient de tools/raids/loot.json (Wowhead Forever et Method).
"""
import json, os, sys, math

LATER = "9999-12-31"  # objets des prochaines mises à jour (phase 2 des fichiers du jeu), pas encore datés
SCHEDULED = [  # contenu annoncé : butin disponible à partir de la date (identique à la synchro du site)
    # Onyxia (zone 2159), les Veilleurs (raid Hyjal), et les quêtes de la tête d'Onyxia (récompenses : pendentif,
    # chevalière, talisman ; Quel'Serrar) qui ne sont faisables qu'avec le raid
    {"date": "2026-12-09", "zones": [2159, 16597, 16871], "factions": [2819], "quests": [7490, 7491, 7495, 7496, 7509]},
]
# proto.Stat de WoWSims -> clés de stats de l'addon (les bonus d'école de magie ne sont pas des stats d'objet en jeu)
STAT = {0: "STR", 1: "AGI", 2: "STA", 3: "INT", 13: "SPI", 14: "AP", 15: "RAP", 16: "FAP", 17: "HIT", 18: "CRIT",
        19: "HASTE", 21: "EXP", 22: "DEF", 23: "BLOCK", 24: "BLOCKVAL", 25: "DODGE", 26: "PARRY", 27: "ARMOR",
        28: "ARMOR", 31: "MP5",
        # Bonus de dégâts d'une école de magie (arcanes, feu, givre, sacré, nature, ombre) : comptés pour les spés
        # qui lancent surtout des sorts de cette école (poids des profils, Data.lua)
        6: "SPARC", 7: "SPFIRE", 8: "SPFROST", 9: "SPHOLY", 10: "SPNAT", 11: "SPSHA"}
# Bonus « Équipé » absents des stats de la base WoWSims, vérifiés sur Wowhead Forever (score : 14 par % de critique)
# https://www.wowhead.com/forever/item=13965 (critique mêlée et distance +1,0 %), https://www.wowhead.com/forever/item=13968 (critique des sorts +1,0 %)
# (24/12/2026 : la base les donne maintenant, en pourcentages par sorte ; voir school_stats. Gardé pour une base plus ancienne.)
ITEM_FIX = {13965: {"PCRIT": 14}, 13968: {"SCRIT": 14}}
# Étiquettes de table de butin de WoWSims (« Guzzler », « Dark Coffer »…) à la place d'un nom de PNJ : le nom anglais
# officiel du PNJ de ce numéro (le français vient déjà de NpcNamesFR.lua : Hurley Blackbreath, Gardien noir Bethek…)
NPC_LABEL = {5716: "Zul'Lor", 9034: "Hate'rel", 9438: "Dark Keeper Bethek", 9537: "Hurley Blackbreath",
             15275: "Emperor Vek'nilash", 15543: "Princess Yauj",
             # (25/12/2026) sources sans nom dans la base : boss du Cœur du Magma (DungeonEncounter du client) et monstre
             # d'Azshara (Wowhead Forever)
             11502: "Ragnaros", 11982: "Magmadar", 12018: "Majordomo Executus", 12118: "Lucifron", 247237: "Blackmaw Berserker"}


def school_stats(ps, st):
    """Pourcentages de toucher et de critique d'un objet ou d'un enchantement, par sorte (PseudoStat de WoWSims, voir
    sim/core/stats/stats.go : 12 toucher mêlée, 24 toucher à distance EN TOUT, 14 critique mêlée, 25 critique à distance
    en tout, 15 critique des sorts). Avant le 24/12/2026 tout allait dans HIT / CRIT : « toucher avec les armes à
    distance » comptait pour un guerrier, « critique des sorts » pour un voleur.
      HIT / CRIT : vaut pour tous ; RHIT / RCRIT : à distance seulement ; PCRIT : mêlée et distance, pas les sorts ;
      SCRIT : sorts seulement. L'addon les compte selon la spé (ns.SchoolStat, Data.lua)."""
    def pv(i): return ps[i] if i < len(ps) else 0
    mh, rh, mc, rc, sc = pv(12), pv(24), pv(14), pv(25), pv(15)
    if mh: st["HIT"] = st.get("HIT", 0) + mh * 10
    if rh > mh: st["RHIT"] = st.get("RHIT", 0) + (rh - mh) * 10
    both = min(mc, sc)
    if both: st["CRIT"] = st.get("CRIT", 0) + both * 14
    if mc > both: st["PCRIT"] = st.get("PCRIT", 0) + (mc - both) * 14
    if sc > both: st["SCRIT"] = st.get("SCRIT", 0) + (sc - both) * 14
    if rc > mc: st["RCRIT"] = st.get("RCRIT", 0) + (rc - mc) * 14
# Butin de donjon de Forever absent de la base WoWSims (relevé par OneForAll 6.19.1, 20/12/2026) : caractéristiques,
# niveaux et lien relevés sur l'infobulle de Wowhead Forever (https://www.wowhead.com/forever/item=<id>), même schéma
# que la base (stats : 0 For, 1 Agi, 2 End, 3 Int, 13 Esp, 4 soins, 5 dégâts des sorts, 7 feu, 27 armure). Source :
# le boss qui le laisse, ou les monstres de l'instance (pnj 0) quand Wowhead le donne sur des monstres ordinaires.
def _extra(i, name, typ, arm, ilvl, req, bind, stats, zone, npc, **w):
    d = {"id": i, "name": name, "type": typ, "reqLvl": req, "phase": 1, "quality": 2, "bindType": bind,
         "sources": [{"drop": {"difficulty": 1, "npcId": npc, "zoneId": zone}}],
         "scalingOptions": {"0": dict({"stats": stats, "ilvl": ilvl}, **{k: v for k, v in w.items() if k.startswith("weaponDamage") or k == "unroundedDps"})}}
    if arm: d["armorType"] = arm
    for k in ("weaponType", "handType", "weaponSpeed"):
        if k in w: d[k] = w[k]
    return d
def _darkspear(i, name, typ, rank, stats, **w):
    """Récompense des chevaucheurs sombrelances (Horde), version du niveau 28 absente de la base WoWSims (ses versions
    38, 48 et 58 y sont ; rang 6 honoré, 7 révéré) : infobulle de Wowhead Forever (nether.wowhead.com), lue le 20/12/2026 ; vendue par Creeg Bothunk"""
    d = _extra(i, name, typ, 0, 33, 28, 1, stats, 0, 0, **w)
    d["quality"], d["factionRestriction"] = 3, 2
    if typ == 4: d["armorType"] = 1  # (cape : tissu, comme ses autres versions)
    d["sources"] = [{"rep": {"repFactionId": 2798, "repLevel": rank, "factionId": 2}},
                    {"soldBy": {"npcId": 263570, "npcName": "Creeg Bothunk", "zoneId": 17, "faction": 2}}]
    return d
EXTRA_ITEMS = [
    _darkspear(272078, "Darkspear Raider's Cloak", 4, 6, {"2": 4, "3": 8, "13": 3, "27": 25}),
    _darkspear(272082, "Darkspear Raider's Reaper", 13, 7, {"0": 16, "2": 4}, weaponType=1, handType=4, weaponSpeed=3.1,
               weaponDamageMin=69, weaponDamageMax=104, unroundedDps=27.9),
    _darkspear(272086, "Darkspear Insurgent's Spellblade", 13, 7, {"2": 4, "3": 6, "13": 3, "4": 36, "5": 36}, weaponType=2,
               handType=1, weaponSpeed=1.4, weaponDamageMin=14, weaponDamageMax=26, unroundedDps=14.29),
    _darkspear(272090, "Tome of the Darkspear Prophecy", 13, 7, {"2": 8, "3": 4, "4": 2, "5": 2}, weaponType=5, handType=3),
    _darkspear(272094, "Darkspear Skirmisher's Bludgeon", 13, 7, {"2": 7, "14": 6, "15": 6}, weaponType=4, handType=1,
               weaponSpeed=2.8, weaponDamageMin=42, weaponDamageMax=78, unroundedDps=21.43),
    _extra(1943, "Goblin Mail Leggings", 9, 3, 19, 14, 2, {"0": 4, "2": 3, "27": 144}, 1581, 0),
    _extra(5943, "Rift Bracers", 6, 3, 25, 20, 1, {"2": 4, "4": 2, "5": 2, "27": 80}, 209, 0),
    _extra(6679, "Armor Piercer", 13, 0, 29, 24, 1, {"1": 11}, 491, 0, weaponType=6, handType=4, weaponSpeed=2.6,
           weaponDamageMin=41, weaponDamageMax=62, unroundedDps=19.81),
    _extra(7711, "Robe of Doan", 5, 1, 39, 34, 1, {"2": 4, "13": 8, "7": 16, "27": 52}, 796, 6487),
    _extra(7712, "Mantle of Doan", 3, 1, 39, 34, 1, {"3": 6, "13": 8, "4": 7, "5": 7, "27": 39}, 796, 6487),
    _extra(274294, "Library Walkers", 10, 1, 39, 34, 1, {"3": 9, "4": 13, "5": 5, "27": 35}, 796, 6487),
]
# Emplacement absent de la base WoWSims (objet sans « type ») : Piccolo de la flamme ardente, bijou du chanteur Forresten
# (Stratholme ; Wowhead Forever : « Lâché par Hearthsinger Forresten », 1209 / 6526)
TYPE_FIX = {13379: 12}
SLOT = {1: "INVTYPE_HEAD", 2: "INVTYPE_NECK", 3: "INVTYPE_SHOULDER", 4: "INVTYPE_CLOAK", 5: "INVTYPE_CHEST",
        6: "INVTYPE_WRIST", 7: "INVTYPE_HAND", 8: "INVTYPE_WAIST", 9: "INVTYPE_LEGS", 10: "INVTYPE_FEET",
        11: "INVTYPE_FINGER", 12: "INVTYPE_TRINKET"}
LOC_CODE = {loc: i for i, loc in enumerate([
    "INVTYPE_HEAD", "INVTYPE_NECK", "INVTYPE_SHOULDER", "INVTYPE_CLOAK", "INVTYPE_CHEST", "INVTYPE_WRIST",
    "INVTYPE_HAND", "INVTYPE_WAIST", "INVTYPE_LEGS", "INVTYPE_FEET", "INVTYPE_FINGER", "INVTYPE_TRINKET",
    "INVTYPE_WEAPON", "INVTYPE_WEAPONMAINHAND", "INVTYPE_WEAPONOFFHAND", "INVTYPE_2HWEAPON", "INVTYPE_SHIELD",
    "INVTYPE_HOLDABLE", "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN", "INVTYPE_RELIC"], start=1)}
WEAPON_SUB = {1: (0, 1), 2: (15, 15), 3: (13, 13), 4: (4, 5), 6: (6, 6), 8: (10, 10), 9: (7, 8)}
RANGED = {1: ("INVTYPE_RANGED", 2, 2), 2: ("INVTYPE_RANGEDRIGHT", 2, 18), 3: ("INVTYPE_RANGEDRIGHT", 2, 3),
          4: ("INVTYPE_THROWN", 2, 16), 5: ("INVTYPE_RANGEDRIGHT", 2, 19), 6: ("INVTYPE_RELIC", 4, 8),
          7: ("INVTYPE_RELIC", 4, 7), 8: ("INVTYPE_RELIC", 4, 9)}
# Raids de Classic (les fichiers ne précisent pas la difficulté pour Onyxia)
RAID_ZONES = [2159, 2717, 2677, 1977, 3429, 3428, 3456, 16597, 16871]
CLOSED_RAIDS = {2717, 2677, 1977, 3429, 3428, 3456}  # raids de Classic pas encore ouverts sur Forever
TOKEN_NPC, TOKEN_ZONE = 268044, 616  # Loren Ravenlock (mont Hyjal, 68,5 47,6) échange les jetons de palier 1 (Wowhead Forever)
RAID_LOOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "raids", "loot.json")
CLASS_BIT = {1: 1, 2: 2, 3: 4, 4: 8, 5: 16, 7: 32, 8: 64, 9: 128, 11: 256}  # proto.Class -> masque


def shape(it):
    loc, cls, sub = SLOT.get(it.get("type")), 4, it.get("armorType", 0)
    if it.get("type") == 13:
        wt, ht = it.get("weaponType"), it.get("handType")
        if wt == 7: loc, cls, sub = "INVTYPE_SHIELD", 4, 6
        elif wt == 5: loc, cls, sub = "INVTYPE_HOLDABLE", 4, 0
        else:
            loc = {4: "INVTYPE_2HWEAPON", 1: "INVTYPE_WEAPONMAINHAND", 3: "INVTYPE_WEAPONOFFHAND"}.get(ht, "INVTYPE_WEAPON")
            # (sans type d'arme : canne à pêche, sous-classe 20 du jeu ; avant le 24/12/2026 elle passait pour une hache)
            cls, sub = 2, WEAPON_SUB.get(wt, (20, 20))[1 if ht == 4 else 0]
    elif it.get("type") == 14:
        r = RANGED.get(it.get("rangedWeaponType"))
        if r: loc, cls, sub = r
    return loc, cls, sub


def uptime(e):
    dur = (e.get("effectDurationMs") or 0) / 1000
    if not dur: return None
    if e.get("onUse", {}).get("cooldownMs"):
        return min(1, dur / max(dur, e["onUse"]["cooldownMs"] / 1000))
    p = e.get("proc") or {}
    if p.get("ppm") and not p.get("icdMs"):
        return 1 - math.exp(-p["ppm"] * dur / 60)
    return None


def stats_of(raw, into, mult=1.0):
    heal, dmg = raw.get("4", 0), raw.get("5", 0)
    if heal and heal == dmg: into["SP"] = into.get("SP", 0) + heal * mult
    else:
        if heal: into["HEAL"] = into.get("HEAL", 0) + heal * mult
        if dmg: into["SPDMG"] = into.get("SPDMG", 0) + dmg * mult
    # la puissance d'attaque des fichiers du jeu vaut en mêlée et à distance : comptée une fois (comparée dans le bloc lu,
    # pas sur le total : un effet ajouté à une base déjà réduite laissait la sienne comptée deux fois, 24/12/2026)
    same_ap = raw.get("14") and raw.get("14") == raw.get("15")
    for k, v in raw.items():
        key = STAT.get(int(k))
        if key == "RAP" and same_ap: continue
        if key and v: into[key] = into.get(key, 0) + v * mult


def extra_sources():
    """Sources reprises de forever-db (GPL-3.0) pour les objets que WoWSims laisse sans source : {objet: (source, PNJ, nom)}."""
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "foreverdb", "item_sources.tsv")
    out = {}
    if os.path.exists(path):
        for line in open(path, encoding="utf-8"):
            if line.startswith("#") or not line.strip(): continue
            f = line.rstrip("\n").split("\t")
            out[int(f[0])] = (f[1], int(f[2] or 0), f[3] if len(f) > 3 else "")
    return out


EXTRA_SRC = extra_sources()
# Butin de donjon que forever-db n'a pas encore vu tomber (chance 0) alors que les autres objets du même boss y sont :
# boss de la liste de ForeverDungeons 0.24.1 (licence MIT), confirmé par la page de l'objet sur Wowhead Forever
# (« Dropped by », relevé le 20/12/2026). { objet: (source, PNJ, nom) }
WOWHEAD_DROPS = {
    275001: ("d:16842:259281:1", 259281, "War Handler Ashka"), 275003: ("d:16842:259281:1", 259281, "War Handler Ashka"),
    286429: ("d:16842:264773:1", 264773, "Bossman Toof"), 286430: ("d:16842:264773:1", 264773, "Bossman Toof"),
    286662: ("d:16550:264172:1", 264172, "Umbra"),
    286646: ("d:16550:264177:1", 264177, "Gill"), 286649: ("d:16550:264177:1", 264177, "Gill"),
    280013: ("d:16667:261811:1", 261811, "Tor'Rel"),
    286650: ("d:16550:260468:1", 260468, "\"Pyromancer\" Braxton"), 286651: ("d:16550:260468:1", 260468, "\"Pyromancer\" Braxton"),
}

# Objets sans source que forever.warcraftdb.com voit tomber de 5 à 8 créatures de donjons différents (onglet « Dropped
# By », relevé le 20/12/2026) : butin du monde. Les objets vus sur un seul boss restent sans source (une prise sur 40).
WARCRAFTDB_WORLD = {10145, 10153, 10226, 10255, 10364, 10391, 15220, 15239, 15256}

# Boss que la base laisse de côté (« tombe dans le donjon », sans boss, ou sans source) alors que la page de l'objet sur
# Wowhead Forever le donne en tête de « Dropped by » (relevé le 20/12/2026, relecture des écarts de DungeonJournal) :
# gagne sur la source moins précise. { objet: (source, PNJ, nom) }
WOWHEAD_BOSS = {
    **{i: ("d:1583:9736:1", 9736, "Quartermaster Zigris") for i in (16673, 16680, 16683, 16696, 16703, 16713, 16716, 16735)},
    5943: ("d:209:4627:1", 4627, "Arugal's Voidwalker"),
    279857: ("d:0:262716:0", 262716, "Kroog"),
}


def previous_sources(path):
    """Sources du fichier déjà généré : {objet: source}. Une source connue n'est jamais perdue quand WoWSims la retire
    (butin d'un raid encore fermé) ou la rend moins précise (boss devenu « monstres du raid »)."""
    import re
    if not os.path.exists(path): return {}
    s = open(path, encoding="utf-8").read()
    a, b = s.find("ns.ITEMS_DB"), s.find("ns.ITEMS_NPC")
    return {int(i): row.rsplit("|", 1)[-1] for i, row in re.findall(r'\[(\d+)\] = "([^"]*\|[^"]*)"', s[a:b])}


PREV_SRC = {}
PREV_FAC = {}  # camp déjà relevé de chaque objet (les vendeurs JcJ retirés de la base WoWSims le 23/12/2026)


def previous_factions(path):
    import re
    if not os.path.exists(path): return {}
    s = open(path, encoding="utf-8").read()
    a, b = s.find("ns.ITEMS_DB"), s.find("ns.ITEMS_NPC")
    out = {}
    for i, row in re.findall(r'\[(\d+)\] = "([^"]*\|[^"]*)"', s[a:b]):
        f = row.split("|")
        if len(f) == 15 and f[7]: out[int(i)] = int(f[7])
    return out


def previous_npcs(path):
    import re
    if not os.path.exists(path): return {}
    s = open(path, encoding="utf-8").read()
    a, b = s.find("ns.ITEMS_NPC"), s.find("ns.NPC_LOOT")
    return {int(i): json.loads('"' + n + '"') for i, n in re.findall(r'\[(\d+)\] = "((?:[^"\\]|\\.)*)"', s[a:b])}


PVP_FORCE = {274444: 2, 274445: 1}  # Greater Insignia of the Horde / of the Alliance
pvp_legacy = []


PALUNS = {286982, 286983, 286984, 286985, 286986, 287068}


def previous_enchant_items(path):
    """Objet (parchemin, formule) de chaque enchantement du fichier déjà généré : {(effet, nom anglais): objet}.
    L'addon reconnaît un enchantement à cet objet (Enchants.lua, check_enchants.py) : il ne change pas quand WoWSims
    le retire ou le remplace par un autre."""
    import re
    if not os.path.exists(path): return {}
    s = open(path, encoding="utf-8").read()
    a = s.find("ns.ENCHANTS_DB")
    return {(e, n): int(i) for e, i, n in re.findall(r'"(\d+)\|\d+\|(\d+)\|[^"]*\|([^"|]*)"', s[a:])} if a >= 0 else {}


PREV_ENCH = {}


# Boss d'une même rencontre rangés sous un seul : Ravus et Darlissa (Profondeurs des Saisons, rencontre 3485), un seul
# combat ; la base WoWSims du 20/12/2026 range une partie du butin sous Ravus (259905), l'addon montre la rencontre sous
# Darlissa (259906, Instances.lua)
NPC_SAME = {259905: 259906}
def source(srcs):
    for s in srcs:
        t, v = next(iter(s.items()))
        if t == "drop":
            npc = NPC_SAME.get(v.get('npcId', 0), v.get('npcId', 0))
            if not npc and not v.get('zoneId'): return "w"  # (« World Drop » : butin du monde, sans lieu)
            return f"d:{v.get('zoneId', 0)}:{npc}:{v.get('difficulty', 0)}"
        if t == "quest": return f"q:{v.get('zoneId', 0)}:{v.get('id', 0)}"
        if t == "soldBy": return f"v:{v.get('zoneId', 0)}:{v.get('npcId', 0)}"
        if t == "crafted": return f"c:{v.get('profession', 0)}:{v.get('spellId', 0)}"
        if t == "rep": return f"r:{v.get('repFactionId', 0)}:{v.get('repLevel', 0)}"
        if t == "pvp": return "p"
    return ""


def main(path):
    PREV_SRC.update(previous_sources(sys.argv[2] if len(sys.argv) > 2 else "FORGEVER/ItemsData.lua"))
    PREV_ENCH.update(previous_enchant_items(sys.argv[2] if len(sys.argv) > 2 else "FORGEVER/ItemsData.lua"))
    PREV_FAC.update(previous_factions(sys.argv[2] if len(sys.argv) > 2 else "FORGEVER/ItemsData.lua"))
    db = json.load(open(path, encoding="utf-8"))
    have = {it["id"] for it in db["items"]}
    db["items"] += [it for it in EXTRA_ITEMS if it["id"] not in have]
    npcs = {n["id"]: n["name"] for n in db["npcs"]}
    # WoWSims range le coffre du tribut des Gordok sous Cho'Rush (14324) et le nomme « Tribute » : son vrai nom
    # (warcraft.wiki.gg « Gordok Commons ») ; le butin reste à lui, la fenêtre du donjon dit que c'est le tribut
    if npcs.get(14324) == "Tribute": npcs[14324] = "Cho'Rush the Observer"
    used_npcs, out = set(), []
    npc_loot, instances = {}, {}  # PNJ -> objets qu'il laisse tomber ; zone -> 1 donjon / 2 raid
    # Butin des raids ouverts : objet -> boss ; pièce de palier -> boss qui laisse son jeton
    raid = json.load(open(RAID_LOOT, encoding="utf-8"))
    drops, tokens = {}, {}
    for b in raid["bosses"]:
        npcs[b["npc"]] = b["name"]
        for i in b["items"]: drops[int(i)] = {"drop": {"zoneId": b["zone"], "npcId": b["npc"], "difficulty": 2}}
    # Monstres du raid entre les boss : zone connue, pas de boss
    for zone, items in raid.get("trash", {}).items():
        for i in items: drops.setdefault(int(i), {"drop": {"zoneId": int(zone), "npcId": 0, "difficulty": 2}})
    # Butin d'un boss du raid pas encore connu : PNJ -1 (« boss pas encore connu » dans l'addon, pas les monstres)
    for zone, items in raid.get("boss_unknown", {}).items():
        for i in items: drops.setdefault(int(i), {"drop": {"zoneId": int(zone), "npcId": -1, "difficulty": 2}})
    for piece, token in raid["tokens"].items():
        tokens[int(piece)] = token
        # Boss encore inconnu (gants, jambières) : le personnage qui échange le jeton
        drops[int(piece)] = drops.get(token) or {"soldBy": {"zoneId": TOKEN_ZONE, "npcId": TOKEN_NPC}}
    npcs[TOKEN_NPC] = "Loren Ravenlock"
    for it in db["items"]:
        phase = it.get("phase") or 1
        if phase > 2 or (it.get("quality") or 1) < 2: continue
        if it["id"] in TYPE_FIX and not it.get("type"): it["type"] = TYPE_FIX[it["id"]]
        loc, cls, sub = shape(it)
        if not loc: continue
        srcs = it.get("sources") or []
        if it["id"] in drops:  # un boss d'un raid fermé ne compte pas : l'objet tombe maintenant ailleurs
            srcs = [s for s in srcs if (s.get("drop") or {}).get("zoneId") not in CLOSED_RAIDS
                    and not ("drop" in s and s["drop"].get("difficulty") == 2 and not s["drop"].get("npcId"))]
            if drops[it["id"]] not in srcs: srcs = srcs + [drops[it["id"]]]
        else:
            # « Tombe dans le raid », sans boss (WoWSims, depuis le 14/12/2026) : ce n'est pas le butin des monstres du raid,
            # qui vient de tools/raids/loot.json ; le boss n'est pas connu, l'objet reste sans source
            srcs = [s for s in srcs if not ("drop" in s and s["drop"].get("difficulty") == 2 and not s["drop"].get("npcId"))]
        gated, any_open = None, not srcs
        for s in srcs:
            t, v = next(iter(s.items()))
            sched = next((x for x in SCHEDULED if (t == "drop" and v.get("zoneId") in x["zones"]) or
                          (t == "rep" and v.get("repFactionId") in x["factions"]) or
                          (t == "quest" and (v.get("id") in x.get("quests", []) or v.get("zoneId") in x["zones"]))), None)
            if sched: gated = min(gated, sched["date"]) if gated else sched["date"]
            else: any_open = True
        date = gated if (gated and not any_open) else ""
        if it["id"] in tokens: date = SCHEDULED[0]["date"]
        # (les objets de niveau 75 tombent déjà, rarement : la base les range dans la phase 2)
        if phase == 2 and it["id"] not in drops: date = LATER  # contenu des mises à jour suivantes, sans date annoncée
        fac = it.get("factionRestriction") or 0
        if not fac and srcs:
            fs = set()
            for s in srcs:
                t, v = next(iter(s.items()))
                if t in ("soldBy", "quest"): fs.add(v.get("faction") or None)
                elif t == "rep": fs.add(v.get("factionId") or None)
                elif t == "pvp":
                    # Pièce de rang de Forever : la base dit son camp (ceintures, brassards, capes et collier « Premier »
                    # n'avaient aucun camp : chacun voyait ceux de l'autre, 24/12/2026). Pas les sceaux, qu'elle range
                    # tous côté Alliance alors qu'ils servent aux deux camps.
                    if v.get("rankGear") and v.get("faction") and "Seal" not in it.get("name", ""): fs.add(v["faction"])
                    continue
                else: fs.add(None)
            if len(fs) == 1 and None not in fs: fac = fs.pop()
        # (camp déjà relevé et que la base ne donne plus : il reste — récompenses de quête propres à un camp, vendeurs JcJ)
        if not fac: fac = PREV_FAC.get(it["id"], 0)
        so = it.get("scalingOptions", {}).get("0", {})
        st = {}
        stats_of(so.get("stats", {}), st)
        for e in it.get("itemEffects") or []:
            raw = (e.get("scalingOptions") or {}).get("0", {}).get("stats")
            up = uptime(e) if raw else None
            if raw and up: stats_of(raw, st, up)
        # Bonus en pourcentage portés par l'objet (« Équipé : critique +1 % ») : même conversion que les enchantements
        ps = it.get("pseudoStats") or so.get("pseudoStats") or []
        school_stats(ps, st)
        if not any(ps):
            for k, v in ITEM_FIX.get(it["id"], {}).items():
                if not st.get(k): st[k] = v
        mask = 0
        for c in it.get("classAllowlist") or []: mask |= CLASS_BIT.get(c, 0)
        stat_str = ",".join(f"{k}={round(v, 1):g}" for k, v in sorted(st.items()) if round(v, 1))
        src = source(srcs)
        prev = PREV_SRC.get(it["id"], "")
        # L'ordre des sources change d'une base à l'autre : celle déjà affichée reste tant que WoWSims la donne encore
        if prev and prev != src and prev in [source([x]) for x in srcs]: src = prev
        # Vendeur JcJ déjà relevé (vendeur, camp), que la base WoWSims a remplacé le 23/12/2026 par une simple étiquette
        # « JcJ » : il reste, avec son camp (sinon chaque camp voyait les récompenses de l'autre)
        if src == "p" and prev.startswith("v:"):
            src = prev
            if not fac: fac = PREV_FAC.get(it["id"], 0)
        # Bijou de rang 2 (« Requires Corporal / Grunt (Rank 2) » dans son infobulle) que la base range chez un simple
        # vendeur : récompense de rang, avec son camp
        if it["id"] in PVP_FORCE: src, fac = "p", PVP_FORCE[it["id"]]
        # Ancienne pièce de rang (« Knight-Captain's… », « Marshal's… », insignes de classe) que la base étiquette JcJ sans
        # la compter parmi les pièces de rang de Forever : listée à part, montrée seulement si un vendeur la vend
        if src == "p" and it["id"] not in PVP_FORCE and not any(x.get("pvp", {}).get("rankGear") for x in srcs):
            pvp_legacy.append(it["id"])
        # Boss déjà connu, que WoWSims ne nomme pas : il reste, avec le lieu de WoWSims (Tor'Rel, « Ravasaur Hunters »)
        a, b = prev.split(":"), src.split(":")
        if a[0] == b[0] == "d" and a[2] not in ("0", "-1") and b[2] == "0" and a[1] in ("0", b[1]):
            src = f"d:{b[1]}:{a[2]}:{b[3]}"
            npc_loot.setdefault(int(a[2]), []).append(it["id"])
        # (« World Drop » sans zone chez WoWSims, depuis le 17/12/2026 : la source précise déjà relevée reste)
        if prev and prev not in ("w", "d:0:0:0") and (src in ("", "w") or (src.startswith("d:") and src.split(":")[2] == "0" and prev.startswith("d:")
                                                and prev.split(":")[1] == src.split(":")[1] and prev.split(":")[2] != "0")
                                     or (src.startswith("d:0:") and prev.startswith("d:") and prev.split(":")[1] != "0")):
            src = prev
            if src.startswith("d:") and src.split(":")[2] not in ("0", "-1"):  # (son boss garde l'objet dans son butin)
                npc_loot.setdefault(int(src.split(":")[2]), []).append(it["id"])
                if src.split(":")[3] in ("1", "2"):
                    z = int(src.split(":")[1]); instances[z] = max(instances.get(z, 0), int(src.split(":")[3]))
        # Monstres du site de fouilles des Paluns (relecture du 20/12/2026) : WoWSims dit seulement « World Drop »
        if it["id"] in PALUNS and src in ("", "w"):
            src = "d:16732:0:1"; instances[16732] = max(instances.get(16732, 0), 1)
        # Sans source chez WoWSims : celle de forever-db, quand il en a une sûre (tools/foreverdb/gen_item_sources.lua)
        if not src and it["id"] in EXTRA_SRC:
            src = EXTRA_SRC[it["id"]][0]
            if src.startswith("d:") and src.split(":")[2] not in ("0", "-1"):  # (le monstre a l'objet dans son butin)
                npc_loot.setdefault(int(src.split(":")[2]), []).append(it["id"])
        if not src and it["id"] in WOWHEAD_DROPS:
            src, xnpc, xname = WOWHEAD_DROPS[it["id"]]
            npc_loot.setdefault(xnpc, []).append(it["id"])
            npcs.setdefault(xnpc, xname)
        if not src and it["id"] in WARCRAFTDB_WORLD:
            src = "w"
        if it["id"] in WOWHEAD_BOSS and (not src or (src.startswith("d:") and src.split(":")[2] == "0")):
            src, xnpc, xname = WOWHEAD_BOSS[it["id"]]
            npc_loot.setdefault(xnpc, []).append(it["id"])
            npcs.setdefault(xnpc, xname); used_npcs.add(xnpc)
        # (nom du PNJ de forever-db, aussi quand la source a été gardée du fichier précédent)
        if it["id"] in EXTRA_SRC and EXTRA_SRC[it["id"]][0] == src:
            _, xnpc, xname = EXTRA_SRC[it["id"]]
            if xnpc and xname: npcs.setdefault(xnpc, xname)
        for sx in srcs:
            t, v = next(iter(sx.items()))
            if t == "soldBy" and v.get("npcId") and v.get("npcName"): npcs.setdefault(v["npcId"], v["npcName"])
            if t == "drop":
                if (v.get("npcId") or 0) > 0:
                    xn = NPC_SAME.get(v["npcId"], v["npcId"])
                    npc_loot.setdefault(xn, []).append(it["id"]); used_npcs.add(xn)
                if v.get("difficulty") in (1, 2) and v.get("zoneId"):
                    instances[v["zoneId"]] = max(instances.get(v["zoneId"], 0), v["difficulty"])
        if src.startswith(("d:", "v:")) and int(src.split(":")[2]) > 0: used_npcs.add(int(src.split(":")[2]))
        fields = [LOC_CODE[loc], cls, sub, it.get("reqLvl") or 1, so.get("ilvl") or 0, it.get("quality") or 2, mask, fac,
                  stat_str, round(so.get("unroundedDps") or 0, 1), round(it.get("weaponSpeed") or 0, 2),
                  it.get("setId") or 0, 1 if it.get("unique") else 0, date, src]
        out.append((it["id"], "|".join("" if f in (0, "") else (f"{f:g}" if isinstance(f, float) else str(f)) for f in fields)))
    lines = [
        "local ADDON, ns = ...",
        "",
        "-- Objets équipables de WoW Forever disponibles en jeu (générés par tools/gen_items.py depuis la base de",
        "-- WoWSims Forever, tirée des fichiers du jeu). Ne pas modifier à la main.",
        "-- Champs : emplacement|classe|sous-classe|niveau requis|niveau d'objet|qualité|classes (masque)|faction|",
        "--          stats|DPS|vitesse|ensemble|unique|date d'ouverture|source",
        f"ns.ITEMS_COUNT = {len(out)}",
        "ns.ITEMS_DB = {",
    ]
    lines += [f'  [{i}] = "{s}",' for i, s in sorted(out)]
    lines += ["}", "", "-- PNJ des sources (noms des fichiers du jeu, en anglais)", "ns.ITEMS_NPC = {"]
    for n, name in previous_npcs(sys.argv[2] if len(sys.argv) > 2 else "FORGEVER/ItemsData.lua").items():
        npcs.setdefault(n, name)  # (PNJ d'une source gardée du fichier précédent : son nom reste)
    npcs.update(NPC_LABEL)
    lines += [f'  [{n}] = {json.dumps(npcs[n], ensure_ascii=False)},' for n in sorted(used_npcs) if n in npcs]
    lines += ["}", "", "-- Butin équipable de chaque PNJ (boss compris)", "ns.NPC_LOOT = {"]
    lines += [f'  [{n}] = "{",".join(str(i) for i in sorted(set(ids)))}",' for n, ids in sorted(npc_loot.items())]
    for z in RAID_ZONES: instances[z] = 2
    # Enchantements disponibles (phase 1) : effet|sort|objet|emplacement|autres emplacements|type d'arme|stats|nom anglais
    ench = []
    for e in db.get("enchants", []):
        if e.get("phase") != 1: continue
        # (base WoWSims d'après le 20/12/2026 : stats et pseudo-stats rangées sous « unitStats »)
        us = e.get("unitStats") or {}
        raw = {str(i): v for i, v in enumerate(e.get("stats") or us.get("stats") or []) if v}
        st = {}
        stats_of(raw, st)
        # Bonus en pourcentage des fichiers du jeu (PseudoStat de WoWSims) convertis en score : toucher 10 et critique 14
        # par point de pourcentage (table gtCombatRatings de Forever), comme ns.RATING_FALLBACK
        ps = e.get("pseudoStats") or us.get("pseudoStats") or []
        school_stats(ps, st)
        stat_str = ",".join(f"{k}={round(v, 1):g}" for k, v in sorted(st.items()) if round(v, 1))
        ench.append("|".join(str(x) for x in [e.get("effectId", 0), e.get("spellId", 0),
                    PREV_ENCH.get((str(e.get("effectId", 0)), (e.get("name") or "").replace("|", "/").replace('"', "'")))
                    or e.get("itemId", 0) or "", e.get("type", 0),
                    ",".join(str(t) for t in e.get("extraTypes") or []), e.get("enchantType", 0) or "", stat_str,
                    (e.get("name") or "").replace("|", "/").replace('"', "'")]))
    lines += ["}", "", "-- Pièces de palier 1 qui s'échangent contre un jeton : objet -> jeton", "ns.TOKEN_ITEMS = {"]
    kept = {i for i, _ in out}
    lines += [f"  [{i}] = {t}," for i, t in sorted(tokens.items()) if i in kept]
    lines += ["}", "", "-- Zones instanciées : 1 = donjon, 2 = raid", "ns.INSTANCES = {"]
    lines += [f"  [{z}] = {k}," for z, k in sorted(instances.items())]
    names = {it["id"]: it.get("name") or "" for it in db["items"]}
    lines += ["}", "", "-- Noms anglais des objets (recherche ; le jeu donne les noms français quand ils sont en cache)", "ns.ITEMS_NAME = {"]
    lines += [f'  [{i}] = {json.dumps(names.get(i, ""), ensure_ascii=False)},' for i, _ in sorted(out)]
    lines += ["}", "", "-- Enchantements disponibles en jeu", "ns.ENCHANTS_DB = {"]
    lines += [f'  "{x}",' for x in ench]
    lines += ["}", "", "-- Anciennes pièces de rang, étiquetées JcJ par la base sans être des pièces de rang de Forever : hors des",
              "-- récompenses tant qu'aucun vendeur JcJ ne les a montrées (Items.lua)", "ns.PVP_LEGACY = {"]
    ids = sorted(set(pvp_legacy))
    lines += ["  " + " ".join(f"[{i}] = true," for i in ids[k:k + 12]) for k in range(0, len(ids), 12)]
    lines += ["}", ""]
    open(sys.argv[2] if len(sys.argv) > 2 else "FORGEVER/ItemsData.lua", "w", encoding="utf-8").write("\n".join(lines))
    print(len(out), "objets,", len(used_npcs), "PNJ")


if __name__ == "__main__":
    main(sys.argv[1])
