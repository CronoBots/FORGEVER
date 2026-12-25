#!/usr/bin/env python3
"""Notes de version : un commentaire de réglage mal écrit est refusé, au lieu de s'afficher tel quel aux joueurs
(relecture du 25/12/2026). Usage : python tools/test/check_notes_options.py"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "notes"))
import notes

fails = 0


def refused(fr, en):
    try:
        notes.check_groups("3.14.0", fr, en)
    except SystemExit:
        return True
    return False


def check(label, ok):
    global fails
    print(("OK     " if ok else "ÉCHEC  ") + label)
    fails += 0 if ok else 1


def body(line, sub=""):
    return "### Nouveautés\n- " + line + sub, "### New\n- " + line + sub


sys.stderr = open(os.devnull, "w")
check("puce simple : acceptée", not refused(*body("**Titre.** Phrase.")))
check("réglage connu : accepté", not refused(*body("**Titre.** Phrase. <!-- option: fishPools -->")))
check("réglage inconnu : refusé", refused(*body("**Titre.** Phrase. <!-- option: pasunreglage -->")))
check("sujet des Réglages pris pour un réglage : refusé", refused(*body("**Titre.** Phrase. <!-- option: sacs -->")))
check("commentaire mal tapé (options:) : refusé", refused(*body("**Titre.** Phrase. <!-- options: fishPools -->")))
check("commentaire mal tapé (fish-pools) : refusé", refused(*body("**Titre.** Phrase. <!-- option: fish-pools -->")))
check("carte mal tapée (Jeu:) : refusée", refused(*body("**Titre.** Phrase. <!-- Jeux: titre | phrase -->")))
check("commentaire sur une sous-puce : refusé", refused(*body("**Titre.** Phrase.", "\n  - détail <!-- option: fishPools -->")))
check("carte et commentaire qui nomment deux réglages : refusés",
      refused(*body("**Titre.** Phrase. <!-- jeu: titre | phrase | icône | set:fishPools | rareAlert --> <!-- option: fishPools -->")))
check("carte avec son réglage : acceptée", not refused(*body("**Titre.** Phrase. <!-- jeu: titre | phrase | icône | rares | rareAlert -->")))
sys.exit(1 if fails else 0)
