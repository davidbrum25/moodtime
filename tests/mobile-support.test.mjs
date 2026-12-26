import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { build } from '../scripts/build.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '..');
const PRIVACY_PATH = path.join(REPO_ROOT, 'privacy', 'index.html');

test('privacy/index.html exists and is strictly CSP-safe (no script tags or inline event handlers)', () => {
  assert.ok(fs.existsSync(PRIVACY_PATH), 'privacy/index.html must exist');
  const html = fs.readFileSync(PRIVACY_PATH, 'utf8');

  assert.doesNotMatch(html, /<script\b/i, 'privacy/index.html must not contain <script> tags');
  assert.doesNotMatch(html, /\bon[a-z]+\s*=/i, 'privacy/index.html must not contain inline event handlers (onload=, onclick=, etc.)');
  assert.doesNotMatch(html, /\bstyle\s*=/i, 'privacy/index.html must keep styles inside <style>, without inline style= attributes');
  assert.match(
    html,
    /<link\s+rel="stylesheet"\s+href="https:\/\/fonts\.googleapis\.com\/css2\?[^"]*Outfit[^"]*Plus\+Jakarta\+Sans[^"]*display=swap">/,
    'privacy/index.html must load Outfit and Plus Jakarta Sans via Google Fonts stylesheet with display=swap',
  );
});

test('privacy/index.html follows Arena & Silicio v1.2 tokens and strict 0px container radius', () => {
  const html = fs.readFileSync(PRIVACY_PATH, 'utf8');

  for (const token of ['#121110', '#24201B', '#F4F1EA', '#D4A359', '#2589BD']) {
    assert.ok(html.includes(token), `privacy/index.html must include Arena & Silicio token ${token}`);
  }
  assert.match(html, /--radius-card:\s*0\b/, 'container radius must be strictly 0px');
  assert.match(html, /<link\s+rel="canonical"\s+href="https:\/\/brusan\.ar\/moodtime\/privacy\/">/, 'canonical URL must point to https://brusan.ar/moodtime/privacy/');
  assert.match(html, /<meta\s+property="og:url"\s+content="https:\/\/brusan\.ar\/moodtime\/privacy\/">/);
  assert.match(html, /<meta\s+property="og:title"\s+content="[^"]+">/);
  assert.match(html, /<meta\s+property="og:description"\s+content="[^"]+">/);
  assert.match(html, /<meta\s+property="og:image"\s+content="https:\/\/brusan\.ar\/assets\/og\/moodtime\.jpg">/);
});

test('privacy/index.html is bilingual (ES + EN) and discloses all required mobile capabilities', () => {
  const html = fs.readFileSync(PRIVACY_PATH, 'utf8');

  assert.match(html, /<html\s+lang="es">/);
  assert.match(html, /<section[^>]*\blang="es"[^>]*>/);
  assert.match(html, /<section[^>]*\blang="en"[^>]*>/);

  for (const required of [
    'ar.brusan.moodtime',
    'David Brum / BRUSAN',
    'info.brusan@gmail.com',
    'mailto:info.brusan@gmail.com',
    'api.open-meteo.com',
    'geocoding-api.open-meteo.com',
    'api.bigdatacloud.net',
    'nominatim.openstreetmap.org',
    'Sky Camera',
    'MediaStore',
    'PHPhotoLibrary',
    'group.ar.brusan.moodtime',
    'WidgetKit',
    'AppWidget',
    'POST_NOTIFICATIONS',
    'WorkManager',
    'BGAppRefreshTask',
    'barómetro',
    'barometer',
    'giroscopio',
    'gyroscope',
    'magnetómetro',
    'magnetometer',
    'lux',
    '26 de diciembre de 2026',
    'December 26, 2026',
  ]) {
    assert.ok(html.includes(required), `privacy/index.html must mention "${required}"`);
  }

  // Ensure both Spanish and English sections explain zero ads/tracking/accounts and zero remote push server
  assert.match(html, /cero anuncios/i);
  assert.match(html, /Zero Ads/);
  assert.match(html, /no advertisements/i);
  assert.match(html, /sin servidor de push/i);
  assert.match(html, /zero remote push notification servers/i);
});

test('build() copies privacy/index.html into dist/privacy/index.html without breaking bundle or SW outputs', async () => {
  const tmpDist = fs.mkdtempSync(path.join(os.tmpdir(), 'moodtime-mobile-build-'));
  try {
    const result = await build({ outDir: tmpDist });
    assert.equal(result.distDir, tmpDist, 'build() must respect outDir override');

    const distPrivacy = path.join(result.distDir, 'privacy', 'index.html');
    assert.ok(fs.existsSync(distPrivacy), 'dist/privacy/index.html must exist after build()');
    const srcContent = fs.readFileSync(PRIVACY_PATH, 'utf8');
    const distContent = fs.readFileSync(distPrivacy, 'utf8');
    assert.equal(distContent, srcContent, 'dist/privacy/index.html must match source privacy/index.html');
    assert.ok(fs.existsSync(path.join(result.distDir, 'index.html')), 'dist/index.html must exist');
    assert.ok(fs.existsSync(path.join(result.distDir, 'sw.js')), 'dist/sw.js must exist');
  } finally {
    fs.rmSync(tmpDist, { recursive: true, force: true });
  }
});
