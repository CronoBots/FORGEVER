"""Génère FORGEVER_Quetes/ClassQuestsData.lua : quêtes de classe (sorts, familiers, montures et objets de classe, étape par
étape) et les deux chaînes spéciales de WoW Forever (page Persos › Quêtes de classe).

Source : addon OneForAll - Forever (Smoergi, GPL-3.0-or-later) : Data/ClassQuests.lua et Data/SpecialQuests.lua
(tirées de QuestieDB Forever, GPL-3) ; libellés français de Locales/frFR.lua ; noms français des PNJ et objets de
Locales/Names_frFR.lua (QuestieDB l10n). Les titres des quêtes viennent du jeu (ns.QuestTitle).
Usage : python tools/gen_class_quests.py [dossier de OneForAll]
"""
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gen_pet_catalog import lua_table, parse, locale, q  # noqa: E402

OFA = Path(sys.argv[1] if len(sys.argv) > 1 else
           r"C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/OneForAll")
OUT = Path(__file__).resolve().parent.parent / "FORGEVER_Quetes" / "ClassQuestsData.lua"
ORDER = ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"]


def main():
    fr = locale(OFA / "Locales" / "frFR.lua", "FLT.LOCALES.frFR")
    names = locale(OFA / "Locales" / "Names_frFR.lua", "FLT.NAME_LOCALES.frFR")
    cq = parse(lua_table(OFA / "Data" / "ClassQuests.lua", "FLT.CLASS_QUESTS"))
    sq = parse(lua_table(OFA / "Data" / "SpecialQuests.lua", "FLT.SPECIAL_QUESTS"))
    people = set()
    out = [
        "local _, ns = ...",
        "",
        "-- Quêtes de classe et chaînes spéciales (page Persos › Quêtes de classe). Généré par tools/gen_class_quests.py :",
        "-- ne pas modifier à la main. Source : OneForAll - Forever (Smoergi, GPL-3.0-or-later) d'après QuestieDB (GPL-3).",
        "-- Étape : { « libellé français|anglais », niveau, icône, « quête/quête/… » (toutes races ; le jeu choisit) }",
        "ns.CLASS_QUESTS = {",
    ]
    for cls in ORDER:
        ms = cq["milestones"].get(cls, [])
        out.append(f"  {cls} = {{")
        for m in ms:
            label = fr.get(m[0], m[0])
            out.append(f"    {{ {q(label + "|" + m[0])}, {m[1]}, {q(m[2])}, {q(m[3])} }},")
        out.append("  },")
    out.append("}")
    out.append("-- [quête] = « nom anglais|niveau requis|races (0 toutes)|une de ces quêtes avant|toutes ces quêtes avant|donneur|carte|x|y")
    out.append("--   [|autres donneurs nom;carte;x;y~…] »")
    out.append("ns.CLASS_QUEST_INFO = {")
    for qid in sorted(cq["quests"]):
        s = cq["quests"][qid]
        parts = s.split("|")
        if len(parts) > 5 and parts[5]:
            people.add(parts[5])
        if len(parts) > 9:
            for o in parts[9].split("~"):
                people.add(o.split(";")[0])
        out.append(f"  [{qid}] = {q(s)},")
    out.append("}")
    out.append("-- Chaînes spéciales : { n = objet de récompense principal, side, cls, lv, q = étapes dans l'ordre, r = récompenses,")
    out.append("--   at = { [quête] = « où elle commence|carte|x|y » } } ; quests[id] = « nom|niveau|donneur|carte|x|y » ;")
    out.append("--   ends[id] = « où la rendre|carte|x|y » ; info[id] = « niveau de la quête|objectif (anglais) »")
    out.append("ns.SPECIAL_QUESTS = {")
    out.append("  chains = {")
    for c in sq["chains"]:
        bits = [f"n = {c['n']}", f"side = {q(c['side'])}" if c.get("side") else None,
                f"cls = {q(c['cls'])}" if c.get("cls") else None, f"lv = {c.get('lv', 1)}", f"q = {q(c['q'])}",
                f"r = {q(c.get('r', ''))}"]
        if c.get("at"):
            for v in c["at"].values():
                people.add(v.split("|")[0])
            bits.append("at = { " + ", ".join(f"[{k}] = {q(v)}" for k, v in sorted(c["at"].items())) + " }")
        out.append("    { " + ", ".join(b for b in bits if b) + " },")
    out.append("  },")
    for key in ("quests", "ends", "info"):
        out.append(f"  {key} = {{")
        for qid in sorted(sq.get(key, {})):
            v = sq[key][qid]
            if key == "quests" and len(v.split("|")) > 2:
                people.add(v.split("|")[2])
            if key == "ends":
                people.add(v.split("|")[0])
            out.append(f"    [{qid}] = {q(v)},")
        out.append("  },")
    out.append("}")
    out.append("-- Noms français des donneurs, des objets et des lieux de rendu (client en français)")
    out.append('if GetLocale and GetLocale() == "frFR" then')
    out.append("ns.CLASS_QUEST_NAMES_FR = {")
    n = 0
    for p in sorted(x for x in people if x):
        v = names.get(p)
        if v and v != p:
            out.append(f"  [{q(p)}] = {q(v)},")
            n += 1
    out.append("}")
    out.append("end")
    OUT.write_text("\n".join(out) + "\n", encoding="utf8", newline="\n")
    print(f"{OUT.name} : {sum(len(cq['milestones'].get(c, [])) for c in ORDER)} étapes, {len(cq['quests'])} quêtes, "
          f"{len(sq['chains'])} chaînes spéciales, {n} noms français sur {len(people)}")


if __name__ == "__main__":
    main()
