# Moodtime · Estados del Tiempo

Web app progresiva (PWA) de [BRUSAN](https://brusan.ar/) que traduce el clima en tiempo real en 10 escenas atmosféricas animadas bajo el sistema visual Arena & Silicio v1.2.

- **Producción:** [brusan.ar/moodtime/](https://brusan.ar/moodtime/)
- **Preview independiente:** `moodtime.pages.dev` (servida vía proxy en `brusan.ar/moodtime/`)
- **Datos meteorológicos:** Open-Meteo y geocodificación inversa de BigDataCloud

## Build y desarrollo local

```bash
npm install
npm run build
npm run preview
```

Abrí `http://localhost:4173/`.

El build genera `dist/` con los bundles minificados con content hash en `dist/assets/` (`app.<hash>.js` y `styles.<hash>.css`), además de `dist/index.html`, `dist/sw.js`, `dist/_headers`, `dist/manifest.webmanifest` y los assets estáticos.

## Deploy en Cloudflare Pages

- **Build command:** `npm run build`
- **Build output directory:** `dist`

## Tests

```bash
node --test tests/stages.test.mjs
```
