// Lecture d'un morceau de terrain du jeu (fichier ADT racine) : hauteurs, trous, eau, zone de chaque carré.
// Un morceau fait 1600/3 m de côté, 16 × 16 carrés ; ici 128 × 128 cases de 4,17 m.
const fs = require("fs");
const S = 100 / 24; // côté d'une case
const STEEP = 1.1918; // pente la plus forte qu'on puisse monter : 50 degrés
const LAND = 1, WATER = 2, HOLE = 4, LAVA = 8;

function read(file, liquid) {
  const b = fs.readFileSync(file);
  const N = 128, z = new Float32Array(N * N), kind = new Uint8Array(N * N), area = new Uint16Array(256);
  const chunks = [];
  let mh2o = -1;
  for (let p = 0; p + 8 <= b.length;) {
    const t = b.readUInt32LE(p), n = b.readUInt32LE(p + 4);
    if (t === 0x4d434e4b) chunks.push(p + 8);
    else if (t === 0x4d48324f) mh2o = p + 8;
    p += 8 + n;
  }
  for (const p of chunks) {
    const flags = b.readUInt32LE(p), ix = b.readUInt32LE(p + 4), iy = b.readUInt32LE(p + 8);
    area[iy * 16 + ix] = b.readUInt32LE(p + 0x34);
    const base = b.readFloatLE(p + 0x70);
    let q = p + 128, v = -1;
    const end = p + b.readUInt32LE(p - 4);
    while (q + 8 <= end) {
      const t = b.readUInt32LE(q), n = b.readUInt32LE(q + 4);
      if (t === 0x4d435654) { v = q + 8; break; }
      q += 8 + n;
    }
    if (v < 0) continue;
    const h = i => b.readFloatLE(v + i * 4) + base;
    const fine = flags & 0x10000, low = b.readUInt16LE(p + 0x3c);
    for (let i = 0; i < 8; i++) for (let j = 0; j < 8; j++) {
      const A = h(i * 17 + j), B = h(i * 17 + j + 1), C = h((i + 1) * 17 + j), D = h((i + 1) * 17 + j + 1), M = h(i * 17 + 9 + j);
      const hole = fine ? (b[p + 0x14 + i] >> j) & 1 : (low >> ((i >> 1) * 4 + (j >> 1))) & 1;
      // Pente de chacun des quatre triangles de la case
      let ok = 0;
      for (const [a, c] of [[A, B], [B, D], [D, C], [C, A]]) if (Math.hypot((c - a) / S, (M - (a + c) / 2) / (S / 2)) <= STEEP) ok++;
      const k = (iy * 8 + i) * N + ix * 8 + j;
      z[k] = M;
      kind[k] = hole ? HOLE : ok >= 2 && !(flags & 2) ? LAND : 0;
    }
  }
  if (mh2o >= 0) for (let c = 0; c < 256; c++) {
    const off = b.readUInt32LE(mh2o + c * 12), n = b.readUInt32LE(mh2o + c * 12 + 4);
    for (let l = 0; l < n; l++) {
      const p = mh2o + off + l * 24, type = b.readUInt16LE(p), lvf = b.readUInt16LE(p + 2);
      const max = b.readFloatLE(p + 8), x0 = b[p + 12], y0 = b[p + 13], w = b[p + 14], h = b[p + 15], bits = b.readUInt32LE(p + 16);
      const full = lvf === 2 && w === 0;
      for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
        if (bits) { const i = y * w + x; if (!((b[mh2o + bits + (i >> 3)] >> (i & 7)) & 1)) continue; }
        const k = ((c >> 4) * 8 + y0 + y) * N + (c & 15) * 8 + x0 + x;
        const burn = liquid[type] >= 2;
        if (max > z[k] + (burn ? 0.1 : 1.4) && !(kind[k] & HOLE)) { kind[k] = burn ? LAVA : WATER; z[k] = max; }
      }
    }
  }
  return { z, kind, area, n: chunks.length };
}
module.exports = { read, S, STEEP, LAND, WATER, HOLE, LAVA };
