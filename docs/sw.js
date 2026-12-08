// Le site est fermé : ce service worker remplace l'ancien sur les téléphones et navigateurs où le site était
// installé. Il vide le cache hors ligne, se désinscrit et recharge les pages ouvertes, qui affichent alors l'avis
// de fermeture au lieu de l'ancienne version gardée en cache.
self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (e) => {
  e.waitUntil((async () => {
    const keys = await caches.keys();
    await Promise.all(keys.map((k) => caches.delete(k)));
    await self.registration.unregister();
    const pages = await self.clients.matchAll({ type: "window" });
    pages.forEach((c) => c.navigate(c.url));
  })());
});
