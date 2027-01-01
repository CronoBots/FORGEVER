// Gros arbres et rochers dans FORGEVER/ReliefData.lua (01/01/2027, « je dois passer dans l'arbre » : la grille ne connaissait
// que le relief du sol). Lit les fichiers du jeu installé (casc.js, lecture seule), coupe chaque gros objet posé sur le sol à
// hauteur d'épaule, et ferme les passages qui le traversent. Rien n'est jamais ouvert : seulement des passages en moins.
//
// Usage : node tools/relief/obstacles.js calc <continent 0|1|2991> <sortie.json>     (un par continent, en même temps)
//           (un quatrième mot : les seuls morceaux à corriger, séparés par des virgules ; completer.js donne la liste)
//         node tools/relief/obstacles.js ecrire <sortie.json>…                       (corrige ReliefData.lua)
//   Lancer « calc » sur une grille sortie de gen.js.
// Les bâtiments (WMO) sont laissés de côté : leurs portes sont plus étroites qu'une case.
const fs = require("fs"), path = require("path"), os = require("os");
const { open } = require("./casc.js");
const { read, S, LAND } = require("./adt.js");
const { grid, DIRS, F } = require("./grille.js");
const GAME = process.env.WOW_DIR || "C:/Program Files (x86)/World of Warcraft";
const WDT = { 0: 775971, 1: 782779, 2991: 7198644 };
const LUA = path.join(__dirname, "../../FORGEVER/ReliefData.lua");
const LOW = 1.7; // (au-dessous, on saute ou on enjambe)
const WIDE = 6; // côté du plus petit objet retenu, en mètres
const THICK = 12; // un tronc ou un rocher de cette épaisseur : même le trait dessiné doit en faire le tour
const DETOUR = 12; // en cases de 16,67 m
const FLAT = Math.cos(50 * Math.PI / 180); // un dessus moins penché se grimpe

function chunks(b, f) { for (let p = 0; p + 8 <= b.length;) { const n = b.readUInt32LE(p + 4); f(b.toString("latin1", p, p + 4).split("").reverse().join(""), p + 8, n); p += 8 + n; } }
function tileIds(g, c) {
  const w = g.file(WDT[c]), out = new Map();
  chunks(w, (t, p, n) => { if (t === "MAID") for (let i = 0; i < n / 32; i++) { const r = w.readUInt32LE(p + i * 32); if (r) out.set(i, { root: r, obj: w.readUInt32LE(p + i * 32 + 4) }); } });
  return out;
}
// La coque d'un objet : ses triangles de collision { v: [[x, y, z]…], t: [[a, b, c]…] }
function shell(g, id) {
  const f = g.file(id);
  if (!f) return null;
  const b = f.toString("latin1", 0, 4) === "MD21" ? f.subarray(8) : f;
  if (b.toString("latin1", 0, 4) !== "MD20") return null;
  const nt = b.readUInt32LE(0xd8), ot = b.readUInt32LE(0xdc), nv = b.readUInt32LE(0xe0), ov = b.readUInt32LE(0xe4);
  if (!nt || !nv) return null;
  const v = [], t = [];
  for (let i = 0; i < nv; i++) v.push([0, 4, 8].map(k => b.readFloatLE(ov + i * 12 + k)));
  for (let i = 0; i < nt; i += 3) t.push([0, 2, 4].map(k => b.readUInt16LE(ot + i * 2 + k)));
  return { v, t };
}
// Les objets posés d'un continent, dans le repère de la grille : x vers le sud, y vers l'est, en mètres depuis le coin nord-ouest
function placed(g, tiles, want) {
  const seen = new Set(), out = [];
  for (const i of want) {
    const o = tiles.get(i), b = o && o.obj && g.file(o.obj);
    if (!b) continue;
    chunks(b, (t, p, n) => {
      if (t !== "MDDF") return;
      for (let q = p; q < p + n; q += 36) {
        const uid = b.readUInt32LE(q + 4);
        if (seen.has(uid)) continue;
        seen.add(uid);
        out.push({ id: b.readUInt32LE(q), y: b.readFloatLE(q + 8), z: b.readFloatLE(q + 12), x: b.readFloatLE(q + 16),
          rot: [20, 24, 28].map(k => b.readFloatLE(q + k) * Math.PI / 180), s: b.readUInt16LE(q + 32) / 1024 });
      }
    });
  }
  return out;
}
function turn([x, y, z], [rx, ry, rz], extra) { // autour de x (rz), puis y (rx), puis la verticale (ry)
  let a = Math.cos(rz), b = Math.sin(rz); [y, z] = [y * a - z * b, y * b + z * a];
  a = Math.cos(rx); b = Math.sin(rx); [x, z] = [x * a + z * b, -x * b + z * a];
  a = Math.cos(ry + (extra || 0)); b = Math.sin(ry + (extra || 0)); return [x * a - y * b, x * b + y * a, z];
}
// Le segment touche-t-il le carré de côté S ?
function touches(ax, ay, bx, by, x0, y0) {
  let t0 = 0, t1 = 1;
  for (const [p, d, lo] of [[ax, bx - ax, x0], [ay, by - ay, y0]]) {
    if (Math.abs(d) < 1e-9) { if (p < lo || p > lo + S) return false; continue; }
    let a = (lo - p) / d, b = (lo + S - p) / d; if (a > b) [a, b] = [b, a];
    t0 = Math.max(t0, a); t1 = Math.min(t1, b);
    if (t0 > t1) return false;
  }
  return true;
}
// Cases fines traversées par une paroi : numéros rang × 65536 + colonne. ground(r, c) : hauteur du sol, ou null
function walls(g, objects, ground, extra) {
  const shells = new Map(), out = new Set(), big = new Set(), used = new Map();
  for (const o of objects) {
    if (!shells.has(o.id)) shells.set(o.id, shell(g, o.id));
    const m = shells.get(o.id);
    if (!m) continue;
    const v = m.v.map(p => { const q = turn(p, o.rot, extra); return [o.x + q[0] * o.s, o.y + q[1] * o.s, o.z + q[2] * o.s]; });
    let a = [1e9, 1e9], b = [-1e9, -1e9];
    for (const p of v) for (const k of [0, 1]) { a[k] = Math.min(a[k], p[k]); b[k] = Math.max(b[k], p[k]); }
    if (Math.max(b[0] - a[0], b[1] - a[1]) < WIDE) continue;
    let hit = 0, box = [1e9, 1e9, -1e9, -1e9]; const mine = [];
    for (const t of m.t) {
      const P = t.map(i => v[i]), u = [0, 1, 2].map(k => P[1][k] - P[0][k]), w = [0, 1, 2].map(k => P[2][k] - P[0][k]);
      const n = [u[1] * w[2] - u[2] * w[1], u[2] * w[0] - u[0] * w[2], u[0] * w[1] - u[1] * w[0]], len = Math.hypot(...n);
      if (!len || Math.abs(n[2]) / len > FLAT) continue;
      const zs = P.map(p => p[2]), zlo = Math.min(...zs), zhi = Math.max(...zs);
      const r0 = Math.floor(Math.min(...P.map(p => p[0])) / S), r1 = Math.floor(Math.max(...P.map(p => p[0])) / S);
      const c0 = Math.floor(Math.min(...P.map(p => p[1])) / S), c1 = Math.floor(Math.max(...P.map(p => p[1])) / S);
      for (let r = r0; r <= r1; r++) for (let c = c0; c <= c1; c++) {
        const k = r * 65536 + c;
        const h = ground(r, c);
        if (h === null || h + LOW < zlo || h + LOW > zhi) continue;
        const cut = [];
        for (const [i, j] of [[0, 1], [1, 2], [2, 0]]) {
          const d = P[j][2] - P[i][2], f = d ? (h + LOW - P[i][2]) / d : -1;
          if (f >= 0 && f <= 1) cut.push([P[i][0] + (P[j][0] - P[i][0]) * f, P[i][1] + (P[j][1] - P[i][1]) * f]);
        }
        if (cut.length >= 2 && touches(cut[0][0], cut[0][1], cut[1][0], cut[1][1], r * S, c * S)) { out.add(k); mine.push(k); hit++; box = [Math.min(box[0], r), Math.min(box[1], c), Math.max(box[2], r), Math.max(box[3], c)]; }
      }
    }
    if (Math.min(box[2] - box[0], box[3] - box[1]) * S >= THICK) for (const k of mine) big.add(k);
    if (hit) used.set(o.id, (used.get(o.id) || 0) + 1);
  }
  return { cells: out, big, used };
}
// Terrain d'un continent : morceaux dépliés par le lecteur de gen.js
function terrain(g, tiles, want) {
  const tmp = path.join(os.tmpdir(), "forgever-relief-" + process.pid + ".adt"), out = new Map();
  for (const i of want) { const b = tiles.has(i) && g.file(tiles.get(i).root); if (b) { fs.writeFileSync(tmp, b); out.set(i, read(tmp, {})); } }
  if (fs.existsSync(tmp)) fs.unlinkSync(tmp);
  return out;
}
const groundOf = land => (r, c) => { const t = land.get((r >> 7) * 64 + (c >> 7)); return t ? t.z[(r & 127) * F + (c & 127)] : null; };

// ReliefData.lua : lire, écrire
function unpack(s) { const v = []; for (let i = 0; i < s.length; i++) { const k = s.charCodeAt(i); if (k >= 94) { const a = v[v.length - 1]; for (let j = 1; j < k - 93; j++) v.push(a); } else v.push(k - 35); } return v; }
function pack(v) {
  let s = "";
  for (let i = 0; i < 1024;) { let j = i + 1; while (j < 1024 && v[j] === v[i] && j - i < 33) j++; s += String.fromCharCode(35 + v[i]) + (j - i >= 2 ? String.fromCharCode(93 + j - i) : ""); i = j; }
  return s;
}
function current(c) {
  const src = fs.readFileSync(LUA, "utf8").replace(/\r/g, ""), i = src.indexOf(`\n  [${c}] = {\n`), out = new Map();
  for (const m of src.slice(i, src.indexOf("\n  },", i)).matchAll(/\[(\d+)\] = "(.*)",/g)) out.set(+m[1], unpack(m[2]));
  return out;
}
module.exports = { open, tileIds, placed, walls, terrain, groundOf, current, pack, GAME };

if (require.main === module && process.argv[2] === "calc") {
  const c = +process.argv[3], g = open(GAME, "wowf"), tiles = tileIds(g, c), now = current(c), only = process.argv[5] && new Set(process.argv[5].split(",").map(Number)), want = [...now.keys()], t0 = Date.now();
  const land = terrain(g, tiles, want);
  const w = walls(g, placed(g, tiles, [...tiles.keys()]), groundOf(land));
  const without = grid(land).cells;
  let closed = 0;
  for (const k of w.cells) { const t = land.get((k / 65536 >> 7) * 64 + ((k & 65535) >> 7)); const i = t && (Math.floor(k / 65536) & 127) * F + (k & 127); if (t && t.kind[i]) { t.kind[i] = 0; closed++; } }
  const with_ = grid(land).cells;
  // Les passages perdus : présents aujourd'hui et sans les objets, absents avec
  // … et ceux dont le trait, dessiné tout droit du milieu d'une case au milieu de la voisine, touche une paroi
  const crosses = (k, d) => {
    const r0 = Math.floor(k / 4096) * 4 + 2, c0 = (k % 4096) * 4 + 2;
    // (le milieu d'une case tombe entre deux cases fines : les deux côtés du trait comptent)
    for (let i = 0; i <= 16; i++) for (const g of [-0.01, 0.01]) if (w.big.has(Math.floor(r0 + DIRS[d][0] * i / 4 + g) * 65536 + Math.floor(c0 + DIRS[d][1] * i / 4 + (d === 3 ? -g : g)))) return true;
    return false;
  };
  const cut = new Map(), cells = new Map();
  for (const [t, v] of now) v.forEach((x, i) => { if (x) cells.set(((t >> 6) * 32 + (i >> 5)) * 4096 + (t & 63) * 32 + (i & 31), x - 1); });
  for (const [k, x] of cells) { const a = without.get(k), b = with_.get(k); let m = 0; for (let d = 0; d < 4; d++) if (x >> d & 1 && (crosses(k, d) || a && a.e >> d & 1 && !(b && b.e >> d & 1))) m |= 1 << d; if (m && (!only || only.has((k >> 17) * 64 + ((k & 4095) >> 5)))) cut.set(k, m); }
  // Un objet se contourne : un passage ne se ferme que si l'on rejoint l'autre côté en DETOUR pas au plus. Sinon (rampe, col,
  // case prise dans un tronc) il est rendu, d'abord parmi ceux qui frôlent un objet, puis parmi ceux qui traversent un gros
  // tronc. Aucun lieu n'est donc isolé, aucune case ne disparaît, et une case prise dans un tronc n'a qu'une sortie.
  const open8 = new Uint8Array(2048 * 4096), seen = new Int32Array(2048 * 4096), all8 = [...DIRS, ...DIRS.map(([a, b]) => [-a, -b])].map(([a, b]) => a * 4096 + b);
  const set = (k, d) => { open8[k] |= 1 << d; open8[k + all8[d]] |= 16 << d; };
  for (const [k, x] of cells) for (let d = 0; d < 4; d++) if (x >> d & 1 && !((cut.get(k) || 0) >> d & 1)) set(k, d);
  let mark = 0, back = 0;
  const around = (a, b) => {
    let edge = [a]; seen[a] = ++mark;
    for (let n = 0; n < DETOUR && edge.length; n++) {
      const next = [];
      for (const k of edge) for (let d = 0; d < 8; d++) if (open8[k] >> d & 1) { const o = k + all8[d]; if (o === b) return true; if (seen[o] !== mark) { seen[o] = mark; next.push(o); } }
      edge = next;
    }
    return false;
  };
  const list = [];
  for (const [k, m] of cut) for (let d = 0; d < 4; d++) if (m >> d & 1) list.push({ k, d, big: crosses(k, d) });
  list.sort((x, y) => x.big - y.big || (x.d > 1) - (y.d > 1));
  for (const l of list) if (!around(l.k, l.k + all8[l.d])) { set(l.k, l.d); cut.set(l.k, cut.get(l.k) & ~(1 << l.d)); back++; }
  for (const [k, x] of cells) {
    const r = Math.floor(k / 4096), cc = k % 4096;
    now.get((r >> 5) * 64 + (cc >> 5))[(r & 31) * 32 + (cc & 31)] = 1 + (x & 15 & ~(cut.get(k) || 0)) + (x & 16);
  }
  const miss = [...cells.keys()].filter(k => !without.has(k)).length;
  fs.writeFileSync(process.argv[4], JSON.stringify({ c, version: g.version, tiles: [...now].map(([t, v]) => [t, pack(v)]) }));
  console.log(`continent ${c} (${g.version}) : ${land.size}/${want.length} morceaux ; ${[...w.used.values()].reduce((a, b) => a + b, 0)} gros objets, ${closed} cases fines fermées ; ${cells.size} cases (${miss} absentes du calcul), ${cut.size} avec un passage en moins, ${back} passages rendus ; ${Math.round((Date.now() - t0) / 1000)} s`);
} else if (require.main === module && process.argv[2] === "ecrire") {
  const src = fs.readFileSync(LUA, "utf8"), nl = src.includes("\r\n") ? "\r\n" : "\n";
  let s = src.replace(/\r/g, "");
  for (const f of process.argv.slice(3)) {
    const o = JSON.parse(fs.readFileSync(f, "utf8")), head = `\n  [${o.c}] = {\n`, i = s.indexOf(head), j = s.indexOf("\n  },", i);
    s = s.slice(0, i) + head + o.tiles.map(([t, v]) => `    [${t}] = "${v}",`).join("\n") + s.slice(j);
  }
  fs.writeFileSync(LUA, s.replace(/\n/g, nl));
  console.log("ReliefData.lua : " + Math.round(src.length / 1024) + " → " + Math.round(s.length / 1024) + " Ko");
}
