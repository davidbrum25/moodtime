/// Atmospheric stage resolution, WMO decoding, formatting, and barometer math.
///
/// Mirrors `js/stages.js` with 100% behavioral parity plus English localization
/// and barometric altitude/trend helpers for native mobile sensors.
library;

import 'dart:math' as math;

import '../models/sensor_models.dart';
import '../models/stage.dart';
import '../models/weather_models.dart';

const Set<int> kThunderCodes = {95, 96, 99};
const Set<int> kSnowCodes = {71, 73, 75, 77, 85, 86};
const Set<int> kRainCodes = {
  51,
  53,
  55,
  56,
  57,
  61,
  63,
  65,
  66,
  67,
  80,
  81,
  82,
};
const Set<int> kFogCodes = {45, 48};

bool _isEn(String lang) => lang.toLowerCase().startsWith('en');

/// JavaScript-compatible `Math.round` (rounds half toward +infinity).
int jsRound(double value) => (value + 0.5).floor();

/// Parse wall-clock minutes ("HH:MM") from an ISO-like string without TZ drift.
int? parseMinutes(String? isoString) {
  if (isoString == null || isoString.isEmpty) return null;
  final match = RegExp(r'T(\d{2}):(\d{2})').firstMatch(isoString);
  if (match == null) return null;
  final hours = int.tryParse(match.group(1)!);
  final mins = int.tryParse(match.group(2)!);
  if (hours == null || mins == null) return null;
  return hours * 60 + mins;
}

/// Resolve one of the 10 canonical Moodtime stages from live weather, wind, and solar state.
StageId resolveStage({
  required num? weatherCode,
  required num? isDay,
  String? localTimeIso,
  String? sunriseIso,
  String? sunsetIso,
  num windSpeed = 0,
  num windGusts = 0,
}) {
  final code = weatherCode?.toInt();

  if (code != null && kThunderCodes.contains(code)) return StageId.tormenta;
  if (code != null && kSnowCodes.contains(code)) return StageId.nieve;
  if (code != null && kRainCodes.contains(code)) return StageId.lluvia;
  if (code != null && kFogCodes.contains(code)) return StageId.niebla;

  if (windSpeed >= 38 || windGusts >= 55) {
    return StageId.viento;
  }

  if (code == 3) {
    return StageId.cubierto;
  }

  final nowMin = parseMinutes(localTimeIso);
  final riseMin = parseMinutes(sunriseIso);
  final setMin = parseMinutes(sunsetIso);

  if ((isDay ?? 1) == 0) {
    if (nowMin != null &&
        riseMin != null &&
        nowMin >= riseMin - 45 &&
        nowMin < riseMin) {
      return StageId.amanecer;
    }
    return StageId.noche;
  }

  if (nowMin != null &&
      riseMin != null &&
      nowMin >= riseMin &&
      nowMin <= riseMin + 105) {
    return StageId.amanecer;
  }

  if (code == 0) {
    return StageId.despejado;
  }

  if (code == 1 && nowMin != null && setMin != null && nowMin >= setMin - 150) {
    return StageId.despejado;
  }

  if (code == 1 || code == 2) {
    return StageId.parcial;
  }

  return StageId.cubierto;
}

/// Resolve the atmospheric stage for a full forecast day without day/night/dawn drift.
StageId resolveDayStage(DailyForecast? day) {
  if (day == null) return StageId.cubierto;
  final gusts = (day.windGustsMax ?? 0) >= 65 ? day.windGustsMax! : 0;
  return resolveStage(
    weatherCode: day.weatherCode,
    isDay: 1,
    windSpeed: day.windMax ?? 0,
    windGusts: gusts,
  );
}

const Map<int, ({String day, String night})> _wmoLabelsEs = {
  0: (day: 'Despejado', night: 'Noche despejada'),
  1: (day: 'Mayormente despejado', night: 'Mayormente despejado'),
  2: (day: 'Parcialmente nublado', night: 'Algo nublado'),
  3: (day: 'Cubierto', night: 'Cubierto'),
  45: (day: 'Niebla', night: 'Niebla'),
  48: (day: 'Niebla con escarcha', night: 'Niebla con escarcha'),
  51: (day: 'Llovizna leve', night: 'Llovizna leve'),
  53: (day: 'Llovizna moderada', night: 'Llovizna moderada'),
  55: (day: 'Llovizna intensa', night: 'Llovizna intensa'),
  56: (day: 'Llovizna helada', night: 'Llovizna helada'),
  57: (day: 'Llovizna helada densa', night: 'Llovizna helada densa'),
  61: (day: 'Lluvia leve', night: 'Lluvia leve'),
  63: (day: 'Lluvia moderada', night: 'Lluvia moderada'),
  65: (day: 'Lluvia intensa', night: 'Lluvia intensa'),
  66: (day: 'Lluvia helada', night: 'Lluvia helada'),
  67: (day: 'Lluvia helada intensa', night: 'Lluvia helada intensa'),
  71: (day: 'Nieve leve', night: 'Nieve leve'),
  73: (day: 'Nieve moderada', night: 'Nieve moderada'),
  75: (day: 'Nieve intensa', night: 'Nieve intensa'),
  77: (day: 'Granizo fino', night: 'Granizo fino'),
  80: (day: 'Chaparrones leves', night: 'Chaparrones leves'),
  81: (day: 'Chaparrones moderados', night: 'Chaparrones moderados'),
  82: (day: 'Chaparrones intensos', night: 'Chaparrones intensos'),
  85: (day: 'Nevadas aisladas', night: 'Nevadas aisladas'),
  86: (day: 'Nevadas fuertes', night: 'Nevadas fuertes'),
  95: (day: 'Tormenta eléctrica', night: 'Tormenta eléctrica'),
  96: (day: 'Tormenta con granizo', night: 'Tormenta con granizo'),
  99: (
    day: 'Tormenta fuerte con granizo',
    night: 'Tormenta fuerte con granizo',
  ),
};

const Map<int, ({String day, String night})> _wmoLabelsEn = {
  0: (day: 'Clear', night: 'Clear night'),
  1: (day: 'Mostly clear', night: 'Mostly clear'),
  2: (day: 'Partly cloudy', night: 'Partly cloudy'),
  3: (day: 'Overcast', night: 'Overcast'),
  45: (day: 'Fog', night: 'Fog'),
  48: (day: 'Rime fog', night: 'Rime fog'),
  51: (day: 'Light drizzle', night: 'Light drizzle'),
  53: (day: 'Moderate drizzle', night: 'Moderate drizzle'),
  55: (day: 'Dense drizzle', night: 'Dense drizzle'),
  56: (day: 'Freezing drizzle', night: 'Freezing drizzle'),
  57: (day: 'Heavy freezing drizzle', night: 'Heavy freezing drizzle'),
  61: (day: 'Light rain', night: 'Light rain'),
  63: (day: 'Moderate rain', night: 'Moderate rain'),
  65: (day: 'Heavy rain', night: 'Heavy rain'),
  66: (day: 'Freezing rain', night: 'Freezing rain'),
  67: (day: 'Heavy freezing rain', night: 'Heavy freezing rain'),
  71: (day: 'Light snow', night: 'Light snow'),
  73: (day: 'Moderate snow', night: 'Moderate snow'),
  75: (day: 'Heavy snow', night: 'Heavy snow'),
  77: (day: 'Snow grains', night: 'Snow grains'),
  80: (day: 'Light showers', night: 'Light showers'),
  81: (day: 'Moderate showers', night: 'Moderate showers'),
  82: (day: 'Violent showers', night: 'Violent showers'),
  85: (day: 'Isolated snow showers', night: 'Isolated snow showers'),
  86: (day: 'Heavy snow showers', night: 'Heavy snow showers'),
  95: (day: 'Thunderstorm', night: 'Thunderstorm'),
  96: (day: 'Thunderstorm with hail', night: 'Thunderstorm with hail'),
  99: (
    day: 'Severe thunderstorm with hail',
    night: 'Severe thunderstorm with hail',
  ),
};

String describeWmoCode(num? code, {num isDay = 1, String lang = 'es'}) {
  final isEnglish = _isEn(lang);
  if (code == null || !code.isFinite) {
    return isEnglish ? 'Variable conditions' : 'Condición variable';
  }
  final map = isEnglish ? _wmoLabelsEn : _wmoLabelsEs;
  final entry = map[code.toInt()];
  if (entry == null) {
    return isEnglish ? 'Variable conditions' : 'Condición variable';
  }
  return isDay == 0 ? entry.night : entry.day;
}

int? convertTemp(num? celsius, TempUnit unit) {
  if (celsius == null || !celsius.isFinite) return null;
  final value = celsius.toDouble();
  if (unit == TempUnit.f) {
    return jsRound((value * 9) / 5 + 32);
  }
  return jsRound(value);
}

String formatTemp(
  num? celsius, {
  TempUnit unit = TempUnit.c,
  bool includeUnit = true,
}) {
  final val = convertTemp(celsius, unit);
  if (val == null) {
    return includeUnit ? '--${unit.symbol}' : '--°';
  }
  return includeUnit ? '$val${unit.symbol}' : '$val°';
}

String formatWindDir(num? deg, {String lang = 'es'}) {
  if (deg == null || !deg.isFinite) return '—';
  final dirs = _isEn(lang)
      ? const ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW']
      : const ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
  final normalized = ((deg.toDouble() % 360) + 360) % 360;
  final idx = jsRound(normalized / 45) % 8;
  return dirs[idx];
}

class VisibilityReading {
  const VisibilityReading({required this.label, required this.detail});

  final String label;
  final String detail;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is VisibilityReading &&
        other.label == label &&
        other.detail == detail;
  }

  @override
  int get hashCode => Object.hash(label, detail);

  @override
  String toString() => 'VisibilityReading(label: $label, detail: $detail)';
}

VisibilityReading formatVisibility(num? meters, {String lang = 'es'}) {
  final en = _isEn(lang);
  if (meters == null || !meters.isFinite) {
    return VisibilityReading(label: '—', detail: en ? 'No data' : 'Sin dato');
  }
  final km = meters.toDouble() / 1000.0;
  if (km >= 10) {
    return VisibilityReading(
      label: en ? 'High' : 'Alta',
      detail: '${jsRound(km)} km',
    );
  }
  if (km >= 4) {
    return VisibilityReading(
      label: en ? 'Moderate' : 'Media',
      detail: '${km.toStringAsFixed(1)} km',
    );
  }
  return VisibilityReading(
    label: en ? 'Low' : 'Baja',
    detail: '${km.toStringAsFixed(1)} km',
  );
}

class UvReading {
  const UvReading({required this.value, required this.label});

  final String value;
  final String label;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UvReading && other.value == value && other.label == label;
  }

  @override
  int get hashCode => Object.hash(value, label);

  @override
  String toString() => 'UvReading(value: $value, label: $label)';
}

UvReading formatUvLevel(num? uv, {String lang = 'es'}) {
  final en = _isEn(lang);
  if (uv == null || !uv.isFinite) {
    return UvReading(value: '—', label: en ? 'No data' : 'Sin dato');
  }
  final rounded = jsRound(uv.toDouble());
  if (rounded <= 2) {
    return UvReading(value: '$rounded', label: en ? 'Low' : 'Bajo');
  }
  if (rounded <= 5) {
    return UvReading(value: '$rounded', label: en ? 'Moderate' : 'Moderado');
  }
  if (rounded <= 7) {
    return UvReading(value: '$rounded', label: en ? 'High' : 'Alto');
  }
  if (rounded <= 10) {
    return UvReading(value: '$rounded', label: en ? 'Very high' : 'Muy alto');
  }
  return UvReading(value: '$rounded', label: en ? 'Extreme' : 'Extremo');
}

String formatClockTime(String? isoString) {
  if (isoString == null || isoString.isEmpty) return '--:--';
  final match = RegExp(r'T(\d{2}:\d{2})').firstMatch(isoString);
  return match != null ? match.group(1)! : '--:--';
}

String buildEditorialBrief(
  CurrentWeather current,
  DailyForecast? dailyToday, {
  TempUnit unit = TempUnit.c,
  String lang = 'es',
}) {
  final en = _isEn(lang);
  final cond = describeWmoCode(
    current.weatherCode,
    isDay: current.isDay,
    lang: lang,
  ).toLowerCase();
  final feels = formatTemp(current.feelsLike, unit: unit);
  final wind = jsRound(current.windSpeed ?? 0);
  final dir = formatWindDir(current.windDirection, lang: lang);
  final maxT =
      dailyToday != null ? formatTemp(dailyToday.tempMax, unit: unit) : null;
  final minT =
      dailyToday != null ? formatTemp(dailyToday.tempMin, unit: unit) : null;
  final rainProb = current.precipProbability > 0
      ? current.precipProbability
      : (dailyToday?.precipProbMax ?? 0);

  if (en) {
    final parts = [
      'Currently $cond, feels like $feels with $dir wind at $wind km/h.',
    ];
    if (maxT != null && minT != null) {
      var range = 'Range from $minT to $maxT';
      if (rainProb >= 35) {
        range += ', with a $rainProb% chance of precipitation.';
      } else {
        range += ', with no significant rain expected.';
      }
      parts.add(range);
    }
    return parts.join(' ');
  }

  final parts = [
    'Ahora $cond con térmica de $feels y viento $dir a $wind km/h.',
  ];
  if (maxT != null && minT != null) {
    var range = 'Amplitud térmica de $minT a $maxT';
    if (rainProb >= 35) {
      range += ', con $rainProb% de probabilidad de precipitaciones.';
    } else {
      range += ', sin lluvias significativas previstas.';
    }
    parts.add(range);
  }
  return parts.join(' ');
}

String buildDayEditorialBrief(
  DailyForecast? day, {
  TempUnit unit = TempUnit.c,
  String lang = 'es',
}) {
  final en = _isEn(lang);
  if (day == null) {
    return en
        ? 'Checking daily forecast…'
        : 'Consultando proyección del día…';
  }

  final rawLabel = (day.fullDayLabel.trim().isNotEmpty
          ? day.fullDayLabel
          : day.dayLabel)
      .trim();
  final lowerLabel = rawLabel.toLowerCase();
  final cond = describeWmoCode(day.weatherCode, isDay: 1, lang: lang).toLowerCase();
  final minT = formatTemp(day.tempMin, unit: unit);
  final maxT = formatTemp(day.tempMax, unit: unit);
  final rainProb = day.precipProbMax;
  final hasPrecipSum = day.precipSum.isFinite && day.precipSum >= 0.2;
  final hasWind = day.windMax != null && day.windMax!.isFinite;
  final dir = formatWindDir(day.windDirection, lang: lang);

  if (en) {
    String dayPhrase = 'for the day';
    final localizedDay = _translateDayLabelToEn(lowerLabel);
    if (localizedDay == 'today' || localizedDay == 'tomorrow') {
      dayPhrase = 'for $localizedDay';
    } else if (localizedDay.isNotEmpty && localizedDay != '—') {
      dayPhrase = 'for $localizedDay';
    }
    final firstSentence =
        '${dayPhrase[0].toUpperCase()}${dayPhrase.substring(1)}, expect $cond with a low of $minT and high of $maxT.';

    final String rainClause;
    if (rainProb >= 35) {
      rainClause = hasPrecipSum
          ? '$rainProb% chance of precipitation (${day.precipSum.toStringAsFixed(1)} mm)'
          : '$rainProb% chance of precipitation';
    } else {
      rainClause = 'No significant rain expected';
    }

    final String? windClause = hasWind
        ? (dir != '—'
            ? '$dir wind up to ${jsRound(day.windMax!)} km/h'
            : 'wind up to ${jsRound(day.windMax!)} km/h')
        : null;

    final secondSentence =
        windClause != null ? '$rainClause and $windClause.' : '$rainClause.';
    return '$firstSentence $secondSentence';
  }

  String dayPhrase = 'para la jornada';
  if (lowerLabel == 'hoy' || lowerLabel == 'mañana') {
    dayPhrase = 'para $lowerLabel';
  } else if (lowerLabel.isNotEmpty && lowerLabel != '—') {
    dayPhrase = 'para el $lowerLabel';
  }

  final firstSentence =
      '${dayPhrase[0].toUpperCase()}${dayPhrase.substring(1)} se espera $cond, con mínima de $minT y máxima de $maxT.';

  final String rainClause;
  if (rainProb >= 35) {
    rainClause = hasPrecipSum
        ? '$rainProb% de probabilidad de precipitaciones (${day.precipSum.toStringAsFixed(1)} mm)'
        : '$rainProb% de probabilidad de precipitaciones';
  } else {
    rainClause = 'Sin lluvias significativas previstas';
  }

  final String? windClause = hasWind
      ? (dir != '—'
          ? 'viento $dir hasta ${jsRound(day.windMax!)} km/h'
          : 'viento hasta ${jsRound(day.windMax!)} km/h')
      : null;

  final secondSentence =
      windClause != null ? '$rainClause y $windClause.' : '$rainClause.';

  return '$firstSentence $secondSentence';
}

String _translateDayLabelToEn(String lowerEs) {
  switch (lowerEs) {
    case 'hoy':
    case 'today':
      return 'today';
    case 'mañana':
    case 'tomorrow':
      return 'tomorrow';
    case 'domingo':
      return 'Sunday';
    case 'dom':
      return 'Sun';
    case 'lunes':
      return 'Monday';
    case 'lun':
      return 'Mon';
    case 'martes':
      return 'Tuesday';
    case 'mar':
      return 'Tue';
    case 'miércoles':
    case 'miercoles':
      return 'Wednesday';
    case 'mié':
    case 'mie':
      return 'Wed';
    case 'jueves':
      return 'Thursday';
    case 'jue':
      return 'Thu';
    case 'viernes':
      return 'Friday';
    case 'vie':
      return 'Fri';
    case 'sábado':
    case 'sabado':
      return 'Saturday';
    case 'sáb':
    case 'sab':
      return 'Sat';
    default:
      return lowerEs;
  }
}

/// Hypsometric altitude estimation in meters using local pressure vs sea-level pressure.
///
/// Formula: `44330 * (1 - pow(pLocal / pSeaLevel, 1 / 5.255))`.
double? estimateAltitudeMeters({
  required double? localPressureHpa,
  required double? seaLevelPressureHpa,
}) {
  if (localPressureHpa == null ||
      seaLevelPressureHpa == null ||
      !localPressureHpa.isFinite ||
      !seaLevelPressureHpa.isFinite ||
      localPressureHpa <= 0 ||
      seaLevelPressureHpa <= 0) {
    return null;
  }
  return 44330.0 *
      (1.0 - math.pow(localPressureHpa / seaLevelPressureHpa, 1.0 / 5.255));
}

/// Computes barometric trend and delta (newest minus oldest) across a sample window.
({BarometerTrend trend, double deltaHpa}) computeBarometerTrend(
  List<PressureSample> samples, {
  Duration window = const Duration(minutes: 30),
  double thresholdHpa = 0.6,
}) {
  if (samples.length < 2) {
    return (trend: BarometerTrend.steady, deltaHpa: 0.0);
  }
  final newest = samples.last;
  final cutoffMs = newest.timestampMs - window.inMilliseconds;
  PressureSample baseline = samples.first;
  for (final sample in samples) {
    if (sample.timestampMs >= cutoffMs) {
      baseline = sample;
      break;
    }
  }
  final delta = newest.pressureHpa - baseline.pressureHpa;
  if (delta >= thresholdHpa) {
    return (trend: BarometerTrend.rising, deltaHpa: delta);
  }
  if (delta <= -thresholdHpa) {
    return (trend: BarometerTrend.falling, deltaHpa: delta);
  }
  return (trend: BarometerTrend.steady, deltaHpa: delta);
}
