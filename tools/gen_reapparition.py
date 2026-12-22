"""Temps de réapparition des bêtes (secondes min, max, nombre de lieux) lus dans la table « creature » de cMaNGOS classic-db
(GPL-3.0, github.com/cmangos/classic-db). Lit le fichier .sql.gz à la volée, rien n'est installé. Écrit reapparition.json, que
tools/gen_betes.py reprend.
Usage : curl -s <adresse de ClassicDB_1_12_1_*.sql.gz> | python -I -X utf8 tools/gen_reapparition.py <BetesData.lua> <reapparition.json>
"""
import sys,re,json,zlib
want={int(x) for x in re.findall(r'^  \[(\d+)\] = \{ \d+, "',open(sys.argv[1],encoding='utf8').read(),re.M)}
d=zlib.decompressobj(31); buf=''; cols=None; out={}; incre=False
def feed(line):
    global cols,incre
    if line.startswith('CREATE TABLE `creature` ('): cols=[];incre=True;return
    if incre:
        m=re.match(r'\s+`(\w+)`',line)
        if m: cols.append(m[1])
        elif line.startswith(')'): incre=False; print(cols,file=sys.stderr)
        return
    if line.startswith('INSERT INTO `creature` VALUES') or (line.startswith('(') and feed.on):
        feed.on=not line.rstrip().endswith(';')
        a,b,c=cols.index('id'),cols.index('spawntimesecsmin'),cols.index('spawntimesecsmax')
        for t in re.findall(r'\(([^()]*)\)',line):
            v=t.split(',')
            if len(v)<=c or not v[a].strip().isdigit(): continue
            i=int(v[a])
            if i in want: out.setdefault(i,[]).append((int(v[b]),int(v[c])))
    else: feed.on=False
feed.on=False
while True:
    b=sys.stdin.buffer.read(1<<16)
    if not b: break
    buf+=d.decompress(b).decode('utf8','replace')
    *ls,buf=buf.split('\n')
    for l in ls: feed(l)
r={i:(min(x[0] for x in v),max(x[1] for x in v),len(v)) for i,v in out.items()}
json.dump(r,open(sys.argv[2],'w')); print(len(r),'bêtes');
