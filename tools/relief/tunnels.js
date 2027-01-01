// Le dedans des tunnels (01/01/2027, capture au repaire des Grumegueules : sous terre, le chemin suivait la montagne au-dessus).
// Lit la forme des bâtiments dans le jeu installé (casc.js, lecture seule), y marche d'une bouche à l'autre, loin des murs, et
// garde les tournants : ns.RELIEF_TUNNELS, dans FORGEVER/ReliefData.lua.
//
// Usage : node tools/relief/tunnels.js [ecrire]     (après completer.js, dont viennent les bouches ; sans mot : montre)
const fs = require("fs"), path = require("path");
const { open, tileIds, GAME } = require("./obstacles.js");
const LUA = path.join(__dirname, "../../FORGEVER/ReliefData.lua");
const T = 1600 / 3, TOP = 32 * T, M = 2, UP = Math.cos(50 * Math.PI / 180);
const TUNNELS = new Function("return " + fs.readFileSync(path.join(__dirname, "completer.js"), "utf8").match(/const TUNNELS = (\{[\s\S]*?\});/)[1])();
const g = open(GAME, "wowf");

function chunks(b, f, p = 0) { for (; p + 8 <= b.length;) { const n = b.readUInt32LE(p + 4); f(b.toString("latin1", p, p + 4).split("").reverse().join(""), p + 8, n); p += 8 + n; } }
function turn([x, y, z], [rx, ry, rz]) {
  let a = Math.cos(rz), b = Math.sin(rz); [y, z] = [y * a - z * b, y * b + z * a];
  a = Math.cos(rx); b = Math.sin(rx); [x, z] = [x * a + z * b, -x * b + z * a];
  a = Math.cos(ry); b = Math.sin(ry); return [x * a - y * b, x * b + y * a, z];
}
const shells = new Map();
// Les triangles d'un bâtiment, tous ses morceaux réunis
function building(id) {
  if (shells.has(id)) return shells.get(id);
  const root = g.file(id), groups = [], tris = [];
  let count = 0;
  if (root) chunks(root, (t, p, n) => { if (t === "MOHD") count = root.readUInt32LE(p + 4); if (t === "GFID") for (let i = 0; i < n / 4; i++) groups.push(root.readUInt32LE(p + i * 4)); });
  for (const f of groups.slice(0, count)) {
    const b = f && g.file(f);
    if (!b) continue;
    chunks(b, (t, p, n) => {
      if (t !== "MOGP") return;
      let v = [], ix = [], skip = [];
      chunks(b.subarray(0, p + n), (k, q, m) => {
        if (k === "MOVT") for (let i = 0; i < m; i += 12) v.push([0, 4, 8].map(o => b.readFloatLE(q + i + o)));
        if (k === "MOVI") for (let i = 0; i < m; i += 2) ix.push(b.readUInt16LE(q + i));
        if (k === "MOVX") for (let i = 0; i < m; i += 4) ix.push(b.readUInt32LE(q + i));
        if (k === "MOPY") for (let i = 0; i < m; i += 2) skip.push(b[q + i] & 4); // (sans collision)
        if (k === "MPY2") for (let i = 0; i < m; i += 4) skip.push(b.readUInt16LE(q + i) & 4);
      }, p + 68);
      for (let i = 0; i + 2 < ix.length; i += 3) if (!skip[i / 3]) tris.push([v[ix[i]], v[ix[i + 1]], v[ix[i + 2]]]);
    });
  }
  shells.set(id, tris);
  return tris;
}
// Le sol d'un bâtiment posé, case par case (2 m) : "r,c" → hauteurs
function floors(o) {
  const cells = new Map();
  for (const t of building(o.id)) {
    const P = t.map(p => { const q = turn(p, o.rot); return [o.x + q[0] * o.s, o.y + q[1] * o.s, o.z + q[2] * o.s]; });
    const u = [0, 1, 2].map(k => P[1][k] - P[0][k]), w = [0, 1, 2].map(k => P[2][k] - P[0][k]);
    const nz = u[0] * w[1] - u[1] * w[0], len = Math.hypot(u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], nz);
    if (!len || nz / len < UP) continue;
    const lo = k => Math.floor(Math.min(...P.map(p => p[k])) / M), hi = k => Math.floor(Math.max(...P.map(p => p[k])) / M);
    for (let r = lo(0); r <= hi(0); r++) for (let c = lo(1); c <= hi(1); c++) {
      const x = (r + 0.5) * M - P[0][0], y = (c + 0.5) * M - P[0][1];
      const a = (x * w[1] - y * w[0]) / nz, b = (u[0] * y - u[1] * x) / nz;
      if (a < -0.01 || b < -0.01 || a + b > 1.01) continue;
      const z = P[0][2] + a * u[2] + b * w[2], k = r + "," + c, l = cells.get(k) || [];
      if (!l.some(h => Math.abs(h - z) < 1)) l.push(z);
      cells.set(k, l);
    }
  }
  return cells;
}
function inside(cells, t) {
  const nodes = new Map();
  for (const [k, l] of cells) { const [r, c] = k.split(",").map(Number); l.forEach((z, i) => nodes.set(k + "," + i, { r, c, z })); }
  const around = n => {
    const out = [];
    for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) if (a || b) (cells.get((n.r + a) + "," + (n.c + b)) || []).forEach((z, i) => { if (Math.abs(z - n.z) < (a && b ? 2.6 : 2)) out.push([(n.r + a) + "," + (n.c + b) + "," + i, Math.hypot(a, b) * M]); });
    return out;
  };
  // (un seuil, une jointure entre deux morceaux du bâtiment : jusqu'à 6 m de vide s'enjambent, mais coûtent cher)
  const jump = n => {
    const out = [];
    for (let a = -3; a <= 3; a++) for (let b = -3; b <= 3; b++) if (Math.max(Math.abs(a), Math.abs(b)) > 1) (cells.get((n.r + a) + "," + (n.c + b)) || []).forEach((z, i) => { const d = Math.hypot(a, b) * M; if (Math.abs(z - n.z) < d * 0.8) out.push([(n.r + a) + "," + (n.c + b) + "," + i, d * 5]); });
    return out;
  };
  // Distance au mur, en cases
  const edge = new Map(); let wave = [];
  for (const [k, n] of nodes) { n.near = around(n); if (n.near.length < 8) { edge.set(k, 0); wave.push(k); } }
  for (let d = 1; wave.length && d < 6; d++) { const next = []; for (const k of wave) for (const [o] of nodes.get(k).near) if (!edge.has(o)) { edge.set(o, d); next.push(o); } wave = next; }
  const at = (n, w) => [(TOP - n) / M, (TOP - w) / M];
  const [ar, ac] = at(t[0], t[1]), [br, bc] = at(t[2], t[3]);
  const dist = new Map(), prev = new Map(), done = new Set(), heap = [];
  const put = (d, k) => { let i = heap.push([d, k]) - 1; while (i) { const p = (i - 1) >> 1; if (heap[p][0] <= heap[i][0]) break; [heap[p], heap[i]] = [heap[i], heap[p]]; i = p; } };
  const pull = () => { const top = heap[0], x = heap.pop(); if (heap.length) { heap[0] = x; for (let i = 0; ;) { let j = 2 * i + 1; if (j >= heap.length) break; if (j + 1 < heap.length && heap[j + 1][0] < heap[j][0]) j++; if (heap[i][0] <= heap[j][0]) break; [heap[i], heap[j]] = [heap[j], heap[i]]; i = j; } } return top; };
  const REACH = 45 / M;
  for (const [k, n] of nodes) { const d = Math.hypot(n.r - ar, n.c - ac); if (d < REACH) { dist.set(k, d * M * 12); put(d * M * 12, k); } }
  let end = null, bd = Infinity;
  while (heap.length) {
    const [d, k] = pull();
    if (done.has(k)) continue;
    done.add(k);
    if (d >= bd) break;
    const n = nodes.get(k), e = Math.hypot(n.r - br, n.c - bc);
    if (e < REACH && d + e * M * 12 < bd) { bd = d + e * M * 12; end = k; }
    for (const [o, len] of n.near.length < 8 ? [...n.near, ...jump(n)] : n.near) { const x = d + len * (1 + [3, 1.5, 0.6, 0.2, 0.1, 0][edge.get(o) ?? 5]); if (!done.has(o) && x < (dist.get(o) ?? Infinity)) { dist.set(o, x); prev.set(o, k); put(x, o); } }
  }
  if (!end) return null;
  const line = []; for (let k = end; k; k = prev.get(k)) { const n = nodes.get(k); line.unshift([TOP - (n.r + 0.5) * M, TOP - (n.c + 0.5) * M, n.z]); }
  return line;
}
function simple(l, e) { // Douglas-Peucker
  if (l.length < 3) return l;
  const [a, b] = [l[0], l[l.length - 1]], dx = b[0] - a[0], dy = b[1] - a[1], len = Math.hypot(dx, dy); let m = 0, at = 0;
  for (let i = 1; i < l.length - 1; i++) { const d = len ? Math.abs((l[i][0] - a[0]) * dy - (l[i][1] - a[1]) * dx) / len : Math.hypot(l[i][0] - a[0], l[i][1] - a[1]); if (d > m) { m = d; at = i; } }
  return m <= e ? [a, b] : [...simple(l.slice(0, at + 1), e).slice(0, -1), ...simple(l.slice(at), e)];
}
const out = {};
for (const c of Object.keys(TUNNELS).map(Number)) {
  const ids = tileIds(g, c), seen = new Map(), want = new Set();
  for (const t of TUNNELS[c]) for (const [n, w] of [[t[0], t[1]], [t[2], t[3]]]) for (let a = -1; a <= 1; a++) for (let b = -1; b <= 1; b++) want.add((Math.floor((TOP - n) / T) + a) * 64 + Math.floor((TOP - w) / T) + b);
  for (const i of want) {
    const o = ids.get(i), b = o && o.obj && g.file(o.obj);
    if (b) chunks(b, (t, p, n) => { if (t === "MODF") for (let q = p; q < p + n; q += 64) { const fl = b.readUInt16LE(q + 56); if (fl & 8) seen.set(b.readUInt32LE(q + 4), { id: b.readUInt32LE(q), y: b.readFloatLE(q + 8), z: b.readFloatLE(q + 12), x: b.readFloatLE(q + 16), rot: [20, 24, 28].map(k => b.readFloatLE(q + k) * Math.PI / 180), s: fl & 4 ? b.readUInt16LE(q + 62) / 1024 : 1 }); } });
  }
  const posed = [...seen.values()].filter(o => [110553, 111596].includes(o.id)).map(o => ({ o, f: floors(o) }));
  console.log(`continent ${c} (${g.version}) : ${seen.size} bâtiments, ${posed.map(p => p.o.id + ":" + p.f.size).join(" ")}`);
  out[c] = TUNNELS[c].map(t => {
    let best = null;
    for (const p of posed) { const l = inside(p.f, t); if (l && (!best || l.length < best.length)) best = l; }
    const s = best && simple(best, 2), len = s && s.slice(1).reduce((a, p, i) => a + Math.hypot(p[0] - s[i][0], p[1] - s[i][1]), 0);
    console.log(t.join(","), best ? `→ ${best.length} pas, ${s.length} tournants, ${Math.round(len)} m (tout droit ${Math.round(Math.hypot(t[0] - t[2], t[1] - t[3]))}), bouts à ${Math.round(Math.hypot(s[0][0] - t[0], s[0][1] - t[1]))} et ${Math.round(Math.hypot(s[s.length - 1][0] - t[2], s[s.length - 1][1] - t[3]))} m` : "→ RIEN");
    return s && s.map(p => Math.round(p[0]) + "," + Math.round(p[1])).join(" ");
  });
}
if (process.argv[2] === "ecrire") {
  let s = fs.readFileSync(LUA, "utf8"); const nl = s.includes("\r\n") ? "\r\n" : "\n"; s = s.replace(/\r/g, "").replace(/\n-- Le dedans des tunnels[\s\S]*$/, "\n");
  s += "-- Le dedans des tunnels, d'une bouche à l'autre : nord,ouest de chaque tournant (tools/relief/tunnels.js)\nns.RELIEF_TUNNELS = {\n" + Object.entries(out).map(([c, l]) => `  [${c}] = {\n` + l.filter(Boolean).map(x => `    "${x}",`).join("\n") + "\n  },").join("\n") + "\n}\n";
  fs.writeFileSync(LUA, s.replace(/\n/g, nl));
} else console.log(out);
