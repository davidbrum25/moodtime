import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:moodtime/l10n/app_strings.dart';
import 'package:moodtime/models/alert_settings.dart';
import 'package:moodtime/models/location_models.dart';
import 'package:moodtime/models/sensor_models.dart';
import 'package:moodtime/models/stage.dart';
import 'package:moodtime/models/weather_models.dart';
import 'package:moodtime/services/deep_link_service.dart';
import 'package:moodtime/services/native_bridge.dart';
import 'package:moodtime/services/quotes_service.dart';
import 'package:moodtime/services/sensor_service.dart';
import 'package:moodtime/services/storage_service.dart';
import 'package:moodtime/services/weather_api.dart';
import 'package:moodtime/services/weather_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeNativeBridge extends NativeBridge {
  final List<Map<String, dynamic>> widgetUpdates = [];
  final List<Map<String, dynamic>> syncConfigs = [];
  final StreamController<SensorSnapshot> controller =
      StreamController<SensorSnapshot>.broadcast();
  bool pinRequested = false;

  @override
  Future<SensorCapabilities> getSensorCapabilities() async {
    return const SensorCapabilities(
      hasBarometer: true,
      hasMagnetometer: true,
      hasAccelerometer: true,
      hasLightSensor: true,
      hasHaptics: true,
      supportsWidgets: true,
      supportsGallerySave: true,
    );
  }

  @override
  Stream<SensorSnapshot> sensorStream() => controller.stream;

  @override
  Future<bool> updateWidgetData(Map<String, dynamic> payload) async {
    widgetUpdates.add(payload);
    return true;
  }

  @override
  Future<bool> scheduleBackgroundSync(Map<String, dynamic> config) async {
    syncConfigs.add(config);
    return true;
  }

  @override
  Future<bool> requestPinWidget() async {
    pinRequested = true;
    return true;
  }

  @override
  Future<bool> saveImageToGallery(Uint8List pngBytes, String filename) async {
    return pngBytes.isNotEmpty && filename.endsWith('.png');
  }

  void dispose() {
    controller.close();
  }
}

Map<String, dynamic> _mockForecastJson({int code = 0, double temp = 24.0}) {
  const dates = [
    '2026-12-26',
    '2026-12-27',
    '2026-12-28',
    '2026-12-29',
    '2026-12-30',
    '2026-12-31',
    '2027-01-01',
  ];
  final times = <String>[];
  final temps = <double>[];
  final hum = <int>[];
  final rain = <int>[];
  final codes = <int>[];
  final isDay = <int>[];
  final clouds = <int>[];
  final pressure = <double>[];
  final vis = <double>[];

  for (var d = 0; d < dates.length; d++) {
    for (var h = 0; h < 24; h++) {
      times.add('${dates[d]}T${h.toString().padLeft(2, '0')}:00');
      temps.add(temp - 4 + (h % 8));
      hum.add(52);
      rain.add(d == 0 ? 15 : 25);
      codes.add(d == 1 ? 61 : code);
      isDay.add((h >= 6 && h <= 19) ? 1 : 0);
      clouds.add(20);
      pressure.add(1015.0);
      vis.add(20000.0);
    }
  }

  return {
    'timezone': 'America/Argentina/Cordoba',
    'timezone_abbreviation': 'GMT-3',
    'utc_offset_seconds': -10800,
    'current': {
      'time': '2026-12-26T14:00',
      'temperature_2m': temp,
      'apparent_temperature': temp + 0.5,
      'relative_humidity_2m': 48,
      'is_day': 1,
      'weather_code': code,
      'cloud_cover': 15,
      'pressure_msl': 1015.0,
      'wind_speed_10m': 14,
      'wind_direction_10m': 135,
      'wind_gusts_10m': 20,
      'uv_index': 6.0,
    },
    'hourly': {
      'time': times,
      'temperature_2m': temps,
      'relative_humidity_2m': hum,
      'precipitation_probability': rain,
      'weather_code': codes,
      'is_day': isDay,
      'cloud_cover': clouds,
      'pressure_msl': pressure,
      'visibility': vis,
    },
    'daily': {
      'time': dates,
      'weather_code': [code, 61, 95, 2, 3, 0, 1],
      'temperature_2m_max': [26, 22, 20, 24, 23, 25, 27],
      'temperature_2m_min': [14, 13, 12, 14, 13, 15, 16],
      'apparent_temperature_max': [26, 21, 19, 24, 22, 25, 27],
      'apparent_temperature_min': [13, 12, 11, 13, 12, 14, 15],
      'sunrise': dates.map((d) => '${d}T05:40').toList(),
      'sunset': dates.map((d) => '${d}T19:55').toList(),
      'uv_index_max': [7, 4, 3, 6, 5, 8, 9],
      'precipitation_probability_max': [15, 75, 90, 20, 15, 5, 10],
      'precipitation_sum': [0, 5.2, 14.0, 0, 0, 0, 0],
      'wind_speed_10m_max': [16, 24, 38, 18, 15, 12, 14],
      'wind_gusts_10m_max': [24, 38, 62, 26, 22, 18, 20],
      'wind_direction_10m_dominant': [90, 180, 225, 135, 270, 45, 0],
    },
  };
}

MockClient _buildMockHttpClient({bool failForecast = false}) {
  const jsonHeaders = {'content-type': 'application/json; charset=utf-8'};
  http.Response jsonResponse(Object body) => http.Response.bytes(
        utf8.encode(jsonEncode(body)),
        200,
        headers: jsonHeaders,
      );

  return MockClient((request) async {
    final url = request.url.toString();
    if (url.contains('api.open-meteo.com/v1/forecast')) {
      if (failForecast) {
        return http.Response('error', 503);
      }
      return jsonResponse(_mockForecastJson());
    }
    if (url.contains('geocoding-api.open-meteo.com')) {
      return jsonResponse({
        'results': [
          {
            'name': 'Mendoza',
            'admin1': 'Mendoza',
            'country': 'Argentina',
            'country_code': 'AR',
            'latitude': -32.89084,
            'longitude': -68.82717,
            'timezone': 'America/Argentina/Mendoza',
          },
        ],
      });
    }
    if (url.contains('bigdatacloud.net')) {
      return jsonResponse({
        'locality': 'Rosario\u200e',
        'city': 'Departamento Rosario',
        'principalSubdivision': 'Santa Fe',
        'countryName': 'Argentina',
        'countryCode': 'AR',
      });
    }
    if (url.contains('daily-quotes.json')) {
      return jsonResponse({
        'quotes': [
          {'id': 1, 'es': 'Frase de prueba.', 'en': 'Test quote.', 'author': 'BRUSAN'},
        ],
      });
    }
    return http.Response('not found', 404);
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('controller initializes with GPS, syncs widget payload, and updates settings', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    final bridge = _FakeNativeBridge();
    final client = _buildMockHttpClient();

    final controller = WeatherController(
      storage: storage,
      api: WeatherApi(client: client),
      quotes: QuotesService(client: client),
      bridge: bridge,
      gpsProvider: () async => const GpsPositionResult(
        status: GpsResultStatus.ok,
        lat: -32.94682,
        lon: -60.63932,
      ),
    );

    await controller.initialize(
      systemLanguageCode: 'es_AR',
      listenDeepLinks: false,
      initNotifications: false,
    );

    expect(controller.location.name, 'Rosario');
    expect(controller.location.mode, LocationMode.geo);
    expect(controller.weather, isNotNull);
    expect(controller.activeStageId, StageId.despejado);
    expect(controller.isLoading, isFalse);

    // Wait briefly for unawaited widget sync.
    await Future<void>.delayed(Duration.zero);
    expect(bridge.widgetUpdates, isNotEmpty);
    final payload = bridge.widgetUpdates.last;
    expect(payload['city'], 'Rosario');
    expect(payload['stageId'], 'despejado');
    expect(payload['unit'], 'C');
    expect(payload['hex'], '#D4A359');

    // Unit toggle persists & updates editorial brief and widget payload.
    await controller.toggleUnit();
    expect(controller.unit, TempUnit.f);
    expect(storage.loadUnit(), TempUnit.f);
    expect(controller.editorialBrief, contains('°F'));

    // Locale switch resolves cleanly.
    await controller.setLocalePref(AppLocalePref.en);
    expect(controller.resolvedLocale, 'en');
    expect(controller.strings.citiesTitle, 'Cities');
    expect(controller.editorialBrief, contains('Currently'));

    // System locale updates only when pref is auto.
    controller.onSystemLocaleChanged('es_AR');
    expect(controller.resolvedLocale, 'en');
    await controller.setLocalePref(AppLocalePref.auto, systemLanguageCode: 'en_US');
    expect(controller.resolvedLocale, 'en');
    controller.onSystemLocaleChanged('es_AR');
    expect(controller.resolvedLocale, 'es');

    // Stage override and day selection.
    controller.setStageOverride(StageId.tormenta);
    expect(controller.activeStageId, StageId.tormenta);
    expect(controller.isLiveStage, isFalse);
    controller.selectDay(2);
    expect(controller.selectedDayIndex, 2);
    expect(controller.isLiveStage, isTrue);
    expect(controller.activeStageId, StageId.tormenta);
    controller.resetToToday();
    expect(controller.selectedDayIndex, 0);
    expect(controller.activeStageId, StageId.despejado);

    // Favorites & recents.
    await controller.toggleFavorite(kQuickCities[4]);
    expect(controller.isFavorite(kQuickCities[4]), isTrue);
    await controller.toggleFavorite(kQuickCities[4]);
    expect(controller.isFavorite(kQuickCities[4]), isFalse);

    // Alert settings persistence.
    const nextAlerts = AlertSettings(
      stormAlerts: true,
      rainAlerts: false,
      highUvAlerts: true,
      dailyBriefEnabled: true,
      dailyBriefHour: 8,
      dailyBriefMinute: 15,
    );
    await controller.updateAlertSettings(nextAlerts);
    expect(storage.loadAlertSettings(), nextAlerts);
    expect(controller.alertSettings.formattedDailyBriefTime, '08:15');

    // City search.
    final results = await controller.searchCities('Mendoza');
    expect(results.length, 1);
    expect(results.first.name, 'Mendoza');
    expect(controller.searchStatusMessage, '1 resultado');
    controller.clearSearch();
    expect(controller.searchResults, isEmpty);

    // Deep links.
    await controller.applyDeepLink(
      DeepLinkService.parseUri(Uri.parse('moodtime://stage/nieve'))!,
    );
    expect(controller.activeStageId, StageId.nieve);
    await controller.applyDeepLink(
      DeepLinkService.parseUri(Uri.parse('moodtime://camera'))!,
    );
    expect(controller.demoScreenHint, DemoScreenHint.camera);

    controller.dispose();
    bridge.dispose();
  });

  test('offline fallback serves cached weather and warning banner when API fails', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    final bridge = _FakeNativeBridge();

    // Seed stale cache for default city.
    final okController = WeatherController(
      storage: storage,
      api: WeatherApi(client: _buildMockHttpClient()),
      quotes: QuotesService(client: _buildMockHttpClient()),
      bridge: bridge,
      gpsProvider: () async => const GpsPositionResult(status: GpsResultStatus.denied),
    );
    await okController.initialize(listenDeepLinks: false, initNotifications: false);
    expect(okController.location.name, kDefaultCity.name);
    expect(okController.weather, isNotNull);
    okController.dispose();

    // Now fail network calls and verify offline fallback banner.
    final failController = WeatherController(
      storage: storage,
      api: WeatherApi(client: _buildMockHttpClient(failForecast: true)),
      quotes: QuotesService(client: _buildMockHttpClient()),
      bridge: bridge,
      gpsProvider: () async => const GpsPositionResult(status: GpsResultStatus.denied),
    );
    await failController.refresh();
    expect(failController.weather, isNotNull);
    expect(failController.banner?.tone, BannerTone.warning);
    expect(failController.banner?.actionType, BannerAction.retry);

    failController.dispose();
    bridge.dispose();
  });

  test('loadDemoScenario supports all required scenarios in ES and EN', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    final bridge = _FakeNativeBridge();
    final controller = WeatherController(
      storage: storage,
      api: WeatherApi(client: _buildMockHttpClient()),
      quotes: QuotesService(client: _buildMockHttpClient()),
      bridge: bridge,
    );

    final scenarios = {
      'tormenta': (StageId.tormenta, DemoScreenHint.live),
      'despejado': (StageId.despejado, DemoScreenHint.live),
      'forecast': (StageId.parcial, DemoScreenHint.forecast),
      'atmosphere': (StageId.despejado, DemoScreenHint.atmosphere),
      'camera': (StageId.amanecer, DemoScreenHint.camera),
      'sensors': (StageId.viento, DemoScreenHint.sensors),
      'widgets': (StageId.despejado, DemoScreenHint.widgets),
      'cities': (StageId.parcial, DemoScreenHint.cities),
      'nieve': (StageId.nieve, DemoScreenHint.live),
      'noche': (StageId.noche, DemoScreenHint.live),
    };

    for (final entry in scenarios.entries) {
      controller.loadDemoScenario(entry.key, lang: 'en');
      expect(controller.isDemoMode, isTrue);
      expect(controller.resolvedLocale, 'en');
      expect(controller.activeStageId, entry.value.$1);
      expect(controller.demoScreenHint, entry.value.$2);
      expect(controller.weather, isNotNull);
      expect(controller.weather!.daily.length, 7);
      expect(controller.sensors.isDemoMode, isTrue);
      expect(controller.sensors.state.pressureHpa, isNotNull);
    }

    controller.loadDemoScenario('tormenta', lang: 'es');
    expect(controller.resolvedLocale, 'es');
    expect(controller.activeStage.fullTitle('es'), 'TORMENTA ELÉCTRICA');

    // Verify 24h demo hourly fixture progresses naturally across 00:00–05:00 and midday.
    controller.loadDemoScenario('forecast', lang: 'es');
    final overnightTemps = controller.weather!.hourly
        .take(6)
        .map((h) => h.temp)
        .toSet();
    expect(overnightTemps.length, greaterThanOrEqualTo(5));
    final rainValues = controller.weather!.hourly
        .map((h) => h.precipProb)
        .toSet();
    expect(rainValues.length, greaterThanOrEqualTo(5));

    controller.dispose();
    bridge.dispose();
  });

  test('SensorService smooths tilt parallax and tracks 30m pressure history', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();
    final bridge = _FakeNativeBridge();
    final sensors = SensorService(bridge: bridge, storage: storage);
    await sensors.initialize(autoStart: true);
    sensors.setSeaLevelPressure(1013.25);

    final t0 = DateTime.fromMillisecondsSinceEpoch(1700000000000);
    sensors.ingestSnapshot(
      SensorSnapshot(
        pressureHpa: 1012.0,
        headingDeg: -10,
        tiltX: 1.0,
        tiltY: -0.5,
        lux: 300,
        timestamp: t0,
      ),
    );
    expect(sensors.state.headingDeg, 350.0);
    expect(sensors.state.parallaxX, closeTo(0.18, 0.001));
    expect(sensors.state.parallaxY, closeTo(-0.09, 0.001));
    expect(sensors.state.pressureDeltaHpa, closeTo(-1.25, 0.001));
    expect(sensors.state.estimatedAltitudeM, isNotNull);

    sensors.ingestSnapshot(
      SensorSnapshot(
        pressureHpa: 1010.8,
        tiltX: 1.0,
        tiltY: -0.5,
        timestamp: t0.add(const Duration(minutes: 10)),
      ),
    );
    expect(sensors.state.trend, BarometerTrend.falling);
    expect(sensors.state.trendDeltaHpa, closeTo(-1.2, 0.001));
    expect(sensors.state.parallaxX, greaterThan(0.18));

    sensors.dispose();
    bridge.dispose();
  });
}
