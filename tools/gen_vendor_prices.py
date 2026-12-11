"""Prix des marchands que le jeu connaît d'avance -> FORGEVER/PrixMarchandsData.lua

Deux listes, à l'unité et en pièces de cuivre :
  * fournitures de métier que les marchands ont toujours (fils, teintures, fioles, catalyseurs, épices…) ;
  * recettes vendues par un marchand (RecipesData.lua, source « v »).
Source : table ItemSparse du client Forever (wago.tools, produit « wowf » : BuyPrice, VendorStackCount).
Usage : python tools/gen_vendor_prices.py ItemSparse.csv
"""
import csv, re, sys

STAPLES = [159, 1179, 1205, 1645, 1708, 2320, 2321, 2324, 2325, 2594, 2604, 2605, 2678, 2692, 2880, 3371, 3372, 3466, 3713, 3857,
           4289, 4291, 4340, 4341, 4342, 4399, 4400, 4470, 6217, 6260, 6261, 6530, 8343, 8766, 8925, 10290, 10647, 10648, 11291,
           14341, 18256, 18567]
price = {}
for r in csv.DictReader(open(sys.argv[1], encoding="utf8")):
    p = int(r["BuyPrice"]) / max(1, int(r["VendorStackCount"] or 1))
    if p > 0:
        price[int(r["ID"])] = max(1, round(p))
books = set()
for line in open("FORGEVER/RecipesData.lua", encoding="utf8"):
    m = re.match(r'\s*"([^"]*)",', line)
    f = m and m.group(1).split("|")
    if f and len(f) > 5 and "v" in f[4] and f[3] and int(f[3]) in price:
        books.add(int(f[3]))
missing = [i for i in STAPLES if i not in price]
assert not missing, missing


def rows(ids):
    out, cur = [], "  "
    for i in sorted(ids):
        w = f"{i}:{price[i]} "
        if len(cur) + len(w) > 150:
            out.append(cur.rstrip()); cur = "  "
        cur += w
    return "\n".join(out + [cur.rstrip()])


open("FORGEVER/PrixMarchandsData.lua", "w", encoding="utf8", newline="\n").write(f"""local _, ns = ...

-- Prix de base des marchands, à l'unité et en pièces de cuivre, en attendant celui d'un marchand visité : « objet:prix ».
-- D'abord les fournitures de métier qu'ils ont toujours, puis les recettes qu'ils vendent.
-- Source : table ItemSparse du client WoW Forever (wago.tools, produit « wowf »). 37 des 42 fournitures revues en jeu le
-- 11/12/2026 : les mêmes prix, à la remise de réputation près.
-- Généré par tools/gen_vendor_prices.py. Ne pas modifier à la main.
ns.VENDOR_PRICES = [[
{rows(STAPLES)}
]]
ns.VENDOR_BOOKS = [[
{rows(books)}
]]
""")
print(len(STAPLES), "fournitures,", len(books), "recettes")
