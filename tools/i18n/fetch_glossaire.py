#!/usr/bin/env python3
"""Les mots du jeu dans chaque langue, lus dans les tables du client Forever (wago.tools, produit wowf).

Pour chaque table, la même ligne (même numéro) est lue en français et dans chaque langue du jeu : le mot français
donne le mot exact que le joueur voit dans son jeu. Résultat : tools/i18n/glossaire.json
{ "build": …, "tables": [...], "termes": { "mot français": { "table": d'où il vient, "en": …, "de": …, "es": …, "mx": …, "pt": …, "ru": … } } }.
Un mot français qui donne deux mots différents dans une langue (homonymes) est écarté pour cette langue : noté dans
"ambigus". Les fichiers lus et le glossaire complet sont gardés hors du dépôt (argument 1) ; le dépôt ne garde que les
mots que l'addon écrit (ses textes entiers : tools/i18n/langues.py).

Usage : python -I tools/i18n/fetch_glossaire.py <dossier de téléchargement> [build]"""
import csv, io, json, os, sys, time, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LOCALES = {"fr": "frFR", "en": "enUS", "de": "deDE", "es": "esES", "mx": "esMX", "pt": "ptBR", "ru": "ruRU"}
# table → colonnes de texte (toutes celles qui finissent par _lang si None)
TABLES = {"ChrClasses": ["Name_lang", "Name_male_lang", "Name_female_lang"], "ChrRaces": ["Name_lang", "Name_female_lang"],
          "SkillLine": ["DisplayName_lang"], "Faction": ["Name_lang"], "AreaTable": ["AreaName_lang"], "Map": ["MapName_lang"],
          "ItemClass": ["ClassName_lang"], "ItemSubClass": ["DisplayName_lang", "VerboseName_lang"], "CreatureFamily": ["Name_lang"],
          "CreatureType": ["Name_lang"], "TalentTab": ["Name_lang"], "LFGDungeons": ["Name_lang"], "DungeonEncounter": ["Name_lang"],
          "GlobalStrings": ["TagText_lang"], "SpellItemEnchantment": ["Name_lang"], "ItemSet": ["Name_lang"], "Resistances": ["Name_lang"],
          "ChatChannels": ["Name_lang"], "Languages": ["Name_lang"],
          # noms propres : objets, sorts, objets du décor (les PNJ et les quêtes ne sont pas dans les fichiers du jeu)
          "ItemSparse": ["Display_lang"], "SpellName": ["Name_lang"], "GameObjects": ["Name_lang"]}

def fetch(table, loc, build, folder):
    path = os.path.join(folder, f"{table}_{loc}.csv")
    if os.path.exists(path) and os.path.getsize(path) > 0:
        return path
    url = f"https://wago.tools/db2/{table}/csv?build={build}&locale={loc}"
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 addon-data-check"})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            data = r.read()
    except Exception as e:
        print(f"  {table} {loc} : {e}", file=sys.stderr)
        return None
    open(path, "wb").write(data)
    time.sleep(0.4)
    return path

def rows(path):
    with io.open(path, encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))

def main():
    folder = sys.argv[1]
    build = sys.argv[2] if len(sys.argv) > 2 else "1.60.1.71619"
    os.makedirs(folder, exist_ok=True)
    terms, amb, used = {}, {}, []
    for table, cols in TABLES.items():
        per = {}
        for code, loc in LOCALES.items():
            p = fetch(table, loc, build, folder)
            if not p:
                per = None
                break
            per[code] = rows(p)
        if not per or not per["fr"]:
            print(f"{table} : absente, laissée de côté", file=sys.stderr)
            continue
        idcol = "ID" if "ID" in per["fr"][0] else next(iter(per["fr"][0]))
        by = {code: {r[idcol]: r for r in rs} for code, rs in per.items()}
        n = 0
        for rid, fr in by["fr"].items():
            for col in cols:
                key = (fr.get(col) or "").strip()
                if not key:
                    continue
                e = terms.setdefault(key, {"table": table})
                for code in LOCALES:
                    if code == "fr":
                        continue
                    row = by[code].get(rid)
                    val = (row.get(col) or "").strip() if row else ""
                    if not val:
                        continue
                    if code in e and e[code] != val:
                        amb.setdefault(key, {}).setdefault(code, sorted({e[code], val}))
                    else:
                        e[code] = val
                n += 1
        used.append(table)
        print(f"{table} : {n} textes")
    for key, codes in amb.items():
        for code in codes:
            terms[key].pop(code, None)
    terms = {k: v for k, v in terms.items() if len(v) > 1}
    full = {"build": build, "source": "wago.tools/db2, produit wowf", "tables": used, "termes": dict(sorted(terms.items())), "ambigus": dict(sorted(amb.items()))}
    json.dump(full, io.open(os.path.join(folder, "glossaire_complet.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    # Dans le dépôt : seulement les mots du jeu que l'addon écrit (texte entier, ou mot dans un texte)
    import re
    sys.path.insert(0, os.path.join(ROOT, "tools", "i18n"))
    import langues
    src = langues.sources()
    blob = "\n" + "\n".join(src) + "\n"
    keep = {}
    for k, v in terms.items():
        if k in src:
            keep[k] = v
        elif len(k) >= 4 and k[:1].isupper() and k in blob and re.search(r"(?<![\wÀ-ÿ])" + re.escape(k) + r"(?![\wÀ-ÿ])", blob):
            keep[k] = v
    out = dict(full, termes=dict(sorted(keep.items())), ambigus={k: v for k, v in sorted(amb.items()) if k in keep or k in src})
    json.dump(out, io.open(os.path.join(ROOT, "tools/i18n/glossaire.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print(f"{len(terms)} mots du jeu, {len(amb)} ambigus écartés ; {len(keep)} servent à l'addon")

if __name__ == "__main__":
    main()
