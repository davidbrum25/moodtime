/// Full-container atmospheric canvas with all 10 stage gradients, procedural
/// ambient vector/particle animations, parallax shift, and paper-grain overlay.
///
/// Mirrors `renderStageAtmosphere` in `js/stages.js` and stage layers in `styles.css`.
library;

import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../models/stage.dart';
import '../theme/arena_theme.dart';

class AtmosphericScene extends StatefulWidget {
  const AtmosphericScene({
    super.key,
    required this.stageId,
    this.parallaxX = 0,
    this.parallaxY = 0,
    this.motionPaused = false,
    this.showGrain = true,
  });

  final StageId stageId;
  final double parallaxX;
  final double parallaxY;
  final bool motionPaused;
  final bool showGrain;

  @override
  State<AtmosphericScene> createState() => _AtmosphericSceneState();
}

class _AtmosphericSceneState extends State<AtmosphericScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
      value: 0.18,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _syncPlayback();
  }

  @override
  void didUpdateWidget(covariant AtmosphericScene oldWidget) {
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
    final isPaused = widget.motionPaused || _disableAnimations;
    final px = isPaused ? 0.0 : widget.parallaxX.clamp(-1.0, 1.0);
    final py = isPaused ? 0.0 : widget.parallaxY.clamp(-1.0, 1.0);

    return ExcludeSemantics(
      child: RepaintBoundary(
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Base perceptual gradient matching styles.css
              AnimatedContainer(
                duration: isPaused
                    ? Duration.zero
                    : const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  gradient: ArenaTheme.stageGradient(widget.stageId),
                ),
              ),
              // Stage radial bloom
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: ArenaTheme.stageRadialGlow(widget.stageId),
                ),
              ),
              // Procedural vector & particle layer with opposite-plane parallax
              Transform.translate(
                offset: Offset(-px * 8.0, -py * 6.0),
                child: Transform.scale(
                  scale: 1.05,
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) {
                      return CustomPaint(
                        painter: _AtmosphericCanvasPainter(
                          stageId: widget.stageId,
                          progress: _controller.value,
                        ),
                      );
                    },
                  ),
                ),
              ),
              // Tactile paper tooth grain & soft diagonal sheen (cross-platform safe)
              if (widget.showGrain) ...[
                const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        stops: [0.0, 0.42, 1.0],
                        colors: [
                          Color(0x14F4F1EA),
                          Color(0x00000000),
                          Color(0x24000000),
                        ],
                      ),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: Opacity(
                    opacity: widget.stageId == StageId.despejado ? 0.10 : 0.12,
                    child: Image.asset(
                      'assets/textures/paper-tooth.png',
                      repeat: ImageRepeat.repeat,
                      fit: BoxFit.none,
                      alignment: Alignment.topLeft,
                      filterQuality: FilterQuality.low,
                      errorBuilder: (context, error, stackTrace) =>
                          const SizedBox.shrink(),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AtmosphericCanvasPainter extends CustomPainter {
  const _AtmosphericCanvasPainter({
    required this.stageId,
    required this.progress,
  });

  final StageId stageId;
  final double progress;

  static const double _vbW = 420.0;
  static const double _vbH = 720.0;
  static const double _tau = math.pi * 2.0;

  double _wave(double cycles, [double phase = 0.0]) =>
      math.sin((progress * cycles + phase) * _tau);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // Slice-fit (preserveAspectRatio="xMidYMid slice")
    final scale = math.max(size.width / _vbW, size.height / _vbH);
    final dx = (size.width - _vbW * scale) / 2.0;
    final dy = (size.height - _vbH * scale) / 2.0;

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
    final pulse = 1.0 + _wave(7) * 0.06;
    final sway1 = _wave(5) * 14.0;
    final sway2 = _wave(4, 0.3) * -12.0;
    final sway3 = _wave(6, 0.6) * 10.0;
    final driftA = _wave(4) * 18.0;
    final driftB = _wave(3, 0.35) * -22.0;
    final driftC = _wave(5, 0.7) * 15.0;

    // Horizon dawn bloom
    canvas.save();
    canvas.translate(210, 620);
    canvas.scale(pulse, pulse);
    canvas.translate(-210, -620);
    const bloomRect = Rect.fromLTWH(0, 160, 420, 560);
    canvas.drawRect(
      bloomRect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.0, 0.65),
          radius: 0.92,
          stops: [0.0, 0.48, 1.0],
          colors: [Color(0x75D4A359), Color(0x388A6B3E), Color(0x00161411)],
        ).createShader(bloomRect),
    );
    canvas.restore();

    // Angled dawn sunbeams
    final shaftShader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      stops: [0.0, 0.42, 1.0],
      colors: [Color(0x00E7BE7D), Color(0x29E7BE7D), Color(0x00D4A359)],
    ).createShader(const Rect.fromLTWH(-40, -20, 500, 760));

    void shaft(List<Offset> pts, double alpha) {
      final path = Path()..addPolygon(pts, true);
      canvas.drawPath(
        path,
        Paint()
          ..shader = shaftShader
          ..color = Color.fromRGBO(255, 255, 255, alpha),
      );
    }

    shaft([
      Offset(160 + sway1 * 0.4, -20),
      Offset(260 + sway1 * 0.4, -20),
      Offset(350 + sway1, 740),
      Offset(80 + sway1, 740),
    ], 1.0);
    shaft([
      Offset(60 + sway2 * 0.4, -20),
      Offset(140 + sway2 * 0.4, -20),
      Offset(210 + sway2, 740),
      Offset(-30 + sway2, 740),
    ], 0.65);
    shaft([
      Offset(280 + sway3 * 0.4, -20),
      Offset(360 + sway3 * 0.4, -20),
      Offset(450 + sway3, 740),
      Offset(240 + sway3, 740),
    ], 0.55);

    _drawHorizontalRibbon(canvas, Rect.fromLTWH(-60 + driftA, 218, 540, 24), const Color(0x29F4F1EA));
    _drawHorizontalRibbon(canvas, Rect.fromLTWH(-80 + driftB, 266, 580, 14), const Color(0x1EF4F1EA));
    _drawHorizontalRibbon(canvas, Rect.fromLTWH(-50 + driftC, 510, 520, 32), const Color(0x14F4F1EA));

    canvas.drawLine(
      const Offset(0, 232),
      const Offset(420, 232),
      Paint()
        ..color = const Color(0x38D4A359)
        ..strokeWidth = 1.0,
    );
  }

  void _paintDespejado(Canvas canvas) {
    final sweepShift = ((progress * 5.0) % 1.0) * 580.0 - 200.0;
    final spin1 = progress * _tau;
    final spin2 = -progress * _tau;

    const bloomRect = Rect.fromLTWH(0, 0, 420, 720);
    canvas.drawRect(
      bloomRect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.0, -0.44),
          radius: 0.90,
          stops: [0.0, 0.52, 1.0],
          colors: [Color(0x70FFFDF8), Color(0x24F4F1EA), Color(0x00D4A359)],
        ).createShader(bloomRect),
    );

    // Solar dial concentric rings centered around emblem area
    canvas.save();
    canvas.translate(210, 204);
    canvas.rotate(spin1);
    _drawDashedCircle(
      canvas,
      Offset.zero,
      138,
      Paint()
        ..color = const Color(0x1C121110)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
      4,
      10,
    );
    canvas.restore();

    canvas.drawCircle(
      const Offset(210, 204),
      224,
      Paint()
        ..color = const Color(0x17121110)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    canvas.save();
    canvas.translate(210, 204);
    canvas.rotate(spin2);
    _drawDashedCircle(
      canvas,
      Offset.zero,
      326,
      Paint()
        ..color = const Color(0x12121110)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
      2,
      12,
    );
    canvas.restore();

    // Diagonal light sweep
    final sweepPath = Path()
      ..addPolygon([
        Offset(-80 + sweepShift, 0),
        Offset(130 + sweepShift, 0),
        Offset(380 + sweepShift, 720),
        Offset(170 + sweepShift, 720),
      ], true);
    canvas.drawPath(
      sweepPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.5, 1.0],
          colors: [Color(0x00FFFFFF), Color(0x40FFFFFF), Color(0x00FFFFFF)],
        ).createShader(sweepPath.getBounds()),
    );
  }

  void _paintParcial(Canvas canvas) {
    final driftA = _wave(4) * 20.0;
    final driftB = _wave(3, 0.35) * -24.0;
    final driftC = _wave(5, 0.65) * 16.0;

    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 420, 720),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.4, -0.56),
          radius: 0.85,
          stops: [0.0, 0.55, 1.0],
          colors: [Color(0x57E7BE7D), Color(0x1AD4A359), Color(0x001B5C7F)],
        ).createShader(const Rect.fromLTWH(0, 0, 420, 720)),
    );

    _drawHorizontalRibbon(
      canvas,
      Rect.fromLTWH(-70 + driftA, 138, 560, 22),
      const Color(0x3858C2F5),
      endColor: const Color(0x00F4F1EA),
    );
    _drawHorizontalRibbon(
      canvas,
      Rect.fromLTWH(-90 + driftB, 256, 600, 32),
      const Color(0x2E58C2F5),
      endColor: const Color(0x00F4F1EA),
    );
    _drawHorizontalRibbon(
      canvas,
      Rect.fromLTWH(-60 + driftC, 484, 540, 18),
      const Color(0x1F58C2F5),
      endColor: const Color(0x00F4F1EA),
    );
  }

  void _paintCubierto(Canvas canvas) {
    final driftA = _wave(4) * 18.0;
    final driftB = _wave(3, 0.4) * -22.0;
    final driftC = _wave(5, 0.7) * 16.0;

    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 420, 720),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.0, -0.64),
          radius: 0.92,
          stops: [0.0, 0.65, 1.0],
          colors: [Color(0x1FF4F1EA), Color(0x0F24201B), Color(0x00121110)],
        ).createShader(const Rect.fromLTWH(0, 0, 420, 720)),
    );

    _drawHorizontalRibbon(canvas, Rect.fromLTWH(-90 + driftA, 42, 600, 84), const Color(0x24F4F1EA));
    _drawHorizontalRibbon(canvas, Rect.fromLTWH(-80 + driftB, 168, 580, 68), const Color(0x1DF4F1EA));
    _drawHorizontalRibbon(canvas, Rect.fromLTWH(-70 + driftC, 340, 560, 54), const Color(0x12F4F1EA));

    canvas.drawLine(
      const Offset(0, 250),
      const Offset(420, 250),
      Paint()
        ..color = const Color(0x14F4F1EA)
        ..strokeWidth = 1.0,
    );
  }

  void _paintNiebla(Canvas canvas) {
    final driftA = _wave(4) * 20.0;
    final driftB = _wave(3, 0.3) * -24.0;
    final driftC = _wave(5, 0.6) * 18.0;
    final shimmer = 0.70 + (_wave(9) * 0.5 + 0.5) * 0.30;

    _drawHorizontalRibbon(canvas, Rect.fromLTWH(-80 + driftA, 96, 580, 58), const Color(0x2EF4F1EA));
    _drawHorizontalRibbon(canvas, Rect.fromLTWH(-90 + driftB, 218, 600, 44), const Color(0x28F4F1EA));

    // Gold laser horizon line
    const laserRect = Rect.fromLTWH(0, 294, 420, 1.8);
    canvas.drawRect(
      laserRect,
      Paint()
        ..shader = LinearGradient(
          stops: const [0.0, 0.5, 1.0],
          colors: [
            const Color(0x00D4A359),
            const Color(0xFFD4A359).withValues(alpha: 0.52 * shimmer),
            const Color(0x00D4A359),
          ],
        ).createShader(laserRect),
    );

    _drawHorizontalRibbon(canvas, Rect.fromLTWH(-70 + driftC, 420, 560, 64), const Color(0x21F4F1EA));
    _drawHorizontalRibbon(canvas, Rect.fromLTWH(-90 + driftA * 0.8, 568, 600, 48), const Color(0x1AF4F1EA));
  }

  void _paintLluvia(Canvas canvas) {
    final ringPulse = 1.0 + _wave(10) * 0.03;

    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 420, 720),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.0, -0.44),
          radius: 0.90,
          stops: [0.0, 0.55, 1.0],
          colors: [Color(0x5758C2F5), Color(0x242589BD), Color(0x00121110)],
        ).createShader(const Rect.fromLTWH(0, 0, 420, 720)),
    );

    // Pressure rings
    canvas.drawCircle(
      const Offset(210, 206),
      110 * ringPulse,
      Paint()
        ..color = const Color(0x3D58C2F5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    _drawDashedCircle(
      canvas,
      const Offset(210, 206),
      185 * (1.0 - _wave(8) * 0.02),
      Paint()
        ..color = const Color(0x2958C2F5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
      6,
      10,
    );
    canvas.drawCircle(
      const Offset(210, 206),
      275,
      Paint()
        ..color = const Color(0x1A58C2F5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Seamless falling diagonal rain streaks (near & far planes)
    final nearT = (progress * 32.0) % 1.0;
    final farT = (progress * 20.0) % 1.0;
    _drawRainPlane(canvas, nearT, 18, 1.45, const Color(0x6B58C2F5), 145, 22);
    _drawRainPlane(canvas, farT, 16, 1.0, const Color(0x2EF4F1EA), 110, 16);
  }

  void _paintTormenta(Canvas canvas) {
    final auraPulse = 1.0 + _wave(11) * 0.08;
    // Subtle periodic lightning swell (WCAG 2.3.1 safe, no harsh strobe)
    final flashCycle = (progress * 10.0) % 1.0;
    final flashAlpha = flashCycle > 0.90 && flashCycle < 0.95
        ? math.sin((flashCycle - 0.90) / 0.05 * math.pi) * 0.12
        : 0.0;

    canvas.save();
    canvas.translate(210, 206);
    canvas.scale(auraPulse, auraPulse);
    canvas.translate(-210, -206);
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 420, 720),
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0.0, -0.44),
          radius: 0.85,
          stops: const [0.0, 0.45, 1.0],
          colors: [
            const Color(0xFFD4A359).withValues(alpha: 0.34 + flashAlpha),
            const Color(0x2E2589BD),
            const Color(0x00121110),
          ],
        ).createShader(const Rect.fromLTWH(0, 0, 420, 720)),
    );
    canvas.restore();

    if (flashAlpha > 0) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 420, 720),
        Paint()..color = const Color(0xFFFFF5DE).withValues(alpha: flashAlpha * 0.45),
      );
    }

    canvas.drawCircle(
      const Offset(210, 206),
      120 * (1.0 + _wave(10) * 0.03),
      Paint()
        ..color = const Color(0x38D4A359)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    _drawDashedCircle(
      canvas,
      const Offset(210, 206),
      215,
      Paint()
        ..color = const Color(0x24D4A359)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
      4,
      12,
    );

    final nearT = (progress * 38.0) % 1.0;
    final farT = (progress * 24.0) % 1.0;
    _drawRainPlane(canvas, nearT, 20, 1.6, const Color(0x8058C2F5), 165, 32);
    _drawRainPlane(canvas, farT, 14, 1.1, const Color(0x45D4A359), 120, 24);
  }

  void _paintNieve(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 420, 720),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.0, -0.48),
          radius: 0.90,
          stops: [0.0, 0.55, 1.0],
          colors: [Color(0x38F4F1EA), Color(0x1A58C2F5), Color(0x00121110)],
        ).createShader(const Rect.fromLTWH(0, 0, 420, 720)),
    );

    // Deterministic drifting snow crystals
    const nearSeeds = [
      (52.0, 40.0, 2.6, 0.65),
      (146.0, 120.0, 2.1, 0.52),
      (268.0, 60.0, 2.8, 0.70),
      (364.0, 148.0, 2.2, 0.55),
      (88.0, 290.0, 2.5, 0.62),
      (320.0, 340.0, 2.7, 0.68),
      (174.0, 450.0, 2.2, 0.48),
      (62.0, 560.0, 2.4, 0.52),
      (294.0, 590.0, 2.6, 0.58),
      (215.0, 210.0, 2.0, 0.54),
      (395.0, 480.0, 2.3, 0.50),
      (24.0, 410.0, 2.5, 0.60),
    ];

    const farSeeds = [
      (96.0, 84.0, 1.6, 0.48),
      (222.0, 176.0, 1.5, 0.42),
      (342.0, 236.0, 1.8, 0.50),
      (44.0, 410.0, 1.6, 0.44),
      (242.0, 510.0, 1.7, 0.46),
      (372.0, 470.0, 1.5, 0.40),
      (140.0, 640.0, 1.6, 0.42),
      (310.0, 120.0, 1.4, 0.40),
    ];

    final nearYShift = progress * 6.0 * (_vbH + 60);
    for (var i = 0; i < nearSeeds.length; i++) {
      final (bx, by, r, op) = nearSeeds[i];
      final y = (by + nearYShift + i * 37.0) % (_vbH + 40) - 20;
      final x = bx + math.sin((progress * 6.0 + i * 0.21) * _tau) * 14.0;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = const Color(0xFFF4F1EA).withValues(alpha: op),
      );
    }

    final farYShift = progress * 4.0 * (_vbH + 60);
    for (var i = 0; i < farSeeds.length; i++) {
      final (bx, by, r, op) = farSeeds[i];
      final y = (by + farYShift + i * 43.0) % (_vbH + 40) - 20;
      final x = bx + math.cos((progress * 4.0 + i * 0.27) * _tau) * 10.0;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = const Color(0xFF58C2F5).withValues(alpha: op),
      );
    }
  }

  void _paintViento(Canvas canvas) {
    const lines = [
      (112.0, 104.0, 1.5, 22.0, 0.0),
      (214.0, 202.0, 2.0, 18.0, 0.23),
      (316.0, 306.0, 1.2, 25.0, 0.48),
      (454.0, 442.0, 1.6, 20.0, 0.71),
      (578.0, 568.0, 1.2, 16.0, 0.12),
    ];

    for (final (y1, y2, w, cycles, phase) in lines) {
      final t = (progress * cycles + phase) % 1.0;
      final startX = -260.0 + t * 720.0;
      final endX = startX + 280.0;
      final fade = math.sin(t * math.pi).clamp(0.0, 1.0);
      final paint = Paint()
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          stops: const [0.0, 0.45, 0.78, 1.0],
          colors: [
            const Color(0x0058C2F5),
            const Color(0xFF58C2F5).withValues(alpha: 0.36 * fade),
            const Color(0xFFD4A359).withValues(alpha: 0.30 * fade),
            const Color(0x00F4F1EA),
          ],
        ).createShader(Rect.fromLTRB(startX, y2 - 10, endX, y1 + 10));
      canvas.drawLine(Offset(startX, y1), Offset(endX, y2), paint);
    }
  }

  void _paintNoche(Canvas canvas) {
    final spin1 = progress * _tau;
    final spin2 = -progress * _tau;

    canvas.drawRect(
      const Rect.fromLTWH(0, 0, 420, 720),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.04, -0.56),
          radius: 0.88,
          stops: [0.0, 0.55, 1.0],
          colors: [Color(0x472589BD), Color(0x24193446), Color(0x00121110)],
        ).createShader(const Rect.fromLTWH(0, 0, 420, 720)),
    );

    // Celestial grid
    canvas.save();
    canvas.translate(210, 204);
    canvas.rotate(spin1);
    _drawDashedCircle(
      canvas,
      Offset.zero,
      158,
      Paint()
        ..color = const Color(0x14F4F1EA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
      2,
      9,
    );
    canvas.restore();

    canvas.save();
    canvas.translate(210, 204);
    canvas.rotate(spin2);
    canvas.drawCircle(
      Offset.zero,
      268,
      Paint()
        ..color = const Color(0x14F4F1EA)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
    canvas.restore();

    canvas.drawLine(
      const Offset(210, 0),
      const Offset(210, 720),
      Paint()
        ..color = const Color(0x0DF4F1EA)
        ..strokeWidth = 1.0,
    );

    // Twinkling starfield
    const stars = [
      (56.0, 112.0, 1.6, Color(0xFFF4F1EA), 13.0, 0.0),
      (352.0, 134.0, 1.8, Color(0xFFD4A359), 11.0, 0.25),
      (92.0, 296.0, 1.4, Color(0xFF58C2F5), 14.0, 0.5),
      (372.0, 312.0, 1.5, Color(0xFFF4F1EA), 12.0, 0.72),
      (44.0, 462.0, 1.4, Color(0xFFD4A359), 15.0, 0.14),
      (348.0, 498.0, 1.7, Color(0xFF58C2F5), 10.0, 0.42),
      (128.0, 614.0, 1.3, Color(0xFFF4F1EA), 13.0, 0.66),
      (304.0, 642.0, 1.5, Color(0xFFF4F1EA), 11.0, 0.88),
    ];

    for (final (sx, sy, r, color, cycles, phase) in stars) {
      final twinkle = 0.40 + (_wave(cycles, phase) * 0.5 + 0.5) * 0.60;
      canvas.drawCircle(
        Offset(sx, sy),
        r * (0.85 + twinkle * 0.25),
        Paint()..color = color.withValues(alpha: twinkle),
      );
    }
  }

  void _drawHorizontalRibbon(
    Canvas canvas,
    Rect rect,
    Color midColor, {
    Color? endColor,
  }) {
    final edge = endColor ?? midColor.withValues(alpha: 0.0);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          stops: const [0.0, 0.5, 1.0],
          colors: [edge, midColor, edge],
        ).createShader(rect),
    );
  }

  void _drawRainPlane(
    Canvas canvas,
    double t,
    int count,
    double strokeWidth,
    Color color,
    double lenY,
    double dx,
  ) {
    final paint = Paint()
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    final wrapH = _vbH + lenY + 80;
    for (var i = 0; i < count; i++) {
      final seedX = ((i * 89.0 + 31.0) % (_vbW + 80)) - 40;
      final seedY = (i * 137.0) % wrapH;
      final y1 = (seedY + t * wrapH) % wrapH - lenY;
      final y2 = y1 + lenY;
      final x1 = seedX;
      final x2 = seedX - dx;
      paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const [0.0, 0.55, 1.0],
        colors: [
          color.withValues(alpha: 0.0),
          color,
          const Color(0x00F4F1EA),
        ],
      ).createShader(Rect.fromLTRB(math.min(x1, x2), y1, math.max(x1, x2) + 1, y2));
      canvas.drawLine(Offset(x1, y1), Offset(x2, y2), paint);
    }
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
  bool shouldRepaint(covariant _AtmosphericCanvasPainter oldDelegate) {
    return oldDelegate.stageId != stageId || oldDelegate.progress != progress;
  }
}
