"""Annonce Discord par le bot (tools/discord/envoyer_annonce.py), sans réseau : GitHub, cfwidget et Discord sont simulés.

Vérifie : pas d'annonce sans release ou pour une vieille release, pas de doublon (annonce déjà là, même postée à la main),
attente du fichier sur CurseForge (ou 30 minutes après la release), message posté puis publié, aucune mention, erreurs
expliquées sans jamais afficher le jeton.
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
fails = 0


def check(label, ok, extra=None):
    global fails
    print(("OK     " if ok else "ÉCHEC  ") + label + ("" if ok or extra is None else f" : {extra}"))
    if not ok:
        fails += 1


class Monde:
    """Réponses simulées et appels reçus."""

    def __init__(self, parue=None, salon=(), vu_apres=0, refus=None):
        self.parue, self.salon, self.vu_apres, self.refus = parue, list(salon), vu_apres, refus
        self.appels, self.lectures_cf = [], 0

    def requete(self, url, headers=None, data=None, method=None):
        self.appels.append((method or "GET", url, data))
        if "api.github.com" in url:
            if self.parue is None:
                raise urllib.error.HTTPError(url, 404, "Not Found", {}, None)
            return {"draft": False, "published_at": self.parue.strftime("%Y-%m-%dT%H:%M:%SZ")}
        if "cfwidget" in url:
            self.lectures_cf += 1
            vue = self.lectures_cf > self.vu_apres
            return {"files": [{"display": "v3.10.0" if vue else "v3.9.10"}]}
        if url.endswith("/messages?limit=50"):
            return self.salon
        if self.refus and method == "POST":
            raise urllib.error.HTTPError(url, self.refus, "Forbidden", {},
                                         io.BytesIO(json.dumps({"message": "Missing Permissions", "code": 50013}).encode()))
        if url.endswith("/crosspost"):
            return {"id": "42", "flags": 1}
        if url.endswith("/messages") and method == "POST":
            return {"id": "42", "flags": 0, "author": {"bot": True}, "content": json.loads(data)["content"]}
        raise AssertionError("appel inattendu " + url)

    def posts(self):
        return [a for a in self.appels if a[0] == "POST"]


def lancer(monde, argv=("3.10.0",), jeton=JETON, horloge=None):
    E.requete = monde.requete
    E.time.sleep = lambda s: monde.appels.append(("SLEEP", s, None))
    os.environ["GITHUB_REPOSITORY"] = "test/forgever"
    E.DEPOT = "test/forgever"
    if jeton:
        os.environ["DISCORD_BOT_TOKEN"] = jeton
    else:
        os.environ.pop("DISCORD_BOT_TOKEN", None)
    if horloge:
        reel = E.attendre
        E.attendre = lambda v, parue: reel(v, parue, dormir=lambda s: horloge.avance(s), horloge=horloge)
    out = io.StringIO()
    with redirect_stdout(out):
        rc = E.main(list(argv))
    if horloge:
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
texte = annonce.annonce("3.10.0")
premiere = texte.splitlines()[0]
check("annonce de la 3.10.0 : 2 000 caractères au plus", len(texte) <= annonce.LIMITE, len(texte))

m = Monde(parue=None)
rc, out = lancer(m)
check("pas de release GitHub : rien n'est posté", rc == 0 and not m.posts() and "pas d'annonce" in out, out)

m = Monde(parue=maintenant - timedelta(days=5))
rc, out = lancer(m)
check("release de plus de 3 jours : rien n'est posté", rc == 0 and not m.posts() and "trop ancienne" in out, out)

m = Monde(parue=maintenant - timedelta(minutes=40), salon=[{"id": "7", "content": texte, "flags": 1, "author": {"bot": False}}])
rc, out = lancer(m)
check("annonce déjà postée à la main : pas de doublon", rc == 0 and not m.posts() and "déjà annoncée" in out, out)

m = Monde(parue=maintenant - timedelta(minutes=40), salon=[{"id": "8", "content": texte, "flags": 0, "author": {"bot": True}}])
rc, out = lancer(m)
check("annonce du bot pas encore publiée (passage interrompu) : seulement publiée",
      rc == 0 and [a[1].rsplit("/", 1)[-1] for a in m.posts()] == ["crosspost"], m.posts())

m = Monde(parue=maintenant - timedelta(minutes=5))
rc, out = lancer(m)
p = m.posts()
corps = json.loads(p[0][2]) if p else {}
check("fichier vu sur CurseForge : message posté puis publié", rc == 0 and len(p) == 2 and p[1][1].endswith("/messages/42/crosspost"), p)
check("le message est l'annonce de annonce.py, sans aucune mention",
      corps.get("content") == texte and corps.get("allowed_mentions") == {"parse": []})
check("rien n'attend quand le fichier est déjà là", not any(a[0] == "SLEEP" for a in m.appels))

h = Horloge(maintenant)
m = Monde(parue=maintenant - timedelta(minutes=2), vu_apres=999)
rc, out = lancer(m, horloge=h)
attendu = (h.t - (maintenant - timedelta(minutes=2))).total_seconds() / 60
check("fichier jamais vu sur cfwidget : posté 30 minutes après la release, pas avant",
      rc == 0 and len(m.posts()) == 2 and E.ATTENTE <= attendu < E.ATTENTE + E.PAS / 60 and "30 minutes" in out, (attendu, out))

h = Horloge(maintenant)
m = Monde(parue=maintenant - timedelta(minutes=1), vu_apres=3)
rc, out = lancer(m, horloge=h)
check("fichier vu au 4e essai : posté sans attendre la fin des 30 minutes",
      rc == 0 and len(m.posts()) == 2 and "vue sur CurseForge" in out and (h.t - maintenant).total_seconds() == 3 * E.PAS, out)

m = Monde(parue=maintenant - timedelta(minutes=5), refus=403)
rc, out = lancer(m)
check("droits manquants : échec expliqué", rc == 1 and "Envoyer des messages" in out and "Missing Permissions" in out, out)
check("le jeton n'est jamais affiché", JETON not in out)

m = Monde(parue=maintenant - timedelta(minutes=5))
rc, out = lancer(m, jeton=None)
check("sans le secret du bot : échec visible, rien n'est posté", rc == 1 and not m.posts(), out)

m = Monde(parue=maintenant - timedelta(minutes=5))
rc, out = lancer(m, argv=("3.10.0", "--essai"))
check("--essai : montre l'annonce sans rien poster", rc == 0 and not m.posts() and premiere in out, out)

if fails:
    print(f"ÉCHEC {fails} vérification(s) de l'annonce Discord")
    sys.exit(1)
print("ANNONCE DISCORD OK")
