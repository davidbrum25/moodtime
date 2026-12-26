/// Live Sky Camera & Editorial Story Poster Studio for Moodtime.
///
/// Supports real hardware camera viewfinder (front/back switch, flash cycle,
/// tap-to-focus), Gallery import (web/native safe via bytes), Pure Editorial
/// Card mode (`AtmosphericScene` + `StageEmblem`), and a dramatic procedural
/// sky canvas fallback when camera access is unavailable or in demo mode.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../engine/stage_engine.dart';
import '../engine/weather_normalizer.dart';
import '../models/stage.dart';
import '../services/poster_export_service.dart';
import '../services/weather_controller.dart';
import '../theme/arena_theme.dart';
import '../widgets/atmospheric_scene.dart';
import '../widgets/moodtime_isotype.dart';
import '../widgets/stage_emblem.dart';

enum _OverlayStyle { editorial, telemetry, minimal }

enum _PosterRatio {
  story(label: '9:16', ratio: 9 / 16, exportSize: PosterExportService.storySize),
  feed(label: '4:5', ratio: 4 / 5, exportSize: PosterExportService.feedSize),
  square(label: '1:1', ratio: 1, exportSize: PosterExportService.squareSize);

  const _PosterRatio({
    required this.label,
    required this.ratio,
    required this.exportSize,
  });

  final String label;
  final double ratio;
  final Size exportSize;
}

class SkyCameraScreen extends StatefulWidget {
  const SkyCameraScreen({
    super.key,
    required this.controller,
    this.demoMode = false,
    this.startAsPosterCard = false,
  });

  final WeatherController controller;
  final bool demoMode;
  final bool startAsPosterCard;

  @override
  State<SkyCameraScreen> createState() => _SkyCameraScreenState();
}

class _SkyCameraScreenState extends State<SkyCameraScreen>
    with WidgetsBindingObserver {
  final GlobalKey _captureKey = GlobalKey();
  final ImagePicker _picker = ImagePicker();

  List<CameraDescription> _cameras = const [];
  CameraController? _cameraController;
  int _cameraIndex = 0;
  FlashMode _flashMode = FlashMode.off;
  bool _cameraInitializing = false;
  bool _cameraUnavailable = false;
  bool _permissionDenied = false;

  late bool _useEditorialCard;
  _OverlayStyle _overlayStyle = _OverlayStyle.editorial;
  _PosterRatio _ratio = _PosterRatio.story;

  Uint8List? _pickedImageBytes;
  Uint8List? _capturedPngBytes;
  bool _isCapturing = false;
  bool _isSaving = false;
  bool _isSharing = false;

  Offset? _focusPointNormalized;
  Timer? _focusHideTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _useEditorialCard = widget.startAsPosterCard;
    if (!widget.demoMode && !kIsWeb && !_useEditorialCard) {
      unawaited(_initCameras());
    } else if (widget.demoMode || kIsWeb) {
      _cameraUnavailable = true;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_disposeCamera());
    } else if (state == AppLifecycleState.resumed &&
        !_useEditorialCard &&
        _pickedImageBytes == null &&
        _capturedPngBytes == null &&
        !widget.demoMode &&
        !kIsWeb) {
      unawaited(_startCameraAt(_cameraIndex));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focusHideTimer?.cancel();
    unawaited(_disposeCamera());
    super.dispose();
  }

  Future<void> _disposeCamera() async {
    final existing = _cameraController;
    _cameraController = null;
    if (existing != null) {
      try {
        await existing.dispose();
      } catch (_) {}
    }
  }

  Future<void> _initCameras() async {
    if (_cameraInitializing || widget.demoMode || kIsWeb) return;
    setState(() {
      _cameraInitializing = true;
      _cameraUnavailable = false;
      _permissionDenied = false;
    });
    try {
      final list = await availableCameras();
      if (!mounted) return;
      if (list.isEmpty) {
        setState(() {
          _cameras = const [];
          _cameraInitializing = false;
          _cameraUnavailable = true;
        });
        return;
      }
      _cameras = list;
      final backIdx = list.indexWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
      );
      _cameraIndex = backIdx >= 0 ? backIdx : 0;
      await _startCameraAt(_cameraIndex);
    } on CameraException catch (e) {
      if (!mounted) return;
      final denied = e.code.toLowerCase().contains('denied') ||
          e.code.toLowerCase().contains('permission');
      setState(() {
        _cameraInitializing = false;
        _permissionDenied = denied;
        _cameraUnavailable = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cameraInitializing = false;
        _cameraUnavailable = true;
      });
    }
  }

  Future<void> _startCameraAt(int index) async {
    if (_cameras.isEmpty || index < 0 || index >= _cameras.length) return;
    await _disposeCamera();
    final desc = _cameras[index];
    final controller = CameraController(
      desc,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    try {
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      try {
        await controller.setFlashMode(_flashMode);
      } catch (_) {
        // Some front/virtual lenses don't expose flash control.
      }
      setState(() {
        _cameraController = controller;
        _cameraInitializing = false;
        _cameraUnavailable = false;
        _permissionDenied = false;
      });
    } on CameraException catch (e) {
      await controller.dispose();
      if (!mounted) return;
      final denied = e.code.toLowerCase().contains('denied') ||
          e.code.toLowerCase().contains('permission');
      setState(() {
        _cameraInitializing = false;
        _permissionDenied = denied;
        _cameraUnavailable = true;
      });
    } catch (_) {
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _cameraInitializing = false;
        _cameraUnavailable = true;
      });
    }
  }

  Future<void> _flipCamera() async {
    if (_cameras.length < 2) return;
    if (widget.controller.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    await _startCameraAt(_cameraIndex);
  }

  Future<void> _cycleFlash() async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final next = switch (_flashMode) {
      FlashMode.off => FlashMode.auto,
      FlashMode.auto => FlashMode.torch,
      _ => FlashMode.off,
    };
    try {
      await ctrl.setFlashMode(next);
      if (widget.controller.hapticsEnabled) {
        HapticFeedback.selectionClick();
      }
      if (mounted) {
        setState(() => _flashMode = next);
      }
    } catch (_) {
      // Ignore unsupported flash modes gracefully.
    }
  }

  Future<void> _handleTapToFocus(TapDownDetails details, BoxConstraints box) async {
    final ctrl = _cameraController;
    if (ctrl == null || !ctrl.value.isInitialized || _useEditorialCard || _pickedImageBytes != null) {
      return;
    }
    final nx = (details.localPosition.dx / box.maxWidth).clamp(0.0, 1.0);
    final ny = (details.localPosition.dy / box.maxHeight).clamp(0.0, 1.0);
    setState(() => _focusPointNormalized = Offset(nx, ny));
    _focusHideTimer?.cancel();
    _focusHideTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _focusPointNormalized = null);
    });
    try {
      await ctrl.setFocusPoint(Offset(nx, ny));
      await ctrl.setExposurePoint(Offset(nx, ny));
    } catch (_) {}
  }

  Future<void> _pickFromGallery() async {
    if (widget.controller.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 2400,
        imageQuality: 92,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pickedImageBytes = bytes;
        _useEditorialCard = false;
        _capturedPngBytes = null;
      });
    } catch (_) {
      // Cancelled or unsupported picker.
    }
  }

  Future<void> _captureFrame() async {
    if (_isCapturing) return;
    if (widget.controller.hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
    setState(() => _isCapturing = true);

    bool swappedFromLiveCamera = false;
    try {
      final liveCtrl = _cameraController;
      // On Android/iOS, camera SurfaceViews often render blank in
      // RepaintBoundary.toImage(). Take the real photo first, display it under
      // the live Arena overlay, then rasterize the composed poster cleanly!
      if (!_useEditorialCard &&
          _pickedImageBytes == null &&
          liveCtrl != null &&
          liveCtrl.value.isInitialized &&
          !widget.demoMode &&
          !kIsWeb) {
        final shot = await liveCtrl.takePicture();
        final shotBytes = await shot.readAsBytes();
        if (!mounted) return;
        setState(() => _pickedImageBytes = shotBytes);
        swappedFromLiveCamera = true;
        await WidgetsBinding.instance.endOfFrame;
        await WidgetsBinding.instance.endOfFrame;
      }

      final bytes = await PosterExportService.captureBoundary(
        _captureKey,
        targetSize: _ratio.exportSize,
      );
      if (!mounted) return;
      if (bytes != null && bytes.isNotEmpty) {
        setState(() => _capturedPngBytes = bytes);
      } else if (swappedFromLiveCamera) {
        setState(() => _pickedImageBytes = null);
      }
    } catch (_) {
      if (mounted && swappedFromLiveCamera) {
        setState(() => _pickedImageBytes = null);
      }
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  void _retake() {
    if (widget.controller.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _capturedPngBytes = null;
      _pickedImageBytes = null;
    });
    if (!_useEditorialCard &&
        _cameraController == null &&
        !widget.demoMode &&
        !kIsWeb) {
      unawaited(_initCameras());
    }
  }

  String _exportFilename() {
    final slug = widget.controller.activeStage.id.name;
    return 'moodtime_${slug}_${_ratio.label.replaceAll(':', 'x')}_${DateTime.now().millisecondsSinceEpoch}.png';
  }

  Future<void> _saveCaptured() async {
    final bytes = _capturedPngBytes;
    if (bytes == null || _isSaving) return;
    setState(() => _isSaving = true);
    await PosterExportService.saveToGallery(
      context,
      bytes,
      _exportFilename(),
      widget.controller,
    );
    if (mounted) setState(() => _isSaving = false);
  }

  Future<void> _shareCaptured() async {
    final bytes = _capturedPngBytes;
    if (bytes == null || _isSharing) return;
    setState(() => _isSharing = true);
    final ctrl = widget.controller;
    await PosterExportService.sharePng(
      context,
      bytes,
      _exportFilename(),
      text:
          '${ctrl.location.name} · ${ctrl.activeStage.fullTitle(ctrl.resolvedLocale)} · Moodtime',
    );
    if (mounted) setState(() => _isSharing = false);
  }

  void _toggleEditorialCard() {
    if (widget.controller.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _useEditorialCard = !_useEditorialCard;
      _capturedPngBytes = null;
    });
    if (!_useEditorialCard &&
        _pickedImageBytes == null &&
        _cameraController == null &&
        !widget.demoMode &&
        !kIsWeb) {
      unawaited(_initCameras());
    }
  }

  @override
  Widget build(BuildContext context) {
    final merged = Listenable.merge([
      widget.controller,
      widget.controller.sensors,
    ]);
    return ListenableBuilder(
      listenable: merged,
      builder: (context, _) {
        final ctrl = widget.controller;
        final s = ctrl.strings;
        final lang = ctrl.resolvedLocale;
        final stage = ctrl.activeStage;
        final inReview = _capturedPngBytes != null;
        final canPop = Navigator.of(context).canPop();
        final liveCamReady = _cameraController != null &&
            _cameraController!.value.isInitialized &&
            !_useEditorialCard &&
            _pickedImageBytes == null;

        final showNoticeBanner = !inReview &&
            !_useEditorialCard &&
            _pickedImageBytes == null &&
            !widget.demoMode &&
            (_permissionDenied || (_cameraUnavailable && !kIsWeb));

        return Scaffold(
          backgroundColor: ArenaTheme.bgDark,
          body: SafeArea(
            child: Column(
              children: [
                // Top Control Strip
                Container(
                  height: 54,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: const BoxDecoration(
                    color: ArenaTheme.bgDark,
                    border: Border(
                      bottom: BorderSide(color: ArenaTheme.border, width: 1),
                    ),
                  ),
                  child: Row(
                    children: [
                      if (canPop)
                        IconButton(
                          tooltip: s.back,
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: ArenaTheme.textLight,
                            size: 21,
                          ),
                        )
                      else
                        const Padding(
                          padding: EdgeInsets.only(left: 8),
                          child: MoodtimeIsotype(
                            size: 20,
                            color: ArenaTheme.textLight,
                          ),
                        ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.skyCameraTitle.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: ArenaTheme.fontDisplay,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                                color: ArenaTheme.textLight,
                              ),
                            ),
                            Text(
                              ctrl.location.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: ArenaTheme.fontBody,
                                fontSize: 10.5,
                                color: ArenaTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (widget.demoMode)
                        Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: ShapeDecoration(
                            color: ArenaTheme.accent.withValues(alpha: 0.16),
                            shape: const StadiumBorder(
                              side: BorderSide(
                                color: ArenaTheme.borderAccent,
                                width: 1,
                              ),
                            ),
                          ),
                          child: Text(
                            s.demoBadge,
                            style: const TextStyle(
                              fontFamily: ArenaTheme.fontBody,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              color: ArenaTheme.accent,
                            ),
                          ),
                        ),
                      if (liveCamReady)
                        IconButton(
                          tooltip: 'Flash',
                          onPressed: _cycleFlash,
                          icon: Icon(
                            switch (_flashMode) {
                              FlashMode.auto => Icons.flash_auto_rounded,
                              FlashMode.torch => Icons.flash_on_rounded,
                              _ => Icons.flash_off_rounded,
                            },
                            color: _flashMode == FlashMode.off
                                ? ArenaTheme.textMuted
                                : ArenaTheme.accent,
                            size: 20,
                          ),
                        ),
                      TextButton.icon(
                        onPressed: _toggleEditorialCard,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          minimumSize: const Size(0, 34),
                          backgroundColor: _useEditorialCard
                              ? ArenaTheme.accent
                              : ArenaTheme.surfaceElevated,
                          foregroundColor: _useEditorialCard
                              ? ArenaTheme.bgDark
                              : ArenaTheme.textLight,
                          shape: StadiumBorder(
                            side: BorderSide(
                              color: _useEditorialCard
                                  ? ArenaTheme.accent
                                  : ArenaTheme.borderStrong.withValues(alpha: 0.35),
                              width: 1,
                            ),
                          ),
                        ),
                        icon: Icon(
                          _useEditorialCard
                              ? Icons.camera_alt_outlined
                              : Icons.style_outlined,
                          size: 14,
                        ),
                        label: Text(
                          _useEditorialCard
                              ? (s.isEn ? 'Cam' : 'Cám')
                              : (s.isEn ? 'Card' : 'Placa'),
                          style: const TextStyle(
                            fontFamily: ArenaTheme.fontBody,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                if (showNoticeBanner)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    color: ArenaTheme.surfaceElevated,
                    child: Text(
                      _permissionDenied
                          ? s.cameraPermissionDenied
                          : s.cameraUnavailable,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: ArenaTheme.fontBody,
                        fontSize: 11.5,
                        color: ArenaTheme.textMuted,
                      ),
                    ),
                  ),

                // Main Framed Viewfinder / Review Canvas
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: AspectRatio(
                        aspectRatio: _ratio.ratio,
                        child: inReview
                            ? Container(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: ArenaTheme.borderAccent,
                                    width: 1,
                                  ),
                                ),
                                child: Image.memory(
                                  _capturedPngBytes!,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : RepaintBoundary(
                                key: _captureKey,
                                child: LayoutBuilder(
                                  builder: (context, box) {
                                    return GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTapDown: (d) => _handleTapToFocus(d, box),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: ArenaTheme.bgDark,
                                          border: Border.all(
                                            color: ArenaTheme.borderStrong
                                                .withValues(alpha: 0.28),
                                            width: 1,
                                          ),
                                        ),
                                        child: Stack(
                                          fit: StackFit.expand,
                                          children: [
                                            // Backdrop Layer
                                            _buildBackdrop(ctrl, stage),

                                            // Subtle Editorial Vignette for guaranteed contrast
                                            if (!_useEditorialCard)
                                              const _OverlayScrim(),

                                            // Moodtime Arena & Silicio Live Overlay
                                            _WeatherOverlay(
                                              controller: ctrl,
                                              style: _overlayStyle,
                                              isCardMode: _useEditorialCard,
                                              lang: lang,
                                            ),

                                            // Tap-to-focus gold reticle
                                            if (_focusPointNormalized != null)
                                              Positioned(
                                                left: (_focusPointNormalized!.dx *
                                                        box.maxWidth) -
                                                    24,
                                                top: (_focusPointNormalized!.dy *
                                                        box.maxHeight) -
                                                    24,
                                                child: IgnorePointer(
                                                  child: Container(
                                                    width: 48,
                                                    height: 48,
                                                    decoration: BoxDecoration(
                                                      border: Border.all(
                                                        color: ArenaTheme.accent,
                                                        width: 1.5,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                      ),
                    ),
                  ),
                ),

                // Bottom Controls Deck
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  decoration: const BoxDecoration(
                    color: ArenaTheme.bgDark,
                    border: Border(
                      top: BorderSide(color: ArenaTheme.border, width: 1),
                    ),
                  ),
                  child: inReview
                      ? _ReviewActionBar(
                          isSaving: _isSaving,
                          isSharing: _isSharing,
                          retakeLabel: s.retakePhoto,
                          saveLabel: s.saveToGallery,
                          shareLabel: s.sharePhoto,
                          onRetake: _retake,
                          onSave: _saveCaptured,
                          onShare: _shareCaptured,
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Ratio & Style Switchers (single crisp line, never overflows)
                            LayoutBuilder(
                              builder: (context, box) {
                                return FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.center,
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(
                                      minWidth: box.maxWidth,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        // Aspect ratios
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            for (var i = 0;
                                                i < _PosterRatio.values.length;
                                                i++)
                                              Padding(
                                                padding: EdgeInsets.only(
                                                  right: i <
                                                          _PosterRatio.values
                                                                  .length -
                                                              1
                                                      ? 4
                                                      : 0,
                                                ),
                                                child: _PillChoice(
                                                  label:
                                                      _PosterRatio.values[i]
                                                          .label,
                                                  selected: _ratio ==
                                                      _PosterRatio.values[i],
                                                  onTap: () {
                                                    if (ctrl.hapticsEnabled) {
                                                      HapticFeedback
                                                          .selectionClick();
                                                    }
                                                    setState(() => _ratio =
                                                        _PosterRatio.values[i]);
                                                  },
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(width: 8),
                                        // Overlay styles
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            _PillChoice(
                                              label: 'Editorial',
                                              selected: _overlayStyle ==
                                                  _OverlayStyle.editorial,
                                              accent: true,
                                              onTap: () => setState(() =>
                                                  _overlayStyle =
                                                      _OverlayStyle.editorial),
                                            ),
                                            const SizedBox(width: 4),
                                            _PillChoice(
                                              label: 'HUD',
                                              selected: _overlayStyle ==
                                                  _OverlayStyle.telemetry,
                                              accent: true,
                                              onTap: () => setState(() =>
                                                  _overlayStyle =
                                                      _OverlayStyle.telemetry),
                                            ),
                                            const SizedBox(width: 4),
                                            _PillChoice(
                                              label: 'Minimal',
                                              selected: _overlayStyle ==
                                                  _OverlayStyle.minimal,
                                              accent: true,
                                              onTap: () => setState(() =>
                                                  _overlayStyle =
                                                      _OverlayStyle.minimal),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 16),
                            // Shutter Deck
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _DeckIconButton(
                                  icon: Icons.photo_library_outlined,
                                  label: s.pickFromGallery,
                                  onTap: _pickFromGallery,
                                ),
                                GestureDetector(
                                  onTap: _isCapturing ? null : _captureFrame,
                                  child: Semantics(
                                    button: true,
                                    label: s.capturePhoto,
                                    child: Container(
                                      width: 72,
                                      height: 72,
                                      padding: const EdgeInsets.all(5),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: ArenaTheme.textLight,
                                          width: 2.2,
                                        ),
                                      ),
                                      child: Container(
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: ArenaTheme.textLight,
                                        ),
                                        child: _isCapturing
                                            ? const Center(
                                                child: SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: ArenaTheme.bgDark,
                                                  ),
                                                ),
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),
                                ),
                                _DeckIconButton(
                                  icon: liveCamReady && _cameras.length >= 2
                                      ? Icons.cameraswitch_outlined
                                      : Icons.layers_outlined,
                                  label: liveCamReady && _cameras.length >= 2
                                      ? s.flipCamera
                                      : (s.isEn ? 'Stage' : 'Etapa'),
                                  onTap: liveCamReady && _cameras.length >= 2
                                      ? _flipCamera
                                      : () {
                                          if (ctrl.hapticsEnabled) {
                                            HapticFeedback.selectionClick();
                                          }
                                          final curIdx = kStagesOrder
                                              .indexOf(ctrl.activeStageId);
                                          final next = kStagesOrder[
                                              (curIdx + 1) %
                                                  kStagesOrder.length];
                                          ctrl.setStageOverride(next);
                                        },
                                ),
                              ],
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBackdrop(WeatherController ctrl, StageDefinition stage) {
    if (_useEditorialCard) {
      final pX = ctrl.parallaxEnabled ? ctrl.sensors.state.parallaxX : 0.0;
      final pY = ctrl.parallaxEnabled ? ctrl.sensors.state.parallaxY : 0.0;
      return Stack(
        fit: StackFit.expand,
        children: [
          AtmosphericScene(
            stageId: stage.id,
            parallaxX: pX,
            parallaxY: pY,
            motionPaused: ctrl.motionPaused,
            showGrain: true,
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 70),
              child: StageEmblem(
                stageId: stage.id,
                size: 164,
                motionPaused: ctrl.motionPaused,
                parallaxX: pX,
                parallaxY: pY,
              ),
            ),
          ),
        ],
      );
    }

    if (_pickedImageBytes != null) {
      return Image.memory(
        _pickedImageBytes!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
      );
    }

    final liveCtrl = _cameraController;
    if (liveCtrl != null &&
        liveCtrl.value.isInitialized &&
        !widget.demoMode &&
        !kIsWeb) {
      return FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: liveCtrl.value.previewSize?.height ?? 720,
          height: liveCtrl.value.previewSize?.width ?? 1280,
          child: CameraPreview(liveCtrl),
        ),
      );
    }

    // Graceful dramatic procedural sky canvas for Demo / Web / no-camera devices.
    return CustomPaint(
      painter: _ProceduralSkyBackdropPainter(stageId: stage.id),
      child: const SizedBox.expand(),
    );
  }
}

class _OverlayScrim extends StatelessWidget {
  const _OverlayScrim();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: 0.45),
              Colors.transparent,
              Colors.black.withValues(alpha: 0.14),
              Colors.black.withValues(alpha: 0.72),
            ],
            stops: const [0.0, 0.28, 0.55, 1.0],
          ),
        ),
      ),
    );
  }
}

class _WeatherOverlay extends StatelessWidget {
  const _WeatherOverlay({
    required this.controller,
    required this.style,
    required this.isCardMode,
    required this.lang,
  });

  final WeatherController controller;
  final _OverlayStyle style;
  final bool isCardMode;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final stage = controller.activeStage;
    final weather = controller.weather;
    final current = weather?.current;
    final sensorState = controller.sensors.state;
    final unit = controller.unit;

    final tempStr = formatTemp(current?.temp, unit: unit, includeUnit: true);
    final tempShort = formatTemp(current?.temp, unit: unit, includeUnit: false);
    final cond = current != null
        ? describeWmoCode(current.weatherCode, isDay: current.isDay, lang: lang)
        : stage.shortLabel(lang);
    final windStr =
        '${formatWindDir(current?.windDirection, lang: lang)} ${jsRound(current?.windSpeed ?? 0)} km/h';
    final coords = formatCoordsLabel(
      controller.location.lat,
      controller.location.lon,
      lang: lang,
    );
    final clock = formatClockTime(current?.timeIso);
    final localPress =
        sensorState.capabilities.hasBarometer && sensorState.pressureHpa != null
            ? '${sensorState.pressureHpa!.toStringAsFixed(1)} hPa'
            : (current?.pressure != null
                ? '${current!.pressure!.toStringAsFixed(0)} hPa'
                : '—');

    final ink = (isCardMode && stage.isDarkInk)
        ? ArenaTheme.bgDark
        : ArenaTheme.textLight;
    final mutedInk = ink.withValues(alpha: 0.74);
    final accent = (isCardMode && stage.isDarkInk)
        ? ArenaTheme.bgDark
        : ArenaTheme.accent;

    return Padding(
      padding: const EdgeInsets.all(18),
      child: switch (style) {
        _OverlayStyle.editorial => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top metadata strip
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: (isCardMode && stage.isDarkInk
                              ? ArenaTheme.bgDark
                              : Colors.black)
                          .withValues(alpha: 0.36),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.75),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      '${stage.index} / ${stage.fullTitle(lang)}',
                      style: TextStyle(
                        fontFamily: ArenaTheme.fontBody,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                        color: isCardMode && stage.isDarkInk
                            ? ArenaTheme.textLight
                            : ArenaTheme.accent,
                      ),
                    ),
                  ),
                  const Spacer(),
                  MoodtimeIsotype(size: 18, color: ink),
                ],
              ),
              const Spacer(),
              // Bottom Editorial Stack
              Text(
                controller.location.name.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: ArenaTheme.fontBody,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 2.2,
                  color: mutedInk,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    tempShort,
                    style: TextStyle(
                      fontFamily: ArenaTheme.fontDisplay,
                      fontSize: 64,
                      fontWeight: FontWeight.w900,
                      height: 0.88,
                      color: ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cond,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: ArenaTheme.fontDisplay,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                          Text(
                            '$windStr · $localPress',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: ArenaTheme.fontBody,
                              fontSize: 10.5,
                              color: mutedInk,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                height: 1,
                color: ink.withValues(alpha: 0.25),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$coords · $clock',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: ArenaTheme.fontBody,
                        fontSize: 9.5,
                        letterSpacing: 0.6,
                        color: mutedInk,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Text(
                    'BRUSAN',
                    style: TextStyle(
                      fontFamily: ArenaTheme.fontDisplay,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.0,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ],
          ),
        _OverlayStyle.telemetry => Stack(
            children: [
              // Corner architectural reticle brackets
              Positioned(top: 0, left: 0, child: _Bracket(top: true, left: true, color: accent)),
              Positioned(top: 0, right: 0, child: _Bracket(top: true, left: false, color: accent)),
              Positioned(bottom: 0, left: 0, child: _Bracket(top: false, left: true, color: accent)),
              Positioned(bottom: 0, right: 0, child: _Bracket(top: false, left: false, color: accent)),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          coords,
                          style: TextStyle(
                            fontFamily: ArenaTheme.fontBody,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: mutedInk,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          '$clock · $localPress',
                          style: TextStyle(
                            fontFamily: ArenaTheme.fontBody,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: accent,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        border: Border.all(
                          color: ink.withValues(alpha: 0.25),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              MoodtimeIsotype(size: 14, color: ArenaTheme.textLight),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${stage.index} / ${controller.location.name.toUpperCase()}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: ArenaTheme.fontDisplay,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.2,
                                    color: ArenaTheme.textLight,
                                  ),
                                ),
                              ),
                              const Text(
                                'BRUSAN',
                                style: TextStyle(
                                  fontFamily: ArenaTheme.fontDisplay,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.6,
                                  color: ArenaTheme.accent,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              _HudCell(label: 'TEMP', value: tempStr),
                              _HudCell(label: lang == 'en' ? 'WIND' : 'VIENTO', value: '${jsRound(current?.windSpeed ?? 0)} km/h'),
                              _HudCell(label: lang == 'en' ? 'HUM' : 'HUM', value: '${jsRound(current?.humidity ?? 0)}%'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        _OverlayStyle.minimal => Column(
            children: [
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.36),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.24),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    const MoodtimeIsotype(size: 16, color: ArenaTheme.textLight),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${stage.index} · ${controller.location.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: ArenaTheme.fontBody,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: ArenaTheme.textLight,
                        ),
                      ),
                    ),
                    Text(
                      tempStr,
                      style: const TextStyle(
                        fontFamily: ArenaTheme.fontDisplay,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: ArenaTheme.textLight,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'BRUSAN',
                      style: TextStyle(
                        fontFamily: ArenaTheme.fontDisplay,
                        fontSize: 9,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.5,
                        color: ArenaTheme.accent,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
      },
    );
  }
}

class _Bracket extends StatelessWidget {
  const _Bracket({
    required this.top,
    required this.left,
    required this.color,
  });

  final bool top;
  final bool left;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        border: Border(
          top: top ? BorderSide(color: color, width: 1.6) : BorderSide.none,
          bottom: !top ? BorderSide(color: color, width: 1.6) : BorderSide.none,
          left: left ? BorderSide(color: color, width: 1.6) : BorderSide.none,
          right: !left ? BorderSide(color: color, width: 1.6) : BorderSide.none,
        ),
      ),
    );
  }
}

class _HudCell extends StatelessWidget {
  const _HudCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: ArenaTheme.fontBody,
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: ArenaTheme.textDim,
            ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: ArenaTheme.fontDisplay,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: ArenaTheme.textLight,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _PillChoice extends StatelessWidget {
  const _PillChoice({
    required this.label,
    required this.selected,
    required this.onTap,
    this.accent = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final activeBg = accent ? ArenaTheme.accent : ArenaTheme.textLight;
    return InkWell(
      onTap: onTap,
      customBorder: const StadiumBorder(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        decoration: ShapeDecoration(
          color: selected ? activeBg : ArenaTheme.surfaceElevated,
          shape: StadiumBorder(
            side: BorderSide(
              color: selected ? activeBg : ArenaTheme.border,
              width: 1,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: ArenaTheme.fontBody,
            fontSize: 10.0,
            fontWeight: FontWeight.w700,
            color: selected ? ArenaTheme.bgDark : ArenaTheme.textMuted,
          ),
        ),
      ),
    );
  }
}

class _DeckIconButton extends StatelessWidget {
  const _DeckIconButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ArenaTheme.surfaceElevated,
                border: Border.all(
                  color: ArenaTheme.borderStrong.withValues(alpha: 0.35),
                  width: 1,
                ),
              ),
              child: Icon(icon, color: ArenaTheme.textLight, size: 20),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: ArenaTheme.fontBody,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: ArenaTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewActionBar extends StatelessWidget {
  const _ReviewActionBar({
    required this.isSaving,
    required this.isSharing,
    required this.retakeLabel,
    required this.saveLabel,
    required this.shareLabel,
    required this.onRetake,
    required this.onSave,
    required this.onShare,
  });

  final bool isSaving;
  final bool isSharing;
  final String retakeLabel;
  final String saveLabel;
  final String shareLabel;
  final VoidCallback onRetake;
  final VoidCallback onSave;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: onRetake,
            style: OutlinedButton.styleFrom(
              foregroundColor: ArenaTheme.textLight,
              minimumSize: const Size(0, 48),
              side: const BorderSide(color: ArenaTheme.borderStrong, width: 1),
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
            ),
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: Text(
              retakeLabel,
              style: const TextStyle(
                fontFamily: ArenaTheme.fontBody,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: isSaving ? null : onSave,
            style: OutlinedButton.styleFrom(
              foregroundColor: ArenaTheme.textLight,
              minimumSize: const Size(0, 48),
              side: const BorderSide(color: ArenaTheme.borderAccent, width: 1),
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
            ),
            icon: isSaving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: ArenaTheme.accent,
                    ),
                  )
                : const Icon(Icons.download_rounded, size: 18),
            label: Text(
              saveLabel,
              style: const TextStyle(
                fontFamily: ArenaTheme.fontBody,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: isSharing ? null : onShare,
            style: ElevatedButton.styleFrom(
              backgroundColor: ArenaTheme.accent,
              foregroundColor: ArenaTheme.bgDark,
              minimumSize: const Size(0, 48),
              elevation: 0,
              shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
            ),
            icon: isSharing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: ArenaTheme.bgDark,
                    ),
                  )
                : const Icon(Icons.ios_share_rounded, size: 18),
            label: Text(
              shareLabel,
              style: const TextStyle(
                fontFamily: ArenaTheme.fontBody,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Dramatic layered procedural sky canvas used in demo mode, web, and
/// simulators without a hardware camera feed.
class _ProceduralSkyBackdropPainter extends CustomPainter {
  const _ProceduralSkyBackdropPainter({required this.stageId});

  final StageId stageId;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // 1. Rich multi-stop sky gradient matching stage mood.
    final (top, mid, horizon, ground, glowColor) = switch (stageId) {
      StageId.despejado => (
          const Color(0xFF1A4E70),
          const Color(0xFF397BA0),
          const Color(0xFFE0B471),
          const Color(0xFF282018),
          const Color(0xFFF6DCA8),
        ),
      StageId.amanecer => (
          const Color(0xFF121826),
          const Color(0xFF3F384A),
          const Color(0xFFD4A359),
          const Color(0xFF181410),
          const Color(0xFFF0C782),
        ),
      StageId.noche => (
          const Color(0xFF070B12),
          const Color(0xFF0F1B2B),
          const Color(0xFF243344),
          const Color(0xFF090A0C),
          const Color(0xFFB9D7EE),
        ),
      StageId.tormenta || StageId.lluvia => (
          const Color(0xFF0A1219),
          const Color(0xFF182A38),
          const Color(0xFF564734),
          const Color(0xFF100F0E),
          const Color(0xFFD4A359),
        ),
      StageId.nieve => (
          const Color(0xFF23303C),
          const Color(0xFF475866),
          const Color(0xFFCBD4DA),
          const Color(0xFF1E2429),
          const Color(0xFFF4F1EA),
        ),
      _ => (
          const Color(0xFF13222E),
          const Color(0xFF2B4152),
          const Color(0xFFAE8E62),
          const Color(0xFF141210),
          const Color(0xFFE8C891),
        ),
    };

    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, mid, horizon, ground],
          stops: const [0.0, 0.44, 0.78, 1.0],
        ).createShader(rect),
    );

    // 2. Solar / horizon atmospheric glow orb.
    final orbCenter = Offset(
      size.width * (stageId == StageId.despejado ? 0.62 : 0.46),
      size.height * (stageId == StageId.noche ? 0.24 : 0.72),
    );
    canvas.drawCircle(
      orbCenter,
      size.width * 0.62,
      Paint()
        ..shader = RadialGradient(
          colors: [
            glowColor.withValues(alpha: stageId == StageId.noche ? 0.22 : 0.48),
            glowColor.withValues(alpha: 0.0),
          ],
        ).createShader(
          Rect.fromCircle(center: orbCenter, radius: size.width * 0.62),
        ),
    );

    // Subtle crisp sun/moon disc for clear, dawn, and night.
    if (stageId == StageId.despejado ||
        stageId == StageId.amanecer ||
        stageId == StageId.noche) {
      canvas.drawCircle(
        orbCenter,
        size.width * (stageId == StageId.noche ? 0.045 : 0.065),
        Paint()..color = glowColor.withValues(alpha: 0.82),
      );
    }

    // 3. Stars for clear night.
    if (stageId == StageId.noche) {
      final rng = math.Random(42);
      for (var i = 0; i < 65; i++) {
        final sx = rng.nextDouble() * size.width;
        final sy = rng.nextDouble() * size.height * 0.62;
        final r = 0.6 + rng.nextDouble() * 1.4;
        canvas.drawCircle(
          Offset(sx, sy),
          r,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.28 + rng.nextDouble() * 0.52),
        );
      }
    }

    // 4. Sculpted volumetric cloud banks.
    final isStormy = stageId == StageId.tormenta ||
        stageId == StageId.lluvia ||
        stageId == StageId.cubierto;
    final cloudBaseColor = isStormy
        ? const Color(0xFF0D141B)
        : (stageId == StageId.nieve
            ? const Color(0xFFD8DFE3)
            : const Color(0xFFEBE4D7));
    final cloudAlpha = isStormy ? 0.72 : (stageId == StageId.noche ? 0.14 : 0.26);

    final cloudSpecs = [
      (cx: 0.18, cy: 0.18, rx: 0.48, ry: 0.11),
      (cx: 0.74, cy: 0.24, rx: 0.54, ry: 0.13),
      (cx: 0.40, cy: 0.34, rx: 0.64, ry: 0.15),
      (cx: 0.82, cy: 0.46, rx: 0.48, ry: 0.10),
      (cx: 0.16, cy: 0.52, rx: 0.44, ry: 0.09),
    ];

    for (final c in cloudSpecs) {
      final oval = Rect.fromCenter(
        center: Offset(size.width * c.cx, size.height * c.cy),
        width: size.width * c.rx * 2,
        height: size.height * c.ry * 2,
      );
      canvas.drawOval(
        oval,
        Paint()
          ..shader = RadialGradient(
            colors: [
              cloudBaseColor.withValues(alpha: cloudAlpha),
              cloudBaseColor.withValues(alpha: 0.0),
            ],
          ).createShader(oval),
      );
    }

    // 5. Dramatic diagonal rain shafts / sun rays.
    if (stageId == StageId.tormenta || stageId == StageId.lluvia) {
      final rainPaint = Paint()
        ..color = ArenaTheme.secondaryPeak.withValues(alpha: 0.16)
        ..strokeWidth = 1.0;
      final rng = math.Random(99);
      for (var i = 0; i < 60; i++) {
        final x = rng.nextDouble() * size.width * 1.15;
        final y = rng.nextDouble() * size.height * 0.90;
        final len = 26 + rng.nextDouble() * 54;
        canvas.drawLine(
          Offset(x, y),
          Offset(x - len * 0.24, y + len),
          rainPaint,
        );
      }
    } else if (stageId == StageId.despejado || stageId == StageId.amanecer) {
      for (var i = 0; i < 5; i++) {
        final angle = -1.9 + i * 0.32;
        final beamEnd = Offset(
          orbCenter.dx + math.cos(angle) * size.height * 0.9,
          orbCenter.dy + math.sin(angle) * size.height * 0.9,
        );
        canvas.drawLine(
          orbCenter,
          beamEnd,
          Paint()
            ..color = glowColor.withValues(alpha: 0.065)
            ..strokeWidth = 34 + i * 8,
        );
      }
    }

    // 6. Distant minimal architectural horizon ridge silhouette.
    final ridge = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.80)
      ..lineTo(size.width * 0.22, size.height * 0.77)
      ..lineTo(size.width * 0.44, size.height * 0.81)
      ..lineTo(size.width * 0.71, size.height * 0.76)
      ..lineTo(size.width, size.height * 0.82)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(ridge, Paint()..color = const Color(0xFF0E0D0C).withValues(alpha: 0.88));
  }

  @override
  bool shouldRepaint(covariant _ProceduralSkyBackdropPainter oldDelegate) =>
      oldDelegate.stageId != stageId;
}
