"""Contrôle des fonctions et événements du jeu utilisés par l'addon, contre l'API du client WoW Forever.

Sources (sans réseau) : forever_api.txt et forever_ui.txt (voir build_index.py).
Chaque nom global appelé par l'addon doit être :
  - une fonction documentée du client Forever (Blizzard_APIDocumentationGenerated) ;
  - ou un nom défini ou appelé par le code Lua de l'interface chargé par Forever ;
  - ou justifié dans allow.txt (fenêtre du jeu, autre addon, fonction non documentée à confirmer en jeu…).
Chaque événement enregistré doit être documenté pour Forever, ou justifié dans allow.txt.
Chaque bout de code Lua de l'interface du jeu lancé par l'addon (fonction écrite en Lua par Blizzard, méthode d'une de ses
fenêtres qui n'est pas du client, fenêtre du jeu montrée, cachée ou réécrite) doit être examiné et justifié dans
taint_ok.txt : lancé depuis l'addon, ce code écrit au nom de FORGEVER, et une action protégée qui relit ces valeurs est
ensuite bloquée par le jeu (rapports de la guilde du 08 au 12/12/2026 : clic droit dans les sacs bloqué).
Écrit aussi FORGEVER/ApiList.lua : la liste des fonctions et événements que /wfo verif contrôle en jeu.
Code de sortie 1 si un nom n'est ni connu ni justifié, ou si une justification ne sert plus."""
import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
ADDON = os.path.join(ROOT, "FORGEVER")
DATA = re.compile(r"(Data|NamesFR|QuestNames|Locale|ApiList)\.lua$")
LUA = set("assert error ipairs pairs pcall xpcall select tonumber tostring type unpack next rawget rawset rawequal "
          "setmetatable getmetatable print require format strsplit strjoin strtrim wipe tinsert tremove date time "
          "debugstack geterrorhandler seterrorhandler hooksecurefunc issecurevariable securecall setfenv getfenv "
          "collectgarbage gcinfo loadstring".split())
CATS = {
    "fenetre": "fenêtre ou objet du jeu (pas une fonction)",
    "addon": "nom d'un autre addon",
    "verifier": "non documentée pour Forever ; existence contrôlée en jeu par /wfo verif",
    "absent": "absente de l'interface de Forever (code de Blizzard) : appel protégé, jamais indispensable",
}
EVENT_BEFORE = re.compile(r"(Register(?:Unit)?Event\(\s*|Register(?:Unit)?Event,\s*\w+,\s*|\b(?:event|ev|evt|e)\s*==\s*)$")
EVENT_LOOP = re.compile(r"for\s+_,\s*\w+\s+in\s+ipairs\(\s*\{([^}]*)\}\s*\)\s*do[^\n]*(?:\n[^\n]*)?RegisterEvent")
# Page Confort : ns.ConfortEvent("option" ou { options }, "ÉVÉNEMENT" ou { événements }, fonction)
EVENT_CONFORT = re.compile(r'ConfortEvent\(\s*(?:"[^"]*"|\{[^}]*\}|[A-Z_]+)\s*,\s*(?:("[A-Z_]+")|\{([^}]*)\})')


def load_index():
    F, E, UI = set(), set(), {}
    for line in open(os.path.join(HERE, "forever_api.txt"), encoding="utf-8"):
        if line.startswith("#") or not line.strip():
            continue
        t, n = line.split()
        (F if t == "F" else E).add(n)
    # UI[nom] = "L" (défini en Lua par l'interface de Blizzard) ou "C" (fonction du client qu'elle appelle)
    for line in open(os.path.join(HERE, "forever_ui.txt"), encoding="utf-8"):
        if not line.startswith("#") and line.strip():
            t, n = line.split()
            UI[n] = t
    return F, E, UI


def load_allow():
    allow = {}
    for i, line in enumerate(open(os.path.join(HERE, "allow.txt"), encoding="utf-8"), 1):
        line = line.rstrip("\n")
        if not line.strip() or line.startswith("#"):
            continue
        parts = line.split(None, 2)
        if len(parts) < 3 or parts[1] not in CATS:
            raise SystemExit("allow.txt:%d : « nom catégorie raison » attendu (catégories : %s)" % (i, ", ".join(CATS)))
        allow[parts[0]] = (parts[1], parts[2])
    return allow


def strip(t):
    t = re.sub(r"--\[(=*)\[.*?\]\1\]", "", t, flags=re.S)
    return re.sub(r"--[^\n]*", "", t)


def nostr(t):
    return re.sub(r'"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'', '""', t)


def scan():
    files = [f for f in sorted(glob.glob(os.path.join(ROOT, "FORGEVER*", "*.lua"))) if not DATA.search(f)]
    src = {os.path.basename(f): open(f, encoding="utf-8").read() for f in files}
    defined = set()
    for t in src.values():
        t2 = nostr(strip(t))
        defined |= set(re.findall(r"\blocal\s+function\s+([A-Za-z_]\w*)", t2))
        for m in re.findall(r"\blocal\s+([A-Za-z_][\w, ]*)", t2):
            defined |= {x.strip() for x in m.split(",")}
        defined |= set(re.findall(r"^\s*function\s+([A-Za-z_]\w*)\s*\(", t2, re.M))
        defined |= set(re.findall(r"^\s*([A-Z][A-Za-z0-9_]*)\s*=", t2, re.M))
        # Fenêtres et objets nommés par l'addon (CreateFrame(…, "WFO…"))
        defined |= set(re.findall(r'CreateFrame\(\s*"[A-Za-z]+"\s*,\s*"([A-Za-z_]\w*)"', strip(t)))
    used, called, events = {}, set(), {}

    def add(table, n, f):
        table.setdefault(n, set()).add(f)

    for f, t in src.items():
        t1 = strip(t)
        t2 = nostr(t1)
        for m in re.finditer(r"(?<![\w.:])(C_[A-Za-z0-9]+)\.([A-Za-z0-9_]+)", t2):
            n = m.group(1) + "." + m.group(2)
            add(used, n, f)
            called.add(n)
        for m in re.finditer(r"(?<![\w.:])([A-Z][A-Za-z0-9_]+)\s*\(", t2):
            add(used, m.group(1), f)
            called.add(m.group(1))
        for m in re.finditer(r"\b(?:pcall|call|safe|hooksecurefunc)\(\s*([A-Z][A-Za-z0-9_]+)\s*[,)]", t2):
            add(used, m.group(1), f)
            called.add(m.group(1))
        for m in re.finditer(r"\b(?:if|and|or|not|elseif)\s+\(?([A-Z][A-Za-z0-9_]+)\s+(?:then|and|or)", t2):
            if not m.group(1).isupper():
                add(used, m.group(1), f)
        for m in re.finditer(r'"([A-Z][A-Z0-9_]{3,})"', t1):
            if EVENT_BEFORE.search(t1[max(0, m.start() - 70):m.start()]):
                add(events, m.group(1), f)
        # Listes d'événements enregistrés en boucle : for _, e in ipairs({ "A", "B", … }) do … RegisterEvent
        for m in EVENT_LOOP.finditer(t1):
            for n in re.findall(r'"([A-Z][A-Z0-9_]{3,})"', m.group(1)):
                add(events, n, f)
        for m in EVENT_CONFORT.finditer(t1):
            for n in re.findall(r'"([A-Z][A-Z0-9_]{3,})"', (m.group(1) or "") + (m.group(2) or "")):
                add(events, n, f)
        # Tables d'événements : local EVENTS = { NOM_EVENEMENT = …, … } (enregistrées en boucle)
        for m in re.finditer(r"\b[A-Z_]*EVENTS\s*=\s*\{(.*?)\n\}", t2, re.S):
            for n in re.findall(r"\b([A-Z][A-Z0-9_]{3,})\s*=", m.group(1)):
                add(events, n, f)
    used = {n: fs for n, fs in used.items() if n not in defined and n not in LUA}
    return used, called, events


# Méthodes du client qui font tourner le code Lua de la fenêtre (OnShow, OnHide, OnClick…) ou le remplacent
RUNS_SCRIPTS = {"Show", "Hide", "SetShown", "Toggle", "SetScript", "SetAttribute", "Click"}


def load_taint_ok():
    ok = {}
    for i, line in enumerate(open(os.path.join(HERE, "taint_ok.txt"), encoding="utf-8"), 1):
        line = line.rstrip("\n")
        if not line.strip() or line.startswith("#"):
            continue
        parts = line.split(None, 1)
        if len(parts) < 2:
            raise SystemExit("taint_ok.txt:%d : « nom raison » attendu" % i)
        ok[parts[0]] = parts[1]
    return ok


def game_code_calls(F, UI):
    """Code Lua de l'interface du jeu lancé directement par l'addon (les suivis hooksecurefunc et HookScript passent
    après le jeu, sans rien écrire chez lui : permis)."""
    files = [f for f in sorted(glob.glob(os.path.join(ROOT, "FORGEVER*", "*.lua"))) if not DATA.search(f)]
    src = {os.path.basename(f): nostr(strip(open(f, encoding="utf-8").read())) for f in files}
    defined = set()
    for t in src.values():
        defined |= set(re.findall(r"^\s*function\s+([A-Za-z_]\w*)\s*\(", t, re.M))
        defined |= set(re.findall(r"^\s*([A-Z][A-Za-z0-9_]*)\s*=", t, re.M))
        defined |= set(re.findall(r'CreateFrame\(\s*"[A-Za-z]+"\s*,\s*"([A-Za-z_]\w*)"', t))
    # Noms locaux de chaque fichier (local function S, local S = …) : à lui, jamais au jeu, dans ce fichier-là
    mine = {}
    for f, t in src.items():
        own = set(re.findall(r"\blocal\s+function\s+([A-Za-z_]\w*)", t))
        for m in re.findall(r"\blocal\s+([A-Za-z_][\w, ]*)", t):
            own |= {x.strip() for x in m.split(",") if x.strip()}
        mine[f] = own
    found = {}

    def add(k, f, i):
        found.setdefault(k, set()).add("%s:%d" % (f, i))

    def method(root, mid, meth, f, i):
        # (les infobulles du jeu sont faites pour être remplies et montrées par les addons)
        # (fenêtres numérotées du jeu, nommées par ses modèles : ChatFrame1EditBox, StaticPopup1, ContainerFrame2Item5…)
        game = UI.get(root) in ("L", "W") or re.match(r"^[A-Z][A-Za-z]+\d+[A-Za-z]*$", root)
        if root in defined or root in mine[f] or root.startswith("C_") or not game or "Tooltip" in root:
            return
        if meth in RUNS_SCRIPTS:
            add(root + mid + ":" + meth, f, i)
        elif meth not in F and meth not in RUNS_SCRIPTS:
            add(root + mid + ":" + meth, f, i)

    for f, t in src.items():
        for i, line in enumerate(t.split("\n"), 1):
            if "hooksecurefunc" in line or "HookScript" in line:
                continue
            for m in re.finditer(r"(?<![\w.:])([A-Za-z_]\w*)\s*\(", line):
                n = m.group(1)
                if UI.get(n) == "L" and n not in F and n not in LUA and n not in defined and n not in mine[f]:
                    add(n, f, i)
            for m in re.finditer(r"\b(?:pcall|xpcall|securecall)\(\s*([A-Za-z_]\w*)\s*[,)]", line):
                n = m.group(1)
                if UI.get(n) == "L" and n not in F and n not in LUA and n not in defined and n not in mine[f]:
                    add(n, f, i)
            for m in re.finditer(r"(?<![\w.:])([A-Z]\w*)((?:\.\w+)*)\s*:\s*(\w+)\s*\(", line):
                method(m.group(1), m.group(2), m.group(3), f, i)
            for m in re.finditer(r"\b(?:pcall|xpcall|securecall)\(\s*([A-Z]\w*)((?:\.\w+)*)\.(\w+)\s*,", line):
                method(m.group(1), m.group(2), m.group(3), f, i)
    return found


def unguarded_calls(names):
    """Appels directs à une fonction peut-être absente de Forever sans protection : ni pcall(Nom, …), ni test
    d'existence (if Nom, Nom and …, and Nom…) dans les 25 lignes qui précèdent (début de la fonction, en pratique)."""
    errors = []
    for f in sorted(glob.glob(os.path.join(ROOT, "FORGEVER*", "*.lua"))):
        if DATA.search(f):
            continue
        lines = nostr(strip(open(f, encoding="utf-8").read())).split("\n")
        for n in sorted(names):
            esc = re.escape(n)
            call = re.compile(r"(?<![\w.:])" + esc + r"\s*\(")
            guard = re.compile(r"\b(?:if|and|or|not|elseif)\s+\(?" + esc + r"\b|\b" + esc + r"\s+(?:and|then)\b"
                               r"|\b(?:pcall|call|safe)\(\s*" + esc + r"\b|type\(\s*" + esc + r"\s*\)")
            for i, line in enumerate(lines):
                if call.search(line) and not guard.search("\n".join(lines[max(0, i - 25):i + 1])):
                    errors.append("%s:%d : appel de %s sans protection (pcall ou test d'existence)"
                                  % (os.path.basename(f), i + 1, n))
    return errors


def restricted_calls():
    """Appels à une fonction que le jeu ferme aux addons dans certains moments (restricted.txt) sans ns.Restricted()
    dans les 25 lignes qui précèdent : le jeu afficherait « action bloquée » au joueur (rapport du 13/12/2026, message du
    jour de la guilde lu pendant un combat). Un simple test d'existence (« Nom and », « Nom then ») n'est pas un appel ;
    un suivi hooksecurefunc non plus."""
    names = []
    for line in open(os.path.join(HERE, "restricted.txt"), encoding="utf-8"):
        if line.strip() and not line.startswith("#"):
            names.append(line.split()[0])
    errors = []
    for f in sorted(glob.glob(os.path.join(ROOT, "FORGEVER*", "*.lua"))):
        if DATA.search(f):
            continue
        lines = nostr(strip(open(f, encoding="utf-8").read())).split("\n")
        # Raccourcis du fichier (« local AH = C_AuctionHouse », « local AH, out = C_AuctionHouse, {} ») : même espace de noms
        alias = {}
        for line in lines:
            for m in re.finditer(r"\blocal\s+([A-Za-z_][\w, ]*?)\s*=\s*([^;]*)", line):
                for a, v in zip(m.group(1).split(","), m.group(2).split(",")):
                    v = re.match(r"\s*(C_\w+)\s*(?:$|and\b|or\b|local\b)", v)
                    if v:
                        alias.setdefault(v.group(1), set()).add(a.strip())
        for n in names:
            space, _, func = n.rpartition(".")
            who = "(?:%s)" % "|".join(sorted({space} | alias.get(space, set()))) + r"\." if space else ""
            if not any(func in line for line in lines):
                continue
            use = re.compile(r"(?<![\w.:])" + who + re.escape(func) + r"\b(?!\s+(?:and|then)\b)")
            for i, line in enumerate(lines):
                if "hooksecurefunc" in line or not use.search(line):
                    continue
                if "Restricted(" not in "\n".join(lines[max(0, i - 25):i + 1]):
                    errors.append("%s:%d : %s est fermée par le jeu pendant un combat, un boss ou un match ; tester"
                                  " ns.Restricted() avant (restricted.txt)" % (os.path.basename(f), i + 1, n))
    return errors


def main():
    F, E, UI = load_index()
    allow = load_allow()
    used, called, events = scan()
    namespaces = {n.split(".")[0] for n in F if "." in n}
    errors, check_fn, unverified = [], set(), []
    for n in sorted(used):
        if n in F:
            check_fn.add(n)
        elif "." not in n and n in namespaces:
            pass  # espace de noms seul (« if C_Item and … »)
        elif n in allow:
            if allow[n][0] == "verifier":
                check_fn.add(n)
                unverified.append(n)
        elif n in UI:
            # Fonction du client appelée par l'interface de Forever : contrôlée en jeu aussi ; une fonction écrite en
            # Lua par Blizzard (UI[n] == "L") peut venir d'un addon chargé à la demande : pas contrôlée en jeu
            if n in called and UI[n] == "C":
                check_fn.add(n)
        else:
            errors.append("%s (%s) : absent de l'API de Forever et non justifié dans allow.txt" % (n, ", ".join(sorted(used[n]))))
    for n in sorted(events):
        if n not in E and n not in allow:
            errors.append("événement %s (%s) : inconnu du client Forever et non justifié dans allow.txt" % (n, ", ".join(sorted(events[n]))))
    errors += unguarded_calls({n for n, (cat, _) in allow.items() if cat in ("verifier", "absent")})
    errors += restricted_calls()
    taint_ok, game_code = load_taint_ok(), game_code_calls(F, UI)
    for k in sorted(game_code):
        if k not in taint_ok:
            errors.append("%s (%s) : code de l'interface du jeu lancé par l'addon, non examiné (justifier dans taint_ok.txt"
                          " ou passer par un suivi hooksecurefunc)" % (k, ", ".join(sorted(game_code[k]))))
    for k in sorted(taint_ok):
        if k not in game_code:
            errors.append("taint_ok.txt : %s n'est plus lancé par l'addon (retirer la ligne)" % k)
    for n in sorted(allow):
        if n not in used and n not in events:
            errors.append("allow.txt : %s n'est plus utilisé par l'addon (retirer la ligne)" % n)
        elif n in F or n in E:
            errors.append("allow.txt : %s est documenté pour Forever (retirer la ligne)" % n)
    # Listes embarquées pour /wfo verif : ce que Forever fournit (documenté ou appelé par son interface) et les
    # anciennes fonctions de secours (allow.txt, catégorie verifier), dont l'absence est normale
    fallback = {n for n, (cat, _) in allow.items() if cat == "verifier"}
    fn, ev = sorted(check_fn), sorted(events)
    lists = [("API_USED", [n for n in fn if n not in fallback], 5), ("API_EVENTS", [n for n in ev if n not in fallback], 4),
             ("API_FALLBACK", [n for n in fn if n in fallback], 5), ("API_EVENTS_FALLBACK", [n for n in ev if n in fallback], 4)]
    out = ["local _, ns = ...", "-- Généré par tools/forever_api/check_api.py : ne pas modifier à la main.",
           "-- Fonctions et événements du jeu utilisés par l'addon ; /wfo verif demande au jeu lesquels existent.",
           "-- API_USED / API_EVENTS : fournis par Forever (documentation de Blizzard ou son interface) ;",
           "-- API_FALLBACK / API_EVENTS_FALLBACK : anciens équivalents essayés en secours (absence normale)."]
    for name, items, per in lists:
        out.append("ns.%s = {" % name)
        for i in range(0, len(items), per):
            out.append("  " + " ".join('"%s",' % n for n in items[i:i + per]))
        out.append("}")
    path = os.path.join(ADDON, "ApiList.lua")
    text = "\n".join(out) + "\n"
    old = open(path, encoding="utf-8").read() if os.path.exists(path) else None
    if old != text:
        open(path, "w", encoding="utf-8", newline="\n").write(text)
        print("ApiList.lua mis à jour")
    known = sum(1 for n in used if n in F or n in UI)
    print("API de Forever : %d noms du jeu utilisés (%d connus de Forever, %d justifiés), %d événements ; %d contrôlés en jeu"
          % (len(used), known, sum(1 for n in used if n in allow), len(events), len(fn) + len(ev)))
    if unverified:
        print("   fonctions non documentées à confirmer en jeu (/wfo verif) : %d" % len(unverified))
    if errors:
        for e in errors:
            print("ÉCHEC  " + e)
        sys.exit(1)


if __name__ == "__main__":
    main()
