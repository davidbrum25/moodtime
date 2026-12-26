/// Architectural wind & solar azimuth compass matching Arena & Silicio v1.2.
library;

import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../engine/stage_engine.dart';
import '../theme/arena_theme.dart';

/// Estimates solar azimuth in degrees clockwise from True North (`0°=N, 90°=E,
/// 180°=S, 270°=W`) using the NOAA solar position approximation.
///
/// Works accurately in both Southern and Northern hemispheres. Returns `null`
/// if [lat], [lon], or time values are unusable.
double? estimateSolarAzimuthDeg({
  required double lat,
  required double lon,
  String? localTimeIso,
  int utcOffsetSeconds = 0,
}) {
  if (!lat.isFinite || !lon.isFinite) return null;

  DateTime? localDate;
  if (localTimeIso != null && localTimeIso.length >= 16) {
    final parsed = DateTime.tryParse(localTimeIso);
    if (parsed != null) {
      localDate = parsed;
    }
  }
  final now = localDate ?? DateTime.now();
  final dayStart = DateTime.utc(now.year, 1, 1);
  final thisDay = DateTime.utc(now.year, now.month, now.day);
  final dayOfYear = thisDay.difference(dayStart).inDays + 1;

  final localMinutes = now.hour * 60.0 + now.minute;
  final gamma =
      (2.0 * math.pi / 365.0) * (dayOfYear - 1 + ((localMinutes / 60.0) - 12.0) / 24.0);

  // Equation of time in minutes.
  final eqTime = 229.18 *
      (0.000075 +
          0.001868 * math.cos(gamma) -
          0.032077 * math.sin(gamma) -
          0.014615 * math.cos(2 * gamma) -
          0.040849 * math.sin(2 * gamma));

  // Solar declination in radians.
  final decl = 0.006918 -
      0.399912 * math.cos(gamma) +
      0.070257 * math.sin(gamma) -
      0.006758 * math.cos(2 * gamma) +
      0.000907 * math.sin(2 * gamma) -
      0.002697 * math.cos(3 * gamma) +
      0.00148 * math.sin(3 * gamma);

  final tzMinutes = utcOffsetSeconds / 60.0;
  final trueSolarTime = localMinutes + eqTime + 4.0 * lon - tzMinutes;
  final normalizedSolarMin = ((trueSolarTime % 1440.0) + 1440.0) % 1440.0;
  final hourAngleRad = ((normalizedSolarMin / 4.0) - 180.0) * math.pi / 180.0;
  final latRad = lat.clamp(-89.9, 89.9) * math.pi / 180.0;

  // Azimuth clockwise from North in both hemispheres.
  final y = -math.sin(hourAngleRad) * math.cos(decl);
  final x = math.sin(decl) * math.cos(latRad) -
      math.cos(decl) * math.sin(latRad) * math.cos(hourAngleRad);

  final azDeg = (math.atan2(y, x) * 180.0 / math.pi + 360.0) % 360.0;
  return azDeg.isFinite ? azDeg : null;
}

class WindSolarCompass extends StatefulWidget {
  const WindSolarCompass({
    super.key,
    required this.headingDeg,
    required this.windDirectionDeg,
    this.windSpeedKmh,
    this.solarAzimuthDeg,
    this.hasCompass = false,
    required this.lang,
    this.size = 220,
  });

  final double? headingDeg;
  final double? windDirectionDeg;
  final double? windSpeedKmh;
  final double? solarAzimuthDeg;
  final bool hasCompass;
  final String lang;
  final double size;

  @override
  State<WindSolarCompass> createState() => _WindSolarCompassState();
}

class _WindSolarCompassState extends State<WindSolarCompass> {
  double _unwrappedHeading = 0;

  @override
  void initState() {
    super.initState();
    _unwrappedHeading = _activeHeading ?? 0;
  }

  @override
  void didUpdateWidget(covariant WindSolarCompass oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _activeHeading;
    if (next == null) return;
    final currentMod = ((_unwrappedHeading % 360.0) + 360.0) % 360.0;
    var delta = next - currentMod;
    if (delta > 180.0) delta -= 360.0;
    if (delta < -180.0) delta += 360.0;
    _unwrappedHeading += delta;
  }

  double? get _activeHeading =>
      widget.hasCompass && widget.headingDeg != null && widget.headingDeg!.isFinite
          ? ((widget.headingDeg! % 360.0) + 360.0) % 360.0
          : null;

  bool get _isEn => widget.lang.toLowerCase().startsWith('en');

  @override
  Widget build(BuildContext context) {
    final activeHeading = _activeHeading;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final windDirLabel = formatWindDir(widget.windDirectionDeg, lang: widget.lang);
    final headingLabel = activeHeading != null
        ? '${jsRound(activeHeading)}° ${formatWindDir(activeHeading, lang: widget.lang)}'
        : (_isEn ? 'Static North' : 'Norte fijo');
    final windSpeedText = widget.windSpeedKmh != null && widget.windSpeedKmh!.isFinite
        ? '${jsRound(widget.windSpeedKmh!)} km/h'
        : null;
    final solarText =
        widget.solarAzimuthDeg != null && widget.solarAzimuthDeg!.isFinite
            ? '${jsRound(widget.solarAzimuthDeg!)}°'
            : null;

    final semanticLabel = _isEn
        ? 'Wind and solar compass. Heading $headingLabel. Wind from $windDirLabel${windSpeedText != null ? ' at $windSpeedText' : ''}${solarText != null ? '. Solar azimuth $solarText' : ''}.'
        : 'Brújula de viento y sol. Rumbo $headingLabel. Viento del $windDirLabel${windSpeedText != null ? ' a $windSpeedText' : ''}${solarText != null ? '. Azimut solar $solarText' : ''}.';

    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: activeHeading != null ? _unwrappedHeading : 0),
          duration: disableAnim
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (context, animatedHeading, _) {
            final dialAngleDeg = activeHeading != null ? -animatedHeading : 0.0;
            return CustomPaint(
              size: Size.square(widget.size),
              painter: _WindSolarCompassPainter(
                dialAngleDeg: dialAngleDeg,
                activeHeadingDeg: activeHeading,
                windDirectionDeg: widget.windDirectionDeg,
                windSpeedKmh: widget.windSpeedKmh,
                solarAzimuthDeg: widget.solarAzimuthDeg,
                isEn: _isEn,
                windDirLabel: windDirLabel,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _WindSolarCompassPainter extends CustomPainter {
  const _WindSolarCompassPainter({
    required this.dialAngleDeg,
    required this.activeHeadingDeg,
    required this.windDirectionDeg,
    required this.windSpeedKmh,
    required this.solarAzimuthDeg,
    required this.isEn,
    required this.windDirLabel,
  });

  final double dialAngleDeg;
  final double? activeHeadingDeg;
  final double? windDirectionDeg;
  final double? windSpeedKmh;
  final double? solarAzimuthDeg;
  final bool isEn;
  final String windDirLabel;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = (math.min(size.width, size.height) / 2) - 4;
    final dialRad = dialAngleDeg * math.pi / 180.0;

    // Deep circular instrument well.
    final wellPaint = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0xFF1E1B17),
          Color(0xFF121110),
        ],
        radius: 0.96,
      ).createShader(Rect.fromCircle(center: center, radius: outerRadius));
    canvas.drawCircle(center, outerRadius, wellPaint);

    // Subtle outer hairline and inner concentric architectural rings.
    canvas.drawCircle(
      center,
      outerRadius,
      Paint()
        ..color = ArenaTheme.borderStrong.withValues(alpha: 0.34)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
    canvas.drawCircle(
      center,
      outerRadius * 0.80,
      Paint()
        ..color = ArenaTheme.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    canvas.drawCircle(
      center,
      outerRadius * 0.50,
      Paint()
        ..color = ArenaTheme.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    // Fine crosshair axes across the instrument.
    final crossPaint = Paint()
      ..color = ArenaTheme.textLight.withValues(alpha: 0.08)
      ..strokeWidth = 0.8;
    canvas.drawLine(
      Offset(center.dx - outerRadius * 0.72, center.dy),
      Offset(center.dx + outerRadius * 0.72, center.dy),
      crossPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - outerRadius * 0.72),
      Offset(center.dx, center.dy + outerRadius * 0.72),
      crossPaint,
    );

    // Rotating dial (ticks, cardinals, wind vector, solar azimuth marker).
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(dialRad);

    // 72 degree ticks (5° minor, 15° medium, 45° major, 90° cardinal).
    for (var deg = 0; deg < 360; deg += 5) {
      final rad = (deg - 90) * math.pi / 180.0;
      final isCardinal = deg % 90 == 0;
      final isMajor = deg % 45 == 0;
      final isMedium = deg % 15 == 0;

      final tickLength = isCardinal
          ? 12.0
          : isMajor
              ? 9.0
              : isMedium
                  ? 6.0
                  : 3.5;

      final tickStart = outerRadius - 2;
      final tickEnd = tickStart - tickLength;
      final p1 = Offset(math.cos(rad) * tickStart, math.sin(rad) * tickStart);
      final p2 = Offset(math.cos(rad) * tickEnd, math.sin(rad) * tickEnd);

      final paint = Paint()
        ..strokeWidth = isCardinal ? 1.8 : (isMajor ? 1.2 : 0.75)
        ..color = deg == 0
            ? ArenaTheme.accent
            : isCardinal
                ? ArenaTheme.textLight.withValues(alpha: 0.72)
                : isMajor
                    ? ArenaTheme.textLight.withValues(alpha: 0.42)
                    : ArenaTheme.textLight.withValues(alpha: 0.16);
      canvas.drawLine(p1, p2, paint);
    }

    // North gold pointer pip.
    final northPath = Path()
      ..moveTo(0, -(outerRadius + 1))
      ..lineTo(-5, -(outerRadius - 9))
      ..lineTo(5, -(outerRadius - 9))
      ..close();
    canvas.drawPath(northPath, Paint()..color = ArenaTheme.accent);

    // Cardinal letters kept upright regardless of dial rotation.
    final cardinals = [
      (label: 'N', deg: 0.0, color: ArenaTheme.accent),
      (label: 'E', deg: 90.0, color: ArenaTheme.textLight.withValues(alpha: 0.85)),
      (label: 'S', deg: 180.0, color: ArenaTheme.textLight.withValues(alpha: 0.75)),
      (
        label: isEn ? 'W' : 'O',
        deg: 270.0,
        color: ArenaTheme.textLight.withValues(alpha: 0.75),
      ),
    ];
    final letterRadius = outerRadius - 26;
    for (final c in cardinals) {
      final rad = (c.deg - 90) * math.pi / 180.0;
      final pos = Offset(math.cos(rad) * letterRadius, math.sin(rad) * letterRadius);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(-dialRad);
      final tp = TextPainter(
        text: TextSpan(
          text: c.label,
          style: TextStyle(
            fontFamily: ArenaTheme.fontDisplay,
            fontSize: size.width * 0.064,
            fontWeight: FontWeight.w800,
            color: c.color,
            letterSpacing: 0.8,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }

    // Solar azimuth marker (Dorado #D4A359).
    if (solarAzimuthDeg != null && solarAzimuthDeg!.isFinite) {
      final sunRad = (solarAzimuthDeg! - 90.0) * math.pi / 180.0;
      final sunPos = Offset(
        math.cos(sunRad) * (outerRadius * 0.80),
        math.sin(sunRad) * (outerRadius * 0.80),
      );
      canvas.drawCircle(
        sunPos,
        10.5,
        Paint()..color = ArenaTheme.accent.withValues(alpha: 0.20),
      );
      canvas.drawCircle(
        sunPos,
        5.8,
        Paint()
          ..color = ArenaTheme.bgDark
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        sunPos,
        5.8,
        Paint()
          ..color = ArenaTheme.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
      canvas.drawCircle(sunPos, 2.3, Paint()..color = ArenaTheme.accent);
    }

    // Wind directional vector (Cobalto Peak #58C2F5).
    if (windDirectionDeg != null && windDirectionDeg!.isFinite) {
      final wRad = (windDirectionDeg! - 90.0) * math.pi / 180.0;
      final rim = outerRadius - 6;
      final innerHub = outerRadius * 0.36;
      final start = Offset(math.cos(wRad) * rim, math.sin(wRad) * rim);
      final end = Offset(math.cos(wRad) * innerHub, math.sin(wRad) * innerHub);
      final tail = Offset(
        math.cos(wRad) * (outerRadius * 0.80),
        math.sin(wRad) * (outerRadius * 0.80),
      );

      // Subtle glow along the wind line.
      canvas.drawLine(
        tail,
        end,
        Paint()
          ..color = ArenaTheme.secondary.withValues(alpha: 0.38)
          ..strokeWidth = 5.5
          ..strokeCap = StrokeCap.butt,
      );
      canvas.drawLine(
        tail,
        end,
        Paint()
          ..color = ArenaTheme.secondaryPeak
          ..strokeWidth = 2.1
          ..strokeCap = StrokeCap.butt,
      );

      // Directional arrowhead pointing inward along wind flow.
      final perp = wRad + math.pi / 2;
      final inwardArrow = Path()
        ..moveTo(
          end.dx - math.cos(wRad) * 2,
          end.dy - math.sin(wRad) * 2,
        )
        ..lineTo(
          end.dx + math.cos(wRad) * 11 + math.cos(perp) * 5.2,
          end.dy + math.sin(wRad) * 11 + math.sin(perp) * 5.2,
        )
        ..lineTo(
          end.dx + math.cos(wRad) * 11 - math.cos(perp) * 5.2,
          end.dy + math.sin(wRad) * 11 - math.sin(perp) * 5.2,
        )
        ..close();
      canvas.drawPath(inwardArrow, Paint()..color = ArenaTheme.secondaryPeak);

      // Small origin dot on bezel marking direction wind blows FROM.
      canvas.drawCircle(start, 3.2, Paint()..color = ArenaTheme.secondaryPeak);
    }

    canvas.restore();

    // Fixed top lubber triangle when magnetometer heading is active.
    if (activeHeadingDeg != null) {
      final lubber = Path()
        ..moveTo(center.dx, center.dy - outerRadius - 3)
        ..lineTo(center.dx - 5, center.dy - outerRadius - 10)
        ..lineTo(center.dx + 5, center.dy - outerRadius - 10)
        ..close();
      canvas.drawPath(lubber, Paint()..color = ArenaTheme.textLight);
    }

    // Center crosshair readout disc.
    final hubRadius = outerRadius * 0.34;
    canvas.drawCircle(center, hubRadius, Paint()..color = ArenaTheme.bgDark);
    canvas.drawCircle(
      center,
      hubRadius,
      Paint()
        ..color = activeHeadingDeg != null
            ? ArenaTheme.borderAccent
            : ArenaTheme.borderCobalt
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );

    final String topTag;
    final String mainValue;
    final String subValue;

    if (activeHeadingDeg != null) {
      topTag = isEn ? 'HDG' : 'RUMBO';
      mainValue = '${jsRound(activeHeadingDeg!)}°';
      subValue = formatWindDir(activeHeadingDeg, lang: isEn ? 'en' : 'es');
    } else {
      topTag = isEn ? 'WIND' : 'VIENTO';
      mainValue = windDirLabel;
      subValue = windSpeedKmh != null && windSpeedKmh!.isFinite
          ? '${jsRound(windSpeedKmh!)} km/h'
          : '—';
    }

    _paintCenteredText(
      canvas,
      topTag,
      center.translate(0, -hubRadius * 0.44),
      TextStyle(
        fontFamily: ArenaTheme.fontBody,
        fontSize: math.max(8.5, size.width * 0.036),
        fontWeight: FontWeight.w700,
        letterSpacing: 1.6,
        color: activeHeadingDeg != null
            ? ArenaTheme.accent
            : ArenaTheme.secondaryPeak,
      ),
    );
    _paintCenteredText(
      canvas,
      mainValue,
      center.translate(0, -1),
      TextStyle(
        fontFamily: ArenaTheme.fontDisplay,
        fontSize: math.max(16, size.width * 0.095),
        fontWeight: FontWeight.w800,
        height: 1.0,
        color: ArenaTheme.textLight,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    _paintCenteredText(
      canvas,
      subValue,
      center.translate(0, hubRadius * 0.45),
      TextStyle(
        fontFamily: ArenaTheme.fontBody,
        fontSize: math.max(9.0, size.width * 0.042),
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
        color: ArenaTheme.textMuted,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }

  void _paintCenteredText(
    Canvas canvas,
    String text,
    Offset center,
    TextStyle style,
  ) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _WindSolarCompassPainter oldDelegate) {
    return oldDelegate.dialAngleDeg != dialAngleDeg ||
        oldDelegate.activeHeadingDeg != activeHeadingDeg ||
        oldDelegate.windDirectionDeg != windDirectionDeg ||
        oldDelegate.windSpeedKmh != windSpeedKmh ||
        oldDelegate.solarAzimuthDeg != solarAzimuthDeg ||
        oldDelegate.isEn != isEn ||
        oldDelegate.windDirLabel != windDirLabel;
  }
}
