"""Page web de FORGEVER (docs/, en ligne par GitHub Pages : https://cronobots.github.io/FORGEVER/).

    python -X utf8 tools/site/build.py            écrit docs/index.html (anglais), docs/fr/index.html…, sitemap, robots
    python -X utf8 tools/site/build.py --check    échoue si une page n'est pas à jour de ses textes
    python -X utf8 tools/site/build.py images     refait docs/img/ depuis captures-curseforge/ et tools/art/ (Pillow)

Une langue = un fichier tools/site/lang/<code>.json, mêmes clés partout (contrôlé par tools/test/check_site.py).
L'anglais est à la racine, les autres langues dans leur dossier. Les textes partent de tools/curseforge/page.md :
seulement des fonctions déjà publiées. Page statique : ni cookies, ni pistage, ni police ou script venus d'ailleurs.
Une vidéo posée dans docs/video/forgever.mp4 remplace d'elle-même l'encart « bientôt ».
docs/sw.js et docs/sync/ ne sont pas touchés : ils nettoient les anciennes installations de l'ancien site.
"""
import glob
import html
import json
import os
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
DOCS = os.path.join(ROOT, "docs")
LANGS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "lang")
SITE = "https://cronobots.github.io/FORGEVER/"
CURSEFORGE = "https://www.curseforge.com/wow/addons/forgever"
DISCORD = "https://discord.gg/K9qnddkSk6"
SHOT_W, THUMB_W = 1600, 640       # captures : grande image de la visionneuse, vignette de la galerie
# Les captures de captures-curseforge/ (1920 × 1080) portent un titre anglais et une marge floue autour de la fenêtre :
# la page ne garde que la fenêtre, plus grande et sans texte à traduire.
CROP = (264, 188, 1656, 1042)
SHOT_H, THUMB_H = (round(w * (CROP[3] - CROP[1]) / (CROP[2] - CROP[0])) for w in (SHOT_W, THUMB_W))
ORDER = ["en", "fr"]              # l'anglais d'abord (racine du site), puis les autres


def e(s):
    return html.escape(s, quote=True)


def rich(s):
    """Texte des fichiers de langue : seul <code> y est permis."""
    return e(s).replace("&lt;code&gt;", "<code>").replace("&lt;/code&gt;", "</code>")


def load_langs():
    out = []
    for p in glob.glob(os.path.join(LANGS, "*.json")):
        with open(p, encoding="utf-8") as f:
            out.append(json.load(f))
    out.sort(key=lambda t: (ORDER.index(t["code"]) if t["code"] in ORDER else len(ORDER), t["code"]))
    return out


CSS = """
:root{--bg:#070b18;--bg2:#0d1428;--card:#111a33;--line:#243056;--text:#e9edf7;--mut:#a3aecb;--gold:#f3c552;--gold2:#ffe08a;--green:#7ddc7a}
*{box-sizing:border-box}
html{scroll-behavior:smooth;scroll-padding-top:4.5rem;-webkit-text-size-adjust:100%}
body{margin:0;background:var(--bg);color:var(--text);font:17px/1.6 system-ui,-apple-system,"Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif;
background-image:radial-gradient(1px 1px at 12% 18%,#fff8 50%,transparent 51%),radial-gradient(1px 1px at 78% 9%,#fff6 50%,transparent 51%),radial-gradient(1.5px 1.5px at 41% 31%,#cfe0ff7a 50%,transparent 51%),radial-gradient(1px 1px at 63% 44%,#fff5 50%,transparent 51%),radial-gradient(1px 1px at 91% 37%,#fff7 50%,transparent 51%),radial-gradient(1px 1px at 25% 52%,#fff4 50%,transparent 51%),radial-gradient(60rem 36rem at 70% -8rem,#1d3a8a55,transparent 70%),radial-gradient(48rem 30rem at 0% 10rem,#3b1d6e33,transparent 70%);
background-size:37rem 31rem,43rem 29rem,53rem 41rem,47rem 37rem,59rem 43rem,61rem 47rem,100% 60rem,100% 60rem;background-repeat:repeat,repeat,repeat,repeat,repeat,repeat,no-repeat,no-repeat}
img{max-width:100%;height:auto;display:block}
a{color:var(--gold2)}
a:focus-visible,button:focus-visible,summary:focus-visible{outline:2px solid var(--gold2);outline-offset:3px;border-radius:6px}
h1,h2,h3{font-family:"Iowan Old Style","Palatino Linotype",Palatino,"Book Antiqua",Georgia,serif;line-height:1.15;margin:0;font-weight:700;letter-spacing:.005em}
h2{font-size:clamp(1.7rem,4.2vw,2.4rem);text-align:center}
h2::after{content:"";display:block;width:3.5rem;height:2px;background:var(--gold);margin:.9rem auto 0}
p{margin:0}
code{font:600 .92em ui-monospace,SFMono-Regular,Consolas,"Liberation Mono",monospace;color:var(--gold2);background:#ffffff10;padding:.1em .4em;border-radius:5px;white-space:nowrap}
.wrap{width:min(72rem,100% - 2.5rem);margin-inline:auto}
.skip{position:absolute;left:-999px;top:.5rem;background:var(--gold);color:#111;padding:.5rem .9rem;border-radius:8px;z-index:30}
.skip:focus{left:.5rem}
header.top{position:sticky;top:0;z-index:20;background:#070b18e6;backdrop-filter:blur(8px);border-bottom:1px solid var(--line)}
.bar{display:flex;align-items:center;gap:1rem;height:3.6rem}
.brand{display:flex;align-items:center;gap:.55rem;color:var(--text);text-decoration:none;font-weight:700;letter-spacing:.08em;flex:none}
.brand img{width:34px;height:34px}
nav.menu{display:flex;gap:1.1rem;margin-left:auto;overflow-x:auto;scrollbar-width:none;white-space:nowrap}
nav.menu::-webkit-scrollbar{display:none}
nav.menu a{color:var(--mut);text-decoration:none;font-size:.93rem;padding:.4rem 0}
nav.menu a:hover{color:var(--text)}
.langs{display:flex;gap:.3rem;flex:none}
.langs a{font-size:.8rem;font-weight:700;text-decoration:none;color:var(--mut);border:1px solid var(--line);border-radius:6px;padding:.22rem .5rem}
.langs a[aria-current]{color:#111;background:var(--gold);border-color:var(--gold)}
.hero{padding:clamp(2.5rem,7vw,5rem) 0 2rem;text-align:center}
.hero .logo{width:clamp(110px,22vw,168px);margin:0 auto 1.2rem;filter:drop-shadow(0 10px 30px #1d4ed866)}
.kicker{color:var(--gold);font-size:.85rem;font-weight:700;letter-spacing:.14em;text-transform:uppercase}
.hero h1{font-size:clamp(2.3rem,7.5vw,4.2rem);margin:.6rem 0 1rem}
.lead{color:var(--mut);max-width:44rem;margin:0 auto;font-size:clamp(1.02rem,2.2vw,1.18rem)}
.cta{display:flex;flex-wrap:wrap;gap:.8rem;justify-content:center;margin:1.8rem 0 .9rem}
.btn{display:inline-flex;align-items:center;justify-content:center;min-height:3rem;padding:.7rem 1.5rem;border-radius:10px;font-weight:700;text-decoration:none;border:1px solid var(--gold)}
.btn.main{background:linear-gradient(#ffe08a,#f3c552);color:#1a1200;box-shadow:0 8px 28px #f3c55233}
.btn.main:hover{filter:brightness(1.07)}
.btn.alt{color:var(--gold2);background:#f3c5520f}
.btn.alt:hover{background:#f3c55222}
.note{color:var(--mut);font-size:.9rem}
.frame{border:1px solid var(--line);border-radius:14px;overflow:hidden;background:var(--bg2);box-shadow:0 30px 80px #000a}
.hero .frame{margin-top:2.4rem}
section{padding:clamp(2.8rem,7vw,4.8rem) 0}
.sub{color:var(--mut);text-align:center;margin-top:.9rem}
.video{position:relative;margin-top:2rem;aspect-ratio:16/9;max-width:60rem;margin-inline:auto}
.video video,.video img{width:100%;height:100%;object-fit:cover}
.video .soon{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:.5rem;background:#070b18c4;text-align:center;padding:1rem}
.video .play{width:4.2rem;height:4.2rem;border-radius:50%;border:2px solid var(--gold);display:grid;place-items:center;margin-bottom:.4rem}
.video .play::after{content:"";border-left:1.15rem solid var(--gold);border-top:.72rem solid transparent;border-bottom:.72rem solid transparent;margin-left:.3rem}
.video .soon b{font-size:1.25rem}
.video .soon span{color:var(--mut);max-width:28rem}
.grid{display:grid;gap:1rem;margin-top:2rem;grid-template-columns:repeat(auto-fill,minmax(min(100%,17rem),1fr))}
.shot{display:block;color:inherit;text-decoration:none;border:1px solid var(--line);border-radius:12px;overflow:hidden;background:var(--card);transition:transform .15s,border-color .15s}
.shot:hover{transform:translateY(-3px);border-color:var(--gold)}
.shot img{width:100%}
.shot b{display:block;padding:.7rem .9rem .1rem}
.shot span{display:block;padding:0 .9rem .85rem;color:var(--mut);font-size:.9rem;line-height:1.45}
.group{margin-top:2.4rem}
.group h3{color:var(--gold);font-size:1.35rem;margin-bottom:.9rem}
.cards{display:grid;gap:.8rem;grid-template-columns:repeat(auto-fill,minmax(min(100%,19rem),1fr))}
.card{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:1rem 1.1rem}
.card b{display:block;margin-bottom:.25rem}
.card p{color:var(--mut);font-size:.95rem;line-height:1.5}
.only{margin-top:2.6rem;border:1px solid #f3c55255;background:#f3c5520d;border-radius:14px;padding:1.4rem 1.5rem;text-align:center}
.only h3{font-size:1.3rem;margin-bottom:.5rem}
.only p{color:var(--mut);max-width:46rem;margin:0 auto}
.steps{list-style:none;padding:0;margin:2rem 0 0;display:grid;gap:1rem;grid-template-columns:repeat(auto-fit,minmax(min(100%,15rem),1fr));counter-reset:n}
.steps li{counter-increment:n;background:var(--card);border:1px solid var(--line);border-radius:12px;padding:1.2rem 1.2rem 1.3rem}
.steps li::before{content:counter(n);display:grid;place-items:center;width:2.2rem;height:2.2rem;border-radius:50%;background:var(--gold);color:#1a1200;font-weight:800;margin-bottom:.7rem}
.steps b{display:block;font-size:1.1rem;margin-bottom:.2rem}
.steps p{color:var(--mut)}
.center{text-align:center;margin-top:1.6rem}
.center .btn{margin-top:1.2rem}
.cmds{margin:2rem auto 0;max-width:46rem;display:grid;gap:.5rem;padding:0;list-style:none}
.cmds li{display:flex;flex-wrap:wrap;gap:.3rem 1rem;align-items:baseline;background:var(--card);border:1px solid var(--line);border-radius:10px;padding:.65rem .9rem}
.cmds code{flex:none;min-width:8.2rem;background:none;padding:0}
.cmds span{color:var(--mut)}
.priv{max-width:50rem;margin:1.6rem auto 0}
.priv .lead{text-align:center;margin-bottom:1.4rem}
.priv dl{margin:0;display:grid;gap:.6rem}
.priv div{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:.8rem 1rem}
.priv dt{font-weight:700;color:var(--gold2)}
.priv dd{margin:.15rem 0 0;color:var(--mut);font-size:.96rem}
.faq{max-width:46rem;margin:2rem auto 0;display:grid;gap:.5rem}
details{background:var(--card);border:1px solid var(--line);border-radius:10px}
summary{cursor:pointer;padding:.85rem 1rem;font-weight:700;list-style:none;display:flex;justify-content:space-between;gap:1rem}
summary::-webkit-details-marker{display:none}
summary::after{content:"+";color:var(--gold);font-weight:800}
details[open] summary::after{content:"–"}
details p{padding:0 1rem 1rem;color:var(--mut)}
footer{border-top:1px solid var(--line);padding:2.2rem 0 3rem;color:var(--mut);font-size:.9rem;text-align:center}
footer p{max-width:48rem;margin:0 auto .7rem}
footer .links{display:flex;gap:1.2rem;justify-content:center;flex-wrap:wrap;margin-bottom:1rem}
dialog{border:0;padding:0;background:transparent;max-width:100vw;max-height:100vh;width:100vw;height:100vh;color:var(--text)}
dialog::backdrop{background:#03050cf0}
.lb{width:100%;height:100%;display:grid;grid-template-rows:1fr auto;place-items:center;padding:3.2rem .6rem .8rem}
.lb img{max-width:100%;max-height:calc(100vh - 7.5rem);width:auto;border-radius:8px;box-shadow:0 20px 60px #000}
.lb p{padding:.7rem 3rem 0;text-align:center;color:var(--mut)}
.lb p b{color:var(--text)}
.lb button{position:fixed;background:#111a33d9;color:var(--text);border:1px solid var(--line);border-radius:50%;width:2.8rem;height:2.8rem;font-size:1.3rem;cursor:pointer;line-height:1}
.lb .x{top:.6rem;right:.6rem}
.lb .p{left:.5rem;top:50%}
.lb .n{right:.5rem;top:50%}
@media (max-width:46rem){body{font-size:16px}html{scroll-padding-top:6.5rem}.bar{flex-wrap:wrap;height:auto;padding:.55rem 0 0;gap:0 1rem}nav.menu{order:3;width:100%;margin:0;gap:1.2rem;padding:.15rem 0 .35rem}.langs{margin-left:auto}.btn{width:100%}.cmds code{min-width:0;width:100%}}
@media (prefers-reduced-motion:reduce){html{scroll-behavior:auto}.shot{transition:none}}
"""

JS = """
(function(){var d=document.getElementById('lb');if(!d||!d.showModal)return;
var a=[].slice.call(document.querySelectorAll('a.shot')),im=d.querySelector('img'),t=d.querySelector('p'),i=0;
function show(k){i=(k+a.length)%a.length;var s=a[i];im.src=s.href;im.alt=s.querySelector('img').alt;
t.innerHTML='';var b=document.createElement('b');b.textContent=s.querySelector('b').textContent;t.appendChild(b);
t.appendChild(document.createTextNode(' · '+s.querySelector('span').textContent));}
a.forEach(function(s,k){s.addEventListener('click',function(ev){if(ev.ctrlKey||ev.metaKey||ev.shiftKey)return;ev.preventDefault();show(k);d.showModal();});});
d.querySelector('.x').onclick=function(){d.close();};
d.querySelector('.p').onclick=function(){show(i-1);};
d.querySelector('.n').onclick=function(){show(i+1);};
d.addEventListener('click',function(ev){if(ev.target===d||ev.target.classList.contains('lb'))d.close();});
d.addEventListener('keydown',function(ev){if(ev.key==='ArrowLeft')show(i-1);if(ev.key==='ArrowRight')show(i+1);});
d.addEventListener('close',function(){im.removeAttribute('src');});})();
"""


def page(t, langs, has_video):
    up = "../" * t["path"].count("/")          # du dossier de la langue vers la racine du site
    url = SITE + t["path"]
    og_img = SITE + "img/og.jpg"
    alt_links = "".join(f'<link rel="alternate" hreflang="{l["code"]}" href="{SITE}{l["path"]}">\n' for l in langs)
    alt_links += f'<link rel="alternate" hreflang="x-default" href="{SITE}">\n'
    og_alt = "".join(f'<meta property="og:locale:alternate" content="{l["locale"]}">\n' for l in langs if l is not t)
    cur = ' aria-current="page"'
    lang_sw = "".join(
        f'<a href="{(up + l["path"]) or "./"}" lang="{l["code"]}" hreflang="{l["code"]}" title="{e(l["name"])}"'
        f'{cur if l is t else ""}>{l["code"].upper()}</a>' for l in langs)
    nav = "".join(f'<a href="#{k}">{e(v)}</a>' for k, v in t["nav"].items())
    h, v, s, f, ins, c, p, q, ft = (t[k] for k in ("hero", "video", "shots", "features", "install", "commands", "privacy", "faq", "footer"))
    ld = {"@context": "https://schema.org", "@type": "SoftwareApplication", "name": "FORGEVER",
          "applicationCategory": "GameApplication", "operatingSystem": "Windows, macOS", "inLanguage": [l["code"] for l in langs],
          "description": t["description"], "url": url, "image": og_img, "downloadUrl": CURSEFORGE,
          "offers": {"@type": "Offer", "price": "0", "priceCurrency": "USD"}}
    faq_ld = {"@context": "https://schema.org", "@type": "FAQPage", "mainEntity": [
        {"@type": "Question", "name": a, "acceptedAnswer": {"@type": "Answer", "text": b.replace("<code>", "").replace("</code>", "")}}
        for a, b in q["items"]]}
    if has_video:
        video = (f'<video controls preload="none" playsinline poster="{up}img/shots/01-home.webp" aria-label="{e(v["label"])}">'
                 f'<source src="{up}video/forgever.mp4" type="video/mp4"></video>')
    else:
        video = (f'<img src="{up}img/shots/01-home.webp" alt="" width="{SHOT_W}" height="{SHOT_H}" loading="lazy" decoding="async">'
                 f'<div class="soon"><i class="play" aria-hidden="true"></i><b>{e(v["soon"])}</b><span>{e(v["soon_sub"])}</span></div>')
    shots = "".join(
        f'<a class="shot" href="{up}img/shots/{n}.webp"><img src="{up}img/shots/{n}-s.webp" alt="{e(a + " : " + b if t["code"] == "fr" else a + ": " + b)}" '
        f'width="{THUMB_W}" height="{THUMB_H}" loading="lazy" decoding="async"><b>{e(a)}</b><span>{e(b)}</span></a>' for n, a, b in s["items"])
    groups = "".join(
        f'<div class="group"><h3>{e(g)}</h3><div class="cards">'
        + "".join(f'<div class="card"><b>{e(a)}</b><p>{rich(b)}</p></div>' for a, b in items) + "</div></div>"
        for g, items in f["groups"])
    steps = "".join(f"<li><b>{e(a)}</b><p>{rich(b)}</p></li>" for a, b in ins["steps"])
    cmds = "".join(f"<li><code>{e(a)}</code><span>{rich(b)}</span></li>" for a, b in c["items"])
    priv = "".join(f"<div><dt>{e(a)}</dt><dd>{rich(b)}</dd></div>" for a, b in p["items"])
    faq = "".join(f"<details><summary>{e(a)}</summary><p>{rich(b)}</p></details>" for a, b in q["items"])
    return f"""<!DOCTYPE html>
<html lang="{t["code"]}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{e(t["title"])}</title>
<meta name="description" content="{e(t["description"])}">
<link rel="canonical" href="{url}">
{alt_links}<meta name="theme-color" content="#070b18">
<link rel="icon" type="image/png" sizes="64x64" href="{up}img/favicon.png">
<link rel="apple-touch-icon" href="{up}img/logo-180.png">
<meta property="og:type" content="website">
<meta property="og:site_name" content="FORGEVER">
<meta property="og:title" content="{e(t["title"])}">
<meta property="og:description" content="{e(t["description"])}">
<meta property="og:url" content="{url}">
<meta property="og:image" content="{og_img}">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="{e("FORGEVER. " + t["og_line"])}">
<meta property="og:locale" content="{t["locale"]}">
{og_alt}<meta name="twitter:card" content="summary_large_image">
<script type="application/ld+json">{json.dumps(ld, ensure_ascii=False)}</script>
<script type="application/ld+json">{json.dumps(faq_ld, ensure_ascii=False)}</script>
<style>{CSS}</style>
</head>
<body>
<a class="skip" href="#main">{e(t["skip"])}</a>
<header class="top"><div class="wrap bar">
<a class="brand" href="#top"><img src="{up}img/logo-96.webp" alt="" width="34" height="34">FORGEVER</a>
<nav class="menu" aria-label="{e(t["nav"]["features"])}">{nav}</nav>
<div class="langs">{lang_sw}</div>
</div></header>
<main id="main">
<div class="hero wrap" id="top">
<img class="logo" src="{up}img/logo-336.webp" alt="FORGEVER" width="168" height="168" fetchpriority="high">
<p class="kicker">{e(h["kicker"])}</p>
<h1>{e(h["h1"])}</h1>
<p class="lead">{e(h["lead"])}</p>
<div class="cta"><a class="btn main" href="{CURSEFORGE}" rel="noopener">{e(h["cta"])}</a><a class="btn alt" href="{DISCORD}" rel="noopener">{e(h["discord"])}</a></div>
<p class="note">{e(h["note"])}</p>
<div class="frame"><img src="{up}img/shots/01-home.webp" srcset="{up}img/shots/01-home-s.webp {THUMB_W}w, {up}img/shots/01-home.webp {SHOT_W}w" sizes="(max-width: 72rem) 100vw, 72rem" alt="{e(h["shot_alt"])}" width="{SHOT_W}" height="{SHOT_H}" decoding="async"></div>
</div>
<section id="video"><div class="wrap">
<h2>{e(v["h2"])}</h2>
<div class="video frame">{video}</div>
</div></section>
<section id="shots"><div class="wrap">
<h2>{e(s["h2"])}</h2>
<p class="sub">{e(s["sub"])}</p>
<div class="grid">{shots}</div>
</div></section>
<section id="features"><div class="wrap">
<h2>{e(f["h2"])}</h2>
<p class="sub">{e(f["sub"])}</p>
{groups}
<div class="only"><h3>{e(f["only_h3"])}</h3><p>{e(f["only"])}</p></div>
</div></section>
<section id="install"><div class="wrap">
<h2>{e(ins["h2"])}</h2>
<ol class="steps">{steps}</ol>
<div class="center"><p class="note">{e(ins["after"])}</p><a class="btn main" href="{CURSEFORGE}" rel="noopener">{e(ins["cta"])}</a></div>
</div></section>
<section id="commands"><div class="wrap">
<h2>{e(c["h2"])}</h2>
<p class="sub">{e(c["sub"])}</p>
<ul class="cmds">{cmds}</ul>
</div></section>
<section id="privacy"><div class="wrap">
<h2>{e(p["h2"])}</h2>
<div class="priv"><p class="lead">{e(p["lead"])}</p><dl>{priv}</dl></div>
</div></section>
<section id="faq"><div class="wrap">
<h2>{e(q["h2"])}</h2>
<div class="faq">{faq}</div>
</div></section>
</main>
<footer><div class="wrap">
<div class="links"><a href="{CURSEFORGE}" rel="noopener">CurseForge</a><a href="{DISCORD}" rel="noopener">Discord</a><a href="#top">{e(ft["top"])}</a></div>
<p>{e(ft["made"])}</p>
<p>{e(ft["fan"])}</p>
</div></footer>
<dialog id="lb" aria-label="{e(s["h2"])}"><div class="lb"><img alt=""><p></p>
<button class="x" type="button" aria-label="{e(s["close"])}">×</button>
<button class="p" type="button" aria-label="{e(s["prev"])}">‹</button>
<button class="n" type="button" aria-label="{e(s["next"])}">›</button></div></dialog>
<script>{JS}</script>
</body>
</html>
"""


def outputs():
    langs = load_langs()
    has_video = os.path.exists(os.path.join(DOCS, "video", "forgever.mp4"))
    out = {os.path.join(t["path"], "index.html").replace("\\", "/"): page(t, langs, has_video) for t in langs}
    urls = "".join(
        f"<url><loc>{SITE}{t['path']}</loc>"
        + "".join(f'<xhtml:link rel="alternate" hreflang="{l["code"]}" href="{SITE}{l["path"]}"/>' for l in langs)
        + "</url>\n" for t in langs)
    out["sitemap.xml"] = ('<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" '
                          'xmlns:xhtml="http://www.w3.org/1999/xhtml">\n' + urls + "</urlset>\n")
    out["robots.txt"] = f"User-agent: *\nAllow: /\nSitemap: {SITE}sitemap.xml\n"
    return out


def images():
    from PIL import Image, ImageDraw, ImageFont, ImageFilter
    img = os.path.join(DOCS, "img")
    os.makedirs(os.path.join(img, "shots"), exist_ok=True)
    for src in sorted(glob.glob(os.path.join(ROOT, "captures-curseforge", "*.png"))):
        name = os.path.splitext(os.path.basename(src))[0]
        im = Image.open(src).convert("RGB").crop(CROP)
        for w, suffix, q in ((SHOT_W, "", 82), (THUMB_W, "-s", 78)):
            im.resize((w, round(im.height * w / im.width)), Image.LANCZOS).save(
                os.path.join(img, "shots", name + suffix + ".webp"), "WEBP", quality=q, method=6)
    logo = Image.open(os.path.join(ROOT, "tools", "art", "logo_forgever.png")).convert("RGBA")
    box = logo.getbbox()
    side = max(box[2] - box[0], box[3] - box[1])
    cx, cy = (box[0] + box[2]) // 2, (box[1] + box[3]) // 2
    logo = logo.crop((cx - side // 2, cy - side // 2, cx - side // 2 + side, cy - side // 2 + side))
    for n in (96, 336):
        logo.resize((n, n), Image.LANCZOS).save(os.path.join(img, f"logo-{n}.webp"), "WEBP", quality=90, method=6)
    logo.resize((64, 64), Image.LANCZOS).save(os.path.join(img, "favicon.png"), optimize=True)
    touch = Image.new("RGB", (180, 180), (7, 11, 24))
    small = logo.resize((156, 156), Image.LANCZOS)
    touch.paste(small, (12, 12), small)
    touch.save(os.path.join(img, "logo-180.png"), optimize=True)
    # Aperçu des partages (Discord, Facebook) : 1200 × 630, la capture d'accueil floutée, le logo et le nom
    W, H = 1200, 630
    bg = Image.open(os.path.join(ROOT, "captures-curseforge", "01-home.png")).convert("RGB")
    bg = bg.crop(CROP).resize((W, round((CROP[3] - CROP[1]) * W / (CROP[2] - CROP[0]))), Image.LANCZOS).crop((0, 40, W, 40 + H)).filter(ImageFilter.GaussianBlur(7))
    og = Image.blend(bg, Image.new("RGB", (W, H), (7, 11, 24)), 0.72)
    mark = logo.resize((330, 330), Image.LANCZOS)
    og.paste(mark, (70, (H - 330) // 2), mark)
    fonts = os.path.join(ROOT, "FORGEVER", "Media", "Fonts")
    d = ImageDraw.Draw(og)
    d.text((440, 190), "FORGEVER", font=ImageFont.truetype(os.path.join(fonts, "Inter-SemiBold.ttf"), 112), fill=(243, 197, 82))
    d.text((444, 330), "The all-in-one companion", font=ImageFont.truetype(os.path.join(fonts, "Inter-Medium.ttf"), 46), fill=(233, 237, 247))
    d.text((444, 388), "for WoW Forever", font=ImageFont.truetype(os.path.join(fonts, "Inter-Medium.ttf"), 46), fill=(233, 237, 247))
    og.save(os.path.join(img, "og.jpg"), quality=86, optimize=True, progressive=True)


def main():
    if "images" in sys.argv[1:]:
        images()
        print("docs/img refait")
        return 0
    check, stale = "--check" in sys.argv[1:], []
    for rel, text in outputs().items():
        path = os.path.join(DOCS, rel)
        old = None
        if os.path.exists(path):
            with open(path, encoding="utf-8", newline="") as f:
                old = f.read().replace("\r\n", "\n")
        if old == text:
            continue
        if check:
            stale.append(rel)
        else:
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w", encoding="utf-8", newline="\n") as f:
                f.write(text)
            print("écrit : docs/" + rel)
    if stale:
        sys.stderr.write("ÉCHEC page web pas à jour (python -X utf8 tools/site/build.py) : " + ", ".join(stale) + "\n")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
