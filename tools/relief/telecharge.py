# Télécharge les fichiers de terrain officiels du jeu (ADT racine des continents) depuis wago.tools, une requête à la fois,
# pour tools/relief/gen.js. Les numéros des fichiers sont dans la table MAID des fichiers WDT des continents.
#
# Usage : python tools/relief/telecharge.py <dossier de sortie> [--tout]
#   sans option : les morceaux déjà présents dans FORGEVER/ReliefData.lua (pour refaire la même grille après une mise à jour) ;
#   --tout      : tous les morceaux de chaque continent (beaucoup plus gros).
# Environ 900 fichiers, 430 Mo. Version du jeu : VERSION ci-dessous (celle de wago.tools, produit wowf).
import os, re, struct, sys, time, urllib.request

VERSION = "1.60.1.71346"
URL = "https://wago.tools/api/casc/%d?version=" + VERSION
WDT = {0: 775971, 1: 782779, 2991: 7198644}  # Royaumes de l'Est, Kalimdor, île de Zephras
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def get(u):
    err = None
    for k in range(4):
        try:
            req = urllib.request.Request(u, headers={"User-Agent": "FORGEVER-relief"})
            return urllib.request.urlopen(req, timeout=90).read()
        except Exception as e:  # (réseau : on réessaie un peu plus tard)
            err = e
            time.sleep(4 * (k + 1))
    print("échec", u, err)
    return None


def maid(b):
    p = 0
    while p + 8 <= len(b):
        tag, n = b[p:p + 4][::-1], struct.unpack_from("<I", b, p + 4)[0]
        if tag == b"MAID":
            ids = struct.unpack_from("<%dI" % (n // 4), b, p + 8)
            return {(i // 8 // 64, i // 8 % 64): ids[i] for i in range(0, len(ids), 8) if ids[i]}
        p += 8 + n
    return {}


def present():
    src = open(os.path.join(ROOT, "FORGEVER", "ReliefData.lua"), encoding="utf8").read()
    out = set()
    for c, body in re.findall(r"\n  \[(\d+)\] = \{(.*?)\n  \},", src, re.S):
        for t in re.findall(r"\[(\d+)\] = \"", body):
            out.add((int(c), int(t) // 64, int(t) % 64))
    return out


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    want = None if "--tout" in sys.argv else present()
    todo = []
    for c, fid in WDT.items():
        for (r, col), i in sorted(maid(get(URL % fid) or b"").items()):
            if want is None or (c, r, col) in want:
                todo.append((c, r, col, i))
    print(len(todo), "fichiers", flush=True)
    size = 0
    for k, (c, r, col, i) in enumerate(todo):
        f = os.path.join(out, "%d_%d_%d.adt" % (c, r, col))
        if os.path.exists(f) and os.path.getsize(f) > 1000:
            continue
        b = get(URL % i)
        if b:
            open(f, "wb").write(b)
            size += len(b)
        if k % 50 == 0:
            print(k, round(size / 1e6), "Mo", flush=True)
        time.sleep(0.15)
    print("fini", round(size / 1e6), "Mo")


if __name__ == "__main__":
    main()
