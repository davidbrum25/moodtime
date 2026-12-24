import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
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
  assert.match(sw, /moodtime-shell-v10/, 'sw.js must be bumped to moodtime-shell-v10');

  const texPath = path.join(REPO_ROOT, 'assets/textures/paper-tooth.png');
  assert.ok(fs.existsSync(texPath), 'paper-tooth.png missing on disk');
  assert.deepEqual(readPngDimensions(texPath), { width: 256, height: 256 }, 'paper-tooth.png must be 256x256');

  const headers = fs.readFileSync(HEADERS_PATH, 'utf8');
  assert.match(headers, /\/manifest\.webmanifest[\s\S]*application\/manifest\+json/);
  assert.match(headers, /\/sw\.js[\s\S]*no-cache,\s*must-revalidate/);
  assert.match(headers, /\/styles\.css[\s\S]*public,\s*max-age=31536000,\s*immutable/);
  assert.match(headers, /\/js\/\*[\s\S]*public,\s*max-age=31536000,\s*immutable/);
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
  assert.match(html, /href="\.\/styles\.css\?v=10"/, 'HTML must use versioned relative ./styles.css?v=10');
  assert.match(html, /src="\.\/js\/app\.js\?v=10"/, 'HTML must use versioned relative ./js/app.js?v=10');
  assert.match(html, /id="moodtime-quote-text"/, 'HTML must keep daily quote block');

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

test('HTML, ESM imports, and Service Worker shell assets share a single locked cache version', () => {
  const html = fs.readFileSync(path.join(REPO_ROOT, 'index.html'), 'utf8');
  const appJs = fs.readFileSync(path.join(REPO_ROOT, 'js/app.js'), 'utf8');
  const swJs = fs.readFileSync(path.join(REPO_ROOT, 'sw.js'), 'utf8');

  const swMatch = swJs.match(/CACHE_NAME\s*=\s*'moodtime-shell-v(\d+)'/);
  assert.ok(swMatch, 'sw.js must define CACHE_NAME = moodtime-shell-v<N>');
  const v = swMatch[1];

  assert.match(html, new RegExp(`href="\\./styles\\.css\\?v=${v}"`), `index.html must reference ./styles.css?v=${v}`);
  assert.match(html, new RegExp(`src="\\./js/app\\.js\\?v=${v}"`), `index.html must reference ./js/app.js?v=${v}`);

  for (const mod of ['stages.js', 'weather-api.js', 'location.js']) {
    assert.match(appJs, new RegExp(`from '\\./${mod}\\?v=${v}'`), `js/app.js must import ./${mod}?v=${v}`);
    assert.match(
      html,
      new RegExp(`<link\\s+rel="modulepreload"\\s+href="\\./js/${mod}\\?v=${v}">`),
      `index.html must declare modulepreload for ./js/${mod}?v=${v}`,
    );
  }
  assert.match(appJs, /updateViaCache:\s*'none'/, 'registerServiceWorker must set updateViaCache: none');

  for (const shellAsset of ['./styles.css', './js/app.js', './js/stages.js', './js/location.js', './js/weather-api.js']) {
    assert.ok(
      swJs.includes(`'${shellAsset}?v=${v}'`),
      `sw.js SHELL_PATHS must precache ${shellAsset}?v=${v}`,
    );
  }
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

test('HTML omits paper-tooth preload, loads trimmed Google Fonts asynchronously, and declares modulepreload hints', () => {
  const html = fs.readFileSync(path.join(REPO_ROOT, 'index.html'), 'utf8');
  assert.doesNotMatch(html, /rel="preload"[^>]*paper-tooth\.png/, 'index.html must not preload decorative paper-tooth.png');
  assert.match(
    html,
    /<link\s+rel="stylesheet"\s+href="https:\/\/fonts\.googleapis\.com\/css2\?family=Outfit:wght@400;700;800&family=Plus\+Jakarta\+Sans:wght@300;400;500;600;700&display=swap"\s+media="print"\s+onload="this\.media='all'">/,
    'index.html must load trimmed Google Fonts stylesheet asynchronously without render blocking',
  );
  assert.match(
    html,
    /<noscript><link\s+rel="stylesheet"\s+href="https:\/\/fonts\.googleapis\.com\/css2\?family=Outfit:wght@400;700;800&family=Plus\+Jakarta\+Sans:wght@300;400;500;600;700&display=swap"><\/noscript>/,
    'index.html must provide a <noscript> fallback for Google Fonts',
  );
  assert.doesNotMatch(html, /Outfit:wght@[^"&]*(600|900)/, 'index.html must omit unused Outfit weights 600 and 900');

  const css = fs.readFileSync(path.join(REPO_ROOT, 'styles.css'), 'utf8');
  assert.match(css, /paper-tooth\.png/, 'styles.css must still reference paper-tooth.png');
});

test('Service Worker serves cached navigations immediately and skips background fetches for versioned shell assets', async () => {
  const swSource = fs.readFileSync(path.join(REPO_ROOT, 'sw.js'), 'utf8');
  assert.doesNotMatch(swSource, /NAV_TIMEOUT_MS/, 'sw.js must not race cached navigations against NAV_TIMEOUT_MS');

  const swMatch = swSource.match(/CACHE_NAME\s*=\s*'moodtime-shell-v(\d+)'/);
  assert.ok(swMatch);
  const v = swMatch[1];

  const scope = 'https://brusan.ar/moodtime/';
  const cacheStore = new Map();
  const makeResponse = (body, { ok = true, type = 'basic' } = {}) => ({
    body,
    ok,
    type,
    clone() {
      return makeResponse(body, { ok, type });
    },
  });

  const cachedIndex = makeResponse('cached-index-html');
  const cachedAppJs = makeResponse('cached-app-js');
  const cachedManifest = makeResponse('cached-manifest');
  cacheStore.set(`${scope}index.html`, cachedIndex);
  cacheStore.set(`${scope}js/app.js?v=${v}`, cachedAppJs);
  cacheStore.set(`${scope}manifest.webmanifest`, cachedManifest);

  const mockCache = {
    async match(req, opts = {}) {
      const url = typeof req === 'string' ? req : req.url;
      if (cacheStore.has(url)) return cacheStore.get(url);
      if (opts.ignoreSearch) {
        const clean = url.split('?')[0];
        if (cacheStore.has(clean)) return cacheStore.get(clean);
      }
      return undefined;
    },
    async put(req, res) {
      const url = typeof req === 'string' ? req : req.url;
      cacheStore.set(url, res);
    },
    async addAll() {},
  };

  const fetchCalls = [];
  let resolveSlowNavFetch;
  const mockFetch = (req) => {
    const url = typeof req === 'string' ? req : req.url;
    fetchCalls.push(url);
    if (url === scope || url === `${scope}index.html`) {
      return new Promise((resolve) => {
        resolveSlowNavFetch = () => resolve(makeResponse('fresh-index-html'));
      });
    }
    return Promise.resolve(makeResponse(`fresh:${url}`));
  };

  const listeners = new Map();
  const sandbox = {
    URL,
    Response: { error: () => ({ error: true }) },
    caches: {
      async open() {
        return mockCache;
      },
      async keys() {
        return [];
      },
      async delete() {},
    },
    fetch: mockFetch,
    self: {
      registration: { scope },
      addEventListener(type, fn) {
        listeners.set(type, fn);
      },
      skipWaiting() {},
      clients: { claim() {} },
    },
  };
  vm.runInNewContext(swSource, sandbox);

  const fetchListener = listeners.get('fetch');
  assert.ok(fetchListener, 'sw.js must register a fetch event listener');

  const dispatchFetch = (request) => {
    let responsePromise = null;
    const waitUntilPromises = [];
    fetchListener({
      request,
      respondWith(p) {
        responsePromise = p;
      },
      waitUntil(p) {
        waitUntilPromises.push(p);
      },
    });
    return { responsePromise, waitUntilPromises };
  };

  // 1. Cached navigation returns immediately even while network fetch is pending
  const nav = dispatchFetch({ method: 'GET', mode: 'navigate', url: scope });
  const navRes = await nav.responsePromise;
  assert.equal(navRes.body, 'cached-index-html', 'cached navigation must return immediately without waiting on network');
  assert.equal(nav.waitUntilPromises.length, 1, 'cached navigation must refresh index.html in the background via waitUntil');

  resolveSlowNavFetch();
  await Promise.all(nav.waitUntilPromises);
  assert.equal(cacheStore.get(`${scope}index.html`).body, 'fresh-index-html', 'background refresh must update cached index.html');

  // 2. Versioned shell asset hit serves cache-first with ZERO background network fetches
  const fetchCountBeforeVersioned = fetchCalls.length;
  const versioned = dispatchFetch({ method: 'GET', mode: 'cors', url: `${scope}js/app.js?v=${v}` });
  const versionedRes = await versioned.responsePromise;
  assert.equal(versionedRes.body, 'cached-app-js');
  assert.equal(fetchCalls.length, fetchCountBeforeVersioned, 'versioned shell asset hit must not issue a background fetch');
  assert.equal(versioned.waitUntilPromises.length, 0);

  // 3. Unversioned static asset hit still revalidates in the background
  const unversioned = dispatchFetch({ method: 'GET', mode: 'same-origin', url: `${scope}manifest.webmanifest` });
  const unversionedRes = await unversioned.responsePromise;
  assert.equal(unversionedRes.body, 'cached-manifest');
  assert.equal(unversioned.waitUntilPromises.length, 1, 'unversioned static asset hit must revalidate in the background');
  await Promise.all(unversioned.waitUntilPromises);
  assert.equal(cacheStore.get(`${scope}manifest.webmanifest`).body, `fresh:${scope}manifest.webmanifest`);
});
