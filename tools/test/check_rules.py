#!/usr/bin/env python3
"""Règles d'équipement par classe : l'addon et le site doivent appliquer exactement la même référence.

Référence (WoW classique / Forever) : armes que chaque classe peut manier ET qui lui servent.
Le chasseur peut apprendre les armes de jet, mais elles ne servent ni au Tir automatique ni à ses techniques :
elles sont exclues. Lancer : python3 tools/test/check_rules.py (code de sortie 1 en cas d'écart).
"""
import re, sys, pathlib
ROOT = pathlib.Path(__file__).resolve().parents[2]
# Sous-classes d'arme : 0 hache 1M, 1 hache 2M, 2 arc, 3 fusil, 4 masse 1M, 5 masse 2M, 6 arme d'hast, 7 épée 1M,
# 8 épée 2M, 10 bâton, 13 arme de pugilat, 15 dague, 16 arme de jet, 18 arbalète, 19 baguette
WEAPONS = {
    "WARRIOR": {0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18},
    "PALADIN": {0, 1, 4, 5, 6, 7, 8},
    "HUNTER":  {0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 18},          # pas d'armes de jet (16)
    "ROGUE":   {2, 3, 4, 7, 13, 15, 16, 18},
    "PRIEST":  {4, 10, 15, 19},
    "SHAMAN":  {0, 1, 4, 5, 10, 13, 15},
    "MAGE":    {7, 10, 15, 19},
    "WARLOCK": {7, 10, 15, 19},
    "DRUID":   {4, 5, 10, 13, 15},
}
# Sous-classes d'armure : 0 divers, 1 tissu, 2 cuir, 3 mailles, 4 plaques, 6 bouclier, 7 libram, 8 idole, 9 totem
ARMOR = {
    "WARRIOR": {0, 1, 2, 3, 4, 6}, "PALADIN": {0, 1, 2, 3, 4, 6, 7}, "HUNTER": {0, 1, 2, 3}, "ROGUE": {0, 1, 2},
    "PRIEST": {0, 1}, "SHAMAN": {0, 1, 2, 3, 6, 9}, "MAGE": {0, 1}, "WARLOCK": {0, 1}, "DRUID": {0, 1, 2, 8},
}

def lua_table(src, name):
    body = re.search(r"local %s = \{(.*?)\n\}" % name, src, re.S).group(1)
    return {c: {int(x) for x in re.findall(r"\d+", ids)} for c, ids in re.findall(r"(\w+) = set\{([^}]*)\}", body)}

def js_table(src, name):
    body = re.search(r"const %s = \{(.*?)\n\};" % name, src, re.S).group(1)
    return {c: {int(x) for x in re.findall(r"\d+", ids)} for c, ids in re.findall(r"(\w+): \[([^\]]*)\]", body)}

lua = (ROOT / "WowForeverOptimizer/Items.lua").read_text(encoding="utf-8")
js = (ROOT / "docs/app.js").read_text(encoding="utf-8")
errors = []
for label, ref, a, b in (("armes", WEAPONS, lua_table(lua, "WEAPON_OK"), js_table(js, "WEAPON_OK")),
                         ("armures", ARMOR, lua_table(lua, "ARMOR_OK"), js_table(js, "ARMOR_OK"))):
    for cls, want in ref.items():
        for where, got in (("addon", a.get(cls)), ("site", b.get(cls))):
            if got != want:
                errors.append(f"{label} {cls} ({where}) : en trop {sorted((got or set()) - want)}, manquant {sorted(want - (got or set()))}")
# Le score de l'arme de jet du chasseur doit valoir 0 des deux côtés
if "CLASS_EXCLUDED_LOCS = { HUNTER = { INVTYPE_THROWN = true } }" not in (ROOT / "WowForeverOptimizer/Data.lua").read_text(encoding="utf-8"):
    errors.append("addon : règle « arme de jet du chasseur = 0 » absente de Data.lua")
if 'item.inventory_type === "THROWN" && String(profKey).startsWith("HUNTER")' not in js:
    errors.append("site : règle « arme de jet du chasseur = 0 » absente de scoreItem")
print("\n".join(errors) if errors else "Règles d'équipement : addon et site conformes à la référence (9 classes).")
sys.exit(1 if errors else 0)
