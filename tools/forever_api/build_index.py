"""Index de l'API du client WoW Forever, tiré du code de l'interface publié par Blizzard
(dépôt Gethe/wow-ui-source, branche « forever » : https://github.com/Gethe/wow-ui-source/tree/forever).

Écrit deux listes dans ce dossier (lues par check_api.py, sans réseau) :
  forever_api.txt : « F nom » pour chaque fonction documentée (Blizzard_APIDocumentationGenerated, avec son
                    espace de noms : C_Item.GetItemInfo, UnitName…), « E NOM » pour chaque événement documenté ;
  forever_ui.txt  : noms globaux (commençant par une majuscule) définis ou appelés par le code Lua de l'interface
                    que Forever charge, et fonctions C_X.Y qu'il appelle (la documentation générée n'est pas
                    complète : GetFilteredRecipeIDs, par exemple).

Fichiers chargés par Forever : ceux que listent les .toc des addons de Blizzard (et les <Script>/<Include> de leurs
.xml), pour le type de jeu « camelot » (Forever), de la famille « mainline » :
  [Family] = Mainline, [Game] = Camelot ; une ligne [AllowLoadGameType …] doit citer camelot ou mainline,
  une ligne [ExcludeLoadGameType …] ne doit citer ni l'un ni l'autre (de même pour les en-têtes ## du .toc).
  Exemples dans le dépôt : Blizzard_Professions.toc (« AllowLoadGameType: mainline » et lignes [Game] camelot),
  Blizzard_TrainerUI.toc ([Family]\\Blizzard_TrainerUI_Camelot.lua, rangé dans Mainline/).

À relancer après une mise à jour de Forever : python tools/forever_api/build_index.py
Les fichiers sont lus en mémoire ; seules les deux listes de noms sont écrites."""
import concurrent.futures as cf
import json
import os
import posixpath
import re
import urllib.request

REPO = "Gethe/wow-ui-source"
BRANCH = "forever"
RAW = "https://raw.githubusercontent.com/%s/%s/" % (REPO, BRANCH)
HERE = os.path.dirname(os.path.abspath(__file__))
GAME_TYPES = {"camelot", "mainline"}
FAMILY, GAME = "Mainline", "Camelot"


def fetch(url):
    for _ in range(3):
        try:
            return urllib.request.urlopen(url, timeout=30).read().decode("utf-8", "replace")
        except Exception:
            pass
    return None


def strip(t):
    t = re.sub(r"--\[(=*)\[.*?\]\1\]", "", t, flags=re.S)
    t = re.sub(r"--[^\n]*", "", t)
    return re.sub(r'"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'', '""', t)


def allowed(annotations):
    """Vrai si les annotations [AllowLoadGameType …] / [ExcludeLoadGameType …] laissent charger sur Forever."""
    for kind, values in annotations:
        types = {v.strip().lower() for v in values.split(",")}
        if kind == "AllowLoadGameType" and not (types & GAME_TYPES):
            return False
        if kind == "ExcludeLoadGameType" and types & GAME_TYPES:
            return False
    return True


def toc_files(text, base, paths):
    """Fichiers .lua et .xml listés par un .toc chargé sur Forever (None si l'addon ne se charge pas)."""
    head = re.findall(r"^##\s*(AllowLoadGameType|ExcludeLoadGameType)\s*:\s*(.+)$", text, re.M)
    if not allowed(head):
        return None
    out = []
    for line in text.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        notes = re.findall(r"\[(AllowLoadGameType|ExcludeLoadGameType)\s+([^\]]+)\]", line)
        if not allowed(notes):
            continue
        f = re.sub(r"\s*\[(?:Allow|Exclude)\w*\s+[^\]]*\]", "", line)
        f = re.sub(r"\s*\[(?!Family\]|Game\])\w+\]\s*$", "", f).strip()  # [Bootstrap]…
        f = f.replace("[Family]", FAMILY).replace("[Game]", GAME).replace("\\", "/")
        p = posixpath.normpath(posixpath.join(base, f))
        if p in paths:
            out.append(p)
    return out


def main():
    tree = json.loads(fetch("https://api.github.com/repos/%s/git/trees/%s?recursive=1" % (REPO, BRANCH)))
    if tree.get("truncated"):
        raise SystemExit("liste des fichiers tronquée par GitHub")
    paths = {t["path"] for t in tree["tree"] if t["type"] == "blob"}
    lower = {p.lower(): p for p in paths}
    docs = sorted(p for p in paths if "Blizzard_APIDocumentationGenerated/" in p and p.endswith(".lua"))
    # .toc de chaque addon : <Addon>_Mainline.toc s'il existe, sinon <Addon>.toc
    tocs = []
    for d in sorted({p.split("/")[2] for p in paths if p.startswith("Interface/AddOns/") and p.count("/") >= 3}):
        for name in (d + "_Mainline.toc", d + ".toc"):
            p = "Interface/AddOns/%s/%s" % (d, name)
            if p in paths:
                tocs.append(p)
                break
    funcs, events, defined, called, missing = set(), set(), set(), set(), []
    with cf.ThreadPoolExecutor(16) as ex:
        texts = dict(zip(tocs, ex.map(lambda p: fetch(RAW + p), tocs)))
        lua, xml_todo, xml_seen, skipped, xml_names = set(), [], set(), 0, set()
        for p in tocs:
            if texts[p] is None:
                missing.append(p)
                continue
            files = toc_files(texts[p], posixpath.dirname(p), paths)
            if files is None:
                skipped += 1
                continue
            for f in files:
                (lua.add(f) if f.endswith(".lua") else xml_todo.append(f))
        # .xml : <Script file="…"/> et <Include file="…"/>, chemins relatifs au fichier
        while xml_todo:
            batch = [x for x in dict.fromkeys(xml_todo) if x not in xml_seen and x.endswith(".xml")]
            xml_todo = []
            xml_seen.update(batch)
            for x, txt in zip(batch, ex.map(lambda p: fetch(RAW + p), batch)):
                if txt is None:
                    missing.append(x)
                    continue
                txt = re.sub(r"<!--.*?-->", "", txt, flags=re.S)
                # Fenêtres nommées (CharacterFrame, GameTooltip…) : noms globaux créés par l'interface
                xml_names.update(n for n in re.findall(r"<(?!Script|Include)\w+\s[^>]*?\bname\s*=\s*\"([A-Za-z_]\w*)\"", txt)
                                 if n[0].isupper())
                for tag, f in re.findall(r"<(Script|Include)\s+file\s*=\s*\"([^\"]+)\"", txt):
                    q = posixpath.normpath(posixpath.join(posixpath.dirname(x), f.replace("\\", "/")))
                    q = lower.get(q.lower(), q)
                    if q in paths:
                        (lua.add(q) if q.endswith(".lua") else xml_todo.append(q))
        for p, txt in zip(docs, ex.map(lambda p: fetch(RAW + p), docs)):
            if txt is None:
                missing.append(p)
                continue
            ns = re.search(r'^\tNamespace = "([A-Za-z0-9_]+)"', txt, re.M)
            ns = ns.group(1) + "." if ns else ""
            for m in re.finditer(r'^\t\t\{\n\t\t\tName = "([A-Za-z0-9_]+)",\n\t\t\tType = "(Function|Event)",'
                                 r'(?:\n\t\t\tLiteralName = "([A-Z0-9_]+)",)?', txt, re.M):
                name, typ, lit = m.groups()
                if typ == "Function":
                    funcs.add(ns + name)
                elif lit:
                    events.add(lit)
        ui = sorted(p for p in lua if "Blizzard_APIDocumentationGenerated/" not in p)
        for p, txt in zip(ui, ex.map(lambda p: fetch(RAW + p), ui)):
            if txt is None:
                missing.append(p)
                continue
            t = strip(txt)
            defined |= set(re.findall(r"^\s*function\s+([A-Z]\w*)\s*\(", t, re.M))
            defined |= set(re.findall(r"^\s*([A-Z]\w*)\s*=", t, re.M))
            defined |= set(re.findall(r"^\s*function\s+(C_[A-Za-z0-9]+\.[A-Za-z0-9_]+)\s*\(", t, re.M))
            # Fenêtres nommées créées en Lua : CreateFrame("Frame", "Nom", …) (chaînes lues avant leur effacement)
            defined |= {n for n in re.findall(r'CreateFrame\(\s*"\w+"\s*,\s*"([A-Za-z_]\w*)"', txt) if n[0].isupper()}
            called |= set(re.findall(r"(?<![\w.:])([A-Z]\w*)\s*\(", t))
            # Fonctions du client appelées par l'interface sans figurer dans la documentation (C_X.Y)
            called |= set(re.findall(r"(?<![\w.:])(C_[A-Za-z0-9]+\.[A-Za-z0-9_]+)\s*\(", t))
    if missing:
        raise SystemExit("%d fichiers illisibles (%s…) : index non écrit" % (len(missing), missing[0]))
    head = "# %s, branche %s, arbre %s\n" % (REPO, BRANCH, tree.get("sha", "?"))
    with open(os.path.join(HERE, "forever_api.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write(head)
        f.writelines("F %s\n" % n for n in sorted(funcs))
        f.writelines("E %s\n" % n for n in sorted(events))
    with open(os.path.join(HERE, "forever_ui.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write(head)
        f.write("# %d addons de Blizzard chargés par Forever (%d exclus), %d fichiers .lua\n"
                % (len(tocs) - skipped, skipped, len(ui)))
        f.write("# L nom : défini en Lua par l'interface ; W nom : fenêtre nommée de ses .xml ; "
                "C nom : appelé sans y être défini (fonction du client)\n")
        f.writelines("L %s\n" % n for n in sorted(defined))
        f.writelines("W %s\n" % n for n in sorted(xml_names - defined))
        f.writelines("C %s\n" % n for n in sorted(called - defined - xml_names))
    print("%d fonctions, %d événements documentés ; %d noms définis et %d fonctions du client appelées par l'interface "
          "(%d addons, %d exclus, %d .lua, %d .xml)" % (len(funcs), len(events), len(defined), len(called - defined - xml_names),
                                                        len(tocs) - skipped, skipped, len(ui), len(xml_seen)))


if __name__ == "__main__":
    main()
