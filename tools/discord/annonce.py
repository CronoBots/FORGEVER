"""Annonce Discord d'une version, au format des annonces de #announcements : l'anglais puis le français, en texte simple
(titre, « Important » en citation, points forts en puces), puis TOUTES les autres notes de la version par groupe, au
lieu d'un simple « Et aussi 9 autres nouveautés… ». Le lien CurseForge (et sa carte) vient tout à la fin.

Les points forts sont les cartes du jeu (<!-- game: … --> dans CHANGELOG.en.md, <!-- jeu: … --> dans CHANGELOG.md),
avec leur texte court ; les autres puces gardent le texte des notes, comme sur CurseForge.
Discord limite un message à 2 000 caractères : l'annonce est coupée en plusieurs messages, de préférence avant un
groupe, sinon entre deux puces. Le bot les poste (tools/discord/envoyer_annonce.py).

    python -X utf8 tools/discord/annonce.py            (dernière version des notes)
    python -X utf8 tools/discord/annonce.py 3.10.0
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LIEN = "https://www.curseforge.com/wow/addons/forgever"
LIMITE = 2000
TROP = 12  # au-delà de ce nombre de messages, les autres notes ne gardent que leur titre (3.15.2 : 25 messages sinon)
COMMENTAIRE = re.compile(r"\s*<!--.*?-->")

LANGUES = {
    "en": {
        "fichier": "CHANGELOG.en.md", "carte": "game",
        "groupes": {"Important": "imp!", "New": "new", "Improvements": "imp", "Fixes": "fix"},
        "titre": "FORGEVER {v} is out",
        "noms": {"new": "New", "new+": "More new features", "imp": "Improvements", "fix": "Fixes"},
        "fin": "All the notes in game with `/wfo notes`.",
    },
    "fr": {
        "fichier": "CHANGELOG.md", "carte": "jeu",
        "groupes": {"Important": "imp!", "Nouveautés": "new", "Améliorations": "imp", "Corrections": "fix"},
        "titre": "FORGEVER {v} est là",
        "noms": {"new": "Nouveautés", "new+": "Autres nouveautés", "imp": "Améliorations", "fix": "Corrections"},
        "fin": "Toutes les notes en jeu avec `/wfo notes`.",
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
    """Puces du groupe Important, points forts (texte court des cartes) et autres puces de chaque groupe (texte des
    notes, sous-puces indentées)."""
    important, forts, reste, groupe = [], [], {"new": [], "imp": [], "fix": []}, None
    for ln in lignes:
        m = re.match(r"^### (.+)$", ln)
        if m:
            groupe = L["groupes"].get(m.group(1).strip())
            continue
        if groupe is None or not ln.strip():
            continue
        texte = COMMENTAIRE.sub("", ln).rstrip()
        if groupe == "imp!":
            if ln.startswith("- "):
                important.append(texte[2:].strip())
            continue
        if ln.startswith("- "):
            carte = re.search(r"<!--\s*" + L["carte"] + r":\s*([^|]+)\|([^|]+)\|", ln)
            if carte:
                forts.append(f"- **{carte.group(1).strip()}.** {carte.group(2).strip()}")
            else:
                reste[groupe].append(texte)
        elif re.match(r"^\s+-\s+", ln) and reste[groupe]:
            reste[groupe].append("  - " + re.sub(r"^\s+-\s+", "", texte))
        elif reste[groupe]:  # suite d'une puce sur la ligne suivante
            reste[groupe][-1] += " " + texte.strip()
    return important, forts, reste


def blocs(L, num, important, forts, reste):
    """L'annonce d'une langue en blocs : la tête (titre, Important, points forts), puis un bloc par groupe, puis la fin."""
    tete = [f"## {L['titre'].format(v=num)}"] + [f"> {i}" for i in important] + forts
    out = ["\n".join(tete)]
    for cle in ("new", "imp", "fix"):
        if reste[cle]:
            nom = L["noms"]["new+" if cle == "new" and forts else cle]
            out.append(f"### {nom}\n" + "\n".join(reste[cle]))
    out.append(L["fin"])
    return out


def couper(tous, limite=LIMITE):
    """Les blocs rassemblés en messages de `limite` caractères au plus : un bloc qui ne tient plus ouvre un nouveau
    message ; un bloc trop long pour un message entier est coupé entre deux lignes."""
    msgs, cur = [], ""
    for bloc in tous:
        if not bloc:
            continue
        sep = "" if not cur else ("\n" if bloc.startswith("http") else "\n\n")
        if cur and len(cur) + len(sep) + len(bloc) <= limite:
            cur += sep + bloc
            continue
        if cur:
            msgs.append(cur)
            cur = ""
        if len(bloc) <= limite:
            cur = bloc
            continue
        for ln in bloc.split("\n"):
            if len(ln) > limite:
                raise ValueError(f"une ligne de {len(ln)} caractères dépasse un message Discord")
            if cur and len(cur) + 1 + len(ln) > limite:
                msgs.append(cur)
                cur = ""
            cur = cur + "\n" + ln if cur else ln
    if cur:
        msgs.append(cur)
    return msgs


def titres(reste):
    """Les autres notes réduites à leur titre en gras (sans titre : la note entière), les sous-puces laissées de côté."""
    court = {}
    for cle, lignes in reste.items():
        court[cle] = []
        for ln in lignes:
            if ln.startswith("- "):
                m = re.match(r"- \*\*(.+?)\*\*", ln)
                court[cle].append("- " + m.group(1).rstrip(" .:") if m else ln)
    return court


def messages(version=None):
    """Numéro de la version et ses messages Discord ; une version très fournie passe en titres seuls."""
    num, tous = assembler(version)
    return (num, tous) if len(tous) <= TROP else assembler(version, court=True)


def assembler(version=None, court=False):
    """Les messages dans l'ordre : l'anglais, puis le français, puis le lien."""
    tous, num = [], None
    for code in ("en", "fr"):
        L = LANGUES[code]
        n, lignes = lire_version((ROOT / L["fichier"]).read_text(encoding="utf-8"), version or num)
        num = num or n
        important, forts, reste = points(lignes, L)
        langue = couper(blocs(L, n, important, forts, titres(reste) if court else reste))
        tous.extend(langue)
    # Le lien CurseForge à la fin du dernier message (sa carte s'affiche dessous), ou seul s'il ne tient plus
    if len(tous[-1]) + 1 + len(LIEN) <= LIMITE:
        tous[-1] += "\n" + LIEN
    else:
        tous.append(LIEN)
    return num, tous


if __name__ == "__main__":
    try:
        num, msgs = messages(sys.argv[1] if len(sys.argv) > 1 else None)
    except ValueError as e:
        sys.exit(str(e))
    for i, m in enumerate(msgs, 1):
        print(f"── message {i}/{len(msgs)} ({len(m)} caractères) ──\n{m}\n")
