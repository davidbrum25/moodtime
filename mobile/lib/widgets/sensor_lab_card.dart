/// Arena & Silicio v1.2 hardware sensor laboratory card.
///
/// Displays live barometer telemetry (with rolling 30m sparkline, MSL delta,
/// hypsometric altitude, and rapid-drop storm cue), interactive wind & solar
/// azimuth compass, gyroscope 3D parallax reticle, and conditional ambient lux.
library;

import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/stage_engine.dart';
import '../l10n/app_strings.dart';
import '../models/sensor_models.dart';
import '../services/weather_controller.dart';
import '../theme/arena_theme.dart';
import 'wind_solar_compass.dart';

class SensorLabCard extends StatelessWidget {
  const SensorLabCard({
    super.key,
    required this.controller,
  });

  final WeatherController controller;

  @override
  Widget build(BuildContext context) {
    final merged = Listenable.merge([controller, controller.sensors]);
    return ListenableBuilder(
      listenable: merged,
      builder: (context, _) {
        final s = controller.strings;
        final lang = controller.resolvedLocale;
        final sensorSvc = controller.sensors;
        final state = sensorSvc.state;
        final caps = state.capabilities;
        final weather = controller.weather;
        final current = weather?.current;
        final loc = controller.location;

        final solarAzimuth = estimateSolarAzimuthDeg(
          lat: loc.lat,
          lon: loc.lon,
          localTimeIso: current?.timeIso,
          utcOffsetSeconds: weather?.meta.utcOffsetSeconds ?? 0,
        );

        final showLux = caps.hasLightSensor && state.lux != null;
        final hasLiveCompass = caps.hasMagnetometer && state.headingDeg != null;

        return Container(
          decoration: BoxDecoration(
            color: ArenaTheme.bgDark,
            border: Border.all(color: ArenaTheme.border, width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Section Header
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              s.isEn ? 'LAB / TELEMETRY' : 'LAB / SENSORES',
                              style: const TextStyle(
                                fontFamily: ArenaTheme.fontBody,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2.0,
                                color: ArenaTheme.accent,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _StatusPill(
                              label: state.isDemoMode
                                  ? s.demoBadge
                                  : (state.active
                                      ? s.live.toUpperCase()
                                      : s.off.toUpperCase()),
                              color: state.isDemoMode
                                  ? ArenaTheme.accent
                                  : (state.active
                                      ? ArenaTheme.secondaryPeak
                                      : ArenaTheme.textDim),
                            ),
                          ],
                        ),
                        if (!state.isDemoMode && caps.hasAnyEnvironmentalSensor)
                          TextButton.icon(
                            onPressed: () {
                              if (controller.hapticsEnabled) {
                                HapticFeedback.selectionClick();
                              }
                              if (state.active) {
                                sensorSvc.pause(manual: true);
                              } else {
                                sensorSvc.resume(force: true);
                              }
                            },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              minimumSize: const Size(0, 34),
                              foregroundColor: ArenaTheme.textLight,
                              shape: const StadiumBorder(
                                side: BorderSide(
                                  color: ArenaTheme.borderStrong,
                                  width: 1,
                                ),
                              ),
                            ),
                            icon: Icon(
                              state.active
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              size: 14,
                            ),
                            label: Text(
                              state.active ? s.pauseSensors : s.resumeSensors,
                              style: const TextStyle(
                                fontFamily: ArenaTheme.fontBody,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.sensorLabTitle,
                      style: const TextStyle(
                        fontFamily: ArenaTheme.fontDisplay,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1.08,
                        color: ArenaTheme.textLight,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.sensorLabSubtitle,
                      style: const TextStyle(
                        fontFamily: ArenaTheme.fontBody,
                        fontSize: 12.5,
                        color: ArenaTheme.textMuted,
                      ),
                    ),
                    if (state.isDemoMode) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: ArenaTheme.surfaceElevated,
                          border: Border.all(
                            color: ArenaTheme.borderAccent,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          s.sensorSimulatedNote,
                          style: const TextStyle(
                            fontFamily: ArenaTheme.fontBody,
                            fontSize: 11,
                            color: ArenaTheme.accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const Divider(height: 1, thickness: 1, color: ArenaTheme.border),

              // 1. Barometer Cell (full width)
              _BarometerCell(
                state: state,
                seaLevelFallbackHpa: current?.pressure,
                lang: lang,
                strings: s,
              ),

              const Divider(height: 1, thickness: 1, color: ArenaTheme.border),

              // 2. Compass + Gyroscope (responsive 2-col on wide screens)
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 560;
                  final compassCell = _CompassCell(
                    headingDeg: hasLiveCompass ? state.headingDeg : null,
                    hasCompass: hasLiveCompass,
                    windDirectionDeg: current?.windDirection,
                    windSpeedKmh: current?.windSpeed,
                    solarAzimuthDeg: solarAzimuth,
                    lang: lang,
                    isEn: s.isEn,
                    title: s.compassTitle,
                  );
                  final tiltCell = _TiltCell(
                    controller: controller,
                    state: state,
                    isEn: s.isEn,
                    title: s.tiltTitle,
                    unsupportedNote: s.sensorUnsupportedNote,
                  );

                  if (wide) {
                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: compassCell),
                          const VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: ArenaTheme.border,
                          ),
                          Expanded(child: tiltCell),
                        ],
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      compassCell,
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: ArenaTheme.border,
                      ),
                      tiltCell,
                    ],
                  );
                },
              ),

              // 4. Ambient Light Cell (ONLY when hardware exposes lux)
              if (showLux) ...[
                const Divider(height: 1, thickness: 1, color: ArenaTheme.border),
                _AmbientLightCell(
                  lux: state.lux!,
                  title: s.ambientLightTitle,
                  isEn: s.isEn,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: ShapeDecoration(
        color: color.withValues(alpha: 0.14),
        shape: StadiumBorder(
          side: BorderSide(color: color.withValues(alpha: 0.45), width: 1),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: ArenaTheme.fontBody,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
          color: color,
        ),
      ),
    );
  }
}

class _BarometerCell extends StatelessWidget {
  const _BarometerCell({
    required this.state,
    required this.seaLevelFallbackHpa,
    required this.lang,
    required this.strings,
  });

  final SensorState state;
  final double? seaLevelFallbackHpa;
  final String lang;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final isEn = strings.isEn;
    final hasReading = state.capabilities.hasBarometer && state.pressureHpa != null;
    final msl = state.seaLevelPressureHpa ?? seaLevelFallbackHpa;
    final fastDrop =
        hasReading && state.trend == BarometerTrend.falling && state.trendDeltaHpa <= -1.2;

    final trendColor = switch (state.trend) {
      BarometerTrend.rising => ArenaTheme.accent,
      BarometerTrend.steady => ArenaTheme.textMuted,
      BarometerTrend.falling =>
        fastDrop ? ArenaTheme.error : ArenaTheme.secondaryPeak,
    };
    final trendIcon = switch (state.trend) {
      BarometerTrend.rising => Icons.trending_up_rounded,
      BarometerTrend.steady => Icons.trending_flat_rounded,
      BarometerTrend.falling => Icons.trending_down_rounded,
    };
    final trendLabel = switch (state.trend) {
      BarometerTrend.rising => strings.trendRising,
      BarometerTrend.steady => strings.trendSteady,
      BarometerTrend.falling => strings.trendFalling,
    };

    return Container(
      color: ArenaTheme.surfaceElevated,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.speed_rounded,
                size: 16,
                color: ArenaTheme.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.barometerTitle.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: ArenaTheme.fontBody,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.6,
                    color: ArenaTheme.textMuted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (hasReading)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: ShapeDecoration(
                    color: trendColor.withValues(alpha: 0.14),
                    shape: StadiumBorder(
                      side: BorderSide(
                        color: trendColor.withValues(alpha: 0.55),
                        width: 1,
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(trendIcon, size: 14, color: trendColor),
                      const SizedBox(width: 4),
                      Text(
                        trendLabel,
                        style: TextStyle(
                          fontFamily: ArenaTheme.fontBody,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: trendColor,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (hasReading) ...[
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 10,
              runSpacing: 6,
              children: [
                Text(
                  state.pressureHpa!.toStringAsFixed(1),
                  style: const TextStyle(
                    fontFamily: ArenaTheme.fontDisplay,
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                    height: 0.95,
                    color: ArenaTheme.textLight,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(bottom: 4),
                  child: Text(
                    'hPa',
                    style: TextStyle(
                      fontFamily: ArenaTheme.fontBody,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ArenaTheme.textMuted,
                    ),
                  ),
                ),
                if (state.trendDeltaHpa.abs() >= 0.05)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Text(
                      '${state.trendDeltaHpa >= 0 ? '+' : ''}${state.trendDeltaHpa.toStringAsFixed(1)} hPa / 30m',
                      style: TextStyle(
                        fontFamily: ArenaTheme.fontBody,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: trendColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
            if (fastDrop) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: ArenaTheme.error.withValues(alpha: 0.12),
                  border: Border.all(
                    color: ArenaTheme.error.withValues(alpha: 0.45),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.thunderstorm_rounded,
                      size: 14,
                      color: ArenaTheme.error,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        isEn
                            ? 'Rapid pressure drop — approaching front possible'
                            : 'Caída rápida de presión — posible frente de tormenta',
                        style: const TextStyle(
                          fontFamily: ArenaTheme.fontBody,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: ArenaTheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (state.pressureHistory.length >= 2) ...[
              const SizedBox(height: 14),
              SizedBox(
                height: 44,
                width: double.infinity,
                child: CustomPaint(
                  painter: _BarometerSparklinePainter(
                    samples: state.pressureHistory,
                    mslPressure: msl,
                    lineColor: trendColor,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _MiniMetric(
                    label: isEn ? 'SEA LEVEL' : 'NIVEL MAR',
                    value: msl != null ? '${msl.toStringAsFixed(1)} hPa' : '—',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniMetric(
                    label: isEn ? 'MSL DELTA' : 'DELTA MSL',
                    value: state.pressureDeltaHpa != null
                        ? '${state.pressureDeltaHpa! >= 0 ? '+' : ''}${state.pressureDeltaHpa!.toStringAsFixed(1)} hPa'
                        : '—',
                    valueColor: ArenaTheme.secondaryPeak,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniMetric(
                    label: isEn ? 'ALTITUDE' : 'ALTITUD',
                    value: state.estimatedAltitudeM != null
                        ? '${jsRound(state.estimatedAltitudeM!)} m'
                        : '—',
                    valueColor: ArenaTheme.accent,
                  ),
                ),
              ],
            ),
          ] else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  msl != null ? msl.toStringAsFixed(1) : '—',
                  style: const TextStyle(
                    fontFamily: ArenaTheme.fontDisplay,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                    color: ArenaTheme.textLight,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    'hPa · MSL',
                    style: const TextStyle(
                      fontFamily: ArenaTheme.fontBody,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: ArenaTheme.textMuted,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              state.capabilities.hasBarometer
                  ? (isEn
                      ? 'Waiting for first local barometric sample…'
                      : 'Esperando la primera lectura barométrica local…')
                  : (isEn
                      ? 'No hardware barometer detected. Showing Open-Meteo sea-level pressure.'
                      : 'Sin barómetro físico en este equipo. Se muestra presión MSL de Open-Meteo.'),
              style: const TextStyle(
                fontFamily: ArenaTheme.fontBody,
                fontSize: 12,
                color: ArenaTheme.textDim,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BarometerSparklinePainter extends CustomPainter {
  const _BarometerSparklinePainter({
    required this.samples,
    required this.mslPressure,
    required this.lineColor,
  });

  final List<PressureSample> samples;
  final double? mslPressure;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.length < 2) return;
    final values = samples.map((s) => s.pressureHpa).toList();
    var minVal = values.reduce(math.min);
    var maxVal = values.reduce(math.max);
    if ((maxVal - minVal) < 0.8) {
      final mid = (maxVal + minVal) / 2;
      minVal = mid - 0.5;
      maxVal = mid + 0.5;
    }
    final span = maxVal - minVal;

    // Hairline baseline frame.
    canvas.drawLine(
      Offset(0, size.height - 0.5),
      Offset(size.width, size.height - 0.5),
      Paint()
        ..color = ArenaTheme.border
        ..strokeWidth = 1,
    );

    final path = Path();
    final fillPath = Path();
    for (var i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * size.width;
      final norm = ((values[i] - minVal) / span).clamp(0.0, 1.0);
      final y = size.height - 6 - norm * (size.height - 12);
      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, size.height);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo(size.width, size.height);
    fillPath.close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.22),
            lineColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeJoin = StrokeJoin.round,
    );

    final lastNorm = ((values.last - minVal) / span).clamp(0.0, 1.0);
    final lastPt = Offset(
      size.width - 2.5,
      size.height - 6 - lastNorm * (size.height - 12),
    );
    canvas.drawCircle(lastPt, 3.0, Paint()..color = lineColor);
  }

  @override
  bool shouldRepaint(covariant _BarometerSparklinePainter oldDelegate) {
    return oldDelegate.samples != samples ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.mslPressure != mslPressure;
  }
}

class _CompassCell extends StatelessWidget {
  const _CompassCell({
    required this.headingDeg,
    required this.hasCompass,
    required this.windDirectionDeg,
    required this.windSpeedKmh,
    required this.solarAzimuthDeg,
    required this.lang,
    required this.isEn,
    required this.title,
  });

  final double? headingDeg;
  final bool hasCompass;
  final double? windDirectionDeg;
  final double? windSpeedKmh;
  final double? solarAzimuthDeg;
  final String lang;
  final bool isEn;
  final String title;

  @override
  Widget build(BuildContext context) {
    final windDir = formatWindDir(windDirectionDeg, lang: lang);
    final windSpeedStr = windSpeedKmh != null && windSpeedKmh!.isFinite
        ? '${jsRound(windSpeedKmh!)} km/h'
        : '—';
    final solarStr = solarAzimuthDeg != null && solarAzimuthDeg!.isFinite
        ? '${jsRound(solarAzimuthDeg!)}°'
        : '—';

    return Container(
      color: ArenaTheme.bgDark,
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(
                Icons.explore_rounded,
                size: 16,
                color: ArenaTheme.secondaryPeak,
              ),
              const SizedBox(width: 8),
              Text(
                title.toUpperCase(),
                style: const TextStyle(
                  fontFamily: ArenaTheme.fontBody,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.6,
                  color: ArenaTheme.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Center(
            child: WindSolarCompass(
              headingDeg: headingDeg,
              windDirectionDeg: windDirectionDeg,
              windSpeedKmh: windSpeedKmh,
              solarAzimuthDeg: solarAzimuthDeg,
              hasCompass: hasCompass,
              lang: lang,
              size: 204,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              _LegendChip(
                color: ArenaTheme.secondaryPeak,
                label: isEn
                    ? 'Wind $windDir · $windSpeedStr'
                    : 'Viento $windDir · $windSpeedStr',
              ),
              _LegendChip(
                color: ArenaTheme.accent,
                label: isEn ? 'Sun $solarStr' : 'Sol $solarStr',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TiltCell extends StatelessWidget {
  const _TiltCell({
    required this.controller,
    required this.state,
    required this.isEn,
    required this.title,
    required this.unsupportedNote,
  });

  final WeatherController controller;
  final SensorState state;
  final bool isEn;
  final String title;
  final String unsupportedNote;

  @override
  Widget build(BuildContext context) {
    final supported = state.capabilities.hasAccelerometer || state.isDemoMode;
    final enabled = controller.parallaxEnabled;

    return Container(
      color: ArenaTheme.surfaceElevated,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.screen_rotation_alt_rounded,
                size: 16,
                color: ArenaTheme.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: const TextStyle(
                    fontFamily: ArenaTheme.fontBody,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.6,
                    color: ArenaTheme.textMuted,
                  ),
                ),
              ),
              Switch.adaptive(
                value: enabled,
                activeThumbColor: ArenaTheme.accent,
                activeTrackColor: ArenaTheme.accent.withValues(alpha: 0.35),
                inactiveThumbColor: ArenaTheme.textDim,
                inactiveTrackColor: ArenaTheme.bgDark,
                onChanged: (val) {
                  if (controller.hapticsEnabled) {
                    HapticFeedback.selectionClick();
                  }
                  controller.setParallaxEnabled(val);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: SizedBox(
              width: 146,
              height: 146,
              child: CustomPaint(
                painter: _TiltReticlePainter(
                  tiltX: enabled ? state.parallaxX : 0,
                  tiltY: enabled ? state.parallaxY : 0,
                  active: supported && enabled,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _MiniMetric(
                  label: 'X · ROLL',
                  value:
                      '${state.parallaxX >= 0 ? '+' : ''}${state.parallaxX.toStringAsFixed(2)}',
                  valueColor: enabled ? ArenaTheme.accent : ArenaTheme.textDim,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MiniMetric(
                  label: 'Y · PITCH',
                  value:
                      '${state.parallaxY >= 0 ? '+' : ''}${state.parallaxY.toStringAsFixed(2)}',
                  valueColor: enabled ? ArenaTheme.accent : ArenaTheme.textDim,
                ),
              ),
            ],
          ),
          if (!supported) ...[
            const SizedBox(height: 10),
            Text(
              unsupportedNote,
              style: const TextStyle(
                fontFamily: ArenaTheme.fontBody,
                fontSize: 11.5,
                color: ArenaTheme.textDim,
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              enabled
                  ? (isEn
                      ? 'Drives subtle 3D depth on the atmospheric poster.'
                      : 'Controla la profundidad 3D en la placa atmosférica.')
                  : (isEn
                      ? 'Parallax locked to center.'
                      : 'Parallax fijado en el centro.'),
              style: const TextStyle(
                fontFamily: ArenaTheme.fontBody,
                fontSize: 11.5,
                color: ArenaTheme.textDim,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TiltReticlePainter extends CustomPainter {
  const _TiltReticlePainter({
    required this.tiltX,
    required this.tiltY,
    required this.active,
  });

  final double tiltX;
  final double tiltY;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final half = size.width / 2;

    canvas.drawRect(rect, Paint()..color = ArenaTheme.bgDark);
    canvas.drawRect(
      rect.deflate(0.5),
      Paint()
        ..color = active ? ArenaTheme.borderAccent : ArenaTheme.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    final gridPaint = Paint()
      ..color = ArenaTheme.textLight.withValues(alpha: 0.08)
      ..strokeWidth = 0.8;
    canvas.drawLine(Offset(center.dx, 0), Offset(center.dx, size.height), gridPaint);
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), gridPaint);
    canvas.drawCircle(
      center,
      half * 0.35,
      Paint()
        ..color = ArenaTheme.textLight.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
    canvas.drawCircle(
      center,
      half * 0.72,
      Paint()
        ..color = ArenaTheme.textLight.withValues(alpha: 0.08)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    // Moving dot clamped cleanly inside reticle.
    final dotPos = Offset(
      center.dx + tiltX.clamp(-1.0, 1.0) * (half - 14),
      center.dy + tiltY.clamp(-1.0, 1.0) * (half - 14),
    );

    final dotColor = active ? ArenaTheme.accent : ArenaTheme.textDim;
    canvas.drawLine(
      center,
      dotPos,
      Paint()
        ..color = dotColor.withValues(alpha: 0.40)
        ..strokeWidth = 1.0,
    );
    canvas.drawCircle(
      dotPos,
      10,
      Paint()..color = dotColor.withValues(alpha: 0.18),
    );
    canvas.drawCircle(dotPos, 4.5, Paint()..color = dotColor);
  }

  @override
  bool shouldRepaint(covariant _TiltReticlePainter oldDelegate) {
    return oldDelegate.tiltX != tiltX ||
        oldDelegate.tiltY != tiltY ||
        oldDelegate.active != active;
  }
}

class _AmbientLightCell extends StatelessWidget {
  const _AmbientLightCell({
    required this.lux,
    required this.title,
    required this.isEn,
  });

  final double lux;
  final String title;
  final bool isEn;

  String _formatLux(double value) {
    if (value >= 1000) {
      return '${jsRound(value).toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => isEn ? ',' : '.')} lx';
    }
    return '${value < 10 ? value.toStringAsFixed(1) : jsRound(value)} lx';
  }

  String _bandLabel(double value) {
    if (value < 20) return isEn ? 'Night / Dark' : 'Nocturno / Oscuro';
    if (value < 300) return isEn ? 'Indoor / Twilight' : 'Interior / Penumbra';
    if (value < 2500) return isEn ? 'Overcast daylight' : 'Luz difusa / Nublado';
    if (value < 18000) return isEn ? 'Bright shade' : 'Día luminoso';
    return isEn ? 'Direct sunlight' : 'Sol directo';
  }

  @override
  Widget build(BuildContext context) {
    // Logarithmic normalization 0..100,000 lx -> 0..1.
    final norm = (math.log(lux.clamp(1.0, 100000.0)) / math.log(100000.0))
        .clamp(0.0, 1.0);

    return Container(
      color: ArenaTheme.bgDark,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.light_mode_rounded,
                size: 16,
                color: ArenaTheme.accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: ArenaTheme.fontBody,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                    color: ArenaTheme.textMuted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  _bandLabel(lux),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontFamily: ArenaTheme.fontBody,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: ArenaTheme.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            _formatLux(lux),
            style: const TextStyle(
              fontFamily: ArenaTheme.fontDisplay,
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: ArenaTheme.textLight,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            height: 6,
            width: double.infinity,
            color: ArenaTheme.surface,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: norm,
              child: Container(
                height: 6,
                color: ArenaTheme.accent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: ArenaTheme.bgDark,
        border: Border.all(color: ArenaTheme.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: ArenaTheme.fontBody,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: ArenaTheme.textDim,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: ArenaTheme.fontDisplay,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: valueColor ?? ArenaTheme.textLight,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: ShapeDecoration(
        color: ArenaTheme.surfaceElevated,
        shape: StadiumBorder(
          side: BorderSide(color: color.withValues(alpha: 0.45), width: 1),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontFamily: ArenaTheme.fontBody,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: ArenaTheme.textLight,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
