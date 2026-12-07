import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '..');
const HEADERS_PATH = path.join(REPO_ROOT, '_headers');

import {
  STAGES,
  STAGES_ORDER,
  resolveStage,
  parseMinutes,
  convertTemp,
  formatTemp,
  formatVisibility,
  formatUvLevel,
  describeWmoCode,
  renderStageAtmosphere,
  renderStageEmblem,
} from '../js/stages.js';

import {
  cleanPlaceName,
  extractReverseCity,
  findCurrentHourIndex,
} from '../js/weather-api.js';

import {
  WEATHER_CACHE_FRESH_MS,
  buildLocationCacheKey,
  isNearLocation,
  loadCachedWeather,
  saveCachedWeather,
} from '../js/location.js';

test('parseMinutes extracts wall-clock minutes without TZ shift', () => {
  assert.equal(parseMinutes('2026-11-23T06:15'), 375);
  assert.equal(parseMinutes('2026-11-23T23:45'), 1425);
  assert.equal(parseMinutes('invalid'), null);
});

test('resolveStage covers all 10 weather conditions accurately', () => {
  const solar = {
    sunriseIso: '2026-11-23T05:45',
    sunsetIso: '2026-11-23T19:45',
  };

  // 07 Tormenta eléctrica
  assert.equal(
    resolveStage({ weatherCode: 95, isDay: 1, localTimeIso: '2026-11-23T14:00', ...solar }),
    'tormenta',
  );
  // 08 Nevada intensa
  assert.equal(
    resolveStage({ weatherCode: 73, isDay: 1, localTimeIso: '2026-11-23T14:00', ...solar }),
    'nieve',
  );
  // 06 Lluvia constante
  assert.equal(
    resolveStage({ weatherCode: 61, isDay: 0, localTimeIso: '2026-11-23T22:00', ...solar }),
    'lluvia',
  );
  // 05 Niebla densa
  assert.equal(
    resolveStage({ weatherCode: 45, isDay: 1, localTimeIso: '2026-11-23T09:00', ...solar }),
    'niebla',
  );
  // 09 Viento fuerte
  assert.equal(
    resolveStage({ weatherCode: 1, isDay: 1, localTimeIso: '2026-11-23T15:00', windSpeed: 42, ...solar }),
    'viento',
  );
  // 04 Cielo cubierto
  assert.equal(
    resolveStage({ weatherCode: 3, isDay: 1, localTimeIso: '2026-11-23T13:00', ...solar }),
    'cubierto',
  );
  // 01 Amanecer sereno (post-sunrise & pre-sunrise)
  assert.equal(
    resolveStage({ weatherCode: 1, isDay: 1, localTimeIso: '2026-11-23T06:30', ...solar }),
    'amanecer',
  );
  assert.equal(
    resolveStage({ weatherCode: 0, isDay: 0, localTimeIso: '2026-11-23T05:15', ...solar }),
    'amanecer',
  );
  // 02 Día despejado
  assert.equal(
    resolveStage({ weatherCode: 0, isDay: 1, localTimeIso: '2026-11-23T14:00', ...solar }),
    'despejado',
  );
  assert.equal(
    resolveStage({ weatherCode: 1, isDay: 1, localTimeIso: '2026-11-23T18:00', ...solar }),
    'despejado',
  );
  // 03 Nubes dispersas
  assert.equal(
    resolveStage({ weatherCode: 2, isDay: 1, localTimeIso: '2026-11-23T12:00', ...solar }),
    'parcial',
  );
  // 10 Noche despejada
  assert.equal(
    resolveStage({ weatherCode: 0, isDay: 0, localTimeIso: '2026-11-23T23:00', ...solar }),
    'noche',
  );
});

test('all 10 stage titles are weather-descriptive without color names', () => {
  assert.equal(STAGES_ORDER.length, 10);
  const forbiddenColorWords = /(grafito|cobalto|silíceo|siliceo|mineral|arena|dorado|humo)/i;
  for (const id of STAGES_ORDER) {
    const stage = STAGES[id];
    const fullTitle = `${stage.titleLine1} ${stage.titleLine2} ${stage.shortLabel}`;
    assert.ok(!forbiddenColorWords.test(fullTitle), `Stage ${id} title should not contain color words: ${fullTitle}`);
  }
});

test('cleanPlaceName strips invisible Unicode LRM/RLM characters', () => {
  assert.equal(cleanPlaceName('Gualeguaychú\u200e'), 'Gualeguaychú');
  assert.equal(cleanPlaceName(' \u200fBuenos Aires '), 'Buenos Aires');
});

test('extractReverseCity prefers locality over Departamento administrative name', () => {
  const bdc = {
    locality: 'Gualeguaychú\u200e',
    city: 'Departamento Gualeguaychú',
    principalSubdivision: 'Entre Ríos',
    countryName: 'Argentina',
    countryCode: 'AR',
  };
  const result = extractReverseCity(bdc, -33.0094, -58.5172);
  assert.equal(result.name, 'Gualeguaychú');
  assert.equal(result.region, 'Entre Ríos');
  assert.equal(result.countryCode, 'AR');
});

test('findCurrentHourIndex aligns to remote city wall-clock hour string', () => {
  const hourlyTimes = [
    '2026-11-24T09:00',
    '2026-11-24T10:00',
    '2026-11-24T11:00',
    '2026-11-24T12:00',
  ];
  assert.equal(findCurrentHourIndex(hourlyTimes, '2026-11-24T11:15'), 2);
  assert.equal(findCurrentHourIndex(hourlyTimes, '2026-11-24T15:00'), 0);
});

test('temperature, visibility, UV, and WMO formatting', () => {
  assert.equal(convertTemp(20, 'C'), 20);
  assert.equal(convertTemp(20, 'F'), 68);
  assert.equal(formatTemp(14.4, 'C'), '14°C');
  assert.equal(formatTemp(14.4, 'F'), '58°F');
  assert.deepEqual(formatVisibility(24000), { label: 'Alta', detail: '24 km' });
  assert.deepEqual(formatVisibility(2500), { label: 'Baja', detail: '2.5 km' });
  assert.deepEqual(formatUvLevel(6.4), { value: '6', label: 'Alto' });
  assert.equal(describeWmoCode(95, 1), 'Tormenta eléctrica');
});

test('all 10 stages render full-container atmosphere and collision-free prev/curr SVG IDs', () => {
  for (const id of STAGES_ORDER) {
    const atmoCurr = renderStageAtmosphere(id, 'curr');
    const atmoPrev = renderStageAtmosphere(id, 'prev');
    const embCurr = renderStageEmblem(id, 'curr');
    const embPrev = renderStageEmblem(id, 'prev');

    assert.match(atmoCurr, /class="atmo-canvas/);
    assert.match(embCurr, /class="emblem-svg/);

    const currIds = [...atmoCurr.matchAll(/id="([^"]+)"/g), ...embCurr.matchAll(/id="([^"]+)"/g)].map((m) => m[1]);
    const prevIds = [...atmoPrev.matchAll(/id="([^"]+)"/g), ...embPrev.matchAll(/id="([^"]+)"/g)].map((m) => m[1]);
    for (const cid of currIds) {
      assert.ok(!prevIds.includes(cid), `Duplicate SVG def id ${cid} between prev and curr for stage ${id}`);
    }
  }
});

function readPngDimensions(filePath) {
  const buf = fs.readFileSync(filePath);
  const pngSig = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  assert.ok(buf.subarray(0, 8).equals(pngSig), `Invalid PNG signature: ${filePath}`);
  assert.equal(buf.toString('ascii', 12, 16), 'IHDR', `Missing IHDR chunk: ${filePath}`);
  return {
    width: buf.readUInt32BE(16),
    height: buf.readUInt32BE(20),
  };
}

test('PWA manifest, icons, service worker, and headers satisfy Android Chrome installability', () => {
  const manifest = JSON.parse(fs.readFileSync(path.join(REPO_ROOT, 'manifest.webmanifest'), 'utf8'));

  assert.equal(manifest.id, './', 'standalone manifest must declare relative id "./"');
  assert.ok(manifest.name && manifest.short_name, 'manifest needs name and short_name');
  assert.equal(manifest.start_url, './', 'standalone manifest needs relative start_url "./"');
  assert.equal(manifest.scope, './', 'standalone manifest needs relative scope "./"');
  assert.equal(manifest.display, 'standalone', 'display must be standalone');
  assert.equal(manifest.prefer_related_applications, false, 'prefer_related_applications must be false');
  assert.ok(Array.isArray(manifest.icons) && manifest.icons.length >= 4, 'must declare 4 icons');

  const purposes = manifest.icons.map((icon) => icon.purpose);
  assert.ok(!purposes.some((p) => p && p.includes(' ')), 'must not combine any and maskable in one icon');

  for (const reqPurpose of ['any', 'maskable']) {
    for (const reqSize of [192, 512]) {
      const sizeStr = `${reqSize}x${reqSize}`;
      const entry = manifest.icons.find((i) => i.purpose === reqPurpose && i.sizes === sizeStr);
      assert.ok(entry, `missing ${reqPurpose} ${sizeStr} icon`);
      assert.equal(entry.type, 'image/png');
      assert.ok(entry.src.startsWith('./assets/icons/'), `icon ${entry.src} should use relative ./assets/icons/ path`);
      const absPath = path.join(REPO_ROOT, entry.src.replace(/^\.\//, ''));
      assert.ok(fs.existsSync(absPath), `icon missing on disk: ${absPath}`);
      const dims = readPngDimensions(absPath);
      assert.deepEqual(dims, { width: reqSize, height: reqSize }, `icon dimensions mismatch: ${absPath}`);
    }
  }

  const sw = fs.readFileSync(path.join(REPO_ROOT, 'sw.js'), 'utf8');
  assert.match(sw, /addEventListener\(\s*['"]fetch['"]/, 'sw.js must register a fetch listener for WebAPK');
  assert.match(sw, /paper-tooth\.png/, 'sw.js must precache paper-tooth.png');
  assert.match(sw, /moodtime-shell-v6/, 'sw.js must be bumped to moodtime-shell-v6');

  const texPath = path.join(REPO_ROOT, 'assets/textures/paper-tooth.png');
  assert.ok(fs.existsSync(texPath), 'paper-tooth.png missing on disk');
  assert.deepEqual(readPngDimensions(texPath), { width: 256, height: 256 }, 'paper-tooth.png must be 256x256');

  const headers = fs.readFileSync(HEADERS_PATH, 'utf8');
  assert.match(headers, /\/manifest\.webmanifest[\s\S]*application\/manifest\+json/);
  assert.match(headers, /\/sw\.js[\s\S]*no-cache/);
  assert.match(headers, /Permissions-Policy:[\s\S]*geolocation=\(self\)/);
  assert.match(headers, /X-Robots-Tag:\s*noindex,\s*nofollow/);
});

test('location cache key, proximity tolerance, and weather snapshot TTL work accurately', () => {
  assert.equal(buildLocationCacheKey({ lat: -33.00777, lon: -58.51836 }), '-33.01|-58.52');
  assert.equal(buildLocationCacheKey({ lat: null, lon: -58.5 }), null);
  assert.equal(buildLocationCacheKey(null), null);

  const gchu = { lat: -33.00777, lon: -58.51836 };
  const nearbyGchu = { lat: -33.014, lon: -58.512 };
  const bsAs = { lat: -34.61315, lon: -58.37723 };
  assert.equal(isNearLocation(gchu, nearbyGchu), true);
  assert.equal(isNearLocation(gchu, bsAs), false);
  assert.equal(isNearLocation(gchu, { lat: null, lon: null }), false);

  const originalStorage = globalThis.localStorage;
  const store = new Map();
  globalThis.localStorage = {
    getItem: (k) => (store.has(k) ? store.get(k) : null),
    setItem: (k, v) => { store.set(k, String(v)); },
    removeItem: (k) => { store.delete(k); },
  };

  try {
    const sampleWeather = {
      current: { weatherCode: 0, isDay: 1, temp: 22 },
      daily: [{ tempMin: 14, tempMax: 25 }],
      hourly: [{ temp: 22 }],
      meta: { timezone: 'America/Argentina/Cordoba' },
    };
    const savedAt = 1_700_000_000_000;
    assert.equal(saveCachedWeather(gchu, sampleWeather, savedAt), true);

    assert.deepEqual(
      loadCachedWeather(nearbyGchu, { maxAgeMs: WEATHER_CACHE_FRESH_MS, nowMs: savedAt + 10_000 }),
      sampleWeather,
    );
    assert.equal(
      loadCachedWeather(gchu, { maxAgeMs: WEATHER_CACHE_FRESH_MS, nowMs: savedAt + WEATHER_CACHE_FRESH_MS + 1 }),
      null,
    );
    assert.deepEqual(
      loadCachedWeather(gchu, { maxAgeMs: Infinity, nowMs: savedAt + 86_400_000 }),
      sampleWeather,
    );
    assert.equal(
      loadCachedWeather(bsAs, { maxAgeMs: WEATHER_CACHE_FRESH_MS, nowMs: savedAt + 10_000 }),
      null,
    );
  } finally {
    if (originalStorage === undefined) {
      delete globalThis.localStorage;
    } else {
      globalThis.localStorage = originalStorage;
    }
  }
});

test('HTML uses neutral loading splash, preconnect hint, and CSS hides stage switcher on mobile', () => {
  const html = fs.readFileSync(path.join(REPO_ROOT, 'index.html'), 'utf8');
  assert.match(html, /id="mood-poster"[\s\S]*data-stage="loading"[\s\S]*data-loading="true"/, 'poster must boot in loading state');
  assert.doesNotMatch(html, /AMANECER<\/span>/, 'HTML must not hardcode fake AMANECER default');
  assert.doesNotMatch(html, /SERENO<\/span>/, 'HTML must not hardcode fake SERENO default');
  assert.match(html, /<progress[\s\S]*class="loading-spinner"/, 'HTML must render accessible progress spinner');
  assert.match(html, /<link rel="preconnect" href="https:\/\/api\.open-meteo\.com" crossorigin>/, 'HTML must preconnect Open-Meteo');
  assert.match(html, /<link rel="canonical" href="https:\/\/brusan\.ar\/moodtime\/">/, 'HTML must declare canonical brusan.ar/moodtime/');
  assert.match(html, /<meta property="og:image" content="https:\/\/brusan\.ar\/assets\/og\/moodtime\.jpg">/, 'HTML must declare og:image');
  assert.match(html, /href="\.\/styles\.css"/, 'HTML must use relative ./styles.css');
  assert.match(html, /src="\.\/js\/app\.js"/, 'HTML must use relative ./js/app.js');
  assert.match(html, /id="moodtime-quote-text"/, 'HTML must keep daily quote block');

  const css = fs.readFileSync(path.join(REPO_ROOT, 'styles.css'), 'utf8');
  assert.match(css, /\.stages-switcher\s*\{\s*display:\s*none;/, 'CSS must hide stages switcher on mobile by default');
  assert.match(css, /@media\s*\(min-width:\s*960px\)\s*\{\s*\.stages-switcher\s*\{\s*display:\s*flex;/, 'CSS must restore stages switcher on desktop');
  assert.match(css, /progress\.loading-spinner:indeterminate/);
  assert.match(css, /forced-color-adjust:\s*none;/);
  assert.match(css, /@supports not \(background-clip:\s*border-area\)/);
});
