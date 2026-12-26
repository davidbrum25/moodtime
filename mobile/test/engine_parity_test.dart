import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:moodtime/engine/stage_engine.dart';
import 'package:moodtime/engine/weather_normalizer.dart';
import 'package:moodtime/l10n/app_strings.dart';
import 'package:moodtime/models/alert_settings.dart';
import 'package:moodtime/models/location_models.dart';
import 'package:moodtime/models/sensor_models.dart';
import 'package:moodtime/models/stage.dart';
import 'package:moodtime/models/weather_models.dart';
import 'package:moodtime/services/deep_link_service.dart';
import 'package:moodtime/services/notification_service.dart';
import 'package:moodtime/services/quotes_service.dart';
import 'package:moodtime/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _buildSampleRawPayload({
  bool includeCurrentUv = true,
  double? currentUv = 6.4,
  bool includeHourlyUv = false,
}) {
  const dates = [
    '2026-12-07',
    '2026-12-08',
    '2026-12-09',
    '2026-12-10',
    '2026-12-11',
    '2026-12-12',
    '2026-12-13',
  ];

  final hourlyTime = <String>[];
  final temp = <double>[];
  final humidity = <int>[];
  final precipProb = <int>[];
  final hWeatherCode = <int>[];
  final isDay = <int>[];
  final cloudCover = <int>[];
  final pressure = <int>[];
  final visibility = <int>[];
  final uvIndex = <double>[];

  for (var d = 0; d < dates.length; d++) {
    for (var h = 0; h < 24; h++) {
      final hh = h.toString().padLeft(2, '0');
      hourlyTime.add('${dates[d]}T$hh:00');
      temp.add((15 + d + (h % 8)).toDouble());
      humidity.add(d == 2 ? 90 : 50 + d);
      precipProb.add(d == 1 ? 80 : 10);
      hWeatherCode.add(d == 2 ? 45 : (d == 1 ? 61 : 0));
      isDay.add((h >= 6 && h <= 19) ? 1 : 0);
      cloudCover.add(d == 2 ? 100 : 20 + d * 5);
      pressure.add(1010 + d);
      visibility.add(d == 2 ? (h == 5 ? 600 : 5400) : (h.isEven ? 18000 : 22000));
      uvIndex.add((d == 0 && h == 14) ? 4.2 : 1.0);
    }
  }

  final current = <String, dynamic>{
    'time': '2026-12-07T14:15',
    'temperature_2m': 23.4,
    'apparent_temperature': 22.9,
    'relative_humidity_2m': 48,
    'is_day': 1,
    'weather_code': 0,
    'cloud_cover': 15,
    'pressure_msl': 1012,
    'wind_speed_10m': 14,
    'wind_direction_10m': 135,
    'wind_gusts_10m': 22,
  };
  if (includeCurrentUv) {
    current['uv_index'] = currentUv;
  }

  final hourly = <String, dynamic>{
    'time': hourlyTime,
    'temperature_2m': temp,
    'relative_humidity_2m': humidity,
    'precipitation_probability': precipProb,
    'weather_code': hWeatherCode,
    'is_day': isDay,
    'cloud_cover': cloudCover,
    'pressure_msl': pressure,
    'visibility': visibility,
  };
  if (includeHourlyUv) {
    hourly['uv_index'] = uvIndex;
  }

  return {
    'timezone': 'America/Argentina/Cordoba',
    'timezone_abbreviation': 'GMT-3',
    'utc_offset_seconds': -10800,
    'current': current,
    'hourly': hourly,
    'daily': {
      'time': dates,
      'weather_code': [0, 61, 45, 2, 3, 95, 1],
      'temperature_2m_max': [26, 21, 19, 24, 22, 20, 27],
      'temperature_2m_min': [14, 13, 12, 14, 13, 12, 15],
      'apparent_temperature_max': [26, 20, 19, 24, 21, 19, 28],
      'apparent_temperature_min': [13, 12, 11, 13, 12, 11, 14],
      'sunrise': dates.map((d) => '${d}T05:38').toList(),
      'sunset': dates.map((d) => '${d}T19:52').toList(),
      'uv_index_max': [8, 4, 3, 7, 5, 4, 9],
      'precipitation_probability_max': [10, 80, 30, 15, 25, 90, 5],
      'precipitation_sum': [0, 9.2, 0.4, 0, 0.2, 18.5, 0],
      'wind_speed_10m_max': [18, 25, 10, 16, 20, 34, 14],
      'wind_gusts_10m_max': [28, 42, 18, 24, 31, 56, 22],
      'wind_direction_10m_dominant': [90, 180, 45, 135, 270, 225, 0],
    },
  };
}

void main() {
  test('parseMinutes extracts wall-clock minutes without TZ shift', () {
    expect(parseMinutes('2026-11-23T06:15'), 375);
    expect(parseMinutes('2026-11-23T23:45'), 1425);
    expect(parseMinutes('invalid'), isNull);
    expect(parseMinutes(null), isNull);
  });

  test('resolveStage covers all 10 weather conditions accurately', () {
    const rise = '2026-11-23T05:45';
    const set = '2026-11-23T19:45';

    expect(
      resolveStage(
        weatherCode: 95,
        isDay: 1,
        localTimeIso: '2026-11-23T14:00',
        sunriseIso: rise,
        sunsetIso: set,
      ),
      StageId.tormenta,
    );
    expect(
      resolveStage(
        weatherCode: 73,
        isDay: 1,
        localTimeIso: '2026-11-23T14:00',
        sunriseIso: rise,
        sunsetIso: set,
      ),
      StageId.nieve,
    );
    expect(
      resolveStage(
        weatherCode: 61,
        isDay: 0,
        localTimeIso: '2026-11-23T22:00',
        sunriseIso: rise,
        sunsetIso: set,
      ),
      StageId.lluvia,
    );
    expect(
      resolveStage(
        weatherCode: 45,
        isDay: 1,
        localTimeIso: '2026-11-23T09:00',
        sunriseIso: rise,
        sunsetIso: set,
      ),
      StageId.niebla,
    );
    expect(
      resolveStage(
        weatherCode: 1,
        isDay: 1,
        localTimeIso: '2026-11-23T15:00',
        windSpeed: 42,
        sunriseIso: rise,
        sunsetIso: set,
      ),
      StageId.viento,
    );
    expect(
      resolveStage(
        weatherCode: 2,
        isDay: 1,
        localTimeIso: '2026-11-23T15:00',
        windSpeed: 20,
        windGusts: 55,
        sunriseIso: rise,
        sunsetIso: set,
      ),
      StageId.viento,
    );
    expect(
      resolveStage(
        weatherCode: 3,
        isDay: 1,
        localTimeIso: '2026-11-23T13:00',
        sunriseIso: rise,
        sunsetIso: set,
      ),
      StageId.cubierto,
    );
    expect(
      resolveStage(
        weatherCode: 1,
        isDay: 1,
        localTimeIso: '2026-11-23T06:30',
        sunriseIso: rise,
        sunsetIso: set,
      ),
      StageId.amanecer,
    );
    expect(
      resolveStage(
        weatherCode: 0,
        isDay: 0,
        localTimeIso: '2026-11-23T05:15',
        sunriseIso: rise,
        sunsetIso: set,
      ),
      StageId.amanecer,
    );
    expect(
      resolveStage(
        weatherCode: 0,
        isDay: 1,
        localTimeIso: '2026-11-23T14:00',
        sunriseIso: rise,
        sunsetIso: set,
      ),
      StageId.despejado,
    );
    expect(
      resolveStage(
        weatherCode: 1,
        isDay: 1,
        localTimeIso: '2026-11-23T18:00',
        sunriseIso: rise,
        sunsetIso: set,
      ),
      StageId.despejado,
    );
    expect(
      resolveStage(
        weatherCode: 2,
        isDay: 1,
        localTimeIso: '2026-11-23T12:00',
        sunriseIso: rise,
        sunsetIso: set,
      ),
      StageId.parcial,
    );
    expect(
      resolveStage(
        weatherCode: 0,
        isDay: 0,
        localTimeIso: '2026-11-23T23:00',
        sunriseIso: rise,
        sunsetIso: set,
      ),
      StageId.noche,
    );
  });

  test('all 10 stage titles are weather-descriptive without color names', () {
    expect(kStagesOrder.length, 10);
    final forbidden = RegExp(
      r'(grafito|cobalto|silíceo|siliceo|mineral|arena|dorado|humo|graphite|cobalt|silica|amber|gold)',
      caseSensitive: false,
    );
    for (final id in kStagesOrder) {
      final stage = kStages[id]!;
      expect(forbidden.hasMatch('${stage.fullTitle('es')} ${stage.shortLabel('es')}'), isFalse);
      expect(forbidden.hasMatch('${stage.fullTitle('en')} ${stage.shortLabel('en')}'), isFalse);
    }
    expect(kStages[StageId.despejado]!.ink, StageInk.dark);
    expect(kStages[StageId.tormenta]!.layout, StageLayout.split);
    expect(kStages[StageId.noche]!.index, '10');
    expect(kStages[StageId.amanecer]!.index, '01');
  });

  test('resolveDayStage maps daily conditions without night or dawn drift', () {
    expect(resolveDayStage(null), StageId.cubierto);
    expect(
      resolveDayStage(
        const DailyForecast(
          dateIso: '2026-12-07',
          dayLabel: 'Hoy',
          fullDayLabel: 'Hoy',
          dateLabel: '7 dic',
          weatherCode: 95,
          tempMax: 24,
          tempMin: 15,
          windMax: 12,
        ),
      ),
      StageId.tormenta,
    );
    expect(
      resolveDayStage(
        const DailyForecast(
          dateIso: '2026-12-07',
          dayLabel: 'Hoy',
          fullDayLabel: 'Hoy',
          dateLabel: '7 dic',
          weatherCode: 2,
          tempMax: 24,
          tempMin: 15,
          windMax: 28,
          windGustsMax: 68,
        ),
      ),
      StageId.viento,
    );
    for (final code in [0, 1, 2, 3, 45, 61, 71, 95]) {
      final stage = resolveDayStage(
        DailyForecast(
          dateIso: '2026-12-07',
          dayLabel: 'Hoy',
          fullDayLabel: 'Hoy',
          dateLabel: '7 dic',
          weatherCode: code,
          tempMax: 24,
          tempMin: 15,
          windMax: 10,
        ),
      );
      expect(stage, isNot(StageId.noche));
      expect(stage, isNot(StageId.amanecer));
    }
  });

  test('cleanPlaceName and reverse geocoding helpers work accurately', () {
    expect(cleanPlaceName('Gualeguaychú\u200e'), 'Gualeguaychú');
    expect(cleanPlaceName(' \u200fBuenos Aires '), 'Buenos Aires');

    final bdc = {
      'locality': 'Gualeguaychú\u200e',
      'city': 'Departamento Gualeguaychú',
      'principalSubdivision': 'Entre Ríos',
      'countryName': 'Argentina',
      'countryCode': 'AR',
    };
    final result = extractReverseCity(bdc, -33.0094, -58.5172);
    expect(result.name, 'Gualeguaychú');
    expect(result.region, 'Entre Ríos');
    expect(result.countryCode, 'AR');

    final nom = extractNominatimCity(
      {
        'address': {
          'town': 'Colón',
          'state': 'Entre Ríos',
          'country': 'Argentina',
          'country_code': 'ar',
        },
      },
      -32.22,
      -58.14,
    );
    expect(nom?.name, 'Colón');
    expect(nom?.countryCode, 'AR');

    expect(formatCoordsLabel(-33.00777, -58.51836, lang: 'es'), '33.01° S, 58.52° O');
    expect(formatCoordsLabel(-33.00777, -58.51836, lang: 'en'), '33.01° S, 58.52° W');
  });

  test('findCurrentHourIndex aligns to remote city wall-clock hour string', () {
    const hourlyTimes = [
      '2026-11-24T09:00',
      '2026-11-24T10:00',
      '2026-11-24T11:00',
      '2026-11-24T12:00',
    ];
    expect(findCurrentHourIndex(hourlyTimes, '2026-11-24T11:15'), 2);
    expect(findCurrentHourIndex(hourlyTimes, '2026-11-24T15:00'), 0);
  });

  test('ES and EN temperature, wind, visibility, UV, clock, and WMO formatting', () {
    expect(convertTemp(20, TempUnit.c), 20);
    expect(convertTemp(20, TempUnit.f), 68);
    expect(formatTemp(14.4, unit: TempUnit.c), '14°C');
    expect(formatTemp(14.4, unit: TempUnit.f), '58°F');
    expect(formatTemp(null, unit: TempUnit.c), '--°C');

    expect(formatWindDir(225, lang: 'es'), 'SO');
    expect(formatWindDir(225, lang: 'en'), 'SW');
    expect(formatWindDir(270, lang: 'es'), 'O');
    expect(formatWindDir(270, lang: 'en'), 'W');

    expect(
      formatVisibility(24000, lang: 'es'),
      const VisibilityReading(label: 'Alta', detail: '24 km'),
    );
    expect(
      formatVisibility(2500, lang: 'es'),
      const VisibilityReading(label: 'Baja', detail: '2.5 km'),
    );
    expect(
      formatVisibility(24000, lang: 'en'),
      const VisibilityReading(label: 'High', detail: '24 km'),
    );
    expect(
      formatVisibility(6200, lang: 'en'),
      const VisibilityReading(label: 'Moderate', detail: '6.2 km'),
    );

    expect(
      formatUvLevel(6.4, lang: 'es'),
      const UvReading(value: '6', label: 'Alto'),
    );
    expect(
      formatUvLevel(9.0, lang: 'en'),
      const UvReading(value: '9', label: 'Very high'),
    );

    expect(formatClockTime('2026-12-07T05:38'), '05:38');
    expect(formatClockTime('bad'), '--:--');

    expect(describeWmoCode(95, isDay: 1, lang: 'es'), 'Tormenta eléctrica');
    expect(describeWmoCode(95, isDay: 1, lang: 'en'), 'Thunderstorm');
    expect(describeWmoCode(0, isDay: 0, lang: 'es'), 'Noche despejada');
    expect(describeWmoCode(0, isDay: 0, lang: 'en'), 'Clear night');
  });

  test('buildDayEditorialBrief matches JS Spanish parity and produces English', () {
    const tomorrowRain = DailyForecast(
      dateIso: '2026-12-08',
      dayLabel: 'Mañana',
      fullDayLabel: 'Mañana',
      dateLabel: '8 dic',
      weatherCode: 63,
      tempMin: 14,
      tempMax: 21,
      precipProbMax: 80,
      precipSum: 8.4,
      windMax: 24,
      windDirection: 225,
    );
    expect(
      buildDayEditorialBrief(tomorrowRain, unit: TempUnit.c, lang: 'es'),
      'Para mañana se espera lluvia moderada, con mínima de 14°C y máxima de 21°C. 80% de probabilidad de precipitaciones (8.4 mm) y viento SO hasta 24 km/h.',
    );
    expect(
      buildDayEditorialBrief(tomorrowRain, unit: TempUnit.c, lang: 'en'),
      'For tomorrow, expect moderate rain with a low of 14°C and high of 21°C. 80% chance of precipitation (8.4 mm) and SW wind up to 24 km/h.',
    );

    const wedClear = DailyForecast(
      dateIso: '2026-12-09',
      dayLabel: 'Mié',
      fullDayLabel: 'Miércoles',
      dateLabel: '9 dic',
      weatherCode: 0,
      tempMin: 10,
      tempMax: 25,
      precipProbMax: 10,
      precipSum: 0,
      windMax: 15,
      windDirection: 45,
    );
    expect(
      buildDayEditorialBrief(wedClear, unit: TempUnit.f, lang: 'es'),
      'Para el miércoles se espera despejado, con mínima de 50°F y máxima de 77°F. Sin lluvias significativas previstas y viento NE hasta 15 km/h.',
    );
  });

  test('buildWeatherUrl emits exact 11 current, 8 hourly, and 13 daily vars', () {
    final uri = buildWeatherUrl(-33.009412, -58.517249);
    expect('${uri.scheme}://${uri.host}${uri.path}', 'https://api.open-meteo.com/v1/forecast');
    expect(uri.queryParameters['latitude'], '-33.0094');
    expect(uri.queryParameters['longitude'], '-58.5172');
    expect(uri.queryParameters['timezone'], 'auto');
    expect(uri.queryParameters['forecast_days'], '7');
    expect(uri.queryParameters['current']!.split(',').length, 11);
    expect(uri.queryParameters['hourly']!.split(',').length, 8);
    expect(uri.queryParameters['daily']!.split(',').length, 13);
  });

  test('normalizeWeatherPayload builds 7-day breakdowns and preserves UV edge cases', () {
    final normalized = normalizeWeatherPayload(_buildSampleRawPayload());
    expect(normalized.daily.length, 7);
    expect(normalized.hourly.length, 24);
    expect(normalized.hourly.first.hourLabel, 'Ahora');
    expect(normalized.hourly.first.isNow, isTrue);
    expect(normalized.hourly.first.timeIso, '2026-12-07T14:00');
    expect(normalized.daily[0].fullDayLabel, 'Hoy');
    expect(normalized.daily[1].fullDayLabel, 'Mañana');
    expect(normalized.daily[2].fullDayLabel, 'Miércoles');
    expect(normalized.daily[0].visibilityMeters, 20000);
    expect(normalized.daily[2].visibilityMeters, 600);
    expect(normalized.daily[2].humidityAvg, 90);
    expect(normalized.daily[5].precipSum, 18.5);
    expect(normalized.current.uvIndex, 6.4);

    // Zero UV must be preserved rather than falling back to hourly.
    final zeroUv = normalizeWeatherPayload(
      _buildSampleRawPayload(currentUv: 0, includeHourlyUv: true),
    );
    expect(zeroUv.current.uvIndex, 0);

    // Omitted current UV falls back to hourly.uv_index[curIdx].
    final fallbackUv = normalizeWeatherPayload(
      _buildSampleRawPayload(includeCurrentUv: false, includeHourlyUv: true),
    );
    expect(fallbackUv.current.uvIndex, 4.2);

    // Missing both yields null.
    final missingUv = normalizeWeatherPayload(
      _buildSampleRawPayload(includeCurrentUv: false, includeHourlyUv: false),
    );
    expect(missingUv.current.uvIndex, isNull);
  });

  test('default city and 9 quick cities match js/location.js', () {
    expect(kDefaultCity.name, 'Gualeguaychú');
    expect(kDefaultCity.region, 'Entre Ríos');
    expect(kDefaultCity.countryCode, 'AR');
    expect(kDefaultCity.mode, LocationMode.fallback);
    expect(kQuickCities.length, 9);
    expect(kQuickCities.first.name, 'Gualeguaychú');
    expect(kQuickCities.last.name, 'Tokio');
  });

  test('StorageService per-city weather cache respects 45m TTL and offline fallback', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.create();

    const gchu = kDefaultCity;
    final nearbyGchu = gchu.copyWith(lat: -33.014, lon: -58.512);
    final bsAs = kQuickCities[1];
    final sample = normalizeWeatherPayload(_buildSampleRawPayload());
    final savedAt = DateTime.fromMillisecondsSinceEpoch(1700000000000);

    expect(await storage.saveCachedWeather(gchu, sample, now: savedAt), isTrue);
    expect(
      storage.loadCachedWeather(
        nearbyGchu,
        maxAge: kWeatherCacheFreshDuration,
        now: savedAt.add(const Duration(seconds: 10)),
      ),
      isNotNull,
    );
    expect(
      storage.loadCachedWeather(
        gchu,
        maxAge: kWeatherCacheFreshDuration,
        now: savedAt.add(kWeatherCacheFreshDuration + const Duration(seconds: 1)),
      ),
      isNull,
    );
    expect(
      storage.loadCachedWeather(
        gchu,
        maxAge: null,
        now: savedAt.add(const Duration(days: 3)),
      ),
      isNotNull,
    );
    expect(
      storage.loadCachedWeather(
        bsAs,
        maxAge: null,
        now: savedAt.add(const Duration(seconds: 10)),
      ),
      isNull,
    );
  });

  test('barometer altitude and trend math are accurate', () {
    final altSea = estimateAltitudeMeters(
      localPressureHpa: 1013.25,
      seaLevelPressureHpa: 1013.25,
    );
    expect(altSea, closeTo(0.0, 0.01));

    final expectedBariloche = 44330.0 * (1.0 - math.pow(912.6 / 1013.25, 1.0 / 5.255));
    final alt = estimateAltitudeMeters(
      localPressureHpa: 912.6,
      seaLevelPressureHpa: 1013.25,
    );
    expect(alt, closeTo(expectedBariloche, 0.01));
    expect(estimateAltitudeMeters(localPressureHpa: 0, seaLevelPressureHpa: 1013), isNull);

    final baseMs = 1700000000000;
    final falling = computeBarometerTrend([
      PressureSample(pressureHpa: 1012.0, timestampMs: baseMs),
      PressureSample(pressureHpa: 1010.8, timestampMs: baseMs + 900000),
    ]);
    expect(falling.trend, BarometerTrend.falling);
    expect(falling.deltaHpa, closeTo(-1.2, 0.001));

    final rising = computeBarometerTrend([
      PressureSample(pressureHpa: 1010.0, timestampMs: baseMs),
      PressureSample(pressureHpa: 1011.2, timestampMs: baseMs + 600000),
    ]);
    expect(rising.trend, BarometerTrend.rising);

    final steady = computeBarometerTrend([
      PressureSample(pressureHpa: 1010.0, timestampMs: baseMs),
      PressureSample(pressureHpa: 1010.2, timestampMs: baseMs + 600000),
    ]);
    expect(steady.trend, BarometerTrend.steady);

    final nativeCaps = SensorCapabilities.fromMap({
      'hasBarometer': true,
      'hasCompass': true,
      'hasGyroscope': true,
      'hasLight': false,
    });
    expect(nativeCaps.hasBarometer, isTrue);
    expect(nativeCaps.hasMagnetometer, isTrue);
    expect(nativeCaps.hasAccelerometer, isTrue);
    expect(nativeCaps.hasLightSensor, isFalse);
  });

  test('AppLocalePref resolution and QuotesService UTC day indexing', () {
    expect(resolveLocaleCode(AppLocalePref.es, systemLanguageCode: 'en'), 'es');
    expect(resolveLocaleCode(AppLocalePref.en, systemLanguageCode: 'es'), 'en');
    expect(resolveLocaleCode(AppLocalePref.auto, systemLanguageCode: 'es_AR'), 'es');
    expect(resolveLocaleCode(AppLocalePref.auto, systemLanguageCode: 'en_US'), 'en');
    expect(resolveLocaleCode(AppLocalePref.auto, systemLanguageCode: null), 'es');

    expect(
      QuotesService.dayIndexFor(DateTime(2026, 12, 26, 23, 59)),
      QuotesService.dayIndexFor(DateTime(2026, 12, 26, 0, 1)),
    );
    const list = [
      DailyQuote(id: 1, es: 'Uno', en: 'One', author: 'A'),
      DailyQuote(id: 2, es: 'Dos', en: 'Two', author: 'B'),
    ];
    final q1 = QuotesService.selectQuoteForDate(list, DateTime.utc(2026, 12, 26));
    final q2 = QuotesService.selectQuoteForDate(list, DateTime.utc(2026, 12, 27));
    expect(q1.id, isNot(q2.id));
    expect(list.first.textFor('en'), 'One');
    expect(list.first.textFor('es'), 'Uno');
  });

  test('DeepLinkService parses moodtime:// and brusan.ar/moodtime/ links', () {
    final stageLink = DeepLinkService.parseUri(Uri.parse('moodtime://stage/tormenta'));
    expect(stageLink?.type, DeepLinkType.stage);
    expect(stageLink?.stageId, StageId.tormenta);

    final cityLink = DeepLinkService.parseUri(
      Uri.parse('moodtime://city?lat=-34.61&lon=-58.38&name=Buenos%20Aires&cc=AR'),
    );
    expect(cityLink?.type, DeepLinkType.city);
    expect(cityLink?.location?.name, 'Buenos Aires');
    expect(cityLink?.location?.lat, closeTo(-34.61, 0.001));
    expect(cityLink?.location?.countryCode, 'AR');

    final camLink = DeepLinkService.parseUri(Uri.parse('moodtime://camera'));
    expect(camLink?.type, DeepLinkType.camera);

    final httpsStage = DeepLinkService.parseUri(
      Uri.parse('https://brusan.ar/moodtime/stage/despejado'),
    );
    expect(httpsStage?.type, DeepLinkType.stage);
    expect(httpsStage?.stageId, StageId.despejado);

    final httpsCam = DeepLinkService.parseUri(
      Uri.parse('https://brusan.ar/moodtime/camera'),
    );
    expect(httpsCam?.type, DeepLinkType.camera);

    expect(DeepLinkService.parseUri(Uri.parse('https://example.com/other')), isNull);
  });

  test('NotificationService.evaluateAlerts detects storm, rain >= 70%, and UV >= 8', () {
    final svc = NotificationService();
    const weather = WeatherData(
      current: CurrentWeather(
        timeIso: '2026-12-26T14:00',
        temp: 22,
        feelsLike: 23,
        humidity: 88,
        isDay: 1,
        weatherCode: 95,
        cloudCover: 98,
        pressure: 1004,
        windSpeed: 34,
        windDirection: 220,
        windGusts: 58,
        uvIndex: 8.4,
        visibilityMeters: 4000,
        precipProbability: 75,
      ),
      hourly: [],
      daily: [],
      weekMin: 14,
      weekMax: 26,
      meta: WeatherMeta(
        timezone: 'America/Argentina/Cordoba',
        timezoneAbbreviation: 'GMT-3',
        utcOffsetSeconds: -10800,
      ),
    );

    final all = svc.evaluateAlerts(
      weather: weather,
      location: kDefaultCity,
      settings: const AlertSettings(),
      lang: 'es',
      unit: TempUnit.c,
    );
    expect(all.map((e) => e.kind), containsAll(WeatherAlertKind.values));

    final stormOnly = svc.evaluateAlerts(
      weather: weather,
      location: kDefaultCity,
      settings: const AlertSettings(rainAlerts: false, highUvAlerts: false),
      lang: 'en',
      unit: TempUnit.f,
    );
    expect(stormOnly.length, 1);
    expect(stormOnly.first.kind, WeatherAlertKind.storm);
    expect(stormOnly.first.title, contains('Thunderstorm'));
  });
}
