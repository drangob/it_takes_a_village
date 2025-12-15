// Minimal service worker for PWA installability
// Uses network-first strategy - appropriate for LiveView apps

self.addEventListener('install', (event) => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(clients.claim());
});

self.addEventListener('fetch', (event) => {
  // Only handle same-origin GET requests, let everything else pass through
  if (event.request.method !== 'GET') return;
  if (!event.request.url.startsWith(self.location.origin)) return;

  // Network-first: just fetch from network
  // LiveView apps need live connections, caching would break things
  event.respondWith(fetch(event.request));
});
