"""Le jeu fait tourner l'addon en Lua 5.1 : les tests, eux, tournent en Lua 5.4. Ce contrôle refuse dans FORGEVER/
ce qui n'existe qu'à partir de Lua 5.2 (18/12/2026 : table.pack a cassé la page JcJ en jeu sans qu'aucun test le voie)."""
import glob, re, sys
BAD = [(r"\btable\.pack\b", "table.pack"), (r"\btable\.unpack\b", "table.unpack"), (r"\butf8\.", "utf8."),
       (r"\bgoto\s+\w", "goto"), (r"\bmath\.tointeger\b", "math.tointeger"), (r"\bstring\.pack\b", "string.pack"),
       (r"\bmath\.type\b", "math.type")]
def code(line):
    # sans les commentaires ni le contenu des chaînes
    line = re.sub(r"'(?:\\.|[^'\\])*'|\"(?:\\.|[^\"\\])*\"", '""', line)
    return line.split("--", 1)[0]
bad = 0
for f in sorted(glob.glob("FORGEVER*/*.lua")):
    for i, line in enumerate(open(f, encoding="utf-8", errors="replace"), 1):
        c = code(line)
        for pat, name in BAD:
            if re.search(pat, c) and not re.search(r"\bunpack\s+or\s+table\.unpack\b", c):
                print("ÉCHEC  %s:%d : %s n'existe pas dans le Lua 5.1 du jeu" % (f, i, name)); bad += 1
if bad: sys.exit(1)
print("OK     Lua 5.1 : rien de Lua 5.2 ou plus dans l'addon")
