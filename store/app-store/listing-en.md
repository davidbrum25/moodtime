# Moodtime — Apple App Store Listing (English · EN)

> **Status:** Ready for App Store Connect
> **Bundle ID:** `ar.brusan.moodtime` · **Initial release:** `1.0.0` (build `1`)

## Verified Metadata

| Field | Limit | Exact Length | Status |
| :--- | :---: | :---: | :---: |
| **Name** | 30 | 27 | OK |
| **Subtitle** | 30 | 28 | OK |
| **Promotional Text** | 170 | 158 | OK |
| **Description** | 4000 | 2553 | OK |
| **Keywords** | 100 | 99 | OK |
| **What's New** (`1.0.0`) | 4000 | 367 | OK |

> Exact character counts above are validated programmatically against the fenced `text` blocks below.
> Keywords are comma-separated with **no spaces** after commas and avoid wasting space on terms already in Name/Subtitle.

## Storefront Details

- **Locales in App Store Connect:** English (U.S.) `en-US` (and optionally `en-GB`)
- **Primary Category:** Weather
- **Secondary Category (optional):** Utilities
- **Price:** Free (Tier 0)
- **Age Rating:** `4+` (no sensitive content, no IAP, no chat, no unrestricted web browsing)
- **Copyright:** `© 2026 BRUSAN`
- **Support URL:** `https://brusan.ar/moodtime/`
- **Marketing URL:** `https://brusan.ar/moodtime/`
- **Privacy Policy URL:** `https://brusan.ar/moodtime/privacy/`
- **App Review Contact Email:** `info.brusan@gmail.com`

---

## Name (<= 30 characters)

<!-- field:name limit:30 -->
```text
Moodtime: Editorial Weather
```

## Subtitle (<= 30 characters)

<!-- field:subtitle limit:30 -->
```text
Stages, sensors & sky camera
```

## Promotional Text (<= 170 characters)

<!-- field:promotional_text limit:170 -->
```text
Live weather in 10 animated Arena & Silicio stages with real barometer, compass, Sky Camera overlays, home widgets, and local alerts. 100% free with zero ads.
```

## Description (<= 4000 characters)

<!-- field:description limit:4000 -->
```text
Moodtime turns live weather into an editorial atmospheric experience crafted with BRUSAN's Arena & Silicio design system. No clutter, no ads, no accounts, and zero tracking.

Every sky condition comes alive with high-contrast architectural typography and clear telemetry, making checking the forecast calm, crisp, and immediate.

10 ANIMATED ATMOSPHERIC STAGES
From Serene Dawn to Thunderstorm, Clear Day, Scattered Clouds, Overcast Sky, Dense Fog, Steady Rain, Heavy Snow, Strong Wind, and Clear Night. Each stage adapts palette, lighting, motion, and composition to the live weather wherever you are or any city you explore.

CLEAR, COMPLETE FORECAST
• Interactive 7-day carousel that previews the stage for each day.
• 24-hour timeline with hourly temperatures and rain probabilities.
• Full atmosphere grid: feels like, wind and gusts, humidity, UV index, visibility, barometric pressure, sunrise, and sunset.
• Automatic editorial brief summarizing the day at a glance.
• Instant °C / °F toggle and full bilingual EN / ES support.

REAL IPHONE SENSORS
• Live barometer reading hPa pressure, trend (rising, steady, or falling), sea-level delta, and estimated altitude (on supported hardware).
• Gyroscope-powered subtle 3D parallax across atmospheric stages (toggleable anytime).
• Live magnetic compass tracking wind direction and solar azimuth.

MOODTIME SKY CAMERA
Frame the sky in front of you or pick a photo from your library and overlay live weather telemetry in real time:
• 3 editorial Arena & Silicio overlay styles.
• Export-ready formats: 9:16 (Stories & status), 4:5 (feed), and 1:1 (square).
• Save directly to Photos or share straight to Stories, WhatsApp, and other apps.
• 100% on-device processing: your photos are never uploaded to any server.

POSTERS, WIDGETS & LOCAL ALERTS
• Generate editorial weather PNG posters ready to share.
• Native WidgetKit widgets for your Home Screen and Lock Screen (small, medium, and rectangular accessory).
• On-device local weather alerts for thunderstorms, heavy rain, high UV, plus a configurable daily morning brief.
• Daily quote from the BRUSAN manifesto.

BUILT FOR PRIVACY & OFFLINE USE
• Offline cache keeps your latest forecast available without signal.
• Favorite cities, recent searches, and on-demand GPS location.
• Powered by Open-Meteo weather data and BigDataCloud / Nominatim reverse geocoding.
• 100% free. Zero ads. Zero tracking. Zero accounts required.

Support: info.brusan@gmail.com
Website: https://brusan.ar/moodtime/
Privacy Policy: https://brusan.ar/moodtime/privacy/
```

## Keywords (<= 100 characters, no spaces after commas)

<!-- field:keywords limit:100 -->
```text
forecast,barometer,compass,storm,rain,uv,wind,widget,alerts,offline,minimal,dark,altitude,bilingual
```

## What's New — v1.0.0 (<= 4000 characters)

<!-- field:whats_new limit:4000 -->
```text
Introducing Moodtime for iOS:
• 10 animated atmospheric stages in BRUSAN Arena & Silicio style.
• 7-day carousel, 24-hour timeline, and complete atmosphere grid.
• Moodtime Sky Camera with 3 styles and 9:16 / 4:5 / 1:1 export.
• Real sensors: barometer, 3D gyroscope, and wind & solar compass.
• Native WidgetKit widgets, PNG posters, local alerts, and offline cache.
```

---

## App Review Notes

```text
Moodtime is a 100% free, ad-free, account-free editorial weather app by BRUSAN. No login credentials are required.

Permissions & Hardware Usage:
1. Location When In Use (NSLocationWhenInUseUsageDescription): Optional. Requested only when the user taps the GPS button to fetch live weather for their current location. Manual city search and quick-pick cities (defaulting to Gualeguaychú, Argentina) work without granting location permission. Coordinates are sent transiently via HTTPS to Open-Meteo (weather) and BigDataCloud / Nominatim (reverse geocoding) and are never linked to identity.
2. Camera & Photo Library (NSCameraUsageDescription, NSPhotoLibraryUsageDescription, NSPhotoLibraryAddUsageDescription): Used solely by Moodtime Sky Camera to capture or pick a photo, composite an on-device Arena & Silicio weather telemetry overlay, and save PNGs to Photos or share via the iOS share sheet. No images are uploaded anywhere.
3. Motion / Barometer (NSMotionUsageDescription): Used locally in memory for relative pressure/barometer readings (CMAltimeter, where supported) and subtle optional 3D stage parallax (CMMotionManager). Sensor updates stop when backgrounded.
4. Notifications (local only): Scheduled on-device via UNUserNotificationCenter (storm, heavy rain, high UV, and configurable daily morning brief). No remote push server.
5. Background App Refresh (BGAppRefreshTask): Periodically refreshes the saved city's forecast to update the MoodtimeWidget WidgetKit extension.

Demo Tips for Reviewers:
- Tap any city or search in the Cities sheet to test live weather without GPS.
- Preview all 10 animated atmospheric stages directly from the stage picker.
- Open Sensor Lab to view live barometer, compass, and gyroscope parallax telemetry (gracefully handles simulators without physical barometer/magnetometer hardware).
- Open Sky Camera to try gallery overlay export (or live camera on a physical iPhone).
- Toggle language (EN/ES) and units (°C/°F) in Settings.

Contact: info.brusan@gmail.com
```
