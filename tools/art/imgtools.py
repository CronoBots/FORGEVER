"""Outils image sans dépendance : lecture PNG (8 bits, RGB/RGBA), lecture/écriture TGA 32 bits, écriture PNG."""
import struct, zlib


def read_png(path):
    data = open(path, "rb").read()
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    pos, idat, w = 8, b"", None
    while pos < len(data):
        ln, typ = struct.unpack(">I4s", data[pos:pos + 8])
        chunk = data[pos + 8:pos + 8 + ln]
        if typ == b"IHDR":
            w, h, depth, ctype, _, _, inter = struct.unpack(">IIBBBBB", chunk)
            assert depth == 8 and ctype in (2, 6) and inter == 0, (depth, ctype, inter)
        elif typ == b"IDAT":
            idat += chunk
        pos += 12 + ln
    bpp = 3 if ctype == 2 else 4
    raw = zlib.decompress(idat)
    stride = w * bpp
    out = bytearray(h * stride)
    prev = bytearray(stride)
    i = 0
    for y in range(h):
        f = raw[i]; i += 1
        line = bytearray(raw[i:i + stride]); i += stride
        if f == 1:
            for x in range(bpp, stride): line[x] = (line[x] + line[x - bpp]) & 255
        elif f == 2:
            for x in range(stride): line[x] = (line[x] + prev[x]) & 255
        elif f == 3:
            for x in range(stride):
                a = line[x - bpp] if x >= bpp else 0
                line[x] = (line[x] + ((a + prev[x]) >> 1)) & 255
        elif f == 4:
            for x in range(stride):
                a = line[x - bpp] if x >= bpp else 0
                b = prev[x]; c = prev[x - bpp] if x >= bpp else 0
                p = a + b - c; pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[x] = (line[x] + pr) & 255
        out[y * stride:(y + 1) * stride] = line
        prev = line
    px = []
    for y in range(h):
        row = []
        for x in range(w):
            o = y * stride + x * bpp
            row.append((out[o], out[o + 1], out[o + 2], out[o + 3] if bpp == 4 else 255))
        px.append(row)
    return w, h, px


def read_tga(path):
    d = open(path, "rb").read()
    idlen, cmap, itype = d[0], d[1], d[2]
    w, h = struct.unpack("<HH", d[12:16]); bits, desc = d[16], d[17]
    assert itype == 2 and bits == 32, (itype, bits)
    o = 18 + idlen
    px = [[None] * w for _ in range(h)]
    top = bool(desc & 0x20)
    for r in range(h):
        y = r if top else h - 1 - r
        for x in range(w):
            b, g, rr, a = d[o:o + 4]; o += 4
            px[y][x] = (rr, g, b, a)
    return w, h, px, desc


def write_tga(path, w, h, px):
    hdr = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x08)
    body = bytearray()
    for y in range(h - 1, -1, -1):  # origine en bas à gauche
        for x in range(w):
            r, g, b, a = px[y][x]
            body += bytes((b, g, r, a))
    open(path, "wb").write(hdr + body)


def write_png(path, w, h, px, bg=None):
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        for x in range(w):
            r, g, b, a = px[y][x]
            if bg:
                k = a / 255
                r, g, b, a = (round(r * k + bg[0] * (1 - k)), round(g * k + bg[1] * (1 - k)), round(b * k + bg[2] * (1 - k)), 255)
            raw += bytes((r, g, b, a))
    def chunk(t, c):
        return struct.pack(">I", len(c)) + t + c + struct.pack(">I", zlib.crc32(t + c) & 0xffffffff)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    open(path, "wb").write(png)


def scale(px, sw, sh, dw, dh):
    """Réduction par moyenne de surface (couleurs pondérées par l'alpha)."""
    out = []
    fx, fy = sw / dw, sh / dh
    for oy in range(dh):
        y0, y1 = oy * fy, (oy + 1) * fy
        row = []
        for ox in range(dw):
            x0, x1 = ox * fx, (ox + 1) * fx
            sr = sg = sb = sa = wt = 0.0
            for y in range(int(y0), min(sh, int(y1 + 0.9999))):
                wy = min(y + 1, y1) - max(y, y0)
                if wy <= 0: continue
                prow = px[y]
                for x in range(int(x0), min(sw, int(x1 + 0.9999))):
                    wx = min(x + 1, x1) - max(x, x0)
                    if wx <= 0: continue
                    k = wx * wy
                    r, g, b, a = prow[x]
                    ka = k * a
                    sr += r * ka; sg += g * ka; sb += b * ka; sa += ka; wt += k
            if sa > 0:
                row.append((round(sr / sa), round(sg / sa), round(sb / sa), round(sa / wt)))
            else:
                row.append((0, 0, 0, 0))
        out.append(row)
    return out
