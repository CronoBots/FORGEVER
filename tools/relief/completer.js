// Morceaux de relief absents de FORGEVER/ReliefData.lua (01/01/2027, capture : le chemin vers le mont Hyjal coupait les
// montagnes), lus dans le jeu installé (casc.js, lecture seule), et tunnels : le relief seul s'arrête à leur bouche.
//
// Usage : node tools/relief/completer.js
//   puis, pour chaque continent affiché : node tools/relief/obstacles.js calc <continent> <sortie.json> <morceaux>
//   et node tools/relief/obstacles.js ecrire <sortie.json>…
//   À lancer après gen.js. Sur des données déjà complètes : ne change rien, sauf les morceaux REFAITS.
const fs = require("fs"), path = require("path");
const { open, tileIds, terrain, current, pack, GAME } = require("./obstacles.js");
const { grid, parts, DIRS } = require("./grille.js");
const LUA = path.join(__dirname, "../../FORGEVER/ReliefData.lua");
const T = 1600 / 3, TOP = 32 * T, CELL = T / 32, ROW = 4096, BIG = 400;
// Zones ajoutées par Forever : nord, ouest, sud, est (UiMapAssignment) — Rives Claires, mont Hyjal, île de Zéphras
const ZONES = { 0: [-6466.7, -1891.7, -9700, -6741.7], 1: [6304.2, -922.9, 3989.6, -4395.8], 2991: [4956.2, 4231.2, 1247.9, -1331.2] };
// La gorge du Sombre murmure : ses petits replats entre deux tunnels avaient été écartés par gen.js, faute de lien
const REFAITS = { 1: [[21, 39], [22, 39], [22, 40], [23, 39], [23, 40]] };
// Tunnels : deux bouches (nord, ouest). Ce sont les trous que le sol laisse contre les bâtiments 110553 (gorge) et 111596
// (repaire des Grumegueules : Gangrebois, Berceau-de-l'Hiver, Reflet-de-Lune).
const TUNNELS = { 1: [
  [4804, -4679, 4808, -4756], [4696, -4271, 4617, -4275], [4546, -4229, 4525, -4150], [4429, -4083, 4363, -4058], [4590, -3901, 4554, -3958],
  [4738, -4658, 4663, -4658], [4709, -4436, 4633, -4458], [4567, -4508, 4485, -4501],
  [6838, -2108, 6931, -2273], [6838, -2108, 7354, -2204], [6931, -2273, 7354, -2204]] };

const g = open(GAME, "wowf"), tileOf = k => (Math.floor(k / ROW) >> 5) * 64 + ((k % ROW) >> 5);
const slot = k => (Math.floor(k / ROW) & 31) * 32 + (k & 31);
let src = fs.readFileSync(LUA, "utf8"); const nl = src.includes("\r\n") ? "\r\n" : "\n"; src = src.replace(/\r/g, "");
for (const c of Object.keys(ZONES).map(Number)) {
  const ids = tileIds(g, c), now = src.includes(`\n  [${c}] = {\n`) ? current(c) : new Map();
  const make = new Set((REFAITS[c] || []).map(([r, k]) => r * 64 + k)), [n0, w0, n1, w1] = ZONES[c];
  for (let r = Math.floor((TOP - n0) / T); r <= Math.floor((TOP - n1) / T); r++) for (let k = Math.floor((TOP - w0) / T); k <= Math.floor((TOP - w1) / T); k++)
    if (!now.has(r * 64 + k) && ids.has(r * 64 + k)) make.add(r * 64 + k);
  const want = new Set();
  for (const t of make) for (let a = -2; a <= 2; a++) for (let b = -2; b <= 2; b++) if (ids.has(t + a * 64 + b)) want.add(t + a * 64 + b);
  for (const t of TUNNELS[c] || []) for (const [n, w] of [[t[0], t[1]], [t[2], t[3]]]) want.add(Math.floor((TOP - n) / T) * 64 + Math.floor((TOP - w) / T));
  const G = grid(terrain(g, ids, [...want])), p = parts(G);
  // La case d'une bouche : la plus proche dans un vrai bout de terrain
  const mouth = (n, w) => {
    const k = Math.floor((TOP - n) / CELL) * ROW + Math.floor((TOP - w) / CELL);
    let best = null;
    for (let a = -4; a <= 4; a++) for (let b = -4; b <= 4; b++) { const o = k + a * ROW + b, d = Math.hypot(a, b); if (p.size[p.id.get(o)] >= 50 && (make.has(tileOf(o)) || (now.get(tileOf(o)) || [])[slot(o)]) && (!best || d < best[1])) best = [o, d]; }
    if (!best) throw new Error(`bouche sans terrain : ${n}, ${w}`);
    return best[0];
  };
  const links = (TUNNELS[c] || []).map(t => { const a = mouth(t[0], t[1]), b = mouth(t[2], t[3]); return [a, b, Math.max(10, Math.round(Math.hypot(Math.floor(a / ROW) - Math.floor(b / ROW), a % ROW - b % ROW) * 10))]; });
  const kept = new Set(); p.size.forEach((n, i) => { if (n >= BIG) kept.add(i); });
  if (c === 2991) kept.delete(p.id.get((Math.floor((TOP - n0) / T) * 32 + 4) * ROW + Math.floor((TOP - w0) / T) * 32 + 40)); // (la plaine de vide sous l'île)
  for (let more = true; more;) { more = false; for (const [a, b] of links) { const x = p.id.get(a), y = p.id.get(b); if (kept.has(x) !== kept.has(y)) { kept.add(x); kept.add(y); more = true; } } }
  // Une case existe : dans un morceau refait, si son ensemble est gardé ; ailleurs, si elle y était déjà
  const there = k => make.has(tileOf(k)) ? kept.has(p.id.get(k)) : ((now.get(tileOf(k)) || [])[slot(k)] || 0) > 0;
  const out = new Map(now); let cells = 0, sewn = 0;
  for (const t of make) out.set(t, new Array(1024).fill(0));
  for (const [k, a] of G.cells) {
    const t = tileOf(k), mine = make.has(t);
    if (!there(k)) continue;
    let e = mine ? 0 : (now.get(t)[slot(k)] - 1) & 15;
    DIRS.forEach((d, i) => {
      const o = k + d[0] * ROW + d[1];
      if (!mine && !make.has(tileOf(o))) return; // (rien de changé entre deux morceaux gardés)
      e &= ~(1 << i); if (a.e >> i & 1 && there(o)) { e |= 1 << i; if (!mine) sewn++; }
    });
    out.get(t)[slot(k)] = 1 + e + (mine ? (a.water ? 16 : 0) : (now.get(t)[slot(k)] - 1) & 16);
    if (mine) cells++;
  }
  for (const t of make) if (!out.get(t).some(v => v)) out.delete(t);
  const body = `\n  [${c}] = {\n` + [...out].sort((a, b) => a[0] - b[0]).map(([t, v]) => `    [${t}] = "${pack(v)}",`).join("\n") + "\n  },";
  const i = src.indexOf(`\n  [${c}] = {\n`);
  if (i >= 0) src = src.slice(0, i) + body + src.slice(src.indexOf("\n  },", i) + 5);
  else { const j = src.indexOf("\n}\n", src.indexOf("ns.RELIEF = {")); src = src.slice(0, j) + body + src.slice(j); }
  if (links.length) src = src.replace(new RegExp(`(ns\\.RELIEF_LIENS = \\{[\\s\\S]*?\\n  \\[${c}\\] = ")([^"]*)"`), (_, a, old) => a + [...new Set([...old.split(";"), ...links.map(l => l.join(","))])].join(";") + '"');
  const done = [...make].filter(t => out.has(t));
  console.log(`continent ${c} (${g.version}) : ${done.length} morceaux, ${cells} cases, ${sewn} passages recousus, ${links.length} tunnels\n  ${done.join(",")}`);
}
fs.writeFileSync(LUA, src.replace(/\n/g, nl));
