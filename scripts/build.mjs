import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import esbuild from 'esbuild';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '..');
const DIST_DIR = path.join(REPO_ROOT, 'dist');
const DIST_ASSETS_DIR = path.join(DIST_DIR, 'assets');

const STATIC_SHELL_ASSETS = [
  './',
  './index.html',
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

const cssAssetUrlPlugin = {
  name: 'rewrite-css-asset-urls',
  setup(buildApi) {
    buildApi.onResolve({ filter: /^\.\/assets\// }, (args) => {
      if (args.kind === 'url-token') {
        return {
          path: args.path.replace(/^\.\/assets\//, './'),
          external: true,
        };
      }
      return undefined;
    });
  },
};

function findPrimaryOutput(metafile, expectedExt) {
  const outputs = Object.keys(metafile.outputs).filter((file) => file.endsWith(expectedExt));
  if (outputs.length !== 1) {
    throw new Error(`Expected 1 ${expectedExt} bundle output, found ${outputs.length}: ${outputs.join(', ')}`);
  }
  const absPath = path.resolve(REPO_ROOT, outputs[0]);
  const relFromDist = path.relative(DIST_DIR, absPath).split(path.sep).join('/');
  return `./${relFromDist}`;
}

export function validateStructuredData(html) {
  const blocks = [];
  for (const m of html.matchAll(/<script\b([^>]*)>([\s\S]*?)<\/script>/gi)) {
    if (/\btype\s*=\s*["']application\/ld\+json["']/i.test(m[1])) {
      blocks.push(m[2]);
    }
  }
  if (blocks.length === 0) {
    throw new Error('dist/index.html is missing application/ld+json structured data');
  }

  const entities = [];
  for (let i = 0; i < blocks.length; i += 1) {
    let parsed;
    try {
      parsed = JSON.parse(blocks[i]);
    } catch (err) {
      throw new Error(`Invalid JSON-LD block #${i + 1} in dist/index.html: ${err.message}`);
    }
    const items = Array.isArray(parsed) ? parsed : [parsed];
    for (const entity of items) {
      if (!entity || typeof entity !== 'object') {
        throw new Error(`Non-object JSON-LD entry in block #${i + 1} of dist/index.html`);
      }
      if (typeof entity['@context'] !== 'string' || !/schema\.org/i.test(entity['@context'])) {
        throw new Error(`Missing or invalid @context in JSON-LD block #${i + 1} of dist/index.html`);
      }
      if (!entity['@type']) {
        throw new Error(`Missing @type in JSON-LD block #${i + 1} of dist/index.html`);
      }
      entities.push(entity);
    }
  }

  const hasType = (entity, target) =>
    entity['@type'] === target || (Array.isArray(entity['@type']) && entity['@type'].includes(target));

  if (!entities.some((e) => hasType(e, 'WebApplication'))) {
    throw new Error('dist/index.html is missing WebApplication JSON-LD');
  }

  const breadcrumbs = entities.filter((e) => hasType(e, 'BreadcrumbList'));
  if (breadcrumbs.length === 0) {
    throw new Error('dist/index.html is missing BreadcrumbList JSON-LD');
  }

  const validBreadcrumb = breadcrumbs.some((bc) => {
    const list = bc.itemListElement;
    if (!Array.isArray(list) || list.length < 2) return false;
    return list.every(
      (entry, idx) =>
        entry &&
        typeof entry === 'object' &&
        entry['@type'] === 'ListItem' &&
        entry.position === idx + 1 &&
        typeof entry.name === 'string' &&
        entry.name.trim().length > 0 &&
        typeof entry.item === 'string' &&
        entry.item.startsWith('https://brusan.ar/'),
    );
  });

  if (!validBreadcrumb) {
    throw new Error('dist/index.html has invalid BreadcrumbList JSON-LD (expected >= 2 ListItem entries with https://brusan.ar/ URLs)');
  }
}

export async function build() {
  fs.rmSync(DIST_DIR, { recursive: true, force: true });
  fs.mkdirSync(DIST_ASSETS_DIR, { recursive: true });

  // Copy static directories and root metadata files into dist/
  fs.cpSync(path.join(REPO_ROOT, 'assets'), DIST_ASSETS_DIR, { recursive: true });
  for (const staticFile of ['manifest.webmanifest', '404.html', '_headers']) {
    fs.copyFileSync(path.join(REPO_ROOT, staticFile), path.join(DIST_DIR, staticFile));
  }

  // Bundle and minify JS and CSS into dist/assets/ with content hashes
  const [jsResult, cssResult] = await Promise.all([
    esbuild.build({
      absWorkingDir: REPO_ROOT,
      entryPoints: ['js/app.js'],
      bundle: true,
      minify: true,
      format: 'esm',
      target: ['es2022'],
      outdir: 'dist/assets',
      entryNames: '[name].[hash]',
      metafile: true,
    }),
    esbuild.build({
      absWorkingDir: REPO_ROOT,
      entryPoints: ['styles.css'],
      bundle: true,
      minify: true,
      outdir: 'dist/assets',
      entryNames: '[name].[hash]',
      plugins: [cssAssetUrlPlugin],
      metafile: true,
    }),
  ]);

  const jsBundleRel = findPrimaryOutput(jsResult.metafile, '.js');
  const cssBundleRel = findPrimaryOutput(cssResult.metafile, '.css');

  // Rewrite dist/index.html to point to content-hashed bundles
  const srcHtml = fs.readFileSync(path.join(REPO_ROOT, 'index.html'), 'utf8');
  const distHtml = srcHtml
    .replace(
      /<link\s+rel="stylesheet"\s+href="\.\/styles\.css(?:\?[^"]*)?">/,
      `<link rel="stylesheet" href="${cssBundleRel}">`,
    )
    .replace(
      /<script\s+type="module"\s+src="\.\/js\/app\.js(?:\?[^"]*)?"><\/script>/,
      `<script type="module" src="${jsBundleRel}"></script>`,
    );

  if (!distHtml.includes(cssBundleRel) || !distHtml.includes(jsBundleRel)) {
    throw new Error('Failed to rewrite index.html bundle references');
  }
  validateStructuredData(distHtml);
  fs.writeFileSync(path.join(DIST_DIR, 'index.html'), distHtml, 'utf8');

  // Compute deterministic build hash for Service Worker cache version
  const manifestRaw = fs.readFileSync(path.join(REPO_ROOT, 'manifest.webmanifest'), 'utf8');
  const buildHash = crypto
    .createHash('sha256')
    .update(cssBundleRel)
    .update('\n')
    .update(jsBundleRel)
    .update('\n')
    .update(distHtml)
    .update('\n')
    .update(manifestRaw)
    .digest('hex')
    .slice(0, 8);

  const cacheName = `moodtime-shell-${buildHash}`;
  const shellPaths = [
    STATIC_SHELL_ASSETS[0],
    STATIC_SHELL_ASSETS[1],
    cssBundleRel,
    jsBundleRel,
    ...STATIC_SHELL_ASSETS.slice(2),
  ];

  // Generate dist/sw.js with build-hash cache name and hashed precache entries
  const srcSw = fs.readFileSync(path.join(REPO_ROOT, 'sw.js'), 'utf8');
  const shellPathsBlock = `const SHELL_PATHS = [\n${shellPaths.map((p) => `  '${p}',`).join('\n')}\n];`;
  const distSw = srcSw
    .replace(/const CACHE_NAME = '[^']+';/, `const CACHE_NAME = '${cacheName}';`)
    .replace(/const SHELL_PATHS = \[[\s\S]*?\];/, shellPathsBlock);

  if (!distSw.includes(cacheName) || !distSw.includes(jsBundleRel) || !distSw.includes(cssBundleRel)) {
    throw new Error('Failed to rewrite sw.js cache name or SHELL_PATHS');
  }
  fs.writeFileSync(path.join(DIST_DIR, 'sw.js'), distSw, 'utf8');

  return {
    distDir: DIST_DIR,
    jsBundleRel,
    cssBundleRel,
    buildHash,
    cacheName,
    shellPaths,
  };
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const result = await build();
  console.log(`Built Moodtime (${result.buildHash}):`);
  console.log(`  CSS: ${result.cssBundleRel}`);
  console.log(`  JS:  ${result.jsBundleRel}`);
  console.log(`  SW:  ${result.cacheName}`);
}
