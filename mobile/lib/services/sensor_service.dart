/// Live device sensor manager (barometer, compass, tilt/parallax, ambient light).
///
/// Subscribes to [NativeBridge.sensorStream], maintains a rolling 30-minute
/// pressure history for trend classification, computes sea-level delta and
/// hypsometric altitude, smooths tilt for parallax motion, and supports
/// deterministic demo telemetry injection for store screenshots.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../engine/stage_engine.dart';
import '../models/sensor_models.dart';
import 'native_bridge.dart';
import 'storage_service.dart';

class SensorService extends ChangeNotifier {
  SensorService({
    NativeBridge? bridge,
    StorageService? storage,
  })  : _bridge = bridge ?? NativeBridge(),
        _storage = storage;

  final NativeBridge _bridge;
  final StorageService? _storage;

  static const Duration historyWindow = Duration(minutes: 30);
  static const Duration _persistInterval = Duration(seconds: 30);
  static const double _tiltSmoothingAlpha = 0.18;

  SensorState _state = SensorState.empty;
  StreamSubscription<SensorSnapshot>? _subscription;
  int _lastPersistedMs = 0;
  bool _initialized = false;
  bool _disposed = false;
  bool _manuallyPaused = false;

  SensorState get state => _state;
  SensorCapabilities get capabilities => _state.capabilities;
  bool get isDemoMode => _state.isDemoMode;
  bool get isActive => _state.active;

  Future<void> initialize({bool autoStart = true}) async {
    if (_initialized || _disposed) return;
    _initialized = true;

    final persisted = _storage?.loadPressureHistory() ?? const [];
    final caps = await _bridge.getSensorCapabilities();
    if (_disposed) return;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final recent = _pruneHistory(persisted, nowMs);
    final trendInfo = computeBarometerTrend(recent, window: historyWindow);

    _state = _state.copyWith(
      capabilities: caps,
      pressureHistory: recent,
      trend: trendInfo.trend,
      trendDeltaHpa: trendInfo.deltaHpa,
    );
    _emit();

    if (autoStart && caps.hasAnyEnvironmentalSensor && !_state.isDemoMode) {
      await start();
    }
  }

  Future<void> start() async {
    if (_disposed || _state.isDemoMode) return;
    _manuallyPaused = false;
    if (_subscription != null) {
      if (!_state.active) {
        _state = _state.copyWith(active: true);
        _emit();
      }
      return;
    }

    _subscription = _bridge.sensorStream().listen(
          ingestSnapshot,
          onError: (_) {
            // Stream failures should never crash the app.
          },
        );
    _state = _state.copyWith(active: true);
    _emit();
  }

  void pause({bool manual = false}) {
    if (manual) _manuallyPaused = true;
    _subscription?.pause();
    if (_state.active) {
      _state = _state.copyWith(active: false);
      _emit();
    }
  }

  void resume({bool force = false}) {
    if (_disposed || _state.isDemoMode) return;
    if (_manuallyPaused && !force) return;
    if (force) _manuallyPaused = false;
    if (_subscription != null) {
      _subscription!.resume();
      if (!_state.active) {
        _state = _state.copyWith(active: true);
        _emit();
      }
    } else if (_state.capabilities.hasAnyEnvironmentalSensor) {
      unawaited(start());
    }
  }

  /// Updates the Open-Meteo sea-level reference pressure (`pressure_msl`).
  void setSeaLevelPressure(double? pressureMslHpa) {
    if (pressureMslHpa == null || !pressureMslHpa.isFinite || pressureMslHpa <= 0) {
      if (_state.seaLevelPressureHpa != null) {
        _state = _state.copyWith(
          clearSeaLevelPressure: true,
          clearPressureDelta: true,
          clearEstimatedAltitude: true,
        );
        _emit();
      }
      return;
    }

    final local = _state.pressureHpa;
    final delta = local != null ? local - pressureMslHpa : null;
    final alt = estimateAltitudeMeters(
      localPressureHpa: local,
      seaLevelPressureHpa: pressureMslHpa,
    );

    _state = _state.copyWith(
      seaLevelPressureHpa: pressureMslHpa,
      pressureDeltaHpa: delta,
      clearPressureDelta: delta == null,
      estimatedAltitudeM: alt,
      clearEstimatedAltitude: alt == null,
    );
    _emit();
  }

  /// Processes a live or simulated hardware sensor snapshot.
  void ingestSnapshot(SensorSnapshot snapshot) {
    if (_disposed) return;

    final nowMs = snapshot.timestamp.millisecondsSinceEpoch;
    var history = _state.pressureHistory;
    var trend = _state.trend;
    var trendDelta = _state.trendDeltaHpa;
    var pressure = _state.pressureHpa;
    var pressureDelta = _state.pressureDeltaHpa;
    var altitude = _state.estimatedAltitudeM;

    if (snapshot.pressureHpa != null &&
        snapshot.pressureHpa!.isFinite &&
        snapshot.pressureHpa! > 0) {
      pressure = snapshot.pressureHpa!;
      history = _pruneHistory(
        [
          ...history,
          PressureSample(pressureHpa: pressure, timestampMs: nowMs),
        ],
        nowMs,
      );
      final computed = computeBarometerTrend(history, window: historyWindow);
      trend = computed.trend;
      trendDelta = computed.deltaHpa;

      final msl = _state.seaLevelPressureHpa;
      if (msl != null && msl > 0) {
        pressureDelta = pressure - msl;
        altitude = estimateAltitudeMeters(
          localPressureHpa: pressure,
          seaLevelPressureHpa: msl,
        );
      }

      if (_storage != null &&
          (nowMs - _lastPersistedMs) >= _persistInterval.inMilliseconds) {
        _lastPersistedMs = nowMs;
        unawaited(_storage.savePressureHistory(history));
      }
    }

    final heading = snapshot.headingDeg != null && snapshot.headingDeg!.isFinite
        ? ((snapshot.headingDeg! % 360) + 360) % 360
        : _state.headingDeg;

    final rawTiltX = snapshot.tiltX.clamp(-1.0, 1.0);
    final rawTiltY = snapshot.tiltY.clamp(-1.0, 1.0);
    final nextParallaxX = (_state.parallaxX +
            (rawTiltX - _state.parallaxX) * _tiltSmoothingAlpha)
        .clamp(-1.0, 1.0);
    final nextParallaxY = (_state.parallaxY +
            (rawTiltY - _state.parallaxY) * _tiltSmoothingAlpha)
        .clamp(-1.0, 1.0);

    final lux = (snapshot.lux != null && snapshot.lux!.isFinite && snapshot.lux! >= 0)
        ? snapshot.lux!
        : _state.lux;

    _state = _state.copyWith(
      pressureHpa: pressure,
      pressureDeltaHpa: pressureDelta,
      estimatedAltitudeM: altitude,
      trend: trend,
      trendDeltaHpa: trendDelta,
      pressureHistory: history,
      headingDeg: heading,
      tiltX: rawTiltX,
      tiltY: rawTiltY,
      parallaxX: nextParallaxX,
      parallaxY: nextParallaxY,
      lux: lux,
      lastUpdated: snapshot.timestamp,
    );
    _emit();
  }

  /// Injects deterministic telemetry for reproducible demos and store screenshots.
  void injectDemoTelemetry({
    double? pressureHpa,
    double? seaLevelPressureHpa,
    double? headingDeg,
    double tiltX = 0.14,
    double tiltY = -0.08,
    double? lux,
    BarometerTrend? trend,
    List<PressureSample>? history,
    SensorCapabilities? capabilities,
  }) {
    _subscription?.pause();

    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final pLocal = pressureHpa ?? 1007.4;
    final pMsl = seaLevelPressureHpa ?? _state.seaLevelPressureHpa ?? 1012.2;
    final resolvedTrend = trend ?? BarometerTrend.falling;

    final demoHistory = history ??
        _buildDemoHistory(
          endPressure: pLocal,
          trend: resolvedTrend,
          nowMs: nowMs,
        );
    final computed = computeBarometerTrend(demoHistory, window: historyWindow);

    _state = SensorState(
      capabilities: capabilities ??
          const SensorCapabilities(
            hasBarometer: true,
            hasMagnetometer: true,
            hasAccelerometer: true,
            hasLightSensor: true,
            hasHaptics: true,
            supportsWidgets: true,
            supportsGallerySave: true,
          ),
      active: true,
      isDemoMode: true,
      pressureHpa: pLocal,
      seaLevelPressureHpa: pMsl,
      pressureDeltaHpa: pLocal - pMsl,
      estimatedAltitudeM: estimateAltitudeMeters(
        localPressureHpa: pLocal,
        seaLevelPressureHpa: pMsl,
      ),
      trend: trend ?? computed.trend,
      trendDeltaHpa: computed.deltaHpa,
      pressureHistory: demoHistory,
      headingDeg: headingDeg ?? 218.0,
      tiltX: tiltX.clamp(-1.0, 1.0),
      tiltY: tiltY.clamp(-1.0, 1.0),
      parallaxX: tiltX.clamp(-1.0, 1.0),
      parallaxY: tiltY.clamp(-1.0, 1.0),
      lux: lux ?? 420.0,
      lastUpdated: now,
    );
    _emit();
  }

  void clearDemoMode() {
    if (!_state.isDemoMode) return;
    _state = _state.copyWith(isDemoMode: false, active: false);
    _emit();
    resume(force: true);
  }

  List<PressureSample> _pruneHistory(
    List<PressureSample> samples,
    int nowMs,
  ) {
    final cutoff = nowMs - historyWindow.inMilliseconds;
    final kept = samples
        .where((s) => s.timestampMs >= cutoff && s.pressureHpa.isFinite)
        .toList();
    if (kept.length > StorageService.maxPressureSamples) {
      return kept.sublist(kept.length - StorageService.maxPressureSamples);
    }
    return kept;
  }

  List<PressureSample> _buildDemoHistory({
    required double endPressure,
    required BarometerTrend trend,
    required int nowMs,
  }) {
    final double totalChange = switch (trend) {
      BarometerTrend.falling => -1.8,
      BarometerTrend.rising => 1.6,
      BarometerTrend.steady => 0.1,
    };
    final startPressure = endPressure - totalChange;
    const count = 12;
    return List.generate(count, (i) {
      final frac = i / (count - 1);
      final ts = nowMs - ((count - 1 - i) * 150000); // 2.5m spacing = ~27.5m
      final ripple = (i.isEven ? 0.05 : -0.04) * (1 - frac);
      return PressureSample(
        pressureHpa: double.parse(
          (startPressure + totalChange * frac + ripple).toStringAsFixed(2),
        ),
        timestampMs: ts,
      );
    });
  }

  void _emit() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    _subscription = null;
    super.dispose();
  }
}
