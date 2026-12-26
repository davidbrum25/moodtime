import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import esbuild from 'esbuild';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '..');
const DIST_DIR = path.join(REPO_ROOT, 'dist');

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

function findPrimaryOutput(metafile, expectedExt, targetDistDir = DIST_DIR) {
  const outputs = Object.keys(metafile.outputs).filter((file) => file.endsWith(expectedExt));
  if (outputs.length !== 1) {
    throw new Error(`Expected 1 ${expectedExt} bundle output, found ${outputs.length}: ${outputs.join(', ')}`);
  }
  const absPath = path.resolve(REPO_ROOT, outputs[0]);
  const relFromDist = path.relative(targetDistDir, absPath).split(path.sep).join('/');
  return `./${relFromDist}`;
}

export async function build({ outDir = DIST_DIR } = {}) {
  const resolvedDistDir = path.resolve(outDir);
  const resolvedDistAssetsDir = path.join(resolvedDistDir, 'assets');

  fs.rmSync(resolvedDistDir, { recursive: true, force: true });
  fs.mkdirSync(resolvedDistAssetsDir, { recursive: true });

  // Copy static directories and root metadata files into dist/
  fs.cpSync(path.join(REPO_ROOT, 'assets'), resolvedDistAssetsDir, { recursive: true });
  for (const staticFile of ['manifest.webmanifest', '404.html', '_headers']) {
    fs.copyFileSync(path.join(REPO_ROOT, staticFile), path.join(resolvedDistDir, staticFile));
  }
  const privacyDir = path.join(REPO_ROOT, 'privacy');
  if (fs.existsSync(privacyDir)) {
    fs.cpSync(privacyDir, path.join(resolvedDistDir, 'privacy'), { recursive: true });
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
      outdir: resolvedDistAssetsDir,
      entryNames: '[name].[hash]',
      metafile: true,
    }),
    esbuild.build({
      absWorkingDir: REPO_ROOT,
      entryPoints: ['styles.css'],
      bundle: true,
      minify: true,
      outdir: resolvedDistAssetsDir,
      entryNames: '[name].[hash]',
      plugins: [cssAssetUrlPlugin],
      metafile: true,
    }),
  ]);

  const jsBundleRel = findPrimaryOutput(jsResult.metafile, '.js', resolvedDistDir);
  const cssBundleRel = findPrimaryOutput(cssResult.metafile, '.css', resolvedDistDir);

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
  fs.writeFileSync(path.join(resolvedDistDir, 'index.html'), distHtml, 'utf8');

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
  fs.writeFileSync(path.join(resolvedDistDir, 'sw.js'), distSw, 'utf8');

  return {
    distDir: resolvedDistDir,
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
