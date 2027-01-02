"""Annonce Discord d'une version publiée, postée par le bot FORGEVER dans #📢・announcements puis « publiée » (envoyée
aux serveurs qui suivent le salon). Lancé par .github/workflows/annonce-discord.yml après chaque publication.

    python -X utf8 tools/discord/envoyer_annonce.py                 version du .toc
    python -X utf8 tools/discord/envoyer_annonce.py 3.10.0
    python -X utf8 tools/discord/envoyer_annonce.py --remplacer     efface les messages du bot depuis la release, reposte
    python -X utf8 tools/discord/envoyer_annonce.py --essai         dit ce qui serait fait, sans rien poster

Dans l'ordre :
1. la version doit avoir sa release GitHub (créée par la publication), parue depuis 3 jours au plus ;
2. un message déjà posté par le bot depuis la release n'est pas reposté (passage interrompu ou relancé), même si les
   notes ont été corrigées depuis (--remplacer pour reposter l'annonce avec les notes corrigées). Le bot ne
   reconnaît que ses propres messages : sans l'option « Message Content » (que l'application n'a pas), Discord lui
   cache le texte des messages des autres. Une annonce postée à la main ne l'arrête donc pas ;
3. attente du fichier sur CurseForge : la version vue sur api.cfwidget.com, ou au plus ATTENTE minutes après la release
   (cfwidget relit CurseForge avec plusieurs heures de retard ; CurseForge montre un nouveau fichier en un quart d'heure
   environ) ;
4. les messages de tools/discord/annonce.py (l'anglais puis le français, toutes les notes, le lien à la fin) sont
   postés dans l'ordre, puis publiés.

Le jeton du bot vient du secret DISCORD_BOT_TOKEN : il n'est jamais affiché ni écrit. Droits du bot sur ce seul salon :
« Voir le salon », « Envoyer des messages » (qui permet aussi de publier et d'effacer ses propres messages), « Voir les
anciens messages » et « Intégrer des liens » (la carte CurseForge ; donné à @everyone par défaut sur un serveur).
"""
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import annonce as texte_annonce  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SALON = os.environ.get("DISCORD_ANNOUNCE_CHANNEL", "1581277469913124894")
DEPOT = os.environ.get("GITHUB_REPOSITORY", "")
API = "https://discord.com/api/v10"
CFWIDGET = "https://api.cfwidget.com/wow/addons/forgever"
AGENT = "DiscordBot (https://www.curseforge.com/wow/addons/forgever, 1.0)"
ATTENTE = 30        # minutes après la release, au plus, avant de poster sans avoir vu le fichier sur cfwidget
PAS = 120           # secondes entre deux lectures de cfwidget
AGE_MAX = 3         # jours : une release plus ancienne n'est plus annoncée
CROSSPOSTED = 1 << 0


def requete(url, headers=None, data=None, method=None):
    for essai in range(3):
        req = urllib.request.Request(url, data=data, method=method, headers={"User-Agent": AGENT, **(headers or {})})
        try:
            with urllib.request.urlopen(req, timeout=30) as r:
                corps = r.read()
            return json.loads(corps) if corps else {}
        except urllib.error.HTTPError as e:
            if e.code != 429 or essai == 2 or "discord.com" not in url:
                raise
            try:  # Discord demande d'attendre un peu (quelques messages d'affilée)
                attente = float(json.load(e).get("retry_after", 2))
            except (ValueError, OSError, AttributeError):
                attente = 2
            time.sleep(min(attente, 30) + 0.5)


def version_toc():
    m = re.search(r"^## Version:\s*([0-9][0-9.]*)", (ROOT / "FORGEVER" / "FORGEVER.toc").read_text(encoding="utf-8"), re.M)
    if not m:
        sys.exit("Version introuvable dans FORGEVER.toc.")
    return m.group(1)


def date(iso):
    return datetime.fromisoformat(iso.replace("Z", "+00:00"))


def release_github(v):
    """Date de parution (datetime) de la release vX.Y.Z, ou None si elle n'existe pas (ou n'est qu'un brouillon)."""
    if not DEPOT:
        sys.exit("GITHUB_REPOSITORY absent : impossible de vérifier la release.")
    jeton = os.environ.get("GITHUB_TOKEN", "").strip()
    try:
        d = requete(f"https://api.github.com/repos/{DEPOT}/releases/tags/v{v}",
                    {"Accept": "application/vnd.github+json", **({"Authorization": "Bearer " + jeton} if jeton else {})})
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        raise
    if d.get("draft") or not d.get("published_at"):
        return None
    return date(d["published_at"])


def vue_sur_curseforge(v):
    try:
        d = requete(CFWIDGET)
    except (urllib.error.URLError, ValueError, OSError):
        return False
    return any(re.search(r"(^|[^0-9.])v?" + re.escape(v) + r"($|[^0-9.])", str(f.get("display", "")))
               for f in d.get("files") or [])


def mes_messages(auth, moi, depuis):
    """Les messages du bot dans le salon depuis la release, du plus ancien au plus récent (50 derniers du salon)."""
    recents = requete(f"{API}/channels/{SALON}/messages?limit=50", auth)
    miens = [m for m in recents if (m.get("author") or {}).get("id") == moi and date(m["timestamp"]) >= depuis]
    return sorted(miens, key=lambda m: m["timestamp"])


def deja_postes(miens, msgs):
    """Pour chaque message de l'annonce, celui du bot qui en tient lieu (None : à poster). Le texte exact d'abord ; si
    les notes ont changé depuis, le rang du message dans l'annonce de cette version."""
    titres = {c.splitlines()[0] for c in msgs if c.startswith("## ")}
    suite, dedans = [], False
    for m in miens:
        c = m.get("content") or ""
        if c.startswith("## "):  # titre d'une annonce : celle de cette version, ou d'une autre parue entre-temps
            dedans = c.splitlines()[0] in titres
        elif c in msgs and c != texte_annonce.LIEN:
            dedans = True
        if dedans:
            suite.append(m)
    textes = {m.get("content"): m for m in suite}
    if all(c in msgs for c in textes):
        return [textes.get(c) for c in msgs]
    return [suite[i] if i < len(suite) else None for i in range(len(msgs))]


def en_trop(miens, msgs, deja):
    """Messages du bot qui restent d'une annonce de cette version devenue plus courte (notes raccourcies) : tout ce qui
    suit son titre anglais ou français, jusqu'au titre d'une autre version. Jamais pendant un premier envoi."""
    if any(m is None for m in deja):
        return []
    titres = {c.splitlines()[0] for c in msgs if c.startswith("## ")}
    gardes, dedans, trop = {m["id"] for m in deja}, False, []
    for m in miens:
        c = m.get("content") or ""
        if c.startswith("## "):
            dedans = c.splitlines()[0] in titres
        if dedans and m["id"] not in gardes:
            trop.append(m)
    return trop


def attendre(v, parue, dormir=time.sleep, horloge=None):
    """Attend que cfwidget montre la version, ou ATTENTE minutes après la release. Rend la raison du départ."""
    horloge = horloge or (lambda: datetime.now(timezone.utc))
    while True:
        if vue_sur_curseforge(v):
            return "vue sur CurseForge"
        ecoule = (horloge() - parue).total_seconds() / 60
        if ecoule >= ATTENTE:
            return f"{ATTENTE} minutes après la release"
        print(f"v{v} pas encore sur cfwidget ({int(ecoule)} min depuis la release) : nouvel essai dans {PAS // 60} min.")
        sys.stdout.flush()
        dormir(PAS)


def erreur_discord(e):
    raisons = {401: "jeton refusé : le secret DISCORD_BOT_TOKEN n'est plus le bon",
               403: "il manque au bot « Voir le salon », « Envoyer des messages » ou « Voir les anciens messages » sur "
                    "#announcements, ou il n'est plus sur le serveur",
               404: "salon ou message introuvable : vérifier SALON dans tools/discord/envoyer_annonce.py",
               429: "trop de messages : Discord en publie 10 par heure et par salon"}
    try:  # le message de Discord, par ex. « Missing Permissions » (50013) ; jamais le jeton
        d = json.load(e)
        detail = f" [Discord : {d.get('message')} ({d.get('code')})]"
    except (ValueError, OSError, AttributeError):
        detail = ""
    return f"Discord a refusé ({e.code}) : {raisons.get(e.code, e.reason)}.{detail}"


def resume(contenu):
    return contenu.splitlines()[0].lstrip("# ")[:60]


def main(argv):
    essai, remplacer = "--essai" in argv, "--remplacer" in argv
    args = [a for a in argv if not a.startswith("--")]
    v = args[0] if args else version_toc()

    parue = release_github(v)
    if parue is None:
        print(f"v{v} n'a pas de release GitHub : pas de nouvelle version publiée, pas d'annonce.")
        return 0
    age = (datetime.now(timezone.utc) - parue).total_seconds() / 86400
    if age > AGE_MAX:
        print(f"v{v} est parue il y a {age:.0f} jours : trop ancienne pour être annoncée.")
        return 0

    try:
        _, msgs = texte_annonce.messages(v)
    except ValueError as e:
        print(f"Annonce refusée : {e}.")
        return 1
    if essai:
        print(f"Essai : v{v} parue le {parue:%d/%m à %H:%M} UTC ; ces {len(msgs)} messages seraient postés puis publiés"
              + (" (après effacement des messages du bot depuis la release)" if remplacer else "") + " :\n")
        print("\n\n".join(f"── {i}/{len(msgs)} ──\n{m}" for i, m in enumerate(msgs, 1)))
        return 0

    jeton = os.environ.get("DISCORD_BOT_TOKEN", "").strip()
    if not jeton:
        print("Secret DISCORD_BOT_TOKEN absent : pas d'annonce.")
        return 1
    auth = {"Authorization": "Bot " + jeton}
    try:
        moi = requete(f"{API}/users/@me", auth)["id"]
        miens = mes_messages(auth, moi, parue)
        if remplacer and miens:
            for m in miens:
                requete(f"{API}/channels/{SALON}/messages/{m['id']}", auth, None, "DELETE")
            print(f"{len(miens)} message(s) du bot effacé(s) pour être remplacés.")
            miens = []
        deja = deja_postes(miens, msgs)
        trop = en_trop(miens, msgs, deja)
        if any(m is None for m in deja):
            print(f"Départ : {attendre(v, parue)}.")
        for i, contenu in enumerate(msgs, 1):
            nom = f"{i}/{len(msgs)} « {resume(contenu)} »"
            msg = deja[i - 1]
            if msg is not None and msg.get("content") != contenu:
                # Notes corrigées après l'envoi : le message est modifié sur place (les serveurs qui suivent le voient aussi)
                msg = requete(f"{API}/channels/{SALON}/messages/{msg['id']}", {**auth, "Content-Type": "application/json"},
                              json.dumps({"content": contenu, "allowed_mentions": {"parse": []}}).encode(), "PATCH")
                print(f"{nom} corrigé dans #announcements.")
            elif msg is not None:
                print(f"{nom} est déjà dans #announcements.")
            else:
                msg = requete(f"{API}/channels/{SALON}/messages", {**auth, "Content-Type": "application/json"},
                              json.dumps({"content": contenu, "allowed_mentions": {"parse": []}}).encode(), "POST")
                print(f"{nom} posté dans #announcements.")
            if not (msg.get("flags") or 0) & CROSSPOSTED:
                requete(f"{API}/channels/{SALON}/messages/{msg['id']}/crosspost", auth, b"", "POST")
                print(f"{nom} publié : il part aussi sur les serveurs qui suivent le salon.")
        for m in trop:
            requete(f"{API}/channels/{SALON}/messages/{m['id']}", auth, None, "DELETE")
        if trop:
            print(f"{len(trop)} message(s) en trop effacé(s) : les notes sont plus courtes.")
    except urllib.error.HTTPError as e:
        print(erreur_discord(e))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
