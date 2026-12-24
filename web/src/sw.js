// Keeps the app working without a connection. VERSION is filled in by build.mjs.
// The old address, /HalalLens/, shares this storage and used names starting with "halalhai-". These start with "hh-" so neither clears the other's.
const SHELL = `hh-shell-${VERSION}`;
const READER = "hh-reader-1"; // The label reader is large and rarely changes, so it is kept between versions.
const FILES = ["./", "app.js", "app.css", "manifest.webmanifest", "vendor/zxing_reader.wasm", "icons/icon-192.png"];

self.addEventListener("install", (event) => {
  event.waitUntil(caches.open(SHELL).then((c) => c.addAll(FILES.map((f) => new Request(f, { cache: "reload" })))).then(() => self.skipWaiting()));
});
self.addEventListener("activate", (event) => {
  event.waitUntil(caches.keys().then((keys) => Promise.all(keys.filter((k) => k.startsWith("hh-") && k !== SHELL && k !== READER).map((k) => caches.delete(k)))).then(() => self.clients.claim()));
});
self.addEventListener("fetch", (event) => {
  const url = new URL(event.request.url);
  if (event.request.method !== "GET" || !url.href.startsWith(self.registration.scope)) return;
  const isReader = url.pathname.includes("/ocr/");
  event.respondWith((async () => {
    const cache = await caches.open(isReader ? READER : SHELL);
    const saved = await cache.match(event.request, { ignoreSearch: true });
    if (saved) return saved;
    const response = await fetch(event.request);
    if (isReader && response.ok) await cache.put(event.request, response.clone());
    return response;
  })());
});
