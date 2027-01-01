// Génère FORGEVER/ReliefData.lua (où l'on marche, case par case) et FORGEVER_Quetes/ObjectifsData.lua (où se fait chaque objectif
// de quête, regroupé en lieux).
//
// Usage : node tools/relief/gen.js <dossier des morceaux .adt> <LiquidType.csv> <UiMap.csv> <UiMapAssignment.csv> <objectifs.tsv>
//   - morceaux : fichiers de terrain du jeu (ADT racine), nommés <continent>_<rang>_<colonne>.adt, pris sur wago.tools
//     (tools/relief/telecharge.py : https://wago.tools/api/casc/<numéro>, numéros dans la table MAID des fichiers WDT) ;
//   - LiquidType, UiMap, UiMapAssignment : tables officielles du jeu, sur https://wago.tools/db2/<table>/csv ;
//   - objectifs.tsv : sortie de tools/relief/objectifs.lua (QuestieDB Forever).
// Ensuite, TOUJOURS : tools/relief/obstacles.js (gros arbres et rochers), sinon le chemin les traverse de nouveau.
// Sources et licences : NOTICE.md.
const fs = require("fs");
const { load, liquids, grid, parts, DIRS } = require("./grille.js");
const [, , ADT, LIQ, UIMAP, ASSIGN, OBJ] = process.argv;
const T = 1600 / 3, CELL = T / 32, ROW = 4096;

function csv(file) {
  const lines = fs.readFileSync(file, "utf8").split(/\r?\n/).filter(Boolean);
  const split = l => (l.match(/("([^"]|"")*"|[^,]*)(,|$)/g) || []).map(x => x.replace(/,$/, "").replace(/^"|"$/g, ""));
  const head = split(lines[0]);
  return lines.slice(1).map(l => { const f = split(l), o = {}; head.forEach((h, i) => o[h] = f[i]); return o; });
}
// Zones : carte → { continent, nord et ouest des bords }
const kinds = {};
for (const r of csv(UIMAP)) kinds[r.ID] = r.Type;
const ZONES = {};
for (const r of csv(ASSIGN)) {
  if (kinds[r.UiMapID] !== "3" || !["0", "1", "2991"].includes(r.MapID)) continue;
  ZONES[r.UiMapID] = { c: +r.MapID, n0: +r.Region_3, n1: +r.Region_0, w0: +r.Region_4, w1: +r.Region_1 }; // (haut : nord le plus grand)
}
const toWorld = (z, x, y) => [z.n0 - y / 100 * (z.n0 - z.n1), z.w0 - x / 100 * (z.w0 - z.w1)];
const cellOf = (n, w) => Math.floor((32 * T - n) / CELL) * ROW + Math.floor((32 * T - w) / CELL);

// Objectifs : points bruts
const objectives = [], bosses = {};
for (const l of fs.readFileSync(OBJ, "utf8").split(/\r?\n/)) {
  const f = l.split("\t");
  if (f[0] === "W" && ZONES[f[4]]) objectives.push({ q: +f[1], kind: f[2], rank: +f[3], map: +f[4], pts: f[5].split(";").map(p => p.split(",").map(Number)) });
  if (f[0] === "D") (bosses[f[1]] = bosses[f[1]] || []).push(f[2] + f[3] + ":" + f[4]);
}

// Alphabet : 64 signes sans guillemet ni barre oblique inverse
const ABC = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz+-";
const two = v => ABC[Math.floor(v / 64)] + ABC[v % 64];

const liquid = liquids(LIQ);
const maps = load(ADT, liquid);
const relief = {}, links = {}, report = [];
const keep = {}; // continent → cases gardées (pour les objectifs)
for (const c of Object.keys(maps).sort((a, b) => a - b)) {
  const g = grid(maps[c]);
  const p = parts(g);
  // Ce qui compte dans chaque ensemble : les lieux d'objectifs
  const weight = new Array(p.size.length).fill(0);
  for (const o of objectives) {
    const z = ZONES[o.map];
    if (z.c !== +c) continue;
    for (const [x, y] of o.pts) { const id = p.id.get(cellOf(...toWorld(z, x, y))); if (id !== undefined) weight[id]++; }
  }
  // Grands ensembles gardés ; un petit l'est s'il a des objectifs et un grand ensemble tout près (on y passe forcément
  // par un pont, une rampe ou une porte que le relief ne montre pas) : un lien l'y rattache
  const BIG = 400, kept = new Set(), extra = [];
  p.size.forEach((n, i) => { if (n >= BIG) kept.add(i); });
  const sizes = p.size.map((n, i) => [n, i]).filter(([n, i]) => n < BIG && n >= 3 && weight[i] >= 2).sort((a, b) => b[0] - a[0]);
  const members = new Map();
  for (const [k, id] of p.id) if (!kept.has(id)) { if (!members.has(id)) members.set(id, []); members.get(id).push(k); }
  for (const [, id] of sizes) {
    let best = null;
    for (const k of members.get(id) || []) {
      for (let dr = -6; dr <= 6; dr++) for (let dc = -6; dc <= 6; dc++) {
        const o = k + dr * ROW + dc, oid = p.id.get(o);
        if (oid === undefined || !kept.has(oid)) continue;
        const d = Math.hypot(dr, dc);
        if (!best || d < best[2]) best = [k, o, d];
      }
    }
    if (best) { kept.add(id); extra.push([best[0], best[1], Math.round(best[2] * 10 * 3)]); }
  }
  // Cases gardées, par morceau de 32 × 32
  const tiles = new Map();
  for (const [k, a] of g.cells) {
    if (!kept.has(p.id.get(k))) continue;
    const r = Math.floor(k / ROW), cc = k % ROW, t = (r >> 5) * 64 + (cc >> 5);
    if (!tiles.has(t)) tiles.set(t, new Uint8Array(1024));
    // Liens vers des cases écartées : retirés
    let e = 0;
    DIRS.forEach((d, i) => { if ((a.e >> i) & 1 && kept.has(p.id.get(k + d[0] * ROW + d[1]))) e |= 1 << i; });
    tiles.get(t)[(r & 31) * 32 + (cc & 31)] = 1 + e + (a.water ? 16 : 0);
  }
  keep[c] = { p, kept };
  // Une suite de cases pareilles : la case, puis combien (2 à 33)
  const out = {};
  let bytes = 0;
  for (const [t, v] of [...tiles].sort((a, b) => a[0] - b[0])) {
    let s = "";
    for (let i = 0; i < 1024;) {
      let j = i + 1;
      while (j < 1024 && v[j] === v[i] && j - i < 33) j++;
      const ch = String.fromCharCode(35 + v[i]);
      s += j - i >= 2 ? ch + String.fromCharCode(93 + j - i) : ch;
      i = j;
    }
    out[t] = s; bytes += s.length;
  }
  relief[c] = out; links[c] = extra;
  report.push(`continent ${c} : ${g.cells.size} cases lues, ${[...kept].reduce((s, i) => s + p.size[i], 0)} gardées, ${extra.length} liens, ${tiles.size} morceaux, ${Math.round(bytes / 1024)} Ko`);
}

// Objectifs regroupés en lieux : le plus dense d'abord, rayon 75 m ; un lieu sans case où marcher autour est écarté
const R2 = 75 * 75;
const lines = {};
let nPlaces = 0;
for (const o of objectives) {
  const z = ZONES[o.map], k = keep[z.c];
  let pts = o.pts.map(([x, y]) => { const [n, w] = toWorld(z, x, y); return { x, y, n, w }; });
  const places = [];
  while (pts.length && places.length < 12) {
    let best = null, bn = -1;
    for (const a of pts) {
      let n = 0;
      for (const b of pts) if ((a.n - b.n) ** 2 + (a.w - b.w) ** 2 < R2) n++;
      if (n > bn) { best = a; bn = n; }
    }
    const inside = pts.filter(b => (best.n - b.n) ** 2 + (best.w - b.w) ** 2 < R2);
    pts = pts.filter(b => !inside.includes(b));
    let r = 0;
    for (const b of inside) r = Math.max(r, Math.hypot(best.n - b.n, best.w - b.w));
    places.push({ x: best.x, y: best.y, n: inside.length, r });
  }
  // Les petits groupes à côté d'un gros ne servent pas : seuls ceux qui pèsent au moins le quart du premier restent
  const top = places.length ? places[0].n : 0;
  const good = places.filter(pl => pl.n * 4 >= top || pl.n >= 6);
  if (!good.length) continue;
  // Code : objectif (sorte et rang), puis chaque lieu : x, y (de 0 à 4095 sur la carte), rayon (par 5 m)
  const code = o.kind + o.rank + good.map(pl => two(Math.min(4095, Math.round(pl.x * 40.95))) + two(Math.min(4095, Math.round(pl.y * 40.95))) + ABC[Math.min(63, Math.round(pl.r / 5))]).join("");
  nPlaces += good.length;
  (lines[o.map] = lines[o.map] || {})[o.q] = ((lines[o.map] || {})[o.q] || []).concat(code);
}

const HEAD = "local _, ns = ...\n\n";
let s = HEAD + "-- Où l'on marche, case par case (16,7 m). Généré par tools/relief/gen.js d'après le relief officiel du jeu (fichiers de terrain,\n" +
  "-- par wago.tools). Ne pas modifier à la main. Un morceau = 32 × 32 cases, rang par rang ; une case : « # » rien, sinon\n" +
  "-- 1 + voisines atteignables (est 1, sud 2, sud-est 4, sud-ouest 8) + 16 dans l'eau, plus 35 ; un signe de « _ » à « ~ » répète la case.\n" +
  "ns.RELIEF = {\n";
for (const c of Object.keys(relief)) {
  s += `  [${c}] = {\n`;
  for (const [t, v] of Object.entries(relief[c])) s += `    [${t}] = "${v}",\n`;
  s += "  },\n";
}
s += "}\n-- Passages que le relief ne montre pas (pont, rampe, porte) : case, case, coût\nns.RELIEF_LIENS = {\n";
for (const c of Object.keys(links)) s += `  [${c}] = "${links[c].map(l => l.join(",")).join(";")}",\n`;
s += "}\n";
fs.writeFileSync("FORGEVER/ReliefData.lua", s);

// (dernière version des lieux de quêtes : tools/completer_quetes.py, sans refaire le relief)
let o = 'local ADDON, ns = "FORGEVER", FORGEVER_NS -- (module Quêtes : la table partagée de FORGEVER, Data.lua)\n\n' + "-- Où se fait chaque objectif de quête, carte par carte. Source : QuestieDB Forever (GPL-3.0), corrections comprises ;\n" +
  "-- lieux regroupés par tools/relief/gen.js. Ne pas modifier à la main.\n" +
  "-- Une ligne par quête : numéro, puis ses objectifs : sorte (m monstre, o objet du décor, i objet à rapporter, e lieu à découvrir,\n" +
  "-- x étape particulière) et rang dans sa sorte, puis chaque lieu en cinq signes : x, y (0 à 4095), rayon par 5 m.\n" +
  "ns.QUEST_SPOTS = {\n";
for (const m of Object.keys(lines).sort((a, b) => a - b)) {
  o += `  [${m}] = [[\n`;
  for (const q of Object.keys(lines[m]).sort((a, b) => a - b)) o += q + " " + lines[m][q].join(" ") + "\n";
  o += "]],\n";
}
o += "}\n-- En donjon : les monstres de chaque objectif (la fenêtre du donjon les range dans l'ordre des boss)\nns.QUEST_BOSSES = {\n";
for (const q of Object.keys(bosses).sort((a, b) => a - b)) o += `  [${q}] = "${bosses[q].join(" ")}",\n`;
o += "}\n";
fs.writeFileSync("FORGEVER_Quetes/ObjectifsData.lua", o);
console.log(report.join("\n"));
console.log(`${objectives.length} objectifs, ${nPlaces} lieux ; ReliefData ${Math.round(s.length / 1024)} Ko, ObjectifsData ${Math.round(o.length / 1024)} Ko`);
