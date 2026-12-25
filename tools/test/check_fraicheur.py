#!/usr/bin/env python3
"""Contrôle de fraîcheur (tools/fraicheur/fraicheur.py) : chaque cas périmé est refusé, sans réseau."""
import datetime, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "fraicheur"))
import fraicheur as f

n = {"jeu": "1.60.1.71542", "talents": "2026-12-22", "poids": "2026-12-19", "poids_build": "1.60.1.71542"}
jeu = lambda v: {"version": v, "created_at": "2027-01-05 01:00:00"}
D = datetime.date
cas = [
    ("rien de neuf", f.compare(n, jeu("1.60.1.71542"), {"computed": "2026-12-19"}) == []),
    ("nouveau build refusé", len(f.compare(n, jeu("1.60.1.71600"), None)) == 1),
    ("version 1.60.10 après 1.60.9", len(f.compare(dict(n, jeu="1.60.9.80000"), jeu("1.60.10.80001"), None)) == 1),
    ("poids recalculés refusés", len(f.compare(n, None, {"computed": "2026-12-23"})) == 1),
    ("sites injoignables : pas de blocage", f.compare(n, None, None) == []),
    ("talents de 7 jours acceptés", f.age(n, D(2026, 12, 29), 7) == []),
    ("talents de 8 jours refusés", len(f.age(n, D(2026, 12, 30), 7)) == 1),
    ("builds ForeverDB de 8 jours refusés", len(f.age(dict(n, talents="2026-12-29", builds="2026-12-22"), D(2026, 12, 30), 7)) == 1),
    ("builds ForeverDB de 7 jours acceptés", f.age(dict(n, talents="2026-12-29", builds="2026-12-23"), D(2026, 12, 30), 7) == []),
    ("relecture des builds non annoncée : refusée", any("TalentBuildsData" in b for b in f.coherence(dict(f.nos_dates(), builds="2027-01-02")))),
    ("table du client restée sur l'ancien build : refusée", {"RecipeDetailsData", "DrainsData", "HautsFaitsData", "SetsData"}
        <= {b.split(".lua")[0] for b in f.coherence(dict(f.nos_dates(), jeu="1.60.1.99999"))}),
    ("fichier inchangé, noté « revu » : accepté", not any("SetsData" in b for b in f.coherence(dict(f.nos_dates(), jeu="1.60.1.99999", revus={"SetsData.lua": "1.60.1.99999"})))),
    ("l'addon annonce les mêmes dates", f.coherence(f.nos_dates()) == []),
]
for nom, ok in cas: print("OK   " if ok else "ÉCHEC", nom)
sys.exit(0 if all(ok for _, ok in cas) else 1)
