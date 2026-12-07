import os, re, sys
os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")
from maxranks import M
SPEC_TREE = {}
bad = 0
for cls, trees in M.items():
    for line in open(f"../talent_builds/{cls}.txt"):
        parts = line.strip().split("|")
        if len(parts) < 4: continue
        s = parts[3].split(".",1)[1]
        for t, seg in enumerate(s.split("-")):
            if t >= 3: break
            for i, ch in enumerate(seg):
                if i >= len(trees[t]): print("TROP LONG", cls, t, parts[:3], seg); bad += 1; break
                if int(ch) > trees[t][i]: print("RANG", cls, t, i, ch, trees[t][i], parts[:3]); bad += 1
print("erreurs", bad)
