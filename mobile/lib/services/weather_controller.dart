/// Central `ChangeNotifier` state controller for Moodtime mobile.
///
/// Orchestrates Open-Meteo fetching, caching, GPS detection, bilingual ES/EN
/// localization, stage overrides, favorites/recents, daily quotes, alerts,
/// widget sync, sensor parallax/barometer state, deep links, and demo scenarios.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../engine/stage_engine.dart';
import '../engine/weather_normalizer.dart';
import '../l10n/app_strings.dart';
import '../models/alert_settings.dart';
import '../models/location_models.dart';
import '../models/sensor_models.dart';
import '../models/stage.dart';
import '../models/weather_models.dart';
import 'deep_link_service.dart';
import 'native_bridge.dart';
import 'notification_service.dart';
import 'quotes_service.dart';
import 'sensor_service.dart';
import 'storage_service.dart';
import 'weather_api.dart';

enum BannerTone { info, warning, error, ok }

enum BannerAction { retry, openCities, requestGps, none }

class StatusBanner {
  const StatusBanner({
    required this.message,
    this.tone = BannerTone.info,
    this.actionLabel,
    this.actionType = BannerAction.none,
  });

  final String message;
  final BannerTone tone;
  final String? actionLabel;
  final BannerAction actionType;
}

enum GpsResultStatus {
  ok,
  serviceDisabled,
  denied,
  deniedForever,
  timeout,
  unavailable,
  unsupported,
}

class GpsPositionResult {
  const GpsPositionResult({
    required this.status,
    this.lat,
    this.lon,
  });

  final GpsResultStatus status;
  final double? lat;
  final double? lon;

  bool get isOk => status == GpsResultStatus.ok && lat != null && lon != null;
}

enum DemoScreenHint {
  live,
  forecast,
  atmosphere,
  camera,
  sensors,
  widgets,
  cities,
}

typedef GpsPositionProvider = Future<GpsPositionResult> Function();

class WeatherController extends ChangeNotifier {
  WeatherController({
    required StorageService storage,
    WeatherApi? api,
    QuotesService? quotes,
    NativeBridge? bridge,
    SensorService? sensors,
    NotificationService? notifications,
    DeepLinkService? deepLinks,
    GpsPositionProvider? gpsProvider,
  })  : _storage = storage,
        _api = api ?? WeatherApi(),
        _quotes = quotes ?? QuotesService(),
        _bridge = bridge ?? NativeBridge(),
        _sensors = sensors ??
            SensorService(bridge: bridge ?? NativeBridge(), storage: storage),
        _notifications =
            notifications ?? NotificationService(storage: storage),
        _deepLinks = deepLinks ?? DeepLinkService(),
        _gpsProvider = gpsProvider ?? _defaultGpsProvider {
    _hydrateFromStorage();
  }

  final StorageService _storage;
  final WeatherApi _api;
  final QuotesService _quotes;
  final NativeBridge _bridge;
  final SensorService _sensors;
  final NotificationService _notifications;
  final DeepLinkService _deepLinks;
  final GpsPositionProvider _gpsProvider;

  LocationInfo _location = kDefaultCity;
  WeatherData? _weather;
  TempUnit _unit = TempUnit.c;
  AppLocalePref _localePref = AppLocalePref.auto;
  String _systemLanguageCode = 'es';
  String _resolvedLocale = 'es';
  StageId? _stageOverride;
  int _selectedDayIndex = 0;
  bool _motionPaused = false;
  bool _parallaxEnabled = true;
  bool _hapticsEnabled = true;
  bool _isDemoMode = false;
  DemoScreenHint? _demoScreenHint;
  List<LocationInfo> _favorites = const [];
  List<LocationInfo> _recents = const [];
  List<LocationInfo> _searchResults = const [];
  bool _isSearching = false;
  String? _searchStatusMessage;
  AlertSettings _alertSettings = const AlertSettings();
  DailyQuote _quote = QuotesService.fallbackQuote;
  StatusBanner? _banner;
  bool _isLoading = true;
  bool _isRefreshing = false;
  DateTime? _lastUpdated;
  int _requestSeq = 0;
  int _searchSeq = 0;
  bool _disposed = false;
  StreamSubscription<MoodtimeDeepLink>? _deepLinkSub;

  // Getters
  LocationInfo get location => _location;
  WeatherData? get weather => _weather;
  TempUnit get unit => _unit;
  AppLocalePref get localePref => _localePref;
  String get resolvedLocale => _resolvedLocale;
  AppStrings get strings => AppStrings.of(_resolvedLocale);
  StageId? get stageOverride => _stageOverride;
  bool get isLiveStage => _stageOverride == null;
  int get selectedDayIndex => _selectedDayIndex;
  bool get motionPaused => _motionPaused;
  bool get parallaxEnabled => _parallaxEnabled;
  bool get hapticsEnabled => _hapticsEnabled;
  bool get isDemoMode => _isDemoMode;
  DemoScreenHint? get demoScreenHint => _demoScreenHint;
  List<LocationInfo> get favorites => _favorites;
  List<LocationInfo> get recents => _recents;
  List<LocationInfo> get quickCities => kQuickCities;
  List<LocationInfo> get searchResults => _searchResults;
  bool get isSearching => _isSearching;
  String? get searchStatusMessage => _searchStatusMessage;
  AlertSettings get alertSettings => _alertSettings;
  DailyQuote get quote => _quote;
  String get quoteText => _quote.textFor(_resolvedLocale);
  String get quoteAuthor => _quote.author;
  StatusBanner? get banner => _banner;
  bool get isLoading => _isLoading;
  bool get isRefreshing => _isRefreshing;
  DateTime? get lastUpdated => _lastUpdated;
  SensorService get sensors => _sensors;
  NotificationService get notifications => _notifications;
  NativeBridge get bridge => _bridge;

  DailyForecast? get selectedDay {
    final days = _weather?.daily;
    if (days == null || days.isEmpty) return null;
    final idx = _selectedDayIndex.clamp(0, days.length - 1);
    return days[idx];
  }

  StageId get activeStageId {
    if (_stageOverride != null) return _stageOverride!;
    final data = _weather;
    if (data == null) return StageId.cubierto;
    if (_selectedDayIndex > 0 && _selectedDayIndex < data.daily.length) {
      return resolveDayStage(data.daily[_selectedDayIndex]);
    }
    final today = data.daily.isNotEmpty ? data.daily.first : null;
    return resolveStage(
      weatherCode: data.current.weatherCode,
      isDay: data.current.isDay,
      localTimeIso: data.current.timeIso,
      sunriseIso: today?.sunriseIso,
      sunsetIso: today?.sunsetIso,
      windSpeed: data.current.windSpeed ?? 0,
      windGusts: data.current.windGusts ?? 0,
    );
  }

  StageDefinition get activeStage => stageDefinitionFor(activeStageId);

  String get editorialBrief {
    final data = _weather;
    if (data == null) return strings.loadingWeather;
    if (_selectedDayIndex > 0 && _selectedDayIndex < data.daily.length) {
      return buildDayEditorialBrief(
        data.daily[_selectedDayIndex],
        unit: _unit,
        lang: _resolvedLocale,
      );
    }
    return buildEditorialBrief(
      data.current,
      data.daily.isNotEmpty ? data.daily.first : null,
      unit: _unit,
      lang: _resolvedLocale,
    );
  }

  bool isFavorite(LocationInfo loc) {
    final key = loc.identityKey;
    return _favorites.any((c) => c.identityKey == key);
  }

  void _hydrateFromStorage() {
    _unit = _storage.loadUnit();
    _localePref = _storage.loadLocalePref();
    _resolvedLocale =
        resolveLocaleCode(_localePref, systemLanguageCode: _systemLanguageCode);
    _motionPaused = _storage.loadMotionPaused();
    _parallaxEnabled = _storage.loadParallaxEnabled();
    _hapticsEnabled = _storage.loadHapticsEnabled();
    _favorites = _storage.loadFavorites();
    _recents = _storage.loadRecents();
    _alertSettings = _storage.loadAlertSettings();
    _location = _storage.loadSavedLocation() ?? kDefaultCity;
  }

  Future<void> initialize({
    String? systemLanguageCode,
    bool fetchRemoteQuote = true,
    bool listenDeepLinks = true,
    bool initSensors = true,
    bool initNotifications = true,
  }) async {
    if (systemLanguageCode != null && systemLanguageCode.isNotEmpty) {
      _systemLanguageCode = systemLanguageCode;
      _resolvedLocale = resolveLocaleCode(
        _localePref,
        systemLanguageCode: _systemLanguageCode,
      );
    }

    if (initNotifications) {
      unawaited(_notifications.initialize(lang: _resolvedLocale));
    }
    if (initSensors) {
      unawaited(_sensors.initialize());
    }

    unawaited(_loadDailyQuote(preferRemote: fetchRemoteQuote));

    if (listenDeepLinks) {
      _deepLinkSub = _deepLinks.linkStream.listen((link) {
        unawaited(applyDeepLink(link));
      });
      final initialLink = await _deepLinks.getInitialLink();
      if (initialLink != null && !_disposed) {
        await applyDeepLink(initialLink);
        return;
      }
    }

    final saved = _storage.loadSavedLocation();
    if (saved != null) {
      _location = saved;
      final cachedFresh = _storage.loadCachedWeather(
        saved,
        maxAge: kWeatherCacheFreshDuration,
      );
      if (cachedFresh != null) {
        _weather = cachedFresh;
        _lastUpdated = _storage.loadCachedWeatherTimestamp(saved);
        _sensors.setSeaLevelPressure(cachedFresh.current.pressure);
        _isLoading = false;
        _emit();
        unawaited(refresh(silent: true));
        return;
      }
      await refresh();
      return;
    }

    // First launch: attempt GPS gracefully, fall back to Gualeguaychú.
    final gpsOk = await detectGpsLocation(userInitiated: false);
    if (!gpsOk && !_disposed) {
      _location = kDefaultCity;
      await refresh();
    }
  }

  Future<void> _loadDailyQuote({bool preferRemote = true}) async {
    final next = await _quotes.getTodayQuote(preferRemote: preferRemote);
    if (_disposed || _isDemoMode) return;
    _quote = next;
    _emit();
  }

  Future<void> refresh({bool silent = false}) async {
    if (_isDemoMode || _disposed) return;

    final seq = ++_requestSeq;
    final target = _location;

    if (!silent) {
      _isRefreshing = true;
      if (_weather == null) _isLoading = true;
      _emit();
    }

    try {
      final data = await _api.fetchWeather(target.lat, target.lon);
      if (_disposed || seq != _requestSeq) return;

      _weather = data;
      _lastUpdated = DateTime.now();
      _isLoading = false;
      _isRefreshing = false;
      _banner = null;

      // Adopt Open-Meteo resolved timezone if missing on location.
      if (target.timezone.isEmpty && data.meta.timezone.isNotEmpty) {
        _location = target.copyWith(timezone: data.meta.timezone);
        await _storage.saveLocation(_location);
      }

      await _storage.saveCachedWeather(_location, data, now: _lastUpdated);
      _sensors.setSeaLevelPressure(data.current.pressure);

      if (_selectedDayIndex >= data.daily.length) {
        _selectedDayIndex = 0;
      }

      _emit();

      unawaited(syncWidgetData());
      unawaited(
        _notifications.checkAndNotify(
          weather: data,
          location: _location,
          settings: _alertSettings,
          lang: _resolvedLocale,
          unit: _unit,
        ),
      );
      if (_alertSettings.dailyBriefEnabled) {
        unawaited(
          _notifications.syncDailyBrief(
            settings: _alertSettings,
            location: _location,
            weather: data,
            lang: _resolvedLocale,
            unit: _unit,
          ),
        );
      }
      unawaited(
        _bridge.scheduleBackgroundSync({
          'lat': _location.lat,
          'lon': _location.lon,
          'city': _location.name,
          'unit': _unit.code,
          'lang': _resolvedLocale,
          'stormAlerts': _alertSettings.stormAlerts,
          'rainAlerts': _alertSettings.rainAlerts,
          'highUvAlerts': _alertSettings.highUvAlerts,
        }),
      );
    } catch (_) {
      if (_disposed || seq != _requestSeq) return;

      final fallback = _storage.loadCachedWeather(target, maxAge: null);
      if (fallback != null) {
        _weather = fallback;
        _lastUpdated = _storage.loadCachedWeatherTimestamp(target);
        _sensors.setSeaLevelPressure(fallback.current.pressure);
        _banner = StatusBanner(
          message: strings.offlineBanner,
          tone: BannerTone.warning,
          actionLabel: strings.retry,
          actionType: BannerAction.retry,
        );
      } else {
        _banner = StatusBanner(
          message: strings.fetchErrorBanner,
          tone: BannerTone.error,
          actionLabel: strings.retry,
          actionType: BannerAction.retry,
        );
      }
      _isLoading = false;
      _isRefreshing = false;
      _emit();
    }
  }

  Future<bool> detectGpsLocation({bool userInitiated = true}) async {
    if (_disposed) return false;
    _isDemoMode = false;
    _demoScreenHint = null;
    if (userInitiated) {
      _isLoading = _weather == null;
      _isRefreshing = true;
      _banner = null;
      _emit();
    }

    final result = await _gpsProvider();
    if (_disposed) return false;

    if (!result.isOk) {
      _isRefreshing = false;
      if (userInitiated) {
        final msg = switch (result.status) {
          GpsResultStatus.serviceDisabled => strings.gpsServiceDisabled,
          GpsResultStatus.denied => strings.gpsPermissionDenied,
          GpsResultStatus.deniedForever => strings.gpsPermissionDeniedForever,
          GpsResultStatus.timeout => strings.gpsTimeout,
          GpsResultStatus.unsupported => strings.gpsUnsupported,
          _ => strings.gpsUnavailable,
        };
        _banner = StatusBanner(
          message: msg,
          tone: BannerTone.warning,
          actionLabel: strings.citiesTitle,
          actionType: BannerAction.openCities,
        );
        _isLoading = _weather == null;
        _emit();
      }
      return false;
    }

    final resolved = await _api.reverseGeocode(
      result.lat!,
      result.lon!,
      lang: _resolvedLocale,
    );
    if (_disposed) return false;

    await selectCity(resolved, mode: LocationMode.geo);
    return true;
  }

  Future<void> selectCity(
    LocationInfo city, {
    LocationMode mode = LocationMode.manual,
  }) async {
    if (_disposed) return;
    _isDemoMode = false;
    _demoScreenHint = null;
    _stageOverride = null;
    _selectedDayIndex = 0;

    final nextLoc = city.copyWith(mode: mode);
    _location = nextLoc;
    _banner = null;
    await _storage.saveLocation(nextLoc);
    _recents = await _storage.addRecentCity(nextLoc);

    final freshCache = _storage.loadCachedWeather(
      nextLoc,
      maxAge: kWeatherCacheFreshDuration,
    );
    if (freshCache != null) {
      _weather = freshCache;
      _lastUpdated = _storage.loadCachedWeatherTimestamp(nextLoc);
      _sensors.setSeaLevelPressure(freshCache.current.pressure);
      _isLoading = false;
      _emit();
      unawaited(refresh(silent: true));
    } else {
      _emit();
      await refresh();
    }
  }

  Future<List<LocationInfo>> searchCities(String query) async {
    final trimmed = cleanPlaceName(query);
    final seq = ++_searchSeq;

    if (trimmed.length < 2) {
      _searchResults = const [];
      _isSearching = false;
      _searchStatusMessage = null;
      _emit();
      return const [];
    }

    _isSearching = true;
    _searchStatusMessage = strings.searchingCities;
    _emit();

    try {
      final results = await _api.searchCities(trimmed, lang: _resolvedLocale);
      if (_disposed || seq != _searchSeq) return const [];
      _searchResults = results;
      _isSearching = false;
      _searchStatusMessage = results.isEmpty
          ? strings.cityNoResults
          : strings.cityResultsCount(results.length);
      _emit();
      return results;
    } catch (_) {
      if (_disposed || seq != _searchSeq) return const [];
      _searchResults = const [];
      _isSearching = false;
      _searchStatusMessage = strings.fetchErrorBanner;
      _emit();
      return const [];
    }
  }

  void clearSearch() {
    _searchSeq += 1;
    _searchResults = const [];
    _isSearching = false;
    _searchStatusMessage = null;
    _emit();
  }

  Future<void> toggleFavorite(LocationInfo city) async {
    _favorites = await _storage.toggleFavorite(city);
    _emit();
  }

  void setStageOverride(StageId? stageId) {
    if (_stageOverride == stageId) return;
    _stageOverride = stageId;
    if (stageId != null) {
      _selectedDayIndex = 0;
    }
    _emit();
  }

  void selectDay(int index) {
    final count = _weather?.daily.length ?? 0;
    if (count == 0) return;
    final clamped = index.clamp(0, count - 1);
    if (_selectedDayIndex == clamped && _stageOverride == null) return;
    _selectedDayIndex = clamped;
    _stageOverride = null;
    _emit();
  }

  void resetToToday() {
    if (_selectedDayIndex == 0 && _stageOverride == null) return;
    _selectedDayIndex = 0;
    _stageOverride = null;
    _emit();
  }

  Future<void> setUnit(TempUnit next) async {
    if (_unit == next) return;
    _unit = next;
    await _storage.saveUnit(next);
    _emit();
    unawaited(syncWidgetData());
  }

  Future<void> toggleUnit() => setUnit(_unit.toggled);

  Future<void> setLocalePref(
    AppLocalePref pref, {
    String? systemLanguageCode,
  }) async {
    if (systemLanguageCode != null && systemLanguageCode.isNotEmpty) {
      _systemLanguageCode = systemLanguageCode;
    }
    _localePref = pref;
    _resolvedLocale =
        resolveLocaleCode(pref, systemLanguageCode: _systemLanguageCode);
    await _storage.saveLocalePref(pref);
    _emit();
    unawaited(syncWidgetData());
    if (_alertSettings.dailyBriefEnabled) {
      unawaited(
        _notifications.syncDailyBrief(
          settings: _alertSettings,
          location: _location,
          weather: _weather,
          lang: _resolvedLocale,
          unit: _unit,
        ),
      );
    }
  }

  void onSystemLocaleChanged(String? systemLanguageCode) {
    if (systemLanguageCode == null || systemLanguageCode.isEmpty) return;
    _systemLanguageCode = systemLanguageCode;
    if (_localePref == AppLocalePref.auto) {
      final next = resolveLocaleCode(
        _localePref,
        systemLanguageCode: _systemLanguageCode,
      );
      if (next != _resolvedLocale) {
        _resolvedLocale = next;
        _emit();
        unawaited(syncWidgetData());
      }
    }
  }

  Future<void> setMotionPaused(bool paused) async {
    if (_motionPaused == paused) return;
    _motionPaused = paused;
    await _storage.saveMotionPaused(paused);
    _emit();
  }

  Future<void> toggleMotionPaused() => setMotionPaused(!_motionPaused);

  Future<void> setParallaxEnabled(bool enabled) async {
    if (_parallaxEnabled == enabled) return;
    _parallaxEnabled = enabled;
    await _storage.saveParallaxEnabled(enabled);
    _emit();
  }

  Future<void> setHapticsEnabled(bool enabled) async {
    if (_hapticsEnabled == enabled) return;
    _hapticsEnabled = enabled;
    await _storage.saveHapticsEnabled(enabled);
    _emit();
  }

  Future<void> updateAlertSettings(AlertSettings next) async {
    _alertSettings = next;
    await _storage.saveAlertSettings(next);
    if (next.anyEnabled) {
      unawaited(_notifications.requestPermissions());
    }
    unawaited(
      _notifications.syncDailyBrief(
        settings: next,
        location: _location,
        weather: _weather,
        lang: _resolvedLocale,
        unit: _unit,
      ),
    );
    unawaited(
      _bridge.scheduleBackgroundSync({
        'lat': _location.lat,
        'lon': _location.lon,
        'city': _location.name,
        'unit': _unit.code,
        'lang': _resolvedLocale,
        'stormAlerts': next.stormAlerts,
        'rainAlerts': next.rainAlerts,
        'highUvAlerts': next.highUvAlerts,
      }),
    );
    _emit();
  }

  Future<bool> sendTestNotification() {
    return _notifications.sendTestNotification(
      lang: _resolvedLocale,
      location: _location,
      weather: _weather,
      unit: _unit,
    );
  }

  Future<bool> clearCache() => _storage.clearWeatherCache();

  Future<bool> syncWidgetData() async {
    final data = _weather;
    if (data == null) return false;
    final today = data.daily.isNotEmpty ? data.daily.first : null;
    final stage = stageDefinitionFor(
      resolveStage(
        weatherCode: data.current.weatherCode,
        isDay: data.current.isDay,
        localTimeIso: data.current.timeIso,
        sunriseIso: today?.sunriseIso,
        sunsetIso: today?.sunsetIso,
        windSpeed: data.current.windSpeed ?? 0,
        windGusts: data.current.windGusts ?? 0,
      ),
    );
    final payload = NativeBridge.buildWidgetPayload(
      city: _location.name,
      temp: formatTemp(data.current.temp, unit: _unit, includeUnit: false),
      stageId: stage.id.name,
      stageIndex: stage.index,
      stageTitle: stage.fullTitle(_resolvedLocale),
      condition: describeWmoCode(
        data.current.weatherCode,
        isDay: data.current.isDay,
        lang: _resolvedLocale,
      ),
      minTemp: formatTemp(today?.tempMin, unit: _unit, includeUnit: false),
      maxTemp: formatTemp(today?.tempMax, unit: _unit, includeUnit: false),
      wind: jsRound(data.current.windSpeed ?? 0),
      rainProb: data.current.precipProbability > 0
          ? data.current.precipProbability
          : (today?.precipProbMax ?? 0),
      unit: _unit.code,
      lang: _resolvedLocale,
      lat: _location.lat,
      lon: _location.lon,
      updatedAt: formatClockTime(data.current.timeIso),
      hex: stage.hex,
    );
    return _bridge.updateWidgetData(payload);
  }

  Future<bool> requestPinWidget() => _bridge.requestPinWidget();

  Future<bool> savePosterToGallery(
    Uint8List pngBytes, {
    String? filename,
  }) {
    final slug = activeStage.id.name;
    final safeName = filename ??
        'moodtime_${slug}_${DateTime.now().millisecondsSinceEpoch}.png';
    return _bridge.saveImageToGallery(pngBytes, safeName);
  }

  Future<void> applyDeepLink(MoodtimeDeepLink link) async {
    switch (link.type) {
      case DeepLinkType.stage:
        if (link.stageId != null) {
          setStageOverride(link.stageId);
        }
        break;
      case DeepLinkType.city:
        if (link.location != null) {
          await selectCity(link.location!, mode: LocationMode.manual);
        }
        break;
      case DeepLinkType.camera:
        _demoScreenHint = DemoScreenHint.camera;
        _emit();
        break;
      case DeepLinkType.home:
        resetToToday();
        break;
      case DeepLinkType.unknown:
        break;
    }
  }

  void dismissBanner() {
    if (_banner == null) return;
    _banner = null;
    _emit();
  }

  void onAppLifecyclePaused() {
    _sensors.pause();
  }

  void onAppLifecycleResumed() {
    if (!_isDemoMode) {
      _sensors.resume();
    }
  }

  /// Loads deterministic rich data for demos, verification, and store screenshots.
  ///
  /// Supported [scenario] values: `tormenta`, `despejado`, `forecast`,
  /// `atmosphere`, `camera`, `sensors`, `widgets`, `cities`, or any [StageId] name.
  void loadDemoScenario(String scenario, {String lang = 'es'}) {
    final key = scenario.trim().toLowerCase();
    final resolvedLang = lang.toLowerCase().startsWith('en') ? 'en' : 'es';

    _isDemoMode = true;
    _isLoading = false;
    _isRefreshing = false;
    _banner = null;
    _localePref = resolvedLang == 'en' ? AppLocalePref.en : AppLocalePref.es;
    _resolvedLocale = resolvedLang;
    _quote = QuotesService.fallbackQuote;
    _favorites = [
      kQuickCities[0], // Gualeguaychú
      kQuickCities[1], // Buenos Aires
      kQuickCities[5], // Bariloche
    ];
    _recents = [
      kQuickCities[0],
      kQuickCities[6], // Montevideo
      kQuickCities[7], // Madrid
      kQuickCities[8], // Tokio
    ];

    StageId targetStage = StageId.tormenta;
    LocationInfo targetCity = kQuickCities[0];
    DemoScreenHint hint = DemoScreenHint.live;

    switch (key) {
      case 'forecast':
        targetStage = StageId.parcial;
        hint = DemoScreenHint.forecast;
        break;
      case 'atmosphere':
        targetStage = StageId.despejado;
        hint = DemoScreenHint.atmosphere;
        break;
      case 'camera':
        targetStage = StageId.amanecer;
        hint = DemoScreenHint.camera;
        break;
      case 'sensors':
        targetStage = StageId.viento;
        hint = DemoScreenHint.sensors;
        break;
      case 'widgets':
        targetStage = StageId.despejado;
        hint = DemoScreenHint.widgets;
        break;
      case 'cities':
        targetStage = StageId.parcial;
        hint = DemoScreenHint.cities;
        break;
      default:
        final parsed = parseStageId(key);
        if (parsed != null) {
          targetStage = parsed;
        }
        hint = DemoScreenHint.live;
        break;
    }

    if (targetStage == StageId.nieve) {
      targetCity = kQuickCities[5]; // Bariloche
    } else if (targetStage == StageId.noche) {
      targetCity = kQuickCities[8]; // Tokio
    } else if (targetStage == StageId.viento) {
      targetCity = kQuickCities[6]; // Montevideo
    }

    _location = targetCity;
    _stageOverride = targetStage;
    _selectedDayIndex = 0;
    _demoScreenHint = hint;
    _weather = _buildDemoWeather(stage: targetStage, city: targetCity);
    _lastUpdated = DateTime(2026, 12, 26, 14, 15);

    _sensors.injectDemoTelemetry(
      pressureHpa: switch (targetStage) {
        StageId.tormenta => 1002.8,
        StageId.lluvia => 1006.4,
        StageId.nieve => 912.6,
        StageId.viento => 1005.1,
        _ => 1016.2,
      },
      seaLevelPressureHpa: _weather!.current.pressure ?? 1013.2,
      headingDeg: targetStage == StageId.viento ? 236 : 142,
      tiltX: 0.14,
      tiltY: -0.08,
      lux: switch (targetStage) {
        StageId.noche => 12,
        StageId.tormenta => 160,
        StageId.despejado => 84500,
        StageId.amanecer => 1240,
        _ => 6400,
      },
      trend: switch (targetStage) {
        StageId.tormenta ||
        StageId.lluvia ||
        StageId.viento =>
          BarometerTrend.falling,
        StageId.despejado || StageId.amanecer => BarometerTrend.rising,
        _ => BarometerTrend.steady,
      },
    );

    _emit();
  }

  WeatherData _buildDemoWeather({
    required StageId stage,
    required LocationInfo city,
  }) {
    final spec = switch (stage) {
      StageId.amanecer => (
          code: 1,
          isDay: 1,
          time: '2026-12-26T06:15',
          temp: 16.4,
          feels: 15.8,
          hum: 72.0,
          cloud: 22.0,
          pres: 1015.4,
          wind: 11.0,
          dir: 65.0,
          gust: 18.0,
          uv: 1.5,
          vis: 16000.0,
          rain: 10,
        ),
      StageId.despejado => (
          code: 0,
          isDay: 1,
          time: '2026-12-26T14:15',
          temp: 26.4,
          feels: 27.1,
          hum: 46.0,
          cloud: 6.0,
          pres: 1018.2,
          wind: 14.0,
          dir: 45.0,
          gust: 22.0,
          uv: 7.4,
          vis: 24000.0,
          rain: 5,
        ),
      StageId.parcial => (
          code: 2,
          isDay: 1,
          time: '2026-12-26T13:30',
          temp: 22.8,
          feels: 23.0,
          hum: 58.0,
          cloud: 48.0,
          pres: 1014.6,
          wind: 16.0,
          dir: 110.0,
          gust: 25.0,
          uv: 5.8,
          vis: 18000.0,
          rain: 20,
        ),
      StageId.cubierto => (
          code: 3,
          isDay: 1,
          time: '2026-12-26T12:45',
          temp: 18.2,
          feels: 17.6,
          hum: 74.0,
          cloud: 96.0,
          pres: 1011.0,
          wind: 19.0,
          dir: 180.0,
          gust: 31.0,
          uv: 2.8,
          vis: 12000.0,
          rain: 30,
        ),
      StageId.niebla => (
          code: 45,
          isDay: 1,
          time: '2026-12-26T08:20',
          temp: 11.6,
          feels: 11.0,
          hum: 96.0,
          cloud: 100.0,
          pres: 1019.0,
          wind: 6.0,
          dir: 90.0,
          gust: 10.0,
          uv: 1.0,
          vis: 600.0,
          rain: 15,
        ),
      StageId.lluvia => (
          code: 63,
          isDay: 1,
          time: '2026-12-26T16:10',
          temp: 16.9,
          feels: 16.2,
          hum: 88.0,
          cloud: 94.0,
          pres: 1008.2,
          wind: 24.0,
          dir: 200.0,
          gust: 38.0,
          uv: 1.8,
          vis: 5200.0,
          rain: 85,
        ),
      StageId.tormenta => (
          code: 95,
          isDay: 1,
          time: '2026-12-26T17:40',
          temp: 19.4,
          feels: 20.6,
          hum: 91.0,
          cloud: 100.0,
          pres: 1004.5,
          wind: 36.0,
          dir: 225.0,
          gust: 64.0,
          uv: 1.2,
          vis: 3400.0,
          rain: 92,
        ),
      StageId.nieve => (
          code: 75,
          isDay: 1,
          time: '2026-12-26T11:30',
          temp: -1.4,
          feels: -5.8,
          hum: 89.0,
          cloud: 98.0,
          pres: 1009.4,
          wind: 22.0,
          dir: 260.0,
          gust: 38.0,
          uv: 2.1,
          vis: 1800.0,
          rain: 80,
        ),
      StageId.viento => (
          code: 1,
          isDay: 1,
          time: '2026-12-26T15:20',
          temp: 18.6,
          feels: 15.2,
          hum: 48.0,
          cloud: 28.0,
          pres: 1007.0,
          wind: 46.0,
          dir: 240.0,
          gust: 72.0,
          uv: 6.1,
          vis: 19000.0,
          rain: 15,
        ),
      StageId.noche => (
          code: 0,
          isDay: 0,
          time: '2026-12-26T22:45',
          temp: 14.2,
          feels: 13.8,
          hum: 54.0,
          cloud: 4.0,
          pres: 1020.4,
          wind: 9.0,
          dir: 315.0,
          gust: 14.0,
          uv: 0.0,
          vis: 22000.0,
          rain: 0,
        ),
    };

    const dates = [
      '2026-12-26',
      '2026-12-27',
      '2026-12-28',
      '2026-12-29',
      '2026-12-30',
      '2026-12-31',
      '2027-01-01',
    ];
    final dailyCodes = [spec.code, 2, 0, 61, 95, 3, 1];
    final dailyMaxs = [
      spec.temp + 3,
      spec.temp + 4,
      spec.temp + 5,
      spec.temp + 1,
      spec.temp - 1,
      spec.temp + 2,
      spec.temp + 4,
    ];
    final dailyMins = [
      spec.temp - 7,
      spec.temp - 6,
      spec.temp - 5,
      spec.temp - 6,
      spec.temp - 8,
      spec.temp - 7,
      spec.temp - 5,
    ];
    final dailyRain = [spec.rain, 25, 5, 72, 88, 30, 10];
    final dailyPrecip = [
      spec.rain >= 60 ? 12.4 : 0.0,
      0.8,
      0.0,
      6.4,
      19.2,
      0.6,
      0.0,
    ];
    final dailyWind = [spec.wind, 18.0, 14.0, 26.0, 42.0, 20.0, 15.0];
    final dailyGusts = [spec.gust, 28.0, 21.0, 40.0, 66.0, 32.0, 24.0];

    final daily = List.generate(7, (d) {
      final meta = formatDayMeta(dates[d], d, lang: 'es');
      final minT = dailyMins[d];
      final maxT = dailyMaxs[d];
      final hourly = List.generate(24, (h) {
        final hh = h.toString().padLeft(2, '0');
        // Smooth diurnal curve: trough around 04:00, peak around 16:00.
        final wave =
            (0.5 + 0.5 * math.sin((h - 10.0) * math.pi / 12.0)).clamp(0.0, 1.0);
        final t = minT + (maxT - minT) * wave;
        // Smooth precipitation probability bell curve peaking in afternoon.
        final peakHour = d == 0 ? 16.0 : (14.0 + (d % 3) * 2.0);
        final dist = (h - peakHour).abs().clamp(0.0, 12.0);
        final rainFactor = 0.25 + 0.75 * math.exp(-(dist * dist) / 22.0);
        final hourRain = (dailyRain[d] * rainFactor).round().clamp(0, 100);
        final isNow = d == 0 && h == 14;
        return HourlyForecast(
          timeIso: '${dates[d]}T$hh:00',
          hourLabel: isNow ? 'Ahora' : '$hh:00',
          isNow: isNow,
          temp: double.parse(t.toStringAsFixed(1)),
          precipProb: hourRain,
          weatherCode: dailyCodes[d],
          isDay: (h >= 6 && h <= 19) ? 1 : 0,
        );
      });

      return DailyForecast(
        dateIso: dates[d],
        dayLabel: meta.dayLabel,
        fullDayLabel: meta.fullDayLabel,
        dateLabel: meta.dateLabel,
        weatherCode: dailyCodes[d],
        tempMax: double.parse(maxT.toStringAsFixed(1)),
        tempMin: double.parse(minT.toStringAsFixed(1)),
        feelsLikeMax: double.parse((maxT + 0.8).toStringAsFixed(1)),
        feelsLikeMin: double.parse((minT - 0.6).toStringAsFixed(1)),
        sunriseIso: '${dates[d]}T05:44',
        sunsetIso: '${dates[d]}T19:56',
        uvMax: d == 2 ? 9.0 : (d == 4 ? 3.5 : 7.0),
        precipProbMax: dailyRain[d],
        precipSum: dailyPrecip[d],
        windMax: dailyWind[d],
        windGustsMax: dailyGusts[d],
        windDirection: d == 0 ? spec.dir : (90.0 + d * 35) % 360,
        humidityAvg: d == 0 ? jsRound(spec.hum) : 60 + (d * 4) % 25,
        cloudCoverAvg: d == 0 ? jsRound(spec.cloud) : (d.isEven ? 20 : 75),
        pressureAvg: jsRound(spec.pres) + (d.isEven ? 1 : -1),
        visibilityMeters: d == 0 ? spec.vis : 16000.0,
        hourly: hourly,
      );
    });

    final current = CurrentWeather(
      timeIso: spec.time,
      temp: spec.temp,
      feelsLike: spec.feels,
      humidity: spec.hum,
      isDay: spec.isDay,
      weatherCode: spec.code,
      cloudCover: spec.cloud,
      pressure: spec.pres,
      windSpeed: spec.wind,
      windDirection: spec.dir,
      windGusts: spec.gust,
      uvIndex: spec.uv,
      visibilityMeters: spec.vis,
      precipProbability: spec.rain,
    );

    final mins = daily.map((d) => d.tempMin!).reduce((a, b) => a < b ? a : b);
    final maxs = daily.map((d) => d.tempMax!).reduce((a, b) => a > b ? a : b);

    return WeatherData(
      current: current,
      hourly: daily.first.hourly,
      daily: daily,
      weekMin: mins,
      weekMax: maxs,
      meta: WeatherMeta(
        timezone: city.timezone.isNotEmpty ? city.timezone : 'UTC',
        timezoneAbbreviation: 'GMT-3',
        utcOffsetSeconds: -10800,
      ),
    );
  }

  static Future<GpsPositionResult> _defaultGpsProvider() async {
    if (kIsWeb) {
      return const GpsPositionResult(status: GpsResultStatus.unsupported);
    }
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const GpsPositionResult(status: GpsResultStatus.serviceDisabled);
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const GpsPositionResult(status: GpsResultStatus.denied);
        }
      }
      if (permission == LocationPermission.deniedForever) {
        return const GpsPositionResult(status: GpsResultStatus.deniedForever);
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 9),
        ),
      );
      return GpsPositionResult(
        status: GpsResultStatus.ok,
        lat: pos.latitude,
        lon: pos.longitude,
      );
    } on TimeoutException {
      return const GpsPositionResult(status: GpsResultStatus.timeout);
    } catch (_) {
      return const GpsPositionResult(status: GpsResultStatus.unavailable);
    }
  }

  void _emit() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_deepLinkSub?.cancel());
    _api.dispose();
    _quotes.dispose();
    _sensors.dispose();
    super.dispose();
  }
}
