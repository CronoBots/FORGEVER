"""Largeur de chaque caractère des polices de la fenêtre (Inter, FORGEVER/Media/Fonts) -> tools/rendu/largeurs.lua.
Lit les tables cmap (format 4), hhea, hmtx et head du fichier TTF, sans bibliothèque."""
import struct, os
FONTS = {"regular": "Inter-Regular.ttf", "medium": "Inter-Medium.ttf", "bold": "Inter-SemiBold.ttf"}
def tables(b):
    n = struct.unpack(">H", b[4:6])[0]
    t = {}
    for i in range(n):
        tag, _, off, ln = struct.unpack(">4sIII", b[12 + 16 * i:28 + 16 * i])
        t[tag.decode()] = (off, ln)
    return t
def widths(path):
    b = open(path, "rb").read()
    t = tables(b)
    upm = struct.unpack(">H", b[t["head"][0] + 18:t["head"][0] + 20])[0]
    nh = struct.unpack(">H", b[t["hhea"][0] + 34:t["hhea"][0] + 36])[0]
    hm = t["hmtx"][0]
    adv = [struct.unpack(">H", b[hm + 4 * i:hm + 4 * i + 2])[0] for i in range(nh)]
    co = t["cmap"][0]
    nsub = struct.unpack(">H", b[co + 2:co + 4])[0]
    sub = None
    for i in range(nsub):
        pid, eid, off = struct.unpack(">HHI", b[co + 4 + 8 * i:co + 12 + 8 * i])
        if struct.unpack(">H", b[co + off:co + off + 2])[0] == 4 and pid in (0, 3): sub = co + off; break
    seg = struct.unpack(">H", b[sub + 6:sub + 8])[0] // 2
    ends = struct.unpack(">%dH" % seg, b[sub + 14:sub + 14 + 2 * seg])
    starts = struct.unpack(">%dH" % seg, b[sub + 16 + 2 * seg:sub + 16 + 4 * seg])
    deltas = struct.unpack(">%dh" % seg, b[sub + 16 + 4 * seg:sub + 16 + 6 * seg])
    roff_pos = sub + 16 + 6 * seg
    roffs = struct.unpack(">%dH" % seg, b[roff_pos:roff_pos + 2 * seg])
    out = {}
    for cp in list(range(32, 383)) + [0x2013, 0x2014, 0x2019, 0x2026, 0x2022, 0xb7, 0xab, 0xbb, 0x2192, 0x2713, 0x2717, 0x2265, 0x2264, 0xa0, 0x202f]:
        for i in range(seg):
            if starts[i] <= cp <= ends[i]:
                if roffs[i] == 0: g = (cp + deltas[i]) & 0xFFFF
                else:
                    p = roff_pos + 2 * i + roffs[i] + 2 * (cp - starts[i])
                    g = struct.unpack(">H", b[p:p + 2])[0]
                    if g: g = (g + deltas[i]) & 0xFFFF
                if g:
                    out[cp] = round(adv[min(g, nh - 1)] / upm, 4)
                break
    return out
base = "FORGEVER/Media/Fonts/"
lines = ["-- Généré par tools/rendu/largeurs.py : largeur de chaque caractère, en part de la taille de la police", "RENDU_LARGEURS = {"]
for k, f in FONTS.items():
    w = widths(base + f)
    lines.append("  %s = { %s }," % (k, ", ".join("[%d]=%s" % (c, v) for c, v in sorted(w.items()))))
lines.append("}")
open("tools/rendu/largeurs.lua", "w", encoding="utf-8").write("\n".join(lines) + "\n")
print("ok", {k: len(widths(base + f)) for k, f in FONTS.items()})
