# Moodtime · Estados del Tiempo

Web app progresiva (PWA) de [BRUSAN](https://brusan.ar/) que traduce el clima en tiempo real en 10 escenas atmosféricas animadas bajo el sistema visual Arena & Silicio v1.2.

- **Producción:** [brusan.ar/moodtime/](https://brusan.ar/moodtime/)
- **Preview independiente:** `moodtime.pages.dev` (servida vía proxy en `brusan.ar/moodtime/`)
- **Datos meteorológicos:** Open-Meteo y geocodificación inversa de BigDataCloud

## Desarrollo local

```bash
python3 -m http.server 4173
```

Abrí `http://localhost:4173/`.

## Tests

```bash
node --test tests/stages.test.mjs
```
