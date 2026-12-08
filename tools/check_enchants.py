#!/usr/bin/env python3
"""Relie chaque enchantement des fichiers du jeu à sa recette WoW Forever et repère ceux qui n'existent pas sur les
serveurs. Met à jour deux listes de WowForeverOptimizer/Enchants.lua :
  - RECIPE_BY_NAME : enchantement → recette, quand seul le nom les relie (numéros de sort différents) ;
  - NOT_IN_GAME : enchantements jamais conseillés.

Les fichiers du jeu (base de WoWSims Forever, ns.ENCHANTS_DB de ItemsData.lua) donnent souvent un enchantement sous
un numéro de sort ou d'objet (parchemin) qui n'est pas celui de sa recette : « Gants - Force supérieure » y porte le
sort 23793, nommé « Force » en jeu, alors que sa recette est le sort 1248640. On les relie par le nom anglais exact
de la recette (Wowhead Forever, https://nether.wowhead.com/forever/tooltip/spell/<sort>), à condition que les valeurs
de l'enchantement figurent dans la description de la recette, et que la recette ne soit pas déjà celle d'un autre
enchantement relié par son numéro.

Un enchantement est absent des serveurs quand :
  - son objet (parchemin, formule, arcanum…) est marqué « PTR Only » ou absent sur Wowhead Forever
    (https://nether.wowhead.com/forever/tooltip/item/<objet>) ;
  - et qu'aucune recette des données Forever (RecipesData.lua, What's Training?) ne le donne avec une source
    (maître, vendeur, butin, quête…) ou apprise d'office.
Les enchantements de Season of Discovery retirés (Démantèlement, Loi de la nature…) et les recettes Forever sans
aucune source (Bouclier - Score de critique…) sont dans ce cas.

Usage : python3 tools/check_enchants.py [dossier de cache]
  Relancer après une mise à jour du jeu (un enchantement qui arrive en jeu perd « PTR Only » sur Wowhead).
  Une requête toutes les 0,6 s ; les réponses sont gardées dans le dossier de cache s'il est donné.
"""
import datetime, json, os, re, sys, time, urllib.error, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = os.path.join(ROOT, "WowForeverOptimizer")
CACHE = sys.argv[1] if len(sys.argv) > 1 else None
UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131 Safari/537.36"
SKILLS = ("333", "165", "164", "202", "197")   # métiers dont Enchants.lua lit les recettes (PROF_FR)

items_lua = open(os.path.join(ADDON, "ItemsData.lua"), encoding="utf-8").read()
rows = [r.split("|") for r in re.findall(r'^  "([^"]*)",$', items_lua[items_lua.index("ns.ENCHANTS_DB"):], re.M)]

# Recettes Forever : sort|compétence|objet créé|livre|sources|coût|niveau|rang|lié|camp|réputation|faveur|vendeurs|quêtes|auto
recipes_lua = open(os.path.join(ADDON, "RecipesData.lua"), encoding="utf-8").read()
recipes = {}
for sk in SKILLS:
    i = recipes_lua.index(f"[{sk}] = {{")
    for r in re.findall(r'"(\d+\|[^"]*)"', recipes_lua[i:recipes_lua.index("\n  },", i)]):
        f = r.split("|") + [""] * 15
        f[15] = sk
        recipes[int(f[0])] = f
by_item = {}
for sp, f in recipes.items():
    for x in (f[2], f[3]):
        if x.isdigit(): by_item.setdefault(int(x), sp)

def fetch(kind, i):
    path = CACHE and os.path.join(CACHE, f"{'t' if kind == 'item' else 's'}_{i}.json")
    if path and os.path.exists(path) and os.path.getsize(path) > 0:
        return json.load(open(path, encoding="utf-8"))
    req = urllib.request.Request(f"https://nether.wowhead.com/forever/tooltip/{kind}/{i}", headers={"User-Agent": UA})
    try:
        raw = urllib.request.urlopen(req, timeout=20).read().decode("utf-8")
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", "replace")
    d = json.loads(raw)   # une réponse qui n'est pas du JSON arrête l'outil : rien n'est écrit
    if path:
        os.makedirs(CACHE, exist_ok=True)
        open(path, "w", encoding="utf-8").write(raw)
    time.sleep(0.6)
    return d

# Recettes apprises d'office en prenant Enchantement, sans source dans What's Training? : « basic » dans
# Crafter's Journal (tables du client Forever), comme « Bracelets - Vie mineure » et « Déviation mineure » en Classic
STARTER = {7418, 7428}

def has_source(sp):
    f = recipes.get(sp)
    return bool(f and (f[4] or f[14] or sp in STARTER))

# 1. Liens par numéro : sort de l'enchantement = sort de la recette, ou objet = objet créé / livre de la recette
link, claimed = {}, {}
for n, f in enumerate(rows):
    spell, item = int(f[1] or 0), int(f[2]) if f[2] else None
    sp = spell if spell in recipes else (item and by_item.get(item))
    if sp:
        link[n] = sp
        claimed.setdefault(sp, set()).add(f[0])

# 2. Liens par le nom : recettes d'enchantement pas encore reliées, nom anglais lu sur Wowhead Forever (les autres
#    métiers donnent des objets, reliés par leur numéro)
names = {}
wanted = {f[7] for n, f in enumerate(rows) if n not in link}
for sp in sorted(recipes):
    if sp in claimed or recipes[sp][15] != "333": continue
    d = fetch("spell", sp)
    if d.get("name") in wanted: names.setdefault(d["name"], []).append((sp, d))
by_name, report_name, refused = {}, [], {}
for n, f in enumerate(rows):
    if n in link or not f[2]: continue
    for sp, d in names.get(f[7], []):
        text = re.sub(r"<[^>]*>", " ", d.get("tooltip", ""))
        vals = [v[:-2] if v.endswith(".0") else v for v in re.findall(r"=([\d.]+)", f[6])]
        if any(not re.search(r"\b" + re.escape(v) + r"\b", text) for v in vals):
            report_name.append(f"  ? {f[2]} {f[7]} : valeurs {f[6]} absentes de la recette {sp}, lien refusé")
            refused[n] = sp
            continue
        link[n] = sp
        by_name[int(f[2])] = sp
        report_name.append(f"  {f[2]} {f[7]} → recette {sp}{'' if has_source(sp) else ' (sans source)'}")
        break

# 3. Absents des serveurs : objet « PTR Only » ou inconnu, et pas de recette avec une source
out, report = [], []
for n, f in enumerate(rows):
    if not f[2]: continue
    item = int(f[2])
    if n in link and has_source(link[n]): continue
    d = fetch("item", item)
    if "error" in d or "PTR Only" in d.get("tooltip", ""):
        out.append(item)
        why = (f" (recette {link[n]} sans source)" if n in link
               else f" (recette {refused[n]} du même nom, " + ("sans source)" if not has_source(refused[n]) else "AVEC une source : à vérifier)")
               if n in refused else " (aucune recette Forever)")
        report.append(f"  {item} {f[7]}{why}")

def lua_set(name, comment, entries, per_line):
    lines = [f"-- Généré par tools/check_enchants.py (Wowhead Forever, {datetime.date.today().isoformat()}), ne pas modifier à la main."]
    lines += comment + [f"local {name} = {{"]
    for i in range(0, len(entries), per_line):
        lines.append("  " + " ".join(entries[i:i + per_line]))
    lines.append("}")
    return "\n".join(lines) + "\n"

p = os.path.join(ADDON, "Enchants.lua")
src = open(p, encoding="utf-8").read()
blocks = {
    "NOT_IN_GAME": lua_set("NOT_IN_GAME", [
        "-- Enchantements des fichiers du jeu absents des serveurs : objet « PTR Only » sur Wowhead Forever et aucune",
        "-- recette Forever avec une source. Jamais conseillés."],
        [f"[{x}] = true," for x in sorted(set(out))], 10),
    "RECIPE_BY_NAME": lua_set("RECIPE_BY_NAME", [
        "-- Objet de l'enchantement → sort de sa recette Forever, quand seul le nom anglais les relie (même nom sur",
        "-- Wowhead Forever, mêmes valeurs dans la description de la recette)."],
        [f"[{k}] = {v}," for k, v in sorted(by_name.items())], 6),
}
for key, block in blocks.items():
    start, end = f"-- DÉBUT {key}\n", f"-- FIN {key}\n"
    assert start in src and end in src, f"repères DÉBUT / FIN {key} introuvables dans Enchants.lua"
    a, b = src.index(start) + len(start), src.index(end)
    src = src[:a] + block + src[b:]
open(p, "w", encoding="utf-8", newline="\n").write(src)
print(f"{len(rows)} enchantements ; {len(by_name)} reliés à leur recette par le nom :")
for r in report_name: print(r)
print(f"{len(set(out))} absents des serveurs :")
for r in report: print(r)
