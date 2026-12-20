#!/usr/bin/env python3
"""Génère FORGEVER_Quetes/InstQuestsForever.lua : quêtes des 9 donjons propres à WoW Forever, absents de QuestieDB.
Même format que InstQuestsData.lua (tools/gen_inst_quests.py), ajouté à ns.INST_QUESTS.

Sources :
  - guides « <donjon> Quests » de Warcraft Tavern (https://www.warcrafttavern.com/forever/guides/<guide>-quests/) :
    liste des quêtes, celles faites dans le donjon et l'ordre des suites (relevés à la main dans CHAINS ci-dessous) ;
  - forever.warcraftdb.com (API publique /api/data/node/quest/<id>) : niveau, niveau requis, camp, donneur et sa
    carte, nom et objectif en anglais ;
  - infobulles de Wowhead Forever (nether.wowhead.com/forever/fr/tooltip/…) : nom et objectif en français, nom
    français du donneur.
Usage : python3 tools/gen_forever_dungeon_quests.py <dossier de cache>
Les fiches absentes du cache sont lues en ligne, avec une pause entre deux lectures. Le dossier de cache doit aussi
contenir UiMapAssignment.csv (wago.tools, produit wowf) pour passer de la carte du donneur à sa zone."""
import csv, html, json, os, re, sys, time, urllib.request

# zone du donjon : (guide, [(quête, faite dans le donjon, (quêtes préalables…), camp d'après le guide), …])
# « préalables » : la ou les quêtes à rendre avant (une seule suffit, sauf dans les introductions où le guide demande
# les deux : 545 et 205, qui ne sont que des étapes de suite). Camp : celui de warcraftdb s'il en donne un, sinon celui
# du guide (warcraftdb dit « les deux » pour des quêtes données dans une ville d'un seul camp). Les deux « Écu de
# Lordaeron » sont rangés d'après le PNJ à qui on les rend : 95189 Lady Dena Kennedy (Alliance), 95204 Oran
# Snakewrithe (Undercity).
CHAINS = {
    16544: ('city-of-dalaran', [  # city-of-dalaran
        (96988, True, (), 'H'),  # H Source of Power
        (96986, True, (), 'H'),  # H The Grave Knight
        (96987, True, (), 'H'),  # H Opportunistic Education
        (96984, True, (92434,), 'H'),  # H Heart of Disruption
        (92434, False, (545,), 'H'),  # H Blood in the Streets
        (92489, True, (), 'A'),  # A Power Overwhelming
        (92456, True, (), 'A'),  # A A Green Sample
        (92457, True, (92432,), 'A'),  # A Starving Arcane
        (92432, False, (), 'A'),  # A An Alarming Request
        (92458, True, (92432,), 'A'),  # A Heart of Disruption
        (544, False, (), 'H'),  # H Prison Break In
        (93680, False, (), 'H'),  # H Key to the City
        (545, False, (544,93680), 'H'),  # H Dalaran Patrols
        (556, False, (), 'H'),  # H Stone Tokens
        (557, False, (556,), 'H'),  # H Bracers of Binding
        (97287, False, (96984,), 'H'),  # H Shrewd Negotiations
    ]),
    16550: ('the-drowned-city', [  # the-drowned-city
        (97130, True, (), 'A'),  # A Ancient Gurubashi Secrets
        (95788, True, (95786,), 'A'),  # A Magics of the Drowned City
        (203, False, (), 'A'),  # A The Second Rebellion
        (204, False, (), 'A'),  # A Bad Medicine
        (205, False, (203,204), 'A'),  # A Troll Witchery
        (95786, False, (205,), 'A'),  # A An Acquaintance in Southshore
        (95798, False, (95788,), 'A'),  # A The Web of Magic
        (95787, True, (205,), 'A'),  # A Take Two With Water
        (95799, False, (95787,), 'A'),  # A Findings for the Explorer’s League
        (96774, True, (), 'H'),  # H Ancient Gurubashi Idol
        (95775, True, (95770,), 'H'),  # H The Drowned City
        (629, False, (), 'H'),  # H The Vile Reef
        (95748, False, (629,), 'H'),  # H The Gurubashi Legends of Old
        (95770, False, (95748,), 'H'),  # H Locating the Lost City
        (96078, False, (95775,), 'H'),  # H A Tale Spun Around the Fire
        (95776, True, (95773,), 'H'),  # H The Only Good Brinescale…
        (95773, False, (629,), 'H'),  # H Enemies in the Water
        (95789, True, (), ''),  # - Shady Saltseers
        (95791, True, (), ''),  # - The Saltseer Captain
    ]),
    16554: ('blackmaw-hold', [  # blackmaw-hold
        (97327, True, (), ''),  # variante de la quête d'Ekkal (PNJ 235903), à côté de 96246 (ForeverDungeons 0.24.1, Wowhead Forever)
        (97173, True, (), 'A'),  # A Blackmaw Magic
        (92344, True, (92345,), 'A'),  # A Get to the Roots of It
        (92345, False, (), 'A'),  # A Beneath Nordrassil
        (97198, True, (), 'H'),  # H Blackmaw Magic
        (92343, True, (92346,), 'H'),  # H Get to the Roots of It
        (92346, False, (), 'H'),  # H Beneath Nordrassil
        (92070, True, (), ''),  # - A Lost Memento
        (96246, True, (), ''),  # - Blackmaw Pouches
        (92065, True, (86814,), ''),  # - Blackmaw Reclamation
        (86752, False, (), ''),  # - Report to Rageroar
        (86791, False, (86752,), ''),  # - Missing Blackmaw Scouts
        (86792, False, (86791,), ''),  # - Thinning Their Forces
        (86777, False, (86792,), ''),  # - Master Feardred
        (86797, False, (86777,), ''),  # - Return to Rageroar
        (86798, False, (86797,), ''),  # - Timbermaw Reinforcements
        (87346, False, (86798,), ''),  # - Chieftain Bloodmaw
        (86814, False, (87346,), ''),  # - Blackmaw Counter-Offensive
        (92069, True, (), ''),  # - Claws That Rend, Tusks that Gore
        (92066, True, (), ''),  # - The Twin Bears
        (92067, True, (), ''),  # - Feeding Time!
    ]),
    16611: ('the-ruins-of-lordaeron', [  # the-ruins-of-lordaeron
        (92421, True, (), 'H'),  # H Light’s Justice
        (95216, True, (451,), 'H'),  # H The New Plague
        (447, False, (), 'H'),  # H A Recipe for Death
        (450, False, (447,), 'H'),  # H A Recipe for Death
        (451, False, (450,), 'H'),  # H A Recipe for Death
        (92422, True, (99156,), 'H'),  # H The Wrath of Rath’mael
        (356, False, (), 'H'),  # H Rear Guard Patrol
        (99156, False, (356,), 'H'),  # H Rear Guard Patrol
        (92401, True, (), 'H'),  # H A Frightened Request
        (97288, True, (), 'H'),  # H Unending Torment
        (95189, True, (), 'A'),  # A Crest of Lordaeron
        (95250, True, (), 'A'),  # A Abominable Creatures
        (95195, True, (), 'A'),  # A Bloodied Insignia
        (92415, True, (), 'A'),  # A Remember That I Love You
        (95204, True, (), 'H'),  # H Crest of Lordaeron
    ]),
    16620: ('alcaz-island-prison', [  # alcaz-island-prison
        (1241, False, (), 'A'),  # A The Missing Diplomat
        (95194, False, (), 'A'),  # A Our Man in Theramore
        (95196, False, (95194,), 'A'),  # A Watch Yer Back
        (95198, False, (95196,), 'A'),  # A The Return of the King?
        (96381, True, (95198,), 'A'),  # A A Bit of Wet Work
        (96772, True, (), 'A'),  # A The Dragon’s Journal
        (95262, True, (95198,), 'A'),  # A The Secret Prison
        (95263, False, (95262,), 'A'),  # A Somber News
        (95283, False, (), 'H'),  # H The Missing Kor’kron
        (95284, False, (95283,), 'H'),  # H The Elite of the Elite
        (95285, False, (95284,), 'H'),  # H Right Place, Wrong Time
        (96332, True, (95285,), 'H'),  # H A Little Payback
        (96334, True, (95285,), 'H'),  # H Blood Red Bandanas
        (95309, True, (95285,), 'H'),  # H No Orc Left Behind
        (95454, True, (95309,), 'H'),  # H The Honor of the Kor’kron
        (96369, True, (95454,), 'H'),  # H Bad News for Folkar
        (95483, False, (96369,), 'H'),  # H Thrall Needs to Know
        (96335, True, (), ''),  # - The Man in the Iron Chains
        (96337, False, (96335,), ''),  # - More Valuable Than Gold
    ]),
    16667: ('shapers-terrace', [  # shapers-terrace
        (95790, True, (), 'A'),  # A Digestible Research
        (95925, True, (), 'A'),  # A Mapping the Way Forward
        (95924, True, (), 'A'),  # A Panic at the Digsite
        (95928, True, (), 'H'),  # H Crystalline Elements
        (97049, True, (), 'H'),  # H Essence of Seeping Slimes
        (95926, True, (), 'H'),  # H The Dark Crystal
    ]),
    16732: ('excavation-site-wetlands', [  # excavation-site-wetlands
        (95772, True, (), 'A'),  # A Songblade Search
        (95647, True, (), 'A'),  # A Lost in the Thicket Things
        (98815, True, (484,), 'A'),  # A Highland Hides
        (484, False, (), 'A'),  # A Young Crocolisk Skins
        (95646, True, (275,), 'A'),  # A Horrors in the Highland
        (276, False, (), 'A'),  # A Tramping Paws
        (277, False, (276,), 'A'),  # A Fire Taboo
        (275, False, (277,), 'A'),  # A Blisters on the Land
        (95810, True, (), 'A'),  # A Lost Relic Carry
        (95697, True, (), 'H'),  # H Changing Tastes
        (95682, True, (95663,), 'H'),  # H Open the Maw
        (95663, False, (), 'H'),  # H Dragonmaw Rumors
        (95664, True, (), 'H'),  # H Elder Knowledge
        (95795, True, (95772,), 'A'),  # A Fallen in the Fen
        (95737, False, (), 'A'),  # A Seeking Caitlin
        (95809, True, (95647,), 'A'),  # A Heartwoven
        (98824, False, (95810,), 'A'),  # A Prehistoric Prism
        (98823, False, (95664,), 'H'),  # H Earthen Echo
    ]),
    16842: ('kroldok-stronghold', [  # kroldok-stronghold
        (94984, True, (94907,), 'A'),  # A Tome of Twilight
        (94879, False, (), 'A'),  # A Scraps of Knowledge
        (94881, False, (94879,), 'A'),  # A Curious Trinkets
        (94907, False, (94881,), 'A'),  # A A Small Favor
        (94886, False, (94879,), 'A'),  # A The Western Front
        (94889, False, (94886,), 'A'),  # A Carving a Path
        (94888, False, (94889,), 'A'),  # A No Soldier Left Behind
        (94890, False, (94888,), 'A'),  # A Bring Me His Head
        (94982, True, (94891,), 'A'),  # A Eye of Mugg
        (94891, False, (94890,), 'A'),  # A News to Farholde
        (94980, True, (), 'A'),  # A Krol’dok Moulding
        (94981, False, (94980,), 'A'),  # A Key Ingredients
        (94983, True, (94890,), 'A'),  # A Twilight Mementos
        (94997, False, (94983,), 'A'),  # A Lingering Essence
        (94998, False, (94997,), 'A'),  # A Curios of Curiosity
        (96771, True, (), 'A'),  # A Vengeance of the Highborne
        (93786, False, (), 'H'),  # H A Message in Blood
        (93787, False, (93786,), 'H'),  # H Food for the Taking
        (94483, False, (93787,), 'H'),  # H Show Them How It’s Done
        (94672, False, (94483,), 'H'),  # H Encroaching Twilight
        (94680, False, (94672,), 'H'),  # H Twilight Missives
        (94727, False, (94680,), 'H'),  # H Digging for Answers
        (95417, False, (94727,), 'H'),  # H The Purple Ones
        (95602, False, (95417,), 'H'),  # H Sickening Lights
        (95427, False, (95602,), 'H'),  # H Twilight No More!
        (95420, False, (95427,), 'H'),  # H Land of Giants
        (95425, False, (95420,), 'H'),  # H Unworthy Champion
        (95424, False, (95425,), 'H'),  # H Might Makes Right
        (95428, False, (95424,), 'H'),  # H Clugfist’s Decree
        (94744, False, (95428,), 'H'),  # H The Wayward Warrior
        (94748, False, (94744,), 'H'),  # H Break Their Chains
        (94768, False, (94748,), 'H'),  # H Bring Me His Head
        (94975, True, (94768,), 'H'),  # H A Token of Vengeance
        (94968, True, (95278,), 'H'),  # H Eye of Mugg
        (95278, False, (94768,), 'H'),  # H It Is Time, Brother…
        (94973, True, (), 'H'),  # H Krol’dok Moulding
        (94974, False, (94973,), 'H'),  # H Key Ingredients
        (94972, True, (95278,), 'H'),  # H Tome of Twilight
    ]),
    16919: ('hall-of-thanes', [  # hall-of-thanes
        (96403, True, (), 'A'),  # A Important Heirlooms
        (96394, True, (), 'A'),  # A The Restless Dead
        (96393, True, (96390,), 'A'),  # A Old Ironforge Incursion
        (96390, False, (), 'A'),  # A Nip ‘Em in the Bud
        (96395, True, (), 'A'),  # A An Ancient Grudge
        (98423, True, (), 'A'),  # A The Treaty of Understanding
    ]),
    # Quêtes propres à Forever dans des donjons de Classic (liste de ForeverDungeons 0.24.1, licence MIT ; vérifiées sur les
    # infobulles de Wowhead Forever et forever.warcraftdb.com, 20/12/2026) : ajoutées aux quêtes QuestieDB du donjon
    1581: ('deadmines', [(92752, False, (), 'A'), (92753, True, (92752,), 'A')]),
    2100: ('maraudon', [(93594, False, (), ''), (93404, True, (93594,), ''), (96776, True, (), 'H')]),
    722: ('razorfen-downs', [(93601, False, (93404,), ''), (93604, True, (93601,), ''), (96773, True, (), 'A'), (97196, True, (), 'H')]),
    796: ('scarlet-monastery', [(96800, True, (), 'A')]),
    2057: ('scholomance', [(97168, False, (), 'A'), (97169, True, (97168,), 'A')]),
    1176: ('zulfarrak', [(96775, True, (), 'H'), (96770, True, (), 'A')]),
    # Relecture du 20/12/2026 (fiches forever.warcraftdb.com et Wowhead Forever : objectif, donneur, suite « Series ») :
    1584: ('blackrock-depths', [(97197, True, (), 'H')]),  # Fragment of the Firelands (Alaana Stormwalker, Mulgore)
    2159: ('onyxias-lair', [(7495, True, (), 'A'), (7490, True, (), 'H')]),  # tête d'Onyxia (objets 18423, 18422)
    16597: ('hyjal-summit', [(93314, True, (), ''), (99600, True, (93314,), ''), (99602, True, (99600,), '')]),
    16871: ('barrow-deeps', [(96265, True, (), ''), (96266, False, (96265,), ''), (97267, True, (), '')]),
    # Relecture avant suppression de l'ancien journal des donjons (20/12/2026) : quêtes faites dans le donjon que la page
    # n'avait pas (fiches forever.warcraftdb.com : objectif, donneur ; classe d'après la catégorie « zone » de la fiche).
    # 97252 et 97273 (profondeurs des Saisons) n'ont pas de fiche : pas ajoutées.
    1584.1: ('blackrock-depths', [(82062, True, (), ''), (81790, True, (), 'A')]),  # Ever After ; paladin, ses composants
    2100.1: ('maraudon', [(81790, True, (), 'A')]),
    16554.1: ('blackmaw-hold', [(99187, True, (), 'H')]),  # paladin : le reliquaire de Tyr
    2017: ('stratholme', [(84330, True, (), '')]),  # paladin : pierre runique de Maleki
    796.1: ('scarlet-monastery', [(78699, True, (), ''), (79946, True, (), 'A'), (79963, True, (79946,), 'A'),
                                  (79970, False, (79963,), 'A')]),  # voleur : l'Œil de Bhossca ; paladin : Aeonas
    209.1: ('shadowfang-keep', [(78307, True, (), ''), (95140, True, (), 'H')]),  # voleur : cor de Xelthos ; paladin Horde
    1581.1: ('deadmines', [(95140, True, (), 'H')]),
    719: ('blackfathom-deeps', [(95140, True, (), 'H')]),
    1176.1: ('zulfarrak', [(82084, True, (), ''), (80411, True, (), '')]),  # mage : matériaux du grimoire ; voleur : talisman
    491: ('razorfen-kraul', [(96016, True, (), 'A'), (79442, True, (), 'H')]),  # chaman : l'Œil de la tempête
    16732.1: ('excavation-site-wetlands', [(95737, True, (), 'A')]),
}
# Fiche sans objectif (« Log » : quêtes de voleur lancées par un objet) : ce que dit la fiche, où on la prend
OBJ = {q: ("Quête de voleur, à prendre au point de dépôt de la forêt des Pins-Argentés.",
           "Rogue quest, picked up at the Dead Drop in Silverpine Forest.") for q in (78307, 78699)}
# Classe d'une quête de classe : la catégorie de sa fiche (« Paladin »…)
CLASSES = {'Warrior': 'WARRIOR', 'Paladin': 'PALADIN', 'Hunter': 'HUNTER', 'Rogue': 'ROGUE', 'Priest': 'PRIEST',
           'Shaman': 'SHAMAN', 'Mage': 'MAGE', 'Warlock': 'WARLOCK', 'Druid': 'DRUID'}

C = sys.argv[1]
os.makedirs(C, exist_ok=True)


def get(url, fn):
    p = os.path.join(C, fn)
    if os.path.exists(p):
        return json.load(open(p, encoding='utf-8'))
    req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
    for _ in range(3):
        try:
            s = urllib.request.urlopen(req, timeout=30).read().decode('utf-8')
            open(p, 'w', encoding='utf-8').write(s)
            time.sleep(0.3)
            return json.loads(s)
        except Exception as e:
            err = e
            time.sleep(2)
    print('lecture impossible :', url, err)
    return None


def text(s):
    s = re.sub(r'<br\s*/?>', ' ', s or '')
    s = re.sub(r'<[^>]+>', '', s)
    return re.sub(r'\s+', ' ', html.unescape(s)).strip()


def esc(x): return str(x).replace('\\', '').replace('|', '/').replace('"', "'").replace('\n', ' ')
def clean(x): return esc(x).replace(';', ',').replace('~', '-')


def frObjective(tip):
    # Infobulle : le titre et le niveau dans une première table, puis « <br />objectif<br /><br />… »
    m = re.search(r'</table><table><tr><td><br />(.*?)(?:<br /><br />|</td>)', tip or '', re.S)
    return text(m.group(1)) if m else ''


area = {}
for r in csv.DictReader(open(os.path.join(C, 'UiMapAssignment.csv'), encoding='utf-8')):
    if r['OrderIndex'] == '0' and int(r['AreaID']) > 0:
        area[int(r['UiMapID'])] = int(r['AreaID'])

Q = {}
for key, (guide, lst) in CHAINS.items():
    zid = int(key)  # (1584.1 : un second groupe pour le même donjon)
    for qid, inside, pre, gfac in lst:
        if qid in Q:  # (la même quête dans plusieurs donjons)
            if zid not in Q[qid]['zids']: Q[qid]['zids'].append(zid)
            Q[qid]['inside'] = Q[qid]['inside'] or inside
            continue
        d = get(f'https://forever.warcraftdb.com/api/data/node/quest/{qid}', f'q{qid}.json')
        fr = get(f'https://nether.wowhead.com/forever/fr/tooltip/quest/{qid}', f'wh_fr_{qid}.json') or {}
        dd = d['data']
        Q[qid] = dict(zid=zid, zids=[zid], guide=guide, inside=inside, pre=list(pre), gfac=gfac, d=dd, starts=(d.get('extra', {}).get('quest_map', {}) or {}).get('starts') or [],
                      floors=(d.get('extra', {}).get('quest_map', {}) or {}).get('floors') or [], fr=fr)

# Quêtes données comme source d'objets d'un donjon (q:zone:quête) : elles ont leur ligne même faites dehors
items = open('FORGEVER/ItemsData.lua', encoding='utf-8').read()
rewardQ = {(int(z), int(q)) for z, q in re.findall(r'q:(\d+):(\d+)', items)}

children = {}
for qid, q in Q.items():
    for p in q['pre']:
        children.setdefault(p, []).append(qid)


def chainOf(qid):
    up, seen = [], {qid}

    def climb(i):  # toutes les étapes d'avant, les plus anciennes d'abord
        for p in Q[i]['pre']:
            if p in Q and p not in seen:
                seen.add(p); climb(p); up.append(p)
    climb(qid)
    down, cur = [], qid
    while len(down) < 12:
        ch = [c for c in children.get(cur, []) if c not in seen]
        if len(ch) != 1: break  # la suite se divise : on s'arrête là
        cur = ch[0]; down.append(cur); seen.add(cur)
    full = up + [qid] + down
    return full if len(full) > 1 else []


def side(q):
    s = q['d'].get('side')
    return 'A' if s == 'Alliance' else ('H' if s == 'Horde' else q['gfac'])


def frName(i): return Q[i]['fr'].get('name') or Q[i]['d']['name']


npcFR = {}
out, report = {}, []
for qid, q in Q.items():
    for zid in q['zids']:
        if not (q['inside'] or (zid, qid) in rewardQ):
            continue
        d = q['d']
        m = re.search(r'data-tooltip="(\w+):(\d+)">([^<]*)<', d.get('starts') or '')
        npc, npcEN = (int(m.group(2)), html.unescape(m.group(3))) if m and m.group(1) == 'npc' else ('', '')
        npcName = ''
        if npc:
            t = get(f'https://nether.wowhead.com/forever/fr/tooltip/npc/{npc}', f'wh_fr_npc_{npc}.json') or {}
            npcName = t.get('name') or npcEN
        npcZone = ''
        if q['starts']:
            npcZone = area.get(q['starts'][0].get('ui_map_id'), '')
            # Donneur dans le donjon : sa carte est celle du donjon (pas dans la table des zones)
            if not npcZone and q['floors'] and q['floors'][0].get('name') == d.get('zone'):
                npcZone = zid
        nameEN, objEN = d['name'], text(d.get('log_description'))
        name, obj = frName(qid), frObjective(q['fr'].get('tooltip')) or objEN
        if qid in OBJ: obj, objEN = OBJ[qid]
        ch = chainOf(qid)
        chain = ';'.join(f'{c}~{clean(frName(c))}' for c in ch)
        chainEN = ';'.join(f"{c}~{clean(Q[c]['d']['name'])}" for c in ch)
        rec = '|'.join(esc(x) for x in (qid, d.get('level') or '', d.get('min_level') or '', side(q), npc, npcName, npcZone,
                                        ','.join(map(str, q['pre'])), name, obj[:220])) + '|' + chain
        rec += '|' + '|'.join(esc(x) for x in (nameEN, objEN[:220], npcEN)) + '|' + chainEN
        cls = CLASSES.get(d.get('zone') or '')
        if cls: rec += '|' + cls  # (quête de classe : montrée à cette classe seulement)
        out.setdefault(zid, []).append((d.get('level') or 0, qid, rec))
        report.append(f"{zid} {qid} {side(q) or '-'} n{d.get('level')}/{d.get('min_level')} zone={d.get('zone')!r} pnj={npcName or '-'} ({npcZone}) {name}")

lines = ['local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)', '',
         '-- Quêtes des 9 donjons propres à WoW Forever (absents de QuestieDB) et quêtes propres à Forever dans des donjons de',
         '-- Classic (ajoutées à celles de QuestieDB), même format que InstQuestsData.lua.',
         '-- Sources : guides « … Quests » de Warcraft Tavern (liste des quêtes et ordre des suites), forever.warcraftdb.com',
         "-- (niveau, camp, donneur, textes anglais), infobulles de Wowhead Forever (textes français).",
         '-- Généré par tools/gen_forever_dungeon_quests.py. Ne pas modifier à la main.',
         'local T = {']
total = 0
guides = {int(k): g for k, (g, _) in CHAINS.items()}
for zid in sorted(out):
    lines.append(f'  [{zid}] = {{  -- {guides[zid]}')
    for _, _, rec in sorted(out[zid]):
        lines.append(f'    "{rec}",'); total += 1
    lines.append('  },')
# Donjon déjà connu de QuestieDB (InstQuestsData.lua) : ces quêtes s'ajoutent aux siennes au lieu de les remplacer
lines += ['}', 'ns.INST_QUESTS = ns.INST_QUESTS or {}', 'for zid, list in pairs(T) do',
          '  local cur = ns.INST_QUESTS[zid]',
          '  if cur then for _, r in ipairs(list) do cur[#cur + 1] = r end else ns.INST_QUESTS[zid] = list end',
          'end']
open('FORGEVER_Quetes/InstQuestsForever.lua', 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
print('\n'.join(sorted(report)))
print(len(out), 'donjons,', total, 'quêtes')
