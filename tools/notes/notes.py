"""Notes de version, tirées des journaux (CHANGELOG.md en français, CHANGELOG.en.md en anglais).

    python -X utf8 tools/notes/notes.py release [--version 3.9.5] [--date 2026-12-10]
        notes du fichier publié sur CurseForge, selon release-template.md (anglais, puis français)
    python -X utf8 tools/notes/notes.py lua [--check]
        WowForeverOptimizer/UpdateNotes.lua : les notes affichées en jeu après une mise à jour (WhatsNew.lua) ;
        --check : échoue si le fichier n'est pas à jour

Chaque version a les mêmes notes dans les deux langues. Depuis la 3.9.5 elles sont rangées en groupes
(### Important, puis Nouveautés / Améliorations / Corrections ; en anglais New / Improvements / Fixes).
"""
import argparse
import datetime
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
TOC = os.path.join(ROOT, "WowForeverOptimizer", "WowForeverOptimizer.toc")
LUA = os.path.join(ROOT, "WowForeverOptimizer", "UpdateNotes.lua")
TEMPLATE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "release-template.md")
GROUPS = {"fr": ["Important", "Nouveautés", "Améliorations", "Corrections"],
          "en": ["Important", "New", "Improvements", "Fixes"]}
IN_GAME_FROM = (3, 9, 4)   # premières notes gardées dans l'addon
IN_GAME_MAX = 3            # versions gardées dans l'addon (une mise à jour qui en saute deux montre tout)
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
                s.append("-")
        shape[lang] = s
    if shape["fr"] != shape["en"]:
        fail(f"{v} : les notes françaises et anglaises n'ont pas les mêmes groupes et puces")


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
    for k, val in {"version": v, "game": game_version(), "en": en, "fr": fr,
                   "date_en": f"{MONTHS_EN[d.month - 1]} {d.day}, {d.year}",
                   "date_fr": f"{'1er' if d.day == 1 else d.day} {MONTHS_FR[d.month - 1]} {d.year}"}.items():
        page = page.replace("{" + k + "}", val)
    if re.search(r"\{[a-z_]+\}", page):
        fail("modèle : champ inconnu " + re.search(r"\{[a-z_]+\}", page).group(0))
    return page


# ---------------------------------------------------------------------------------------------------------------
GOLD, CODE = "|cffffd100", "|cff8fd3ff"


def wow_text(md):
    """Markdown d'une puce → texte du jeu : gras en or, commandes en bleu clair, « | » doublé (code d'échappement)."""
    t = md.replace("|", "||")
    t = re.sub(r"`([^`]+)`", lambda m: CODE + m.group(1) + "|r", t)
    t = re.sub(r"\*\*([^*]+)\*\*", lambda m: GOLD + m.group(1) + "|r", t)
    t = re.sub(r"(?<![*\w])\*([^*]+)\*(?![*\w])", r"\1", t)
    return t


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def lua_items(body):
    items = []
    for line in body.split("\n"):
        if line.startswith("### "):
            items.append("{ h = " + lua_str(line[4:].strip()) + " }")
        elif line.startswith("- "):
            items.append(lua_str(wow_text(line[2:].strip())))
        elif line.strip():
            items.append("{ p = " + lua_str(wow_text(line.strip())) + " }")
    return items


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
            out += ["      " + i + "," for i in lua_items(body)]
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
            fail("WowForeverOptimizer/UpdateNotes.lua n'est pas à jour : python -X utf8 tools/notes/notes.py lua")
        print("UpdateNotes.lua à jour")
        return
    with open(LUA, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("UpdateNotes.lua écrit :", text.count("\n  { v = "), "version(s)")


if __name__ == "__main__":
    main()
