/// Minimal geometric weather icon painter matching `renderMiniIcon` in `js/stages.js`.
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../engine/stage_engine.dart';
import '../theme/arena_theme.dart';

class MiniWeatherIcon extends StatelessWidget {
  const MiniWeatherIcon({
    super.key,
    required this.weatherCode,
    this.isDay = 1,
    this.size = 20,
    this.color = ArenaTheme.textLight,
  });

  final int weatherCode;
  final int isDay;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _MiniWeatherIconPainter(
            weatherCode: weatherCode,
            isDay: isDay,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _MiniWeatherIconPainter extends CustomPainter {
  const _MiniWeatherIconPainter({
    required this.weatherCode,
    required this.isDay,
    required this.color,
  });

  final int weatherCode;
  final int isDay;
  final Color color;

  Path _cloudPath({required double baseY, required bool compact}) {
    if (compact) {
      // M5 17h13a3 3 0 0 0 .4-5.95A4.8 4.8 0 0 0 9.1 9.8 3.5 3.5 0 0 0 5 17Z
      return Path()
        ..moveTo(5, baseY)
        ..lineTo(18, baseY)
        ..arcToPoint(
          Offset(18.4, baseY - 5.95),
          radius: const Radius.circular(3.0),
          clockwise: false,
        )
        ..arcToPoint(
          Offset(9.1, baseY - 7.2),
          radius: const Radius.circular(4.8),
          clockwise: false,
        )
        ..arcToPoint(
          Offset(5, baseY),
          radius: const Radius.circular(3.5),
          clockwise: false,
        )
        ..close();
    }
    // M5 baseYh14a3.5 3.5 0 0 0 .5-6.95A5.5 5.5 0 0 0 8.6 (baseY-7.8) 4 4 0 0 0 5 baseYZ
    return Path()
      ..moveTo(5, baseY)
      ..lineTo(19, baseY)
      ..arcToPoint(
        Offset(19.5, baseY - 6.95),
        radius: const Radius.circular(3.5),
        clockwise: false,
      )
      ..arcToPoint(
        Offset(8.6, baseY - 7.8),
        radius: const Radius.circular(5.5),
        clockwise: false,
      )
      ..arcToPoint(
        Offset(5, baseY),
        radius: const Radius.circular(4.0),
        clockwise: false,
      )
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.square
      ..strokeJoin = StrokeJoin.miter
      ..isAntiAlias = true;

    canvas.save();
    canvas.scale(size.width / 24.0, size.height / 24.0);

    if (kThunderCodes.contains(weatherCode)) {
      canvas.drawPath(_cloudPath(baseY: 13, compact: false), paint);
      final bolt = Path()
        ..moveTo(13, 13)
        ..lineTo(10, 18)
        ..lineTo(13, 18)
        ..lineTo(11, 22);
      canvas.drawPath(bolt, paint);
    } else if (kSnowCodes.contains(weatherCode)) {
      canvas.drawLine(const Offset(12, 3), const Offset(12, 21), paint);
      canvas.drawLine(const Offset(4.2, 7.5), const Offset(19.8, 16.5), paint);
      canvas.drawLine(const Offset(19.8, 7.5), const Offset(4.2, 16.5), paint);
    } else if (kRainCodes.contains(weatherCode)) {
      canvas.drawPath(_cloudPath(baseY: 14, compact: false), paint);
      canvas.drawLine(const Offset(9, 17), const Offset(8, 21), paint);
      canvas.drawLine(const Offset(15, 17), const Offset(14, 21), paint);
    } else if (kFogCodes.contains(weatherCode)) {
      canvas.drawLine(const Offset(4, 9), const Offset(20, 9), paint);
      canvas.drawLine(const Offset(6, 13), const Offset(18, 13), paint);
      canvas.drawLine(const Offset(4, 17), const Offset(16, 17), paint);
    } else if (weatherCode == 0) {
      if (isDay == 0) {
        final moon = Path()
          ..moveTo(15.5, 4.5)
          ..arcToPoint(
            const Offset(19.5, 17.3),
            radius: const Radius.circular(7),
            largeArc: true,
            clockwise: false,
          )
          ..arcToPoint(
            const Offset(15.5, 4.5),
            radius: const Radius.circular(5.6),
            clockwise: true,
          )
          ..close();
        canvas.drawPath(moon, paint);
      } else {
        canvas.drawCircle(const Offset(12, 12), 4, paint);
        canvas.drawLine(const Offset(12, 3), const Offset(12, 5), paint);
        canvas.drawLine(const Offset(12, 19), const Offset(12, 21), paint);
        canvas.drawLine(const Offset(3, 12), const Offset(5, 12), paint);
        canvas.drawLine(const Offset(19, 12), const Offset(21, 12), paint);
      }
    } else if (weatherCode == 1 || weatherCode == 2) {
      canvas.drawCircle(const Offset(15, 8), 3, paint);
      canvas.drawPath(_cloudPath(baseY: 17, compact: true), paint);
    } else {
      canvas.drawPath(_cloudPath(baseY: 16, compact: false), paint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MiniWeatherIconPainter oldDelegate) {
    return oldDelegate.weatherCode != weatherCode ||
        oldDelegate.isDay != isDay ||
        oldDelegate.color != color;
  }
}
