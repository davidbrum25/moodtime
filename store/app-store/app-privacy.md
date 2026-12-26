# Apple App Store Connect — App Privacy Nutrition Labels (`ar.brusan.moodtime`)

> Respuestas exactas para **App Store Connect → App Privacy**, estrictamente alineadas con `mobile/ios/Runner/PrivacyInfo.xcprivacy`.
> **Política de privacidad pública:** `https://brusan.ar/moodtime/privacy/`
> **Contacto de privacidad:** `info.brusan@gmail.com`

---

## 1. Pregunta inicial

- **Do you or your third-party partners collect data from this app?** → **Yes**
  - *(Debido a las coordenadas geográficas enviadas vía HTTPS a Open-Meteo / BigDataCloud / Nominatim cuando el usuario solicita el clima o activa la ubicación actual.)*

---

## 2. Data Types declarados (coincidencia exacta con `PrivacyInfo.xcprivacy`)

Solo marcar **Location** → **Coarse Location** y **Precise Location**. Todos los demás tipos permanecen **desmarcados**.

| App Store Data Type | Clave `PrivacyInfo.xcprivacy` | Collected? | Purpose | Linked to User? | Used for Tracking? |
| :--- | :--- | :---: | :--- | :---: | :---: |
| **Precise Location** | `NSPrivacyCollectedDataTypePreciseLocation` | **Yes** | **App Functionality** | **No** (`false`) | **No** (`false`) |
| **Coarse Location** | `NSPrivacyCollectedDataTypeCoarseLocation` | **Yes** | **App Functionality** | **No** (`false`) | **No** (`false`) |

### Respuestas de seguimiento en App Store Connect (para ambos tipos de Location)

1. **Are the precise/coarse location data collected from this app linked to the user's identity?** → **No**
   - No hay cuentas, ni IDs de usuario, ni cookies, ni correlación entre solicitudes.
2. **Do you or your third-party partners use precise/coarse location for tracking purposes?** → **No**
   - Cero IDFA, cero SDKs de publicidad, cero broker de datos. No se requiere prompt **ATT** (`AppTrackingTransparency`).
3. **Purposes:** Marcar **únicamente** **App Functionality** (entregar pronóstico meteorológico y nombre de ciudad).

---

## 3. Categorías NO recolectadas (todas desmarcadas)

| Categoría Apple | Estado | Justificación |
| :--- | :---: | :--- |
| Contact Info (Name, Email, Phone, Physical Address) | **No** | Sin cuentas ni formularios. |
| Health & Fitness | **No** | No usa HealthKit. |
| Financial Info | **No** | App 100% gratuita sin compras ni suscripciones. |
| Sensitive Info | **No** | — |
| Contacts | **No** | — |
| User Content (Photos or Videos, Audio, Customer Support, Other) | **No** | **Moodtime Sky Camera** y la fototeca procesan imágenes **100% on-device**. Ninguna foto sale de la app salvo que el usuario use el *iOS Share Sheet* hacia una app externa. |
| Browsing History | **No** | — |
| Search History | **No** | Las búsquedas recientes de ciudad (máx. 5) permanecen exclusivamente en `UserDefaults` local. |
| Identifiers (User ID, Device ID) | **No** | Sin login ni IDFA/IDFV exportado. |
| Purchases | **No** | Sin compras. |
| Usage Data (Product Interaction, Advertising Data) | **No** | Sin Firebase Analytics, sin anuncios, sin telemetría de terceros. |
| Diagnostics (Crash Data, Performance Data) | **No** | Sin Crashlytics / Sentry. |
| Other Data | **No** | Barómetro, giroscopio y brújula se leen estrictamente en memoria del dispositivo. |

---

## 4. Manifiesto de privacidad (`mobile/ios/Runner/PrivacyInfo.xcprivacy`)

Valores exactos que debe contener el XML plist incluido en el target `Runner`:

```xml
NSPrivacyTracking: false
NSPrivacyTrackingDomains: []
NSPrivacyCollectedDataTypes:
  - NSPrivacyCollectedDataType: NSPrivacyCollectedDataTypeCoarseLocation
    NSPrivacyCollectedDataTypeLinked: false
    NSPrivacyCollectedDataTypeTracking: false
    NSPrivacyCollectedDataTypePurposes:
      - NSPrivacyCollectedDataTypePurposeAppFunctionality
  - NSPrivacyCollectedDataType: NSPrivacyCollectedDataTypePreciseLocation
    NSPrivacyCollectedDataTypeLinked: false
    NSPrivacyCollectedDataTypeTracking: false
    NSPrivacyCollectedDataTypePurposes:
      - NSPrivacyCollectedDataTypePurposeAppFunctionality
NSPrivacyAccessedAPITypes:
  - NSPrivacyAccessedAPIType: NSPrivacyAccessedAPICategoryUserDefaults
    NSPrivacyAccessedAPITypeReasons:
      - CA92.1   # Leer/escribir preferencias propias y datos compartidos del widget (App Group)
  - NSPrivacyAccessedAPIType: NSPrivacyAccessedAPICategoryFileTimestamp
    NSPrivacyAccessedAPITypeReasons:
      - C617.1   # Acceder a marcas de tiempo de archivos dentro del contenedor propio (caché / PNG exportados)
```

> **Nota para futuras versiones:** si se agrega algún SDK de terceros (por ejemplo analytics o crash reporting), deberá revisarse tanto `PrivacyInfo.xcprivacy` como los labels de App Store Connect antes de subir el build.

---

## 5. Export Compliance (`ITSAppUsesNonExemptEncryption`)

- Moodtime únicamente utiliza HTTPS/TLS estándar provisto por iOS (`URLSession` / BoringSSL estándar del sistema operativo) para consumir Open-Meteo, BigDataCloud, Nominatim y `brusan.ar`.
- No implementa cifrado propio ni no exento → en App Store Connect responder **No** a *non-exempt encryption* (y opcionalmente declarar `ITSAppUsesNonExemptEncryption = false` en `Info.plist` si se quiere evitar la pregunta en cada build de TestFlight).
