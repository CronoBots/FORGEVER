"""Notes de version, tirées des journaux (CHANGELOG.md en français, CHANGELOG.en.md en anglais).

    python -X utf8 tools/notes/notes.py release [--version 3.9.5] [--date 2026-12-10]
        notes du fichier publié sur CurseForge, selon release-template.md (anglais, puis français)
    python -X utf8 tools/notes/notes.py lua [--check]
        FORGEVER/UpdateNotes.lua : les notes affichées en jeu après une mise à jour (WhatsNew.lua) ;
        --check : échoue si le fichier n'est pas à jour

Chaque version a les mêmes notes dans les deux langues. Depuis la 3.9.5 elles sont rangées en groupes
(### Important, puis Nouveautés / Améliorations / Corrections ; en anglais New / Improvements / Fixes).

Points forts de la fenêtre en jeu : une puce suivie d'un commentaire, invisible sur CurseForge et GitHub,
    - **Guilde : Carte.** Nouvel onglet… <!-- jeu: Carte de la guilde | Tes guildiens en ligne sur la carte. | INV_Misc_Map_01 -->
(en anglais « game: » ; titre court | une phrase | nom d’une icône du jeu, ou « logo » pour le logo de l'addon
| page que le bouton « Ouvrir » de la carte affiche, facultative : « ah », « g:map », « set:<réglage> », « features »…)
devient une carte : icône, titre court, une phrase. Les autres puces ne montrent que leur titre (le gras), le détail
au survol. Mêmes puces en points forts dans les deux langues.

Interrupteur dans la fenêtre en jeu : une nouveauté qui a son réglage le nomme, et le joueur l'allume ou l'éteint
sur place. Carte : cinquième champ (… | page | réglage), ou la page « set:<réglage> » ; autre puce :
    - **Bancs de poissons sur la carte.** … <!-- option: fishPools -->
Même réglage dans les deux langues ; il doit exister dans le code de l'addon.
"""
import argparse
import datetime
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
TOC = os.path.join(ROOT, "FORGEVER", "FORGEVER.toc")
LUA = os.path.join(ROOT, "FORGEVER", "UpdateNotes.lua")
TEMPLATE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "release-template.md")
GROUPS = {"fr": ["Important", "Nouveautés", "Améliorations", "Corrections"],
          "en": ["Important", "New", "Improvements", "Fixes"]}
IN_GAME_FROM = (3, 9, 4)   # premières notes gardées dans l'addon
IN_GAME_MAX = 17           # versions gardées dans l'addon (la fenêtre en jeu laisse relire les anciennes)
# Notes courtes (02/01/2027, un joueur sur la 3.15.2 et ses 116 puces : « flemme de tout lire, c'est mastoc »)
SHORT_AFTER = (3, 15, 2)   # les versions d'après
MAX_CARDS, MAX_BULLETS, MAX_WORDS = 5, 20, 35   # points forts, puces (sans « Important »), mots par puce
MONTHS_EN = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
             "November", "December"]
MONTHS_FR = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre",
             "novembre", "décembre"]


def fail(msg):
    sys.stderr.write("notes.py : " + msg + "\n")
    sys.exit(1)


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read().replace("\r\n", "\n")


def vkey(v):
    return tuple(int(x) for x in re.findall(r"\d+", v))


def toc_field(name):
    m = re.search(r"^## " + name + r":\s*(\S+)", read(TOC), re.M)
    return m.group(1) if m else None


def game_version():
    n = int(toc_field("Interface") or 0)   # 16001 → 1.60.1
    return f"{n // 10000}.{n // 100 % 100}.{n % 100}"


def sections(lang):
    """{version: texte Markdown de la section} et l'ordre du journal (la plus récente d'abord)."""
    text = read(os.path.join(ROOT, "CHANGELOG.md" if lang == "fr" else "CHANGELOG.en.md"))
    out, order, cur = {}, [], None
    for line in text.split("\n"):
        m = re.match(r"^## (\S+)\s*$", line)
        if m:
            cur = m.group(1)
            out[cur], order = [], order + [cur]
        elif cur:
            out[cur].append(line)
    return {v: "\n".join(lines).strip() for v, lines in out.items()}, order


def check_groups(v, fr, en):
    """Mêmes groupes, dans le même ordre et avec autant de puces, en français et en anglais (depuis la 3.9.5)."""
    if vkey(v) < (3, 9, 5):
        return
    shape = {}
    for lang, body in (("fr", fr), ("en", en)):
        s = []
        for line in body.split("\n"):
            if line.startswith("### "):
                g = line[4:].strip()
                if g not in GROUPS[lang]:
                    fail(f"{v} ({lang}) : groupe « {g} » inconnu ; groupes possibles : {', '.join(GROUPS[lang])}")
                s.append(GROUPS[lang].index(g))
            elif line.startswith("- "):
                s.append("-*" if CARD_RE.search(line) else "-")
                card = CARD_RE.search(line)
                if card and not (2 <= len(card.group(1).split("|")) <= 5):
                    fail(f"{v} ({lang}) : point fort mal écrit (titre court | une phrase | icône | page | réglage) : {card.group(0)}")
                k = option_of(line)
                if vkey(v) >= (3, 13, 0) and card and OPT_RE.search(line):
                    parts = [p.strip() for p in card.group(1).split("|")]
                    if len(parts) > 4 and parts[4] and parts[4] != OPT_RE.search(line).group(1):
                        fail(f"{v} ({lang}) : deux réglages différents sur la même puce : {line[:70]}")
                if k:
                    # (depuis la 3.13.0 : les notes plus anciennes nomment des réglages retirés depuis)
                    if vkey(v) >= (3, 13, 0) and k not in option_keys():
                        fail(f"{v} ({lang}) : réglage « {k} » inconnu de l'addon : {line[:70]}")
                    s.append("k:" + k)
            # Commentaire mal tapé (« options: », « Jeu: ») ou posé sur une sous-puce : il s'afficherait tel quel aux joueurs
            if vkey(v) >= (3, 13, 0):
                rest = OPT_RE.sub("", CARD_RE.sub("", line)) if line.startswith("- ") else line
                if "<!--" in rest or "-->" in rest:
                    fail(f"{v} ({lang}) : commentaire non reconnu, ou ailleurs que sur une puce : {line[:80]}")
        shape[lang] = s
    if vkey(v) > SHORT_AFTER:
        check_short(v, fr, "fr")
        check_short(v, en, "en")
    if shape["fr"] != shape["en"]:
        fail(f"{v} : les notes françaises et anglaises n'ont pas les mêmes groupes, puces et points forts")


def check_short(v, body, lang):
    """Refuse des notes trop longues : elles doivent se lire en une minute."""
    group, cards, bullets = "", 0, 0
    for line in body.split("\n"):
        if line.startswith("### "):
            group = line[4:].strip()
        elif line.startswith("- "):
            cards += 1 if CARD_RE.search(line) else 0
            bullets += 0 if group == "Important" else 1
            n = len(re.findall(r"\w[\w'’-]*", OPT_RE.sub("", CARD_RE.sub("", line))))
            if n > MAX_WORDS:
                fail(f"{v} ({lang}) : puce de {n} mots, {MAX_WORDS} au plus : {line[:70]}")
        elif re.match(r"\s+\S", line):
            fail(f"{v} ({lang}) : pas de sous-puce dans les notes courtes : {line.strip()[:70]}")
    if cards > MAX_CARDS:
        fail(f"{v} ({lang}) : {cards} points forts, {MAX_CARDS} au plus")
    if bullets > MAX_BULLETS:
        fail(f"{v} ({lang}) : {bullets} puces, {MAX_BULLETS} au plus : regroupe les petites")


def in_short(body, title):
    """Les points forts en tête des notes : leur titre court et leur phrase, avant le détail."""
    out = []
    for line in body.split("\n"):
        m = CARD_RE.search(line)
        if m:
            p = [x.strip() for x in m.group(1).split("|")]
            out.append(f"- **{p[0]}**: {p[1]}" if title == "In short" else f"- **{p[0]}** : {p[1]}")
    return f"### {title}\n" + "\n".join(out) + "\n\n" if out else ""


def both(v):
    fr, _ = sections("fr")
    en, _ = sections("en")
    if not fr.get(v):
        fail(f"section {v} introuvable dans CHANGELOG.md")
    if not en.get(v):
        fail(f"section {v} introuvable dans CHANGELOG.en.md")
    check_groups(v, fr[v], en[v])
    return fr[v], en[v]


# ---------------------------------------------------------------------------------------------------------------
def release(v, date):
    fr, en = both(v)
    d = datetime.date.fromisoformat(date) if date else datetime.date.today()
    page = read(TEMPLATE)
    if vkey(v) > SHORT_AFTER:
        en, fr = in_short(en, "In short") + en, in_short(fr, "En bref") + fr
    en, fr = CARD_RE.sub("", en), CARD_RE.sub("", fr)   # points forts de la fenêtre en jeu : pas sur CurseForge
    en, fr = OPT_RE.sub("", en), OPT_RE.sub("", fr)
    for k, val in {"version": v, "game": game_version(), "en": en, "fr": fr,
                   "date_en": f"{MONTHS_EN[d.month - 1]} {d.day}, {d.year}",
                   "date_fr": f"{'1er' if d.day == 1 else d.day} {MONTHS_FR[d.month - 1]} {d.year}"}.items():
        page = page.replace("{" + k + "}", val)
    if re.search(r"\{[a-z_]+\}", page):
        fail("modèle : champ inconnu " + re.search(r"\{[a-z_]+\}", page).group(0))
    return page


# ---------------------------------------------------------------------------------------------------------------
GOLD, CODE = "|cffffd100", "|cff8fd3ff"
CARD_RE = re.compile(r"\s*<!--\s*(?:jeu|game)\s*:\s*(.*?)\s*-->")
OPT_RE = re.compile(r"\s*<!--\s*option\s*:\s*([\w:]+)\s*-->")
_KEYS = None


def option_keys():
    """Réglages que l'addon déclare ({ key = "…" } dans ses fichiers Lua)."""
    global _KEYS
    if _KEYS is None:
        _KEYS = set()
        for d in sorted(os.listdir(ROOT)):
            if d == "FORGEVER" or d.startswith("FORGEVER_"):
                for f in sorted(os.listdir(os.path.join(ROOT, d))):
                    if f.endswith(".lua") and f != "UpdateNotes.lua":
                        src = read(os.path.join(ROOT, d, f))
                        _KEYS.update(re.findall(r'\{ key = "(\w+)"', src))
                        # (nom posé en tête du fichier : local KEY = "raidReport" … { key = KEY, …)
                        if "{ key = KEY" in src:
                            _KEYS.update(re.findall(r'^local KEY\b[^=\n]*= "(\w+)"', src, re.M))
        # (les sujets des Réglages s'écrivent pareil, « { key = "sacs" … » : ce ne sont pas des réglages)
        cats = read(os.path.join(ROOT, "FORGEVER", "Confort.lua")).split("ns.CONFORT_CATS = {", 1)
        if len(cats) == 2:
            _KEYS -= set(re.findall(r'\{ key = "(\w+)"', cats[1].split("\n}", 1)[0]))
    return _KEYS


def option_of(line):
    """Réglage qu'une puce allume : « <!-- option: clé --> », le cinquième champ d'une carte, ou sa page « set:clé »."""
    m = OPT_RE.search(line)
    if m:
        return m.group(1)
    card = CARD_RE.search(line)
    if card:
        parts = [p.strip() for p in card.group(1).split("|")]
        if len(parts) > 4 and parts[4]:
            return parts[4]
        if len(parts) > 3 and parts[3].startswith("set:"):
            return parts[3][4:]
    return None


def wow_text(md):
    """Markdown d'une puce → texte du jeu : gras en or, commandes en bleu clair, « | » doublé (code d'échappement)."""
    t = md.replace("|", "||")
    t = re.sub(r"`([^`]+)`", lambda m: CODE + m.group(1) + "|r", t)
    t = re.sub(r"\*\*([^*]+)\*\*", lambda m: GOLD + m.group(1) + "|r", t)
    t = re.sub(r"(?<![*\w])\*([^*]+)\*(?![*\w])", r"\1", t)
    return t


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def split_bullet(md):
    """Titre et détail d'une puce : « **Titre.** suite » → (« Titre », « suite ») ; sans titre en gras (ou gras suivi
    d'une phrase qui continue), la première phrase sert de titre."""
    m = re.match(r"^\*\*(.+?)\*\*\s*(.*)$", md, re.S)
    if m and not re.match(r"^[a-zà-ÿ]", m.group(2)):
        title, rest = m.group(1), m.group(2)
    else:
        plain = md.replace("**", "")
        m = re.match(r"^(.+?[.!?])(?:\s+(.*))?$", plain, re.S)
        title, rest = (m.group(1), m.group(2) or "") if m else (plain, "")
    return re.sub(r"\s*[.:]\s*$", "", title.strip()), rest.strip()


def lua_items(body, lang):
    """Puces de la version pour la fenêtre en jeu : { g = groupe, t = titre, d = détail, c/s/i = carte, o = page }.
    g : 1 Important, 2 Nouveautés, 3 Améliorations, 4 Corrections, 0 sans groupe (avant 3.9.5)."""
    items, g = [], 0
    for line in body.split("\n"):
        if line.startswith("### "):
            g = GROUPS[lang].index(line[4:].strip()) + 1
        elif line.startswith("- "):
            md = line[2:].strip()
            card = CARD_RE.search(md)
            key = option_of(md)
            md = OPT_RE.sub("", CARD_RE.sub("", md)).strip()
            title, rest = split_bullet(md)
            grp = g
            imp = re.match(r"^Important\s*:\s*(.+)$", title)
            if grp == 0 and imp:          # avant 3.9.5 : « **Important : …** » en tête
                grp, title = 1, imp.group(1)[0].upper() + imp.group(1)[1:]
            it = {"g": grp, "t": wow_text(title), "d": wow_text(rest)}
            if card:
                parts = [p.strip() for p in card.group(1).split("|")]
                it["c"], it["s"] = parts[0], parts[1]
                if len(parts) > 2 and parts[2]:
                    it["i"] = parts[2]
                if len(parts) > 3 and parts[3]:
                    it["o"] = parts[3]
            if key:
                it["k"] = key
            items.append(it)
        elif line.strip() and items:
            # sous-puce ou paragraphe : ajouté au détail de la puce précédente
            sub = re.sub(r"^\s*-\s+", "• ", line.strip())
            items[-1]["d"] = (items[-1]["d"] + "\n" + wow_text(sub)).strip()
    out = []
    for it in items:
        fields = ["g = " + str(it["g"])] + [k + " = " + lua_str(it[k]) for k in ("t", "c", "s", "i", "o", "k", "d") if it.get(k)]
        out.append("{ " + ", ".join(fields) + " }")
    return out


def build_lua():
    fr_s, order = sections("fr")
    en_s, _ = sections("en")
    keep = [v for v in order if vkey(v) >= IN_GAME_FROM and fr_s.get(v) and en_s.get(v)][:IN_GAME_MAX]
    out = ["-- FORGEVER · notes de mise à jour, montrées en jeu après une mise à jour (WhatsNew.lua), la plus récente d'abord.",
           "-- Généré par tools/notes/notes.py depuis CHANGELOG.md et CHANGELOG.en.md : ne pas modifier à la main.",
           "local _, ns = ...",
           "ns.UPDATE_NOTES = {"]
    for v in keep:
        check_groups(v, fr_s[v], en_s[v])
        out.append("  { v = " + lua_str(v) + ",")
        for lang, body in (("fr", fr_s[v]), ("en", en_s[v])):
            out.append(f"    {lang} = {{")
            out += ["      " + i + "," for i in lua_items(body, lang)]
            out.append("    },")
        out.append("  },")
    out.append("}")
    return "\n".join(out) + "\n"


def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("release")
    r.add_argument("--version")
    r.add_argument("--date")
    lu = sub.add_parser("lua")
    lu.add_argument("--check", action="store_true")
    a = ap.parse_args()
    if a.cmd == "release":
        v = a.version or toc_field("Version")
        if not v:
            fail("version introuvable dans le .toc")
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stdout.write(release(v, a.date))
        return
    text = build_lua()
    if a.check:
        old = read(LUA) if os.path.exists(LUA) else ""
        if old != text:
            fail("FORGEVER/UpdateNotes.lua n'est pas à jour : python -X utf8 tools/notes/notes.py lua")
        print("UpdateNotes.lua à jour")
        return
    with open(LUA, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("UpdateNotes.lua écrit :", text.count("\n  { v = "), "version(s)")


if __name__ == "__main__":
    main()
