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
  resolveDayStage,
  parseMinutes,
  convertTemp,
  formatTemp,
  formatVisibility,
  formatUvLevel,
  describeWmoCode,
  buildDayEditorialBrief,
  renderStageAtmosphere,
  renderStageEmblem,
} from '../js/stages.js';

import {
  buildWeatherUrl,
  cleanPlaceName,
  extractReverseCity,
  findCurrentHourIndex,
  normalizeWeatherPayload,
} from '../js/weather-api.js';

import {
  WEATHER_CACHE_FRESH_MS,
  buildLocationCacheKey,
  isNearLocation,
  loadCachedWeather,
  saveCachedWeather,
} from '../js/location.js';

import { build } from '../scripts/build.mjs';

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
  assert.doesNotMatch(sw, /NAV_TIMEOUT_MS/, 'sw.js must not stall cached navigations with NAV_TIMEOUT_MS');

  const texPath = path.join(REPO_ROOT, 'assets/textures/paper-tooth.png');
  assert.ok(fs.existsSync(texPath), 'paper-tooth.png missing on disk');
  assert.deepEqual(readPngDimensions(texPath), { width: 256, height: 256 }, 'paper-tooth.png must be 256x256');

  const headers = fs.readFileSync(HEADERS_PATH, 'utf8');
  assert.match(headers, /\/manifest\.webmanifest[\s\S]*application\/manifest\+json/);
  assert.match(headers, /\/sw\.js[\s\S]*no-cache,\s*must-revalidate/);
  assert.match(headers, /\/assets\/\*[\s\S]*Cache-Control:\s*public,\s*max-age=31536000,\s*immutable/);
  assert.match(headers, /\/index\.html[\s\S]*Cache-Control:\s*public,\s*max-age=0,\s*must-revalidate/);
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
  assert.doesNotMatch(html, /rel="preload"[^>]*paper-tooth\.png/, 'HTML must not preload paper-tooth.png');
  assert.match(html, /<link rel="stylesheet" href="https:\/\/fonts\.googleapis\.com\/css2\?[^"]*display=swap">/, 'HTML must load Google Fonts stylesheet with display=swap');
  assert.doesNotMatch(html, /\bonload=/i, 'HTML must not contain inline onload handlers under strict CSP');
  assert.match(html, /href="\.\/styles\.css"/, 'source HTML must reference relative ./styles.css');
  assert.match(html, /src="\.\/js\/app\.js"/, 'source HTML must reference relative ./js/app.js');
  assert.match(html, /id="moodtime-quote-text"/, 'HTML must keep daily quote block');

  const strippedHtml = html
    .replace(/<script\b[^>]*>[\s\S]*?<\/script>/gi, '')
    .replace(/<style\b[^>]*>[\s\S]*?<\/style>/gi, '')
    .replace(/<!--[\s\S]*?-->/g, '');
  const h1Count = (strippedHtml.match(/<h1(?=[\s>])/gi) || []).length;
  const mainCount = (strippedHtml.match(/<main(?=[\s>])/gi) || []).length;
  assert.equal(h1Count, 1, `HTML must contain exactly one <h1>, found ${h1Count}`);
  assert.equal(mainCount, 1, `HTML must contain exactly one <main>, found ${mainCount}`);

  const css = fs.readFileSync(path.join(REPO_ROOT, 'styles.css'), 'utf8');
  assert.match(css, /\.stages-switcher\s*\{\s*display:\s*none;/, 'CSS must hide stages switcher on mobile by default');
  assert.match(css, /@media\s*\(min-width:\s*960px\)\s*\{\s*\.stages-switcher\s*\{\s*display:\s*flex;/, 'CSS must restore stages switcher on desktop');
  assert.match(css, /progress\.loading-spinner:indeterminate/);
  assert.match(css, /forced-color-adjust:\s*none;/);
  assert.match(css, /@supports not \(background-clip:\s*border-area\)/);
});

test('resolveDayStage maps all daily forecast conditions without night or dawn drift', () => {
  assert.equal(resolveDayStage(null), 'cubierto');
  assert.equal(resolveDayStage({ weatherCode: 95, windMax: 12 }), 'tormenta');
  assert.equal(resolveDayStage({ weatherCode: 75, windMax: 15 }), 'nieve');
  assert.equal(resolveDayStage({ weatherCode: 63, windMax: 20 }), 'lluvia');
  assert.equal(resolveDayStage({ weatherCode: 45, windMax: 8 }), 'niebla');
  assert.equal(resolveDayStage({ weatherCode: 1, windMax: 42 }), 'viento');
  assert.equal(resolveDayStage({ weatherCode: 2, windMax: 28, windGustsMax: 68 }), 'viento');
  assert.equal(resolveDayStage({ weatherCode: 3, windMax: 15 }), 'cubierto');
  assert.equal(resolveDayStage({ weatherCode: 0, windMax: 10 }), 'despejado');
  assert.equal(resolveDayStage({ weatherCode: 1, windMax: 12 }), 'parcial');
  assert.equal(resolveDayStage({ weatherCode: 2, windMax: 12 }), 'parcial');

  for (const code of [0, 1, 2, 3, 45, 61, 71, 95]) {
    const resolved = resolveDayStage({ weatherCode: code, windMax: 10 });
    assert.notEqual(resolved, 'noche');
    assert.notEqual(resolved, 'amanecer');
  }
});

test('buildDayEditorialBrief formats natural Spanish summaries across days, units, and partial data', () => {
  const tomorrowRain = {
    fullDayLabel: 'Mañana',
    weatherCode: 63,
    tempMin: 14,
    tempMax: 21,
    precipProbMax: 80,
    precipSum: 8.4,
    windMax: 24,
    windDirection: 225,
  };
  assert.equal(
    buildDayEditorialBrief(tomorrowRain, 'C'),
    'Para mañana se espera lluvia moderada, con mínima de 14°C y máxima de 21°C. 80% de probabilidad de precipitaciones (8.4 mm) y viento SO hasta 24 km/h.',
  );

  const wednesdayClear = {
    fullDayLabel: 'Miércoles',
    weatherCode: 0,
    tempMin: 10,
    tempMax: 25,
    precipProbMax: 10,
    precipSum: 0,
    windMax: 15,
    windDirection: 45,
  };
  assert.equal(
    buildDayEditorialBrief(wednesdayClear, 'F'),
    'Para el miércoles se espera despejado, con mínima de 50°F y máxima de 77°F. Sin lluvias significativas previstas y viento NE hasta 15 km/h.',
  );

  const legacyDay = {
    dayLabel: 'Jue',
    weatherCode: 2,
    tempMin: 12,
    tempMax: 22,
    precipProbMax: 20,
  };
  const legacyText = buildDayEditorialBrief(legacyDay, 'C');
  assert.doesNotMatch(legacyText, /NaN|undefined/);
  assert.match(legacyText, /^Para el jue se espera parcialmente nublado, con mínima de 12°C y máxima de 22°C\./);
});

test('normalizeWeatherPayload builds 7-day hourly breakdowns, atmospheric aggregates, and keeps top-level hourly compatible', () => {
  const dates = [
    '2026-12-07',
    '2026-12-08',
    '2026-12-09',
    '2026-12-10',
    '2026-12-11',
    '2026-12-12',
    '2026-12-13',
  ];

  const hourlyTime = [];
  const temp = [];
  const apparent = [];
  const humidity = [];
  const precipProb = [];
  const hWeatherCode = [];
  const isDay = [];
  const cloudCover = [];
  const pressure = [];
  const visibility = [];
  const uvIndex = [];
  const windSpeed = [];
  const windGusts = [];
  const windDir = [];

  for (let d = 0; d < dates.length; d += 1) {
    for (let h = 0; h < 24; h += 1) {
      const hh = String(h).padStart(2, '0');
      hourlyTime.push(`${dates[d]}T${hh}:00`);
      temp.push(15 + d + (h % 8));
      apparent.push(14 + d + (h % 8));
      humidity.push(d === 2 ? 90 : 50 + d);
      precipProb.push(d === 1 ? 80 : 10);
      hWeatherCode.push(d === 2 ? 45 : d === 1 ? 61 : 0);
      isDay.push(h >= 6 && h <= 19 ? 1 : 0);
      cloudCover.push(d === 2 ? 100 : 20 + d * 5);
      pressure.push(1010 + d);
      // Day 2 (fog): vary visibility from 600m to 5400m -> should pick min 600m
      // Day 0 (clear): vary visibility between 18000m and 22000m -> mean 20000m
      visibility.push(d === 2 ? (h === 5 ? 600 : 5400) : (h % 2 === 0 ? 18000 : 22000));
      uvIndex.push(h === 13 ? 7 : 1);
      windSpeed.push(12 + d);
      windGusts.push(20 + d * 2);
      windDir.push(90);
    }
  }

  const raw = {
    timezone: 'America/Argentina/Cordoba',
    timezone_abbreviation: 'GMT-3',
    utc_offset_seconds: -10800,
    current: {
      time: '2026-12-07T14:15',
      temperature_2m: 23.4,
      apparent_temperature: 22.9,
      relative_humidity_2m: 48,
      is_day: 1,
      precipitation: 0,
      weather_code: 0,
      cloud_cover: 15,
      pressure_msl: 1012,
      wind_speed_10m: 14,
      wind_direction_10m: 135,
      wind_gusts_10m: 22,
    },
    hourly: {
      time: hourlyTime,
      temperature_2m: temp,
      apparent_temperature: apparent,
      relative_humidity_2m: humidity,
      precipitation_probability: precipProb,
      weather_code: hWeatherCode,
      is_day: isDay,
      cloud_cover: cloudCover,
      pressure_msl: pressure,
      visibility,
      uv_index: uvIndex,
      wind_speed_10m: windSpeed,
      wind_gusts_10m: windGusts,
      wind_direction_10m: windDir,
    },
    daily: {
      time: dates,
      weather_code: [0, 61, 45, 2, 3, 95, 1],
      temperature_2m_max: [26, 21, 19, 24, 22, 20, 27],
      temperature_2m_min: [14, 13, 12, 14, 13, 12, 15],
      apparent_temperature_max: [26, 20, 19, 24, 21, 19, 28],
      apparent_temperature_min: [13, 12, 11, 13, 12, 11, 14],
      sunrise: dates.map((d) => `${d}T05:38`),
      sunset: dates.map((d) => `${d}T19:52`),
      uv_index_max: [8, 4, 3, 7, 5, 4, 9],
      precipitation_probability_max: [10, 80, 30, 15, 25, 90, 5],
      precipitation_sum: [0, 9.2, 0.4, 0, 0.2, 18.5, 0],
      wind_speed_10m_max: [18, 25, 10, 16, 20, 34, 14],
      wind_gusts_10m_max: [28, 42, 18, 24, 31, 56, 22],
      wind_direction_10m_dominant: [90, 180, 45, 135, 270, 225, 0],
    },
  };

  const normalized = normalizeWeatherPayload(raw);

  assert.equal(normalized.daily.length, 7);
  assert.equal(normalized.hourly.length, 24);
  assert.equal(normalized.hourly[0].hourLabel, 'Ahora');
  assert.equal(normalized.hourly[0].isNow, true);
  assert.equal(normalized.hourly[0].timeIso, '2026-12-07T14:00');

  // Day labels & hourly slices
  assert.equal(normalized.daily[0].fullDayLabel, 'Hoy');
  assert.equal(normalized.daily[1].fullDayLabel, 'Mañana');
  assert.equal(normalized.daily[2].fullDayLabel, 'Miércoles');
  assert.equal(normalized.daily[0].hourly.length, 24);
  assert.equal(normalized.daily[0].hourly[14].isNow, true);
  assert.equal(normalized.daily[0].hourly[14].hourLabel, 'Ahora');
  assert.equal(normalized.daily[1].hourly.length, 24);
  assert.equal(normalized.daily[1].hourly[0].hourLabel, '00:00');
  assert.equal(normalized.daily[1].hourly[0].isNow, false);

  // Aggregates: fog uses minimum visibility, clear uses mean visibility
  assert.equal(normalized.daily[0].visibilityMeters, 20000);
  assert.equal(normalized.daily[2].visibilityMeters, 600);
  assert.equal(normalized.daily[2].humidityAvg, 90);
  assert.equal(normalized.daily[2].cloudCoverAvg, 100);
  assert.equal(normalized.daily[2].pressureAvg, 1012);
  assert.equal(normalized.daily[5].feelsLikeMax, 19);
  assert.equal(normalized.daily[5].feelsLikeMin, 11);
  assert.equal(normalized.daily[5].windGustsMax, 56);
  assert.equal(normalized.daily[5].windDirection, 225);
  assert.equal(normalized.daily[5].precipSum, 18.5);
});

test('HTML and CSS implement multi-day carousel track and below-card day navigation controls', () => {
  const html = fs.readFileSync(path.join(REPO_ROOT, 'index.html'), 'utf8');
  assert.match(html, /class="poster-carousel"[\s\S]*aria-roledescription="carousel"/);
  assert.match(html, /id="poster-track"/);
  assert.match(html, /<\/article>\s*<!-- Below-card Day Navigation Bar[\s\S]*id="poster-day-nav"/);
  assert.match(html, /id="day-prev-btn"/);
  assert.match(html, /id="day-next-btn"/);
  assert.match(html, /id="poster-day-markers"/);
  assert.match(html, /id="back-to-today-btn"/);
  assert.match(html, /id="daily-list"/);

  const css = fs.readFileSync(path.join(REPO_ROOT, 'styles.css'), 'utf8');
  assert.match(css, /\.poster-track\s*\{[\s\S]*scroll-snap-type:\s*x mandatory;[\s\S]*overscroll-behavior-x:\s*contain;/);
  assert.match(css, /\.poster-day-nav\s*\{/);
  assert.match(css, /\.poster-day-marker\[aria-current="true"\]::before/);
  assert.match(css, /\.daily-row\.is-selected\s*\{/);
});

test('esbuild produces content-hashed minified bundles, rewritten dist/index.html, and cache-first dist/sw.js', async () => {
  const result = await build();
  const distDir = result.distDir;

  assert.match(result.cssBundleRel, /^\.\/assets\/styles\.[A-Za-z0-9_-]{8,}\.css$/);
  assert.match(result.jsBundleRel, /^\.\/assets\/app\.[A-Za-z0-9_-]{8,}\.js$/);

  for (const requiredFile of [
    'index.html',
    'sw.js',
    '_headers',
    'manifest.webmanifest',
    '404.html',
    result.cssBundleRel.replace(/^\.\//, ''),
    result.jsBundleRel.replace(/^\.\//, ''),
    'assets/textures/paper-tooth.png',
    'assets/branding/moodtime_isotipo.svg',
  ]) {
    assert.ok(fs.existsSync(path.join(distDir, requiredFile)), `dist/${requiredFile} must exist`);
  }

  // Minified bundles must be smaller than unminified source files
  const srcJsBytes = ['app.js', 'stages.js', 'weather-api.js', 'location.js']
    .reduce((sum, name) => sum + fs.statSync(path.join(REPO_ROOT, 'js', name)).size, 0);
  const distJsBytes = fs.statSync(path.join(distDir, result.jsBundleRel.replace(/^\.\//, ''))).size;
  assert.ok(distJsBytes < srcJsBytes, `bundled JS (${distJsBytes}B) must be smaller than source JS (${srcJsBytes}B)`);

  const srcCssBytes = fs.statSync(path.join(REPO_ROOT, 'styles.css')).size;
  const distCssPath = path.join(distDir, result.cssBundleRel.replace(/^\.\//, ''));
  const distCssBytes = fs.statSync(distCssPath).size;
  assert.ok(distCssBytes < srcCssBytes, `bundled CSS (${distCssBytes}B) must be smaller than source CSS (${srcCssBytes}B)`);

  // CSS url() references must resolve relative to dist/assets/
  const distCss = fs.readFileSync(distCssPath, 'utf8');
  assert.match(distCss, /url\(\.\/textures\/paper-tooth\.png\)/, 'bundled CSS must rewrite paper-tooth.png URL relative to dist/assets/');
  assert.match(distCss, /url\(\.\/branding\/moodtime_isotipo\.svg\)/, 'bundled CSS must rewrite moodtime_isotipo.svg URL relative to dist/assets/');
  assert.doesNotMatch(distCss, /url\(["']?\.\/assets\//, 'bundled CSS must not leave double ./assets/ paths');

  // dist/index.html checks
  const distHtml = fs.readFileSync(path.join(distDir, 'index.html'), 'utf8');
  assert.ok(distHtml.includes(`href="${result.cssBundleRel}"`), 'dist/index.html must reference hashed CSS bundle');
  assert.ok(distHtml.includes(`src="${result.jsBundleRel}"`), 'dist/index.html must reference hashed JS bundle');
  assert.doesNotMatch(distHtml, /rel="preload"[^>]*paper-tooth\.png/, 'dist/index.html must not preload paper-tooth.png');
  assert.match(distHtml, /<link rel="stylesheet" href="https:\/\/fonts\.googleapis\.com\/css2\?[^"]*display=swap">/, 'dist/index.html must load Google Fonts stylesheet with display=swap');
  assert.doesNotMatch(distHtml, /\bonload=/i, 'dist/index.html must not contain inline onload handlers under strict CSP');

  // Source JS must stay clean of ?v= query strings and preserve updateViaCache: 'none'
  const appJs = fs.readFileSync(path.join(REPO_ROOT, 'js/app.js'), 'utf8');
  for (const mod of ['stages.js', 'weather-api.js', 'location.js']) {
    assert.match(appJs, new RegExp(`from '\\./${mod}'`), `js/app.js must import ./${mod} without query-string versioning`);
  }
  assert.match(appJs, /updateViaCache:\s*'none'/, 'registerServiceWorker must set updateViaCache: none');

  // dist/sw.js checks
  const distSw = fs.readFileSync(path.join(distDir, 'sw.js'), 'utf8');
  assert.ok(distSw.includes(`const CACHE_NAME = '${result.cacheName}';`), 'dist/sw.js must use build-hash CACHE_NAME');
  assert.ok(distSw.includes(`'${result.cssBundleRel}'`), 'dist/sw.js SHELL_PATHS must precache hashed CSS bundle');
  assert.ok(distSw.includes(`'${result.jsBundleRel}'`), 'dist/sw.js SHELL_PATHS must precache hashed JS bundle');
  assert.doesNotMatch(distSw, /NAV_TIMEOUT_MS/, 'dist/sw.js must not contain NAV_TIMEOUT_MS');
  assert.match(distSw, /if\s*\(cached\s*&&\s*isHashedAsset\(request\.url\)\)\s*\{\s*return cached;\s*\}/, 'dist/sw.js must serve hashed assets cache-first without background revalidation');
});

test('CSS defines dedicated mobile landscape poster layout with safe-area padding and split readout override', () => {
  const css = fs.readFileSync(path.join(REPO_ROOT, 'styles.css'), 'utf8');
  assert.match(
    css,
    /@media\s*\(orientation:\s*landscape\)\s*and\s*\(max-height:\s*540px\)\s*and\s*\(max-width:\s*1024px\)/,
    'CSS must define mobile landscape media query covering phones up to 1024px wide and 540px tall',
  );
  assert.match(
    css,
    /grid-template-areas:\s*"stage emblem readout";/,
    'CSS mobile landscape must arrange poster slide into 3-zone grid "stage emblem readout"',
  );
  assert.match(css, /safe-area-inset-left/, 'CSS mobile landscape must account for horizontal safe-area insets');
  assert.match(
    css,
    /\.poster-readout,\s*\.poster-slide\[data-layout="split"\]\s*\.poster-readout\s*\{[\s\S]*grid-area:\s*readout;/,
    'CSS mobile landscape must override split readout layout cleanly inside the 3-zone grid',
  );
});

test('CSS and JS pause adjacent slides at rest and auto-pause offscreen or hidden posters independently of manual motion toggle', () => {
  const css = fs.readFileSync(path.join(REPO_ROOT, 'styles.css'), 'utf8');
  const appJs = fs.readFileSync(path.join(REPO_ROOT, 'js/app.js'), 'utf8');

  assert.match(
    css,
    /\.mood-poster\[data-auto-paused="true"\]\s+\.emblem-svg[\s\S]*animation-play-state:\s*paused\s*!important;/,
    'CSS must pause poster animations when data-auto-paused="true"',
  );
  assert.match(
    css,
    /\.poster-track:not\(\[data-track-scrolling="true"\]\)\s+\.poster-slide\[data-slide-state="adjacent"\]\s+\.emblem-svg[\s\S]*animation-play-state:\s*paused\s*!important;/,
    'CSS must pause adjacent slide animations whenever poster-track is not actively scrolling',
  );

  assert.match(appJs, /els\.posterTrack\.dataset\.trackScrolling\s*=\s*'true'/, 'js/app.js must set data-track-scrolling="true" on active carousel scroll');
  assert.match(appJs, /delete\s+els\.posterTrack\.dataset\.trackScrolling/, 'js/app.js must clear data-track-scrolling when settled');
  assert.match(appJs, /document\.addEventListener\(\s*'visibilitychange'/, 'js/app.js must listen to document visibilitychange');
  assert.match(appJs, /new\s+IntersectionObserver\([\s\S]*observe\(els\.poster\)/, 'js/app.js must observe els.poster with IntersectionObserver');
  assert.match(appJs, /els\.poster\.dataset\.autoPaused\s*=\s*'true'/, 'js/app.js must set data-auto-paused="true" on .mood-poster');
  assert.match(appJs, /delete\s+els\.poster\.dataset\.autoPaused/, 'js/app.js must clear data-auto-paused when visible');
});

test('CSS uses compositor-only windArcFlow keyframes, single-pass emblem drop-shadows, and SVG stages avoid filter primitives', () => {
  const css = fs.readFileSync(path.join(REPO_ROOT, 'styles.css'), 'utf8');
  const stagesJs = fs.readFileSync(path.join(REPO_ROOT, 'js/stages.js'), 'utf8');

  assert.doesNotMatch(css, /stroke-dashoffset/, 'styles.css must not animate or declare stroke-dashoffset keyframes');

  const windArcMatch = css.match(/@keyframes\s+windArcFlow\s*\{([\s\S]*?)\n\s*\}/);
  assert.ok(windArcMatch, 'styles.css must define @keyframes windArcFlow');
  assert.match(windArcMatch[1], /transform:/, 'windArcFlow must animate transform');
  assert.match(windArcMatch[1], /opacity:/, 'windArcFlow must animate opacity');
  assert.doesNotMatch(windArcMatch[1], /stroke-dashoffset/, 'windArcFlow must not animate stroke-dashoffset');

  const emblemFilterBlocks = [...css.matchAll(/\.emblem-svg--[^{]+\{[^}]*filter:\s*([^;]+);/g)];
  assert.ok(emblemFilterBlocks.length > 0, 'expected emblem filter rules in styles.css');
  for (const [, filterValue] of emblemFilterBlocks) {
    const passes = filterValue.match(/drop-shadow\(/g) || [];
    assert.ok(passes.length <= 1, `Emblem filter rule must not stack multiple drop-shadow() passes: ${filterValue.trim()}`);
  }

  assert.doesNotMatch(stagesJs, /<feGaussianBlur\b/, 'js/stages.js must not contain <feGaussianBlur> primitives');
  assert.doesNotMatch(stagesJs, /<feDropShadow\b/, 'js/stages.js must not contain <feDropShadow> primitives');
  for (const id of STAGES_ORDER) {
    const emb = renderStageEmblem(id, 'curr');
    assert.doesNotMatch(emb, /<feGaussianBlur|<feDropShadow/, `Stage ${id} emblem must not render SVG blur/drop-shadow filters`);
  }
});

test('buildWeatherUrl requests trimmed current and hourly variables while keeping all 13 daily variables', () => {
  const url = new URL(buildWeatherUrl(-33.009412, -58.517249));

  assert.equal(url.origin + url.pathname, 'https://api.open-meteo.com/v1/forecast');
  assert.equal(url.searchParams.get('latitude'), '-33.0094');
  assert.equal(url.searchParams.get('longitude'), '-58.5172');
  assert.equal(url.searchParams.get('timezone'), 'auto');
  assert.equal(url.searchParams.get('forecast_days'), '7');

  assert.equal(
    url.searchParams.get('current'),
    [
      'temperature_2m',
      'apparent_temperature',
      'relative_humidity_2m',
      'is_day',
      'weather_code',
      'cloud_cover',
      'pressure_msl',
      'wind_speed_10m',
      'wind_direction_10m',
      'wind_gusts_10m',
      'uv_index',
    ].join(','),
  );

  assert.equal(
    url.searchParams.get('hourly'),
    [
      'temperature_2m',
      'relative_humidity_2m',
      'precipitation_probability',
      'weather_code',
      'is_day',
      'cloud_cover',
      'pressure_msl',
      'visibility',
    ].join(','),
  );

  assert.equal(
    url.searchParams.get('daily'),
    [
      'weather_code',
      'temperature_2m_max',
      'temperature_2m_min',
      'apparent_temperature_max',
      'apparent_temperature_min',
      'sunrise',
      'sunset',
      'uv_index_max',
      'precipitation_probability_max',
      'precipitation_sum',
      'wind_speed_10m_max',
      'wind_gusts_10m_max',
      'wind_direction_10m_dominant',
    ].join(','),
  );
});

test('normalizeWeatherPayload reads current.uv_index, falls back to hourly.uv_index, and omits unrendered cached fields', () => {
  const dates = [
    '2026-12-07',
    '2026-12-08',
    '2026-12-09',
    '2026-12-10',
    '2026-12-11',
    '2026-12-12',
    '2026-12-13',
  ];

  const hourlyTime = [];
  const temp = [];
  const humidity = [];
  const precipProb = [];
  const hWeatherCode = [];
  const isDay = [];
  const cloudCover = [];
  const pressure = [];
  const visibility = [];

  for (let d = 0; d < dates.length; d += 1) {
    for (let h = 0; h < 24; h += 1) {
      hourlyTime.push(`${dates[d]}T${String(h).padStart(2, '0')}:00`);
      temp.push(16 + d + (h % 6));
      humidity.push(55 + d);
      precipProb.push(10);
      hWeatherCode.push(0);
      isDay.push(h >= 6 && h <= 19 ? 1 : 0);
      cloudCover.push(20);
      pressure.push(1013);
      visibility.push(20000);
    }
  }

  const baseRaw = {
    timezone: 'America/Argentina/Cordoba',
    timezone_abbreviation: 'GMT-3',
    utc_offset_seconds: -10800,
    current: {
      time: '2026-12-07T14:15',
      temperature_2m: 23.4,
      apparent_temperature: 22.9,
      relative_humidity_2m: 48,
      is_day: 1,
      weather_code: 0,
      cloud_cover: 15,
      pressure_msl: 1012,
      wind_speed_10m: 14,
      wind_direction_10m: 135,
      wind_gusts_10m: 22,
      uv_index: 6.4,
    },
    hourly: {
      time: hourlyTime,
      temperature_2m: temp,
      relative_humidity_2m: humidity,
      precipitation_probability: precipProb,
      weather_code: hWeatherCode,
      is_day: isDay,
      cloud_cover: cloudCover,
      pressure_msl: pressure,
      visibility,
    },
    daily: {
      time: dates,
      weather_code: [0, 1, 2, 3, 0, 1, 0],
      temperature_2m_max: [26, 25, 24, 23, 25, 26, 27],
      temperature_2m_min: [14, 13, 12, 13, 14, 14, 15],
      apparent_temperature_max: [26, 25, 24, 22, 25, 26, 27],
      apparent_temperature_min: [13, 12, 11, 12, 13, 13, 14],
      sunrise: dates.map((d) => `${d}T05:38`),
      sunset: dates.map((d) => `${d}T19:52`),
      uv_index_max: [8, 7, 6, 5, 8, 8, 9],
      precipitation_probability_max: [10, 15, 20, 25, 10, 5, 5],
      precipitation_sum: [0, 0, 0.2, 0.4, 0, 0, 0],
      wind_speed_10m_max: [18, 16, 14, 20, 17, 15, 14],
      wind_gusts_10m_max: [28, 25, 22, 31, 26, 23, 22],
      wind_direction_10m_dominant: [90, 135, 180, 225, 270, 45, 0],
    },
  };

  const normalized = normalizeWeatherPayload(baseRaw);

  assert.equal(normalized.current.uvIndex, 6.4);
  assert.equal('precipitation' in normalized.current, false);
  assert.equal(normalized.hourly.length, 24);
  for (const item of normalized.hourly) {
    assert.equal('windSpeed' in item, false);
  }
  assert.equal(normalized.daily.length, 7);
  for (const day of normalized.daily) {
    assert.equal(day.hourly.length, 24);
    for (const item of day.hourly) {
      assert.equal('windSpeed' in item, false);
    }
  }

  // Zero UV index (e.g. nighttime) must be preserved rather than falling back
  const zeroUvNormalized = normalizeWeatherPayload({
    ...baseRaw,
    current: { ...baseRaw.current, uv_index: 0 },
    hourly: { ...baseRaw.hourly, uv_index: hourlyTime.map(() => 5) },
  });
  assert.equal(zeroUvNormalized.current.uvIndex, 0);

  // Fallback to hourly.uv_index[curIdx] when raw.current.uv_index is omitted
  const { uv_index: _omitted, ...currentWithoutUv } = baseRaw.current;
  const fallbackUvNormalized = normalizeWeatherPayload({
    ...baseRaw,
    current: currentWithoutUv,
    hourly: { ...baseRaw.hourly, uv_index: hourlyTime.map((_, idx) => (idx === 14 ? 4.2 : 1)) },
  });
  assert.equal(fallbackUvNormalized.current.uvIndex, 4.2);

  // Null when neither current.uv_index nor hourly.uv_index is present
  const missingUvNormalized = normalizeWeatherPayload({
    ...baseRaw,
    current: currentWithoutUv,
  });
  assert.equal(missingUvNormalized.current.uvIndex, null);
});

test('_headers enforces strict Content-Security-Policy with default-src self, script-src self, and required API origins', () => {
  const headersContent = fs.readFileSync(HEADERS_PATH, 'utf8');
  assert.match(headersContent, /Strict-Transport-Security:\s*max-age=31536000; includeSubDomains; preload/);
  assert.match(headersContent, /X-Content-Type-Options:\s*nosniff/);
  assert.match(headersContent, /X-Frame-Options:\s*DENY/);
  assert.match(headersContent, /Referrer-Policy:\s*strict-origin-when-cross-origin/);
  assert.match(headersContent, /Permissions-Policy:\s*camera=\(\), geolocation=\(self\)/);

  const cspMatch = headersContent.match(/^\s*Content-Security-Policy:\s*(.+)$/m);
  assert.ok(cspMatch, '_headers must define Content-Security-Policy under /*');
  const csp = cspMatch[1].trim();

  assert.match(csp, /(?:^|;\s*)default-src 'self'(?:;|$)/);
  assert.match(csp, /(?:^|;\s*)script-src 'self'(?:;|$)/);
  assert.doesNotMatch(csp, /script-src[^;]*'unsafe-inline'/);
  assert.match(csp, /style-src 'self' 'unsafe-inline' https:\/\/fonts\.googleapis\.com/);
  assert.match(csp, /font-src 'self' https:\/\/fonts\.gstatic\.com/);
  assert.match(csp, /img-src 'self' data: blob:/);
  for (const origin of [
    'https://api.open-meteo.com',
    'https://geocoding-api.open-meteo.com',
    'https://api.bigdatacloud.net',
    'https://nominatim.openstreetmap.org',
    'https://brusan.ar',
  ]) {
    assert.ok(csp.includes(origin), `CSP connect-src must include ${origin}`);
  }
  assert.match(csp, /frame-ancestors 'none'/);
  assert.match(csp, /object-src 'none'/);
  assert.match(csp, /base-uri 'self'/);
  assert.match(csp, /upgrade-insecure-requests/);
});

test('Carousel slide sync marks inactive slides inert and aria-hidden while preserving focus on #poster-track', () => {
  const appJs = fs.readFileSync(path.join(REPO_ROOT, 'js/app.js'), 'utf8');

  assert.match(
    appJs,
    /function syncSlideInteractivity\(slide,\s*isActive\)\s*\{[\s\S]*?slide\.inert\s*=\s*false;[\s\S]*?slide\.removeAttribute\('aria-hidden'\);[\s\S]*?slide\.contains\(activeEl\)[\s\S]*?els\.posterTrack\?\.focus\(\{\s*preventScroll:\s*true\s*\}\);[\s\S]*?slide\.inert\s*=\s*true;[\s\S]*?slide\.setAttribute\('aria-hidden',\s*'true'\);/,
    'syncSlideInteractivity must toggle inert/aria-hidden and move focus to #poster-track before inerting a focused slide',
  );
  assert.match(
    appJs,
    /function createPosterSlideElement\([\s\S]*?syncSlideInteractivity\(slide,\s*isActive\);/,
    'createPosterSlideElement must initialize slide inertness and aria-hidden state',
  );
  assert.match(
    appJs,
    /function ensurePosterPool\(daily\)\s*\{[\s\S]*?createPosterSlideElement\(i,\s*\{\s*isActive:\s*i\s*===\s*state\.visualDayIndex\s*\}\)/,
    'ensurePosterPool must pass active status for each slide based on state.visualDayIndex',
  );
  assert.match(
    appJs,
    /function updateSlideStates\(\)\s*\{[\s\S]*?syncSlideInteractivity\(slide,\s*dist\s*===\s*0\);/,
    'updateSlideStates must synchronize slide inertness and aria-hidden state',
  );
  assert.match(
    appJs,
    /function updatePosterSlide\([\s\S]*?syncSlideInteractivity\(slide,\s*dist\s*===\s*0\);/,
    'updatePosterSlide must synchronize slide inertness and aria-hidden state',
  );
});

test('HTML, CSS, and JS expose synced mobile poster motion toggle, global pause rules, and static reduced-motion spinner', () => {
  const html = fs.readFileSync(path.join(REPO_ROOT, 'index.html'), 'utf8');
  assert.match(
    html,
    /<div class="poster-top">[\s\S]*id="poster-motion-toggle-btn"[\s\S]*aria-pressed="false"[\s\S]*id="poster-motion-toggle-label"/,
    'index.html must include #poster-motion-toggle-btn inside .poster-top with initial aria-pressed="false"',
  );
  assert.match(
    html,
    /id="motion-toggle-btn"[\s\S]*aria-pressed="false"/,
    'index.html must initialize #motion-toggle-btn with aria-pressed="false"',
  );

  const css = fs.readFileSync(path.join(REPO_ROOT, 'styles.css'), 'utf8');
  assert.match(
    css,
    /\.poster-motion-toggle-btn\s*\{[\s\S]*background:\s*var\(--poster-chip-bg\);[\s\S]*border:\s*1px solid var\(--poster-chip-border\);[\s\S]*color:\s*var\(--poster-ink\);/,
    'CSS must style .poster-motion-toggle-btn with poster chip tokens',
  );
  assert.match(
    css,
    /@media\s*\(min-width:\s*960px\)\s*\{[\s\S]*?\.poster-motion-toggle-btn\s*\{\s*display:\s*none;/,
    'CSS must hide .poster-motion-toggle-btn at >= 960px when .stages-switcher is visible',
  );
  assert.match(
    css,
    /@media\s*\(orientation:\s*landscape\)\s*and\s*\(max-height:\s*540px\)\s*and\s*\(max-width:\s*1024px\)\s*\{[\s\S]*?\.poster-motion-toggle-btn\s*\{\s*display:\s*inline-flex;/,
    'CSS must restore .poster-motion-toggle-btn in compact landscape when .stages-switcher is hidden',
  );
  assert.match(
    css,
    /:root\[data-motion="paused"\]\s*\.topbar-dot,[\s\S]*?:root\[data-motion="paused"\]\s*\.eyebrow-dot,[\s\S]*?:root\[data-motion="paused"\]\s*progress\.loading-spinner:indeterminate[\s\S]*?animation-play-state:\s*paused\s*!important;/,
    'CSS must pause .topbar-dot, .eyebrow-dot, and loading spinner under :root[data-motion="paused"]',
  );
  assert.match(
    css,
    /@media\s*\(prefers-reduced-motion:\s*reduce\)\s*\{[\s\S]*?progress\.loading-spinner:indeterminate\s*\{[\s\S]*?animation:\s*none;[\s\S]*?--arc-end:\s*158deg;/,
    'CSS must disable rotation on loading spinner under prefers-reduced-motion: reduce while keeping static arc',
  );

  const appJs = fs.readFileSync(path.join(REPO_ROOT, 'js/app.js'), 'utf8');
  assert.match(
    appJs,
    /document\.documentElement\.dataset\.motion\s*=\s*mode;/,
    'js/app.js must set document.documentElement.dataset.motion',
  );
  assert.match(
    appJs,
    /btn\.setAttribute\('aria-pressed',\s*String\(paused\)\);/,
    'js/app.js must synchronize aria-pressed across motion toggle buttons',
  );
  assert.match(
    appJs,
    /els\.posterMotionToggleBtn\.addEventListener\('click',\s*handleMotionToggle\)/,
    'js/app.js must bind click handler to #poster-motion-toggle-btn',
  );
});

test('HTML, CSS, and JS provide accessible hourly scroll controls, weather icon labels, and live status regions', () => {
  const html = fs.readFileSync(path.join(REPO_ROOT, 'index.html'), 'utf8');
  const css = fs.readFileSync(path.join(REPO_ROOT, 'styles.css'), 'utf8');
  const appJs = fs.readFileSync(path.join(REPO_ROOT, 'js/app.js'), 'utf8');

  assert.match(html, /id="hourly-prev-btn"[\s\S]*aria-controls="hourly-list"/);
  assert.match(html, /id="hourly-next-btn"[\s\S]*aria-controls="hourly-list"/);
  assert.match(html, /id="hourly-list"[\s\S]*tabindex="0"[\s\S]*role="region"[\s\S]*aria-labelledby="hourly-heading"/);
  assert.match(html, /id="status-banner"[\s\S]*role="status"[\s\S]*aria-live="polite"[\s\S]*aria-atomic="true"/);
  assert.match(html, /id="city-search-status"[\s\S]*role="status"[\s\S]*aria-live="polite"[\s\S]*aria-atomic="true"/);

  assert.match(css, /\.hourly-scroll-btn\s*\{[\s\S]*min-inline-size:\s*var\(--tap\);[\s\S]*min-block-size:\s*var\(--tap\);/);
  assert.match(css, /@media\s*\(max-width:\s*560px\)\s*\{[\s\S]*\.daily-cond\s*\{[\s\S]*clip-path:\s*inset\(50%\);/);
  assert.doesNotMatch(css, /@media\s*\(max-width:\s*560px\)\s*\{[\s\S]*\.daily-cond\s*\{\s*display:\s*none;/);

  assert.match(appJs, /list\.scrollBy\(/);
  assert.match(appJs, /describeWmoCode\(item\.weatherCode,\s*item\.isDay\)/);
  assert.match(appJs, /els\.citySearchStatus\.textContent\s*=\s*'Sin coincidencias'/);
  assert.match(appJs, /els\.citySearchStatus\.textContent\s*=\s*results\.length\s*===\s*1/);
});

function srgbChannelToLinear(c) {
  const s = c / 255;
  return s <= 0.04045 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
}

function relativeLuminance([r, g, b]) {
  return (
    0.2126 * srgbChannelToLinear(r) +
    0.7152 * srgbChannelToLinear(g) +
    0.0722 * srgbChannelToLinear(b)
  );
}

function contrastRatio(rgbA, rgbB) {
  const lumA = relativeLuminance(rgbA);
  const lumB = relativeLuminance(rgbB);
  return (Math.max(lumA, lumB) + 0.05) / (Math.min(lumA, lumB) + 0.05);
}

function parseHexColor(hexStr) {
  const clean = hexStr.replace('#', '');
  return [
    parseInt(clean.slice(0, 2), 16),
    parseInt(clean.slice(2, 4), 16),
    parseInt(clean.slice(4, 6), 16),
  ];
}

function parseRgbaColor(rgbaStr) {
  const match = rgbaStr.match(/rgba\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*([\d.]+)\s*\)/i);
  assert.ok(match, `Expected valid rgba() color, got: ${rgbaStr}`);
  return {
    rgb: [Number(match[1]), Number(match[2]), Number(match[3])],
    alpha: Number(match[4]),
  };
}

function alphaComposite(fgRgb, alpha, bgRgb) {
  return [
    fgRgb[0] * alpha + bgRgb[0] * (1 - alpha),
    fgRgb[1] * alpha + bgRgb[1] * (1 - alpha),
    fgRgb[2] * alpha + bgRgb[2] * (1 - alpha),
  ];
}

test('CSS and 404.html implement dual-color high-contrast focus rings and WCAG 2.2 contrast tokens', () => {
  const css = fs.readFileSync(path.join(REPO_ROOT, 'styles.css'), 'utf8');
  const html404 = fs.readFileSync(path.join(REPO_ROOT, '404.html'), 'utf8');

  // 1. Shared dual-color focus ring tokens (light #F4F1EA + dark #121110)
  const lightRingMatch = css.match(/--focus-ring-light:\s*(#[0-9a-fA-F]{6});/);
  const darkRingMatch = css.match(/--focus-ring-dark:\s*(#[0-9a-fA-F]{6});/);
  assert.ok(lightRingMatch, 'styles.css must define --focus-ring-light');
  assert.ok(darkRingMatch, 'styles.css must define --focus-ring-dark');
  const lightRingRgb = parseHexColor(lightRingMatch[1]);
  const darkRingRgb = parseHexColor(darkRingMatch[1]);
  assert.ok(
    contrastRatio(lightRingRgb, darkRingRgb) >= 16,
    'Dual-color focus ring layers must achieve >= 16:1 internal contrast',
  );

  // Global :focus-visible uses shared dual-color tokens (not #2589BD / --color-secondary)
  assert.match(
    css,
    /:where\(a,\s*button,\s*input,\s*\[tabindex\]\):focus-visible\s*\{[\s\S]*outline:\s*var\(--focus-ring-outline\);[\s\S]*box-shadow:\s*var\(--focus-ring-shadow,\s*var\(--focus-ring-halo\)\),\s*var\(--focus-shadow-base\);/,
  );
  assert.match(
    css,
    /\.poster-track:focus-visible\s*\{[\s\S]*outline:\s*var\(--focus-ring-outline\);[\s\S]*--focus-ring-shadow:\s*var\(--focus-ring-halo-inset\);/,
  );
  assert.match(
    css,
    /\.daily-row-btn:focus-visible\s*\{[\s\S]*--focus-ring-shadow:\s*var\(--focus-ring-halo-inset\);/,
  );
  assert.doesNotMatch(
    css,
    /\.city-search-input:focus-visible\s*\{[^}]*outline:\s*none;/,
    '.city-search-input:focus-visible must keep its outline visible for Forced Colors mode',
  );
  assert.doesNotMatch(
    css,
    /\[data-ink="dark"\]\s*:where\(a,\s*button\):focus-visible/,
    'Narrow [data-ink="dark"] focus-only override should be removed in favor of the shared dual-color ring',
  );

  // 2. --poster-ink-muted achieves >= 4.5:1 across all 10 stage stops and radial highlights
  const lightMutedMatch = css.match(/\.mood-poster,\s*\.poster-slide\s*\{[\s\S]*?--poster-ink-muted:\s*(rgba\([^)]+\));/);
  const darkMutedMatch = css.match(/\.mood-poster\[data-stage="despejado"\][\s\S]*?--poster-ink-muted:\s*(rgba\([^)]+\));/);
  assert.ok(lightMutedMatch, 'styles.css must define light-ink --poster-ink-muted');
  assert.ok(darkMutedMatch, 'styles.css must define despejado dark-ink --poster-ink-muted');
  const lightMuted = parseRgbaColor(lightMutedMatch[1]);
  const darkMuted = parseRgbaColor(darkMutedMatch[1]);
  assert.ok(lightMuted.alpha >= 0.88, `--poster-ink-muted alpha must be >= 0.88, got ${lightMuted.alpha}`);

  for (const stageId of STAGES_ORDER) {
    const stageRegex = new RegExp(`\\.poster-stage-layer\\[data-stage="${stageId}"\\]\\s*\\{([\\s\\S]*?)\\}`);
    const stageBlock = css.match(stageRegex);
    assert.ok(stageBlock, `Missing stage gradient block for ${stageId}`);

    const hexStops = [...stageBlock[1].matchAll(/#[0-9a-fA-F]{6}/g)].map((m) => parseHexColor(m[0]));
    assert.ok(hexStops.length >= 2, `Stage ${stageId} should declare gradient stops`);

    const radialMatch = stageBlock[1].match(/radial-gradient\([^)]*(rgba\([^)]+\))/);
    const radial = radialMatch ? parseRgbaColor(radialMatch[1]) : null;
    const mutedToken = stageId === 'despejado' ? darkMuted : lightMuted;

    for (const stopRgb of hexStops) {
      const surfaces = [stopRgb];
      if (radial) {
        surfaces.push(alphaComposite(radial.rgb, radial.alpha, stopRgb));
      }
      for (const surfaceRgb of surfaces) {
        const fgRgb = alphaComposite(mutedToken.rgb, mutedToken.alpha, surfaceRgb);
        const textRatio = contrastRatio(fgRgb, surfaceRgb);
        assert.ok(
          textRatio >= 4.5,
          `Stage ${stageId} --poster-ink-muted contrast ${textRatio.toFixed(2)}:1 is below 4.5:1`,
        );

        const bestRingRatio = Math.max(
          contrastRatio(lightRingRgb, surfaceRgb),
          contrastRatio(darkRingRgb, surfaceRgb),
        );
        assert.ok(
          bestRingRatio >= 3.0,
          `Stage ${stageId} dual-color focus ring contrast ${bestRingRatio.toFixed(2)}:1 is below 3:1`,
        );
      }
    }
  }

  // 3. --color-border-strong achieves >= 3:1 non-text contrast on dark dialog surfaces
  const borderStrongMatch = css.match(/--color-border-strong:\s*(rgba\([^)]+\));/);
  assert.ok(borderStrongMatch, 'styles.css must define --color-border-strong');
  const borderStrong = parseRgbaColor(borderStrongMatch[1]);
  for (const surfaceHex of ['#121110', '#171512', '#1E1B17', '#24201B']) {
    const bgRgb = parseHexColor(surfaceHex);
    const borderRgb = alphaComposite(borderStrong.rgb, borderStrong.alpha, bgRgb);
    const ratio = contrastRatio(borderRgb, bgRgb);
    assert.ok(
      ratio >= 3.0,
      `--color-border-strong contrast ${ratio.toFixed(2)}:1 on ${surfaceHex} is below 3:1`,
    );
  }

  // 4. 404.html return link border >= 3:1 on #121110 and defines dual-color :focus-visible
  const border404Match = html404.match(/border:\s*1px\s+solid\s+(rgba\([^)]+\));/);
  assert.ok(border404Match, '404.html return link must define an rgba() border');
  const border404 = parseRgbaColor(border404Match[1]);
  const bg404 = parseHexColor('#121110');
  const border404Ratio = contrastRatio(
    alphaComposite(border404.rgb, border404.alpha, bg404),
    bg404,
  );
  assert.ok(
    border404Ratio >= 3.0,
    `404.html link border contrast ${border404Ratio.toFixed(2)}:1 is below 3:1`,
  );
  assert.match(
    html404,
    /a:focus-visible\s*\{[\s\S]*outline:\s*2px\s+solid\s+#F4F1EA;[\s\S]*box-shadow:\s*0\s+0\s+0\s+2px\s+#121110;/,
    '404.html must style a:focus-visible with the dual-color focus indicator',
  );
});

test('primary buttons use visible labels with trailing .sr-only context spans instead of overriding aria-label', () => {
  const css = fs.readFileSync(path.join(REPO_ROOT, 'styles.css'), 'utf8');
  const html = fs.readFileSync(path.join(REPO_ROOT, 'index.html'), 'utf8');
  const appJs = fs.readFileSync(path.join(REPO_ROOT, 'js/app.js'), 'utf8');

  assert.match(
    css,
    /@layer utilities\s*\{[\s\S]*\.sr-only\s*\{[\s\S]*position:\s*absolute !important;[\s\S]*clip-path:\s*inset\(50%\) !important;/,
    'styles.css must define .sr-only inside @layer utilities without focus/active reveal',
  );

  const expectedStaticButtons = [
    { id: 'poster-city-trigger', srText: ', cambiar ciudad' },
    { id: 'desktop-city-trigger', srText: ', elegir ciudad manualmente' },
    { id: 'desktop-gps-trigger', srText: ', detectar con GPS' },
    { id: 'install-app-btn', srText: ', Moodtime como aplicación' },
    { id: 'unit-toggle-btn', srText: ', cambiar unidad de temperatura' },
    { id: 'motion-toggle-btn', srText: ' animaciones de la placa' },
    { id: 'poster-motion-toggle-btn', srText: ' animaciones de la placa' },
  ];

  for (const { id, srText } of expectedStaticButtons) {
    const btnMatch = html.match(new RegExp(`<button\\b[^>]*id="${id}"[^>]*>[\\s\\S]*?<\\/button>`));
    assert.ok(btnMatch, `index.html must contain button #${id}`);
    const btnMarkup = btnMatch[0];
    const openTag = btnMarkup.slice(0, btnMarkup.indexOf('>') + 1);
    assert.doesNotMatch(openTag, /\baria-label=/, `button #${id} must not override visible text with aria-label`);
    assert.ok(
      btnMarkup.includes(`<span class="sr-only">${srText}</span>`),
      `button #${id} must include trailing .sr-only span "${srText}"`,
    );
  }

  assert.doesNotMatch(
    appJs,
    /hexBtn\.setAttribute\(\s*['"]aria-label['"]/,
    '.poster-hex-btn must not override visible hex code with aria-label',
  );
  assert.match(
    appJs,
    /hexSrOnly\.className\s*=\s*'sr-only'[\s\S]*hexSrOnly\.textContent\s*=\s*', copiar código hexadecimal de la etapa'/,
    '.poster-hex-btn must append .sr-only span with Spanish copy context',
  );
  assert.doesNotMatch(
    appJs,
    /(?:motionToggleBtn|btn)\.setAttribute\(\s*['"]aria-label['"]/,
    'motion toggle handlers must not set overriding aria-label',
  );
});

test('js/app.js pools daily/hourly/slide DOM nodes, diffs mini-icon keys, persists observers, and guards redundant renders', () => {
  const appJs = fs.readFileSync(path.join(REPO_ROOT, 'js/app.js'), 'utf8');

  // 1. Pooled state arrays and helpers for daily rows, hourly items, and empty state
  assert.match(appJs, /dailyRowEls:\s*\[\]/);
  assert.match(appJs, /hourlyItemEls:\s*\[\]/);
  assert.match(appJs, /hourlyEmptyEl:\s*null/);
  assert.match(appJs, /function createDailyRowElement\(\)/);
  assert.match(appJs, /function createHourlyItemElement\(\)/);
  assert.match(appJs, /function ensureHourlyEmptyElement\(\)/);

  // 2. Icon-key diffing helper prevents redundant renderMiniIcon() innerHTML parses
  assert.match(
    appJs,
    /function syncMiniIcon\(iconWrap,\s*weatherCode,\s*isDay\)\s*\{[\s\S]*?const iconKey = `\$\{weatherCode\}:\$\{isDay\}`;[\s\S]*?if \(iconWrap\.dataset\.iconKey === iconKey\) return;[\s\S]*?iconWrap\.dataset\.iconKey = iconKey;[\s\S]*?iconWrap\.innerHTML = renderMiniIcon\(weatherCode,\s*isDay\);/,
  );

  // 3. updatePosterSlide() reuses persistent dayTag and temp child spans without createElement/replaceChildren
  const updatePosterSlideMatch = appJs.match(/function updatePosterSlide\([\s\S]*?\n\}/);
  assert.ok(updatePosterSlideMatch, 'updatePosterSlide must exist');
  assert.doesNotMatch(updatePosterSlideMatch[0], /document\.createElement\(/);
  assert.doesNotMatch(updatePosterSlideMatch[0], /\.replaceChildren\(/);

  // 4. renderSelectedDayWorkspace() updates persistent hourlyHeadingPrefix and hourlyHeadingStrong in place
  const workspaceMatch = appJs.match(/function renderSelectedDayWorkspace\(\)[\s\S]*?\n\}/);
  assert.ok(workspaceMatch, 'renderSelectedDayWorkspace must exist');
  assert.doesNotMatch(workspaceMatch[0], /document\.createElement\(/);
  assert.doesNotMatch(workspaceMatch[0], /\.replaceChildren\(/);

  // 5. initHourlyScrollHints() persists state.hourlyHintsObserver and tracks first/last references
  const hintsMatch = appJs.match(/function initHourlyScrollHints\(\)[\s\S]*?\n\}/);
  assert.ok(hintsMatch, 'initHourlyScrollHints must exist');
  assert.match(hintsMatch[0], /if \(!state\.hourlyHintsObserver\)/);
  assert.doesNotMatch(hintsMatch[0], /state\.hourlyHintsObserver\s*=\s*null/);
  assert.match(hintsMatch[0], /state\.hourlyHintsFirst/);
  assert.match(hintsMatch[0], /state\.hourlyHintsLast/);

  // 6. observeScrollReveals() skips already-observed elements via state.observedScrollReveals
  assert.match(appJs, /observedScrollReveals:\s*new WeakSet\(\)/);
  assert.match(appJs, /if \(state\.observedScrollReveals\.has\(el\)\) continue;/);

  // 7. loadWeatherForLocation() guards pre-fetch renderAll() when state.weather is already rendered
  const loadWeatherMatch = appJs.match(/async function loadWeatherForLocation\([\s\S]*?\n\}/);
  assert.ok(loadWeatherMatch, 'loadWeatherForLocation must exist');
  assert.match(loadWeatherMatch[0], /if \(!state\.weather \|\| !state\.hasRenderedOnce\)\s*\{\s*renderAll\(\);\s*\}/);

  // 8. renderAll() does not invoke updateStageSwitcherChips() twice when weather is present
  const renderAllMatch = appJs.match(/function renderAll\([\s\S]*?\n\}/);
  assert.ok(renderAllMatch, 'renderAll must exist');
  assert.match(renderAllMatch[0], /if \(!weather\)\s*\{\s*updateStageSwitcherChips\(\);/);
});

