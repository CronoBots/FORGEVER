// Grille de marche : une case de 16,7 m (4 × 4 cases fines) et, pour chacune, les voisines qu'on peut atteindre à pied ou
// à la nage. Les liens sont mesurés sur les cases fines : un passage étroit entre deux rochers reste un passage.
const fs = require("fs"), path = require("path");
const { read, S, STEEP, LAND, WATER, HOLE, LAVA } = require("./adt.js");
const F = 128, K = 4, G = F / K; // cases fines et cases de marche par morceau
const DIRS = [[0, 1], [1, 0], [1, 1], [1, -1]]; // est, sud, sud-est, sud-ouest

function liquids(csv) {
  const out = {};
  for (const l of fs.readFileSync(csv, "utf8").split("\n").slice(1)) {
    const f = l.match(/("[^"]*"|[^,]*)(,|$)/g);
    if (f && f.length > 10) out[parseInt(f[0])] = parseInt(f[9]);
  }
  return out;
}
function load(dir, liquid) {
  const maps = {};
  for (const f of fs.readdirSync(dir)) {
    const m = f.match(/^(\d+)_(\d+)_(\d+)\.adt$/);
    if (!m) continue;
    (maps[m[1]] = maps[m[1]] || new Map()).set(+m[2] * 64 + +m[3], read(path.join(dir, f), liquid));
  }
  return maps;
}
// Une case fine : rang depuis le nord, colonne depuis l'ouest
function grid(tiles) {
  const at = (r, c) => { const t = tiles.get((r >> 7) * 64 + (c >> 7)); return t ? [t, (r & 127) * F + (c & 127)] : null; };
  const kind = (r, c) => { const a = at(r, c); return a ? a[0].kind[a[1]] : 0; };
  const z = (r, c) => { const a = at(r, c); return a[0].z[a[1]]; };
  const open = k => k === LAND || k === WATER || k === HOLE;
  const step = (r, c, r2, c2) => { // peut-on passer d'une case fine à sa voisine ?
    const a = kind(r, c), b = kind(r2, c2);
    if (!open(a) || !open(b)) return false;
    const diag = r !== r2 && c !== c2;
    if (diag && !open(kind(r, c2)) && !open(kind(r2, c))) return false;
    const dz = Math.abs(z(r, c) - z(r2, c2));
    return dz <= (a === HOLE || b === HOLE ? 9 : STEEP * S * (diag ? Math.SQRT2 : 1));
  };
  const cells = new Map(); // case de marche → { r, c, water } : la case fine qui la représente
  const key = (r, c) => r * 4096 + c;
  for (const id of tiles.keys()) {
    const tr = id >> 6, tc = id & 63;
    for (let i = 0; i < G; i++) for (let j = 0; j < G; j++) {
      const r0 = tr * F + i * K, c0 = tc * F + j * K;
      const seen = new Uint8Array(K * K);
      let best = null;
      for (let s = 0; s < K * K; s++) {
        if (seen[s] || !open(kind(r0 + (s >> 2), c0 + (s & 3)))) continue;
        const group = [s]; seen[s] = 1;
        for (let g = 0; g < group.length; g++) {
          const a = group[g] >> 2, b = group[g] & 3;
          for (let x = -1; x <= 1; x++) for (let y = -1; y <= 1; y++) {
            const a2 = a + x, b2 = b + y;
            if (a2 < 0 || b2 < 0 || a2 >= K || b2 >= K || seen[a2 * K + b2] || !step(r0 + a, c0 + b, r0 + a2, c0 + b2)) continue;
            seen[a2 * K + b2] = 1; group.push(a2 * K + b2);
          }
        }
        if (!best || group.length > best.length) best = group;
      }
      if (!best) continue;
      let rep = best[0], d = 99, wet = 0, hole = 0;
      for (const s of best) {
        const e = Math.hypot((s >> 2) - 1.5, (s & 3) - 1.5);
        if (e < d) { d = e; rep = s; }
        const k = kind(r0 + (s >> 2), c0 + (s & 3));
        if (k === WATER) wet++; else if (k === HOLE) hole++;
      }
      cells.set(key(tr * G + i, tc * G + j), { r: r0 + (rep >> 2), c: c0 + (rep & 3), n: best.length, water: wet * 2 > best.length, hole: hole > 0, e: 0 });
    }
  }
  // Liens : le plus court chemin fin entre deux représentants, sans s'éloigner de plus de deux cases et demie
  const R = 11, W = 2 * R + 1, cost = new Float32Array(W * W), done = new Uint8Array(W * W);
  let links = 0;
  for (const [k, a] of cells) {
    const r = Math.floor(k / 4096), c = k % 4096, goals = [];
    DIRS.forEach((d, i) => { const o = cells.get(key(r + d[0], c + d[1])); if (o) goals.push([i, (o.r - a.r + R) * W + o.c - a.c + R, Math.hypot(o.r - a.r, o.c - a.c)]); });
    if (!goals.length) continue;
    cost.fill(1e9); done.fill(0);
    cost[R * W + R] = 0;
    let heap = [R * W + R], left = goals.length;
    while (heap.length && left) {
      let bi = 0; for (let i = 1; i < heap.length; i++) if (cost[heap[i]] < cost[heap[bi]]) bi = i;
      const u = heap[bi]; heap[bi] = heap[heap.length - 1]; heap.pop();
      if (done[u]) continue; done[u] = 1;
      for (const g of goals) if (g[1] === u) { left--; if (cost[u] <= Math.max(g[2], 3) * 2.2 + 2) { a.e |= 1 << g[0]; links++; } }
      const ur = Math.floor(u / W), uc = u % W;
      if (cost[u] > 14) continue;
      for (let x = -1; x <= 1; x++) for (let y = -1; y <= 1; y++) {
        if (!x && !y) continue;
        const vr = ur + x, vc = uc + y;
        if (vr < 0 || vc < 0 || vr >= W || vc >= W) continue;
        const v = vr * W + vc, nc = cost[u] + (x && y ? Math.SQRT2 : 1);
        if (done[v] || nc >= cost[v] || !step(a.r + ur - R, a.c + uc - R, a.r + vr - R, a.c + vc - R)) continue;
        cost[v] = nc; heap.push(v);
      }
    }
  }
  return { cells, key, links, tiles };
}
// Ensembles de cases reliées entre elles
function parts(g, extra) {
  const id = new Map(), size = [0], near = new Map();
  const add = (a, b) => { (near.get(a) || near.set(a, []).get(a)).push(b); };
  for (const [k, a] of g.cells) DIRS.forEach((d, i) => { if (a.e & (1 << i)) { const o = k + d[0] * 4096 + d[1]; add(k, o); add(o, k); } });
  for (const [a, b] of extra || []) { add(a, b); add(b, a); }
  for (const k of g.cells.keys()) {
    if (id.has(k)) continue;
    const n = size.length; size.push(0);
    const todo = [k]; id.set(k, n);
    while (todo.length) { const u = todo.pop(); size[n]++; for (const v of near.get(u) || []) if (!id.has(v)) { id.set(v, n); todo.push(v); } }
  }
  return { id, size, near };
}
module.exports = { load, liquids, grid, parts, DIRS, G, F, K };
