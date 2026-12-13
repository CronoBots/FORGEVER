"""Compteur de téléchargements sur Discord : le nom du salon vocal fermé « 📥 Downloads » (catégorie START HERE).

    python -X utf8 tools/discord/compteur.py            le nom qu'aurait le salon, sans rien changer
    python -X utf8 tools/discord/compteur.py --apply    renomme le salon (lancé par .github/workflows/compteur-discord.yml)

Le total vient de api.cfwidget.com (public, sans clé), qui relit la page du projet sur CurseForge toutes les quelques
heures. Le salon est renommé par le bot FORGEVER : son jeton vient du secret DISCORD_BOT_TOKEN du dépôt, il n'est
jamais affiché ni écrit. Sur ce salon, le bot n'a que « Voir », « Gérer le salon » et « Se connecter » (sans ce
dernier, Discord refuse de renommer un salon vocal) ; ailleurs, seulement de quoi poster l'annonce de chaque version
dans #announcements (envoyer_annonce.py).
Discord n'accepte que 2 renommages d'un salon par 10 minutes : le salon n'est renommé que si le nombre a changé.
"""
import json
import os
import sys
import urllib.error
import urllib.request

SALON = os.environ.get("DISCORD_COUNTER_CHANNEL", "1581298160221814854")
SOURCE = "https://api.cfwidget.com/wow/addons/forgever"
API = "https://discord.com/api/v10"
AGENT = "DiscordBot (https://www.curseforge.com/wow/addons/forgever, 1.0)"


def nom(total):
    return f"📥 Downloads: {total:,}"


def lire_json(url, headers=None, data=None, method=None):
    req = urllib.request.Request(url, data=data, method=method, headers={"User-Agent": AGENT, **(headers or {})})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def total_curseforge():
    d = lire_json(SOURCE)
    n = (d.get("downloads") or {}).get("total")
    if not isinstance(n, int) or n < 0:
        raise ValueError("pas de total dans la réponse")
    return n


def main():
    apply = "--apply" in sys.argv[1:]
    try:
        total = total_curseforge()
    except (urllib.error.URLError, ValueError, OSError) as e:
        # CurseForge ou cfwidget indisponible : le salon garde son dernier nombre, on réessaiera
        print(f"Total de CurseForge illisible ({e}) : rien n'est changé.")
        return 0
    voulu = nom(total)
    if not apply:
        print(voulu)
        return 0
    jeton = os.environ.get("DISCORD_BOT_TOKEN", "").strip()
    if not jeton:
        print("Secret DISCORD_BOT_TOKEN absent : rien n'est changé (" + voulu + ").")
        return 0
    auth = {"Authorization": "Bot " + jeton}
    try:
        actuel = lire_json(f"{API}/channels/{SALON}", auth).get("name")
        if actuel == voulu:
            print(f"Déjà à jour : {voulu}")
            return 0
        corps = json.dumps({"name": voulu}).encode()
        lire_json(f"{API}/channels/{SALON}", {**auth, "Content-Type": "application/json",
                                              "X-Audit-Log-Reason": "Compteur de téléchargements CurseForge"},
                  corps, "PATCH")
    except urllib.error.HTTPError as e:
        raisons = {401: "jeton refusé : le secret DISCORD_BOT_TOKEN n'est plus le bon",
                   403: "il manque au bot « Gérer le salon » ou « Se connecter » sur ce salon, ou il n'est plus sur le serveur",
                   404: "salon introuvable (supprimé ?) : changer SALON dans tools/discord/compteur.py",
                   429: "trop de renommages : Discord en accepte 2 par 10 minutes"}
        try:  # le message de Discord, par ex. « Missing Permissions » (50013) ; jamais le jeton
            d = json.load(e)
            detail = f" [Discord : {d.get('message')} ({d.get('code')})]"
        except (ValueError, OSError, AttributeError):
            detail = ""
        print(f"Discord a refusé ({e.code}) : {raisons.get(e.code, e.reason)}.{detail}")
        return 1
    print(f"{actuel} → {voulu}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
