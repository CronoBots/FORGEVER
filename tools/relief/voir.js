// Contrôle à l'œil : la grille de marche d'une zone (ReliefData.lua) en image, avec des chemins par-dessus.
// Usage : node tools/relief/voir.js <UiMapAssignment.csv> <carte> <image.png> [chemins.txt]
//   chemins.txt : une ligne « nord,ouest » par point ; une ligne vide sépare deux chemins.
// Vert : on y marche ; bleu : on y nage ; noir : on n'y va pas.
const fs = require("fs"), zlib = require("zlib");
const [, , ASSIGN, MAP, OUT, PATHS] = process.argv;
const T = 1600 / 3, CELL = T / 32, ROW = 4096;
const lines = fs.readFileSync(ASSIGN, "utf8").split(/\r?\n/);
const head = lines[0].split(",");
let Z;
for (const l of lines.slice(1)) {
  const f = l.split(","), r = {};
  head.forEach((h, i) => r[h] = f[i]);
  if (r.UiMapID === MAP && ["0", "1", "2991"].includes(r.MapID)) Z = { c: r.MapID, n0: +r.Region_3, n1: +r.Region_0, w0: +r.Region_4, w1: +r.Region_1 };
}
// ReliefData.lua : les morceaux du continent
const src = fs.readFileSync("FORGEVER/ReliefData.lua", "utf8");
const block = src.split(`  [${Z.c}] = {`)[1].split("\n  },")[0];
const tiles = new Map();
for (const m of block.matchAll(/\[(\d+)\] = "([^"]*)"/g)) {
  const v = m[2].replace(/([#-C])([_-~])/g, (_, c, n) => c.repeat(n.charCodeAt(0) - 93));
  tiles.set(+m[1], v);
}
const cell = k => { const r = Math.floor(k / ROW), c = k % ROW, t = tiles.get((r >> 5) * 64 + (c >> 5)); return t ? t.charCodeAt((r & 31) * 32 + (c & 31)) - 35 : 0; };
const r0 = Math.floor((32 * T - Z.n0) / CELL), r1 = Math.ceil((32 * T - Z.n1) / CELL), c0 = Math.floor((32 * T - Z.w0) / CELL), c1 = Math.ceil((32 * T - Z.w1) / CELL);
const S = 3, w = (c1 - c0) * S, h = (r1 - r0) * S, px = Buffer.alloc(w * h * 3);
for (let r = r0; r < r1; r++) for (let c = c0; c < c1; c++) {
  const v = cell(r * ROW + c), col = v === 0 ? [15, 15, 18] : v > 16 ? [50, 90, 170] : [90, 140, 80];
  for (let a = 0; a < S; a++) for (let b = 0; b < S; b++) px.set(col, (((r - r0) * S + a) * w + (c - c0) * S + b) * 3);
}
const dot = (n, wv, col, s) => {
  const x = Math.round((32 * T - wv) / CELL - c0) * S, y = Math.round((32 * T - n) / CELL - r0) * S;
  for (let a = -s; a <= s; a++) for (let b = -s; b <= s; b++) if (x + a >= 0 && y + b >= 0 && x + a < w && y + b < h) px.set(col, ((y + b) * w + x + a) * 3);
};
if (PATHS) {
  let prev = null;
  for (const l of fs.readFileSync(PATHS, "utf8").split(/\r?\n/)) {
    if (!l.trim()) { prev = null; continue; }
    const [n, wv] = l.split(",").map(Number);
    if (prev) for (let i = 0; i <= 40; i++) dot(prev[0] + (n - prev[0]) * i / 40, prev[1] + (wv - prev[1]) * i / 40, [255, 210, 40], 1);
    dot(n, wv, [255, 60, 40], 2);
    prev = [n, wv];
  }
}
function crc(b) { let c, t = crc.t || (crc.t = Array.from({ length: 256 }, (_, n) => { c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; return c >>> 0; })); c = ~0; for (const x of b) c = t[(c ^ x) & 255] ^ (c >>> 8); return ~c >>> 0; }
const raw = Buffer.alloc((w * 3 + 1) * h);
for (let y = 0; y < h; y++) px.copy(raw, y * (w * 3 + 1) + 1, y * w * 3, (y + 1) * w * 3);
const ch = (t, d) => { const b = Buffer.alloc(12 + d.length); b.writeUInt32BE(d.length, 0); b.write(t, 4, "latin1"); d.copy(b, 8); b.writeUInt32BE(crc(b.subarray(4, 8 + d.length)), 8 + d.length); return b; };
const ih = Buffer.alloc(13); ih.writeUInt32BE(w, 0); ih.writeUInt32BE(h, 4); ih[8] = 8; ih[9] = 2;
fs.writeFileSync(OUT, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), ch("IHDR", ih), ch("IDAT", zlib.deflateSync(raw)), ch("IEND", Buffer.alloc(0))]));
console.log(OUT, w + "×" + h);
