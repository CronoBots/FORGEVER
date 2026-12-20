"""Génère FORGEVER/BossAbilitiesData.lua : les sorts de chaque boss de donjon et de raid.
Source : les numéros de sorts de l'addon ForeverDungeons de rakfunk_ (Alex Bumbac), licence MIT, tables ns.BOSSES (numéros des
PNJ) et ns.ABILITIES (sorts), relevés par son auteur sur les fiches PNJ de Wowhead Forever. Seuls les numéros sont repris :
nom, icône et texte viennent du jeu, dans la langue du joueur.
Usage : python -I tools/gen_boss_abilities.py <Bosses.lua de ForeverDungeons> [version]"""
import re, sys

src = open(sys.argv[1], encoding="utf-8").read()
version = sys.argv[2] if len(sys.argv) > 2 else "?"
def strip(s):
    """Commentaires Lua retirés, sans toucher aux « -- » écrits dans une chaîne"""
    out, i, n = [], 0, len(s)
    while i < n:
        c = s[i]
        if c == '"':
            j = i + 1
            while j < n and s[j] != '"':
                j += 2 if s[j] == "\\" else 1
            out.append(s[i:j + 1]); i = j + 1
        elif s.startswith("--", i):
            j = s.find("\n", i); i = n if j < 0 else j
        else:
            out.append(c); i += 1
    return "".join(out)
a_at, b_at = src.index("ns.ABILITIES = {"), src.index("ns.BOSSES = {")
def block(start):
    i, depth = src.index("{", start), 0
    for j in range(i, len(src)):
        c = src[j]
        if c == "{": depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0: return src[i + 1:j]
def top_entries(body):
    """[key] = { ... } au premier niveau du corps"""
    out, i = [], 0
    body = strip(body)
    while True:
        m = re.compile(r'\[\s*"([^"]+)"\s*\]\s*=\s*\{').search(body, i)
        if not m: return out
        depth, j = 0, m.end() - 1
        for k in range(j, len(body)):
            if body[k] == "{": depth += 1
            elif body[k] == "}":
                depth -= 1
                if depth == 0: break
        out.append((m.group(1), body[j + 1:k])); i = k + 1
bosses = {}
for inst, body in top_entries(block(b_at)):
    npcs = re.search(r"npcs\s*=\s*\{(.*?)\}", body, re.S)
    for nid, name in re.findall(r'\[(\d+)\]\s*=\s*"([^"]+)"', npcs.group(1) if npcs else ""):
        bosses.setdefault((inst, name), []).append(int(nid))
out, missing, nb, ns_ = {}, [], 0, 0
for inst, body in top_entries(block(a_at)):
    for name, spells in top_entries(body):
        ids = [int(x) for x in re.findall(r"id\s*=\s*(\d+)", spells)]
        npcs = bosses.get((inst, name))
        if not npcs: missing.append(inst + " / " + name); continue
        nb += 1; ns_ += len(ids)
        for n in npcs: out[n] = ids
lines = ["local _, ns = ...", "",
  "-- Fichier généré par tools/gen_boss_abilities.py : ne pas modifier à la main.",
  "-- Sorts des boss : numéros de l'addon ForeverDungeons %s de rakfunk_ (Alex Bumbac, licence MIT), relevés sur les fiches PNJ" % version,
  "-- de Wowhead Forever. Nom, icône et texte : lus dans le jeu, dans ta langue.",
  "-- [PNJ] = « sort sort … », dans l'ordre de la source",
  "ns.BOSS_ABILITIES = {"]
for n in sorted(out): lines.append('  [%d] = "%s",' % (n, " ".join(map(str, out[n]))))
lines.append("}")
open("FORGEVER/BossAbilitiesData.lua", "w", encoding="utf-8", newline="\r\n").write("\n".join(lines) + "\n")
print("boss", nb, "sorts", ns_, "PNJ", len(out), "sans PNJ", len(missing)); print("\n".join(missing[:30]))
