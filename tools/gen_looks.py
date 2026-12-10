#!/usr/bin/env python3
"""Génère FORGEVER/LooksData.lua : les « ensembles » d'apparence de WoW Forever qui n'ont pas de numéro
d'ensemble officiel (ItemSet), pour la page Transmogrification.

Un ensemble = des pièces visibles (tête, épaules, torse, poignets, mains, taille, jambes, pieds) du même type
d'armure dont le nom anglais a la même racine : « Wicked Leather Armor / Boots / Gloves… » (en français « Armure
corrompue en cuir », « Bottes corrompues en cuir »…), « Abjurer's Robe / Boots… ». Au moins 3 emplacements, sans
compter les objets des prochaines mises à jour (date 9999-12-31 de la base).
Pas d'ensemble avec les pièces JcJ : sur Forever, elles sont toutes « Premier », dans des sets officiels un par camp
(skill-capped.com, « Every major PvP piece starts with the word Premier ») ; les anciennes pièces à grade de Classic
(« Warlord's Chain Chestpiece »…) ne sont plus vendues.

Écrit aussi :
- ns.SET_FACTION : camp des sets JcJ, lu dans le nom du set du jeu (table ItemSet de Forever : 361 « Champion's
  Pursuit » = Horde, 362 « Lieutenant Commander's Pursuit » = Alliance ; les pièces bleues « Premier Chain… » n'ont
  pas de grade dans leur nom) ;
- ns.NOT_PVP : objets à enchantement aléatoire que la base WoWSims marque JcJ alors que ce sont des objets verts
  trouvés dans le monde (« Champion's Armor of the Bear »…).

Sources :
- objets : base de l'addon (ItemsData.lua, fichiers du jeu via WoWSims Forever : seulement les objets de Forever) ;
- objets à enchantement aléatoire (« randomSuffixOptions ») : base WoWSims Forever (db.json) ;
- nom et camp des sets JcJ : table ItemSet du client Forever (wago.tools, build 1.60.1.71309, en anglais) ;
- noms français : table ItemSparse du client Forever (wago.tools, produit « wowf », build 1.60.1.71309), à défaut
  l'API d'infobulles de Wowhead Forever en français (nether.wowhead.com/forever/fr/tooltip/item/<id>), gardée dans
  tools/looks/names_fr.json pour ne pas la relire.

Objets gris, blancs et verts de bas niveau (demandé le 10/12/2026 : « vérifier que même les sets de qualité plus basse
apparaissent ») : la base WoWSims ne garde que l'équipement utile, ils n'y sont pas. Ils viennent des fichiers du client :
- ItemModifiedAppearance (wago.tools, build 1.60.1.71309) dit si l'apparence se collecte, et comment
  (Enum.TransmogSource : 2 quête, 3 vendeur, 4 butin dans le monde, 8 métier ; 5 « caché tant que pas collecté », 6 et 9
  « ne se collecte pas » : laissés de côté) ;
- sans preuve qu'on peut l'obtenir, pas d'objet : QuestieDB Forever (GPL-3 : vendeurs, quêtes, objet connu) ou une
  recette de métier de Forever (RecipesData.lua).
Écrits dans ns.LOOK_ITEMS (objets) et ns.LOOK_NPC (vendeurs).

Usage : python tools/gen_looks.py <ItemSparse_fr.csv> <db.json WoWSims> <ItemSet_en.csv> <ItemSparse_en.csv> <Item.csv>
        <ItemModifiedAppearance.csv> <dossier QuestieDB> [--list]
"""
import collections, csv, json, os, re, sys, time, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ITEMS = os.path.join(ROOT, "FORGEVER", "ItemsData.lua")
OUT = os.path.join(ROOT, "FORGEVER", "LooksData.lua")
CACHE = os.path.join(ROOT, "tools", "looks", "names_fr.json")

LOCS = ["INVTYPE_HEAD", "INVTYPE_NECK", "INVTYPE_SHOULDER", "INVTYPE_CLOAK", "INVTYPE_CHEST", "INVTYPE_WRIST",
        "INVTYPE_HAND", "INVTYPE_WAIST", "INVTYPE_LEGS", "INVTYPE_FEET"]
VISIBLE = {"INVTYPE_HEAD", "INVTYPE_SHOULDER", "INVTYPE_CHEST", "INVTYPE_WRIST", "INVTYPE_HAND", "INVTYPE_WAIST",
           "INVTYPE_LEGS", "INVTYPE_FEET"}
# Mot de partie du corps resté devant le nom de la pièce (« Shoulder Pads », « Leg Guards »)
BODY = {"Shoulder", "Leg", "Arm", "Wrist", "Chest", "Head", "Hand", "Foot", "Waist"}
# Grade JcJ en tête du nom d'un set du jeu → camp (1 Alliance, 2 Horde), comme ns._PvPFaction (Items.lua)
PVP_TITLE_FAC = {
    "Private": 1, "Corporal": 1, "Knight": 1, "Knight-Lieutenant": 1, "Knight-Captain": 1, "Knight-Champion": 1,
    "Lieutenant Commander": 1, "Commander": 1, "Marshal": 1, "Field Marshal": 1, "Grand Marshal": 1,
    "Scout": 2, "Grunt": 2, "Sergeant Major": 1, "Senior Sergeant": 2, "First Sergeant": 2, "Stone Guard": 2,
    "Blood Guard": 2, "Legionnaire": 2, "Centurion": 2, "Champion": 2, "Lieutenant General": 2, "General": 2,
    "Warlord": 2, "High Warlord": 2,
}
LATER = "9999-12-31"  # objets des prochaines mises à jour (gen_items.py)
# Emplacements du client (InventoryType) → celui de l'addon
INV = {"1": "INVTYPE_HEAD", "3": "INVTYPE_SHOULDER", "5": "INVTYPE_CHEST", "20": "INVTYPE_CHEST", "9": "INVTYPE_WRIST",
       "10": "INVTYPE_HAND", "6": "INVTYPE_WAIST", "7": "INVTYPE_LEGS", "8": "INVTYPE_FEET"}
# Objets d'essai de Blizzard, jamais donnés en jeu
JUNK = re.compile(r"\b(Test|TEST|DNT|Monster|Deprecated|Unused|UNUSED|OLD|Epic|Durability)\b|^\d+ |\b[A-Z]\d\d\b")
ALLIANCE, HORDE = 1 + 4 + 8 + 64, 2 + 16 + 32 + 128


def read_items():
    src = open(ITEMS, encoding="utf-8").read()
    db = src.split("ns.ITEMS_DB = {", 1)[1].split("\n}\n", 1)[0]
    names = src.split("ns.ITEMS_NAME = {", 1)[1].split("\n}\n", 1)[0]
    DB = {int(k): v for k, v in re.findall(r'\[(\d+)\] = "([^"]*)"', db)}
    NAMES = {int(k): v.replace('\\"', '"') for k, v in re.findall(r'\[(\d+)\] = "((?:[^"\\]|\\.)*)"', names)}
    out = []
    for i, raw in DB.items():
        f = raw.split("|")
        if not f[0] or int(f[0]) > len(LOCS): continue
        loc = LOCS[int(f[0]) - 1]
        if loc not in VISIBLE or f[1] != "4" or f[2] not in ("1", "2", "3", "4"): continue
        out.append(dict(id=i, loc=loc, sub=int(f[2]), ilvl=int(f[4] or 0), fac=int(f[7] or 0),
                        set=int(f[11] or 0), date=f[13], src=f[14] if len(f) > 14 else "", name=NAMES.get(i, "")))
    return out


def group_key(n):
    """Racine du nom anglais : (genre, racine) ; None si le nom ne suit pas « <racine> <pièce> »."""
    if not n: return None
    if " of " in n:
        return ("of", "of " + n.split(" of ", 1)[1])
    w = n.split()
    if len(w) < 2: return None
    w = w[:-1]
    if len(w) > 1 and w[-1] in BODY: w = w[:-1]
    return ("name", " ".join(w))


# Terminaisons d'accord ramenées à une même clé (« ombreuse / ombreux », « impériale / impériaux »,
# « arachnéenne / arachnéen », « éternelle / éternel », « pareille / pareil ») pour reconnaître le même mot d'une
# pièce à l'autre
SUFFIX = [("euses", "eux"), ("euse", "eux"), ("éennes", "éen"), ("éenne", "éen"), ("éens", "éen"), ("iennes", "ien"),
          ("ienne", "ien"), ("iens", "ien"), ("elles", "el"), ("elle", "el"), ("els", "el"), ("eilles", "eil"),
          ("eille", "eil"), ("eils", "eil"), ("ettes", "et"), ("ette", "et"), ("ets", "et"), ("onnes", "on"),
          ("onne", "on"), ("ons", "on"), ("ales", "al"), ("ale", "al"), ("aux", "al"), ("als", "al"), ("ères", "er"),
          ("ère", "er"), ("ers", "er"), ("ives", "if"), ("ive", "if"), ("ifs", "if"), ("antes", "ant"), ("ante", "ant"),
          ("ants", "ant"), ("ées", "é"), ("ée", "é"), ("és", "é"), ("es", ""), ("s", ""), ("e", "")]
# Au féminin seulement (pas de pièce au masculin) : forme masculine de l'adjectif qui suit « Ensemble »
MASC = [("euses", "eux"), ("euse", "eux"), ("éennes", "éen"), ("éenne", "éen"), ("iennes", "ien"), ("ienne", "ien"),
        ("elles", "el"), ("elle", "el"), ("eilles", "eil"), ("eille", "eil"), ("ettes", "et"), ("ette", "et"),
        ("onnes", "on"), ("onne", "on"), ("ères", "er"), ("ère", "er"), ("ives", "if"), ("ive", "if"), ("antes", "ant"),
        ("ante", "ant"), ("ées", "é"), ("ée", "é"), ("ales", "al"), ("ale", "al"), ("aux", "al")]
# Noms que les règles ci-dessus accordent mal
TITLE = {"Tattered Cloth": "Ensemble en étoffe rapiécée", "Dusky": "Ensemble mat", "Brigandine": "Ensemble de brigandine",
         "Darkspear": "Ensemble sombrelance", "Fire Hardened": "Ensemble en acier trempé", "Flimsy Chain": "Ensemble en anneaux fins"}
# Pièces du client au même début de nom qu'un ensemble de la base, mais d'une autre allure (« Shadow Hood » en tissu)
APART = {("Shadow", 1)}
# Pièces au nom masculin singulier : « Casque de la ronceraie » → « Ensemble de la ronceraie », accords compris
MASC_NOUN = ["casque", "heaume", "plastron", "pantalon", "gilet", "ceinturon", "mantelet", "diadème", "bandeau", "turban",
             "haubert", "camail", "corselet", "kilt", "habit", "chaperon", "masque", "cerclet", "chapeau", "capuchon",
             "drapé", "amict", "pourpoint", "justaucorps", "surcot", "baudrier", "bonnet", "cordon", "tablier", "pagne",
             "manteau", "bassinet", "harnais", "sarong", "cafetan"]
PREP = {"de", "du", "des", "en", "d'", "à", "sans"}
ARTICLE = {"la", "le", "l'", "les"}


def norm(n):
    return (n or "").replace("’", "'").strip()


def stem(w):
    w = w.lower().strip(",")
    if "-" in w: return "-".join(stem(x) for x in w.split("-"))  # « toute-puissante » / « tout-puissant »
    if w in PREP or w in ARTICLE: return w
    if len(w) <= 4: return w[:-1] if len(w) == 4 and w.endswith("s") else w  # mots courts : « durs » / « dur »
    for suf, rep in SUFFIX:
        if w.endswith(suf) and len(w) >= len(suf) + 2: return w[: -len(suf)] + rep
    return w


def fr_title(names):
    """Nom français de l'ensemble, « Ensemble » + ce qui suit le nom de la pièce :
    1) d'une pièce au nom masculin singulier (« Pantalon impérial en cuir » → « Ensemble impérial en cuir »), si
       chacun de ses mots se retrouve dans la plupart des pièces ;
    2) sinon les mots de la plupart des pièces, l'adjectif qui suit « Ensemble » au masculin singulier
       (« Armure corrompue en cuir », « Bottes corrompues en cuir » → « Ensemble corrompu en cuir ») et le reste
       sous sa forme la plus fréquente (« en écailles dorées »)."""
    names = [norm(n) for n in names if n]
    if not names: return None
    toks = [n.split() for n in names]
    keysets = [set(stem(w) for w in t[1:]) for t in toks]
    def most(k): return sum(k in ks for ks in keysets) * 2 > len(keysets)
    for noun in MASC_NOUN:
        for t in toks:
            if t[0].lower() != noun or len(t) < 2: continue
            rest = t[1:]
            words = [w for w in rest if w.lower() not in PREP and w.lower() not in ARTICLE]
            if words and all(most(stem(w)) for w in words):
                return "Ensemble " + " ".join(rest)
    common = {k for ks in keysets for k in ks if most(k)}
    # Ordre : le nom le plus court qui a tous ces mots (« Grandes épaulières » n'a pas « grandiose »)
    full = [t for t, ks in zip(toks, keysets) if common <= ks]
    ref = min(full or toks, key=len)
    seq = [w for w in ref[1:] if stem(w) in common]
    # Prépositions orphelines (« de en tisse-effroi ») ou en fin de nom : retirées ; « de la … » gardé
    clean = []
    for k, w in enumerate(seq):
        nxt = seq[k + 1] if k + 1 < len(seq) else None
        if w.lower() in PREP and (nxt is None or nxt.lower() in PREP): continue
        clean.append(w)
    while clean and (clean[-1].lower() in PREP or clean[-1].lower() in ARTICLE): clean.pop()
    if clean and clean[0].lower() in ARTICLE: clean.insert(0, "de")
    if not clean: return None
    out, after = [], False
    for w in clean:
        lw = w.lower()
        if lw in PREP or lw in ARTICLE:
            after = True
            out.append(w)
            continue
        k = stem(w)
        forms = collections.Counter(v for t in toks for v in t[1:] if stem(v) == k)
        if after:  # complément (« en écailles dorées ») : la forme la plus fréquente
            out.append(max(forms, key=lambda v: (forms[v], -len(v))))
            continue
        low = {v.lower(): v for v in forms}
        # masculin singulier : la forme sans accord, ou le masculin pluriel sans son « s » (« corrompus » → « corrompu »)
        if k in low: out.append(low[k]); continue
        if k + "s" in low: out.append(low[k + "s"][:-1]); continue
        w = min(forms, key=len)
        for suf, rep in MASC:
            if w.endswith(suf) and len(w) > len(suf) + 2:
                w = w[: -len(suf)] + rep
                break
        out.append(w)
    return "Ensemble " + " ".join(out)


def fetch_fr(ids, cache):
    todo = [i for i in ids if str(i) not in cache]
    for n, i in enumerate(todo):
        url = "https://nether.wowhead.com/forever/fr/tooltip/item/%d" % i
        req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (addon data generator)"})
        try:
            with urllib.request.urlopen(req, timeout=20) as r:
                d = json.loads(r.read().decode("utf-8"))
            cache[str(i)] = d.get("name") or ""
        except Exception as e:  # objet inconnu de Wowhead : pas de nom
            print("  wowhead", i, e, file=sys.stderr)
            cache[str(i)] = ""
        if n % 50 == 49:
            print("  noms français lus sur Wowhead :", n + 1, "/", len(todo), file=sys.stderr)
            json.dump(cache, open(CACHE, "w", encoding="utf-8"), ensure_ascii=False, sort_keys=True, indent=0)
        time.sleep(0.25)
    return cache


def lua_rows(path):
    """Lignes « [id] = {…} » d'une base de QuestieDB, découpées au premier niveau."""
    out = {}
    for line in open(path, encoding="utf-8"):
        m = re.match(r"\[(\d+)\] = \{(.*)\},?\s*$", line)
        if not m: continue
        s, f, deep, cur, quote, i = m.group(2), [], 0, "", None, 0
        while i < len(s):
            c = s[i]
            if quote:
                cur += c
                if c == "\\": i += 1; cur += s[i]
                elif c == quote: quote = None
            elif c in "\"'": quote = c; cur += c
            elif c == "," and deep == 0: f.append(cur); cur = ""
            else:
                deep += (c == "{") - (c == "}")
                cur += c
            i += 1
        f.append(cur)
        out[int(m.group(1))] = [None if x == "nil" else x for x in f]
    return out


def unquote(s):
    return re.sub(r"\\(.)", r"\1", s[1:-1]) if s else ""


def read_client(sparse_en, item_csv, modified, questie, in_db):
    """Objets du client absents de la base : qualité grise, blanche ou verte, apparence collectable, obtention connue."""
    I = {r["ID"]: r for r in csv.DictReader(open(item_csv, encoding="utf-8"))}
    how = {int(r["ItemID"]): r["TransmogSourceTypeEnum"] for r in csv.DictReader(open(modified, encoding="utf-8"))
           if r["ItemAppearanceModifierID"] == "0"}
    base = os.path.join(questie, "data", "Forever")
    QI, QN, QQ = (lua_rows(os.path.join(base, n)) for n in ("foreverItemDB.lua", "foreverNpcDB.lua", "foreverQuestDB.lua"))
    recipe, prof = {}, None
    for line in open(os.path.join(ROOT, "FORGEVER", "RecipesData.lua"), encoding="utf-8"):
        m = re.match(r"\s*\[(\d+)\] = \{", line)
        if m: prof = m.group(1)
        m = re.match(r'\s*"(\d+)\|[^|]*\|(\d+)\|', line)
        if m: recipe.setdefault(int(m.group(2)), "c:%s:%s" % (prof, m.group(1)))
    def ids(s): return [int(x) for x in re.findall(r"\d+", s or "")]
    def at(row, i): return row[i] if row and len(row) > i else None
    out = []
    for r in csv.DictReader(open(sparse_en, encoding="utf-8")):
        i, it = int(r["ID"]), I.get(r["ID"])
        if i in in_db or not it or it["ClassID"] != "4" or it["SubclassID"] not in ("1", "2", "3", "4"): continue
        if r["InventoryType"] not in INV or r["OverallQualityID"] not in ("0", "1", "2"): continue
        if not r["Display_lang"] or JUNK.search(r["Display_lang"]): continue
        q, kind, fac, srcs = QI.get(i), how.get(i), 0, None
        if kind == "8" and i in recipe: srcs = [recipe[i]] * 2
        elif kind == "3" and at(q, 13):
            sells = [n for n in ids(q[13]) if n in QN and at(QN[n], 6)]
            srcs = {"v": sells} if sells else None
        elif kind == "2" and at(q, 5):
            side = [None, None]
            for n in ids(q[5]):
                mask = int(at(QQ.get(n), 5) or 0)
                z = int(at(QQ.get(n), 16) or 0)
                s = "q:%d:%d" % (max(z, 0), n)
                if mask == 0 or mask & ALLIANCE: side[0] = side[0] or s
                if mask == 0 or mask & HORDE: side[1] = side[1] or s
            if side[0] or side[1]:
                fac = 0 if side[0] and side[1] else (1 if side[0] else 2)
                srcs = [side[0] or side[1], side[1] or side[0]]
        elif kind == "4" and q: srcs = ["w", "w"]
        if not srcs: continue
        out.append(dict(id=i, loc=INV[r["InventoryType"]], sub=int(it["SubclassID"]), ilvl=int(r["ItemLevel"] or 0), fac=fac,
                        set=int(r["ItemSet"] or 0), date="", src="", name=r["Display_lang"], q=int(r["OverallQualityID"]),
                        req=int(r["RequiredLevel"] or 0), srcs=srcs))
    return out, QN


def choose_vendors(its, QN, used):
    """Vendeur de chaque pièce, un par camp : celui qui vend le plus de pièces de l'ensemble (puis le plus petit niveau)."""
    sells = collections.Counter(n for it in its if isinstance(it.get("srcs"), dict) for n in it["srcs"]["v"])
    for it in its:
        if not isinstance(it.get("srcs"), dict): continue
        pick = []
        for camp in "AH":
            l = [n for n in it["srcs"]["v"] if camp in (QN[n][12] or "")]
            l.sort(key=lambda n: (-sells[n], int(QN[n][3] or 0), n))
            pick.append(l[0] if l else None)
        pick = [pick[0] or pick[1], pick[1] or pick[0]]
        if not pick[0]:
            it["srcs"] = None
            continue
        out = []
        for n in pick:
            zones = re.findall(r"\[(\d+)\]=", QN[n][6] or "")
            out.append("v:%s:%d" % (QN[n][8] if QN[n][8] not in (None, "0") else (zones[0] if zones else 0), n))
            used.add(n)
        it["srcs"] = out


def main():
    sparse_fr, wsdb, itemset = sys.argv[1], sys.argv[2], sys.argv[3]
    sparse_en, item_csv, modified, questie = sys.argv[4:8]
    FR = {int(r["ID"]): r["Display_lang"] for r in csv.DictReader(open(sparse_fr, encoding="utf-8"))}
    W = json.load(open(wsdb, encoding="utf-8"))["items"]
    random_ids = {i["id"] for i in W if i.get("randomSuffixOptions")}
    items = read_items()
    in_db = {it["id"] for it in items}
    # Verts à enchantement aléatoire dont la seule source est « pvp » : butin dans le monde (toute la base, pas que
    # les pièces visibles : l'addon s'en sert pour tous les objets)
    src = open(ITEMS, encoding="utf-8").read().split("ns.ITEMS_DB = {", 1)[1].split("\n}\n", 1)[0]
    all_db = {int(k) for k in re.findall(r'\[(\d+)\] = "', src)}
    not_pvp = sorted(i["id"] for i in W if i["id"] in all_db and i.get("randomSuffixOptions") and i.get("sources")
                     and all(next(iter(x)) == "pvp" for x in i["sources"]))
    client, QN = read_client(sparse_en, item_csv, modified, questie, all_db)
    print(len(client), "objets gris, blancs ou verts du client, collectables et obtenables, absents de la base")
    groups = collections.defaultdict(list)
    for it in items + client:
        if it["set"]: continue  # déjà dans un set officiel (ItemSet)
        if it["date"] == LATER: continue  # pas encore dans le jeu
        if it["src"].startswith("p") and it["id"] not in not_pvp: continue  # pièce JcJ : sets « Premier » officiels
        k = group_key(it["name"])
        if not k: continue
        if "srcs" in it and (k[1], it["sub"]) in APART: continue
        groups[(k[0], k[1], it["sub"])].append(it)
    # Camp des sets JcJ : grade en tête du nom du set du jeu (« Champion's Pursuit »), sets de la base faits de pièces JcJ
    pvp_sets = collections.defaultdict(list)
    for it in items:
        if it["set"]: pvp_sets[it["set"]].append(it["src"].startswith("p"))
    set_fac = {}
    for r in csv.DictReader(open(itemset, encoding="utf-8")):
        sid, name = int(r["ID"]), r["Name_lang"]
        if not (pvp_sets.get(sid) and all(pvp_sets[sid])): continue
        title = next((t for t in sorted(PVP_TITLE_FAC, key=len, reverse=True) if name.startswith(t + "'s ")), None)
        if title: set_fac[sid] = PVP_TITLE_FAC[title]
    looks, extra, used = [], {}, set()
    for (kind, key, sub), its in groups.items():
        # Même nom à plusieurs niveaux (réputation, JcJ) : une seule pièce, la plus haute
        best = {}
        for it in its:
            o = best.get(it["name"])
            if not o or it["ilvl"] > o["ilvl"]: best[it["name"]] = it
        its = list(best.values())
        slots = {it["loc"] for it in its}
        # Au moins 3 emplacements, et pas une suite de variantes d'une même pièce (« Black Slippers / Sandals »)
        if len(slots) < 3 or len(its) > len(slots) * 1.5: continue
        choose_vendors(its, QN, used)
        its = [it for it in its if it.get("srcs", 1)]
        if len({it["loc"] for it in its}) < 3: continue
        extra.update({it["id"]: it for it in its if "srcs" in it})
        looks.append((kind, key, sub, sorted(its, key=lambda x: (LOCS.index(x["loc"]), x["id"]))))
    # Noms français : client Forever, sinon Wowhead Forever
    os.makedirs(os.path.dirname(CACHE), exist_ok=True)
    cache = json.load(open(CACHE, encoding="utf-8")) if os.path.exists(CACHE) else {}
    need = [it["id"] for _, _, _, its in looks for it in its if not FR.get(it["id"])]
    cache = fetch_fr(sorted(set(need)), cache)
    json.dump(cache, open(CACHE, "w", encoding="utf-8"), ensure_ascii=False, sort_keys=True, indent=0)
    rows, bad = [], []
    for kind, key, sub, its in sorted(looks, key=lambda x: (x[2], x[1])):
        def fr(i): return FR.get(i) or cache.get(str(i)) or ""
        en = key.split(":")[-1]
        en = ("Set " + en) if en.startswith("of ") else (en + " set")
        frn = [fr(it["id"]) for it in its]
        # Noms pas traduits dans le client (« [Vestments of the Atal'ai Prophet] ») : le jeu les montre en anglais,
        # l'ensemble garde donc son nom anglais
        title = en if frn and all(n.startswith("[") for n in frn) else fr_title([n for n in frn if not n.startswith("[")])
        title = TITLE.get(key, title)
        if not title:
            bad.append(key)
            continue
        rnd = 1 if all(it["id"] in random_ids for it in its) else 0
        ids = ",".join(str(it["id"]) for it in its)
        rows.append('  { k = "%s", fr = "%s", en = "%s", r = %d, i = { %s } },' % (
            (kind + ":" + key + ":" + str(sub)).replace('"', '\\"'), title.replace('"', '\\"'), en.replace('"', '\\"'), rnd, ids))
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("local ADDON, ns = ...\n\n")
        f.write("-- Ensembles d'apparence de WoW Forever sans numéro d'ensemble officiel (générés par tools/gen_looks.py ;\n")
        f.write("-- ne pas modifier à la main) : pièces visibles du même type d'armure dont le nom anglais a la même racine\n")
        f.write("-- (« Wicked Leather Armor / Boots… »), au moins 3 emplacements déjà dans le jeu ; pas de pièce JcJ.\n")
        f.write("-- Objets : base de l'addon (fichiers du jeu via WoWSims Forever). Noms français : client Forever (table\n")
        f.write("-- ItemSparse, wago.tools, build 1.60.1.71309), à défaut Wowhead Forever (API d'infobulles en français).\n")
        f.write("-- k : clé stable · fr / en : nom de l'ensemble · r = 1 : pièces à enchantement aléatoire (butin dans le monde)\n")
        f.write("ns.LOOKS = {\n" + "\n".join(rows) + "\n}\n\n")
        f.write("-- Pièces grises, blanches et vertes que la base d'objets n'a pas : fichiers du client (ItemSparse et\n")
        f.write("-- ItemModifiedAppearance, wago.tools, build 1.60.1.71309 : apparence collectable), vendeurs et quêtes de QuestieDB\n")
        f.write("-- Forever (GPL-3), recettes de RecipesData.lua. Champs : emplacement|type d'armure|niveau requis|niveau d'objet|\n")
        f.write("-- qualité|camp|source Alliance|source Horde (si elle est différente) ; « w » : butin dans le monde\n")
        f.write("ns.LOOK_ITEMS = {\n")
        for i, it in sorted(extra.items()):
            f.write('  [%d] = "%d|%d|%d|%d|%d|%d|%s|%s",\n' % (i, LOCS.index(it["loc"]) + 1, it["sub"], it["req"], it["ilvl"], it["q"],
                    it["fac"], it["srcs"][0], it["srcs"][1] if it["srcs"][1] != it["srcs"][0] else ""))
        f.write("}\n")
        f.write("-- Leurs vendeurs : nom français|nom anglais (QuestieDB Forever)\n")
        f.write("ns.LOOK_NPC = {\n")
        frn = {}
        for line in open(os.path.join(questie, "l10n", "Forever", "lookupNpcs", "frFR.lua"), encoding="utf-8"):
            m = re.match(r'\s*\[(\d+)\] = \{"((?:[^"\\]|\\.)*)"', line)
            if m: frn[int(m.group(1))] = re.sub(r"\\(.)", r"\1", m.group(2))
        for n in sorted(used):
            en = unquote(QN[n][0])
            f.write('  [%d] = "%s|%s",\n' % (n, frn.get(n, en).replace('"', '\\"'), en.replace('"', '\\"')))
        f.write("}\n\n")
        f.write("-- Camp des sets JcJ (1 Alliance, 2 Horde) : grade en tête du nom du set dans le jeu (table ItemSet de Forever,\n")
        f.write("-- wago.tools, build 1.60.1.71309). Sur Forever chaque camp a son set « Premier » (intendants de Hurlevent et\n")
        f.write("-- d'Orgrimmar) ; les pièces bleues n'ont pas de grade dans leur nom (« Premier Chain Breastplate »).\n")
        f.write("ns.SET_FACTION = { " + ", ".join("[%d] = %d" % (k, v) for k, v in sorted(set_fac.items())) + " }\n\n")
        f.write("-- Objets à enchantement aléatoire que la base WoWSims marque JcJ : objets verts trouvés dans le monde\n")
        f.write("-- (« Champion's Armor of the Bear »…), sans grade ni camp\n")
        f.write("ns.NOT_PVP = { " + ", ".join("[%d] = true" % i for i in not_pvp) + " }\n")
    print(len(extra), "pièces et", len(used), "vendeurs ajoutés")
    print(len(rows), "ensembles écrits dans", os.path.relpath(OUT, ROOT), "; sans nom français :", bad)
    print(len(set_fac), "sets JcJ avec un camp ;", len(not_pvp), "objets verts pas JcJ :", not_pvp)
    if "--list" in sys.argv:
        for r in rows: print(r[:150])


if __name__ == "__main__":
    main()
