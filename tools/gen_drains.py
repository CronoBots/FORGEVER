# Sorts de classe qui retirent de la vie ou du mana petit à petit → FORGEVER/DrainsData.lua (ConfortDrains.lua).
# Source : tables du jeu Forever (wago.tools, product=wowf). Usage : python tools/gen_drains.py [dossier des CSV déjà pris]
import collections, csv, io, json, os, sys, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def rows(table):
    if len(sys.argv) > 1:
        text = open(os.path.join(sys.argv[1], table + ".csv"), encoding="utf8").read()
    else:
        req = urllib.request.Request(f"https://wago.tools/db2/{table}/csv?product=wowf", headers={"User-Agent": "Mozilla/5.0"})
        text = urllib.request.urlopen(req, timeout=120).read().decode("utf8")
    return csv.DictReader(io.StringIO(text))


if len(sys.argv) > 1:
    build = open(os.path.join(sys.argv[1], "BUILD.txt"), encoding="utf8").read().split()[0]
else:
    req = urllib.request.Request("https://wago.tools/api/builds/wowf/latest", headers={"User-Agent": "Mozilla/5.0"})
    build = json.load(urllib.request.urlopen(req, timeout=120))["version"]
name = {r["ID"]: r["Name_lang"] for r in rows("SpellName")}
length = {r["ID"]: int(r["Duration"]) for r in rows("SpellDuration")}
misc = {r["SpellID"]: r for r in rows("SpellMisc") if r["DifficultyID"] == "0"}
classes = collections.defaultdict(int)
for r in rows("SkillLineAbility"):
    if int(r["ClassMask"]) > 0:
        classes[r["Spell"]] |= int(r["ClassMask"])
KIND = {"3": "h", "53": "h", "64": "m"}  # dégâts réguliers, vie drainée, mana drainé
CHANNEL = {"Mind Flay", "Starshards", "Drain Life", "Drain Mana", "Drain Soul", "Wrack"}
FINISH = {"Rupture", "Rip"}  # leur force dépend des points de combo
fams, out = {}, collections.defaultdict(list)
for r in rows("SpellEffect"):
    s, kind = r["SpellID"], KIND.get(r["EffectAura"])
    if not (kind and s in classes and r["DifficultyID"] == "0" and r["Effect"] == "6" and r["ImplicitTarget_0"] == "6"):
        continue
    n, base, period = name.get(s, ""), float(r["EffectBasePointsF"]), int(r["EffectAuraPeriod"])
    dur = length.get(misc[s]["DurationIndex"], 0) if s in misc else 0
    if "Dummy" in n or "Trap" in n or base <= 0 or period <= 0 or dur <= 0:
        continue
    flag = "c" if n in CHANNEL else "f" if n in FINISH else ""
    out[int(s)].append(f'{{ {fams.setdefault(n, len(fams) + 1)}, "{kind}", {base:g}, {period / 1000:g}, {dur / 1000:g}, "{flag}" }}')
with open(os.path.join(ROOT, "FORGEVER", "DrainsData.lua"), "w", encoding="utf8", newline="\n") as f:
    f.write("local ADDON, ns = ...\n-- Fichier généré par tools/gen_drains.py (tables du jeu Forever, wago.tools, build " + build + ") : ne pas modifier à la main\n")
    f.write('-- [sort] = { { famille, "h" vie ou "m" mana, par coup, secondes entre deux coups, durée, "c" canalisé · "f" coup de grâce } }\n')
    f.write("ns.DRAINS = {\n" + "".join(f"  [{k}] = {{ {', '.join(v)} }},\n" for k, v in sorted(out.items())) + "}\n")
print(len(out), "sorts,", len(fams), "familles")
