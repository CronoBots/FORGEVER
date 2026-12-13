"""Annonce Discord par le bot (tools/discord/envoyer_annonce.py), sans réseau : GitHub, cfwidget et Discord sont simulés.

Vérifie : deux messages (anglais puis français) avec toutes les notes, dans les limites de Discord ; pas d'annonce sans
release ou pour une vieille release ; pas de doublon (annonce déjà là, même postée à la main, ou passage interrompu) ;
attente du fichier sur CurseForge (ou 30 minutes après la release) ; messages postés puis publiés, sans aucune mention ;
erreurs expliquées sans jamais afficher le jeton.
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

    def __init__(self, parue=None, salon=(), vu_apres=0, refus=None, sans_encadre=False):
        self.parue, self.salon, self.vu_apres, self.refus = parue, list(salon), vu_apres, refus
        self.sans_encadre = sans_encadre
        self.appels, self.lectures_cf, self.n = [], 0, 40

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
            return {"id": url.split("/")[-2], "flags": 1}
        if method == "DELETE":
            return {}
        if url.endswith("/messages") and method == "POST":
            self.n += 1
            corps = json.loads(data)
            return {"id": str(self.n), "flags": 0, "author": {"bot": True}, "content": corps["content"],
                    "embeds": [] if self.sans_encadre else corps.get("embeds", [])}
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
num, msgs = annonce.messages("3.10.0")
en, fr = msgs
check("deux messages : l'anglais puis le français", en["content"].startswith("## FORGEVER 3.10.0 is out")
      and fr["content"].startswith("## FORGEVER 3.10.0 est là"), [m["content"][:30] for m in msgs])
check("le groupe Important en clair, en citation", "> **After this update" in en["content"] and "> **Après cette mise à jour" in fr["content"])
desc_en = "\n".join(e["description"] for e in en["embeds"])
desc_fr = "\n".join(e["description"] for e in fr["embeds"])
check("toutes les notes, plus de résumé « Et aussi »",
      desc_en.count("\n- ") + 1 >= 28 and "**Guild games.**" in desc_en and "**Jeux de la guilde.**" in desc_fr
      and "**Fixes**" in desc_en and "**Corrections**" in desc_fr and "Et aussi" not in desc_fr and "Also " not in desc_en,
      desc_en.count("\n- "))
check("pas de commentaire des notes (cartes du jeu)", "<!--" not in desc_en + desc_fr)
check("encadré relié à CurseForge, /wfo notes en bas", en["embeds"][0].get("url") == annonce.LIEN
      and "/wfo notes" in en["embeds"][-1]["footer"]["text"])
check("dans les limites de Discord", all(annonce.verifier(m) is None for m in msgs),
      [annonce.verifier(m) for m in msgs])
# La version du .toc doit tenir aussi : sinon le bot refuserait de l'annoncer
try:
    annonce.messages(E.version_toc())
    ok = True
except ValueError as e:
    ok = str(e)
check("annonce de la version du .toc dans les limites de Discord", ok is True, ok)
# Une version très longue : coupée en plusieurs encadrés entre deux puces
long = annonce.morceaux(["**New**\n" + "\n".join(f"- **Point {i}.** " + "x" * 150 for i in range(40))], annonce.LIMITE_ENCADRE)
check("notes très longues : plusieurs encadrés, coupés entre deux puces",
      len(long) == 2 and all(len(d) <= annonce.LIMITE_ENCADRE for d in long) and long[1].startswith("- **Point"), [len(d) for d in long])
manuelle = en["content"] + "\n\n" + fr["content"]

m = Monde(parue=None)
rc, out = lancer(m)
check("pas de release GitHub : rien n'est posté", rc == 0 and not m.posts() and "pas d'annonce" in out, out)

m = Monde(parue=maintenant - timedelta(days=5))
rc, out = lancer(m)
check("release de plus de 3 jours : rien n'est posté", rc == 0 and not m.posts() and "trop ancienne" in out, out)

m = Monde(parue=maintenant - timedelta(minutes=40), salon=[{"id": "7", "content": manuelle, "flags": 1, "author": {"bot": False}}])
rc, out = lancer(m)
check("annonce déjà postée à la main (les deux langues) : pas de doublon", rc == 0 and not m.posts() and out.count("déjà dans") == 2, out)

m = Monde(parue=maintenant - timedelta(minutes=40), salon=[{"id": "8", "content": en["content"], "flags": 0, "author": {"bot": True}}])
rc, out = lancer(m)
fins = [a[1].split("/channels/")[1] for a in m.posts()]
check("passage interrompu (anglais posté, pas publié) : l'anglais publié, le français posté puis publié",
      rc == 0 and len(fins) == 3 and fins[0].endswith("/messages/8/crosspost") and fins[1].endswith("/messages")
      and fins[2].endswith("/messages/41/crosspost"), fins)

m = Monde(parue=maintenant - timedelta(minutes=5))
rc, out = lancer(m)
p = m.posts()
corps = [json.loads(a[2]) for a in p if a[1].endswith("/messages")]
check("fichier vu sur CurseForge : chaque message posté puis publié",
      rc == 0 and len(p) == 4 and p[1][1].endswith("/messages/41/crosspost") and p[3][1].endswith("/messages/42/crosspost"), p)
check("les messages sont ceux de annonce.py, sans aucune mention",
      [c["content"] for c in corps] == [en["content"], fr["content"]] and corps[0]["embeds"] == en["embeds"]
      and all(c.get("allowed_mentions") == {"parse": []} for c in corps))
check("rien n'attend quand le fichier est déjà là", not any(a[0] == "SLEEP" for a in m.appels))

h = Horloge(maintenant)
m = Monde(parue=maintenant - timedelta(minutes=2), vu_apres=999)
rc, out = lancer(m, horloge=h)
attendu = (h.t - (maintenant - timedelta(minutes=2))).total_seconds() / 60
check("fichier jamais vu sur cfwidget : posté 30 minutes après la release, pas avant",
      rc == 0 and len(m.posts()) == 4 and E.ATTENTE <= attendu < E.ATTENTE + E.PAS / 60 and "30 minutes" in out, (attendu, out))

h = Horloge(maintenant)
m = Monde(parue=maintenant - timedelta(minutes=1), vu_apres=3)
rc, out = lancer(m, horloge=h)
check("fichier vu au 4e essai : posté sans attendre la fin des 30 minutes",
      rc == 0 and len(m.posts()) == 4 and "vue sur CurseForge" in out and (h.t - maintenant).total_seconds() == 3 * E.PAS, out)

m = Monde(parue=maintenant - timedelta(minutes=5), sans_encadre=True)
rc, out = lancer(m)
check("encadré retiré par Discord (droit « Intégrer des liens » absent) : message effacé, rien de publié, échec expliqué",
      rc == 1 and any(a[0] == "DELETE" and a[1].endswith("/messages/41") for a in m.appels)
      and not any(a[1].endswith("/crosspost") for a in m.appels) and "Intégrer des liens" in out, out)

m = Monde(parue=maintenant - timedelta(minutes=5), refus=403)
rc, out = lancer(m)
check("droits manquants : échec expliqué", rc == 1 and "Envoyer des messages" in out and "Missing Permissions" in out, out)
check("le jeton n'est jamais affiché", JETON not in out)

m = Monde(parue=maintenant - timedelta(minutes=5))
rc, out = lancer(m, jeton=None)
check("sans le secret du bot : échec visible, rien n'est posté", rc == 1 and not m.posts(), out)

m = Monde(parue=maintenant - timedelta(minutes=5))
rc, out = lancer(m, argv=("3.10.0", "--essai"))
check("--essai : montre l'annonce sans rien poster", rc == 0 and not m.posts() and "is out" in out and "Jeux de la guilde" in out, out)

if fails:
    print(f"ÉCHEC {fails} vérification(s) de l'annonce Discord")
    sys.exit(1)
print("ANNONCE DISCORD OK")
