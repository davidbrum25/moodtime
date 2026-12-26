/// Handcrafted multi-layer geometric emblems for all 10 Moodtime weather stages.
///
/// Mirrors `renderStageEmblem` in `js/stages.js` using crisp `CustomPainter`
/// layers with ambient motion respecting `motionPaused` and reduced-motion.
library;

import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/stage.dart';

class StageEmblem extends StatefulWidget {
  const StageEmblem({
    super.key,
    required this.stageId,
    this.size = 160,
    this.motionPaused = false,
    this.parallaxX = 0,
    this.parallaxY = 0,
  });

  final StageId stageId;
  final double size;
  final bool motionPaused;
  final double parallaxX;
  final double parallaxY;

  @override
  State<StageEmblem> createState() => _StageEmblemState();
}

class _StageEmblemState extends State<StageEmblem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
      value: 0.12,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _syncPlayback();
  }

  @override
  void didUpdateWidget(covariant StageEmblem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.motionPaused != widget.motionPaused) {
      _syncPlayback();
    }
  }

  void _syncPlayback() {
    final shouldPause = widget.motionPaused || _disableAnimations;
    if (shouldPause) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final offsetX = widget.motionPaused ? 0.0 : widget.parallaxX.clamp(-1.0, 1.0) * 6.0;
    final offsetY = widget.motionPaused ? 0.0 : widget.parallaxY.clamp(-1.0, 1.0) * 4.5;

    return ExcludeSemantics(
      child: RepaintBoundary(
        child: Transform.translate(
          offset: Offset(offsetX, offsetY),
          child: SizedBox(
            width: widget.size,
            height: widget.size * 0.90,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                return CustomPaint(
                  painter: _StageEmblemPainter(
                    stageId: widget.stageId,
                    progress: _controller.value,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _StageEmblemPainter extends CustomPainter {
  const _StageEmblemPainter({
    required this.stageId,
    required this.progress,
  });

  final StageId stageId;
  final double progress;

  double get _tau => math.pi * 2.0;

  double _wave(double cycles, [double phase = 0]) =>
      math.sin((progress * cycles + phase) * _tau);

  (double w, double h) _viewBox(StageId id) {
    switch (id) {
      case StageId.amanecer:
        return (220, 156);
      case StageId.despejado:
        return (172, 172);
      case StageId.parcial:
        return (200, 156);
      case StageId.cubierto:
        return (212, 152);
      case StageId.niebla:
        return (212, 152);
      case StageId.lluvia:
        return (180, 180);
      case StageId.tormenta:
        return (200, 176);
      case StageId.nieve:
        return (180, 180);
      case StageId.viento:
        return (216, 152);
      case StageId.noche:
        return (184, 164);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final (vbW, vbH) = _viewBox(stageId);
    final scale = math.min(size.width / vbW, size.height / vbH);
    final dx = (size.width - vbW * scale) / 2.0;
    final dy = (size.height - vbH * scale) / 2.0;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale, scale);

    switch (stageId) {
      case StageId.amanecer:
        _paintAmanecer(canvas);
      case StageId.despejado:
        _paintDespejado(canvas);
      case StageId.parcial:
        _paintParcial(canvas);
      case StageId.cubierto:
        _paintCubierto(canvas);
      case StageId.niebla:
        _paintNiebla(canvas);
      case StageId.lluvia:
        _paintLluvia(canvas);
      case StageId.tormenta:
        _paintTormenta(canvas);
      case StageId.nieve:
        _paintNieve(canvas);
      case StageId.viento:
        _paintViento(canvas);
      case StageId.noche:
        _paintNoche(canvas);
    }

    canvas.restore();
  }

  void _paintAmanecer(Canvas canvas) {
    final breath = 1.0 + _wave(9) * 0.04;
    final driftA = _wave(7) * 5.0;
    final driftB = _wave(8, 0.35) * -5.0;
    final driftC = _wave(6, 0.6) * 4.0;

    // Warm radial halo
    canvas.save();
    canvas.translate(110, 84);
    canvas.scale(74 * breath, 52 * breath);
    canvas.drawCircle(
      Offset.zero,
      1,
      Paint()
        ..shader = const RadialGradient(
          stops: [0.0, 0.55, 1.0],
          colors: [
            Color(0x6BE7BE7D),
            Color(0x24D4A359),
            Color(0x00D4A359),
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1)),
    );
    canvas.restore();

    // Soft mist ellipses behind horizon
    void drawMistEllipse(double cx, double cy, double rx, double ry, Color center, Color mid) {
      canvas.save();
      canvas.translate(cx, cy);
      canvas.scale(rx, ry);
      canvas.drawCircle(
        Offset.zero,
        1,
        Paint()
          ..shader = RadialGradient(
            stops: const [0.0, 0.5, 1.0],
            colors: [center, mid, const Color(0x00F4F1EA)],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1)),
      );
      canvas.restore();
    }

    drawMistEllipse(110 + driftA, 96.5, 94, 11, const Color(0x5CF4F1EA), const Color(0x2CE8CFA0));
    drawMistEllipse(110 + driftB, 109.5, 82, 9, const Color(0x45F4F1EA), const Color(0x18F4F1EA));
    drawMistEllipse(110 + driftC, 121.5, 64, 7.5, const Color(0x40F4F1EA), const Color(0x14F4F1EA));

    // Clipped rising sun
    canvas.save();
    canvas.clipRect(const Rect.fromLTWH(-40, -40, 300, 132));
    const sunRect = Rect.fromLTWH(74, 56, 72, 72);
    canvas.drawCircle(
      const Offset(110, 92),
      38,
      Paint()
        ..color = const Color(0x55F6DCAB)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawCircle(
      const Offset(110, 92),
      36,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.55, 1.0],
          colors: [Color(0xFFF6DCAB), Color(0xFFD4A359), Color(0x8C9A7238)],
        ).createShader(sunRect),
    );
    canvas.drawCircle(
      const Offset(110, 92),
      24,
      Paint()..color = const Color(0x2EF4F1EA),
    );
    canvas.restore();

    // 5 rising rays
    final rayPaint = Paint()
      ..color = const Color(0xFFE2B976)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(110, 22), const Offset(110, 38), rayPaint);
    canvas.drawLine(const Offset(71, 36), const Offset(81, 48), rayPaint);
    canvas.drawLine(const Offset(149, 36), const Offset(139, 48), rayPaint);
    canvas.drawLine(const Offset(46, 67), const Offset(60, 72), rayPaint);
    canvas.drawLine(const Offset(174, 67), const Offset(160, 72), rayPaint);

    // Horizon & mist bars
    void drawMistBar(Rect rect, double opacity, {bool bright = true}) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            stops: bright ? const [0.0, 0.28, 0.5, 0.72, 1.0] : const [0.0, 0.5, 1.0],
            colors: bright
                ? [
                    const Color(0x00F4F1EA),
                    Color.fromRGBO(232, 207, 160, 0.34 * opacity),
                    Color.fromRGBO(244, 241, 234, 0.62 * opacity),
                    Color.fromRGBO(232, 207, 160, 0.34 * opacity),
                    const Color(0x00F4F1EA),
                  ]
                : [
                    const Color(0x00F4F1EA),
                    Color.fromRGBO(244, 241, 234, 0.46 * opacity),
                    const Color(0x00F4F1EA),
                  ],
          ).createShader(rect),
      );
    }

    drawMistBar(const Rect.fromLTWH(24, 91, 172, 2), 1.0);
    drawMistBar(Rect.fromLTWH(44 + driftB, 101, 132, 2.4), 0.68);
    drawMistBar(Rect.fromLTWH(62 + driftC, 113, 96, 2), 0.54, bright: false);
    drawMistBar(Rect.fromLTWH(80 + driftA * 0.6, 124, 60, 1.6), 0.38, bright: false);
  }

  void _paintDespejado(Canvas canvas) {
    final breath = 1.0 + _wave(10) * 0.04;
    final spinCW = progress * _tau * 2;
    final spinCCW = -progress * _tau;

    // Bright paper aura
    canvas.drawCircle(
      const Offset(86, 86),
      76 * breath,
      Paint()
        ..shader = const RadialGradient(
          stops: [0.0, 0.6, 1.0],
          colors: [Color(0x75F4F1EA), Color(0x24F4F1EA), Color(0x00F4F1EA)],
        ).createShader(Rect.fromCircle(center: const Offset(86, 86), radius: 76)),
    );

    // Dashed outer corona
    canvas.save();
    canvas.translate(86, 86);
    canvas.rotate(spinCCW);
    _drawDashedCircle(
      canvas,
      Offset.zero,
      66,
      Paint()
        ..color = const Color(0x2E121110)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
      3,
      7,
    );
    canvas.restore();

    // 8 rotating Carbón rays
    canvas.save();
    canvas.translate(86, 86);
    canvas.rotate(spinCW);
    final rayPaint = Paint()
      ..color = const Color(0xFF121110)
      ..strokeWidth = 5.0
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 8; i++) {
      final angle = i * (math.pi / 4);
      final p1 = Offset(math.cos(angle) * 44, math.sin(angle) * 44);
      final p2 = Offset(math.cos(angle) * 64, math.sin(angle) * 64);
      canvas.drawLine(p1, p2, rayPaint);
    }
    canvas.restore();

    // Core glow + crisp dark sun disc
    canvas.drawCircle(
      const Offset(86, 86),
      31 * breath,
      Paint()
        ..color = const Color(0x99FFFCF0)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawCircle(
      const Offset(86, 86),
      28 * breath,
      Paint()..color = const Color(0xFF121110),
    );
    canvas.drawCircle(
      const Offset(86, 86),
      35 * (1.0 + _wave(10, 0.25) * 0.05),
      Paint()
        ..color = const Color(0x38121110)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  void _paintParcial(Canvas canvas) {
    final breath = 1.0 + _wave(9) * 0.04;
    final spin = progress * _tau * 2;
    final drift1 = _wave(6) * -5.0;
    final drift2 = _wave(5, 0.3) * 6.0;
    final drift3 = _wave(7, 0.6) * -4.0;

    // Gold sun aura
    canvas.drawCircle(
      const Offset(118, 58),
      50 * breath,
      Paint()
        ..shader = const RadialGradient(
          stops: [0.0, 0.65, 1.0],
          colors: [Color(0x73E7BE7D), Color(0x1FD4A359), Color(0x00D4A359)],
        ).createShader(Rect.fromCircle(center: const Offset(118, 58), radius: 50)),
    );

    // Dashed orbit
    canvas.save();
    canvas.translate(118, 58);
    canvas.rotate(spin);
    _drawDashedCircle(
      canvas,
      Offset.zero,
      36,
      Paint()
        ..color = const Color(0x57D4A359)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
      4,
      5,
    );
    canvas.restore();

    // Sun core
    canvas.drawCircle(
      const Offset(118, 58),
      29 * breath,
      Paint()
        ..color = const Color(0x66F6DCAB)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawCircle(
      const Offset(118, 58),
      27 * breath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF6DCAB), Color(0xFFD4A359)],
        ).createShader(Rect.fromCircle(center: const Offset(118, 58), radius: 27)),
    );

    // Cobalt architectural bars
    canvas.drawRect(
      Rect.fromLTWH(50 + drift1, 56, 70, 16),
      Paint()..color = const Color(0xFF58C2F5),
    );
    final bandRect = Rect.fromLTWH(28 + drift2, 72, 128, 20);
    canvas.drawRect(
      bandRect,
      Paint()
        ..shader = const LinearGradient(
          stops: [0.0, 0.55, 1.0],
          colors: [Color(0xFF58C2F5), Color(0xFF2589BD), Color(0xFF175475)],
        ).createShader(bandRect),
    );
    canvas.drawRect(
      Rect.fromLTWH(44 + drift3, 99, 112, 5),
      Paint()..color = const Color(0x6BF4F1EA),
    );
    canvas.drawRect(
      Rect.fromLTWH(66 + drift1 * 0.7, 110, 68, 3),
      Paint()..color = const Color(0x85D4A359),
    );
  }

  void _paintCubierto(Canvas canvas) {
    final drift1 = _wave(6) * -5.0;
    final drift2 = _wave(5, 0.35) * 6.0;
    final drift3 = _wave(7, 0.65) * -4.0;

    final topGrad = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xE0F4F1EA), Color(0xA69A948B)],
    );
    final midGrad = const LinearGradient(
      stops: [0.0, 0.5, 1.0],
      colors: [Color(0xFF6F6960), Color(0xFF4A443C), Color(0xFF2A2621)],
    );

    final r3 = Rect.fromLTWH(54 + drift3, 34, 104, 26);
    canvas.save();
    canvas.drawRect(
      r3,
      Paint()
        ..shader = topGrad.createShader(r3)
        ..color = const Color(0x8CFFFFFF),
    );
    canvas.restore();

    final r1 = Rect.fromLTWH(30 + drift1, 54, 138, 28);
    canvas.drawRect(r1, Paint()..shader = topGrad.createShader(r1));

    final r2 = Rect.fromLTWH(20 + drift2, 76, 172, 26);
    canvas.drawRect(r2, Paint()..shader = midGrad.createShader(r2));
    canvas.drawRect(
      r2,
      Paint()
        ..color = const Color(0x29F4F1EA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    canvas.drawRect(
      const Rect.fromLTWH(48, 112, 116, 2.5),
      Paint()..color = const Color(0xA6D4A359),
    );
  }

  void _paintNiebla(Canvas canvas) {
    final d1 = _wave(6) * 6.0;
    final d2 = _wave(7, 0.25) * -6.0;
    final d3 = _wave(5, 0.5) * 5.0;
    final d4 = _wave(8, 0.7) * -4.0;
    final goldAlpha = 0.76 + (_wave(11) * 0.5 + 0.5) * 0.24;

    void veil(double cx, double cy, double rx, double ry, Color center, Color mid) {
      canvas.save();
      canvas.translate(cx, cy);
      canvas.scale(rx, ry);
      canvas.drawCircle(
        Offset.zero,
        1,
        Paint()
          ..shader = RadialGradient(
            stops: const [0.0, 0.55, 1.0],
            colors: [center, mid, const Color(0x00F4F1EA)],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1)),
      );
      canvas.restore();
    }

    veil(106 + d2, 57, 86, 16, const Color(0x33F4F1EA), const Color(0x14F4F1EA));
    veil(106 + d4, 91, 72, 13, const Color(0x30D4A359), const Color(0x12D4A359));

    void bar(Rect rect, double opacity) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            stops: const [0.0, 0.5, 1.0],
            colors: [
              Color.fromRGBO(244, 241, 234, 0.06 * opacity),
              Color.fromRGBO(244, 241, 234, 0.78 * opacity),
              Color.fromRGBO(244, 241, 234, 0.06 * opacity),
            ],
          ).createShader(rect),
      );
    }

    bar(Rect.fromLTWH(42 + d1, 34, 128, 6), 0.46);
    bar(Rect.fromLTWH(20 + d2, 52, 172, 9), 0.78);

    // Signature gold laser horizon
    const laserRect = Rect.fromLTWH(34, 74, 144, 3);
    canvas.drawRect(
      laserRect.inflate(2),
      Paint()
        ..color = Color.fromRGBO(246, 220, 171, 0.35 * goldAlpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawRect(
      laserRect,
      Paint()
        ..shader = LinearGradient(
          stops: const [0.0, 0.5, 1.0],
          colors: [
            Color.fromRGBO(212, 163, 89, 0.1 * goldAlpha),
            Color.fromRGBO(212, 163, 89, goldAlpha),
            Color.fromRGBO(212, 163, 89, 0.1 * goldAlpha),
          ],
        ).createShader(laserRect),
    );

    bar(Rect.fromLTWH(28 + d3, 90, 156, 8), 0.62);
    bar(Rect.fromLTWH(54 + d4, 110, 104, 5), 0.34);
  }

  void _paintLluvia(Canvas canvas) {
    final spinCW = progress * _tau * 3;
    final spinCCW = -progress * _tau * 2;
    final breath = 1.0 + _wave(9) * 0.04;

    canvas.drawCircle(
      const Offset(90, 90),
      82 * breath,
      Paint()
        ..shader = const RadialGradient(
          stops: [0.0, 0.65, 1.0],
          colors: [Color(0x5758C2F5), Color(0x1A2589BD), Color(0x002589BD)],
        ).createShader(Rect.fromCircle(center: const Offset(90, 90), radius: 82)),
    );

    canvas.drawCircle(
      const Offset(90, 96),
      78,
      Paint()
        ..shader = const RadialGradient(
          stops: [0.72, 0.88, 1.0],
          colors: [Color(0x85080B0E), Color(0x38080B0E), Color(0x00080B0E)],
        ).createShader(Rect.fromCircle(center: const Offset(90, 96), radius: 78)),
    );

    canvas.drawCircle(const Offset(90, 90), 69, Paint()..color = const Color(0xFF0B1319));
    canvas.drawCircle(
      const Offset(90, 90),
      69,
      Paint()
        ..color = const Color(0x14F4F1EA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Outer blue ribbon (CW)
    canvas.save();
    canvas.translate(90, 90);
    canvas.rotate(spinCW);
    canvas.translate(-90, -90);
    final outerPath = Path()
      ..moveTo(90, 21)
      ..cubicTo(52, 21, 21, 52, 21, 90)
      ..cubicTo(21, 124, 47, 153, 81, 158)
      ..cubicTo(54, 143, 40, 116, 47, 85)
      ..cubicTo(53, 57, 78, 39, 107, 42)
      ..cubicTo(124, 44, 139, 53, 148, 66)
      ..cubicTo(137, 39, 116, 21, 90, 21)
      ..close();
    canvas.drawPath(
      outerPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.46, 1.0],
          colors: [Color(0xFF6DD0FF), Color(0xFF2589BD), Color(0xFF0E344A)],
        ).createShader(const Rect.fromLTWH(21, 21, 138, 138)),
    );
    final outerMid = Path()
      ..moveTo(36, 74)
      ..cubicTo(44, 45, 73, 28, 104, 33)
      ..cubicTo(121, 36, 135, 45, 144, 57)
      ..cubicTo(127, 46, 106, 43, 86, 49)
      ..cubicTo(61, 56, 44, 79, 46, 106)
      ..cubicTo(36, 96, 32, 85, 36, 74)
      ..close();
    canvas.drawPath(
      outerMid,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          stops: [0.0, 0.55, 1.0],
          colors: [Color(0xDB0D2636), Color(0xDB1E6B94), Color(0xDB58C2F5)],
        ).createShader(const Rect.fromLTWH(34, 30, 110, 76)),
    );
    canvas.restore();

    // Inner gold ribbon (CCW)
    canvas.save();
    canvas.translate(90, 90);
    canvas.rotate(spinCCW);
    canvas.translate(-90, -90);
    final goldOuter = Path()
      ..moveTo(90, 159)
      ..cubicTo(128, 159, 159, 128, 159, 90)
      ..cubicTo(159, 56, 133, 27, 99, 22)
      ..cubicTo(126, 37, 140, 64, 133, 95)
      ..cubicTo(127, 123, 102, 141, 73, 138)
      ..cubicTo(56, 136, 41, 127, 32, 114)
      ..cubicTo(43, 141, 64, 159, 90, 159)
      ..close();
    canvas.drawPath(
      goldOuter,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          stops: [0.0, 0.52, 1.0],
          colors: [Color(0xFFEBC585), Color(0xFFD4A359), Color(0xFF5D441F)],
        ).createShader(const Rect.fromLTWH(32, 22, 127, 137)),
    );
    final goldInner = Path()
      ..moveTo(144, 106)
      ..cubicTo(136, 135, 107, 152, 76, 147)
      ..cubicTo(59, 144, 45, 135, 36, 123)
      ..cubicTo(53, 134, 74, 137, 94, 131)
      ..cubicTo(119, 124, 136, 101, 134, 74)
      ..cubicTo(144, 84, 148, 95, 144, 106)
      ..close();
    canvas.drawPath(
      goldInner,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.7, 1.0],
          colors: [Color(0xD1D4A359), Color(0xD187632D), Color(0xD11A1714)],
        ).createShader(const Rect.fromLTWH(36, 74, 112, 74)),
    );
    canvas.restore();

    // Inner core + 3 drops
    canvas.drawCircle(const Offset(90, 90), 32, Paint()..color = const Color(0xFF10151A));
    canvas.drawCircle(
      const Offset(90, 90),
      32,
      Paint()
        ..color = const Color(0x24F4F1EA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    canvas.drawCircle(const Offset(90, 90), 27, Paint()..color = const Color(0xFF121110));

    _drawDrop(canvas, 81, 73 + _wave(22, 0.0) * 3.0, 6.0, const Color(0xFF2589BD));
    _drawDrop(canvas, 99, 73 + _wave(22, 0.25) * 3.0, 6.0, const Color(0xFF2589BD));
    _drawDrop(canvas, 90, 89 + _wave(22, 0.5) * 3.5, 6.8, const Color(0xFF58C2F5));
  }

  void _paintTormenta(Canvas canvas) {
    final breath = 1.0 + _wave(12) * 0.05;
    final cloudDrift = _wave(8) * 5.0;
    final boltGlow = 0.78 + (_wave(13) * 0.5 + 0.5) * 0.22;

    canvas.drawCircle(
      const Offset(100, 96),
      76 * breath,
      Paint()
        ..shader = const RadialGradient(
          stops: [0.0, 0.55, 1.0],
          colors: [Color(0x66D4A359), Color(0x292589BD), Color(0x00121110)],
        ).createShader(Rect.fromCircle(center: const Offset(100, 96), radius: 76)),
    );

    // Storm cloud bars
    canvas.drawRect(
      Rect.fromLTWH(52 + cloudDrift, 34, 96, 22),
      Paint()..color = const Color(0x7358C2F5),
    );
    final cloudRect = Rect.fromLTWH(28 + cloudDrift, 52, 144, 30);
    canvas.drawRect(
      cloudRect,
      Paint()
        ..shader = const LinearGradient(
          stops: [0.0, 0.52, 1.0],
          colors: [Color(0xFF58C2F5), Color(0xFF2589BD), Color(0xFF103044)],
        ).createShader(cloudRect),
    );
    canvas.drawRect(
      Rect.fromLTWH(42 + cloudDrift, 78, 116, 8),
      Paint()..color = const Color(0x8C121110),
    );

    // Gold lightning bolt
    final bolt = Path()
      ..moveTo(109, 68)
      ..lineTo(79, 112)
      ..lineTo(99, 112)
      ..lineTo(88, 154)
      ..lineTo(126, 102)
      ..lineTo(104, 102)
      ..close();
    canvas.drawPath(
      bolt,
      Paint()
        ..color = Color.fromRGBO(246, 214, 152, 0.55 * boltGlow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 11),
    );
    canvas.drawPath(
      bolt,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [0.0, 0.48, 1.0],
          colors: [Color(0xFFFFF5DE), Color(0xFFE6BE78), Color(0xFFD4A359)],
        ).createShader(const Rect.fromLTWH(79, 68, 47, 86)),
    );

    // Side rain drops
    _drawDrop(canvas, 56, 102 + _wave(22, 0.1) * 3.0, 5.0, const Color(0xFF58C2F5));
    _drawDrop(canvas, 144, 102 + _wave(22, 0.45) * 3.0, 5.0, const Color(0xFF58C2F5));
  }

  void _paintNieve(Canvas canvas) {
    final spinCW = progress * _tau * 2;
    final spinCCW = -progress * _tau;
    final breath = 1.0 + _wave(10) * 0.04;

    canvas.drawCircle(
      const Offset(90, 90),
      78 * breath,
      Paint()
        ..shader = const RadialGradient(
          stops: [0.0, 0.6, 1.0],
          colors: [Color(0x57F4F1EA), Color(0x1F58C2F5), Color(0x00121110)],
        ).createShader(Rect.fromCircle(center: const Offset(90, 90), radius: 78)),
    );

    canvas.save();
    canvas.translate(90, 90);
    canvas.rotate(spinCCW);
    _drawDashedCircle(
      canvas,
      Offset.zero,
      64,
      Paint()
        ..color = const Color(0x38F4F1EA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
      2,
      8,
    );
    canvas.restore();

    canvas.save();
    canvas.translate(90, 90);
    canvas.rotate(spinCW);
    canvas.translate(-90, -90);

    final mainPaint = Paint()
      ..color = const Color(0xFFF4F1EA)
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.square;
    canvas.drawLine(const Offset(90, 24), const Offset(90, 156), mainPaint);
    canvas.drawLine(const Offset(32.8, 57), const Offset(147.2, 123), mainPaint);
    canvas.drawLine(const Offset(147.2, 57), const Offset(32.8, 123), mainPaint);

    final branchPaint = Paint()
      ..color = const Color(0xFF58C2F5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.square;
    final branches = [
      [const Offset(79, 38), const Offset(90, 49), const Offset(101, 38)],
      [const Offset(79, 142), const Offset(90, 131), const Offset(101, 142)],
      [const Offset(42, 74), const Offset(56, 70), const Offset(52, 56)],
      [const Offset(138, 106), const Offset(124, 110), const Offset(128, 124)],
      [const Offset(128, 56), const Offset(124, 70), const Offset(138, 74)],
      [const Offset(52, 124), const Offset(56, 110), const Offset(42, 106)],
    ];
    for (final pts in branches) {
      final p = Path()
        ..moveTo(pts[0].dx, pts[0].dy)
        ..lineTo(pts[1].dx, pts[1].dy)
        ..lineTo(pts[2].dx, pts[2].dy);
      canvas.drawPath(p, branchPaint);
    }
    canvas.restore();

    // Hexagonal gold-rimmed core
    final hex = Path()
      ..moveTo(90, 74)
      ..lineTo(104, 82)
      ..lineTo(104, 98)
      ..lineTo(90, 106)
      ..lineTo(76, 98)
      ..lineTo(76, 82)
      ..close();
    canvas.drawPath(hex, Paint()..color = const Color(0xFF121110));
    canvas.drawPath(
      hex,
      Paint()
        ..color = const Color(0xFFD4A359)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
  }

  void _paintViento(Canvas canvas) {
    final shift1 = _wave(15) * 7.0;
    final shift2 = _wave(13, 0.28) * 9.0;
    final shift3 = _wave(14, 0.56) * 6.0;

    final arc1 = Path()
      ..moveTo(22 + shift1, 52)
      ..lineTo(136 + shift1, 52)
      ..cubicTo(152 + shift1, 52, 162 + shift1, 42, 162 + shift1, 30)
      ..cubicTo(162 + shift1, 19, 152 + shift1, 12, 142 + shift1, 14)
      ..cubicTo(133 + shift1, 16, 128 + shift1, 24, 131 + shift1, 32);
    canvas.drawPath(
      arc1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(
          stops: [0.0, 0.65, 1.0],
          colors: [Color(0x4058C2F5), Color(0xFF58C2F5), Color(0xFFF4F1EA)],
        ).createShader(const Rect.fromLTWH(18, 12, 180, 44)),
    );

    final arc2 = Path()
      ..moveTo(16 + shift2, 78)
      ..lineTo(172 + shift2, 78)
      ..cubicTo(188 + shift2, 78, 198 + shift2, 68, 198 + shift2, 56)
      ..cubicTo(198 + shift2, 46, 190 + shift2, 40, 181 + shift2, 42);
    canvas.drawPath(
      arc2,
      Paint()
        ..color = const Color(0xFFF4F1EA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.round,
    );

    final arc3 = Path()
      ..moveTo(36 + shift3, 104)
      ..lineTo(146 + shift3, 104)
      ..cubicTo(162 + shift3, 104, 172 + shift3, 114, 172 + shift3, 126)
      ..cubicTo(172 + shift3, 136, 162 + shift3, 142, 152 + shift3, 139)
      ..cubicTo(144 + shift3, 137, 140 + shift3, 130, 142 + shift3, 123);
    canvas.drawPath(
      arc3,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..shader = const LinearGradient(
          stops: [0.0, 0.65, 1.0],
          colors: [Color(0x33D4A359), Color(0xFFD4A359), Color(0xFFF6DCAB)],
        ).createShader(const Rect.fromLTWH(18, 100, 180, 44)),
    );
  }

  void _paintNoche(Canvas canvas) {
    final spinOuter = progress * _tau;
    final spinInner = -progress * _tau * 2;
    final floatY = _wave(9) * 2.8;
    final twinkle1 = 0.55 + (_wave(16) * 0.5 + 0.5) * 0.45;
    final twinkle2 = 0.45 + (_wave(12, 0.35) * 0.5 + 0.5) * 0.55;
    final twinkle3 = 0.48 + (_wave(14, 0.65) * 0.5 + 0.5) * 0.52;

    canvas.drawCircle(
      const Offset(92, 82),
      70,
      Paint()
        ..shader = const RadialGradient(
          stops: [0.0, 0.65, 1.0],
          colors: [Color(0x3858C2F5), Color(0x0F2589BD), Color(0x002589BD)],
        ).createShader(Rect.fromCircle(center: const Offset(92, 82), radius: 70)),
    );

    canvas.save();
    canvas.translate(92, 82);
    canvas.rotate(spinOuter);
    _drawDashedCircle(
      canvas,
      Offset.zero,
      58,
      Paint()
        ..color = const Color(0x57D4A359)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
      3,
      6,
    );
    canvas.restore();

    canvas.save();
    canvas.translate(92, 82);
    canvas.rotate(spinInner);
    _drawDashedCircle(
      canvas,
      Offset.zero,
      44,
      Paint()
        ..color = const Color(0x3858C2F5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
      14,
      8,
    );
    canvas.restore();

    // Crescent moon
    canvas.save();
    canvas.translate(0, floatY);
    final moon = Path()
      ..moveTo(101, 40)
      ..arcToPoint(
        const Offset(134, 106),
        radius: const Radius.circular(39),
        largeArc: true,
        clockwise: false,
      )
      ..arcToPoint(
        const Offset(101, 40),
        radius: const Radius.circular(31),
        largeArc: true,
        clockwise: true,
      )
      ..close();
    canvas.drawPath(
      moon,
      Paint()
        ..color = const Color(0x70F4F1EA)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.drawPath(
      moon,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.65, 1.0],
          colors: [Color(0xFFFFFFFF), Color(0xFFF4F1EA), Color(0xFFC8C1B4)],
        ).createShader(const Rect.fromLTWH(56, 36, 82, 84)),
    );
    canvas.restore();

    // 4-point star + companion stars
    final star = Path()
      ..moveTo(132, 36)
      ..lineTo(134.4, 43.6)
      ..lineTo(142, 46)
      ..lineTo(134.4, 48.4)
      ..lineTo(132, 56)
      ..lineTo(129.6, 48.4)
      ..lineTo(122, 46)
      ..lineTo(129.6, 43.6)
      ..close();
    canvas.drawPath(
      star,
      Paint()..color = const Color(0xFFD4A359).withValues(alpha: twinkle1),
    );
    canvas.drawCircle(
      const Offset(46, 52),
      2.8,
      Paint()..color = const Color(0xFF58C2F5).withValues(alpha: twinkle2),
    );
    canvas.drawCircle(
      const Offset(140, 116),
      2.2,
      Paint()..color = const Color(0xFFF4F1EA).withValues(alpha: 0.78 * twinkle3),
    );
    canvas.drawCircle(
      const Offset(56, 122),
      1.6,
      Paint()..color = const Color(0xFFD4A359).withValues(alpha: 0.75 * twinkle2),
    );
  }

  void _drawDrop(Canvas canvas, double cx, double topY, double r, Color color) {
    final cy = topY + r * 2.0;
    final path = Path()
      ..moveTo(cx, topY)
      ..cubicTo(cx, topY, cx - r, cy - r * 0.58, cx - r, cy)
      ..arcToPoint(
        Offset(cx + r, cy),
        radius: Radius.circular(r),
        clockwise: false,
      )
      ..cubicTo(cx + r, cy - r * 0.58, cx, topY, cx, topY)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawDashedCircle(
    Canvas canvas,
    Offset center,
    double radius,
    Paint paint,
    double dash,
    double gap,
  ) {
    final circumference = 2.0 * math.pi * radius;
    final step = dash + gap;
    final count = math.max(1, (circumference / step).floor());
    final dashAngle = (dash / circumference) * 2.0 * math.pi;
    final stepAngle = (2.0 * math.pi) / count;
    final rect = Rect.fromCircle(center: center, radius: radius);

    for (var i = 0; i < count; i++) {
      canvas.drawArc(rect, i * stepAngle, dashAngle, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StageEmblemPainter oldDelegate) {
    return oldDelegate.stageId != stageId || oldDelegate.progress != progress;
  }
}
