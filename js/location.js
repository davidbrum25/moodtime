/**
 * Moodtime — Location persistence, browser geolocation, and curated cities.
 */

const STORAGE_LOCATION_KEY = 'moodtime:location:v1';
const STORAGE_RECENTS_KEY = 'moodtime:recents:v1';
const STORAGE_UNIT_KEY = 'moodtime:unit:v1';
const STORAGE_WEATHER_CACHE_KEY = 'moodtime:weather-cache:v1';
export const WEATHER_CACHE_FRESH_MS = 45 * 60 * 1000; // 45 minutes

export const DEFAULT_CITY = {
  mode: 'fallback',
  name: 'Gualeguaychú',
  region: 'Entre Ríos',
  country: 'Argentina',
  countryCode: 'AR',
  lat: -33.00777,
  lon: -58.51836,
  timezone: 'America/Argentina/Cordoba',
};

export const QUICK_CITIES = [
  {
    name: 'Gualeguaychú',
    region: 'Entre Ríos',
    country: 'Argentina',
    countryCode: 'AR',
    lat: -33.00777,
    lon: -58.51836,
    timezone: 'America/Argentina/Cordoba',
  },
  {
    name: 'Buenos Aires',
    region: 'Ciudad Autónoma de Buenos Aires',
    country: 'Argentina',
    countryCode: 'AR',
    lat: -34.61315,
    lon: -58.37723,
    timezone: 'America/Argentina/Buenos_Aires',
  },
  {
    name: 'Córdoba',
    region: 'Córdoba',
    country: 'Argentina',
    countryCode: 'AR',
    lat: -31.4135,
    lon: -64.18105,
    timezone: 'America/Argentina/Cordoba',
  },
  {
    name: 'Rosario',
    region: 'Santa Fe',
    country: 'Argentina',
    countryCode: 'AR',
    lat: -32.94682,
    lon: -60.63932,
    timezone: 'America/Argentina/Cordoba',
  },
  {
    name: 'Mendoza',
    region: 'Mendoza',
    country: 'Argentina',
    countryCode: 'AR',
    lat: -32.89084,
    lon: -68.82717,
    timezone: 'America/Argentina/Mendoza',
  },
  {
    name: 'San Carlos de Bariloche',
    region: 'Río Negro',
    country: 'Argentina',
    countryCode: 'AR',
    lat: -41.14557,
    lon: -71.30822,
    timezone: 'America/Argentina/Salta',
  },
  {
    name: 'Montevideo',
    region: 'Montevideo',
    country: 'Uruguay',
    countryCode: 'UY',
    lat: -34.90328,
    lon: -56.18816,
    timezone: 'America/Montevideo',
  },
  {
    name: 'Madrid',
    region: 'Comunidad de Madrid',
    country: 'España',
    countryCode: 'ES',
    lat: 40.4165,
    lon: -3.70256,
    timezone: 'Europe/Madrid',
  },
  {
    name: 'Tokio',
    region: 'Tokio',
    country: 'Japón',
    countryCode: 'JP',
    lat: 35.6895,
    lon: 139.69171,
    timezone: 'Asia/Tokyo',
  },
];

export function loadSavedLocation() {
  try {
    const raw = localStorage.getItem(STORAGE_LOCATION_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw);
    if (!parsed || !Number.isFinite(parsed.lat) || !Number.isFinite(parsed.lon)) {
      return null;
    }
    return parsed;
  } catch {
    return null;
  }
}

export function saveLocation(loc) {
  try {
    localStorage.setItem(STORAGE_LOCATION_KEY, JSON.stringify(loc));
  } catch {
    // Storage may be unavailable in private contexts; ignore cleanly.
  }
}

export function loadRecents() {
  try {
    const raw = localStorage.getItem(STORAGE_RECENTS_KEY);
    if (!raw) return [];
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed.filter((c) => c?.name && Number.isFinite(c.lat)) : [];
  } catch {
    return [];
  }
}

export function addRecentCity(city) {
  if (!city?.name || !Number.isFinite(city.lat) || !Number.isFinite(city.lon)) return loadRecents();
  const key = (c) => `${c.name.toLowerCase()}|${Number(c.lat).toFixed(2)}|${Number(c.lon).toFixed(2)}`;
  const targetKey = key(city);
  const existing = loadRecents().filter((c) => key(c) !== targetKey);
  const next = [{
    name: city.name,
    region: city.region || '',
    country: city.country || '',
    countryCode: city.countryCode || '',
    lat: Number(city.lat),
    lon: Number(city.lon),
    timezone: city.timezone || '',
  }, ...existing].slice(0, 5);
  try {
    localStorage.setItem(STORAGE_RECENTS_KEY, JSON.stringify(next));
  } catch {
    // Ignore storage errors
  }
  return next;
}

export function loadUnit() {
  try {
    const saved = localStorage.getItem(STORAGE_UNIT_KEY);
    return saved === 'F' ? 'F' : 'C';
  } catch {
    return 'C';
  }
}

function toFiniteCoord(val) {
  if (val === null || val === undefined || val === '' || typeof val === 'boolean') return null;
  const num = Number(val);
  return Number.isFinite(num) ? num : null;
}

export function buildLocationCacheKey(loc) {
  if (!loc) return null;
  const lat = toFiniteCoord(loc.lat);
  const lon = toFiniteCoord(loc.lon);
  if (lat === null || lon === null) return null;
  return `${lat.toFixed(2)}|${lon.toFixed(2)}`;
}

export function isNearLocation(a, b, maxDeg = 0.02) {
  if (!a || !b) return false;
  const latA = toFiniteCoord(a.lat);
  const lonA = toFiniteCoord(a.lon);
  const latB = toFiniteCoord(b.lat);
  const lonB = toFiniteCoord(b.lon);
  if (latA === null || lonA === null || latB === null || lonB === null) return false;
  return Math.abs(latA - latB) <= maxDeg && Math.abs(lonA - lonB) <= maxDeg;
}

export function saveCachedWeather(loc, weather, nowMs = Date.now()) {
  const key = buildLocationCacheKey(loc);
  const lat = toFiniteCoord(loc?.lat);
  const lon = toFiniteCoord(loc?.lon);
  if (!key || lat === null || lon === null || !weather?.current || !Array.isArray(weather.daily) || !Array.isArray(weather.hourly)) {
    return false;
  }
  try {
    localStorage.setItem(
      STORAGE_WEATHER_CACHE_KEY,
      JSON.stringify({ key, lat, lon, savedAt: nowMs, weather }),
    );
    return true;
  } catch {
    return false;
  }
}

export function loadCachedWeather(loc, { maxAgeMs = WEATHER_CACHE_FRESH_MS, nowMs = Date.now() } = {}) {
  const targetKey = buildLocationCacheKey(loc);
  if (!targetKey) return null;
  try {
    const raw = localStorage.getItem(STORAGE_WEATHER_CACHE_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw);
    if (!parsed) return null;
    const samePlace = parsed.key === targetKey || isNearLocation({ lat: parsed.lat, lon: parsed.lon }, loc);
    if (!samePlace) return null;
    if (!parsed.weather?.current || !Array.isArray(parsed.weather.daily) || !Array.isArray(parsed.weather.hourly)) {
      return null;
    }
    if (!Number.isFinite(parsed.savedAt)) return null;
    const age = nowMs - parsed.savedAt;
    if (age < 0) return null;
    if (maxAgeMs !== Infinity && age > maxAgeMs) return null;
    return parsed.weather;
  } catch {
    return null;
  }
}

export function saveUnit(unit) {
  try {
    localStorage.setItem(STORAGE_UNIT_KEY, unit === 'F' ? 'F' : 'C');
  } catch {
    // Ignore storage errors
  }
}

export function formatLocationSubtitle(loc) {
  if (!loc) return '';
  const parts = [];
  if (loc.region && loc.region !== loc.name) parts.push(loc.region);
  if (loc.countryCode) parts.push(loc.countryCode);
  else if (loc.country) parts.push(loc.country);
  return parts.join(', ');
}

export async function queryGeoPermission() {
  try {
    if (!navigator.permissions?.query) return 'prompt';
    const result = await navigator.permissions.query({ name: 'geolocation' });
    return result.state;
  } catch {
    return 'prompt';
  }
}

/**
 * Request the user's browser coordinates with clean reason codes on failure.
 */
export function requestBrowserPosition({ timeout = 9000, maximumAge = 300000 } = {}) {
  return new Promise((resolve) => {
    if (!('geolocation' in navigator)) {
      resolve({ ok: false, reason: 'unsupported' });
      return;
    }

    navigator.geolocation.getCurrentPosition(
      (position) => {
        resolve({
          ok: true,
          lat: position.coords.latitude,
          lon: position.coords.longitude,
        });
      },
      (error) => {
        if (error.code === error.PERMISSION_DENIED) {
          resolve({ ok: false, reason: 'denied' });
        } else if (error.code === error.TIMEOUT) {
          resolve({ ok: false, reason: 'timeout' });
        } else {
          resolve({ ok: false, reason: 'unavailable' });
        }
      },
      {
        enableHighAccuracy: false,
        timeout,
        maximumAge,
      },
    );
  });
}
