# -*- coding: utf-8 -*-
"""Chez qui s'achète ce qui demande une réputation, et contre quoi (01/01/2027, « pas de guide ? le suivi n'indique rien »).

Écrit ns.REP_SELLERS et ns.REP_SOLD à la fin de FORGEVER/RepReqsData.lua (entre ses deux marques ; le reste du fichier
n'est pas touché). Source : forever.warcraftdb.com, API publique (fiche du PNJ : sa place ; onglet « sells » : ses objets
et leur prix). Les intendants sont ceux de ReputationsData.lua, plus EXTRA. Aucune donnée inventée : un objet qu'on n'a vu
chez personne n'est pas écrit.

Usage : python tools/gen_rep_vendeurs.py
"""
import collections, concurrent.futures as cf, json, os, re, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
U = "https://forever.warcraftdb.com/api/data/node/"
BEGIN, END = "-- <vendeurs>", "-- </vendeurs>"
EXTRA = {2819: [266861]}  # (Les Guetteurs : Nelanna Keeneye, devant les profondeurs des Saisons)
SIDE = {10856: "H", 10857: "A"}  # (Aube d'argent : le Rempart est aux Hordeux, le camp du Noroît à l'Alliance)
BATTLEGROUND = {1459, 1460, 1461}


def get(path):
    for _ in range(3):
        try:
            return json.loads(urllib.request.urlopen(urllib.request.Request(U + path, headers={"User-Agent": "addon-data-check"}), timeout=30).read())
        except Exception:
            pass
    return {}


def main():
    req_path = os.path.join(ROOT, "FORGEVER", "RepReqsData.lua")
    text = open(req_path, encoding="utf8", newline="").read()
    nl = "\r\n" if "\r\n" in text else "\n"
    head = text.split(BEGIN)[0].rstrip("\r\n")
    wanted = {int(a): b for a, b in re.findall(r"\[(\d+)\] = \"([\d:,]+)\"", head)}
    npcs = {}
    for line in open(os.path.join(ROOT, "FORGEVER_Quetes", "ReputationsData.lua"), encoding="utf8"):
        m = re.match(r"\s*\{ id = (\d+), en = \"[^\"]+\"(?:, side = \"([AH])\")?(, st = 0)?", line)
        if not m or m[3]:
            continue
        for n, mp, x, y, en in re.findall(r"\{ (\d+), (\d+), ([\d.]+), ([\d.]+), \"([^\"]+)\" \}", line):
            npcs[int(n)] = (int(m[1]), m[2], int(mp), float(x), float(y), en)
    for f, l in EXTRA.items():
        for n in l:
            npcs.setdefault(n, (f, None, 0, 0, 0, None))

    def one(n):
        return n, get("npc/%d" % n), get("npc/%d/tab/sells" % n)

    sellers, sold = {}, collections.defaultdict(list)
    with cf.ThreadPoolExecutor(6) as pool:
        for n, d, s in pool.map(one, sorted(npcs)):
            f, side, mp, x, y, en = npcs[n]
            pos = re.findall(r'"ui_map_id": ?(\d+), ?"u": ?([\d.]+), ?"v": ?([\d.]+)', json.dumps(d.get("extra", {})))
            if not mp and pos:
                mp, x, y = int(pos[0][0]), round(float(pos[0][1]) * 100, 1), round(float(pos[0][2]) * 100, 1)
            en = (d.get("data") or {}).get("name") or en
            if not mp or mp in BATTLEGROUND or not en:
                continue
            sellers[n] = (f, SIDE.get(n) or side or "", mp, x, y, en)
            for r in s.get("rows", []):
                if r["item_id"] in wanted:
                    c = r.get("cost") or {}
                    toks = c.get("tokens") or []
                    cost = "" if any(t["kind"] != "item" for t in toks) else ",".join("%d*%d" % (t["id"], t["quantity"]) for t in toks)
                    sold[r["item_id"]].append((n, c.get("money") or 0 if not toks or cost else 0, cost))
    out = [BEGIN + " (tools/gen_rep_vendeurs.py, d'après forever.warcraftdb.com)",
           "-- Intendants : [pnj] = { faction, camp (\"\" les deux), carte, x, y, nom anglais }",
           "ns.REP_SELLERS = {"]
    for n, v in sorted(sellers.items()):
        out.append('  [%d] = { %d, "%s", %d, %g, %g, "%s" },' % ((n,) + v))
    out += ["}", "-- Ce qu'ils vendent : [objet] = \"pnj,pnj…|prix en cuivre|objet*nombre,…\" (sans prix : pas encore vu)", "ns.REP_SOLD = {"]
    for i, l in sorted(sold.items()):
        l = [x for x in l if x[0] in sellers]
        if l:
            out.append('  [%d] = "%s|%s|%s",' % (i, ",".join(str(x[0]) for x in l), l[0][1] or "", l[0][2]))
    out += ["}", END, ""]
    open(req_path, "w", encoding="utf8", newline="").write(head + nl + nl.join(out))
    print(len(sellers), "intendants,", len(sold), "objets sur", len(wanted))


if __name__ == "__main__":
    main()
