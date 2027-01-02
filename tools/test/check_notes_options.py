#!/usr/bin/env python3
"""Notes de version : un commentaire de réglage mal écrit est refusé, au lieu de s'afficher tel quel aux joueurs
(relecture du 25/12/2026). Usage : python tools/test/check_notes_options.py"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "notes"))
import notes

fails = 0


def refused(fr, en, version="3.14.0"):
    try:
        notes.check_groups(version, fr, en)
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
# Notes courtes, pour les versions après la 3.15.2 (02/01/2027)
many = lambda n, l: tuple(t + l * n for t in ("### Nouveautés\n", "### New\n"))
check("21 puces : refusées", refused(*many(21, "- **T.** Phrase.\n"), "99.0.0") and not refused(*many(20, "- **T.** Phrase.\n"), "99.0.0"))
check("36 mots : refusés", refused(*many(1, "- " + "mot " * 36), "99.0.0") and not refused(*many(1, "- " + "mot " * 35), "99.0.0"))
check("6 points forts : refusés", refused(*many(6, "- **T.** P. <!-- jeu: a | b -->\n"), "99.0.0"))
check("sous-puce : refusée", refused(*many(1, "- **T.** P.\n  - détail\n"), "99.0.0"))
check("les anciennes versions ne changent pas", not refused(*many(40, "- **T.** Phrase.\n"), "3.15.2"))

# Les notes de la prochaine version (01/01/2027) passent les mêmes contrôles dès maintenant, pas le jour de la
# publication : groupes, puces, réglages et points forts pareils dans les deux langues
def coming(name):
    return notes.read(os.path.join(notes.ROOT, "tools", "notes", name)).replace("\r\n", "\n").split("\n## ", 1)


fr, en = coming("prochaine.md"), coming("prochaine.en.md")
if len(fr) > 1 or len(en) > 1:
    f, e = ("\n" + x[1].split("\n", 1)[1] if len(x) > 1 else "" for x in (fr, en))
    check("prochaine version : notes prêtes dans les deux langues", not refused(f, e, "99.0.0"))
    if "<!-- jeu:" in f:  # (un brouillon qui n'a encore que des corrections n'a pas de point fort)
        check("prochaine version : ses points forts en tête de la page", notes.in_short(f, "En bref").count("\n- ") >= 1)
sys.exit(1 if fails else 0)
