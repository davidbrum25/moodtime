/// Open-Meteo URL construction, payload normalization, and geocoding helpers.
///
/// Mirrors `js/weather-api.js` and location cache key utilities from `js/location.js`.
library;

import '../models/location_models.dart';
import '../models/weather_models.dart';
import 'stage_engine.dart';

const String kOpenMeteoForecastBase = 'https://api.open-meteo.com/v1/forecast';
const String kOpenMeteoGeocodeBase =
    'https://geocoding-api.open-meteo.com/v1/search';
const String kReverseBdcBase =
    'https://api.bigdatacloud.net/data/reverse-geocode-client';
const String kReverseNominatimBase =
    'https://nominatim.openstreetmap.org/reverse';

const Duration kWeatherCacheFreshDuration = Duration(minutes: 45);

const List<String> kCurrentWeatherVars = [
  'temperature_2m',
  'apparent_temperature',
  'relative_humidity_2m',
  'is_day',
  'weather_code',
  'cloud_cover',
  'pressure_msl',
  'wind_speed_10m',
  'wind_direction_10m',
  'wind_gusts_10m',
  'uv_index',
];

const List<String> kHourlyWeatherVars = [
  'temperature_2m',
  'relative_humidity_2m',
  'precipitation_probability',
  'weather_code',
  'is_day',
  'cloud_cover',
  'pressure_msl',
  'visibility',
];

const List<String> kDailyWeatherVars = [
  'weather_code',
  'temperature_2m_max',
  'temperature_2m_min',
  'apparent_temperature_max',
  'apparent_temperature_min',
  'sunrise',
  'sunset',
  'uv_index_max',
  'precipitation_probability_max',
  'precipitation_sum',
  'wind_speed_10m_max',
  'wind_gusts_10m_max',
  'wind_direction_10m_dominant',
];

const List<String> _dayNamesEs = [
  'Dom',
  'Lun',
  'Mar',
  'Mié',
  'Jue',
  'Vie',
  'Sáb',
];
const List<String> _fullDayNamesEs = [
  'Domingo',
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
];
const List<String> _monthNamesEs = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

const List<String> _dayNamesEn = [
  'Sun',
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
];
const List<String> _fullDayNamesEn = [
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
];
const List<String> _monthNamesEn = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

final RegExp _bidiCharsRegex = RegExp(r'[\u200e\u200f\u202a-\u202e\u2066-\u2069]');
final RegExp _adminPrefixRegex =
    RegExp(r'^(departamento|partido|municipio|comuna)\b', caseSensitive: false);

/// Remove invisible Unicode bidi markers (e.g. `\u200e` from BigDataCloud) and trim.
String cleanPlaceName(String? value) {
  if (value == null) return '';
  return value.replaceAll(_bidiCharsRegex, '').trim();
}

/// Find the hourly index matching the target city's current wall-clock hour ("YYYY-MM-DDTHH").
int findCurrentHourIndex(List<dynamic> hourlyTimes, String? currentTimeIso) {
  if (hourlyTimes.isEmpty) return 0;
  if (currentTimeIso != null && currentTimeIso.length >= 13) {
    final prefix = currentTimeIso.substring(0, 13);
    for (var i = 0; i < hourlyTimes.length; i++) {
      final t = hourlyTimes[i];
      if (t is String && t.startsWith(prefix)) return i;
    }
  }
  return 0;
}

class DayMeta {
  const DayMeta({
    required this.dayLabel,
    required this.fullDayLabel,
    required this.dateLabel,
  });

  final String dayLabel;
  final String fullDayLabel;
  final String dateLabel;
}

bool _isEn(String lang) => lang.toLowerCase().startsWith('en');

/// Formats short date ("7 dic" / "7 Dec") from "YYYY-MM-DD".
String formatShortDate(String? dateIso, {String lang = 'es'}) {
  if (dateIso == null || dateIso.isEmpty) return '';
  final parts = dateIso.split('-').map(int.tryParse).toList();
  if (parts.length != 3 || parts.any((n) => n == null)) return '';
  final monthIdx = parts[1]! - 1;
  final months = _isEn(lang) ? _monthNamesEn : _monthNamesEs;
  final month = (monthIdx >= 0 && monthIdx < months.length) ? months[monthIdx] : '';
  return '${parts[2]} $month'.trim();
}

/// Formats localized day label metadata matching `js/weather-api.js`.
DayMeta formatDayMeta(String? dateIso, int index, {String lang = 'es'}) {
  final en = _isEn(lang);
  final dateLabel = formatShortDate(dateIso, lang: lang);
  if (index == 0) {
    return DayMeta(
      dayLabel: en ? 'Today' : 'Hoy',
      fullDayLabel: en ? 'Today' : 'Hoy',
      dateLabel: dateLabel,
    );
  }
  if (index == 1) {
    return DayMeta(
      dayLabel: en ? 'Tomorrow' : 'Mañana',
      fullDayLabel: en ? 'Tomorrow' : 'Mañana',
      dateLabel: dateLabel,
    );
  }
  if (dateIso == null || dateIso.isEmpty) {
    return DayMeta(dayLabel: '—', fullDayLabel: '—', dateLabel: dateLabel);
  }
  final parts = dateIso.split('-').map(int.tryParse).toList();
  if (parts.length != 3 || parts.any((n) => n == null)) {
    return DayMeta(dayLabel: '—', fullDayLabel: '—', dateLabel: dateLabel);
  }
  // Dart DateTime.weekday: Monday=1..Sunday=7 -> map Sunday to 0 like JS getUTCDay().
  final utcDay = DateTime.utc(parts[0]!, parts[1]!, parts[2]!).weekday % 7;
  final shortNames = en ? _dayNamesEn : _dayNamesEs;
  final fullNames = en ? _fullDayNamesEn : _fullDayNamesEs;
  return DayMeta(
    dayLabel: shortNames[utcDay],
    fullDayLabel: fullNames[utcDay],
    dateLabel: dateLabel,
  );
}

/// Convenience helper returning localized labels for a normalized [DailyForecast].
DayMeta localizedDayMeta(DailyForecast day, int index, {String lang = 'es'}) {
  return formatDayMeta(day.dateIso, index, lang: lang);
}

double? _meanFinite(Iterable<dynamic> values) {
  var sum = 0.0;
  var count = 0;
  for (final raw in values) {
    final v = _toFiniteDouble(raw);
    if (v != null) {
      sum += v;
      count += 1;
    }
  }
  return count == 0 ? null : sum / count;
}

double? _toFiniteDouble(dynamic value) {
  if (value is num) {
    final d = value.toDouble();
    return d.isFinite ? d : null;
  }
  if (value is String) {
    final parsed = double.tryParse(value);
    return (parsed != null && parsed.isFinite) ? parsed : null;
  }
  return null;
}

int? _toInt(dynamic value) {
  final d = _toFiniteDouble(value);
  return d != null ? jsRound(d) : null;
}

dynamic _at(dynamic list, int index) {
  if (list is List && index >= 0 && index < list.length) {
    return list[index];
  }
  return null;
}

/// Build the exact Open-Meteo forecast URL (11 current, 8 hourly, 13 daily vars).
Uri buildWeatherUrl(double lat, double lon) {
  return Uri.parse(kOpenMeteoForecastBase).replace(
    queryParameters: {
      'latitude': lat.toStringAsFixed(4),
      'longitude': lon.toStringAsFixed(4),
      'current': kCurrentWeatherVars.join(','),
      'hourly': kHourlyWeatherVars.join(','),
      'daily': kDailyWeatherVars.join(','),
      'timezone': 'auto',
      'forecast_days': '7',
    },
  );
}

/// Normalize an Open-Meteo forecast payload into Moodtime's 7-day + 24h + current structure.
WeatherData normalizeWeatherPayload(Map<String, dynamic> raw) {
  final currentRaw = raw['current'];
  final hourlyRaw = raw['hourly'];
  final dailyRaw = raw['daily'];

  if (currentRaw is! Map || hourlyRaw is! Map || dailyRaw is! Map) {
    throw const FormatException('Respuesta meteorológica incompleta');
  }

  final currentMap = Map<String, dynamic>.from(currentRaw);
  final hourlyMap = Map<String, dynamic>.from(hourlyRaw);
  final dailyMap = Map<String, dynamic>.from(dailyRaw);

  final hourlyTimes =
      hourlyMap['time'] is List ? hourlyMap['time'] as List<dynamic> : const [];
  final currentTimeIso = currentMap['time'] as String? ?? '';
  final curIdx = findCurrentHourIndex(hourlyTimes, currentTimeIso);

  final currentUvRaw = currentMap.containsKey('uv_index')
      ? _toFiniteDouble(currentMap['uv_index'])
      : null;
  final fallbackHourlyUv = _toFiniteDouble(_at(hourlyMap['uv_index'], curIdx));

  final current = CurrentWeather(
    timeIso: currentTimeIso,
    temp: _toFiniteDouble(currentMap['temperature_2m']),
    feelsLike: _toFiniteDouble(currentMap['apparent_temperature']),
    humidity: _toFiniteDouble(currentMap['relative_humidity_2m']),
    isDay: _toInt(currentMap['is_day']) ?? 1,
    weatherCode: _toInt(currentMap['weather_code']) ?? 0,
    cloudCover: _toFiniteDouble(currentMap['cloud_cover']),
    pressure: _toFiniteDouble(currentMap['pressure_msl']),
    windSpeed: _toFiniteDouble(currentMap['wind_speed_10m']),
    windDirection: _toFiniteDouble(currentMap['wind_direction_10m']),
    windGusts: _toFiniteDouble(currentMap['wind_gusts_10m']),
    uvIndex: currentUvRaw ?? fallbackHourlyUv,
    visibilityMeters: _toFiniteDouble(_at(hourlyMap['visibility'], curIdx)),
    precipProbability:
        _toInt(_at(hourlyMap['precipitation_probability'], curIdx)) ?? 0,
  );

  final hourly = <HourlyForecast>[];
  final endIdx = (curIdx + 24) < hourlyTimes.length
      ? (curIdx + 24)
      : hourlyTimes.length;
  for (var i = curIdx; i < endIdx; i++) {
    final timeIso = hourlyTimes[i] is String ? hourlyTimes[i] as String : '';
    final hourPart =
        timeIso.length >= 16 ? timeIso.substring(11, 16) : '--:--';
    final isNow = i == curIdx;
    hourly.add(
      HourlyForecast(
        timeIso: timeIso,
        hourLabel: isNow ? 'Ahora' : hourPart,
        isNow: isNow,
        temp: _toFiniteDouble(_at(hourlyMap['temperature_2m'], i)),
        precipProb:
            _toInt(_at(hourlyMap['precipitation_probability'], i)) ?? 0,
        weatherCode: _toInt(_at(hourlyMap['weather_code'], i)) ?? 0,
        isDay: _toInt(_at(hourlyMap['is_day'], i)) ?? 1,
      ),
    );
  }

  // Group all hourly indices by YYYY-MM-DD so each forecast day has its full 24h breakdown.
  final hourlyIndicesByDate = <String, List<int>>{};
  for (var h = 0; h < hourlyTimes.length; h++) {
    final timeIso = hourlyTimes[h];
    if (timeIso is! String || timeIso.length < 10) continue;
    final dateKey = timeIso.substring(0, 10);
    (hourlyIndicesByDate[dateKey] ??= <int>[]).add(h);
  }

  final dailyTimes =
      dailyMap['time'] is List ? dailyMap['time'] as List<dynamic> : const [];
  final daily = <DailyForecast>[];

  for (var i = 0; i < dailyTimes.length; i++) {
    final dateIso = dailyTimes[i] is String ? dailyTimes[i] as String : '';
    final meta = formatDayMeta(dateIso, i, lang: 'es');
    final dayIndices = hourlyIndicesByDate[dateIso] ?? const <int>[];
    final weatherCode = _toInt(_at(dailyMap['weather_code'], i)) ?? 0;

    final humidityAvgRaw = _meanFinite(
      dayIndices.map((idx) => _at(hourlyMap['relative_humidity_2m'], idx)),
    );
    final cloudsAvgRaw = _meanFinite(
      dayIndices.map((idx) => _at(hourlyMap['cloud_cover'], idx)),
    );
    final pressureAvgRaw = _meanFinite(
      dayIndices.map((idx) => _at(hourlyMap['pressure_msl'], idx)),
    );

    final visValues = <double>[];
    for (final idx in dayIndices) {
      final v = _toFiniteDouble(_at(hourlyMap['visibility'], idx));
      if (v != null) visValues.add(v);
    }

    double? visibilityMeters;
    if (visValues.isNotEmpty) {
      if (kFogCodes.contains(weatherCode)) {
        visibilityMeters = visValues.reduce((a, b) => a < b ? a : b);
      } else {
        visibilityMeters =
            visValues.reduce((a, b) => a + b) / visValues.length;
      }
    }

    final dayHourly = <HourlyForecast>[];
    final sliceCount = dayIndices.length < 24 ? dayIndices.length : 24;
    for (var s = 0; s < sliceCount; s++) {
      final idx = dayIndices[s];
      final timeIso =
          hourlyTimes[idx] is String ? hourlyTimes[idx] as String : '';
      final hourPart =
          timeIso.length >= 16 ? timeIso.substring(11, 16) : '--:--';
      final isNow = i == 0 && idx == curIdx;
      dayHourly.add(
        HourlyForecast(
          timeIso: timeIso,
          hourLabel: isNow ? 'Ahora' : hourPart,
          isNow: isNow,
          temp: _toFiniteDouble(_at(hourlyMap['temperature_2m'], idx)),
          precipProb:
              _toInt(_at(hourlyMap['precipitation_probability'], idx)) ?? 0,
          weatherCode: _toInt(_at(hourlyMap['weather_code'], idx)) ?? 0,
          isDay: _toInt(_at(hourlyMap['is_day'], idx)) ?? 1,
        ),
      );
    }

    daily.add(
      DailyForecast(
        dateIso: dateIso,
        dayLabel: meta.dayLabel,
        fullDayLabel: meta.fullDayLabel,
        dateLabel: meta.dateLabel,
        weatherCode: weatherCode,
        tempMax: _toFiniteDouble(_at(dailyMap['temperature_2m_max'], i)),
        tempMin: _toFiniteDouble(_at(dailyMap['temperature_2m_min'], i)),
        feelsLikeMax:
            _toFiniteDouble(_at(dailyMap['apparent_temperature_max'], i)),
        feelsLikeMin:
            _toFiniteDouble(_at(dailyMap['apparent_temperature_min'], i)),
        sunriseIso: _at(dailyMap['sunrise'], i) as String?,
        sunsetIso: _at(dailyMap['sunset'], i) as String?,
        uvMax: _toFiniteDouble(_at(dailyMap['uv_index_max'], i)),
        precipProbMax:
            _toInt(_at(dailyMap['precipitation_probability_max'], i)) ?? 0,
        precipSum: _toFiniteDouble(_at(dailyMap['precipitation_sum'], i)) ?? 0,
        windMax: _toFiniteDouble(_at(dailyMap['wind_speed_10m_max'], i)),
        windGustsMax:
            _toFiniteDouble(_at(dailyMap['wind_gusts_10m_max'], i)),
        windDirection:
            _toFiniteDouble(_at(dailyMap['wind_direction_10m_dominant'], i)),
        humidityAvg: humidityAvgRaw != null ? jsRound(humidityAvgRaw) : null,
        cloudCoverAvg: cloudsAvgRaw != null ? jsRound(cloudsAvgRaw) : null,
        pressureAvg: pressureAvgRaw != null ? jsRound(pressureAvgRaw) : null,
        visibilityMeters: visibilityMeters,
        hourly: dayHourly,
      ),
    );
  }

  final mins = daily.map((d) => d.tempMin).whereType<double>().toList();
  final maxs = daily.map((d) => d.tempMax).whereType<double>().toList();

  return WeatherData(
    current: current,
    hourly: hourly,
    daily: daily,
    weekMin: mins.isNotEmpty ? mins.reduce((a, b) => a < b ? a : b) : 0,
    weekMax: maxs.isNotEmpty ? maxs.reduce((a, b) => a > b ? a : b) : 30,
    meta: WeatherMeta(
      timezone: (raw['timezone'] as String?)?.isNotEmpty == true
          ? raw['timezone'] as String
          : 'UTC',
      timezoneAbbreviation: raw['timezone_abbreviation'] as String? ?? '',
      utcOffsetSeconds: _toInt(raw['utc_offset_seconds']) ?? 0,
    ),
  );
}

/// Format geographic coordinates label ("33.01° S, 58.52° O" / "W").
String formatCoordsLabel(double lat, double lon, {String lang = 'es'}) {
  final latAbs = lat.abs().toStringAsFixed(2);
  final lonAbs = lon.abs().toStringAsFixed(2);
  final latHem = lat >= 0 ? 'N' : 'S';
  final lonHem = lon >= 0 ? 'E' : (_isEn(lang) ? 'W' : 'O');
  return '$latAbs° $latHem, $lonAbs° $lonHem';
}

/// Pick the cleanest human city label from a BigDataCloud reverse geocode response.
LocationInfo extractReverseCity(
  Map<String, dynamic>? bdcData,
  double lat,
  double lon, {
  String lang = 'es',
}) {
  final locality = cleanPlaceName(bdcData?['locality'] as String?);
  final rawCity = cleanPlaceName(bdcData?['city'] as String?);
  final region = cleanPlaceName(bdcData?['principalSubdivision'] as String?);
  final country = cleanPlaceName(bdcData?['countryName'] as String?);
  final countryCode = cleanPlaceName(bdcData?['countryCode'] as String?);

  final cityIsAdmin = _adminPrefixRegex.hasMatch(rawCity);
  final name = locality.isNotEmpty
      ? locality
      : (!cityIsAdmin && rawCity.isNotEmpty
          ? rawCity
          : (rawCity.isNotEmpty
              ? rawCity
              : (region.isNotEmpty
                  ? region
                  : formatCoordsLabel(lat, lon, lang: lang))));

  return LocationInfo(
    name: name,
    region: region.isNotEmpty && region != name ? region : '',
    country: country,
    countryCode: countryCode,
    lat: lat,
    lon: lon,
    timezone: '',
    mode: LocationMode.geo,
  );
}

/// Extract city info from an OpenStreetMap Nominatim reverse-geocode JSON response.
LocationInfo? extractNominatimCity(
  Map<String, dynamic>? nomData,
  double lat,
  double lon,
) {
  final rawAddr = nomData?['address'];
  if (rawAddr is! Map) return null;
  final addr = Map<String, dynamic>.from(rawAddr);
  final name = cleanPlaceName(
    (addr['city'] ??
            addr['town'] ??
            addr['village'] ??
            addr['municipality'] ??
            addr['state'])
        as String?,
  );
  if (name.isEmpty) return null;
  final region = cleanPlaceName(addr['state'] as String?);
  final country = cleanPlaceName(addr['country'] as String?);
  final countryCode =
      cleanPlaceName(addr['country_code'] as String?).toUpperCase();

  return LocationInfo(
    name: name,
    region: region.isNotEmpty && region != name ? region : '',
    country: country,
    countryCode: countryCode,
    lat: lat,
    lon: lon,
    timezone: '',
    mode: LocationMode.geo,
  );
}

String? buildLocationCacheKey(LocationInfo? loc) {
  if (loc == null || !loc.lat.isFinite || !loc.lon.isFinite) return null;
  return loc.cacheKey;
}

bool isNearLocation(
  LocationInfo? a,
  LocationInfo? b, {
  double maxDeg = 0.02,
}) {
  if (a == null || b == null) return false;
  if (!a.lat.isFinite || !a.lon.isFinite || !b.lat.isFinite || !b.lon.isFinite) {
    return false;
  }
  return a.isNear(b, maxDeg: maxDeg);
}
