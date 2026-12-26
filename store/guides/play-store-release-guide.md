# Guía de publicación en Google Play Store — Moodtime (`ar.brusan.moodtime`)

> **Cuenta de Google Play Console:** `info.brusan@gmail.com`
> **Package ID:** `ar.brusan.moodtime` · **Versión inicial:** `1.0.0` (versionCode `1`)
> **Política de privacidad:** `https://brusan.ar/moodtime/privacy/`
> **Web / App Links:** `https://brusan.ar/moodtime/`

---

## 1. Requisitos previos y verificación local

Antes de abrir Play Console, verificá que los artefactos y la web estén listos:

1. **Keystore de subida (`upload key`)** resguardado fuera de Git:
   - Ruta local: `mobile/android/keystore/moodtime-upload.jks` (ignorado en `.gitignore`)
   - Configuración local: `mobile/android/key.properties`
   - **Respaldo obligatorio:** guardá copia cifrada del `.jks` y sus contraseñas en un gestor de contraseñas seguro (nunca subir al repo).
   - **SHA-256 de la upload key (actual):**
     ```text
     3C:E9:3E:58:30:8F:B2:28:9E:2B:0C:E2:02:7B:40:93:C3:AB:16:8C:C1:B4:AE:C6:DB:BC:E3:59:1B:C1:4C:29
     ```
2. **Compilar el Android App Bundle firmado (`.aab`):**
   ```bash
   cd mobile
   flutter pub get
   flutter analyze
   flutter test
   flutter build appbundle --release
   ```
   - Artefacto generado: `mobile/build/app/outputs/bundle/release/app-release.aab`
   - Verificar que `compileSdk = 36` y `targetSdk = 36` (exigido por Google Play en 2025/2026).
3. **Activos gráficos listos en `store/`:**
   - Icono hi-res (`512×512` PNG): `store/graphics/icon-512x512.png`
   - Gráfico destacado (`1024×500` RGB PNG): `store/graphics/feature-graphic-1024x500.png`
   - Capturas teléfono (`1080×1920` RGB PNG, 2 a 8 por idioma): `store/screenshots/android/phone/{es,en}/01..08.png`
   - Capturas tablet (`1920×1200` RGB PNG): `store/screenshots/android/tablet/{es,en}/01..08.png`
4. **Verificar URL pública de privacidad y `assetlinks.json`:**
   - `https://brusan.ar/moodtime/privacy/` debe responder HTTP `200` sin login ni redirección rota.
   - `https://brusan.ar/.well-known/assetlinks.json` debe responder HTTP `200` con `Content-Type: application/json; charset=utf-8`.

---

## 2. Crear la app en Google Play Console (`info.brusan@gmail.com`)

1. Iniciá sesión en [Google Play Console](https://play.google.com/console/) con **`info.brusan@gmail.com`**.
2. Pulsá **Create app** (**Crear aplicación**):
   - **App name:** `Moodtime`
   - **Default language:** `Spanish (Latin America) – es-419` (o `Spanish (Spain) – es-ES`; luego agregá `en-US` en la ficha)
   - **App or game:** `App`
   - **Free or paid:** `Free` *(atención: una app gratuita no puede convertirse en paga más adelante)*
   - Aceptar *Developer Program Policies* y *US export laws*.
3. Pulsá **Create app**.

---

## 3. Completar la ficha de la tienda (**Main store listing**)

Cargá los textos exactos verificados desde:
- **Español (`es-419` / `es-ES`):** [`store/google-play/listing-es.md`](../google-play/listing-es.md)
- **Inglés (`en-US`):** [`store/google-play/listing-en.md`](../google-play/listing-en.md)

Checklist de **Store settings**:
- **App category:** `Weather`
- **Tags (hasta 5):** `Weather`, `Weather forecast`, `Tools`, `Lifestyle`, `Personalization`
- **Email address (público):** `info.brusan@gmail.com`
- **Website:** `https://brusan.ar/moodtime/`
- **External marketing:** opcional (dejar activado).

Subir gráficos:
- **App icon:** `store/graphics/icon-512x512.png`
- **Feature graphic:** `store/graphics/feature-graphic-1024x500.png`
- **Phone screenshots:** `01.png`–`08.png` para cada idioma (`es` y `en`).
- **7-inch & 10-inch tablet screenshots:** `store/screenshots/android/tablet/{es,en}/01..08.png`.

---

## 4. Declaraciones obligatorias (**Policy → App content**)

1. **Privacy policy:** `https://brusan.ar/moodtime/privacy/`
2. **Ads:** **No, my app does not contain ads**.
3. **App access:** **All functionality is available without special access** (sin login ni credenciales).
4. **Content ratings (IARC):** seguir paso a paso [`store/google-play/content-rating.md`](../google-play/content-rating.md) (resultado esperado: `Everyone` / `PEGI 3` / `USK 0` / `L`).
5. **Target audience and content:** `13–15`, `16–17`, `18 and over` (`Could unintentionally appeal to children?` → **No**).
6. **News apps / COVID-19 / Financial / Health / Government apps:** **No**.
7. **Data safety:** seguir exactamente [`store/google-play/data-safety.md`](../google-play/data-safety.md).
   - Solo **Approximate location** y **Precise location** marcadas como *Collected*, *NOT shared*, *Processed ephemerally*, *Optional*, *App functionality only*, *Encrypted in transit*.
   - Fotos/Cámara, Identificadores, Diagnósticos, App activity = **No**.
8. **Advertising ID:** **No** (`Does your app use advertising ID?`).
9. **Permisos sensibles (Location, Camera, Notifications):**
   - No se solicita `ACCESS_BACKGROUND_LOCATION` ni `FOREGROUND_SERVICE` ni `READ_MEDIA_IMAGES` amplio (se usa `MediaStore` para guardar y el selector del sistema / cámara).
   - Si Play Console pregunta por `ACCESS_COARSE_LOCATION` / `ACCESS_FINE_LOCATION`: explicar que se solicita exclusivamente en primer plano cuando el usuario pulsa *Detectar ubicación* para mostrar el pronóstico meteorológico local, y que toda la app funciona buscando ciudades manualmente.
   - Si pregunta por `CAMERA`: explicar que se usa solo en **Moodtime Sky Camera** para superponer datos climáticos en tiempo real con procesamiento 100% local en el dispositivo.
   - `POST_NOTIFICATIONS` se solicita solo en tiempo de ejecución en Android 13+ para alertas meteorológicas locales y resumen matutino opcional (sin FCM/push remoto).

---

## 5. Subir el primer `.aab` y configurar Play App Signing

1. Ir a **Testing → Internal testing** (o **Closed testing**) → **Create new release**.
2. En **App integrity → Play App Signing**, dejar habilitado **Google Play App Signing** (obligatorio para `.aab` nuevos).
3. Subir `mobile/build/app/outputs/bundle/release/app-release.aab`.
   - *Nota:* en **Release notes**, pegar la sección *What's New* de `listing-es.md` y `listing-en.md`.
4. **CRÍTICO — Actualizar `assetlinks.json` con la clave de Play App Signing:**
   - Una vez procesado el `.aab`, ir a **Setup → App integrity → App signing → App signing key certificate**.
   - Copiar el **SHA-256 certificate fingerprint** de la **App signing key** (Google re-firma el APK/AAB final con esa clave, distinta de tu *upload key*!).
   - En el repositorio `brusan-web`, agregar ese segundo fingerprint dentro de `sha256_cert_fingerprints` en `public/.well-known/assetlinks.json` (manteniendo también la *upload key* `3C:E9:3E:...` para builds locales de testing!).
   - Desplegar `brusan-web` y validar App Links en un dispositivo con Android:
     ```bash
     adb shell pm get-app-links ar.brusan.moodtime
     ```
     Debe devolver `brusan.ar: verified`. También podés probar con:
     ```bash
     adb shell am start -a android.intent.action.VIEW -d "https://brusan.ar/moodtime/"
     ```

---

## 6. Requisito de Closed Testing (cuentas personales creadas después de nov 2023)

Si la cuenta `info.brusan@gmail.com` es una **cuenta personal creada después del 13 de noviembre de 2023** (y aún no está habilitada para publicación directa a producción):

- Google exige completar una prueba cerrada (**Closed testing**) con al menos **12 testers suscriptos de forma continua durante 14 días consecutivos** antes de habilitar el botón **Apply for production**.
- Pasos:
  1. En **Testing → Closed testing**, crear un track (ej. `Alpha` / `Closed Beta`), subir el `.aab` y agregar una lista de correos de >= 12 testers reales (mejor 15–20 para tener margen si alguno desinstala).
  2. Enviar el enlace de opt-in a los testers y pedirles que instalen la app, abran **Sky Camera**, **Sensor Lab**, widget y cambien de ciudad al menos un par de veces durante los 14 días.
  3. Al cumplir los 14 días, responder el cuestionario de **Apply for production** (objetivo de prueba, feedback recogido, cambios hechos antes de lanzar) y esperar revisión (~2–7 días).
- *(Si la cuenta `info.brusan@gmail.com` es una cuenta personal antigua previa a nov 2023 o una cuenta de Organización verificada, este gate de 12 testers / 14 días no aplica y podés pasar directo a Producción tras Internal Testing).*

---

## 7. Secretos en GitHub Actions (`.github/workflows/mobile-release.yml`)

Para generar builds firmados automáticamente en CI, cargar en **GitHub → Settings → Secrets and variables → Actions**:

| Secret | Valor |
| :--- | :--- |
| `ANDROID_KEYSTORE_BASE64` | Salida de `base64 -w0 mobile/android/keystore/moodtime-upload.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | Contraseña del keystore |
| `ANDROID_KEY_ALIAS` | Alias de la upload key |
| `ANDROID_KEY_PASSWORD` | Contraseña de la clave |

---

## 8. Rollout a Producción y checklist post-lanzamiento

1. Ir a **Production → Create new release** (o **Promote release** desde Closed Testing).
2. Seleccionar países / regiones (todos los países disponibles).
3. Revisar errores/warnings en el Pre-launch report (Firebase Test Lab de Play Console) — verificar que `MoodtimeWidget`, permisos y dark splash `#121110` pasen sin crashes.
4. Opcional: rollout escalonado (`20%` → `50%` → `100%`) o `100%` directo al ser v1.0.0.
5. Enviar a revisión (**Send changes for review**).
6. **Post-lanzamiento:**
   - Actualizar el enlace de Google Play en `https://brusan.ar/moodtime/`.
   - Monitorear **Android vitals** (crashes/ANR) y reseñas bajo `info.brusan@gmail.com`.
   - Recordar subir `version` / `build` en `mobile/pubspec.yaml` (`1.0.1+2`, etc.) en cada nuevo release.
