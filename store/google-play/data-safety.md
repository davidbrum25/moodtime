# Google Play Console — Data Safety Questionnaire (`ar.brusan.moodtime`)

> Respuestas exactas para completar **App content → Data safety** en Google Play Console (`info.brusan@gmail.com`).
> **Política de privacidad pública:** `https://brusan.ar/moodtime/privacy/`
> **Última actualización:** 26 de diciembre de 2026

---

## 1. Resumen general (Data collection and security)

| Pregunta de Play Console | Respuesta exacta | Justificación |
| :--- | :--- | :--- |
| Does your app collect or share any of the required user data types? | **Yes** | Cuando el usuario solicita detectar su ubicación actual (GPS / red), la app envía temporalmente las coordenadas (`lat`, `lon`) a Open-Meteo, BigDataCloud o Nominatim (respaldo) para devolver el pronóstico y el nombre de ciudad. No existe servidor propio ni base de datos de usuarios. |
| Is all of the user data collected by your app encrypted in transit? | **Yes** | Todas las llamadas de red usan HTTPS/TLS (`api.open-meteo.com`, `geocoding-api.open-meteo.com`, `api.bigdatacloud.net`, `nominatim.openstreetmap.org`, `brusan.ar`). |
| Do you provide a way for users to request that their data be deleted? | **No account / N/A — Explain ephemeral processing** (si Play exige marcar una opción cuando hay recolección opcional: seleccionar **"No"** a creación de cuentas; si pregunta por eliminación, los datos no se almacenan en servidores propios ni se vinculan a identidad — el usuario puede borrar caché local desde Ajustes del sistema o desinstalar la app). | No hay cuentas, IDs de usuario, ni almacenamiento remoto persistente. En `Data Safety` moderno, al marcar **processed ephemerally** ("only processed ephemerally"), Play Console indica que esos datos no se retienen fuera de memoria durante la consulta. |
| Does your app follow Google Play's Families Policy? | **N/A** (Audience target: 13+ o 18+ recomendado — ver nota en `play-store-release-guide.md`). | La app no está dirigida específicamente a niños menores de 13 años. |
| Does your app contain ads? | **No** | Cero SDKs publicitarios. |

---

## 2. Tipos de datos (Data types)

Marcar **únicamente** los siguientes tipos bajo **Location**. Todo lo demás permanece **desmarcado (No)**.

### Location

| Tipo de dato | Collected? | Shared? | Processed ephemerally? | Required or optional? | Purpose(s) |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **Approximate location** (`ACCESS_COARSE_LOCATION`) | **Yes** | **No** | **Yes** | **Optional** (users can choose whether this data is collected — manual city search & default city work without granting GPS) | **App functionality** (only) |
| **Precise location** (`ACCESS_FINE_LOCATION`) | **Yes** | **No** | **Yes** | **Optional** (manual city search works without location permission) | **App functionality** (only) |

> **Nota sobre "Shared? = No":** Open-Meteo, BigDataCloud y Nominatim actúan estrictamente como proveedores de datos meteorológicos / geocodificación para cumplir la función principal solicitada por el usuario (App functionality), bajo la excepción de transferencia a proveedores de servicio sin fines publicitarios ni venta/rastreo de terceros. Las coordenadas enviadas no incluyen nombre, correo, Advertising ID ni identificador de dispositivo. (En caso de preferir máxima transparencia conservadora, revisar la definición vigente de *Service provider* en Play Console al momento de enviar; en la política de privacidad se listan explícitamente Open-Meteo, BigDataCloud y Nominatim).

---

## 3. Categorías que NO se recolectan ni comparten (todas = **No**)

| Categoría Play Console | Estado | Motivo |
| :--- | :---: | :--- |
| **Personal info** (Name, Email, User IDs, Address, Phone, etc.) | **No** | Sin cuentas, sin registro, sin formularios de contacto dentro de la app. |
| **Financial info** | **No** | 100% gratuita, sin pagos ni IAP. |
| **Health and fitness** | **No** | No accede a datos de salud. |
| **Messages** | **No** | No lee ni envía SMS/emails/mensajes. |
| **Photos and videos** | **No** | **Moodtime Sky Camera** y el selector de galería procesan las imágenes **100% localmente en el dispositivo**. Las fotos nunca salen de la app salvo cuando el usuario pulsa explícitamente *Compartir* (Android Sharesheet hacia otra app elegida por el usuario). No se suben a servidores de BRUSAN ni de terceros. |
| **Audio files** | **No** | No solicita `RECORD_AUDIO` ni graba audio. |
| **Files and docs** | **No** | Solo escribe PNGs exportados por el usuario en `Pictures/Moodtime` vía `MediaStore`. |
| **Calendar** | **No** | No accede al calendario. |
| **Contacts** | **No** | No accede a contactos. |
| **App activity** (Interactions, In-app search history, Installed apps, UGC) | **No** | Sin Firebase Analytics, sin Crashlytics, sin telemetría de uso. El historial de ciudades recientes (máx. 5) se guarda exclusivamente en `SharedPreferences` local del dispositivo. |
| **Web browsing** | **No** | No rastrea navegación web. |
| **App info and performance** (Crash logs, Diagnostics) | **No** | Sin SDK de crash reporting ni telemetría remota. |
| **Device or other IDs** (AAID, IMEI, SSAID) | **No** | No lee ni transmite identificadores publicitarios ni de hardware. |

---

## 4. Sensores y permisos del dispositivo (aclaración para revisión)

| Permiso Android | Uso exacto | ¿Sale del dispositivo? |
| :--- | :--- | :--- |
| `ACCESS_COARSE_LOCATION` / `ACCESS_FINE_LOCATION` | Obtener latitud/longitud cuando el usuario pulsa detectar ubicación y para alertas locales / widget en background si el usuario activó la sincronización con su ubicación guardada. | Solo `lat`/`lon` redondeados/numéricos a Open-Meteo y geocodificación inversa (BigDataCloud / Nominatim) vía HTTPS, nunca asociados a identidad. |
| `CAMERA` | Vista previa en vivo de **Moodtime Sky Camera** para superponer telemetría climática local. | **No.** Procesamiento 100% local. |
| `POST_NOTIFICATIONS` | Alertas locales (tormenta, lluvia intensa, UV alto) y resumen matutino diario generados on-device. | **No.** Sin Firebase Cloud Messaging (FCM) ni servidor push. |
| `INTERNET` / `ACCESS_NETWORK_STATE` | Consultar Open-Meteo, BigDataCloud/Nominatim y `https://brusan.ar/assets/data/daily-quotes.json`. | Tráfico HTTPS estándar sin cookies ni identificadores personales. |
| `VIBRATE` | Háptica sutil en interacciones (opcional, configurable). | **No.** |
| `RECEIVE_BOOT_COMPLETED` | Reprogramar sincronización periódica local de widget/alertas (`WorkManager`) y alarmas matutinas tras reiniciar el teléfono. | **No.** |
| Sensores de hardware (`TYPE_PRESSURE`, `TYPE_ACCELEROMETER`, `TYPE_MAGNETIC_FIELD`, `TYPE_GRAVITY`, `TYPE_LIGHT`) | Barómetro, tendencia de presión, altitud estimada, paralaje 3D, brújula solar/viento y luxómetro (Android). No requieren permiso runtime peligroso. | **No.** Se leen exclusivamente en memoria y se detienen al pausar la app. |
| Almacenamiento / `MediaStore` | Guardar pósters PNG y fotos exportadas desde Sky Camera en `Pictures/Moodtime` (`MediaStore` con `RELATIVE_PATH`, sin pedir `READ_EXTERNAL_STORAGE` / `MANAGE_EXTERNAL_STORAGE`). | **No.** |

---

## 5. Verificación de consistencia antes de enviar

- Confirmar en Play Console que el enlace `https://brusan.ar/moodtime/privacy/` responde HTTP `200` y menciona explícitamente `ar.brusan.moodtime`, `info.brusan@gmail.com`, ubicación, cámara/galería local, sensores, notificaciones y widget.
- Confirmar que en **App content → Advertising ID** se declara **No** (`Does your app use advertising ID?` → **No**).
- Confirmar que en **App content → Foreground service permissions** no hay servicios en primer plano declarados (no se usa `FOREGROUND_SERVICE`).
- Confirmar que **no** se declara ningún SDK de terceros de anuncios ni analítica.
