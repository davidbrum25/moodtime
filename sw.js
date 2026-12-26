const CACHE_PREFIX = 'moodtime-shell-';
const CACHE_NAME = 'moodtime-shell-dev';
const HASHED_ASSET_RE = /^assets\/[^/]+\.[A-Za-z0-9_-]{8,}\.(?:js|css)$/;

const SHELL_PATHS = [
  './',
  './index.html',
  './styles.css',
  './js/app.js',
  './js/stages.js',
  './js/location.js',
  './js/weather-api.js',
  './manifest.webmanifest',
  './assets/branding/brusan_logo_blanco.svg',
  './assets/branding/moodtime_isotipo.svg',
  './assets/branding/moodtime_favicon.svg',
  './assets/icons/icon-192.png',
  './assets/icons/icon-512.png',
  './assets/icons/icon-maskable-192.png',
  './assets/icons/icon-maskable-512.png',
  './assets/textures/paper-tooth.png',
];

function getShellUrls() {
  return SHELL_PATHS.map((path) => new URL(path, self.registration.scope).href);
}

function isHashedAsset(requestUrl) {
  const url = new URL(requestUrl);
  const scopeUrl = new URL(self.registration.scope);
  if (url.origin !== scopeUrl.origin || !url.pathname.startsWith(scopeUrl.pathname)) {
    return false;
  }
  const relPath = url.pathname.slice(scopeUrl.pathname.length);
  return HASHED_ASSET_RE.test(relPath);
}

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then((cache) => cache.addAll(getShellUrls()))
      .then(() => self.skipWaiting()),
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(
        keys
          .filter((key) => key.startsWith(CACHE_PREFIX) && key !== CACHE_NAME)
          .map((key) => caches.delete(key)),
      ))
      .then(() => self.clients.claim()),
  );
});

async function handleNavigation(request, event) {
  const indexUrl = new URL('./index.html', self.registration.scope).href;
  const rootUrl = new URL('./', self.registration.scope).href;
  const cache = await caches.open(CACHE_NAME);

  const cachedFallback =
    (await cache.match(request, { ignoreSearch: true }))
    || (await cache.match(indexUrl))
    || (await cache.match(rootUrl));

  const networkPromise = fetch(request).then(async (response) => {
    if (response && response.ok) {
      await cache.put(indexUrl, response.clone());
    }
    return response;
  });

  if (cachedFallback) {
    event.waitUntil(networkPromise.catch(() => null));
    return cachedFallback;
  }

  try {
    return await networkPromise;
  } catch {
    return Response.error();
  }
}

async function handleStaticAsset(request, event) {
  const cache = await caches.open(CACHE_NAME);
  const cached = await cache.match(request);

  if (cached && isHashedAsset(request.url)) {
    return cached;
  }

  const networkPromise = fetch(request).then((response) => {
    if (response && response.ok && response.type === 'basic') {
      cache.put(request, response.clone());
    }
    return response;
  });

  if (cached) {
    event.waitUntil(networkPromise.catch(() => {}));
    return cached;
  }

  return networkPromise;
}

self.addEventListener('fetch', (event) => {
  if (event.request.method !== 'GET') return;

  const url = new URL(event.request.url);
  const scopeUrl = new URL(self.registration.scope);

  // Do not intercept cross-origin APIs/fonts or routes outside Moodtime scope
  if (url.origin !== scopeUrl.origin || !url.pathname.startsWith(scopeUrl.pathname)) {
    return;
  }

  if (event.request.mode === 'navigate') {
    event.respondWith(handleNavigation(event.request, event));
    return;
  }

  event.respondWith(handleStaticAsset(event.request, event));
});
