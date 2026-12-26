/// Location models, default city, and curated quick cities from `js/location.js`.
library;

enum LocationMode {
  geo,
  manual,
  fallback;

  static LocationMode fromName(String? raw) {
    switch (raw) {
      case 'geo':
        return LocationMode.geo;
      case 'manual':
        return LocationMode.manual;
      case 'fallback':
      default:
        return LocationMode.fallback;
    }
  }
}

class LocationInfo {
  const LocationInfo({
    required this.name,
    this.region = '',
    this.country = '',
    this.countryCode = '',
    required this.lat,
    required this.lon,
    this.timezone = '',
    this.mode = LocationMode.manual,
  });

  final String name;
  final String region;
  final String country;
  final String countryCode;
  final double lat;
  final double lon;
  final String timezone;
  final LocationMode mode;

  String get cacheKey => '${lat.toStringAsFixed(2)}|${lon.toStringAsFixed(2)}';

  String get identityKey =>
      '${name.toLowerCase()}|${lat.toStringAsFixed(2)}|${lon.toStringAsFixed(2)}';

  String get subtitle => formatLocationSubtitle(this);

  bool isSameCity(LocationInfo other) => identityKey == other.identityKey;

  bool isNear(LocationInfo other, {double maxDeg = 0.02}) {
    return (lat - other.lat).abs() <= maxDeg &&
        (lon - other.lon).abs() <= maxDeg;
  }

  LocationInfo copyWith({
    String? name,
    String? region,
    String? country,
    String? countryCode,
    double? lat,
    double? lon,
    String? timezone,
    LocationMode? mode,
  }) {
    return LocationInfo(
      name: name ?? this.name,
      region: region ?? this.region,
      country: country ?? this.country,
      countryCode: countryCode ?? this.countryCode,
      lat: lat ?? this.lat,
      lon: lon ?? this.lon,
      timezone: timezone ?? this.timezone,
      mode: mode ?? this.mode,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'region': region,
        'country': country,
        'countryCode': countryCode,
        'lat': lat,
        'lon': lon,
        'timezone': timezone,
        'mode': mode.name,
      };

  static LocationInfo? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final name = map['name'] is String ? (map['name'] as String).trim() : '';
    final lat = _parseFiniteCoord(map['lat']);
    final lon = _parseFiniteCoord(map['lon']);
    if (name.isEmpty || lat == null || lon == null) return null;
    return LocationInfo(
      name: name,
      region: map['region'] as String? ?? '',
      country: map['country'] as String? ?? '',
      countryCode: map['countryCode'] as String? ?? '',
      lat: lat,
      lon: lon,
      timezone: map['timezone'] as String? ?? '',
      mode: LocationMode.fromName(map['mode'] as String?),
    );
  }

  factory LocationInfo.fromJson(Map<String, dynamic> json) {
    final parsed = tryFromJson(json);
    if (parsed == null) {
      throw const FormatException('Invalid LocationInfo JSON');
    }
    return parsed;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LocationInfo &&
        other.identityKey == identityKey &&
        other.region == region &&
        other.countryCode == countryCode;
  }

  @override
  int get hashCode => Object.hash(identityKey, region, countryCode);
}

String formatLocationSubtitle(LocationInfo? loc) {
  if (loc == null) return '';
  final parts = <String>[];
  if (loc.region.isNotEmpty && loc.region != loc.name) {
    parts.add(loc.region);
  }
  if (loc.countryCode.isNotEmpty) {
    parts.add(loc.countryCode);
  } else if (loc.country.isNotEmpty) {
    parts.add(loc.country);
  }
  return parts.join(', ');
}

const LocationInfo kDefaultCity = LocationInfo(
  mode: LocationMode.fallback,
  name: 'Gualeguaychú',
  region: 'Entre Ríos',
  country: 'Argentina',
  countryCode: 'AR',
  lat: -33.00777,
  lon: -58.51836,
  timezone: 'America/Argentina/Cordoba',
);

const List<LocationInfo> kQuickCities = [
  LocationInfo(
    name: 'Gualeguaychú',
    region: 'Entre Ríos',
    country: 'Argentina',
    countryCode: 'AR',
    lat: -33.00777,
    lon: -58.51836,
    timezone: 'America/Argentina/Cordoba',
  ),
  LocationInfo(
    name: 'Buenos Aires',
    region: 'Ciudad Autónoma de Buenos Aires',
    country: 'Argentina',
    countryCode: 'AR',
    lat: -34.61315,
    lon: -58.37723,
    timezone: 'America/Argentina/Buenos_Aires',
  ),
  LocationInfo(
    name: 'Córdoba',
    region: 'Córdoba',
    country: 'Argentina',
    countryCode: 'AR',
    lat: -31.4135,
    lon: -64.18105,
    timezone: 'America/Argentina/Cordoba',
  ),
  LocationInfo(
    name: 'Rosario',
    region: 'Santa Fe',
    country: 'Argentina',
    countryCode: 'AR',
    lat: -32.94682,
    lon: -60.63932,
    timezone: 'America/Argentina/Cordoba',
  ),
  LocationInfo(
    name: 'Mendoza',
    region: 'Mendoza',
    country: 'Argentina',
    countryCode: 'AR',
    lat: -32.89084,
    lon: -68.82717,
    timezone: 'America/Argentina/Mendoza',
  ),
  LocationInfo(
    name: 'San Carlos de Bariloche',
    region: 'Río Negro',
    country: 'Argentina',
    countryCode: 'AR',
    lat: -41.14557,
    lon: -71.30822,
    timezone: 'America/Argentina/Salta',
  ),
  LocationInfo(
    name: 'Montevideo',
    region: 'Montevideo',
    country: 'Uruguay',
    countryCode: 'UY',
    lat: -34.90328,
    lon: -56.18816,
    timezone: 'America/Montevideo',
  ),
  LocationInfo(
    name: 'Madrid',
    region: 'Comunidad de Madrid',
    country: 'España',
    countryCode: 'ES',
    lat: 40.4165,
    lon: -3.70256,
    timezone: 'Europe/Madrid',
  ),
  LocationInfo(
    name: 'Tokio',
    region: 'Tokio',
    country: 'Japón',
    countryCode: 'JP',
    lat: 35.6895,
    lon: 139.69171,
    timezone: 'Asia/Tokyo',
  ),
];

double? _parseFiniteCoord(dynamic val) {
  if (val == null || val is bool) return null;
  if (val is num) return val.isFinite ? val.toDouble() : null;
  if (val is String && val.trim().isNotEmpty) {
    final parsed = double.tryParse(val.trim());
    return (parsed != null && parsed.isFinite) ? parsed : null;
  }
  return null;
}
