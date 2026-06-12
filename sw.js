// 曹家小院 — Service Worker (离线缓存)
const CACHE_NAME = 'family-site-v1';
const CACHE_FILES = [
  '/',
  '/index.html',
  '/manifest.json'
];

// Install: cache the core files
self.addEventListener('install', event => {
  event.waitUntil(
    caches.open(CACHE_NAME).then(cache => {
      return cache.addAll(CACHE_FILES).catch(err => {
        console.log('SW install: some files not cached', err);
      });
    })
  );
  self.skipWaiting();
});

// Activate: clean old caches
self.addEventListener('activate', event => {
  event.waitUntil(
    caches.keys().then(keys => {
      return Promise.all(
        keys.filter(key => key !== CACHE_NAME).map(key => caches.delete(key))
      );
    })
  );
  self.clients.claim();
});

// Fetch: network-first for API, cache-first for static
self.addEventListener('fetch', event => {
  const url = new URL(event.request.url);

  // Skip Supabase API calls (let them go to network)
  if (url.hostname.includes('supabase.co')) {
    return; // Network only for API
  }

  // Cache-first for static files
  event.respondWith(
    caches.match(event.request).then(cached => {
      const fetchPromise = fetch(event.request).then(response => {
        if (response && response.status === 200) {
          const clone = response.clone();
          caches.open(CACHE_NAME).then(cache => cache.put(event.request, clone));
        }
        return response;
      }).catch(err => {
        // If network fails and we have cache, use it
        if (cached) return cached;
        throw err;
      });
      return cached || fetchPromise;
    })
  );
});
