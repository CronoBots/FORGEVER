# Récupère, pour chaque faction à réputation du jeu, ses quêtes sur forever.warcraftdb.com (API publique) : un fichier par page
import csv, json, os, sys, time, urllib.request
out, fac = sys.argv[1], sys.argv[2]
SKIP = {46, 83, 86, 289, 549, 550, 551, 569, 570, 571, 574, 709, 2800, 2801, 2802, 2807, 67, 469, 891, 892}
def get(url, path):
    if os.path.exists(path): return json.load(open(path, encoding="utf-8"))
    req = urllib.request.Request(url, headers={"User-Agent": "addon-data-check"})
    for k in range(3):
        try:
            raw = urllib.request.urlopen(req, timeout=30).read().decode("utf-8")
            d = json.loads(raw); open(path, "w", encoding="utf-8").write(raw); time.sleep(0.35); return d
        except Exception as e:
            err = e; time.sleep(2)
    print("ECHEC", url, err); return None
ids = [int(r["ID"]) for r in csv.DictReader(open(fac, encoding="utf-8")) if int(r["ReputationIndex"]) >= 0 and int(r["ID"]) not in SKIP]
for f in ids:
    node = get("https://forever.warcraftdb.com/api/data/node/faction/%d" % f, os.path.join(out, "f%d.json" % f))
    if not node: continue
    n = next((t["count"] for t in node.get("tabs", []) if t["slug"] == "quests"), 0)
    tot = 0
    for p in range(1, (n + 49) // 50 + 1):
        d = get("https://forever.warcraftdb.com/api/data/node/faction/%d/tab/quests?page=%d" % (f, p), os.path.join(out, "q%d_%d.json" % (f, p)))
        tot += len(d["rows"]) if d else 0
    print(f, node["data"]["name"], n, tot)
