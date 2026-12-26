/// Bilingual ES/EN dictionary and locale preference resolution for Moodtime.
library;

enum AppLocalePref {
  auto,
  es,
  en;

  String get code => name;

  static AppLocalePref fromCode(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'es':
        return AppLocalePref.es;
      case 'en':
        return AppLocalePref.en;
      case 'auto':
      default:
        return AppLocalePref.auto;
    }
  }
}

/// Resolve [AppLocalePref] to a concrete `'es'` or `'en'` language code.
String resolveLocaleCode(
  AppLocalePref pref, {
  String? systemLanguageCode,
}) {
  switch (pref) {
    case AppLocalePref.es:
      return 'es';
    case AppLocalePref.en:
      return 'en';
    case AppLocalePref.auto:
      final sys = systemLanguageCode?.trim().toLowerCase() ?? '';
      if (sys.isEmpty || sys.startsWith('es')) return 'es';
      return 'en';
  }
}

class AppStrings {
  const AppStrings._(this.lang);

  final String lang;

  bool get isEn => lang.toLowerCase().startsWith('en');
  bool get isEs => !isEn;

  static const AppStrings es = AppStrings._('es');
  static const AppStrings en = AppStrings._('en');

  static AppStrings of(String lang) =>
      lang.toLowerCase().startsWith('en') ? en : es;

  // Brand & legal constants
  static const String appName = 'Moodtime';
  static const String brandStudio = 'BRUSAN · Arena & Silicio v1.2';
  static const String contactEmail = 'info.brusan@gmail.com';
  static const String privacyUrl = 'https://brusan.ar/moodtime/privacy/';
  static const String websiteUrl = 'https://brusan.ar/moodtime/';
  static const String dataSourceName = 'Open-Meteo';
  static const String appVersionLabel = '1.0.0';

  // Common actions
  String get retry => isEn ? 'Retry' : 'Reintentar';
  String get close => isEn ? 'Close' : 'Cerrar';
  String get cancel => isEn ? 'Cancel' : 'Cancelar';
  String get save => isEn ? 'Save' : 'Guardar';
  String get done => isEn ? 'Done' : 'Listo';
  String get back => isEn ? 'Back' : 'Volver';
  String get refresh => isEn ? 'Refresh' : 'Actualizar';
  String get share => isEn ? 'Share' : 'Compartir';
  String get exportPng => isEn ? 'Export poster PNG' : 'Exportar placa PNG';
  String get ok => 'OK';
  String get on => isEn ? 'On' : 'Activo';
  String get off => isEn ? 'Off' : 'Inactivo';
  String get noData => isEn ? 'No data' : 'Sin dato';
  String get unavailable => isEn ? 'Unavailable' : 'No disponible';
  String get live => isEn ? 'Live' : 'En vivo';
  String get demoBadge => isEn ? 'DEMO' : 'DEMO';
  String get today => isEn ? 'Today' : 'Hoy';
  String get tomorrow => isEn ? 'Tomorrow' : 'Mañana';
  String get now => isEn ? 'Now' : 'Ahora';
  String get backToToday => isEn ? 'Back to today' : 'Volver a hoy';
  String get subtitle =>
      isEn ? 'Atmospheric Weather Studio' : 'Estados del Tiempo';

  // Navigation / tabs
  String get navPoster => isEn ? 'Poster' : 'Placa';
  String get navForecast => isEn ? 'Forecast' : 'Pronóstico';
  String get navAtmosphere => isEn ? 'Atmosphere' : 'Atmósfera';
  String get navCamera => isEn ? 'Sky Cam' : 'Cámara';
  String get navLab => isEn ? 'Sensors' : 'Sensores';
  String get navWidgets => isEn ? 'Widgets' : 'Widgets';
  String get navSettings => isEn ? 'Settings' : 'Ajustes';

  // Loading & status banners
  String get loadingWeather =>
      isEn ? 'Syncing atmospheric data…' : 'Consultando datos atmosféricos…';
  String get loadingLocation =>
      isEn ? 'Locating your city…' : 'Detectando tu ubicación…';
  String get offlineBanner => isEn
      ? 'Offline mode · Showing cached forecast.'
      : 'Sin conexión · Mostrando último pronóstico guardado.';
  String get fetchErrorBanner => isEn
      ? 'Could not update weather. Try again.'
      : 'No se pudo actualizar el pronóstico. Reintentá en unos segundos.';
  String get gpsPermissionDenied => isEn
      ? 'Location permission denied. Pick a city manually.'
      : 'Permiso de ubicación denegado. Elegí una ciudad manualmente.';
  String get gpsPermissionDeniedForever => isEn
      ? 'Location permission blocked in system settings.'
      : 'Permiso de ubicación bloqueado en ajustes del sistema.';
  String get gpsServiceDisabled => isEn
      ? 'Device location services are turned off.'
      : 'La ubicación del dispositivo está desactivada.';
  String get gpsTimeout => isEn
      ? 'Location timed out. Showing saved city.'
      : 'La detección GPS demoró demasiado. Mostrando ciudad guardada.';
  String get gpsUnavailable => isEn
      ? 'Could not determine coordinates right now.'
      : 'No se pudo obtener la posición GPS en este momento.';
  String get gpsUnsupported => isEn
      ? 'Location detection is unavailable on this device.'
      : 'La geolocalización no está disponible en este dispositivo.';
  String get fallbackCityNotice => isEn
      ? 'Showing default city: Gualeguaychú, AR.'
      : 'Mostrando ciudad inicial: Gualeguaychú, AR.';
  String get posterSaved => isEn ? 'Poster saved to gallery.' : 'Placa guardada en la galería.';
  String get posterSaveFailed => isEn
      ? 'Could not save poster to gallery.'
      : 'No se pudo guardar la placa en la galería.';
  String get updatedPrefix => isEn ? 'Updated' : 'Actualizado';

  // Stage switcher & motion
  String get stagesTitle => isEn ? 'Atmospheric stages' : 'Etapas atmosféricas';
  String get stageOverrideActive =>
      isEn ? 'Preview mode · Tap Live to restore' : 'Vista previa · Tocá En vivo para restaurar';
  String get pauseMotion => isEn ? 'Pause motion' : 'Pausar animaciones';
  String get resumeMotion => isEn ? 'Resume motion' : 'Reanudar animaciones';
  String get motionPaused => isEn ? 'Paused' : 'Pausado';
  String get motionActive => isEn ? 'Animated' : 'Animado';
  String get previousDay => isEn ? 'Previous day' : 'Día anterior';
  String get nextDay => isEn ? 'Next day' : 'Día siguiente';
  String get copyHex => isEn ? 'Copy stage hex code' : 'Copiar código hexadecimal';
  String copiedHex(String hex) =>
      isEn ? 'Copied $hex' : 'Copiado $hex';

  // Editorial brief & quote
  String get editorialBriefHeading =>
      isEn ? 'Editorial brief' : 'Lectura editorial';
  String get dailyQuoteHeading => isEn ? 'Daily quote' : 'Frase del día';
  String get stageLabel => isEn ? 'Stage' : 'Etapa';

  // Forecast section
  String get hourlyHeading => isEn ? 'Next 24 hours' : 'Próximas 24 horas';
  String get dayHourlyHeading => isEn ? 'Hourly breakdown' : 'Evolución horaria';
  String get dailyHeading => isEn ? '7-day forecast' : 'Pronóstico 7 días';
  String get rainChance => isEn ? 'Rain chance' : 'Prob. lluvia';
  String get precipitation => isEn ? 'Precipitation' : 'Precipitación';
  String get minTemp => isEn ? 'Low' : 'Mín';
  String get maxTemp => isEn ? 'High' : 'Máx';
  String get thermalRange => isEn ? 'Thermal range' : 'Amplitud térmica';
  String get scrollEarlier => isEn ? 'Earlier hours' : 'Horas anteriores';
  String get scrollLater => isEn ? 'Later hours' : 'Horas siguientes';

  // Atmosphere telemetry cards
  String get atmosphereHeading =>
      isEn ? 'Atmospheric telemetry' : 'Telemetría atmosférica';
  String get feelsLike => isEn ? 'Feels like' : 'Sensación térmica';
  String get wind => isEn ? 'Wind' : 'Viento';
  String gustsLabel(int kmh) =>
      isEn ? 'Gusts $kmh km/h' : 'Ráfagas $kmh km/h';
  String get humidity => isEn ? 'Humidity' : 'Humedad';
  String get cloudCover => isEn ? 'Cloud cover' : 'Nubosidad';
  String get uvIndex => isEn ? 'UV index' : 'Índice UV';
  String get visibility => isEn ? 'Visibility' : 'Visibilidad';
  String get sunrise => isEn ? 'Sunrise' : 'Amanecer';
  String get sunset => isEn ? 'Sunset' : 'Atardecer';
  String get solarCycle => isEn ? 'Solar cycle' : 'Ciclo solar';
  String get pressure => isEn ? 'Pressure' : 'Presión MSL';
  String get coordinates => isEn ? 'Coordinates' : 'Coordenadas';

  // Cities sheet
  String get citiesTitle => isEn ? 'Cities' : 'Ciudades';
  String get citiesSubtitle => isEn
      ? 'Search any city worldwide or pin favorites'
      : 'Buscá cualquier ciudad o fijá tus favoritas';
  String get citySearchHint =>
      isEn ? 'Search city…' : 'Buscar ciudad…';
  String get searchingCities => isEn ? 'Searching…' : 'Buscando…';
  String get cityNoResults => isEn ? 'No matches' : 'Sin coincidencias';
  String cityResultsCount(int count) {
    if (isEn) return count == 1 ? '1 result' : '$count results';
    return count == 1 ? '1 resultado' : '$count resultados';
  }

  String get useGps => isEn ? 'Use GPS location' : 'Detectar con GPS';
  String get searchResultsHeading => isEn ? 'Results' : 'Resultados';
  String get favoritesHeading => isEn ? 'Pinned favorites' : 'Favoritas fijadas';
  String get recentsHeading => isEn ? 'Recent cities' : 'Ciudades recientes';
  String get quickCitiesHeading => isEn ? 'Curated cities' : 'Ciudades rápidas';
  String get pinCity => isEn ? 'Pin city' : 'Fijar ciudad';
  String get unpinCity => isEn ? 'Unpin city' : 'Quitar favorita';
  String get noFavoritesHint => isEn
      ? 'Tap the star next to any city to keep it pinned.'
      : 'Tocá la estrella de una ciudad para tenerla fijada.';

  // Sky Camera overlay
  String get skyCameraTitle => isEn ? 'Sky Camera' : 'Cámara de cielo';
  String get skyCameraSubtitle => isEn
      ? 'Capture the sky with a BRUSAN editorial weather stamp'
      : 'Capturá el cielo con sello editorial meteorológico';
  String get capturePhoto => isEn ? 'Capture' : 'Capturar';
  String get retakePhoto => isEn ? 'Retake' : 'Repetir';
  String get flipCamera => isEn ? 'Flip camera' : 'Cambiar cámara';
  String get pickFromGallery => isEn ? 'Gallery' : 'Galería';
  String get saveToGallery => isEn ? 'Save' : 'Guardar';
  String get sharePhoto => isEn ? 'Share' : 'Compartir';
  String get stampToggle => isEn ? 'Overlay stamp' : 'Sello gráfico';
  String get stampStyleMinimal => isEn ? 'Minimal' : 'Mínimo';
  String get stampStyleEditorial => isEn ? 'Editorial' : 'Editorial';
  String get stampStyleTelemetry => isEn ? 'Telemetry' : 'Telemetría';
  String get cameraPermissionDenied => isEn
      ? 'Camera permission is required to frame live sky shots. You can still pick a photo from your gallery.'
      : 'Necesitamos permiso de cámara para capturar el cielo. También podés elegir una foto desde tu galería.';
  String get cameraUnavailable => isEn
      ? 'No live camera detected. Use gallery import to stamp any sky photo.'
      : 'No se detectó cámara activa. Usá la galería para estampar cualquier foto del cielo.';

  // Sensor Lab
  String get sensorLabTitle => isEn ? 'Sensor Lab' : 'Laboratorio de sensores';
  String get sensorLabSubtitle => isEn
      ? 'Real-time device barometer, compass, tilt, and ambient light'
      : 'Barómetro, brújula, inclinación y luz ambiente en tiempo real';
  String get barometerTitle => isEn ? 'Barometer' : 'Barómetro';
  String get localPressure => isEn ? 'Local pressure' : 'Presión local';
  String get seaLevelPressure => isEn ? 'Sea-level ref (MSL)' : 'Ref. nivel del mar';
  String get pressureDelta => isEn ? 'Delta vs MSL' : 'Diferencia vs MSL';
  String get estimatedAltitude => isEn ? 'Est. altitude' : 'Altitud estimada';
  String get pressureTrend => isEn ? 'Trend (30m)' : 'Tendencia (30m)';
  String get trendRising => isEn ? 'Rising' : 'En ascenso';
  String get trendSteady => isEn ? 'Steady' : 'Estable';
  String get trendFalling => isEn ? 'Falling' : 'En descenso';
  String get compassTitle => isEn ? 'Compass' : 'Brújula';
  String get headingLabel => isEn ? 'Heading' : 'Rumbo';
  String get ambientLightTitle => isEn ? 'Ambient light' : 'Luz ambiente';
  String get tiltTitle => isEn ? 'Gyro / Tilt' : 'Inclinación / Parallax';
  String get pauseSensors => isEn ? 'Pause sensors' : 'Pausar sensores';
  String get resumeSensors => isEn ? 'Resume sensors' : 'Reanudar sensores';
  String get sensorUnsupportedNote => isEn
      ? 'This device does not report this hardware sensor.'
      : 'Este dispositivo no expone este sensor físico.';
  String get sensorSimulatedNote => isEn
      ? 'Simulated telemetry active for preview.'
      : 'Telemetría simulada activa para vista previa.';
  String get barometerHistoryTitle =>
      isEn ? 'Rolling pressure history' : 'Historial de presión reciente';

  // Alerts & Notifications
  String get alertsTitle => isEn ? 'Alerts & Morning Brief' : 'Alertas y resumen';
  String get alertsSubtitle => isEn
      ? 'Severe weather checks and daily editorial digest'
      : 'Avisos severos y resumen matutino editorial';
  String get enableNotifications =>
      isEn ? 'Enable notifications' : 'Activar notificaciones';
  String get stormAlertsLabel => isEn ? 'Thunderstorm alerts' : 'Alertas de tormenta';
  String get stormAlertsDesc => isEn
      ? 'WMO codes 95, 96, and 99 near your city'
      : 'Códigos OMM 95, 96 y 99 en tu ciudad';
  String get rainAlertsLabel => isEn ? 'Heavy rain alerts' : 'Alertas de lluvia intensa';
  String get rainAlertsDesc => isEn
      ? 'Precipitation probability at 70% or higher'
      : 'Probabilidad de lluvia del 70% o superior';
  String get highUvAlertsLabel => isEn ? 'High UV alerts' : 'Alertas de UV alto';
  String get highUvAlertsDesc => isEn
      ? 'UV index reaching 8 or above'
      : 'Índice UV igual o mayor a 8';
  String get dailyBriefLabel =>
      isEn ? 'Daily morning brief' : 'Resumen matutino diario';
  String get dailyBriefDesc => isEn
      ? 'Daily stage, temperature range, and rain outlook'
      : 'Etapa del día, térmica y probabilidad de lluvia';
  String get dailyBriefTimeLabel => isEn ? 'Delivery time' : 'Horario de envío';
  String get sendTestNotification =>
      isEn ? 'Send test notification' : 'Enviar notificación de prueba';
  String get testNotificationSent =>
      isEn ? 'Test notification dispatched.' : 'Notificación de prueba enviada.';
  String get testNotificationUnavailable => isEn
      ? 'Notifications are unavailable on this platform or permission was denied.'
      : 'Las notificaciones no están disponibles o el permiso fue denegado.';
  String get alertChannelName =>
      isEn ? 'Moodtime Weather Alerts' : 'Alertas meteorológicas Moodtime';
  String get alertChannelDesc => isEn
      ? 'Storm, heavy rain, and high UV alerts'
      : 'Avisos de tormenta, lluvia fuerte y radiación UV alta';
  String get dailyChannelName =>
      isEn ? 'Moodtime Daily Brief' : 'Resumen diario Moodtime';
  String get dailyChannelDesc => isEn
      ? 'Morning editorial forecast summary'
      : 'Resumen editorial matutino del pronóstico';

  String stormAlertTitle(String city) =>
      isEn ? 'Thunderstorm in $city' : 'Tormenta eléctrica en $city';
  String stormAlertBody(String condition) => isEn
      ? '$condition detected in your forecast. Stay alert and avoid exposed areas.'
      : '$condition detectada en tu pronóstico. Precaución en zonas expuestas.';
  String rainAlertTitle(String city, int prob) => isEn
      ? 'High rain chance ($prob%) · $city'
      : 'Alta prob. de lluvia ($prob%) · $city';
  String rainAlertBody(String condition) => isEn
      ? 'Expected: $condition. Consider carrying rain protection.'
      : 'Se prevé $condition. Llevá protección para la lluvia.';
  String uvAlertTitle(String city, int uv) =>
      isEn ? 'High UV index ($uv) · $city' : 'Índice UV alto ($uv) · $city';
  String uvAlertBody() => isEn
      ? 'Use sun protection and limit direct midday exposure.'
      : 'Usá protección solar y evitá exposición prolongada al mediodía.';
  String dailyBriefNotifTitle(String city) =>
      isEn ? 'Moodtime Brief · $city' : 'Resumen Moodtime · $city';
  String get testNotifTitle =>
      isEn ? 'Moodtime · Test Alert' : 'Moodtime · Prueba de alerta';
  String testNotifBody(String city) => isEn
      ? 'Notifications are active for $city.'
      : 'Las notificaciones están activas para $city.';

  // Widgets preview
  String get widgetsTitle => isEn ? 'Home Widgets' : 'Widgets de inicio';
  String get widgetsSubtitle => isEn
      ? 'Preview and pin BRUSAN editorial weather cards to your home screen'
      : 'Previsualizá y fijá tarjetas editoriales en tu pantalla de inicio';
  String get widgetSmall => isEn ? 'Small (2×2)' : 'Pequeño (2×2)';
  String get widgetMedium => isEn ? 'Medium (4×2)' : 'Mediano (4×2)';
  String get widgetLarge => isEn ? 'Large (4×4)' : 'Grande (4×4)';
  String get pinWidgetButton =>
      isEn ? 'Pin to home screen' : 'Fijar en pantalla de inicio';
  String get widgetPinRequested => isEn
      ? 'Widget pin request sent to your launcher.'
      : 'Solicitud enviada al lanzador del sistema.';
  String get widgetPinUnsupported => isEn
      ? 'Add Moodtime from your home screen widget picker.'
      : 'Agregá Moodtime desde el selector de widgets de tu pantalla de inicio.';
  String get syncWidgetNow => isEn ? 'Sync widget now' : 'Sincronizar widget';
  String get widgetSynced =>
      isEn ? 'Widget data synced.' : 'Datos del widget sincronizados.';

  // Settings & About / Privacy
  String get settingsTitle => isEn ? 'Settings' : 'Ajustes';
  String get appearanceSection => isEn ? 'Experience' : 'Experiencia';
  String get unitLabel => isEn ? 'Temperature unit' : 'Unidad de temperatura';
  String get unitCelsius => '°C';
  String get unitFahrenheit => '°F';
  String get languageLabel => isEn ? 'Language' : 'Idioma';
  String get langAuto => isEn ? 'Auto' : 'Auto';
  String get langEs => 'Español';
  String get langEn => 'English';
  String get motionLabel => isEn ? 'Atmospheric animations' : 'Animaciones atmosféricas';
  String get parallaxLabel => isEn ? 'Sensor parallax tilt' : 'Parallax con inclinación';
  String get hapticsLabel => isEn ? 'Haptic feedback' : 'Respuesta háptica';
  String get dataSection => isEn ? 'Data & cache' : 'Datos y caché';
  String get clearCacheLabel => isEn ? 'Clear cached forecasts' : 'Limpiar caché de pronósticos';
  String get cacheCleared => isEn ? 'Cache cleared.' : 'Caché eliminada.';
  String get aboutSection => isEn ? 'About & privacy' : 'Acerca de y privacidad';
  String get privacyPolicyLabel => isEn ? 'Privacy policy' : 'Política de privacidad';
  String get contactSupportLabel => isEn ? 'Contact support' : 'Soporte y contacto';
  String get websiteLabel => isEn ? 'Moodtime on the web' : 'Moodtime en la web';
  String get dataAttribution => isEn
      ? 'Weather data by Open-Meteo (CC BY 4.0)'
      : 'Datos meteorológicos por Open-Meteo (CC BY 4.0)';
  String get privacySummary => isEn
      ? 'No accounts, no ads, no tracking. Your city preferences stay on device.'
      : 'Sin cuentas, sin anuncios, sin rastreo. Tus preferencias se guardan en el dispositivo.';
  String get versionLabel => isEn ? 'Version' : 'Versión';
}
