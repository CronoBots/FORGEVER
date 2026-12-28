"""Place réelle des boss de donjon, lue dans cMaNGOS classic-db (GPL-3.0, github.com/cmangos/classic-db) : table « creature »
(et « creature_spawn_entry » pour les apparitions au choix), plus les boss qu'un script fait apparaître (tables dbscripts_*,
commande 10). Écrit tools/donjon/boss_places.tsv : boss, carte, x, y, z du serveur, origine (spawn ou script).
tools/gen_donjon_cartes.lua le reprend pour les boss que les plans ne placent pas (il écrit d'abord la liste des boss voulus,
tools/donjon/boss_ids.txt).
Usage : python -I -X utf8 tools/gen_boss_places.py <ClassicDB_1_12_1_*.sql.gz>
"""
import sys, gzip, re
want = {int(x) for x in open("tools/donjon/boss_ids.txt", encoding="utf8").read().split()}
cols, cur, ins = {}, None, None
spawn, alt, script = [], {}, []
for line in gzip.open(sys.argv[1], "rt", encoding="utf8", errors="replace"):
    m = re.match(r"CREATE TABLE `(\w+)` \(", line)
    if m:
        cur = m[1]; cols[cur] = []; continue
    if cur:
        m = re.match(r"\s+`(\w+)`", line)
        if m: cols[cur].append(m[1])
        elif line.startswith(")"): cur = None
        continue
    m = re.match(r"INSERT INTO `(\w+)`", line)
    if m: ins = m[1]
    if ins and (m or line.startswith("(")) and (ins in ("creature", "creature_spawn_entry") or ins.startswith("dbscripts_")):
        c = cols.get(ins, [])
        for t in re.findall(r"\(([^()]*)\)", line):
            v = [x.strip() for x in t.split(",")]
            try:
                if ins == "creature":
                    spawn.append((int(v[c.index("guid")]), int(v[c.index("id")]), int(v[c.index("map")]),
                                  float(v[c.index("position_x")]), float(v[c.index("position_y")]), float(v[c.index("position_z")])))
                elif ins == "creature_spawn_entry":
                    alt.setdefault(int(v[0]), []).append(int(v[1]))
                elif int(v[c.index("command")]) == 10 and int(v[c.index("datalong")]) in want:
                    script.append((int(v[c.index("datalong")]), float(v[c.index("x")]), float(v[c.index("y")]), float(v[c.index("z")])))
            except (ValueError, IndexError):
                pass
    if line.rstrip().endswith(";"): ins = None
out = set()
for g, i, mp, x, y, z in spawn:
    for npc in ([i] if i else alt.get(g, [])):
        if npc in want: out.add((npc, mp, round(x, 1), round(y, 1), round(z, 1), "spawn"))
# (un script ne dit pas la carte : -1, le générateur ne garde la place que si elle tombe dans le plan du donjon)
for npc, x, y, z in script:
    if x or y: out.add((npc, -1, round(x, 1), round(y, 1), round(z, 1), "script"))
with open("tools/donjon/boss_places.tsv", "w", encoding="utf8", newline="\n") as h:
    h.write("# cMaNGOS classic-db (GPL-3.0) : boss\tcarte\tx\ty\tz\torigine. Généré par tools/gen_boss_places.py.\n")
    for r in sorted(out): h.write("\t".join(str(x) for x in r) + "\n")
print(len(out), "places pour", len({r[0] for r in out}), "boss sur", len(want))
