/// Persistent local storage backed by `SharedPreferences`.
///
/// Handles saved location, pinned favorites, recents (max 5), per-city weather
/// cache (45m fresh TTL + infinite offline fallback), settings, alerts,
/// cooldowns, and rolling barometer pressure history.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../engine/weather_normalizer.dart';
import '../l10n/app_strings.dart';
import '../models/alert_settings.dart';
import '../models/location_models.dart';
import '../models/sensor_models.dart';
import '../models/weather_models.dart';

class StorageService {
  StorageService.fromPrefs(this._prefs);

  static Future<StorageService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return StorageService.fromPrefs(prefs);
  }

  final SharedPreferences _prefs;

  static const String _keyLocation = 'moodtime:location:v1';
  static const String _keyFavorites = 'moodtime:favorites:v1';
  static const String _keyRecents = 'moodtime:recents:v1';
  static const String _keyWeatherCache = 'moodtime:weather-cache:v2';
  static const String _keyUnit = 'moodtime:unit:v1';
  static const String _keyLocale = 'moodtime:locale:v1';
  static const String _keyMotionPaused = 'moodtime:motion-paused:v1';
  static const String _keyParallaxEnabled = 'moodtime:parallax:v1';
  static const String _keyHapticsEnabled = 'moodtime:haptics:v1';
  static const String _keyAlertSettings = 'moodtime:alerts:v1';
  static const String _keyPressureHistory = 'moodtime:pressure-history:v1';
  static const String _keyAlertCooldowns = 'moodtime:alert-cooldowns:v1';

  static const int maxRecents = 5;
  static const int maxCachedCities = 10;
  static const int maxPressureSamples = 120;

  LocationInfo? loadSavedLocation() {
    final raw = _prefs.getString(_keyLocation);
    if (raw == null || raw.isEmpty) return null;
    try {
      return LocationInfo.tryFromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<bool> saveLocation(LocationInfo loc) {
    return _prefs.setString(_keyLocation, jsonEncode(loc.toJson()));
  }

  List<LocationInfo> loadFavorites() => _loadLocationList(_keyFavorites);

  Future<bool> saveFavorites(List<LocationInfo> favorites) {
    return _prefs.setString(
      _keyFavorites,
      jsonEncode(favorites.map((c) => c.toJson()).toList()),
    );
  }

  Future<List<LocationInfo>> toggleFavorite(LocationInfo city) async {
    final current = loadFavorites();
    final targetKey = city.identityKey;
    final idx = current.indexWhere((c) => c.identityKey == targetKey);
    final List<LocationInfo> next;
    if (idx >= 0) {
      next = [...current]..removeAt(idx);
    } else {
      next = [city.copyWith(mode: LocationMode.manual), ...current];
    }
    await saveFavorites(next);
    return next;
  }

  List<LocationInfo> loadRecents() => _loadLocationList(_keyRecents);

  Future<List<LocationInfo>> addRecentCity(LocationInfo city) async {
    final targetKey = city.identityKey;
    final existing =
        loadRecents().where((c) => c.identityKey != targetKey).toList();
    final next = [
      city.copyWith(mode: LocationMode.manual),
      ...existing,
    ].take(maxRecents).toList();
    await _prefs.setString(
      _keyRecents,
      jsonEncode(next.map((c) => c.toJson()).toList()),
    );
    return next;
  }

  List<LocationInfo> _loadLocationList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .map(LocationInfo.tryFromJson)
          .whereType<LocationInfo>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Map<String, dynamic> _readWeatherCacheMap() {
    final raw = _prefs.getString(_keyWeatherCache);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      // Ignore corrupt cache.
    }
    return {};
  }

  Future<bool> saveCachedWeather(
    LocationInfo loc,
    WeatherData weather, {
    DateTime? now,
  }) async {
    final key = buildLocationCacheKey(loc);
    if (key == null) return false;
    final savedAtMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final cache = _readWeatherCacheMap();
    cache[key] = {
      'key': key,
      'lat': loc.lat,
      'lon': loc.lon,
      'savedAt': savedAtMs,
      'weather': weather.toJson(),
    };

    // Prune oldest entries beyond maxCachedCities.
    if (cache.length > maxCachedCities) {
      final entries = cache.entries.toList()
        ..sort((a, b) {
          final ta = (a.value is Map && a.value['savedAt'] is num)
              ? (a.value['savedAt'] as num).toInt()
              : 0;
          final tb = (b.value is Map && b.value['savedAt'] is num)
              ? (b.value['savedAt'] as num).toInt()
              : 0;
          return tb.compareTo(ta);
        });
      cache
        ..clear()
        ..addEntries(entries.take(maxCachedCities));
    }

    return _prefs.setString(_keyWeatherCache, jsonEncode(cache));
  }

  Map<String, dynamic>? _findCacheEntry(LocationInfo loc) {
    final targetKey = buildLocationCacheKey(loc);
    if (targetKey == null) return null;
    final cache = _readWeatherCacheMap();
    final exact = cache[targetKey];
    if (exact is Map) {
      return Map<String, dynamic>.from(exact);
    }

    // Proximity fallback (within 0.02 degrees, matching js/location.js).
    for (final value in cache.values) {
      if (value is! Map) continue;
      final lat = value['lat'];
      final lon = value['lon'];
      if (lat is num && lon is num) {
        final candidate = LocationInfo(
          name: loc.name,
          lat: lat.toDouble(),
          lon: lon.toDouble(),
        );
        if (isNearLocation(candidate, loc)) {
          return Map<String, dynamic>.from(value);
        }
      }
    }
    return null;
  }

  /// Load cached weather for [loc].
  ///
  /// Pass [maxAge] as `null` for infinite offline fallback.
  WeatherData? loadCachedWeather(
    LocationInfo loc, {
    Duration? maxAge = kWeatherCacheFreshDuration,
    DateTime? now,
  }) {
    final entry = _findCacheEntry(loc);
    if (entry == null) return null;
    final savedAt = entry['savedAt'];
    final rawWeather = entry['weather'];
    if (savedAt is! num || rawWeather is! Map) return null;
    final nowMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final ageMs = nowMs - savedAt.toInt();
    if (ageMs < 0) return null;
    if (maxAge != null && ageMs > maxAge.inMilliseconds) return null;
    try {
      return WeatherData.fromJson(Map<String, dynamic>.from(rawWeather));
    } catch (_) {
      return null;
    }
  }

  DateTime? loadCachedWeatherTimestamp(LocationInfo loc) {
    final entry = _findCacheEntry(loc);
    final savedAt = entry?['savedAt'];
    if (savedAt is! num) return null;
    return DateTime.fromMillisecondsSinceEpoch(savedAt.toInt());
  }

  Future<bool> clearWeatherCache() => _prefs.remove(_keyWeatherCache);

  TempUnit loadUnit() => TempUnit.fromCode(_prefs.getString(_keyUnit));

  Future<bool> saveUnit(TempUnit unit) =>
      _prefs.setString(_keyUnit, unit.code);

  AppLocalePref loadLocalePref() =>
      AppLocalePref.fromCode(_prefs.getString(_keyLocale));

  Future<bool> saveLocalePref(AppLocalePref pref) =>
      _prefs.setString(_keyLocale, pref.code);

  bool loadMotionPaused() => _prefs.getBool(_keyMotionPaused) ?? false;

  Future<bool> saveMotionPaused(bool paused) =>
      _prefs.setBool(_keyMotionPaused, paused);

  bool loadParallaxEnabled() => _prefs.getBool(_keyParallaxEnabled) ?? true;

  Future<bool> saveParallaxEnabled(bool enabled) =>
      _prefs.setBool(_keyParallaxEnabled, enabled);

  bool loadHapticsEnabled() => _prefs.getBool(_keyHapticsEnabled) ?? true;

  Future<bool> saveHapticsEnabled(bool enabled) =>
      _prefs.setBool(_keyHapticsEnabled, enabled);

  AlertSettings loadAlertSettings() {
    final raw = _prefs.getString(_keyAlertSettings);
    if (raw == null || raw.isEmpty) return const AlertSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return AlertSettings.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // Fallback to defaults.
    }
    return const AlertSettings();
  }

  Future<bool> saveAlertSettings(AlertSettings settings) {
    return _prefs.setString(_keyAlertSettings, jsonEncode(settings.toJson()));
  }

  List<PressureSample> loadPressureHistory() {
    final raw = _prefs.getString(_keyPressureHistory);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .map(PressureSample.tryFromJson)
          .whereType<PressureSample>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<bool> savePressureHistory(List<PressureSample> samples) {
    final trimmed = samples.length > maxPressureSamples
        ? samples.sublist(samples.length - maxPressureSamples)
        : samples;
    return _prefs.setString(
      _keyPressureHistory,
      jsonEncode(trimmed.map((s) => s.toJson()).toList()),
    );
  }

  DateTime? loadAlertLastSent(String key) {
    final raw = _prefs.getString(_keyAlertCooldowns);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map && decoded[key] is num) {
        return DateTime.fromMillisecondsSinceEpoch((decoded[key] as num).toInt());
      }
    } catch (_) {
      // Ignore corrupt cooldown store.
    }
    return null;
  }

  Future<bool> saveAlertLastSent(String key, DateTime when) {
    Map<String, dynamic> map = {};
    final raw = _prefs.getString(_keyAlertCooldowns);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          map = Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        map = {};
      }
    }
    map[key] = when.millisecondsSinceEpoch;
    return _prefs.setString(_keyAlertCooldowns, jsonEncode(map));
  }
}
