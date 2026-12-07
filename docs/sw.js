// Hors ligne : l'interface est gardée en cache ; les données (Supabase, images Blizzard) passent toujours par le réseau.
const CACHE = "wowforever-v32";
const SHELL = ["./", "index.html", "guilde.html", "style.css", "app.js", "guild.js", "dungeons.js", "more.js", "profiles.json", "manifest.webmanifest", "icon-192.png", "icon-512.png"];
self.addEventListener("install", (e) => { e.waitUntil(caches.open(CACHE).then((c) => c.addAll(SHELL)).then(() => self.skipWaiting())); });
self.addEventListener("activate", (e) => {
  e.waitUntil(caches.keys().then((ks) => Promise.all(ks.filter((k) => k !== CACHE && !k.startsWith("wowforever-data")).map((k) => caches.delete(k)))).then(() => self.clients.claim()));
});
self.addEventListener("fetch", (e) => {
  const u = new URL(e.request.url);
  if (e.request.method !== "GET" || u.origin !== location.origin) return;
  // Réseau d'abord (mises à jour immédiates), cache si hors ligne
  e.respondWith(fetch(e.request).then((r) => {
    // Seules les réponses valides vont en cache (jamais une page d'erreur)
    if (r.ok) { const copy = r.clone(); caches.open(CACHE).then((c) => c.put(e.request, copy)); }
    return r;
  }).catch(() => caches.match(e.request, { ignoreSearch: true })));
});
