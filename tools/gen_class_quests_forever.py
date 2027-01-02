"""Génère FORGEVER_Quetes/ClassQuestsForever.lua : les quêtes de classe que ClassQuestsData.lua n'a pas — couples race et
classe propres à Forever (paladin mort-vivant, chasseur humain, Célestins…) et suites de classe de Classic oubliées
(armure du guerrier, robe du mage, crochetage, forme de félin, objet de classe du temple d'Atal'Hakkar…).

Source : les données de l'addon (ConfortQuetesData.lua, QuestieDB Forever, GPL-3.0) : niveau, camp, races, quêtes d'avant,
donneur et sa place. Les titres viennent du jeu. Rien n'est écrit pour une quête absente de ces données.
Usage : python tools/gen_class_quests_forever.py
"""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "FORGEVER_Quetes" / "ConfortQuetesData.lua"
SIDE = {"A": 1 + 4 + 8 + 64 + 2 ** 32, "H": 2 + 16 + 32 + 128 + 2 ** 33}
ATAL = ("Objet de classe (temple d'Atal'Hakkar)|Class item (Temple of Atal'Hakkar)", 50, "INV_Misc_Gem_Emerald_02")
# Ajouts à une suite déjà là : (classe, place dans ns.CLASS_QUESTS) -> (quêtes, fins). Fins : « any » = une suffit,
# « all » = toutes celles de ton camp et de ta race, « intro » = quêtes qui ne font qu'envoyer chez quelqu'un.
MORE = {
    ("WARRIOR", 1): ([94003], None),
    ("PALADIN", 1): ([94427, 94434, 94435, 94436, 94438, 94440, 94441], None),
    ("PALADIN", 3): ([94971, 97022], None),
    ("PALADIN", 4): ([7670, 97174, 97175, 97177, 97176, 97178, 97179, 97180, 97182, 97183, 97184, 97185, 97186], ("any", [7647, 97185])),
    ("HUNTER", 1): ([94007, 94792, 94863, 94864, 94793, 94978, 94979, 94013, 94050], ("intro", [94007])),
    ("ROGUE", 1): ([2360, 2359, 2460], ("any", [2480, 2609])),
    ("PRIEST", 1): ([5640, 94773, 94774, 94775, 94776, 94777, 94778, 94817, 94821, 94822, 94823, 94824], None),
    ("PRIEST", 2): ([94818, 94819, 94820], None),
    ("WARLOCK", 2): ([1717, 1716, 1472, 1476], ("intro", [1717])),
    ("WARLOCK", 3): ([2996, 3001], ("intro", [2996, 3001])),
    ("WARLOCK", 7): ([7562, 7563, 7564], ("any", [7631])),
    ("DRUID", 1): ([94911, 94912, 94913, 94914, 94006, 94638], ("any", [6001, 6002, 94638])),
}
# Suites en plus : classe -> [(libellé, niveau, icône, quêtes, fins)]. (La lame de sélénargent du paladin mort-vivant est
# déjà une « quête spéciale ».)
NEW = {
    "WARRIOR": [
        ("Armure de guerrier|Warrior's armor", 20, "INV_Chest_Plate06", [1698, 1699, 1702, 1701, 1782, 1704, 1700, 1703, 1705, 1706, 1708, 1709, 1710, 1711,
         1823, 1824, 1825, 1838, 1848, 1839, 1842, 1843, 1840, 1844, 1845, 1841, 1846, 1847], ("all", [1706, 1709, 1711, 1843, 1845, 1847])),
        (*ATAL, [8417, 8423, 8424, 8425], ("any", [8425]))],
    "PALADIN": [
        ("Épée du deuil|Sword of Mourning", 50, "INV_Sword_25", [93030, 99187], ("any", [99187])),
        (*ATAL, [8415, 8414, 8416, 8418], ("any", [8418]))],
    "HUNTER": [(*ATAL, [8151, 8153, 8231, 8232], ("any", [8232]))],
    "ROGUE": [
        ("Première mission de voleur|First rogue assignment", 10, "INV_Misc_Note_01",
         [2205, 2206, 2218, 2238, 2239, 2241, 2242, 1859, 1885, 1963, 1858, 1886, 1898, 1899, 1978], ("any", [2206, 2239, 2242, 1858, 1978])),
        ("Crochetage|Lockpicking", 16, "INV_Misc_Key_03", [2259, 2260, 2298, 2299, 2300, 2281, 2282, 1998, 1999, 2378, 2380, 2379, 2382, 2381],
         ("any", [2282, 2381])),
        ("Corne de Xelthos et Œil de Bhossca|Horn of Xelthos and Eye of Bhossca", 20, "INV_Misc_Horn_02", [78261, 78307, 78676, 78699], ("any", [78699])),
        ("Ravenholdt|Ravenholdt", 24, "INV_Jewelry_Talisman_10", [6681, 6701, 8249], ("again", [6701, 8249])),
        (*ATAL, [8233, 8234, 8235, 8236], ("any", [8236]))],
    "PRIEST": [
        ("Habits de prêtre|Priest's garments", 5, "INV_Chest_Cloth_11", [5623, 5624, 5626, 5625, 5622, 5621, 5649, 5648, 5651, 5650],
         ("any", [5624, 5625, 5621, 5648, 5650])),
        (*ATAL, [8254, 8255, 8256, 8257], ("any", [8257]))],
    "SHAMAN": [(*ATAL, [8410, 8411, 8412, 8413], ("any", [8413]))],
    "MAGE": [
        ("Métamorphose : cochon|Polymorph: Pig", 60, "Spell_Magic_PolymorphPig", [9362, 9364], ("any", [9364])),
        ("Première mission de mage|First mage assignment", 10, "INV_Misc_Book_09", [1860, 1861, 1879, 1880, 1881, 1882, 1883, 1884, 93791, 93797],
         ("any", [1861, 1880, 1882, 1884, 93797])),
        ("Robe de mage|Mage's robe", 15, "INV_Chest_Cloth_21", [1919, 1920, 1921, 1941, 1959, 1960, 1961, 1962], ("any", [1941, 1962])),
        ("Vêtement de mage|Mage's garment", 26, "INV_Chest_Cloth_25", [1939, 1938, 1940, 1942, 1943, 1944, 1945, 1946], ("any", [1942, 1946])),
        ("Quêtes de Tabetha|Tabetha's quests", 30, "INV_Misc_Orb_05", [1947, 1949, 1950, 1951, 1952, 1948, 1953, 1954, 1955, 1956, 1957, 1958],
         ("all", [1952, 1948, 1958])),
        (*ATAL, [8250, 8251, 8252, 8253], ("any", [8253]))],
    "WARLOCK": [
        ("Orbe de Soran'ruk|Orb of Soran'ruk", 20, "INV_Misc_Orb_03", [1740], ("any", [1740])),
        ("Invocation d'un diablotin|Summon Imp", 1, "Spell_Shadow_SummonImp", [1598, 1599, 1470, 1485, 1499], ("any", [1598, 1599, 1470, 1499])),
        ("Invocation d'un incube|Summon Incubus", 20, "Spell_Shadow_SummonSuccubus", [65602, 65603, 65593, 65597, 65601, 65610, 65604],
         ("any", [65603, 65597, 65604])),
        ("Robe de démoniste|Warlock's robe", 31, "INV_Chest_Cloth_12", [4736, 4737, 4738, 4739, 1796, 4781, 4782, 4783, 4784, 4786], ("any", [4786])),
        ("Orbe d'Orahil|Orb of Orahil", 35, "INV_Misc_Orb_04", [4965, 4967, 4968, 4969, 1799, 4962, 4963, 4961, 4976, 4964, 4975], ("any", [4964, 4975])),
        (*ATAL, [8419, 8420, 8421, 8422], ("any", [8422]))],
    "DRUID": [
        ("Forme de félin|Cat Form", 20, "Ability_Druid_CatForm",
         [98393, 98340, 98394, 98405, 98341, 98396, 98342, 98404, 98731, 98739, 98738, 98397, 98362], ("any", [98397, 98362])),
        (*ATAL, [9063, 9052, 9051, 9053], ("any", [9053]))],
}
# Zone de départ d'une quête sans race dans les données : la race qui y naît (les Célestins gardent toutes celles de leur camp)
SKY = 2 ** 32 + 2 ** 33
HOME = {1598: 1, 1599: 68, 1470: 16, 1485: 130, 1499: 130, 2205: 1, 2206: 1, 2218: 68, 2238: 68, 2239: 68, 2241: 8, 2242: 8}
# Quêtes dont les données n'ont pas le donneur : ce qui est sûr (nom français du jeu, suite de la quête voisine), rien de plus.
# 9051 « Toxic Test » : Torwa Pathfinder, même PNJ que 9052 (QuestieDB Classic).
# Quêtes qui ne font qu'envoyer chez quelqu'un : plus proposées une fois la quête où elles mènent faite
LEAD = {1717, 2996, 3001, 1704, 1700, 1703}
EXTRA = {65602: ["20", "A", "", "", None], 97183: ["60", "H", "97182", "7644", None], 9051: ["50", "", "9052", "", 9052],
         # Ravenholdt (voleur) : hors de ConfortQuetesData parce que l'une part d'un objet et que les deux autres se refont.
         # Base Forever de QuestieDB (foreverQuestDB, foreverNpcDB) et pages Wowhead Forever, lues le 02/01/2027.
         6681: ["24", "", "", "", ("Starts from a found item", "", "", "")],
         6701: ["24", "", "6681", "", ("Ravenholdt Guard", 1416, "81.5", "76.9")],
         8249: ["50", "", "", "", ("Fahrad", 1416, "84.5", "80.3")]}
# Gemme de Kor (paladin de la Horde) : se prend pendant « A Moon-Kissed Blade » (95036) et se refait ; même source, même jour
KOR = [
    "-- Gemme de Kor : pendant « A Moon-Kissed Blade », dans la suite du paladin de la Horde",
    "local SQ = ns.SPECIAL_QUESTS",
    "for _, c in ipairs(SQ and SQ.chains or {}) do",
    "  if c.n == 267369 then c.q = c.q:gsub(\"95036\", \"95036/95042\"); c.within = { [95042] = 95036 } end",
    "end",
    "if SQ then",
    "  SQ.quests[95042] = \"Seeking the Kor Gem|20|Ulric Frostveil|1440|11.8|34.4\"",
    "  SQ.ends[95042] = \"Ulric Frostveil|1440|11.8|34.4\"",
    "  SQ.info[95042] = \"25|Bring a Kor Gem to Ulric Frostveil in Ashenvale.\"",
    "end"]
EXTRA_FR = {"Starts from a found item": "Part d'un objet trouvé", "Ravenholdt Guard": "Garde de Ravenholdt"}
KNOWN = {1951, 1952}
q = lambda s: '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'  # noqa: E731


def main():
    t = SRC.read_text(encoding="utf-8")
    names = dict(re.findall(r"^(o?\d+)=(.*)$", t.split("ns.CONFORT_QUEST_GIVERS = [[")[1].split("]]")[0], re.M))
    info, mp, at = {}, None, None
    for line in t.split("ns.CONFORT_QUEST_GIVERS")[0].split("\n"):
        m = re.match(r"  \[(\d+)\] = \[\[", line)
        if m:
            mp = int(m.group(1))
        m = re.match(r"!([\d.]+),([\d.]+),(o?\d+)$", line)
        if m:
            at = m.groups()
        elif re.match(r"\d+\|", line) and at:
            f = (line.split("|") + [""] * 11)[:11]
            i = int(f[0])
            mask = int(f[5] or 0)
            if f[4] in SIDE:
                mask = sum(2 ** b for b in range(40) if (SIDE[f[4]] >> b) & 1 and (not mask or (mask >> b) & 1))
            info.setdefault(i, [f[2], mask, f[7], f[8], [], f[9] or (f[10].strip() if i in LEAD else "")])[4].append((names.get(at[2], ""), mp, at[0], at[1]))
    for i, (lvl, side, one, excl, near) in EXTRA.items():
        if i not in info:
            info[i] = [lvl, SIDE.get(side, 0), one, "", [near] if isinstance(near, tuple) else info[near][4] if near else [("", "", "", "")], excl]
    for i, home in HOME.items():
        info[i][1] = (info[i][1] or 2 ** 40 - 1) & (home | SKY)
    used, gone = [], []
    tail = lambda e: f', {{ {e[0]} = "{"/".join(map(str, e[1]))}" }}' if e else ""  # noqa: E731

    def keep(ids):
        out = [i for i in ids if i in info or i in KNOWN]
        gone.extend(i for i in ids if i not in info and i not in KNOWN)
        used.extend(out)
        return "/".join(map(str, out))
    out = ['local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)', "",
           "-- Quêtes de classe : ce que ClassQuestsData.lua n'a pas (couples race et classe de Forever, suites oubliées).",
           "-- Généré par tools/gen_class_quests_forever.py : ne pas modifier à la main. Source : QuestieDB Forever (GPL-3.0).",
           "local C, I = ns.CLASS_QUESTS, ns.CLASS_QUEST_INFO", "if not (C and I) then return end",
           "local function more(class, n, list, ends) local m = C[class][n]; m[4] = list .. \"/\" .. m[4]; m[5] = ends end"]
    for (c, n), (ids, e) in MORE.items():
        out.append(f'more("{c}", {n}, "{keep(ids)}"{tail(e)})')
    out += ["-- 5e valeur : les fins de la suite (ns:ClassMilestone)", "for class, list in pairs({"]
    for c, l in NEW.items():
        out.append(f"  {c} = {{")
        for label, lvl, icon, ids, e in l:
            out.append(f"    {{ {q(label)}, {lvl}, {q(icon)}, {q(keep(ids))}{tail(e)} }},")
        out.append("  },")
    out += ["}) do", "  for _, m in ipairs(list) do table.insert(C[class], m) end",
            "  for i, m in ipairs(C[class]) do m.at = i end", "  table.sort(C[class], function(a, b) if a[2] ~= b[2] then return a[2] < b[2] end return a.at < b.at end)", "end",
            "-- Même forme que ns.CLASS_QUEST_INFO (le titre vient du jeu)", "for id, row in pairs({"]
    for i in sorted(set(used)):
        if i in KNOWN:
            continue
        lvl, mask, one, every, spots, excl = info[i]
        g = spots[0]
        out.append(f'  [{i}] = {q("|".join(["", lvl, str(mask), one, every, g[0], str(g[1]), g[2], g[3], "", excl]))},')
    out += ["}) do if not I[id] then I[id] = row end end",
            'if I[2607] then I[2607] = I[2607]:gsub("|||Master Mathias", "|2359||Master Mathias") end']
    # Noms français des donneurs (client en français), ceux que ClassQuestsData.lua n'a pas déjà
    fr = dict(re.findall(r"^(o?\d+)=(.*)$", (SRC.parent / "ConfortQuetesFRData.lua").read_text(encoding="utf-8")
                         .split("ns.CONFORT_QUEST_NAMES_FR")[0], re.M))
    byname = {v: k for k, v in names.items()}
    fr[byname.get("Dead Drop")] = "Point de dépôt"  # (« Piquet boîte morte » dans la base : mot à mot ; nom de Wowhead Forever)
    people = sorted({info[i][4][0][0] for i in set(used) if i in info} - {""})
    rows = [(n, EXTRA_FR.get(n) or fr[byname[n]]) for n in people if EXTRA_FR.get(n) or fr.get(byname.get(n)) and fr[byname[n]] != n]
    out += KOR
    out += ['if GetLocale and GetLocale() == "frFR" and ns.CLASS_QUEST_NAMES_FR then', "  local N = ns.CLASS_QUEST_NAMES_FR",
            "  for en, fr in pairs({"] + [f"    [{q(a)}] = {q(b)}," for a, b in rows] + ["  }) do N[en] = N[en] or fr end", "end"]
    (ROOT / "FORGEVER_Quetes/ClassQuestsForever.lua").write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")
    print(len(set(used)), "quêtes ; absentes des données :", gone)


if __name__ == "__main__":
    main()
