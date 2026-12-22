#!/usr/bin/env python3
"""Builds de talents qui ont changé chez Method, Warcraft Tavern et WoWSims depuis notre relevé.

Usage : python3 tools/talent_sources/check_sources.py [copie de github.com/wowsims/forever]
Affiche les écarts (le nouveau build de Method est donné prêt à coller) ; n'écrit rien.
"""
import collections, html, os, re, sys, time, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ALPHA = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"


def rows(f):
    for l in open(os.path.join(HERE, f), encoding="utf-8"):
        p = l.strip().split("|")
        if len(p) == 6: yield p


def page(url):
    time.sleep(0.5)
    q = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    return urllib.request.urlopen(q, timeout=40).read().decode("utf-8", "replace")


def method_nodes():
    out = {}
    for l in open(os.path.join(HERE, "method_nodes.txt"), encoding="utf-8"):
        c, _, r = l.strip().partition("=")
        if r: out[c] = sorted(int(x.split(":")[0]) for x in r.split(","))
    return out


def dec_method(nodes, code):
    """« code du jeu;ordre des points » : un caractère par point, rang du nœud (trié) de la classe dans ALPHA"""
    return {str(nodes[ALPHA.index(c)]): n for c, n in collections.Counter(code.split(";")[1]).items()}


def main(argv):
    n, nodes = 0, method_nodes()
    for c, s, title, _, code, url in rows("method.txt"):
        found = re.findall(r'data-talent="([^"]*;[^"]*)"', page(url))
        now = dec_method(nodes[c], found[0]) if found else None
        if now != {a.split(":")[0]: int(a.split(":")[1]) for a in code.split(",")}:
            n += 1; print("Method", c, s, "→", ",".join(f"{a}:{b}" for a, b in now.items()) if now else "build introuvable")
    for c, s, title, _, code, url in rows("warcrafttavern.txt"):
        found = re.findall(r"talent-calculator/[a-z]+/?#\?t=([A-Za-z0-9]+)", html.unescape(page(url)))
        if not found or found[0] != code: n += 1; print("Warcraft Tavern", c, s, "→", found[:1] or "build introuvable")
    if argv:
        for c, s, title, _, code, url in rows("wowsims.txt"):
            p = os.path.join(argv[0], url.split("/master/")[1])
            if not os.path.exists(p) or code not in open(p, encoding="utf-8").read():
                n += 1; print("WoWSims", c, s, title, ": build absent de", url.split("/master/")[1])
    print(n, "build(s) changé(s)")


if __name__ == "__main__":
    main(sys.argv[1:])
