/// Weather forecast models mirroring `normalizeWeatherPayload` in `js/weather-api.js`.
library;

enum TempUnit {
  c,
  f;

  String get code => this == TempUnit.f ? 'F' : 'C';
  String get symbol => '°$code';
  TempUnit get toggled => this == TempUnit.c ? TempUnit.f : TempUnit.c;

  static TempUnit fromCode(String? raw) {
    return raw?.toUpperCase() == 'F' ? TempUnit.f : TempUnit.c;
  }
}

class CurrentWeather {
  const CurrentWeather({
    required this.timeIso,
    required this.temp,
    required this.feelsLike,
    required this.humidity,
    required this.isDay,
    required this.weatherCode,
    required this.cloudCover,
    required this.pressure,
    required this.windSpeed,
    required this.windDirection,
    required this.windGusts,
    required this.uvIndex,
    required this.visibilityMeters,
    required this.precipProbability,
  });

  final String timeIso;
  final double? temp;
  final double? feelsLike;
  final double? humidity;
  final int isDay;
  final int weatherCode;
  final double? cloudCover;
  final double? pressure;
  final double? windSpeed;
  final double? windDirection;
  final double? windGusts;
  final double? uvIndex;
  final double? visibilityMeters;
  final int precipProbability;

  Map<String, dynamic> toJson() => {
        'timeIso': timeIso,
        'temp': temp,
        'feelsLike': feelsLike,
        'humidity': humidity,
        'isDay': isDay,
        'weatherCode': weatherCode,
        'cloudCover': cloudCover,
        'pressure': pressure,
        'windSpeed': windSpeed,
        'windDirection': windDirection,
        'windGusts': windGusts,
        'uvIndex': uvIndex,
        'visibilityMeters': visibilityMeters,
        'precipProbability': precipProbability,
      };

  factory CurrentWeather.fromJson(Map<String, dynamic> json) {
    return CurrentWeather(
      timeIso: json['timeIso'] as String? ?? '',
      temp: _toDouble(json['temp']),
      feelsLike: _toDouble(json['feelsLike']),
      humidity: _toDouble(json['humidity']),
      isDay: _toInt(json['isDay']) ?? 1,
      weatherCode: _toInt(json['weatherCode']) ?? 0,
      cloudCover: _toDouble(json['cloudCover']),
      pressure: _toDouble(json['pressure']),
      windSpeed: _toDouble(json['windSpeed']),
      windDirection: _toDouble(json['windDirection']),
      windGusts: _toDouble(json['windGusts']),
      uvIndex: _toDouble(json['uvIndex']),
      visibilityMeters: _toDouble(json['visibilityMeters']),
      precipProbability: _toInt(json['precipProbability']) ?? 0,
    );
  }
}

class HourlyForecast {
  const HourlyForecast({
    required this.timeIso,
    required this.hourLabel,
    required this.isNow,
    required this.temp,
    required this.precipProb,
    required this.weatherCode,
    required this.isDay,
  });

  final String timeIso;
  final String hourLabel;
  final bool isNow;
  final double? temp;
  final int precipProb;
  final int weatherCode;
  final int isDay;

  String displayHourLabel(String lang) {
    if (isNow) {
      return lang.toLowerCase().startsWith('en') ? 'Now' : 'Ahora';
    }
    return hourLabel;
  }

  Map<String, dynamic> toJson() => {
        'timeIso': timeIso,
        'hourLabel': hourLabel,
        'isNow': isNow,
        'temp': temp,
        'precipProb': precipProb,
        'weatherCode': weatherCode,
        'isDay': isDay,
      };

  factory HourlyForecast.fromJson(Map<String, dynamic> json) {
    return HourlyForecast(
      timeIso: json['timeIso'] as String? ?? '',
      hourLabel: json['hourLabel'] as String? ?? '--:--',
      isNow: json['isNow'] == true,
      temp: _toDouble(json['temp']),
      precipProb: _toInt(json['precipProb']) ?? 0,
      weatherCode: _toInt(json['weatherCode']) ?? 0,
      isDay: _toInt(json['isDay']) ?? 1,
    );
  }
}

class DailyForecast {
  const DailyForecast({
    required this.dateIso,
    required this.dayLabel,
    required this.fullDayLabel,
    required this.dateLabel,
    required this.weatherCode,
    required this.tempMax,
    required this.tempMin,
    this.feelsLikeMax,
    this.feelsLikeMin,
    this.sunriseIso,
    this.sunsetIso,
    this.uvMax,
    this.precipProbMax = 0,
    this.precipSum = 0,
    this.windMax,
    this.windGustsMax,
    this.windDirection,
    this.humidityAvg,
    this.cloudCoverAvg,
    this.pressureAvg,
    this.visibilityMeters,
    this.hourly = const [],
  });

  final String dateIso;
  final String dayLabel;
  final String fullDayLabel;
  final String dateLabel;
  final int weatherCode;
  final double? tempMax;
  final double? tempMin;
  final double? feelsLikeMax;
  final double? feelsLikeMin;
  final String? sunriseIso;
  final String? sunsetIso;
  final double? uvMax;
  final int precipProbMax;
  final double precipSum;
  final double? windMax;
  final double? windGustsMax;
  final double? windDirection;
  final int? humidityAvg;
  final int? cloudCoverAvg;
  final int? pressureAvg;
  final double? visibilityMeters;
  final List<HourlyForecast> hourly;

  Map<String, dynamic> toJson() => {
        'dateIso': dateIso,
        'dayLabel': dayLabel,
        'fullDayLabel': fullDayLabel,
        'dateLabel': dateLabel,
        'weatherCode': weatherCode,
        'tempMax': tempMax,
        'tempMin': tempMin,
        'feelsLikeMax': feelsLikeMax,
        'feelsLikeMin': feelsLikeMin,
        'sunriseIso': sunriseIso,
        'sunsetIso': sunsetIso,
        'uvMax': uvMax,
        'precipProbMax': precipProbMax,
        'precipSum': precipSum,
        'windMax': windMax,
        'windGustsMax': windGustsMax,
        'windDirection': windDirection,
        'humidityAvg': humidityAvg,
        'cloudCoverAvg': cloudCoverAvg,
        'pressureAvg': pressureAvg,
        'visibilityMeters': visibilityMeters,
        'hourly': hourly.map((h) => h.toJson()).toList(),
      };

  factory DailyForecast.fromJson(Map<String, dynamic> json) {
    final rawHourly = json['hourly'];
    final hourly = rawHourly is List
        ? rawHourly
            .whereType<Map>()
            .map((e) => HourlyForecast.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <HourlyForecast>[];
    return DailyForecast(
      dateIso: json['dateIso'] as String? ?? '',
      dayLabel: json['dayLabel'] as String? ?? '—',
      fullDayLabel: json['fullDayLabel'] as String? ?? '—',
      dateLabel: json['dateLabel'] as String? ?? '',
      weatherCode: _toInt(json['weatherCode']) ?? 0,
      tempMax: _toDouble(json['tempMax']),
      tempMin: _toDouble(json['tempMin']),
      feelsLikeMax: _toDouble(json['feelsLikeMax']),
      feelsLikeMin: _toDouble(json['feelsLikeMin']),
      sunriseIso: json['sunriseIso'] as String?,
      sunsetIso: json['sunsetIso'] as String?,
      uvMax: _toDouble(json['uvMax']),
      precipProbMax: _toInt(json['precipProbMax']) ?? 0,
      precipSum: _toDouble(json['precipSum']) ?? 0,
      windMax: _toDouble(json['windMax']),
      windGustsMax: _toDouble(json['windGustsMax']),
      windDirection: _toDouble(json['windDirection']),
      humidityAvg: _toInt(json['humidityAvg']),
      cloudCoverAvg: _toInt(json['cloudCoverAvg']),
      pressureAvg: _toInt(json['pressureAvg']),
      visibilityMeters: _toDouble(json['visibilityMeters']),
      hourly: hourly,
    );
  }
}

class WeatherMeta {
  const WeatherMeta({
    required this.timezone,
    required this.timezoneAbbreviation,
    required this.utcOffsetSeconds,
  });

  final String timezone;
  final String timezoneAbbreviation;
  final int utcOffsetSeconds;

  Map<String, dynamic> toJson() => {
        'timezone': timezone,
        'timezoneAbbreviation': timezoneAbbreviation,
        'utcOffsetSeconds': utcOffsetSeconds,
      };

  factory WeatherMeta.fromJson(Map<String, dynamic> json) {
    return WeatherMeta(
      timezone: json['timezone'] as String? ?? 'UTC',
      timezoneAbbreviation: json['timezoneAbbreviation'] as String? ?? '',
      utcOffsetSeconds: _toInt(json['utcOffsetSeconds']) ?? 0,
    );
  }
}

class WeatherData {
  const WeatherData({
    required this.current,
    required this.hourly,
    required this.daily,
    required this.weekMin,
    required this.weekMax,
    required this.meta,
  });

  final CurrentWeather current;
  final List<HourlyForecast> hourly;
  final List<DailyForecast> daily;
  final double weekMin;
  final double weekMax;
  final WeatherMeta meta;

  Map<String, dynamic> toJson() => {
        'current': current.toJson(),
        'hourly': hourly.map((h) => h.toJson()).toList(),
        'daily': daily.map((d) => d.toJson()).toList(),
        'weekMin': weekMin,
        'weekMax': weekMax,
        'meta': meta.toJson(),
      };

  factory WeatherData.fromJson(Map<String, dynamic> json) {
    final currentMap = json['current'];
    if (currentMap is! Map) {
      throw const FormatException('Missing current weather payload');
    }
    final rawHourly = json['hourly'];
    final rawDaily = json['daily'];
    return WeatherData(
      current: CurrentWeather.fromJson(Map<String, dynamic>.from(currentMap)),
      hourly: rawHourly is List
          ? rawHourly
              .whereType<Map>()
              .map((e) => HourlyForecast.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const <HourlyForecast>[],
      daily: rawDaily is List
          ? rawDaily
              .whereType<Map>()
              .map((e) => DailyForecast.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const <DailyForecast>[],
      weekMin: _toDouble(json['weekMin']) ?? 0,
      weekMax: _toDouble(json['weekMax']) ?? 30,
      meta: json['meta'] is Map
          ? WeatherMeta.fromJson(Map<String, dynamic>.from(json['meta'] as Map))
          : const WeatherMeta(
              timezone: 'UTC',
              timezoneAbbreviation: '',
              utcOffsetSeconds: 0,
            ),
    );
  }
}

double? _toDouble(dynamic value) {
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
  if (value is int) return value;
  if (value is num) return value.isFinite ? value.round() : null;
  if (value is String) {
    final parsed = num.tryParse(value);
    return (parsed != null && parsed.isFinite) ? parsed.round() : null;
  }
  return null;
}
