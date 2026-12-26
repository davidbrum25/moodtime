/// HTTP client for Open-Meteo Forecast, Open-Meteo Geocoding, BigDataCloud, and Nominatim.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../engine/weather_normalizer.dart';
import '../models/location_models.dart';
import '../models/weather_models.dart';

class WeatherApiException implements Exception {
  const WeatherApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() =>
      statusCode != null ? 'WeatherApiException($statusCode): $message' : 'WeatherApiException: $message';
}

class WeatherApi {
  WeatherApi({http.Client? client})
      : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;

  static const String nominatimUserAgent =
      'Moodtime/1.0 (info.brusan@gmail.com)';

  Future<WeatherData> fetchWeather(
    double lat,
    double lon, {
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final uri = buildWeatherUrl(lat, lon);
    final response = await _client.get(uri).timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw WeatherApiException(
        'Open-Meteo HTTP ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const WeatherApiException('Invalid Open-Meteo JSON response');
    }
    return normalizeWeatherPayload(decoded);
  }

  Future<List<LocationInfo>> searchCities(
    String query, {
    String lang = 'es',
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final trimmed = cleanPlaceName(query);
    if (trimmed.length < 2) return const [];

    final apiLang = lang.toLowerCase().startsWith('en') ? 'en' : 'es';
    final uri = Uri.parse(kOpenMeteoGeocodeBase).replace(
      queryParameters: {
        'name': trimmed,
        'count': '8',
        'language': apiLang,
        'format': 'json',
      },
    );

    final response = await _client.get(uri).timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw WeatherApiException(
        'Geocoding HTTP ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    final list =
        decoded is Map && decoded['results'] is List ? decoded['results'] as List : const [];

    final seen = <String>{};
    final normalized = <LocationInfo>[];

    for (final raw in list) {
      if (raw is! Map) continue;
      final name = cleanPlaceName(raw['name'] as String?);
      final region = cleanPlaceName(raw['admin1'] as String?);
      final country = cleanPlaceName(raw['country'] as String?);
      final countryCode = cleanPlaceName(raw['country_code'] as String?);
      final latRaw = raw['latitude'];
      final lonRaw = raw['longitude'];
      if (name.isEmpty || latRaw is! num || lonRaw is! num) continue;
      final key =
          '${name.toLowerCase()}|${region.toLowerCase()}|${countryCode.toLowerCase()}';
      if (!seen.add(key)) continue;

      normalized.add(
        LocationInfo(
          name: name,
          region: region,
          country: country,
          countryCode: countryCode,
          lat: latRaw.toDouble(),
          lon: lonRaw.toDouble(),
          timezone: raw['timezone'] as String? ?? '',
          mode: LocationMode.manual,
        ),
      );
    }

    return normalized;
  }

  /// Reverse geocode coordinates with BigDataCloud -> Nominatim -> coords fallback.
  Future<LocationInfo> reverseGeocode(
    double lat,
    double lon, {
    String lang = 'es',
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final apiLang = lang.toLowerCase().startsWith('en') ? 'en' : 'es';

    try {
      final bdcUri = Uri.parse(kReverseBdcBase).replace(
        queryParameters: {
          'latitude': lat.toString(),
          'longitude': lon.toString(),
          'localityLanguage': apiLang,
        },
      );
      final res = await _client.get(bdcUri).timeout(timeout);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map) {
          final picked = extractReverseCity(
            Map<String, dynamic>.from(decoded),
            lat,
            lon,
            lang: apiLang,
          );
          if (picked.name.isNotEmpty) return picked;
        }
      }
    } catch (_) {
      // Fall through to Nominatim.
    }

    try {
      final nomUri = Uri.parse(kReverseNominatimBase).replace(
        queryParameters: {
          'format': 'jsonv2',
          'lat': lat.toString(),
          'lon': lon.toString(),
          'accept-language': apiLang,
        },
      );
      final headers = kIsWeb
          ? const <String, String>{}
          : const <String, String>{'User-Agent': nominatimUserAgent};
      final res = await _client.get(nomUri, headers: headers).timeout(timeout);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map) {
          final picked = extractNominatimCity(
            Map<String, dynamic>.from(decoded),
            lat,
            lon,
          );
          if (picked != null) return picked;
        }
      }
    } catch (_) {
      // Fall through to formatted coordinates.
    }

    return LocationInfo(
      name: formatCoordsLabel(lat, lon, lang: apiLang),
      lat: lat,
      lon: lon,
      mode: LocationMode.geo,
    );
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
