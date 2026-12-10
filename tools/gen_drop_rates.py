# Chances de butin des boss : tools/drop_rates/wowhead_forever.txt -> FORGEVER/DropRatesData.lua
# Le relevé vient de Wowhead Forever (onglet Butin de chaque PNJ : nombre de fois où l'objet est tombé sur le nombre de
# victoires relevées). Seuls les objets de la base de l'addon (ItemsData.lua, source « d: » d'un boss) y figurent.
# Usage : python -X utf8 tools/gen_drop_rates.py
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "tools", "drop_rates", "wowhead_forever.txt")
OUT = os.path.join(ROOT, "FORGEVER", "DropRatesData.lua")


def main():
    head, rows = [], {}
    for line in open(SRC, encoding="utf-8"):
        line = line.strip()
        if not line:
            continue
        if line.startswith("#"):
            head.append(line.lstrip("# ").strip())
            continue
        m = re.match(r"^(\d+)\|(\d+)\|(.*)$", line)
        if not m:
            sys.exit("ligne illisible : " + line)
        npc, kills, items = int(m.group(1)), int(m.group(2)), m.group(3).strip()
        pairs = []
        for part in filter(None, items.split(",")):
            pm = re.match(r"^(\d+):(\d+)$", part.strip())
            if not pm:
                sys.exit("objet illisible : %s (pnj %d)" % (part, npc))
            item, count = int(pm.group(1)), int(pm.group(2))
            if kills <= 0 or count <= 0 or count > kills:
                continue
            pairs.append((item, count))
        if kills > 0 and pairs:
            rows[npc] = (kills, sorted(pairs))
    date = next((h[h.lower().find("relevé du"):] for h in head if "relevé du" in h.lower()), "")
    out = [
        "local ADDON, ns = ...",
        "-- Chances de butin des boss de donjons et de raids : [pnj] = \"victoires|objet:fois,objet:fois…\" (objets de la base",
        "-- de l'addon seulement). Source : Wowhead Forever, onglet Butin de chaque PNJ (https://www.wowhead.com/forever/npc=<id>),",
        "-- %s. Généré par tools/gen_drop_rates.py depuis tools/drop_rates/wowhead_forever.txt. Ne pas modifier à la main." % (date or "relevé"),
        "ns.DROP_RATES = {",
    ]
    for npc in sorted(rows):
        kills, pairs = rows[npc]
        out.append('  [%d] = "%d|%s",' % (npc, kills, ",".join("%d:%d" % p for p in pairs)))
    out.append("}")
    open(OUT, "w", encoding="utf-8", newline="\r\n").write("\n".join(out) + "\n")
    print("%d boss, %d objets -> %s" % (len(rows), sum(len(r[1]) for r in rows.values()), os.path.relpath(OUT, ROOT)))


if __name__ == "__main__":
    main()
