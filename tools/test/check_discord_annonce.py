"""Annonce Discord par le bot (tools/discord/envoyer_annonce.py), sans réseau : GitHub, cfwidget et Discord sont simulés.

Vérifie : le format des annonces (titre, Important en citation, points forts, puis toutes les autres notes par groupe,
lien CurseForge à la fin), coupé en messages de 2 000 caractères au plus ; pas d'annonce sans release ou pour une vieille
release ; pas de doublon des messages du bot (passage relancé ou interrompu) ; remplacement des messages du bot ;
attente du fichier sur CurseForge (ou 30 minutes après la release) ; messages postés dans l'ordre puis publiés, sans
aucune mention ; erreurs expliquées sans jamais afficher le jeton.
"""
import io
import json
import os
import sys
import urllib.error
from contextlib import redirect_stdout
from datetime import datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "discord"))
import annonce  # noqa: E402
import envoyer_annonce as E  # noqa: E402

JETON = "jeton-de-test-secret"
BOT = "1581312263271489629"
fails = 0


def check(label, ok, extra=None):
    global fails
    print(("OK     " if ok else "ÉCHEC  ") + label + ("" if ok or extra is None else f" : {extra}"))
    if not ok:
        fails += 1


def iso(t):
    return t.strftime("%Y-%m-%dT%H:%M:%S.000000+00:00")


class Monde:
    """Réponses simulées et appels reçus."""

    def __init__(self, parue=None, salon=(), vu_apres=0, refus=None):
        self.parue, self.salon, self.vu_apres, self.refus = parue, list(salon), vu_apres, refus
        self.appels, self.lectures_cf, self.n = [], 0, 40

    def requete(self, url, headers=None, data=None, method=None):
        self.appels.append((method or "GET", url, data))
        if "api.github.com" in url:
            if self.parue is None:
                raise urllib.error.HTTPError(url, 404, "Not Found", {}, None)
            return {"draft": False, "published_at": self.parue.strftime("%Y-%m-%dT%H:%M:%SZ")}
        if "cfwidget" in url:
            self.lectures_cf += 1
            return {"files": [{"display": "v3.10.0" if self.lectures_cf > self.vu_apres else "v3.9.10"}]}
        if url.endswith("/users/@me"):
            return {"id": BOT}
        if url.endswith("/messages?limit=50"):
            return list(reversed(self.salon))  # Discord : le plus récent d'abord
        if self.refus and method == "POST":
            raise urllib.error.HTTPError(url, self.refus, "Forbidden", {},
                                         io.BytesIO(json.dumps({"message": "Missing Permissions", "code": 50013}).encode()))
        if method == "DELETE":
            return {}
        if url.endswith("/crosspost"):
            return {"id": url.split("/")[-2], "flags": 1}
        if url.endswith("/messages") and method == "POST":
            self.n += 1
            return {"id": str(self.n), "flags": 0, "author": {"id": BOT, "bot": True}, "content": json.loads(data)["content"]}
        if method == "PATCH":  # message corrigé sur place
            return {"id": url.split("/")[-1], "flags": 1, "content": json.loads(data)["content"]}
        raise AssertionError("appel inattendu " + url)

    def posts(self):
        return [a for a in self.appels if a[0] == "POST"]

    def postes(self):
        return [json.loads(a[2]) for a in self.appels if a[0] == "POST" and a[1].endswith("/messages")]


def lancer(monde, argv=("3.10.0",), jeton=JETON, horloge=None):
    E.requete = monde.requete
    E.DEPOT = "test/forgever"
    if jeton:
        os.environ["DISCORD_BOT_TOKEN"] = jeton
    else:
        os.environ.pop("DISCORD_BOT_TOKEN", None)
    reel = E.attendre
    dormir = (lambda s: horloge.avance(s)) if horloge else (lambda s: monde.appels.append(("SLEEP", s, None)))
    E.attendre = lambda v, parue: reel(v, parue, dormir=dormir, horloge=horloge)
    out = io.StringIO()
    with redirect_stdout(out):
        rc = E.main(list(argv))
    E.attendre = reel
    return rc, out.getvalue()


class Horloge:
    def __init__(self, t):
        self.t = t

    def __call__(self):
        return self.t

    def avance(self, s):
        self.t += timedelta(seconds=s)


maintenant = datetime.now(timezone.utc)
num, msgs = annonce.messages("3.10.0")
tout = "\n".join(msgs)

# --- Le format, comme les annonces d'avant, avec toutes les notes
check("dans les limites de Discord (2 000 caractères par message)", all(len(m) <= annonce.LIMITE for m in msgs),
      [len(m) for m in msgs])
check("l'anglais d'abord, puis le français", msgs[0].startswith("## FORGEVER 3.10.0 is out")
      and any(m.startswith("## FORGEVER 3.10.0 est là") for m in msgs[1:]), [m[:30] for m in msgs])
check("le groupe Important en citation",
      "> **After this update, fully exit" in msgs[0] and "> **Après cette mise à jour" in tout)
check("les points forts avec leur texte court, juste sous le titre",
      "- **Talents for every class.** Plan the talents of any class, point by point.\n" in msgs[0])
check("plus de résumé « Et aussi » : chaque autre point est listé",
      "Also 9 more" not in tout and "Et aussi" not in tout and "- **Guild games.** Tables for several players" in tout
      and "- **Jeux de la guilde.**" in tout and "- **Your settings carried over.**" in tout
      and "- **Personnages.** Ton expérience" in tout)
check("un titre par groupe", all(t in tout for t in ("### More new features", "### Improvements", "### Fixes",
                                                     "### Autres nouveautés", "### Améliorations", "### Corrections")))
check("pas de commentaire des notes (cartes du jeu)", "<!--" not in tout)
check("/wfo notes à la fin de chaque langue", "All the notes in game with `/wfo notes`." in tout
      and "Toutes les notes en jeu avec `/wfo notes`." in tout)
check("le lien CurseForge tout à la fin, une seule fois", msgs[-1].endswith("\n" + annonce.LIEN) and tout.count(annonce.LIEN) == 1)
check("pas d'encadré : du texte simple", all(isinstance(m, str) for m in msgs))
coupes = [m.splitlines()[0] for m in msgs]
check("coupé de préférence avant un groupe", all(c.startswith("## ") or c.startswith("### ") for c in coupes), coupes)
try:
    annonce.messages(E.version_toc())
    ok = True
except ValueError as e:
    ok = str(e)
check("annonce de la version du .toc constructible", ok is True, ok)
long = annonce.couper(["## T", "### New\n" + "\n".join(f"- **Point {i}.** " + "x" * 150 for i in range(40)), "fin"])
check("groupe trop long pour un message : coupé entre deux puces",
      len(long) >= 4 and all(len(m) <= annonce.LIMITE for m in long) and long[2].startswith("- **Point"), [len(m) for m in long])

# --- Le bot
m = Monde(parue=None)
rc, out = lancer(m)
check("pas de release GitHub : rien n'est posté", rc == 0 and not m.posts() and "pas d'annonce" in out, out)

m = Monde(parue=maintenant - timedelta(days=5))
rc, out = lancer(m)
check("release de plus de 3 jours : rien n'est posté", rc == 0 and not m.posts() and "trop ancienne" in out, out)

m = Monde(parue=maintenant - timedelta(minutes=5))
rc, out = lancer(m)
p = m.posts()
check("fichier vu sur CurseForge : chaque message posté puis publié, dans l'ordre",
      rc == 0 and [c["content"] for c in m.postes()] == msgs and len(p) == 2 * len(msgs)
      and p[1][1].endswith("/messages/41/crosspost") and p[-1][1].endswith(f"/messages/{40 + len(msgs)}/crosspost"),
      [a[1][-30:] for a in p])
check("aucune mention possible", all(c.get("allowed_mentions") == {"parse": []} for c in m.postes()))
check("rien n'attend quand le fichier est déjà là", not any(a[0] == "SLEEP" for a in m.appels))

parue = maintenant - timedelta(minutes=40)
deja = [{"id": "7", "content": "", "author": {"id": "999", "bot": False}, "timestamp": iso(parue + timedelta(minutes=5)), "flags": 1}]
deja += [{"id": str(10 + i), "content": c, "author": {"id": BOT, "bot": True},
          "timestamp": iso(parue + timedelta(minutes=31, seconds=i)), "flags": 1} for i, c in enumerate(msgs)]
m = Monde(parue=parue, salon=deja)
rc, out = lancer(m)
check("annonce du bot déjà complète (relance) : rien n'est reposté", rc == 0 and not m.posts()
      and out.count("déjà dans") == len(msgs), out)

interrompu = [dict(deja[1], flags=0)]  # le 1er message posté mais pas publié, les autres absents
m = Monde(parue=parue, salon=interrompu)
rc, out = lancer(m)
fins = [a[1].split("/channels/")[1] for a in m.posts()]
check("passage interrompu : le 1er publié, les suivants postés puis publiés",
      rc == 0 and fins[0].endswith("/messages/10/crosspost") and [c["content"] for c in m.postes()] == msgs[1:], fins)

# Notes corrigées après l'annonce (24/12/2026, ligne ajoutée à la 3.12.0) : le texte change, l'annonce n'est pas repostée
corrige = [dict(d, content=d["content"] + "\n- ligne d'avant la correction") if i in (1, len(msgs)) else d
           for i, d in enumerate(deja)]
m = Monde(parue=parue, salon=corrige)
rc, out = lancer(m)
change = [json.loads(a[2])["content"] for a in m.appels if a[0] == "PATCH"]
check("notes corrigées après l'annonce : rien n'est reposté, seuls les messages changés sont corrigés sur place",
      rc == 0 and not m.posts() and change == [msgs[i] for i, d in enumerate(corrige[1:]) if d["content"] != msgs[i]] and change, (change, out))
# Notes raccourcies après l'annonce (02/01/2027, la 3.15.2) : les messages en trop s'en vont, les autres restent
long = corrige + [dict(deja[-1], id=str(90 + i), content=f"- ancienne ligne {i}",
                       timestamp=iso(parue + timedelta(minutes=50 + i))) for i in range(3)]
m = Monde(parue=parue, salon=long)
rc, out = lancer(m)
check("notes raccourcies : les 3 messages en trop du bot effacés, rien d'autre, rien de reposté",
      rc == 0 and not m.posts() and [a[1].split("/")[-1] for a in m.appels if a[0] == "DELETE"] == ["90", "91", "92"], out)
m = Monde(parue=parue, salon=corrige[:3])
rc, out = lancer(m)
check("notes corrigées pendant une annonce interrompue : seule la suite est postée",
      rc == 0 and [c["content"] for c in m.postes()] == msgs[2:], out)
autre = [dict(d, content=d["content"].replace("3.10.0", "3.9.10") + "\n.") for d in deja[1:]]
m = Monde(parue=parue, salon=autre)
rc, out = lancer(m)
check("annonce d'une autre version dans le salon : celle-ci est postée en entier",
      rc == 0 and [c["content"] for c in m.postes()] == msgs, out)

ancien = [{"id": "5", "content": msgs[0], "author": {"id": BOT, "bot": True}, "timestamp": iso(parue - timedelta(days=3)), "flags": 1}]
m = Monde(parue=parue, salon=ancien)
rc, out = lancer(m)
check("un message du bot d'avant la release ne compte pas", rc == 0 and len(m.postes()) == len(msgs), out)

anciens = [{"id": "20", "content": "## FORGEVER 3.10.0 is out\n> ancien format", "author": {"id": BOT, "bot": True},
            "timestamp": iso(parue + timedelta(minutes=31)), "flags": 1},
           {"id": "21", "content": "## FORGEVER 3.10.0 est là", "author": {"id": BOT, "bot": True},
            "timestamp": iso(parue + timedelta(minutes=32)), "flags": 1},
           {"id": "22", "content": "", "author": {"id": "999", "bot": False}, "timestamp": iso(parue + timedelta(minutes=33)), "flags": 1}]
m = Monde(parue=parue, salon=anciens)
rc, out = lancer(m, argv=("3.10.0", "--remplacer"))
effaces = [a[1].rsplit("/", 1)[-1] for a in m.appels if a[0] == "DELETE"]
check("--remplacer : les messages du bot depuis la release effacés (pas ceux des autres), puis tout reposté",
      rc == 0 and effaces == ["20", "21"] and [c["content"] for c in m.postes()] == msgs, (effaces, out))
premier_post = next(i for i, a in enumerate(m.appels) if a[0] == "POST")
dernier_delete = max(i for i, a in enumerate(m.appels) if a[0] == "DELETE")
check("--remplacer : effacés avant de reposter", dernier_delete < premier_post)

h = Horloge(maintenant)
m = Monde(parue=maintenant - timedelta(minutes=2), vu_apres=999)
rc, out = lancer(m, horloge=h)
attendu = (h.t - (maintenant - timedelta(minutes=2))).total_seconds() / 60
check("fichier jamais vu sur cfwidget : posté 30 minutes après la release, pas avant",
      rc == 0 and len(m.postes()) == len(msgs) and E.ATTENTE <= attendu < E.ATTENTE + E.PAS / 60 and "30 minutes" in out,
      (attendu, out))

h = Horloge(maintenant)
m = Monde(parue=maintenant - timedelta(minutes=1), vu_apres=3)
rc, out = lancer(m, horloge=h)
check("fichier vu au 4e essai : posté sans attendre la fin des 30 minutes",
      rc == 0 and len(m.postes()) == len(msgs) and "vue sur CurseForge" in out
      and (h.t - maintenant).total_seconds() == 3 * E.PAS, out)

m = Monde(parue=maintenant - timedelta(minutes=5), refus=403)
rc, out = lancer(m)
check("droits manquants : échec expliqué", rc == 1 and "Envoyer des messages" in out and "Missing Permissions" in out, out)
check("le jeton n'est jamais affiché", JETON not in out)

m = Monde(parue=maintenant - timedelta(minutes=5))
rc, out = lancer(m, jeton=None)
check("sans le secret du bot : échec visible, rien n'est posté", rc == 1 and not m.posts(), out)

m = Monde(parue=maintenant - timedelta(minutes=5))
rc, out = lancer(m, argv=("3.10.0", "--essai"))
check("--essai : montre l'annonce sans rien poster", rc == 0 and not m.posts() and "is out" in out
      and "Jeux de la guilde" in out, out)

# Version très fournie (la 3.15.1, avec une limite plus basse : la 3.15.2 a été raccourcie le 02/01/2027) : les points forts, puis les titres seuls, aucun oublié ; une version ordinaire garde tout
T = E.texte_annonce
trop, T.TROP = T.TROP, 3
pleins, courts = T.assembler("3.15.1")[1], T.messages("3.15.1")[1]
T.TROP = trop
L = T.LANGUES["fr"]
_, _, autres = T.points(T.lire_version((T.ROOT / L["fichier"]).read_text(encoding="utf-8"), "3.15.1")[1], L)
n_titres = sum(len(v) for v in T.titres(autres).values())
fr = "\n".join(courts[len(courts) // 2:])
check("version très fournie : titres seuls, aucun oublié, peu de messages",
      len(pleins) > 3 >= len(courts) and max(map(len, courts)) <= T.LIMITE and courts[-1].endswith(T.LIEN)
      and n_titres == sum(len(v) for v in autres.values()) and all(x in fr for v in T.titres(autres).values() for x in v),
      (len(pleins), len(courts)))
check("version ordinaire : les notes entières", T.messages("3.15.1")[1] == T.assembler("3.15.1")[1])

if fails:
    print(f"ÉCHEC {fails} vérification(s) de l'annonce Discord")
    sys.exit(1)
print("ANNONCE DISCORD OK")
