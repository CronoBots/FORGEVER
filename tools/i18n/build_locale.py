#!/usr/bin/env python3
"""Construit FORGEVER/Locale.lua à partir de tools/i18n/en.json (français → anglais officiel).

Ajouter une traduction : une ligne "expression française": "English" dans en.json, puis relancer ce script.
--missing : liste les expressions des fichiers de l'addon qui n'ont pas encore de traduction."""
import json, re, sys, glob, os
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
d = json.load(open(os.path.join(ROOT, 'tools/i18n/en.json'), encoding='utf-8'))

def q(s):
    return '"' + re.sub(r'(?<!\\)"', r'\\"', s) + '"'

if '--missing' in sys.argv:
    DATA = {'ConfortSacsData.lua','ConfortFamilierData.lua','ConfortQuetesData.lua','ConfortQuetesFRData.lua','ConfortBrouillardData.lua','ItemsData.lua','BisData.lua','InstQuestsData.lua','InstQuestsForever.lua','RepReqsData.lua','NpcNamesFR.lua','SetsData.lua','LooksData.lua','RecipesData.lua',
            'RecipeDetailsData.lua','TrainersData.lua','TrainerData.lua','TalentBuildsData.lua','Locale.lua','QuestNames.lua','UpdateNotes.lua',
            'ConfortCadresData.lua','ConfortButinQuetesData.lua','LieuxData.lua','EnchantEffectsData.lua','RecipeSourcesData.lua',
            'FamiliersData.lua','HautsFaitsData.lua','ClassQuestsData.lua','HarmonisationsData.lua', 'TalentClassesData.lua','ReputationsData.lua','ComposantsData.lua','CampementData.lua','InstNotesData.lua','BossInfoData.lua'}
    lit = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
    spec = re.compile(r'%[-+ #0]*\d*(?:\.\d+)?[sdifgx]|%%|\\n|\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t')
    miss = {}
    for f in glob.glob(os.path.join(ROOT, 'FORGEVER*/*.lua')):
        if os.path.basename(f) in DATA: continue
        for ln, line in enumerate(open(f, encoding='utf-8'), 1):
            code = line.split('--')[0] if '"' not in line.split('--')[0][-1:] else line
            for m in lit.finditer(code):
                for p in spec.split(m.group(1)):
                    p = p.strip(" \t·:,;.–—-()[]«»/|+=*\"'?!…→←✓★•>")
                    if re.search(r'[à-ÿ]', p) and p not in d and len(p) > 2:
                        miss.setdefault(p, f"{os.path.relpath(f, ROOT)}:{ln}")
    for p, w in sorted(miss.items(), key=lambda x: x[1]): print(f"{w}\t{p}")
    print(f"{len(miss)} expression(s) sans traduction", file=sys.stderr)
    sys.exit(0)

out = ["-- FORGEVER · English — généré par tools/i18n/build_locale.py depuis tools/i18n/en.json (ne pas modifier à la main)",
       "-- Interface en anglais : expressions françaises de l'addon → anglais officiel du jeu (zones, donjons, classes, spés,",
       "-- métiers, caractéristiques et rangs tels que le client anglais les affiche). Chargé avant Core.lua : l'addon",
       "-- traduit ses textes à l'affichage quand la langue est l'anglais (client anglais, ou Réglages › Langue) ;",
       "-- en français, ces textes sont libérés de la mémoire au démarrage.",
       'WFO_LOCALE = { lang = "en", phrases = {']
# Expressions déjà anglaises gardées telles quelles : sans elles, un mot plus court (« place », « points », « artisan ») les
# retraduirait en partie (25/12/2026)
GARDER = ['Cooldown', 'Exact place', 'Place the button', 'an artisan trainer', 'place to go', 'points to gain']
for k in sorted(d):
    if len(re.findall(r'[A-Za-zÀ-ÿ]', k)) < 2: continue
    # Mot identique dans les deux langues : inutile, sauf s'il en faut un pour retenir celui en minuscules
    # (« Artisan », rang de métier du jeu, à côté de « artisan » → « crafter »)
    if k == d[k] and k not in GARDER and d.get(k.lower(), k.lower()) == k.lower(): continue
    out.append(f"  [{q(k)}] = {q(d[k])},")
out.append("} }")
open(os.path.join(ROOT, 'FORGEVER/Locale.lua'), 'w', encoding='utf-8').write("\n".join(out) + "\n")
print(f"{len(out) - 7} expressions")
