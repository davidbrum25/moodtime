/// Hardware sensor capability, live telemetry snapshot, and barometer state models.
library;

enum BarometerTrend { rising, steady, falling }

class SensorCapabilities {
  const SensorCapabilities({
    this.hasBarometer = false,
    this.hasMagnetometer = false,
    this.hasAccelerometer = false,
    this.hasLightSensor = false,
    this.hasHaptics = true,
    this.supportsWidgets = false,
    this.supportsGallerySave = false,
  });

  final bool hasBarometer;
  final bool hasMagnetometer;
  final bool hasAccelerometer;
  final bool hasLightSensor;
  final bool hasHaptics;
  final bool supportsWidgets;
  final bool supportsGallerySave;

  bool get hasAnyEnvironmentalSensor =>
      hasBarometer || hasMagnetometer || hasAccelerometer || hasLightSensor;

  Map<String, dynamic> toMap() => {
        'hasBarometer': hasBarometer,
        'hasMagnetometer': hasMagnetometer,
        'hasAccelerometer': hasAccelerometer,
        'hasLightSensor': hasLightSensor,
        'hasHaptics': hasHaptics,
        'supportsWidgets': supportsWidgets,
        'supportsGallerySave': supportsGallerySave,
      };

  factory SensorCapabilities.fromMap(Map<dynamic, dynamic>? raw) {
    if (raw == null) return const SensorCapabilities();
    return SensorCapabilities(
      hasBarometer: raw['hasBarometer'] == true,
      hasMagnetometer:
          raw['hasMagnetometer'] == true || raw['hasCompass'] == true,
      hasAccelerometer:
          raw['hasAccelerometer'] == true || raw['hasGyroscope'] == true,
      hasLightSensor:
          raw['hasLightSensor'] == true || raw['hasLight'] == true,
      hasHaptics: raw['hasHaptics'] != false,
      supportsWidgets: raw['supportsWidgets'] == true,
      supportsGallerySave: raw['supportsGallerySave'] == true,
    );
  }
}

class SensorSnapshot {
  const SensorSnapshot({
    this.pressureHpa,
    this.headingDeg,
    this.tiltX = 0,
    this.tiltY = 0,
    this.lux,
    required this.timestamp,
  });

  final double? pressureHpa;
  final double? headingDeg;
  final double tiltX;
  final double tiltY;
  final double? lux;
  final DateTime timestamp;

  Map<String, dynamic> toMap() => {
        'pressureHpa': pressureHpa,
        'headingDeg': headingDeg,
        'tiltX': tiltX,
        'tiltY': tiltY,
        'lux': lux,
        'timestamp': timestamp.millisecondsSinceEpoch,
      };

  factory SensorSnapshot.fromMap(Map<dynamic, dynamic> raw) {
    final tsRaw = raw['timestamp'];
    final ts = tsRaw is num
        ? DateTime.fromMillisecondsSinceEpoch(tsRaw.toInt())
        : DateTime.now();
    return SensorSnapshot(
      pressureHpa: _toFiniteDouble(raw['pressureHpa']),
      headingDeg: _toFiniteDouble(raw['headingDeg']),
      tiltX: _toFiniteDouble(raw['tiltX']) ?? 0,
      tiltY: _toFiniteDouble(raw['tiltY']) ?? 0,
      lux: _toFiniteDouble(raw['lux']),
      timestamp: ts,
    );
  }
}

class PressureSample {
  const PressureSample({
    required this.pressureHpa,
    required this.timestampMs,
  });

  final double pressureHpa;
  final int timestampMs;

  Map<String, dynamic> toJson() => {
        'p': pressureHpa,
        't': timestampMs,
      };

  static PressureSample? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final p = _toFiniteDouble(raw['p']);
    final t = raw['t'];
    if (p == null || t is! num || !t.isFinite) return null;
    return PressureSample(pressureHpa: p, timestampMs: t.toInt());
  }
}

class SensorState {
  const SensorState({
    this.capabilities = const SensorCapabilities(),
    this.active = false,
    this.isDemoMode = false,
    this.pressureHpa,
    this.seaLevelPressureHpa,
    this.pressureDeltaHpa,
    this.estimatedAltitudeM,
    this.trend = BarometerTrend.steady,
    this.trendDeltaHpa = 0,
    this.pressureHistory = const [],
    this.headingDeg,
    this.tiltX = 0,
    this.tiltY = 0,
    this.parallaxX = 0,
    this.parallaxY = 0,
    this.lux,
    this.lastUpdated,
  });

  final SensorCapabilities capabilities;
  final bool active;
  final bool isDemoMode;
  final double? pressureHpa;
  final double? seaLevelPressureHpa;
  final double? pressureDeltaHpa;
  final double? estimatedAltitudeM;
  final BarometerTrend trend;
  final double trendDeltaHpa;
  final List<PressureSample> pressureHistory;
  final double? headingDeg;
  final double tiltX;
  final double tiltY;
  final double parallaxX;
  final double parallaxY;
  final double? lux;
  final DateTime? lastUpdated;

  static const SensorState empty = SensorState();

  SensorState copyWith({
    SensorCapabilities? capabilities,
    bool? active,
    bool? isDemoMode,
    double? pressureHpa,
    bool clearPressure = false,
    double? seaLevelPressureHpa,
    bool clearSeaLevelPressure = false,
    double? pressureDeltaHpa,
    bool clearPressureDelta = false,
    double? estimatedAltitudeM,
    bool clearEstimatedAltitude = false,
    BarometerTrend? trend,
    double? trendDeltaHpa,
    List<PressureSample>? pressureHistory,
    double? headingDeg,
    bool clearHeading = false,
    double? tiltX,
    double? tiltY,
    double? parallaxX,
    double? parallaxY,
    double? lux,
    bool clearLux = false,
    DateTime? lastUpdated,
  }) {
    return SensorState(
      capabilities: capabilities ?? this.capabilities,
      active: active ?? this.active,
      isDemoMode: isDemoMode ?? this.isDemoMode,
      pressureHpa: clearPressure ? null : (pressureHpa ?? this.pressureHpa),
      seaLevelPressureHpa: clearSeaLevelPressure
          ? null
          : (seaLevelPressureHpa ?? this.seaLevelPressureHpa),
      pressureDeltaHpa: clearPressureDelta
          ? null
          : (pressureDeltaHpa ?? this.pressureDeltaHpa),
      estimatedAltitudeM: clearEstimatedAltitude
          ? null
          : (estimatedAltitudeM ?? this.estimatedAltitudeM),
      trend: trend ?? this.trend,
      trendDeltaHpa: trendDeltaHpa ?? this.trendDeltaHpa,
      pressureHistory: pressureHistory ?? this.pressureHistory,
      headingDeg: clearHeading ? null : (headingDeg ?? this.headingDeg),
      tiltX: tiltX ?? this.tiltX,
      tiltY: tiltY ?? this.tiltY,
      parallaxX: parallaxX ?? this.parallaxX,
      parallaxY: parallaxY ?? this.parallaxY,
      lux: clearLux ? null : (lux ?? this.lux),
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }
}

double? _toFiniteDouble(dynamic value) {
  if (value is num) {
    final d = value.toDouble();
    return d.isFinite ? d : null;
  }
  return null;
}
