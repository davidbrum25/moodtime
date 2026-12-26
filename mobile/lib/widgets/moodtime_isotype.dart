/// Crisp vector painter rendering `assets/branding/moodtime_isotipo.svg` (40x40).
library;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/arena_theme.dart';

class MoodtimeIsotype extends StatelessWidget {
  const MoodtimeIsotype({
    super.key,
    this.size = 24,
    this.color = ArenaTheme.textLight,
    this.semanticLabel,
  });

  final double size;
  final Color color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final painted = SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _MoodtimeIsotypePainter(color: color),
      ),
    );

    if (semanticLabel != null && semanticLabel!.isNotEmpty) {
      return Semantics(
        label: semanticLabel,
        image: true,
        child: ExcludeSemantics(child: painted),
      );
    }
    return ExcludeSemantics(child: painted);
  }
}

class _MoodtimeIsotypePainter extends CustomPainter {
  const _MoodtimeIsotypePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / 40.0;
    final scaleY = size.height / 40.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.save();
    canvas.scale(scaleX, scaleY);

    // Exact path from assets/branding/moodtime_isotipo.svg (path1)
    final path = Path()
      ..moveTo(8.2, 3.0)
      ..lineTo(13.6, 3.0)
      ..cubicTo(15.1, 3.0, 16.1, 3.9, 16.8, 5.2)
      ..lineTo(18.6, 8.6)
      ..cubicTo(19.2, 9.7, 20.8, 9.7, 21.4, 8.6)
      ..lineTo(23.2, 5.2)
      ..cubicTo(23.9, 3.9, 24.9, 3.0, 26.4, 3.0)
      ..lineTo(31.8, 3.0)
      ..cubicTo(33.9, 3.0, 35.4, 4.5, 35.4, 6.6)
      ..lineTo(35.4, 13.2)
      ..cubicTo(35.4, 14.3, 34.5, 15.2, 33.4, 15.2)
      ..lineTo(30.8, 15.2)
      ..cubicTo(28.4, 15.2, 26.5, 17.1, 26.5, 19.5)
      ..lineTo(26.5, 20.5)
      ..cubicTo(26.5, 22.9, 28.4, 24.8, 30.8, 24.8)
      ..lineTo(33.4, 24.8)
      ..cubicTo(34.5, 24.8, 35.4, 25.7, 35.4, 26.8)
      ..lineTo(35.4, 33.4)
      ..cubicTo(35.4, 35.5, 33.9, 37.0, 31.8, 37.0)
      ..lineTo(26.8, 37.0)
      ..cubicTo(25.3, 37.0, 24.2, 35.9, 24.2, 34.4)
      ..lineTo(24.2, 24.2)
      ..cubicTo(24.2, 23.1, 22.9, 22.6, 22.2, 23.5)
      ..lineTo(21.1, 24.9)
      ..cubicTo(20.5, 25.7, 19.5, 25.7, 18.9, 24.9)
      ..lineTo(17.8, 23.5)
      ..cubicTo(17.1, 22.6, 15.8, 23.1, 15.8, 24.2)
      ..lineTo(15.8, 34.4)
      ..cubicTo(15.8, 35.9, 14.7, 37.0, 13.2, 37.0)
      ..lineTo(8.2, 37.0)
      ..cubicTo(6.1, 37.0, 4.6, 35.5, 4.6, 33.4)
      ..lineTo(4.6, 31.6)
      ..cubicTo(4.6, 30.5, 5.5, 29.6, 6.6, 29.6)
      ..lineTo(8.6, 29.6)
      ..cubicTo(11.0, 29.6, 12.9, 27.7, 12.9, 25.3)
      ..lineTo(12.9, 24.7)
      ..cubicTo(12.9, 22.3, 11.0, 20.4, 8.6, 20.4)
      ..lineTo(6.6, 20.4)
      ..cubicTo(5.5, 20.4, 4.6, 19.5, 4.6, 18.4)
      ..lineTo(4.6, 18.0)
      ..cubicTo(4.6, 16.9, 5.5, 16.0, 6.6, 16.0)
      ..lineTo(8.6, 16.0)
      ..cubicTo(11.0, 16.0, 12.9, 14.1, 12.9, 11.7)
      ..lineTo(12.9, 11.1)
      ..cubicTo(12.9, 8.7, 11.0, 6.8326345, 8.6, 6.8326345)
      ..lineTo(4.6, 6.8326345)
      ..cubicTo(4.6, 4.7326345, 6.1, 3.0, 8.2, 3.0)
      ..close();

    canvas.drawPath(path, paint);

    // Left signature BRUSAN capsule pills (rect1, rect2)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0.6, 9.5, 10.2, 3.8),
        const Radius.circular(1.9),
      ),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0.6, 23.1, 10.2, 3.8),
        const Radius.circular(1.9),
      ),
      paint,
    );

    // Right signature horizon capsule pill (rect3)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(29.2, 18.1, 10.2, 3.8),
        const Radius.circular(1.9),
      ),
      paint,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MoodtimeIsotypePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
