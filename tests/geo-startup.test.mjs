import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import {
  REVERSE_GEOCODE_HEDGE_MS,
  REVERSE_GEOCODE_TIMEOUT_MS,
  formatCoordsLabel,
  reverseGeocode,
} from '../js/weather-api.js';

import {
  GEO_GRACE_MS,
  raceGeoWithSpeculativeFallback,
} from '../js/location.js';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '..');

function delay(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function makeJsonResponse(body, { ok = true, status = 200 } = {}) {
  return {
    ok,
    status,
    async json() {
      return body;
    },
  };
}

function abortableDelay(ms, signal) {
  return new Promise((resolve, reject) => {
    if (signal?.aborted) {
      reject(new DOMException('Aborted', 'AbortError'));
      return;
    }
    const timer = setTimeout(() => {
      signal?.removeEventListener('abort', onAbort);
      resolve();
    }, ms);
    const onAbort = () => {
      clearTimeout(timer);
      reject(new DOMException('Aborted', 'AbortError'));
    };
    signal?.addEventListener('abort', onAbort, { once: true });
  });
}

test('reverseGeocode fast BigDataCloud response never calls Nominatim', async () => {
  const originalFetch = globalThis.fetch;
  const calls = [];

  globalThis.fetch = async (url, { signal } = {}) => {
    calls.push({ url: String(url), signal });
    if (String(url).includes('bigdatacloud')) {
      await abortableDelay(10, signal);
      return makeJsonResponse({
        locality: 'Rosario',
        principalSubdivision: 'Santa Fe',
        countryName: 'Argentina',
        countryCode: 'AR',
      });
    }
    throw new Error('Nominatim should not have been called');
  };

  try {
    const result = await reverseGeocode(-32.9468, -60.6393, {
      hedgeDelayMs: 60,
      timeoutMs: 300,
    });
    assert.equal(result.name, 'Rosario');
    assert.equal(result.region, 'Santa Fe');
    assert.equal(result.countryCode, 'AR');
    assert.equal(calls.length, 1);
    assert.match(calls[0].url, /bigdatacloud/);
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('reverseGeocode hedges to Nominatim after hedgeDelayMs, returns faster result, and aborts slower BDC call', async () => {
  const originalFetch = globalThis.fetch;
  let bdcSignal = null;
  let nomSignal = null;
  const timestamps = {};

  globalThis.fetch = async (url, { signal } = {}) => {
    const u = String(url);
    if (u.includes('bigdatacloud')) {
      bdcSignal = signal;
      timestamps.bdcStart = Date.now();
      await abortableDelay(400, signal);
      return makeJsonResponse({
        locality: 'SlowBDC',
        principalSubdivision: 'SlowRegion',
        countryName: 'Argentina',
        countryCode: 'AR',
      });
    }
    if (u.includes('nominatim')) {
      nomSignal = signal;
      timestamps.nomStart = Date.now();
      await abortableDelay(15, signal);
      return makeJsonResponse({
        address: {
          city: 'Córdoba',
          state: 'Córdoba',
          country: 'Argentina',
          country_code: 'ar',
        },
      });
    }
    throw new Error(`Unexpected URL: ${u}`);
  };

  try {
    const result = await reverseGeocode(-31.4135, -64.18105, {
      hedgeDelayMs: 40,
      timeoutMs: 500,
    });
    assert.equal(result.name, 'Córdoba');
    assert.equal(result.countryCode, 'AR');
    assert.ok(timestamps.nomStart - timestamps.bdcStart >= 30, 'Nominatim must wait for hedge delay');
    assert.equal(bdcSignal?.aborted, true, 'slower BigDataCloud request must be aborted');
    assert.equal(nomSignal?.aborted, false, 'winning Nominatim request must not be aborted');
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('reverseGeocode aborts hedged Nominatim when BigDataCloud finishes first after hedge starts', async () => {
  const originalFetch = globalThis.fetch;
  let bdcSignal = null;
  let nomSignal = null;

  globalThis.fetch = async (url, { signal } = {}) => {
    const u = String(url);
    if (u.includes('bigdatacloud')) {
      bdcSignal = signal;
      await abortableDelay(60, signal);
      return makeJsonResponse({
        locality: 'Mendoza',
        principalSubdivision: 'Mendoza',
        countryName: 'Argentina',
        countryCode: 'AR',
      });
    }
    if (u.includes('nominatim')) {
      nomSignal = signal;
      await abortableDelay(300, signal);
      return makeJsonResponse({
        address: { city: 'SlowNom', country: 'Argentina', country_code: 'ar' },
      });
    }
    throw new Error(`Unexpected URL: ${u}`);
  };

  try {
    const result = await reverseGeocode(-32.8908, -68.8271, {
      hedgeDelayMs: 30,
      timeoutMs: 500,
    });
    assert.equal(result.name, 'Mendoza');
    assert.equal(bdcSignal?.aborted, false);
    assert.equal(nomSignal?.aborted, true, 'slower Nominatim request must be aborted');
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('reverseGeocode immediately fails over to Nominatim when BigDataCloud returns empty or HTTP error', async () => {
  const originalFetch = globalThis.fetch;
  let nomStartOffset = 0;
  const startedAt = Date.now();

  globalThis.fetch = async (url) => {
    const u = String(url);
    if (u.includes('bigdatacloud')) {
      return makeJsonResponse({ locality: '', city: '', principalSubdivision: '' });
    }
    if (u.includes('nominatim')) {
      nomStartOffset = Date.now() - startedAt;
      return makeJsonResponse({
        address: {
          town: 'Colón',
          state: 'Entre Ríos',
          country: 'Argentina',
          country_code: 'ar',
        },
      });
    }
    throw new Error(`Unexpected URL: ${u}`);
  };

  try {
    const result = await reverseGeocode(-32.2233, -58.1411, {
      hedgeDelayMs: 500,
      timeoutMs: 500,
    });
    assert.equal(result.name, 'Colón');
    assert.equal(result.region, 'Entre Ríos');
    assert.ok(nomStartOffset < 200, `Expected immediate failover without waiting 500ms hedge (took ${nomStartOffset}ms)`);
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('reverseGeocode falls back to formatCoordsLabel when both providers time out', async () => {
  const originalFetch = globalThis.fetch;
  let bdcAborted = false;
  let nomAborted = false;

  globalThis.fetch = async (url, { signal } = {}) => {
    const u = String(url);
    try {
      await abortableDelay(500, signal);
    } catch (err) {
      if (u.includes('bigdatacloud')) bdcAborted = true;
      if (u.includes('nominatim')) nomAborted = true;
      throw err;
    }
    return makeJsonResponse({});
  };

  try {
    const lat = -34.61315;
    const lon = -58.37723;
    const result = await reverseGeocode(lat, lon, {
      hedgeDelayMs: 25,
      timeoutMs: 45,
    });
    assert.equal(result.name, formatCoordsLabel(lat, lon));
    assert.equal(bdcAborted, true, 'BigDataCloud must be aborted on timeout');
    assert.equal(nomAborted, true, 'Nominatim must be aborted on timeout');
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('reverseGeocode propagates caller AbortError immediately and cancels both providers', async () => {
  const originalFetch = globalThis.fetch;
  let bdcSignal = null;
  let nomSignal = null;

  globalThis.fetch = async (url, { signal } = {}) => {
    if (String(url).includes('bigdatacloud')) bdcSignal = signal;
    if (String(url).includes('nominatim')) nomSignal = signal;
    await abortableDelay(500, signal);
    return makeJsonResponse({});
  };

  try {
    // 1. Pre-aborted caller signal
    const preAborted = new AbortController();
    preAborted.abort();
    await assert.rejects(
      () => reverseGeocode(-33.0, -58.5, { signal: preAborted.signal }),
      (err) => err?.name === 'AbortError',
    );

    // 2. Aborted mid-flight while both providers are active
    const caller = new AbortController();
    const promise = reverseGeocode(-33.0, -58.5, {
      signal: caller.signal,
      hedgeDelayMs: 20,
      timeoutMs: 500,
    });
    await delay(45);
    assert.ok(bdcSignal, 'BDC should have started');
    assert.ok(nomSignal, 'Nominatim should have started after hedge delay');
    caller.abort();
    await assert.rejects(
      () => promise,
      (err) => err?.name === 'AbortError',
    );
    assert.equal(bdcSignal.aborted, true, 'BDC must be aborted on caller abort');
    assert.equal(nomSignal.aborted, true, 'Nominatim must be aborted on caller abort');
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('raceGeoWithSpeculativeFallback aborts speculative fetch and never renders it when GPS resolves inside grace window', async () => {
  let speculativeSignal = null;
  let speculativeStartedAt = 0;
  let geoStartedAt = 0;
  let speculativeRendered = false;
  let geoResolvedPos = null;

  const { done } = raceGeoWithSpeculativeFallback({
    graceMs: 80,
    requestPosition: async () => {
      geoStartedAt = Date.now();
      await delay(20);
      return { ok: true, lat: -34.61, lon: -58.37 };
    },
    fetchFallbackWeather: async (signal) => {
      speculativeSignal = signal;
      speculativeStartedAt = Date.now();
      await abortableDelay(10, signal);
      return { current: { temp: 22 }, daily: [], hourly: [] };
    },
    onSpeculativeReady: () => {
      speculativeRendered = true;
    },
    onGeoResolved: (pos) => {
      geoResolvedPos = pos;
    },
  });

  const outcome = await done;
  await delay(100);

  assert.equal(outcome.status, 'geo');
  assert.equal(outcome.speculativeApplied, false);
  assert.ok(Math.abs(speculativeStartedAt - geoStartedAt) < 25, 'speculative fetch and geo must start concurrently');
  assert.equal(speculativeSignal?.aborted, true, 'speculative fetch must be aborted when GPS resolves inside grace');
  assert.equal(speculativeRendered, false, 'speculative weather must never render when GPS resolves inside grace');
  assert.deepEqual(geoResolvedPos, { ok: true, lat: -34.61, lon: -58.37 });
});

test('raceGeoWithSpeculativeFallback renders speculative weather after grace window and upgrades when GPS resolves later', async () => {
  const events = [];
  const fakeFallbackWeather = { current: { temp: 19 }, daily: [], hourly: [] };

  const { done } = raceGeoWithSpeculativeFallback({
    graceMs: 40,
    requestPosition: async () => {
      await delay(110);
      return { ok: true, lat: -31.41, lon: -64.18 };
    },
    fetchFallbackWeather: async (signal) => {
      await abortableDelay(10, signal);
      return fakeFallbackWeather;
    },
    onSpeculativeReady: (weather) => {
      events.push({ type: 'speculative', temp: weather.current.temp });
    },
    onGeoResolved: (pos, { speculativeApplied }) => {
      events.push({ type: 'geo', lat: pos.lat, speculativeApplied });
    },
  });

  const outcome = await done;

  assert.equal(outcome.status, 'geo');
  assert.equal(outcome.speculativeApplied, true);
  assert.deepEqual(events, [
    { type: 'speculative', temp: 19 },
    { type: 'geo', lat: -31.41, speculativeApplied: true },
  ]);
});

test('raceGeoWithSpeculativeFallback never overwrites manual city selection when requestSeq changes', async () => {
  let seq = 1;
  const events = [];

  const { speculativeAbort, done } = raceGeoWithSpeculativeFallback({
    graceMs: 40,
    isCurrent: () => seq === 1,
    requestPosition: async () => {
      await delay(100);
      return { ok: true, lat: -31.41, lon: -64.18 };
    },
    fetchFallbackWeather: async (signal) => {
      await abortableDelay(15, signal);
      return { current: { temp: 20 }, daily: [], hourly: [] };
    },
    onSpeculativeReady: () => {
      events.push('speculative');
    },
    onGeoResolved: () => {
      events.push('geo');
    },
  });

  // Simulate user picking a manual city at 20 ms (before grace window & before GPS)
  await delay(20);
  seq = 2;
  speculativeAbort.abort();

  const outcome = await done;
  assert.equal(outcome.status, 'superseded');
  assert.deepEqual(events, []);
});

test('raceGeoWithSpeculativeFallback reuses in-flight speculative fetch when GPS fails before grace window', async () => {
  let fetchCount = 0;
  const events = [];

  const { done } = raceGeoWithSpeculativeFallback({
    graceMs: 120,
    requestPosition: async () => {
      await delay(15);
      return { ok: false, reason: 'denied' };
    },
    fetchFallbackWeather: async (signal) => {
      fetchCount += 1;
      await abortableDelay(40, signal);
      return { current: { temp: 25 }, daily: [], hourly: [] };
    },
    onSpeculativeReady: (weather, { geoFailed }) => {
      events.push({ type: 'speculative', temp: weather.current.temp, geoFailed });
    },
    onGeoFailed: async (pos, { speculativeApplied, waitForSpeculative }) => {
      events.push({ type: 'geoFailed', reason: pos.reason, speculativeApplied });
      if (!speculativeApplied) {
        await waitForSpeculative();
      }
    },
  });

  const outcome = await done;
  assert.equal(outcome.status, 'fallback');
  assert.equal(fetchCount, 1, 'must reuse speculative fetch instead of firing a duplicate fetch');
  assert.deepEqual(events, [
    { type: 'geoFailed', reason: 'denied', speculativeApplied: false },
    { type: 'speculative', temp: 25, geoFailed: true },
  ]);
});

test('default timing constants and js/app.js wiring satisfy startup and geocoding contracts', () => {
  assert.equal(GEO_GRACE_MS, 500);
  assert.equal(REVERSE_GEOCODE_HEDGE_MS, 800);
  assert.ok(REVERSE_GEOCODE_TIMEOUT_MS > REVERSE_GEOCODE_HEDGE_MS);

  const appJs = fs.readFileSync(path.join(REPO_ROOT, 'js/app.js'), 'utf8');

  // fetchGeoWeatherAndLabel forwards signal to reverseGeocode and has no 250 ms Promise.race wait
  const fetchGeoMatch = appJs.match(/async function fetchGeoWeatherAndLabel[\s\S]*?\n\}/);
  assert.ok(fetchGeoMatch, 'fetchGeoWeatherAndLabel must exist in js/app.js');
  assert.match(
    fetchGeoMatch[0],
    /reverseGeocode\(\s*pos\.lat\s*,\s*pos\.lon\s*,\s*\{\s*signal\s*\}\s*\)/,
    'fetchGeoWeatherAndLabel must forward caller signal to reverseGeocode',
  );
  assert.doesNotMatch(
    fetchGeoMatch[0],
    /Promise\.race|250/,
    'fetchGeoWeatherAndLabel must not pause with a 250 ms Promise.race wait',
  );

  // detectUserLocation uses raceGeoWithSpeculativeFallback on first visit and preserves triggeredByUser flow
  assert.match(
    appJs,
    /raceGeoWithSpeculativeFallback\(/,
    'js/app.js must wire raceGeoWithSpeculativeFallback for first-visit startup',
  );
  assert.match(
    appJs,
    /timeout:\s*triggeredByUser\s*\?\s*9000\s*:\s*7000/,
    'detectUserLocation must preserve explicit triggeredByUser timeout behavior',
  );
});
