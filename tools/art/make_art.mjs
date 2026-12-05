// Textures de la fenêtre principale, dessinées par calcul (aucune image extérieure).
// Usage, depuis la racine du dépôt : node tools/art/make_art.mjs
// Sortie : WowForeverOptimizer/Media/*.tga (TGA 32 bits non compressé, origine en bas à gauche, tailles en puissances de 2).
import { writeFileSync, mkdirSync } from "node:fs";
import { join } from "node:path";

const OUT = join("WowForeverOptimizer", "Media");
mkdirSync(OUT, { recursive: true });

function image(w, h) {
  return { w, h, px: new Float32Array(w * h * 4) };
}
function put(img, x, y, r, g, b, a) {
  if (x < 0 || y < 0 || x >= img.w || y >= img.h || a <= 0) return;
  const i = (y * img.w + x) * 4;
  const ia = img.px[i + 3];
  const oa = a + ia * (1 - a);
  if (oa <= 0) return;
  img.px[i] = (r * a + img.px[i] * ia * (1 - a)) / oa;
  img.px[i + 1] = (g * a + img.px[i + 1] * ia * (1 - a)) / oa;
  img.px[i + 2] = (b * a + img.px[i + 2] * ia * (1 - a)) / oa;
  img.px[i + 3] = oa;
}
function save(name, img) {
  const { w, h, px } = img;
  const buf = Buffer.alloc(18 + w * h * 4);
  buf[2] = 2; // couleurs vraies, non compressé
  buf.writeUInt16LE(w, 12);
  buf.writeUInt16LE(h, 14);
  buf[16] = 32;
  buf[17] = 0x08; // 8 bits d'alpha, origine en bas à gauche
  for (let y = 0; y < h; y++) {
    const row = h - 1 - y; // lignes écrites de bas en haut
    for (let x = 0; x < w; x++) {
      const i = (y * w + x) * 4;
      const o = 18 + (row * w + x) * 4;
      const c = (v) => Math.max(0, Math.min(255, Math.round(v * 255)));
      buf[o] = c(px[i + 2]);
      buf[o + 1] = c(px[i + 1]);
      buf[o + 2] = c(px[i]);
      buf[o + 3] = c(px[i + 3]);
    }
  }
  writeFileSync(join(OUT, name + ".tga"), buf);
  console.log(name + ".tga", w + "×" + h);
}
const smooth = (e0, e1, x) => {
  const t = Math.max(0, Math.min(1, (x - e0) / (e1 - e0)));
  return t * t * (3 - 2 * t);
};
// Générateur pseudo-aléatoire fixe : les étoiles restent les mêmes d'une génération à l'autre
let seed = 20261206;
const rand = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) / 4294967296);

// Disque plein lissé (coins arrondis, interrupteurs, pastilles, masque du médaillon)
{
  const img = image(64, 64);
  for (let y = 0; y < 64; y++)
    for (let x = 0; x < 64; x++) {
      const d = Math.hypot(x + 0.5 - 32, y + 0.5 - 32);
      put(img, x, y, 1, 1, 1, 1 - smooth(31, 32, d));
    }
  save("circle", img);
}

// Dégradé : opaque à gauche, transparent à droite (tourné par coordonnées de texture pour les autres sens)
{
  const img = image(256, 8);
  for (let y = 0; y < 8; y++) for (let x = 0; x < 256; x++) put(img, x, y, 1, 1, 1, 1 - smooth(0, 1, x / 255));
  save("fade", img);
}

// Ombre portée douce (découpée en 9 parties : coins de 32 px)
{
  const img = image(128, 128);
  for (let y = 0; y < 128; y++)
    for (let x = 0; x < 128; x++) {
      const dx = Math.max(32 - (x + 0.5), 0, x + 0.5 - 96);
      const dy = Math.max(32 - (y + 0.5), 0, y + 0.5 - 96);
      const d = Math.hypot(dx, dy) / 32;
      put(img, x, y, 0, 0, 0, 0.6 * Math.pow(Math.max(0, 1 - d), 2.2));
    }
  save("shadow", img);
}

// Halo radial (derrière le médaillon et le personnage)
{
  const img = image(128, 128);
  for (let y = 0; y < 128; y++)
    for (let x = 0; x < 128; x++) {
      const d = Math.hypot(x + 0.5 - 64, y + 0.5 - 64) / 64;
      put(img, x, y, 1, 1, 1, Math.pow(Math.max(0, 1 - d), 2));
    }
  save("glow", img);
}

// Ciel étoilé avec constellations (bannière) : blanc, teinté par le thème
{
  const W = 1024, H = 128;
  const img = image(W, H);
  const star = (cx, cy, r, a) => {
    const R = Math.ceil(r * 3);
    for (let y = Math.floor(cy - R); y <= cy + R; y++)
      for (let x = Math.floor(cx - R); x <= cx + R; x++) {
        const d = Math.hypot(x + 0.5 - cx, y + 0.5 - cy);
        const core = 1 - smooth(r * 0.6, r, d);
        const halo = 0.35 * Math.exp(-(d * d) / (2 * (r * 1.6) ** 2));
        put(img, (x + W) % W, y, 1, 1, 1, a * Math.max(core, halo));
      }
  };
  for (let i = 0; i < 520; i++) {
    const big = rand() < 0.06;
    star(rand() * W, rand() * H, big ? 1.1 + rand() * 0.6 : 0.45 + rand() * 0.35, big ? 0.85 : 0.25 + rand() * 0.5);
  }
  // Constellations : quelques étoiles reliées par des traits fins
  const line = (x0, y0, x1, y1, a) => {
    const n = Math.ceil(Math.hypot(x1 - x0, y1 - y0) * 2);
    for (let k = 0; k <= n; k++) {
      const t = k / n, x = x0 + (x1 - x0) * t, y = y0 + (y1 - y0) * t;
      const ix = Math.floor(x), iy = Math.floor(y);
      for (let oy = -1; oy <= 1; oy++)
        for (let ox = -1; ox <= 1; ox++) {
          const d = Math.hypot(ix + ox + 0.5 - x, iy + oy + 0.5 - y);
          put(img, ix + ox, iy + oy, 1, 1, 1, (a / 2) * (1 - smooth(0.35, 1.1, d)));
        }
    }
  };
  const groups = [
    [[640, 30], [700, 52], [760, 40], [812, 70], [870, 58]],
    [[905, 20], [950, 44], [990, 30]],
    [[520, 88], [575, 70], [610, 98]],
  ];
  for (const g of groups) {
    for (let k = 0; k + 1 < g.length; k++) line(g[k][0], g[k][1], g[k + 1][0], g[k + 1][1], 0.32);
    for (const [x, y] of g) star(x, y, 1.5, 0.95);
  }
  save("stars", img);
}

// Médaillon doré du logo : anneau métallique, liseré sombre, fond intérieur
{
  const img = image(128, 128);
  for (let y = 0; y < 128; y++)
    for (let x = 0; x < 128; x++) {
      const px = x + 0.5 - 64, py = y + 0.5 - 64;
      const d = Math.hypot(px, py);
      // fond intérieur
      const inner = 1 - smooth(49, 50.5, d);
      if (inner > 0) {
        const k = 0.5 + 0.5 * (-py / 50);
        put(img, x, y, 0.07 + 0.05 * k, 0.065 + 0.045 * k, 0.06 + 0.03 * k, inner);
      }
      // anneau : clair en haut, plus sombre en bas, reflet sur le bord intérieur
      const ring = smooth(49.5, 51, d) * (1 - smooth(61.5, 63, d));
      if (ring > 0) {
        const light = 0.55 + 0.45 * (-py / 63);
        const bevel = 1 - Math.abs((d - 56.25) / 6.75);
        const v = Math.max(0.25, Math.min(1, light * (0.75 + 0.45 * bevel)));
        put(img, x, y, 1.0 * v, 0.80 * v, 0.42 * v, ring);
      }
      // liseré sombre entre l'anneau et le fond
      const edge = Math.exp(-((d - 50) ** 2) / 0.8) * 0.8;
      put(img, x, y, 0.02, 0.015, 0.01, edge);
    }
  save("medallion", img);
}
