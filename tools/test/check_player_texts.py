"""Textes lus par les joueurs : jamais l'ancien nom de l'addon, jamais le nom d'un autre addon (demandé le 12/12/2026).

FORGEVER se présente seul : nommer l'ancien nom embrouille les joueurs, et nommer les addons dont on s'est inspiré
n'a rien à faire devant eux. Les crédits de licence restent dans FORGEVER/NOTICE.md (obligatoires, non contrôlés ici).

Contrôlés : les traductions (tools/i18n/en.json, chaque phrase affichée y est), les notes de version que voient les
joueurs (en jeu et sur CurseForge, depuis la 3.9.4), le titre et la description du .toc, la description CurseForge,
les textes du Discord, et les chaînes des fichiers Lua de l'addon (hors commentaires). Les noms techniques lus dans
le code (dossier d'un addon pour savoir s'il est chargé, motifs de recherche) passent (ALLOWED).
"""
import glob
import json
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))

# Noms propres, sensibles à la casse : « attune » (commande /wfo attune) ou « tsm » (clé interne) restent permis
NAMES = re.compile(
    r"OneForAll|Polestar|Questie|Auctionator|Baganator|Syndicator|What'?s ?Training|WhatsTraining|TradeSkillMaster"
    r"|\bTSM\b|RareScanner|Hunter'?s ?Field ?Guide|HuntersFieldGuide|ForeverDungeonJournal|LootSparkles|\bAttune\b"
    r"|Forever ?Optimizer|WowForeverOptimizer"
)
# Chaînes Lua jamais affichées : nom d'un dossier d'addon (est-il chargé ? ancien dossier et ses modules) et motifs
# de recherche (boutons de la minicarte, chemins des erreurs) ; sauvegarde de l'ancien journal des donjons (ImportJournal.lua)
# (Cohabitation.lua : le nom exact d'un dossier d'addon, seul dans sa chaîne, sert à savoir s'il est chargé)
ALLOWED = re.compile(r"^(OneForAll|ForeverDungeonJournal(CharacterDB)?|WowForeverOptimizer(_\w+)?"
                     r"|Polestar|Questie|Auctionator|TradeSkillMaster|Baganator|RareScanner|WhatsTraining|HuntersFieldGuide|Syndicator)$|^\^|%|\[")
LUA_TOKENS = re.compile(
    r"--\[(=*)\[.*?\]\1\]|--[^\n]*|\[(=*)\[(.*?)\]\2\]|\"((?:\\.|[^\"\\\n])*)\"|'((?:\\.|[^'\\\n])*)'",
    re.S,
)

problems = []


def report(where, text):
    problems.append(f"{where} : « {text.strip()[:120]} »")


def scan_text(path, text):
    for n, line in enumerate(text.splitlines(), 1):
        if NAMES.search(line):
            report(f"{os.path.relpath(path, ROOT)}:{n}", line)


def read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read()


# Traductions : la phrase française et son anglais
with open(os.path.join(ROOT, "tools", "i18n", "en.json"), encoding="utf-8") as f:
    for fr, en in json.load(f).items():
        for s in (fr, en):
            if NAMES.search(s):
                report("tools/i18n/en.json", s)

# Notes de version que voient les joueurs : en jeu (UpdateNotes.lua) et sur CurseForge, depuis la 3.9.4. Les plus
# anciennes restent l'histoire du projet.
scan_text(os.path.join(ROOT, "FORGEVER", "UpdateNotes.lua"), read(os.path.join(ROOT, "FORGEVER", "UpdateNotes.lua")))
for rel in ("CHANGELOG.md", "CHANGELOG.en.md"):
    path = os.path.join(ROOT, rel)
    keep, out = True, []
    for line in read(path).splitlines():
        m = re.match(r"##\s+(\d+)\.(\d+)\.(\d+)", line)
        if m:
            keep = tuple(int(x) for x in m.groups()) >= (3, 9, 4)
        elif line.startswith("# "):
            keep = False
        out.append(line if keep else "")
    scan_text(path, "\n".join(out))
# Titre et description du .toc
toc = os.path.join(ROOT, "FORGEVER", "FORGEVER.toc")
scan_text(toc, "\n".join(l if re.match(r"##\s*(Title|Notes)", l) else "" for l in read(toc).splitlines()))
# Description de CurseForge (ce qui suit « <!-- description --> » ; avant : notes de travail) et textes du Discord
page = os.path.join(ROOT, "tools", "curseforge", "page.md")
head, _, desc = read(page).partition("<!-- description -->")
scan_text(page, "\n" * head.count("\n") + desc)
for pattern in ("tools/discord/*.md", "tools/discord/*.py"):
    for path in glob.glob(os.path.join(ROOT, pattern)):
        scan_text(path, read(path))

# Chaînes des fichiers Lua (sans les commentaires)
for path in sorted(glob.glob(os.path.join(ROOT, "FORGEVER*", "*.lua"))):
    text = read(path)
    if not NAMES.search(text):
        continue
    for m in LUA_TOKENS.finditer(text):
        s = m.group(3) if m.group(3) is not None else m.group(4) if m.group(4) is not None else m.group(5)
        if s is None or ALLOWED.search(s) or not NAMES.search(s):
            continue
        report(f"{os.path.relpath(path, ROOT)}:{text.count(chr(10), 0, m.start()) + 1}", s)

if problems:
    print("Textes des joueurs : l'ancien nom ou un autre addon est nommé")
    for p in problems:
        print("  " + p)
    sys.exit(1)
print("Textes des joueurs : ni l'ancien nom, ni d'autre addon")
