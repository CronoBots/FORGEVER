# Fiches des quêtes de réputation que classic-db ne connaît pas (forever.warcraftdb.com, API publique) : une par fichier
import glob, json, os, sys, time, urllib.request
out, known = sys.argv[1], set(int(x) for x in open(sys.argv[2]).read().split())
ids = set()
for p in glob.glob(os.path.join(out, "q*_*.json")):
    for r in json.load(open(p, encoding="utf-8"))["rows"]:
        if (r["reputation"] or 0) > 0 and r["record_id"] not in known: ids.add(r["record_id"])
os.makedirs(os.path.join(out, "quests"), exist_ok=True)
n = 0
for q in sorted(ids):
    path = os.path.join(out, "quests", "%d.json" % q)
    if os.path.exists(path): continue
    req = urllib.request.Request("https://forever.warcraftdb.com/api/data/node/quest/%d" % q, headers={"User-Agent": "addon-data-check"})
    for k in range(3):
        try:
            d = json.loads(urllib.request.urlopen(req, timeout=30).read().decode("utf-8"))
            json.dump({"data": d.get("data")}, open(path, "w", encoding="utf-8"), ensure_ascii=False); n += 1; break
        except Exception as e:
            err = e; time.sleep(3)
    else: print("ECHEC", q, err)
    time.sleep(0.3)
print("fait", n, "sur", len(ids))
