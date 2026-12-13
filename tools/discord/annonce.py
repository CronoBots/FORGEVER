"""Annonce Discord d'une version : deux messages, l'anglais puis le français, avec TOUTES les notes de la version
(les mêmes que sur CurseForge).

Chaque message : en clair, le titre « FORGEVER X.Y.Z is out » et le groupe « Important » (relancer le jeu…) ; puis un
encadré (embed) relié à la page CurseForge, avec chaque groupe en entier : nouveautés, améliorations, corrections.
Limites de Discord : 2 000 caractères en clair, 4 096 par encadré, 6 000 pour tous les encadrés d'un message ; le
script s'arrête si une version dépasse. Le bot poste ces messages (tools/discord/envoyer_annonce.py).

    python -X utf8 tools/discord/annonce.py            (dernière version des notes)
    python -X utf8 tools/discord/annonce.py 3.10.0
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LIEN = "https://www.curseforge.com/wow/addons/forgever"
COULEUR = 0x5CB0FF            # le bleu de FORGEVER dans le jeu
LIMITE = 2000                 # texte en clair d'un message
LIMITE_ENCADRE = 4096         # description d'un encadré
LIMITE_ENCADRES = 6000        # tous les encadrés d'un message
CARTE = re.compile(r"\s*<!--.*?-->")

LANGUES = {
    "en": {
        "fichier": "CHANGELOG.en.md",
        "groupes": ["New", "Improvements", "Fixes"],
        "titre": "FORGEVER {v} is out",
        "encadre": "What's new in {v}",
        "pied": "All the notes in game: /wfo notes",
    },
    "fr": {
        "fichier": "CHANGELOG.md",
        "groupes": ["Nouveautés", "Améliorations", "Corrections"],
        "titre": "FORGEVER {v} est là",
        "encadre": "Les nouveautés de la {v}",
        "pied": "Toutes les notes en jeu : /wfo notes",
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


def groupes(lignes):
    """{titre du groupe: [lignes]} dans l'ordre des notes, sans les commentaires (cartes du jeu) ; les sous-puces
    restent indentées sous leur puce."""
    out, groupe = {}, None
    for ln in lignes:
        m = re.match(r"^### (.+)$", ln)
        if m:
            groupe = m.group(1).strip()
            out[groupe] = []
            continue
        if groupe is None or not ln.strip():
            continue
        texte = CARTE.sub("", ln).rstrip()
        if ln.startswith("- "):
            out[groupe].append(texte)
        elif re.match(r"^\s+-\s+", ln):
            out[groupe].append("  - " + re.sub(r"^\s+-\s+", "", texte))
        elif out[groupe]:  # suite d'une puce sur la ligne suivante
            out[groupe][-1] += " " + texte.strip()
    return out


def morceaux(blocs, limite):
    """Les blocs (un par groupe) rassemblés en descriptions de `limite` caractères au plus, coupés entre deux puces."""
    out, cur = [], ""
    for bloc in blocs:
        for ln in bloc.split("\n"):
            sep = "\n\n" if cur and ln.startswith("**") else "\n"
            if cur and len(cur) + len(sep) + len(ln) > limite:
                out.append(cur)
                cur, sep = "", ""
            if len(ln) > limite:
                raise ValueError(f"une puce de {len(ln)} caractères dépasse un encadré Discord")
            cur = cur + sep + ln if cur else ln
    if cur:
        out.append(cur)
    return out


def message(code, version):
    """Le message d'une langue : {"content": …, "embeds": […]} et le numéro de version."""
    L = LANGUES[code]
    num, lignes = lire_version((ROOT / L["fichier"]).read_text(encoding="utf-8"), version)
    g = groupes(lignes)
    important = g.get("Important", [])
    contenu = "\n".join([f"## {L['titre'].format(v=num)}"] + [f"> {re.sub(r'^- ', '', i)}" for i in important])
    blocs = [f"**{nom}**\n" + "\n".join(g[nom]) for nom in L["groupes"] if g.get(nom)]
    embeds = [{"description": d, "color": COULEUR} for d in morceaux(blocs, LIMITE_ENCADRE)]
    if embeds:
        embeds[0].update({"title": L["encadre"].format(v=num), "url": LIEN})
        embeds[-1]["footer"] = {"text": L["pied"]}
    else:
        contenu += "\n" + LIEN
    return num, {"content": contenu, "embeds": embeds}


def taille_encadres(msg):
    return sum(len(e.get("title", "")) + len(e.get("description", "")) + len(e.get("footer", {}).get("text", ""))
               for e in msg["embeds"])


def verifier(msg):
    """Raison du refus de Discord si le message dépasse ses limites, sinon None."""
    if len(msg["content"]) > LIMITE:
        return f"texte en clair de {len(msg['content'])} caractères sur {LIMITE}"
    if len(msg["embeds"]) > 10:
        return f"{len(msg['embeds'])} encadrés sur 10"
    if taille_encadres(msg) > LIMITE_ENCADRES:
        return f"encadrés de {taille_encadres(msg)} caractères sur {LIMITE_ENCADRES}"
    return None


def messages(version=None):
    """Numéro de la version et ses deux messages (anglais, français). ValueError si Discord les refuserait."""
    num, en = message("en", version)
    _, fr = message("fr", num)
    for code, msg in (("anglais", en), ("français", fr)):
        raison = verifier(msg)
        if raison:
            raise ValueError(f"message {code} trop long pour Discord : {raison}")
    return num, [en, fr]


def apercu(msg):
    parts = [msg["content"]]
    for e in msg["embeds"]:
        parts.append("┃ " + (f"[{e['title']}]({e['url']})\n┃ " if e.get("title") else "")
                     + e["description"].replace("\n", "\n┃ ")
                     + (f"\n┃ — {e['footer']['text']}" if e.get("footer") else ""))
    return "\n".join(parts)


if __name__ == "__main__":
    try:
        num, msgs = messages(sys.argv[1] if len(sys.argv) > 1 else None)
    except ValueError as e:
        sys.exit(str(e))
    for m in msgs:
        print(apercu(m))
        print(f"\n({len(m['content'])} caractères en clair, encadrés : {taille_encadres(m)})\n")
