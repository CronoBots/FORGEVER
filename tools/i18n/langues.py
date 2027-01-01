#!/usr/bin/env python3
"""Les autres langues du jeu : allemand (de), espagnol (es, et mx pour les mots du jeu propres au Mexique),
portugais (pt), russe (ru). Le jeu n'existe pas en italien.

Chaque langue a son fichier tools/i18n/<code>.json : { "texte français entier": "texte dans la langue" }.
Un texte absent s'affiche en anglais dans le jeu (jamais en français, jamais vide).

  python tools/i18n/langues.py sources <fichier>   écrit tous les textes entiers de l'addon { français: anglais }
                                         (paires ns.FrEn / L, et expressions de en.json qui forment à elles seules
                                         un texte du code) ; avec un code de langue en plus : seulement ceux qui
                                         restent à traduire dans cette langue
  python tools/i18n/langues.py build     écrit FORGEVER_Lang_<code>/Locale_<code>.lua (module chargé à la demande) depuis les fichiers de langue
  python tools/i18n/langues.py check     contrôle : refuse (code 1) une traduction qui ferait planter ou mentir le
                                         jeu (%d, %s, couleurs, retours à la ligne différents de l'original ; mot du
                                         jeu traduit autrement que dans le jeu) ; dit ce qui manque, sans bloquer
  python tools/i18n/langues.py glossaire [code]   remplit d'office les textes qui sont exactement un mot du jeu
"""
import glob, io, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
I18N = os.path.join(ROOT, "tools", "i18n")
LANGS = ["de", "es", "pt", "ru"]
# Noms de sorts et d'objets du décor : souvent un mot courant (« Récolte »). Ils ne remplissent qu'un texte encore vide,
# sans jamais remplacer une traduction relue.
GAP_ONLY = ("SpellName", "GameObjects")
LOOSE = ("GlobalStrings", "SpellItemEnchantment", "ItemSparse", "SpellName", "GameObjects")
NAMES = {"de": "Deutsch", "es": "Español", "pt": "Português", "ru": "Русский", "mx": "Español (México)"}
SKIP = re.compile(r"^(Locale.*|.*Data|QuestNames|UpdateNotes|NpcNamesFR)\.lua$")
PAIR = re.compile(r'(?:\bFrEn|\bL)\(\s*"((?:[^"\\]|\\.)*)"\s*,\s*"((?:[^"\\]|\\.)*)"\s*\)')
LIT = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
SPEC = re.compile(r"%[-+#0]*\d*(?:\.\d+)?[sdifgxc]|%%")  # (« 100 % de » n'est pas un format : pas d'espace)
SUFFIX = re.compile(r"[a-zà-ÿ]%s")  # « prête%s » : le « s » du pluriel français, collé au mot
CODES = [("couleur", re.compile(r"\|c[0-9a-fA-F]{8}")), ("fin de couleur", re.compile(r"\|r")), ("image", re.compile(r"\|T.*?\|t")),
         ("icône", re.compile(r"\|A.*?\|a")), ("retour |n", re.compile(r"\|n")), ("retour \\n", re.compile(r"\\n")), ("lien", re.compile(r"\|H.*?\|h"))]


def load(name, default=None):
    p = os.path.join(I18N, name)
    if not os.path.exists(p):
        return {} if default is None else default
    return json.load(io.open(p, encoding="utf-8"))


def save(name, d):
    with io.open(os.path.join(I18N, name), "w", encoding="utf-8", newline="\n") as f:
        f.write("{\n" + ",\n".join(json.dumps(k, ensure_ascii=False) + ": " + json.dumps(d[k], ensure_ascii=False) for k in sorted(d)) + "\n}\n")


def unesc(s):
    """Texte d'une chaîne Lua tel que le jeu le voit (\\" → ", \\\\ → \\) ; \\n est gardé écrit « \\n »."""
    return s.replace('\\"', '"').replace("\\'", "'")


def sources():
    en = load("en.json")
    out = {}
    for f in sorted(glob.glob(os.path.join(ROOT, "FORGEVER*", "*.lua"))):
        if SKIP.match(os.path.basename(f)):
            continue
        s = io.open(f, encoding="utf-8", errors="replace").read()
        for m in PAIR.finditer(s):
            out.setdefault(unesc(m.group(1)), unesc(m.group(2)))
        for m in LIT.finditer(s):
            k = unesc(m.group(1))
            if k in en:
                out.setdefault(k, en[k])
    # Étapes des quêtes de classe (« libellé français|anglais »)
    for f in sorted(glob.glob(os.path.join(ROOT, "FORGEVER_Quetes", "ClassQuests*.lua"))):
        for m in re.finditer(r'^ +\{ "([^"|]+)\|([^"|]+)", \d', io.open(f, encoding="utf-8").read(), re.M):
            out.setdefault(m.group(1), m.group(2))
    # Les morceaux : les autres expressions du français → anglais. Un texte assemblé (« Liste : Avant raid »,
    # « compétence 150 ») est découpé à l'affichage, et chaque morceau doit être connu en entier (Core.lua, assemble).
    for k, v in en.items():
        if isinstance(v, str):
            out.setdefault(k, v)
    return {k: v for k, v in out.items() if re.search(r"[A-Za-zÀ-ÿ]{2}", k)}


def counted():
    """Couples singulier / pluriel donnés à ns.N dans le code."""
    plain = r'"((?:[^"\\]|\\.)*)"'
    out = set()
    for f in sorted(glob.glob(os.path.join(ROOT, "FORGEVER*", "*.lua"))):
        if SKIP.match(os.path.basename(f)):
            continue
        s = io.open(f, encoding="utf-8", errors="replace").read()
        for m in re.finditer(r"ns\.N\(", s):
            depth, i = 0, m.end() - 1
            while i < len(s):
                depth += (s[i] == "(") - (s[i] == ")")
                if depth == 0:
                    break
                i += 1
            arg = s[m.end():i]
            two = re.findall(r'(?:ns\.FrEn|\bL|\bFrEn)\(\s*' + plain + r'\s*,\s*' + plain + r'\s*\)', arg)
            if len(two) >= 2:
                out.add((unesc(two[-2][0]), unesc(two[-1][0])))
            elif not two:
                e = re.search(plain + r'\)?\s*,\s*(?:ns\.Tr\()?' + plain + r'\)?$', arg)
                if e:
                    out.add((unesc(e.group(1)), unesc(e.group(2))))
    return sorted(out)


def q(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\\\\n", "\\n") + '"'


def build():
    for code in LANGS:
        d = load(code + ".json")
        lines = [f"-- FORGEVER · {NAMES[code]} — généré par tools/i18n/langues.py depuis tools/i18n/{code}.json (ne pas modifier à la main)",
                 "-- Texte français entier de l'addon → le même dans la langue. Les mots du jeu sont ceux du jeu (glossaire.json).",
                 "-- Un texte absent d'ici s'affiche en anglais. Lu seulement si cette langue est choisie (module chargé à la demande).",
                 "WFO_LOCALES = WFO_LOCALES or {}", f"WFO_LOCALES.{code} = {{"]
        for k in sorted(d):
            if d[k] != "":
                lines.append(f"  [{q(k)}] = {q(d[k])},")
        lines.append("}")
        if code == "ru":
            # Pluriel après un nombre (ns.N, Core.lua) : « 2 à 4 ¦ 5 et plus », à part du mot seul (« Предметы »)
            pl = load("pluriels_ru.json")
            lines.append("WFO_LOCALES.ru_n = {")
            for k in sorted(pl):
                lines.append(f"  [{q(k)}] = {q(pl[k])},")
            lines.append("}")
        if code == "es":
            mx = load("mx.json")
            lines.append("WFO_LOCALES.mx = {")
            for k in sorted(mx):
                lines.append(f"  [{q(k)}] = {q(mx[k])},")
            lines.append("}")
        with io.open(os.path.join(ROOT, f"FORGEVER_Lang_{code}", f"Locale_{code}.lua"), "w", encoding="utf-8", newline="\n") as f:
            f.write("\n".join(lines) + "\n")
        print(f"{NAMES[code]} : {len(d)} textes")


def problems(code, fr, tr, gloss):
    """Ce qui rend une traduction inacceptable ; liste vide si elle est bonne."""
    out = []
    if code in OTHER_SENSE.get(fr, ()) and (gloss.get(fr) or {}).get(code) == tr:
        out.append("mot du jeu d'un autre sens pris pour le nôtre")
    if SUFFIX.search(fr):
        out.append("pluriel français collé au mot (%s) : ce texte ne se traduit pas entier, il reste en anglais")
    if SPEC.findall(fr) != SPEC.findall(tr):
        out.append("les %d / %s ne sont pas les mêmes, ou pas dans le même ordre")
    for name, rx in CODES:
        a, b = rx.findall(fr), rx.findall(tr)
        if sorted(a) != sorted(b):
            out.append(f"{name} : {len(a)} dans l'original, {len(b)} dans la traduction")
    # (le français met une espace avant « : ? ! » et après « « » ; les autres langues non : « : allumé » → «: an »)
    lead_ok = fr[:1] == " " and fr[1:2] in ":?!;" and tr[:1] in ":?!;"
    tail_ok = fr.endswith("« ") and tr[-1:] != " "
    if ((fr[:1] == " ") != (tr[:1] == " ") and not lead_ok) or ((fr[-1:] == " ") != (tr[-1:] == " ") and not tail_ok):
        out.append("espace au début ou à la fin différente de l'original")
    if "¦" in tr and (code != "ru" or tr.count("¦") != 1):
        out.append("« ¦ » ne sert qu'au pluriel russe, une seule fois")
    if tr.strip() == "":
        out.append("traduction vide")
    # (noms propres du jeu : classes, zones, donjons, métiers, factions… ; les textes d'interface du jeu, qui
    # dépendent du contexte, sont proposés mais pas imposés)
    g = gloss.get(fr)
    if g and g.get("table") not in LOOSE and g.get(code) and tr != g[code]:
        out.append(f"mot du jeu : le jeu écrit « {g[code]} »")
    return out


def check():
    src = sources()
    gloss = load("glossaire.json").get("termes", {})
    bad = 0
    for code in LANGS + ["mx"]:
        d = load(code + ".json")
        errs = []
        for fr, tr in d.items():
            for p in problems("es" if code == "mx" else code, fr, tr, gloss if code != "mx" else {}):
                errs.append(f"  {NAMES[code]} · « {fr[:70]} » → « {tr[:70]} » : {p}")
            if code == "mx":
                g = gloss.get(fr)
                if g and g.get("table") not in LOOSE and g.get("mx") and tr != g["mx"]:
                    errs.append(f"  {NAMES[code]} · « {fr[:70]} » : le jeu écrit « {g['mx']} »")
        old = [k for k in d if k not in src]
        if code != "mx":
            print(f"{NAMES[code]} : {len(d) - len(old)} textes traduits sur {len(src)}, {len(src) - (len(d) - len(old))} encore en anglais"
                  + (f", {len(old)} qui ne servent plus" if old else ""))
        for e in errs[:40]:
            print(e)
        if len(errs) > 40:
            print(f"  … et {len(errs) - 40} autres")
        bad += len(errs)
    # Pluriels russes : deux formes chacun, et le mot seul traduit (sans lui, ns.N reçoit de l'anglais)
    ru = load("ru.json")
    for k, v in load("pluriels_ru.json").items():
        if v.count("¦") not in (1, 2) or not all(p.strip() for p in v.split("¦")) or k not in ru:
            print(f"  pluriel russe · « {k} » → « {v} » : " + ("il faut deux formes (trois si le singulier français s'écrit pareil)" if k in ru else "mot absent de ru.json"))
            bad += 1
    # Un des deux seul traduit donnerait « 5 Items » à côté de « 1 предмет » : les deux, ou aucun
    for one, many in counted():
        for code in LANGS:
            d = load(code + ".json")
            if (one in d) != (many in d):
                print(f"  {NAMES[code]} · pluriel à moitié traduit : « {one} » / « {many} »")
                bad += 1
        if many in ru and many not in load("pluriels_ru.json"):
            print(f"  pluriel russe absent de pluriels_ru.json : « {many} »")
            bad += 1
        # (« boss » / « boss » : le mot seul est traduit au pluriel, « 1 боссов » ; la forme de 1 vient en premier)
        forms = load("pluriels_ru.json").get(many, "").split("¦")
        if one == many and len(forms) == 2 and forms[0] != forms[1]:
            print(f"  pluriel russe sans sa forme pour 1 : « {many} »")
            bad += 1
    # Les fichiers du jeu sont bien ceux des fichiers de langue
    for code in LANGS:
        p = os.path.join(ROOT, f"FORGEVER_Lang_{code}", f"Locale_{code}.lua")
        n = len(re.findall(r"^  \[", io.open(p, encoding="utf-8").read(), re.M)) if os.path.exists(p) else -1
        want = len([1 for v in load(code + ".json").values() if v != ""]) + (len(load("mx.json")) if code == "es" else 0) + (len(load("pluriels_ru.json")) if code == "ru" else 0)
        if n != want:
            print(f"  FORGEVER_Lang_{code}/Locale_{code}.lua n'est pas à jour ({n} textes, {want} attendus) : python tools/i18n/langues.py build")
            bad += 1
    if bad:
        print(f"Langues : {bad} traduction(s) refusée(s)")
        sys.exit(1)
    print("OK    langues du jeu : traductions conformes à l'original")


# Mots du jeu qui ont, chez nous, un autre sens malgré le même anglais : « Accueil » (Home) est dans le jeu la touche
# du clavier (« POS1 » en allemand), chez nous la première page.
# « ou » : en espagnol le jeu donne une phrase entière (« También puedes: »).
OTHER_SENSE = {"Accueil": ("de",), "ou": ("es",)}        # mot → langues où le mot du jeu est refusé


def same_sense(g, en):
    """Un texte d'interface du jeu n'est repris que si son anglais est aussi le nôtre : même mot français, même sens
    (« Marques » : nos marques sur un objet, pas les tatouages du jeu). Les noms propres sont toujours repris."""
    return g.get("table") not in LOOSE or (g.get("en") or "").lower() == en.lower()


def glossaire(codes):
    """Un texte de l'addon qui est exactement un mot du jeu prend le mot du jeu, sans traduction de ma part."""
    src = sources()
    gloss = load("glossaire.json").get("termes", {})
    for code in codes:
        d = load(code + ".json")
        n = 0
        for fr in src:
            g = gloss.get(fr)
            if g and g.get("table") in GAP_ONLY and fr in d:
                continue
            if fr not in OTHER_SENSE and g and g.get(code) and d.get(fr) != g[code] and same_sense(g, src[fr]):
                d[fr] = g[code]
                n += 1
        save(code + ".json", d)
        print(f"{NAMES[code]} : {n} mots du jeu posés")
    mx = load("mx.json")
    es = load("es.json")
    for fr in src:
        g = gloss.get(fr)
        if g and g.get("mx") and g.get("es") and g["mx"] != g["es"] and same_sense(g, src[fr]) and fr not in OTHER_SENSE \
                and (g.get("table") not in GAP_ONLY or es.get(fr) == g["es"]):
            mx[fr] = g["mx"]
    save("mx.json", mx)
    print(f"{NAMES['mx']} : {len(mx)} mots qui diffèrent de l'Espagne")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    if cmd == "sources":
        s = sources()
        if len(sys.argv) > 3:
            done = load(sys.argv[3] + ".json")
            s = {k: v for k, v in s.items() if k not in done}
        if len(sys.argv) > 2:
            with io.open(sys.argv[2], "w", encoding="utf-8", newline="\n") as f:
                json.dump(s, f, ensure_ascii=False, indent=0)
        print(f"{len(s)} textes entiers, {sum(len(k.split()) for k in s)} mots")
    elif cmd == "build":
        build()
    elif cmd == "glossaire":
        glossaire(sys.argv[2:] or LANGS)
    else:
        check()
