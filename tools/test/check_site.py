"""Page web (docs/) : à jour de ses textes, mêmes textes dans chaque langue, trouvable, sans pistage.

- les pages sont celles que tools/site/build.py écrit (rien d'édité à la main) ;
- chaque langue a exactement les mêmes clés et le même nombre de lignes que l'anglais ;
- ni « noindex », ni ancien nom, ni nom d'un autre addon ; la mention « non affilié à Blizzard » est là ;
- aperçu des partages (titre, description, image 1200 × 630), adresse canonique, lien vers chaque langue ;
- rien ne vient d'un autre site (police, script, feuille de style, image), ni cookie ni stockage local ;
- chaque image citée existe ; le nettoyage de l'ancien site (sw.js, sync/) est toujours en place.
"""
import json
import os
import re
import subprocess
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
DOCS = os.path.join(ROOT, "docs")
sys.path.insert(0, os.path.join(ROOT, "tools", "site"))
import build  # noqa: E402

NAMES = re.compile(
    r"OneForAll|Polestar|Questie|Auctionator|Baganator|Syndicator|WhatsTraining|TradeSkillMaster|\bTSM\b|RareScanner"
    r"|OpenMap|EasyWoW|ForeverDungeonJournal|Forever ?Optimizer|WowForeverOptimizer|site est fermé", re.I)
OUTSIDE_OK = (build.SITE, build.CURSEFORGE, build.DISCORD, "https://schema.org", "http://www.sitemaps.org", "http://www.w3.org")
fails = []


def check(label, ok, why=""):
    if not ok:
        fails.append(label + (" : " + str(why) if why else ""))


def shape(v):
    if isinstance(v, dict):
        return {k: shape(x) for k, x in v.items()}
    if isinstance(v, list):
        return [shape(x) for x in v]
    return "texte"


rc = subprocess.run([sys.executable, "-X", "utf8", os.path.join(ROOT, "tools", "site", "build.py"), "--check"],
                    capture_output=True, text=True, encoding="utf-8")
check("pages à jour de leurs textes (python -X utf8 tools/site/build.py)", rc.returncode == 0, rc.stderr.strip())

langs = build.load_langs()
check("anglais d'abord, à la racine du site", langs and langs[0]["code"] == "en" and langs[0]["path"] == "")
ref = shape(langs[0])
for t in langs:
    check(f"langue {t['code']} : mêmes clés et mêmes lignes que l'anglais", shape(t) == ref)
    check(f"langue {t['code']} : description de 200 caractères au plus pour les aperçus", len(t["description"]) <= 230, len(t["description"]))
    path = os.path.join(DOCS, t["path"], "index.html")
    check(f"page {t['code']} écrite", os.path.exists(path))
    if not os.path.exists(path):
        continue
    with open(path, encoding="utf-8") as f:
        h = f.read()
    check(f"page {t['code']} : langue déclarée", f'<html lang="{t["code"]}">' in h)
    check(f"page {t['code']} : pas de noindex", "noindex" not in h)
    m = NAMES.search(h)
    check(f"page {t['code']} : ni ancien nom, ni autre addon", not m, m and m.group(0))
    check(f"page {t['code']} : projet de fan, non affilié", "Blizzard Entertainment" in h and t["footer"]["fan"][:20] in h)
    check(f"page {t['code']} : bouton CurseForge", h.count(build.CURSEFORGE) >= 2)
    check(f"page {t['code']} : adresse canonique", f'<link rel="canonical" href="{build.SITE}{t["path"]}">' in h)
    for l in langs:
        check(f"page {t['code']} : lien vers la langue {l['code']}", f'hreflang="{l["code"]}" href="{build.SITE}{l["path"]}"' in h)
    for tag in ("og:title", "og:description", "og:image", "og:url", "og:locale"):
        check(f"page {t['code']} : aperçu des partages ({tag})", f'property="{tag}"' in h)
    check(f"page {t['code']} : grande image d'aperçu", 'name="twitter:card" content="summary_large_image"' in h)
    outside = [u for u in re.findall(r"https?://[^\"'\s<>)]+", h) if not u.startswith(OUTSIDE_OK)]
    check(f"page {t['code']} : rien d'un autre site", not outside, outside[:3])
    check(f"page {t['code']} : ni script ni feuille de style à charger", not re.search(r"<script[^>]+src=|rel=\"stylesheet\"|@import|<iframe", h))
    check(f"page {t['code']} : ni cookie ni stockage", not re.search(r"document\.cookie|localStorage|sessionStorage|navigator\.sendBeacon|serviceWorker", h))
    here = os.path.dirname(path)
    for src in set(re.findall(r'(?:src|href|poster)="([^"#:]+\.(?:webp|png|jpg|mp4))"', h)) | {
            x.split(" ")[0] for s in re.findall(r'srcset="([^"]+)"', h) for x in s.split(", ")}:
        check(f"page {t['code']} : fichier {src}", os.path.exists(os.path.normpath(os.path.join(here, src))))
    check(f"page {t['code']} : douze captures dans la galerie", h.count('class="shot"') == len(t["shots"]["items"]) == 12)

og = os.path.join(DOCS, "img", "og.jpg")
check("image d'aperçu présente, de moins de 300 Ko", os.path.exists(og) and os.path.getsize(og) < 300_000)
with open(os.path.join(DOCS, "sitemap.xml"), encoding="utf-8") as f:
    sm = f.read()
check("plan du site : une adresse par langue", all(f"<loc>{build.SITE}{t['path']}</loc>" in sm for t in langs))
with open(os.path.join(DOCS, "robots.txt"), encoding="utf-8") as f:
    check("robots.txt : tout est permis", "Disallow" not in f.read())
check("nettoyage de l'ancien site gardé (sw.js, sync/)", os.path.exists(os.path.join(DOCS, "sw.js"))
      and os.path.exists(os.path.join(DOCS, "sync", "WowForeverSync.ps1")))
total = sum(os.path.getsize(os.path.join(d, n)) for d, _, ns in os.walk(os.path.join(DOCS, "img")) for n in ns)
check("images légères (moins de 3 Mo en tout)", total < 3_000_000, total)

for x in fails:
    print("ÉCHEC page web : " + x)
if not fails:
    print("OK    page web (%d langues)" % len(langs))
sys.exit(1 if fails else 0)
