"""Génère FORGEVER_Familiers/FamiliersData.lua : familles de familiers, techniques et leurs rangs, bêtes qui les enseignent,
bêtes rares, maîtres des familiers (page Persos › Familiers).

Source : addon OneForAll - Forever (Smoergi, GPL-3.0-or-later) : Data/HunterPets.lua, HunterPetTames.lua,
HunterPetSpells.lua, PetTrainers.lua (familles et techniques d'après wow-petopia.com/forever, positions QuestieDB),
textes français de Locales/frFR.lua, noms français des bêtes de Locales/Names_frFR.lua (QuestieDB l10n, GPL-3).
Usage : python tools/gen_pet_catalog.py [dossier de OneForAll]
"""
import re
import sys
from pathlib import Path

OFA = Path(sys.argv[1] if len(sys.argv) > 1 else
           r"C:/Users/vince/Documents/WOWFOREVER_sources/OneForAll-6.19.1")
OUT = Path(__file__).resolve().parent.parent / "FORGEVER_Familiers" / "FamiliersData.lua"

# Zones sans numéro de carte dans les données : numéro de zone du jeu (nom dans la langue du jeu, ns.ZoneName)
ZONE_AREA = {
    "Blackfathom Deeps": 719, "Zul'Gurub": 1977, "Razorfen Kraul": 491, "Uldaman": 1337, "Ruins of Lordaeron": 16611,
    "Excavation Site: Wetlands": 16732, "Desolace": 405, "Wailing Caverns": 718, "Dustwallow Marsh": 15,
    "The Temple of Atal'Hakkar": 1477, "Shadowfang Keep": 209, "Blackrock Spire": 1583, "Blackrock Depths": 1584,
    "Winterspring": 618, "The Drowned City": 16550, "The Barrens": 17, "Scarlet Monastery": 796, "Darkshore": 148,
    "Western Plaguelands": 28, "Tanaris": 440, "Shaper's Terrace": 16667, "Maraudon": 2100, "Badlands": 3,
    "Alcaz Prison": 16620,
}
ROLE = {"Offense": "o", "Defense": "d", "General": "g"}


def q(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ") + '"'


def lua_table(path, name):
    """Texte du tableau « name = { ... } » (accolades équilibrées)."""
    src = path.read_text(encoding="utf8")
    i = src.index(name + " = {") + len(name) + 3
    depth, j = 0, i
    while True:
        c = src[j]
        if c == '"':
            j += 1
            while src[j] != '"':
                j += 2 if src[j] == "\\" else 1
        elif c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return src[i:j + 1]
        j += 1


def parse(s):
    """Petit lecteur de tableaux Lua (chaînes, nombres, tableaux, clés nommées ou [n] / ["x"])."""
    pos = 0

    def ws():
        nonlocal pos
        while pos < len(s):
            if s[pos] in " \t\r\n,;":
                pos += 1
            elif s.startswith("--", pos):
                while pos < len(s) and s[pos] != "\n":
                    pos += 1
            else:
                break

    def value():
        nonlocal pos
        ws()
        c = s[pos]
        if c == "{":
            pos += 1
            arr, dic = [], {}
            while True:
                ws()
                if s[pos] == "}":
                    pos += 1
                    return dic if dic and not arr else (arr if not dic else {**{i + 1: v for i, v in enumerate(arr)}, **dic})
                m = re.compile(r"([A-Za-z_]\w*)\s*=(?!=)").match(s, pos)
                if m:
                    pos = m.end()
                    dic[m.group(1)] = value()
                    continue
                if s[pos] == "[":
                    pos += 1
                    k = value()
                    ws()
                    pos += 1  # ]
                    ws()
                    pos += 1  # =
                    dic[k] = value()
                    continue
                arr.append(value())
        if c == '"':
            pos += 1
            out = []
            while s[pos] != '"':
                if s[pos] == "\\":
                    out.append(s[pos + 1])
                    pos += 2
                else:
                    out.append(s[pos])
                    pos += 1
            pos += 1
            return "".join(out)
        m = re.compile(r"-?\d+(?:\.\d+)?").match(s, pos)
        if m:
            pos = m.end()
            t = m.group(0)
            return float(t) if "." in t else int(t)
        m = re.compile(r"true|false|nil").match(s, pos)
        pos = m.end()
        return {"true": True, "false": False, "nil": None}[m.group(0)]

    return value()


def locale(path, marker):
    src = path.read_text(encoding="utf8")
    src = src[src.index(marker):]
    out = {}
    for k, v in re.findall(r'\[\s*"((?:[^"\\]|\\.)*)"\s*\]\s*=\s*"((?:[^"\\]|\\.)*)"', src):
        out[k.replace('\\"', '"')] = v.replace('\\"', '"')
    return out


FR = locale(OFA / "Locales" / "frFR.lua", "FLT.LOCALES.frFR")
# Textes que OneForAll ne traduit pas (les nombres dans le même ordre que l'anglais)
FR.update({
    "Emits a piercing shriek, inflicting %s to %s Nature damage and increasing the casting time of all spells by %s%% for %s sec.":
        "Pousse un cri perçant qui inflige %s à %s points de dégâts de Nature et augmente le temps d'incantation de tous les sorts de %s%% pendant %s s.",
    "Emits a piercing shriek, inflicting Nature damage and increasing the casting time of all spells by %s%% for %s sec.":
        "Pousse un cri perçant qui inflige des dégâts de Nature et augmente le temps d'incantation de tous les sorts de %s%% pendant %s s.",
    "The wolf howls, increasing the melee attack power of all party or raid members within %s yards by %s.  Lasts %s min.":
        "Le loup hurle : les membres du groupe ou du raid à moins de %s mètres gagnent %s de puissance d'attaque en mêlée. Dure %s min.",
    "The wolf howls, increasing the melee attack power of all party or raid members within %s yards by %s to %s.  Lasts %s min.":
        "Le loup hurle : les membres du groupe ou du raid à moins de %s mètres gagnent %s à %s de puissance d'attaque en mêlée. Dure %s min.",
    "The wolf howls, increasing the melee attack power of all party or raid members within %s yards.  Lasts %s min.":
        "Le loup hurle : les membres du groupe ou du raid à moins de %s mètres gagnent de la puissance d'attaque en mêlée. Dure %s min.",
})
NAMES_FR = locale(OFA / "Locales" / "Names_frFR.lua", "FLT.NAME_LOCALES.frFR")
NUM = re.compile(r"\d+(?:\.\d+)?")


def fr_text(en):
    """Texte français : celui de OneForAll, tel quel ou par modèle (les nombres remplacés par %s)."""
    if not en:
        return ""
    if en in FR:
        return FR[en]
    nums = NUM.findall(en)
    tpl = NUM.sub("%s", en.replace("%", "%%"))
    t = FR.get(tpl)
    if t is None:
        return en
    out, k = [], 0
    for part in re.split(r"(%s|%%)", t):
        if part == "%s":
            out.append(nums[k] if k < len(nums) else "")
            k += 1
        elif part == "%%":
            out.append("%")
        else:
            out.append(part)
    return "".join(out)


def both(en):
    return q(fr_text(en) + "|" + en)


def where(b):
    """{ pnj, niveau, carte, x, y, zone, « nom anglais » } ; zone = numéro de zone si pas de carte."""
    zone = re.sub(r"\s*\((Dungeon|Raid)\)$", "", b.get("zone", ""))
    area = 0 if b.get("mapID") else ZONE_AREA.get(zone, 0)
    return [b.get("npcID", 0), q(str(b.get("level", ""))), b.get("mapID", 0), b.get("x", 0), b.get("y", 0), area, q(b["name"])]


# Points absents de la source, lus dans la table SkillLineAbility du client (wago.tools, wowf, 23/12/2026) ; les autres
# techniques propres à Forever y sont à 0 : gratuites
COST = {"Dismember": 1, "Sonic Blast": 1, "Trickster's Dance": 10}


def main():
    pets = OFA / "Data" / "HunterPets.lua"
    tames = OFA / "Data" / "HunterPetTames.lua"
    fams = parse(lua_table(pets, "FLT.PET_FAMILIES"))
    abis = parse(lua_table(pets, "FLT.PET_ABILITIES"))
    rares = parse(lua_table(pets, "FLT.PET_RARES"))
    t_extra = parse(lua_table(tames, "FLT.PET_TAMES_EXTRA"))
    a_extra = parse(lua_table(tames, "FLT.PET_TEACHERS_EXTRA"))
    spells = parse(lua_table(OFA / "Data" / "HunterPetSpells.lua", "FLT.PET_TEACH_SPELLS"))
    trainers = parse(lua_table(OFA / "Data" / "PetTrainers.lua", "FLT.PET_TRAINERS"))
    rank_spell = {}
    for sid, (name, rank) in spells.items():
        rank_spell.setdefault(name, {})[rank] = sid
    # Explosion sonique : rangs absents de la liste de OneForAll (infobulles de Wowhead Forever, 20/12/2026)
    for r, sid in enumerate((1264483, 1264484, 1264486, 1264487, 1264488), 1):
        rank_spell.setdefault("Sonic Blast", {}).setdefault(r, sid)
    npcs = {}
    out = [
        'local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Familiers : la table partagée de FORGEVER, Data.lua)',
        "",
        "-- Familiers du chasseur (page Persos › Familiers). Généré par tools/gen_pet_catalog.py : ne pas modifier à la main.",
        "-- Source : OneForAll - Forever (Smoergi, GPL-3.0-or-later) d'après wow-petopia.com/forever et QuestieDB (GPL-3).",
        "-- Bête : { pnj, niveau, carte, x, y, zone (sans carte), nom anglais } ; texte « français|anglais ».",
        "-- Famille : { nom, icône, rôle (o attaque · d défense · g général), régime, techniques sauvages, techniques du maître,",
        "--   « vie,armure,dégâts », pas encore confirmée, t = bêtes à apprivoiser }",
        "ns.PET_FAMILIES = {",
    ]
    for f in fams:
        seen, tl = set(), []
        for b in list(f.get("tames", [])) + list(t_extra.get(f["name"], [])):
            if b.get("npcID") and b["npcID"] not in seen:
                seen.add(b["npcID"])
                npcs[b["npcID"]] = b["name"]
                tl.append("{ " + ", ".join(str(x) for x in where(b)) + " }")
        m = f.get("modifiers", {})
        unconf = "not confirmed" in f.get("note", "")
        out.append("  { " + ", ".join([q(f["name"]), q(f.get("icon", "")), q(ROLE.get(f.get("role"), "g")),
                                        q(",".join(f.get("diet", []))), q(",".join(f.get("abilities", []))),
                                        q(",".join(f.get("trainer", []))),
                                        q(",".join([m.get("health", "1"), m.get("armor", "1"), m.get("damage", "1")])),
                                        "true" if unconf else "false"]) + ",")
        out.append("    t = { " + ", ".join(tl) + " } },")
    out.append("}")
    out.append("-- Technique : { nom, icône, w (bête sauvage) | t (maître), familles (« * » toutes), effet, r = rangs }")
    out.append("-- Rang : { niveau, points d'apprentissage, texte, sort, f = bêtes qui l'enseignent (+ famille) }")
    out.append("ns.PET_ABILITIES = {")
    for a in abis:
        fl = a.get("families", [])
        fam = "*" if fl == ["All families"] else ",".join(fl)
        rl = []
        extra = a_extra.get(a["name"], {})
        for r in a.get("ranks", []):
            seen, fr_ = set(), []
            for b in list(r.get("learnFrom", [])) + list(extra.get(r["rank"], [])):
                if b.get("npcID") and b["npcID"] not in seen:
                    seen.add(b["npcID"])
                    npcs[b["npcID"]] = b["name"]
                    fr_.append("{ " + ", ".join(str(x) for x in where(b)) + ", " + q(b.get("family", "")) + " }")
            sid = rank_spell.get(a["name"], {}).get(r["rank"], 0)
            rl.append("{ " + ", ".join([str(r.get("level", 0)), str(r.get("tp", 0) or COST.get(a["name"], 0)), both(r.get("desc", "")), str(sid)])
                      + ", f = { " + ", ".join(fr_) + " } }")
        out.append("  { " + ", ".join([q(a["name"]), q(a.get("icon", "")), q("t" if a.get("source") == "trainer" else "w"),
                                        q(fam), both(a.get("effect", ""))]) + ",")
        out.append("    r = { " + ", ".join(rl) + " } },")
    out.append("}")
    out.append("-- Bête rare : { pnj, niveau, carte, x, y, zone, nom anglais, famille, vitesse d'attaque (0 inconnue), pourquoi }")
    out.append("ns.PET_RARES = {")
    for b in rares:
        npcs[b["npcID"]] = b["name"]
        out.append("  { " + ", ".join(str(x) for x in where(b)) + ", " + q(b.get("family", "")) + ", "
                   + str(b.get("speed", 0)) + ", " + both(b.get("why", "")) + " },")
    out.append("}")
    out.append("-- Maîtres des familiers : { pnj, camp (A, H, AH), carte, x, y, nom anglais }")
    out.append("ns.PET_TRAINERS = {")
    for t in trainers:
        out.append("  { " + ", ".join([str(t["npc"]), q(t.get("side", "AH")), str(t.get("map", 0)), str(t.get("x", 0)),
                                        str(t.get("y", 0)), q(t["name"])]) + " },")
    out.append("}")
    words = set()
    for f in fams:
        words.add(f["name"])
        words.update(f.get("diet", []))
        words.add(f.get("role", ""))
    out.append("-- Mots en français (familles, régimes, rôles), pour une interface en français")
    out.append("ns.PET_WORDS_FR = {")
    for w in sorted(w for w in words if w and w in FR):
        out.append(f"  [{q(w)}] = {q(FR[w])},")
    out.append("}")
    out.append("-- Noms français des bêtes et des maîtres (client en français)")
    out.append('if GetLocale and GetLocale() == "frFR" then')
    out.append("ns.PET_NPC_FR = {")
    for t in trainers:
        npcs[t["npc"]] = t["name"]
    nfr = 0
    for npc in sorted(npcs):
        fr = NAMES_FR.get(npcs[npc])
        if fr and fr != npcs[npc]:
            out.append(f"  [{npc}] = {q(fr)},")
            nfr += 1
    out.append("}")
    out.append("end")
    OUT.write_text("\n".join(out) + "\n", encoding="utf8", newline="\n")
    untr = sum(1 for line in out if '|' in line and False)
    print(f"{OUT.name} : {len(fams)} familles, {len(abis)} techniques, {len(rares)} rares, {len(trainers)} maîtres, "
          f"{len(npcs)} bêtes ({nfr} noms français)")


if __name__ == "__main__":
    main()
