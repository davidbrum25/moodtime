# Guía de publicación en Apple App Store — Moodtime (`ar.brusan.moodtime`)

> **Bundle ID:** `ar.brusan.moodtime` · **Widget Bundle ID:** `ar.brusan.moodtime.MoodtimeWidget`
> **App Group:** `group.ar.brusan.moodtime` · **iOS mínimo:** `15.0`
> **Versión inicial:** `1.0.0` (build `1`) · **Contacto / App Review:** `info.brusan@gmail.com`
> **Política de privacidad:** `https://brusan.ar/moodtime/privacy/`

---

## 1. Enrollment en Apple Developer Program

1. Registrarse en el [Apple Developer Program](https://developer.apple.com/programs/) (USD 99/año, persona física o entidad legal BRUSAN).
2. Una vez aprobada la membresía, entrar a [Apple Developer → Membership details](https://developer.apple.com/account) y anotar el **Team ID** de 10 caracteres (ej. `A1B2C3D4E5`).

---

## 2. Reemplazar `APPLE_TEAM_ID` en el proyecto y en `brusan.ar`

1. **En `moodtime/mobile/ios/`:**
   - Reemplazar el placeholder `$(APPLE_TEAM_ID)` en Xcode (**Runner → Signing & Capabilities → Team** y **MoodtimeWidget → Signing & Capabilities → Team**), o definir `APPLE_TEAM_ID=<TU_TEAM_ID>` en `mobile/ios/Flutter/Release.xcconfig` / variables de entorno de CI.
2. **En `brusan-web/public/.well-known/apple-app-site-association`:**
   - Reemplazar `APPLE_TEAM_ID` por el Team ID real de 10 caracteres:
     ```json
     "appIDs": ["<TU_TEAM_ID>.ar.brusan.moodtime"]
     ```
   - Desplegar `brusan-web` y comprobar que `https://brusan.ar/.well-known/apple-app-site-association` responde HTTP `200` con `Content-Type: application/json; charset=utf-8` (sin extensión `.json` ni redirecciones).
   - Validar Universal Links desde un iPhone real con `brusan.ar/moodtime/` una vez instalada la app por TestFlight.

---

## 3. Identifiers, App Group y firma de `MoodtimeWidget`

En [Apple Developer → Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list):

1. **Crear App Group:**
   - Description: `Moodtime Shared Data`
   - Identifier: `group.ar.brusan.moodtime`
2. **Crear / verificar App ID de la app principal:**
   - Bundle ID: `ar.brusan.moodtime` (Explicit)
   - Capabilities habilitadas:
     - **App Groups** → marcar `group.ar.brusan.moodtime`
     - **Associated Domains** (para `applinks:brusan.ar`)
     - *(Background Fetch / BGTaskScheduler no requiere entitlement adicional, ya está en `Info.plist`)*
3. **Crear App ID de la extensión WidgetKit:**
   - Bundle ID: `ar.brusan.moodtime.MoodtimeWidget` (Explicit)
   - Capabilities habilitadas:
     - **App Groups** → marcar `group.ar.brusan.moodtime`
4. **Vincular target `MoodtimeWidget` en Xcode (si aún no está enlazado en `project.pbxproj`):**
   - Abrir `mobile/ios/Runner.xcworkspace` en Xcode (macOS).
   - *File → New → Target → Widget Extension* → Name: `MoodtimeWidget`, Bundle ID: `ar.brusan.moodtime.MoodtimeWidget`, sin *Live Activity* ni *Configuration Intent*.
   - Reemplazar los archivos generados por los archivos ya preparados en `mobile/ios/MoodtimeWidget/` (`MoodtimeWidget.swift`, `MoodtimeWidgetBundle.swift`, `Info.plist`, `MoodtimeWidget.entitlements`).
   - Verificar **Deployment Target = 15.0** en ambos targets (`Runner` y `MoodtimeWidget`) y en **Signing & Capabilities** comprobar que ambos compartan el App Group `group.ar.brusan.moodtime` y el mismo `Team`.
   - En el target `Runner`, confirmar que `PrivacyInfo.xcprivacy` y `Runner.entitlements` estén incluidos en *Build Phases → Copy Bundle Resources* / *Build Settings*.
5. **Validar iconos opacos RGB:**
   - Todos los PNGs de `mobile/ios/Runner/Assets.xcassets/AppIcon.appiconset/` y `store/graphics/app-icon-1024x1024.png` deben estar en modo **RGB sin canal alfa** (`App Store` rechaza iconos con transparencia).

---

## 4. Secretos de GitHub Actions (`.github/workflows/mobile-release.yml`)

El job `ios-release` en `macos-15` compila `--no-codesign` si faltan secretos, y genera un `.ipa` firmado + subida a TestFlight cuando cargás estos secrets en **GitHub → Settings → Secrets and variables → Actions**:

| Secret | Cómo obtenerlo |
| :--- | :--- |
| `APPLE_TEAM_ID` | Team ID de 10 caracteres en Apple Developer Account. |
| `APP_STORE_CONNECT_API_KEY_ID` | Key ID en *App Store Connect → Users and Access → Integrations → App Store Connect API* (rol *App Manager*). |
| `APP_STORE_CONNECT_ISSUER_ID` | Issuer ID en la misma pantalla. |
| `APP_STORE_CONNECT_API_KEY_P8` | Contenido completo del archivo `AuthKey_XXXXXX.p8` (se descarga una sola vez). |
| `IOS_CERT_P12_BASE64` | Certificado *Apple Distribution* exportado como `.p12` y codificado: `base64 -i dist.p12 \| tr -d '\n'`. |
| `IOS_CERT_PASSWORD` | Contraseña definida al exportar el `.p12`. |
| `IOS_PROVISIONING_PROFILE_BASE64` | Provisioning Profile *App Store* de `ar.brusan.moodtime` codificado en base64. *(Nota: si `MoodtimeWidget` está enlazado como target en `project.pbxproj`, agregá también su provisioning profile `ar.brusan.moodtime.MoodtimeWidget` al workflow o usá Automatic Signing con la App Store Connect API key.)* |

---

## 5. Crear la app en App Store Connect

1. Entrar a [App Store Connect](https://appstoreconnect.apple.com/) → **Apps → + → New App**:
   - **Platforms:** `iOS`
   - **Name:** `Moodtime` (en la ficha podés usar `Moodtime: Clima Editorial` / `Moodtime: Editorial Weather`)
   - **Primary Language:** `Spanish (Mexico)` o `Spanish (Spain)` (agregar luego `English (U.S.)`)
   - **Bundle ID:** `ar.brusan.moodtime`
   - **SKU:** `brusan-moodtime-ios-001`
   - **User Access:** `Full Access`
2. **Pricing and Availability:** `Free` (`USD 0.00`), disponible en todos los países/regiones.
3. **App Privacy:** completar exactamente según [`store/app-store/app-privacy.md`](../app-store/app-privacy.md) (solo *Coarse Location* y *Precise Location*, *App Functionality*, *Not linked*, *Not tracking*).
4. **Age Rating:** responder `None` en todas las categorías sensibles → resultado `4+`.

---

## 6. Subir metadatos y capturas (iPhone 6.9" & iPad 13")

Copiar los textos verificados desde:
- **Español (`es-MX` / `es-ES`):** [`store/app-store/listing-es.md`](../app-store/listing-es.md)
- **Inglés (`en-US`):** [`store/app-store/listing-en.md`](../app-store/listing-en.md)

Capturas listas tras ejecutar `generate_store_assets.py --compose`:
- **iPhone 6.9" (`1320×2868` RGB sin alfa):** `store/screenshots/ios/iphone-6.9/{es,en}/01..08.png`
- **iPad 13" (`2064×2752` RGB sin alfa):** `store/screenshots/ios/ipad-13/{es,en}/01..08.png`
- **Copyright:** `© 2026 BRUSAN`
- **Support / Marketing URL:** `https://brusan.ar/moodtime/`
- **Privacy Policy URL:** `https://brusan.ar/moodtime/privacy/`

---

## 7. TestFlight y validación en dispositivo real

1. Subir el build firmado via Xcode Organizer (`Product → Archive → Distribute App → App Store Connect`) o mediante GitHub Actions (`mobile-release.yml` en tag `v1.0.0`).
2. Responder **Export Compliance** en TestFlight → **No** (*uses standard OS HTTPS/TLS only*; ver `app-privacy.md` §5).
3. Instalar en un iPhone físico con TestFlight y verificar:
   - Splash `#121110` sin destello blanco.
   - Permiso GPS opcional + búsqueda manual de ciudad.
   - **Sensor Lab:** barómetro (`CMAltimeter`), brújula (`CLLocationManager`), paralaje (`CMMotionManager`).
   - **Moodtime Sky Camera:** cámara en vivo, foto de galería, 3 estilos, formatos 9:16 / 4:5 / 1:1, guardado en Fotos y Share Sheet.
   - **WidgetKit:** agregar `MoodtimeWidget` (small, medium y Lock Screen rectangular) y confirmar actualización desde la app principal vía `group.ar.brusan.moodtime`.
   - **Alertas locales:** enviar notificación de prueba desde Ajustes.
   - **Universal Link:** abrir `https://brusan.ar/moodtime/` y `moodtime://stage/tormenta`.

---

## 8. App Review y lanzamiento

1. En la versión `1.0.0` de App Store Connect, seleccionar el build probado en TestFlight.
2. En **App Review Information**:
   - **Sign-in required:** **desmarcado** (app sin login).
   - **Contact:** David Brum · `info.brusan@gmail.com`.
   - **Notes:** pegar el bloque **App Review Notes** de `listing-en.md` (explica ubicación, cámara/fototeca 100% local, barómetro/movimiento y qué esperar en simulador).
3. En **Version Release:** elegir *Automatically release this version* o *Manually release*.
4. Pulsar **Add for Review → Submit to App Review** (revisión típica: 24–48 horas).
5. **Post-lanzamiento:**
   - Publicar el enlace de App Store en `https://brusan.ar/moodtime/`.
   - Activar alertas de fallos en App Store Connect / Xcode Organizer.
