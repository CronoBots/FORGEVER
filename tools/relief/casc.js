// Lecture seule des fichiers du jeu installé (archives CASC du client) : un fichier par son numéro, rien n'est téléchargé ni
// modifié. Usage : const { open } = require("./casc.js"); const g = open("C:/Program Files (x86)/World of Warcraft", "wowf");
//   g.file(782779) → Buffer, ou null s'il n'est pas sur ce disque.
const fs = require("fs"), path = require("path"), zlib = require("zlib");

function open(dir, product) {
  const info = fs.readFileSync(path.join(dir, ".build.info"), "utf8").split(/\r?\n/).filter(Boolean).map(l => l.split("|"));
  const head = info[0].map(h => h.split("!")[0]);
  const row = info.slice(1).find(r => r[head.indexOf("Product")] === product);
  if (!row) throw new Error("produit absent : " + product);
  const key = row[head.indexOf("Build Key")], version = row[head.indexOf("Version")];
  const conf = {};
  for (const l of fs.readFileSync(path.join(dir, "Data/config", key.slice(0, 2), key.slice(2, 4), key), "utf8").split("\n")) {
    const m = l.match(/^(\S+) = (.*)$/); if (m) conf[m[1]] = m[2].trim().split(" ");
  }
  // Où est chaque morceau : clé (9 octets) → archive, place, taille. Le dossier commun et celui du produit ; le dernier index de chaque lot
  const where = new Map(), handles = {};
  for (const sub of ["data", "ecache", product]) {
    const d = path.join(dir, "Data", sub);
    if (!fs.existsSync(d)) continue;
    const last = {};
    for (const f of fs.readdirSync(d).filter(f => /^[0-9a-f]{10}\.idx$/.test(f)).sort()) last[f.slice(0, 2)] = f;
    for (const f of Object.values(last)) {
      const b = fs.readFileSync(path.join(d, f));
      const n = b.readUInt32LE(0x20);
      for (let p = 0x28; p + 18 <= 0x28 + n; p += 18) {
        const k = b.toString("hex", p, p + 9);
        if (where.has(k)) continue;
        const hi = b[p + 9], lo = b.readUInt32BE(p + 10);
        where.set(k, [d, hi * 4 + (lo >>> 30), lo & 0x3fffffff, b.readUInt32LE(p + 14)]);
      }
    }
  }
  function raw(ekey) {
    const w = where.get(ekey.slice(0, 18));
    if (!w) return null;
    const f = path.join(w[0], "data." + String(w[1]).padStart(3, "0"));
    if (handles[f] === undefined) handles[f] = fs.existsSync(f) ? fs.openSync(f, "r") : null;
    if (handles[f] === null || w[3] <= 30) return null;
    const b = Buffer.alloc(w[3] - 30);
    fs.readSync(handles[f], b, 0, b.length, w[2] + 30);
    return b;
  }
  function blte(b) {
    if (!b || b.toString("latin1", 0, 4) !== "BLTE") return null;
    const hs = b.readUInt32BE(4), parts = [];
    let p = hs || 8;
    const sizes = [];
    if (hs) { const n = b.readUIntBE(9, 3); for (let i = 0; i < n; i++) sizes.push(b.readUInt32BE(12 + i * 24)); } else sizes.push(b.length - 8);
    for (const s of sizes) {
      const t = String.fromCharCode(b[p]), d = b.subarray(p + 1, p + s);
      if (t === "N") parts.push(d);
      else if (t === "Z") parts.push(zlib.inflateSync(d));
      else return null; // (morceau chiffré par le jeu : laissé de côté, jamais contourné)
      p += s;
    }
    return Buffer.concat(parts);
  }
  const enc = blte(raw(conf.encoding[1]));
  if (!enc) throw new Error("table des clés illisible");
  const ck = enc[3], ek = enc[4], page = enc.readUInt16BE(5) * 1024, count = enc.readUInt32BE(9);
  const ekeys = new Map();
  let base = 22 + enc.readUInt32BE(18) + count * (ck + 16);
  for (let i = 0; i < count; i++) for (let p = base + i * page, end = p + page; p + 6 + ck + ek <= end && enc[p];) {
    ekeys.set(enc.toString("hex", p + 6, p + 6 + ck), enc.toString("hex", p + 6 + ck, p + 6 + ck + ek));
    p += 6 + ck + enc[p] * ek;
  }
  const byContent = c => { const e = ekeys.get(c); return e ? blte(raw(e)) : null; };
  const root = byContent(conf.root[0]);
  if (!root) throw new Error("table des fichiers illisible");
  const hs = root.readUInt32LE(4), v = root.readUInt32LE(8), files = new Map();
  for (let p = hs; p < root.length;) {
    const n = root.readUInt32LE(p);
    let named, loc;
    if (v >= 2) { loc = root.readUInt32LE(p + 4); named = !((root.readUInt32LE(p + 8) | root.readUInt32LE(p + 12)) & 0x10000000); p += 17; }
    else { named = !(root.readUInt32LE(p + 4) & 0x10000000); loc = root.readUInt32LE(p + 8); p += 12; }
    let id = -1;
    for (let i = 0; i < n; i++) {
      id += 1 + root.readInt32LE(p + i * 4);
      if (!files.has(id) || loc & 0x12) files.set(id, root.toString("hex", p + n * 4 + i * 16, p + n * 4 + i * 16 + 16));
    }
    p += n * 20 + (named ? n * 8 : 0);
  }
  return { version, count: files.size, file: id => { const c = files.get(id); return c ? byContent(c) : null; } };
}
module.exports = { open };
