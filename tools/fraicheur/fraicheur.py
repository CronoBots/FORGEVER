#!/usr/bin/env python3
"""Données de l'addon à jour ? Build du jeu, poids des statistiques et builds de talents (les listes d'équipement ont
leur propre contrôle : tools/bis_sources/check_age.py).

Usage : python3 tools/fraicheur/fraicheur.py [--en-ligne] [--max JOURS] [--date AAAA-MM-JJ]
  Sans option : affiche les dates, échoue si l'addon n'annonce pas les mêmes (tests, sans réseau).
  --en-ligne  : compare au dernier build du jeu (wago.tools) et au dernier calcul des poids (swingtimer.com) ; échoue
                si l'un est plus récent que le nôtre. Un site injoignable est signalé sans bloquer.
  --max       : échoue si les builds de talents n'ont pas été relus depuis plus de JOURS jours.
La publication (.github/workflows/release.yml) utilise tout : aucune version ne part avec des données périmées.
Remise à jour : tools/fraicheur/README.md
"""
import datetime, json, os, re, sys, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
JEU = "https://wago.tools/api/builds/wowf/latest"
POIDS = "https://swingtimer.com/data/answers/stat-weights.json"


def lire(*p):
    return open(os.path.join(ROOT, *p), encoding="utf-8").read()


def num(build):
    return tuple(int(x) for x in re.findall(r"\d+", build))


def nos_dates():
    r = json.load(open(os.path.join(HERE, "releve.json"), encoding="utf-8"))
    m = re.search(r'ns\.WEIGHTS_SOURCE = "[^"]*build ([\d.]+) \((\d{4}-\d\d-\d\d)\)"', lire("FORGEVER", "Data.lua"))
    return {"jeu": r["jeu"]["build"], "talents": r["talents"]["relu"], "builds": r["builds"]["relu"],
            "poids_build": m and m[1], "poids": m and m[2], "revus": r.get("revus", {})}


# Autres fichiers tirés des tables du client (25/12/2026 : hors de tout contrôle jusque-là) : le build est écrit en tête
# par leur générateur. Un fichier que le nouveau build ne change pas peut rester tel quel : on le compare, puis on écrit
# le build comparé dans « revus » de releve.json.
TABLES = {("FORGEVER", "RecipeDetailsData.lua"): "gen_recipe_details.py", ("FORGEVER", "PlanStationData.lua"): "gen_plan_station.py",
          ("FORGEVER", "EnchantEffectsData.lua"): "gen_enchant_effects.py", ("FORGEVER", "EncounterData.lua"): "gen_encounters.py",
          ("FORGEVER", "DrainsData.lua"): "gen_drains.py", ("FORGEVER", "ConsommablesData.lua"): "gen_consumables.py",
          ("FORGEVER", "CaissesData.lua"): "gen_caisses.py", ("FORGEVER", "DesenchantData.lua"): "gen_desenchant.py",
          ("FORGEVER", "ItemLimitsData.lua"): "gen_item_limits.py", ("FORGEVER", "MetierPorterData.lua"): "gen_metier_porter.py", ("FORGEVER", "NomsObjetsData.lua"): "gen_noms_objets.py",
          ("FORGEVER_HautsFaits", "HautsFaitsData.lua"): "gen_hauts_faits.py", ("FORGEVER", "LooksData.lua"): "gen_looks.py",
          ("FORGEVER", "SetsData.lua"): "comparer ItemSetSpell et SpellEffect"}


def coherence(n):
    bad = []
    if not n["poids"]: bad.append("Data.lua : date des poids illisible (WEIGHTS_SOURCE)")
    d = datetime.date.fromisoformat(n["talents"]).strftime("%d/%m/%Y")
    if d not in lire("FORGEVER", "TalentConsensusData.lua")[:900]:
        bad.append(f"TalentConsensusData.lua n'annonce pas le relevé du {d} : relancer tools/gen_talent_consensus.py")
    # Builds de montée de niveau et de JcJ (ForeverDB) : hors de tout contrôle jusqu'au 24/12/2026
    if n.get("builds"):
        d = datetime.date.fromisoformat(n["builds"]).strftime("%d/%m/%Y")
        if d not in lire("FORGEVER", "TalentBuildsData.lua")[:400]:
            bad.append(f"TalentBuildsData.lua n'annonce pas la relecture du {d} : relancer tools/gen_talent_builds.py")
    if n["jeu"] not in re.search(r'ns\.TALENT_CLASSES_BUILD = "([^"]*)"', lire("FORGEVER", "TalentClassesData.lua"))[1]:
        bad.append(f"TalentClassesData.lua n'a pas été revu sur le build {n['jeu']} (tools/gen_talent_classes.py)")
    if n["jeu"] not in lire("FORGEVER", "NomsEquipementData.lua")[:500]:
        bad.append(f"NomsEquipementData.lua n'a pas été refait sur le build {n['jeu']} (tools/gen_noms_equipement.py)")
    if n["jeu"] not in lire("FORGEVER", "ItemEffectsData.lua")[:700]:
        bad.append(f"ItemEffectsData.lua n'a pas été refait sur le build {n['jeu']} (tools/gen_item_effects.py)")
    if n["jeu"] not in lire("FORGEVER", "VariantesData.lua")[:600]:
        bad.append(f"VariantesData.lua n'a pas été refait sur le build {n['jeu']} (tools/gen_variantes.py, avec --verifie)")
    if n["jeu"] not in lire("FORGEVER", "ObjetsSpeciauxData.lua")[:700]:
        bad.append(f"ObjetsSpeciauxData.lua n'a pas été refait sur le build {n['jeu']} (tools/gen_objets_speciaux.py)")
    if n["jeu"] not in lire("FORGEVER", "ConsoData.lua")[:700]:
        bad.append(f"ConsoData.lua n'a pas été refait sur le build {n['jeu']} (tools/gen_conso.py)")
    for p, gen in TABLES.items():
        if n["jeu"] not in lire(*p)[:1500] and n.get("revus", {}).get(p[1]) != n["jeu"]:
            bad.append(f"{p[1]} n'a pas été refait ni revu sur le build {n['jeu']} ({gen})")
    return bad


def age(n, today, limit):
    bad = []
    a = (today - datetime.date.fromisoformat(n["talents"])).days
    if a > limit: bad.append(f"builds de talents relus il y a {a} jours (au plus {limit})")
    if n.get("builds"):
        b = (today - datetime.date.fromisoformat(n["builds"])).days
        if b > limit: bad.append(f"builds ForeverDB (montée de niveau, JcJ) relus il y a {b} jours (au plus {limit})")
    return bad


def compare(n, jeu, poids):
    """jeu : réponse de wago.tools ; poids : « meta » de swingtimer.com (None : site injoignable)"""
    bad = []
    if jeu and num(jeu["version"]) > num(n["jeu"]):
        bad.append(f"nouveau build du jeu {jeu['version']} ({jeu['created_at'][:10]}), nos données : {n['jeu']}")
    if poids and poids["computed"] > n["poids"]:
        bad.append(f"poids recalculés le {poids['computed']}, les nôtres : {n['poids']}")
    return bad


def web(url):
    try:
        q = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (controle de fraicheur)"})
        return json.load(urllib.request.urlopen(q, timeout=30))
    except Exception as e:  # (un site en panne ne doit pas bloquer une publication)
        print(f"::warning::{url} injoignable ({e}) : non contrôlé")
        return None


def main(argv):
    def arg(k): return argv[argv.index(k) + 1] if k in argv else None
    n = nos_dates()
    print(f"jeu {n['jeu']} ; poids du {n['poids']} (build {n['poids_build']}) ; talents relus le {n['talents']} ; "
          f"builds ForeverDB relus le {n['builds']}")
    bad = coherence(n)
    if arg("--max"):
        bad += age(n, datetime.date.fromisoformat(arg("--date") or datetime.date.today().isoformat()), int(arg("--max")))
    if "--en-ligne" in argv and n["poids"]:
        bad += compare(n, web(JEU), (web(POIDS) or {}).get("meta"))
    for b in bad: print("ÉCHEC", b)
    if bad: print("Remettre à jour : tools/fraicheur/README.md")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
