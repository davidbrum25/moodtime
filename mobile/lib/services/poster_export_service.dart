/// Captures RepaintBoundary posters to crisp PNG bytes and exports/shares them.
///
/// Uses `XFile.fromData` with `fileNameOverrides` so sharing stays 100% safe
/// across Android, iOS, and Web without importing `dart:io`.
library;

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../services/weather_controller.dart';
import '../theme/arena_theme.dart';

class PosterExportService {
  const PosterExportService._();

  static const Size storySize = Size(1080, 1920);
  static const Size feedSize = Size(1080, 1350);
  static const Size squareSize = Size(1080, 1080);

  /// Captures a [RepaintBoundary] referenced by [boundaryKey] into PNG bytes.
  ///
  /// When [targetSize] is supplied, the output PNG is rendered cleanly at that
  /// exact pixel resolution (e.g. `1080×1920`, `1080×1350`, `1080×1080`).
  static Future<Uint8List?> captureBoundary(
    GlobalKey boundaryKey, {
    Size? targetSize,
    double? pixelRatio,
  }) async {
    final boundary =
        boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null || !boundary.hasSize || boundary.size.isEmpty) {
      return null;
    }

    final double computedRatio;
    if (pixelRatio != null) {
      computedRatio = pixelRatio.clamp(1.0, 4.5);
    } else if (targetSize != null) {
      final scaleW = targetSize.width / boundary.size.width;
      final scaleH = targetSize.height / boundary.size.height;
      computedRatio = (scaleW > scaleH ? scaleW : scaleH).clamp(1.0, 4.5);
    } else {
      computedRatio = 3.0;
    }

    ui.Image? captured;
    ui.Image? resized;
    try {
      captured = await boundary.toImage(pixelRatio: computedRatio);
      ui.Image source = captured;

      if (targetSize != null) {
        final targetW = targetSize.width.round();
        final targetH = targetSize.height.round();
        if (captured.width != targetW || captured.height != targetH) {
          final recorder = ui.PictureRecorder();
          final canvas = Canvas(recorder);
          final srcRect = Rect.fromLTWH(
            0,
            0,
            captured.width.toDouble(),
            captured.height.toDouble(),
          );
          final dstRect = Rect.fromLTWH(
            0,
            0,
            targetW.toDouble(),
            targetH.toDouble(),
          );
          canvas.drawImageRect(
            captured,
            srcRect,
            dstRect,
            Paint()..filterQuality = FilterQuality.high,
          );
          final picture = recorder.endRecording();
          resized = await picture.toImage(targetW, targetH);
          source = resized;
        }
      }

      final byteData = await source.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (_) {
      return null;
    } finally {
      resized?.dispose();
      captured?.dispose();
    }
  }

  /// Saves PNG bytes to the native gallery (`MediaStore` / `PhotoLibrary`).
  static Future<bool> saveToGallery(
    BuildContext context,
    Uint8List bytes,
    String filename,
    WeatherController controller,
  ) async {
    final s = controller.strings;
    if (kIsWeb) {
      _showFeedback(
        context,
        s.isEn
            ? 'Gallery save is available on Android & iOS. Use Share on web.'
            : 'Guardar en galería está disponible en Android e iOS. Usá Compartir en web.',
        isError: false,
      );
      return false;
    }

    final ok = await controller.savePosterToGallery(bytes, filename: filename);
    if (context.mounted) {
      _showFeedback(
        context,
        ok ? s.posterSaved : s.posterSaveFailed,
        isError: !ok,
      );
    }
    return ok;
  }

  /// Shares PNG bytes via the platform share sheet (Stories, WhatsApp, AirDrop).
  static Future<bool> sharePng(
    BuildContext context,
    Uint8List bytes,
    String filename, {
    String? text,
    String? subject,
  }) async {
    final safeName = filename.toLowerCase().endsWith('.png')
        ? filename
        : '$filename.png';

    Rect? origin;
    final renderObject = context.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      origin = renderObject.localToGlobal(Offset.zero) & renderObject.size;
    }

    try {
      final file = XFile.fromData(
        bytes,
        mimeType: 'image/png',
        name: safeName,
      );
      await Share.shareXFiles(
        [file],
        text: text,
        subject: subject,
        fileNameOverrides: [safeName],
        sharePositionOrigin: origin,
      );
      return true;
    } catch (_) {
      if (context.mounted) {
        final isEn = Localizations.localeOf(context).languageCode == 'en';
        _showFeedback(
          context,
          isEn
              ? 'Could not open the share sheet on this device.'
              : 'No se pudo abrir el menú para compartir en este dispositivo.',
          isError: true,
        );
      }
      return false;
    }
  }

  /// Captures a stage poster boundary and opens the system share sheet.
  static Future<bool> captureAndShareStagePoster(
    BuildContext context,
    GlobalKey boundaryKey,
    WeatherController controller, {
    Size? targetSize,
    String? filename,
    String? shareText,
  }) async {
    final bytes = await captureBoundary(
      boundaryKey,
      targetSize: targetSize ?? storySize,
    );
    if (!context.mounted) return false;
    if (bytes == null || bytes.isEmpty) {
      _showFeedback(context, controller.strings.posterSaveFailed, isError: true);
      return false;
    }

    final name = filename ??
        'moodtime_${controller.activeStage.id.name}_${DateTime.now().millisecondsSinceEpoch}.png';
    return sharePng(
      context,
      bytes,
      name,
      text: shareText ??
          '${controller.location.name} · ${controller.activeStage.fullTitle(controller.resolvedLocale)} · Moodtime',
    );
  }

  static void _showFeedback(
    BuildContext context,
    String message, {
    required bool isError,
  }) {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: ArenaTheme.surfaceElevated,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
            side: BorderSide(
              color: isError ? ArenaTheme.error : ArenaTheme.borderAccent,
              width: 1,
            ),
          ),
          content: Text(
            message,
            style: TextStyle(
              fontFamily: ArenaTheme.fontBody,
              color: isError ? ArenaTheme.error : ArenaTheme.textLight,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
  }
}
