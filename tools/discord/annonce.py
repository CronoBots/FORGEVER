"""Message d'annonce Discord d'une version, prêt à coller dans #annonces : anglais puis français, comme sur CurseForge.

En tête, le groupe « Important » s'il y en a un (relancer le jeu…), puis les points forts : les cartes du jeu
(<!-- game: … --> dans CHANGELOG.en.md, <!-- jeu: … --> dans CHANGELOG.md), le nombre des autres changements et le
lien CurseForge. Discord refuse un message de plus de 2 000 caractères :
le script s'arrête si l'annonce dépasse.

    python -X utf8 tools/discord/annonce.py            (dernière version des notes)
    python -X utf8 tools/discord/annonce.py 3.9.10
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LIEN = "https://www.curseforge.com/wow/addons/forgever"
LIMITE = 2000

LANGUES = {
    "en": {
        "fichier": "CHANGELOG.en.md", "carte": "game",
        "groupes": {"Important": "imp!", "New": "new", "Improvements": "imp", "Fixes": "fix"},
        "titre": "FORGEVER {v} is out",
        "noms": {"new": ("new feature", "new features"), "imp": ("improvement", "improvements"), "fix": ("fix", "fixes")},
        "autres": ("more new feature", "more new features"),
        "plus": "Also {liste}. All the notes in game with `/wfo notes`.",
        "et": "and",
    },
    "fr": {
        "fichier": "CHANGELOG.md", "carte": "jeu",
        "groupes": {"Important": "imp!", "Nouveautés": "new", "Améliorations": "imp", "Corrections": "fix"},
        "titre": "FORGEVER {v} est là",
        "noms": {"new": ("nouveauté", "nouveautés"), "imp": ("amélioration", "améliorations"), "fix": ("correction", "corrections")},
        "autres": ("autre nouveauté", "autres nouveautés"),
        "plus": "Et aussi {liste}. Toutes les notes en jeu avec `/wfo notes`.",
        "et": "et",
    },
}


def lire_version(texte, version):
    """Lignes de la section « ## version » (la première si version est None) et son numéro."""
    sections = re.split(r"^## ", texte, flags=re.M)[1:]
    for s in sections:
        tete, _, corps = s.partition("\n")
        num = tete.strip()
        if version is None or num == version:
            return num, corps.splitlines()
    sys.exit(f"Version {version} absente des notes.")


def points(lignes, L):
    """Puces du groupe Important, points forts (cartes du jeu) et nombre de puces restantes par groupe."""
    important, forts, reste, groupe = [], [], {"new": 0, "imp": 0, "fix": 0}, None
    for ln in lignes:
        m = re.match(r"^### (.+)$", ln)
        if m:
            groupe = L["groupes"].get(m.group(1).strip())
            continue
        if not ln.startswith("- ") or groupe is None:
            continue
        if groupe == "imp!":
            important.append(re.sub(r"\s*<!--.*?-->", "", ln[2:]).strip())
            continue
        carte = re.search(r"<!--\s*" + L["carte"] + r":\s*([^|]+)\|([^|]+)\|", ln)
        if carte:
            forts.append(f"**{carte.group(1).strip()}.** {carte.group(2).strip()}")
        else:
            reste[groupe] += 1
    return important, forts, reste


def bloc(L, num, important, forts, reste):
    parts = []
    for cle in ("new", "imp", "fix"):
        n = reste[cle]
        if n:
            un, plusieurs = L["autres"] if cle == "new" and forts else L["noms"][cle]
            parts.append(f"{n} {un if n == 1 else plusieurs}")
    out = [f"## {L['titre'].format(v=num)}"] + [f"> {i}" for i in important] + [f"- {f}" for f in forts]
    if parts:
        liste = ", ".join(parts[:-1]) + f" {L['et']} " + parts[-1] if len(parts) > 1 else parts[0]
        out += ["", L["plus"].format(liste=liste)]
    return "\n".join(out)


def annonce(version=None):
    blocs, num = [], None
    for code in ("en", "fr"):
        L = LANGUES[code]
        n, lignes = lire_version((ROOT / L["fichier"]).read_text(encoding="utf-8"), version or num)
        num = num or n
        blocs.append(bloc(L, n, *points(lignes, L)))
    return blocs[0] + "\n\n" + blocs[1] + "\n" + LIEN


if __name__ == "__main__":
    texte = annonce(sys.argv[1] if len(sys.argv) > 1 else None)
    if len(texte) > LIMITE:
        sys.exit(f"Annonce trop longue pour Discord : {len(texte)} caractères sur {LIMITE}.")
    print(texte)
