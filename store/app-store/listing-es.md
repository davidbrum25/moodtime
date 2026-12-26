# Moodtime — Apple App Store Listing (Español · ES)

> **Estado:** Listo para carga en App Store Connect
> **Bundle ID:** `ar.brusan.moodtime` · **Versión inicial:** `1.0.0` (build `1`)

## Metadatos verificados

| Campo | Límite | Longitud exacta | Estado |
| :--- | :---: | :---: | :---: |
| **Name** (Nombre) | 30 | 25 | OK |
| **Subtitle** (Subtítulo) | 30 | 29 | OK |
| **Promotional Text** (Texto promocional) | 170 | 158 | OK |
| **Description** (Descripción) | 4000 | 2705 | OK |
| **Keywords** (Palabras clave) | 100 | 99 | OK |
| **What's New** (`1.0.0`) | 4000 | 390 | OK |

> Los conteos exactos de arriba se validan automáticamente con script Python sobre los bloques `text` de este archivo.
> Las keywords están separadas por coma **sin espacios** después de la coma y sin repetir palabras ya presentes en Name/Subtitle.

## Información de ficha

- **Locales en App Store Connect:** Spanish (Mexico) `es-MX` y/o Spanish (Spain) `es-ES`
- **Categoría primaria:** Weather (Clima)
- **Categoría secundaria (opcional):** Utilities (Utilidades)
- **Precio:** Gratis (`Free` / Tier 0)
- **Age Rating:** `4+` (sin contenido sensible, sin compras, sin chat ni acceso web libre)
- **Copyright:** `© 2026 BRUSAN`
- **Support URL:** `https://brusan.ar/moodtime/`
- **Marketing URL:** `https://brusan.ar/moodtime/`
- **Privacy Policy URL:** `https://brusan.ar/moodtime/privacy/`
- **Correo de contacto para App Review:** `info.brusan@gmail.com`

---

## Name (<= 30 caracteres)

<!-- field:name limit:30 -->
```text
Moodtime: Clima Editorial
```

## Subtitle (<= 30 caracteres)

<!-- field:subtitle limit:30 -->
```text
Escenarios, sensores y cámara
```

## Promotional Text (<= 170 caracteres)

<!-- field:promotional_text limit:170 -->
```text
Clima real en 10 escenarios animados Arena & Silicio. Incluye Sky Camera, barómetro, brújula, widgets y alertas locales. 100% gratis, sin anuncios ni cuentas.
```

## Description (<= 4000 caracteres)

<!-- field:description limit:4000 -->
```text
Moodtime traduce el clima en tiempo real en una experiencia atmosférica editorial diseñada bajo el sistema visual Arena & Silicio de BRUSAN. Sin ruido, sin anuncios, sin cuentas y sin rastreo.

Cada condición del cielo cobra vida con alto contraste, tipografía arquitectónica y telemetría precisa para que consultar el pronóstico sea un gesto calmo y directo.

10 ESCENARIOS ATMOSFÉRICOS ANIMADOS
Desde Amanecer sereno hasta Tormenta eléctrica, Día despejado, Nubes dispersas, Cielo cubierto, Niebla densa, Lluvia constante, Nevada intensa, Viento fuerte y Noche despejada. Cada escenario adapta color, luz, partículas y composición al clima real de tu ubicación o de cualquier ciudad del mundo.

PRONÓSTICO CLARO Y COMPLETO
• Carrusel interactivo de 7 días con cambio de escenario por jornada.
• Línea de tiempo de 24 horas con temperatura y probabilidad de lluvia.
• Cuadrícula atmosférica completa: sensación térmica, viento y ráfagas, humedad, índice UV, visibilidad, presión atmosférica, amanecer y atardecer.
• Brief editorial automático que resume cada jornada en una frase clara.
• Cambio instantáneo entre °C / °F y modo bilingüe español / inglés.

SENSORES REALES DEL IPHONE
• Barómetro en vivo con presión en hPa, tendencia (subiendo, estable o bajando), delta frente al nivel del mar y altitud estimada (en modelos con barómetro).
• Giroscopio con paralaje 3D sutil en cada escenario (activable o pausable).
• Brújula magnética en vivo con dirección del viento y acimut solar.

MOODTIME SKY CAMERA
Encuadrá el cielo frente a vos o elegí una foto de tu fototeca y superponé telemetría climática real en tiempo real:
• 3 estilos editoriales Arena & Silicio.
• Formatos 9:16 (Stories y estados), 4:5 (feed) y 1:1 (cuadrado).
• Guardado directo en Fotos o envío rápido a Stories, WhatsApp y más apps.
• Procesamiento 100% en el dispositivo: tus imágenes nunca se suben a servidores externos.

PÓSTERS, WIDGETS Y ALERTAS LOCALES
• Generá pósters climáticos editoriales en PNG para compartir.
• Widgets nativos WidgetKit en tu pantalla de inicio y pantalla de bloqueo (small, medium y rectangular).
• Alertas locales on-device de tormenta, lluvia intensa, índice UV alto y resumen matutino diario configurable.
• Frase diaria del manifiesto BRUSAN.

PRIVACIDAD Y FUNCIONAMIENTO OFFLINE
• Caché offline para consultar tu último pronóstico sin conexión.
• Ciudades favoritas, recientes y ubicación GPS bajo demanda.
• Datos meteorológicos de Open-Meteo; geocodificación inversa con BigDataCloud y respaldo Nominatim.
• 100% gratuita. Cero anuncios. Cero rastreo. Cero registro de cuentas.

Soporte: info.brusan@gmail.com
Web: https://brusan.ar/moodtime/
Privacidad: https://brusan.ar/moodtime/privacy/
```

## Keywords (<= 100 caracteres, sin espacios tras comas)

<!-- field:keywords limit:100 -->
```text
tiempo,pronostico,barometro,brujula,atmosferico,lluvia,tormenta,uv,viento,widgets,minimalista,nubes
```

## What's New — v1.0.0 (<= 4000 caracteres)

<!-- field:whats_new limit:4000 -->
```text
Lanzamiento inicial de Moodtime para iOS:
• 10 escenarios atmosféricos animados con estética Arena & Silicio.
• Carrusel de 7 días, línea de 24 horas y grilla atmosférica completa.
• Moodtime Sky Camera con 3 estilos y exportación 9:16, 4:5 y 1:1.
• Sensores reales: barómetro, giroscopio 3D y brújula solar/viento.
• Widgets nativos WidgetKit, pósters PNG, alertas locales y caché offline.
```

---

## App Review Notes (Notas para el equipo de revisión de Apple)

```text
Moodtime is a 100% free, ad-free, account-free editorial weather app by BRUSAN. No sign-in credentials are required.

Permissions & Hardware Usage:
1. Location When In Use (NSLocationWhenInUseUsageDescription): Optional. Only requested when the user taps the GPS button to load live weather for their current location. Manual city search and quick-pick cities (including default city Gualeguaychú, Argentina) work fully without granting location access. Coordinates are sent transiently via HTTPS to Open-Meteo (weather) and BigDataCloud / Nominatim (reverse geocoding) and are never linked to any user identity.
2. Camera & Photo Library (NSCameraUsageDescription, NSPhotoLibraryUsageDescription, NSPhotoLibraryAddUsageDescription): Used solely by Moodtime Sky Camera to capture or pick a photo and composite a local Arena & Silicio weather telemetry overlay on-device, then save PNG exports to Photos or share via the iOS share sheet. No photos are uploaded anywhere.
3. Motion / Barometer (NSMotionUsageDescription): Used locally in memory to read relative pressure/barometer (CMAltimeter, where available) for pressure trend & altitude estimates, plus device attitude (CMMotionManager) for subtle optional 3D stage parallax. Stops immediately when backgrounded.
4. Notifications (local only): Scheduled strictly on-device via UNUserNotificationCenter (storm, heavy rain, UV, and optional daily morning brief). There is no remote push server.
5. Background App Refresh (BGAppRefreshTask): Refreshes the latest weather data for the saved city to keep the MoodtimeWidget WidgetKit extension up to date.

Demo Tips for Reviewers:
- Tap any city or search in the Cities sheet to test live forecasts immediately without GPS.
- Switch between all 10 atmospheric stages from the stage selector / preview strip.
- Open Sensor Lab to inspect live compass, gyroscope parallax, and barometer telemetry (note: barometer & compass gracefully show simulated/unavailable status on simulators without hardware sensors).
- Open Sky Camera to try gallery overlay export (or live camera on a physical iPhone).
- Toggle language (ES/EN) and temperature unit (°C/°F) in Settings.

Contact: info.brusan@gmail.com
```
