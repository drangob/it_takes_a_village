// Minimal service worker for PWA installability
// Uses network-first strategy - appropriate for LiveView apps

const CACHE_NAME = 'village-v1';

self.addEventListener('install', (event) => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(clients.claim());
});

self.addEventListener('fetch', (event) => {
  // Network-first: try network, don't fall back to cache
  // LiveView apps need live connections, so caching is minimal
  event.respondWith(fetch(event.request));
});
