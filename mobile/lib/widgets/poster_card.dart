/// Editorial weather poster hero card (`PosterCard`) and export-ready
/// chrome-free canvas (`PosterShareCanvas`).
///
/// Faithfully mirrors `.poster-slide` from `styles.css` & `js/app.js`,
/// including `centered` vs `split` readout layouts, `despejado` dark-ink
/// polarity, live pulsing dot, tappable HEX copy chip, and stage-contextual
/// metric readouts.
library;

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/stage_engine.dart';
import '../engine/weather_normalizer.dart';
import '../l10n/app_strings.dart';
import '../models/stage.dart';
import '../models/weather_models.dart';
import '../services/weather_controller.dart';
import '../theme/arena_theme.dart';
import 'atmospheric_scene.dart';
import 'moodtime_isotype.dart';
import 'stage_emblem.dart';

StageId _resolveStageForDay(WeatherController controller, int dayIndex) {
  if (dayIndex == controller.selectedDayIndex && controller.stageOverride != null) {
    return controller.stageOverride!;
  }
  final data = controller.weather;
  if (data == null) return StageId.cubierto;
  if (dayIndex == 0) {
    final today = data.daily.isNotEmpty ? data.daily.first : null;
    return resolveStage(
      weatherCode: data.current.weatherCode,
      isDay: data.current.isDay,
      localTimeIso: data.current.timeIso,
      sunriseIso: today?.sunriseIso,
      sunsetIso: today?.sunsetIso,
      windSpeed: data.current.windSpeed ?? 0,
      windGusts: data.current.windGusts ?? 0,
    );
  }
  if (dayIndex > 0 && dayIndex < data.daily.length) {
    return resolveDayStage(data.daily[dayIndex]);
  }
  return controller.activeStageId;
}

typedef _PosterMetricPair = ({
  String label1,
  String value1,
  String label2,
  String value2,
});

_PosterMetricPair _buildStageMetrics({
  required StageId stageId,
  required AppStrings strings,
  required String rainStr,
  required String windStr,
  required String gustStr,
  required String humStr,
  required VisibilityReading visibility,
  required String feelsLabel,
  required String feelsStr,
}) {
  switch (stageId) {
    case StageId.lluvia:
    case StageId.tormenta:
      return (
        label1: strings.isEn ? 'Rain' : 'Lluvia',
        value1: rainStr,
        label2: strings.wind,
        value2: windStr,
      );
    case StageId.nieve:
      return (
        label1: strings.precipitation,
        value1: rainStr,
        label2: feelsLabel,
        value2: feelsStr,
      );
    case StageId.viento:
      return (
        label1: strings.wind,
        value1: windStr,
        label2: strings.isEn ? 'Gusts' : 'Ráfagas',
        value2: gustStr,
      );
    case StageId.despejado:
      return (
        label1: strings.humidity,
        value1: humStr,
        label2: strings.visibility,
        value2: visibility.label,
      );
    case StageId.niebla:
      return (
        label1: strings.visibility,
        value1: visibility.detail,
        label2: strings.humidity,
        value2: humStr,
      );
    case StageId.amanecer:
    case StageId.parcial:
    case StageId.cubierto:
    case StageId.noche:
      return (
        label1: strings.wind,
        value1: windStr,
        label2: strings.humidity,
        value2: humStr,
      );
  }
}

/// Interactive full editorial hero poster used inside [PosterCarousel].
class PosterCard extends StatelessWidget {
  const PosterCard({
    super.key,
    required this.controller,
    required this.dayIndex,
    required this.onOpenCities,
    required this.onOpenCamera,
    required this.onSharePoster,
    this.onOpenSettings,
  });

  final WeatherController controller;
  final int dayIndex;
  final VoidCallback onOpenCities;
  final VoidCallback onOpenCamera;
  final VoidCallback onSharePoster;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final weather = controller.weather;
    if (controller.isLoading && weather == null) {
      return _PosterLoadingView(
        controller: controller,
        onOpenCities: onOpenCities,
      );
    }

    if (weather == null || weather.daily.isEmpty) {
      return _PosterLoadingView(
        controller: controller,
        onOpenCities: onOpenCities,
        isError: true,
      );
    }

    final safeIdx = dayIndex.clamp(0, weather.daily.length - 1);
    final stageId = _resolveStageForDay(controller, safeIdx);
    final stage = stageDefinitionFor(stageId);
    final lang = controller.resolvedLocale;
    final strings = controller.strings;
    final day = weather.daily[safeIdx];
    final dayMeta = localizedDayMeta(day, safeIdx, lang: lang);
    final isPreview =
        safeIdx == controller.selectedDayIndex && controller.stageOverride != null;
    final ink = ArenaTheme.posterInk(stageId);
    final inkMuted = ArenaTheme.posterInkMuted(stageId);
    final divider = ArenaTheme.posterDivider(stageId);

    return Semantics(
      container: true,
      label:
          '${safeIdx + 1} / ${weather.daily.length}: ${dayMeta.fullDayLabel} ${dayMeta.dateLabel}, ${stage.fullTitle(lang)}',
      child: ListenableBuilder(
        listenable: controller.sensors,
        builder: (context, _) {
          final px = controller.parallaxEnabled && !controller.motionPaused
              ? controller.sensors.state.parallaxX
              : 0.0;
          final py = controller.parallaxEnabled && !controller.motionPaused
              ? controller.sensors.state.parallaxY
              : 0.0;

          return DecoratedBox(
            decoration: const BoxDecoration(
              color: ArenaTheme.bgDark,
              border: Border(bottom: BorderSide(color: ArenaTheme.border)),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                AtmosphericScene(
                  stageId: stageId,
                  parallaxX: px,
                  parallaxY: py,
                  motionPaused: controller.motionPaused,
                ),
                SafeArea(
                  bottom: false,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isVeryCompactHeight = constraints.maxHeight < 560;
                      final isCompactHeight = constraints.maxHeight < 700;
                      final isNarrow = constraints.maxWidth < 430;
                      final compactMotion = constraints.maxWidth < 420;
                      final showTopSettings =
                          onOpenSettings != null && constraints.maxWidth >= 430;
                      final emblemSize = isVeryCompactHeight
                          ? 108.0
                          : (isCompactHeight
                              ? 124.0
                              : (isNarrow ? 150.0 : 172.0));
                      final titleFontSize = isVeryCompactHeight
                          ? 28.0
                          : (isCompactHeight
                              ? 33.0
                              : (isNarrow ? 36.0 : 42.0));
                      final tempFontSize = isVeryCompactHeight
                          ? 42.0
                          : (isCompactHeight
                              ? 48.0
                              : (isNarrow ? 54.0 : 62.0));
                      final hPad = isNarrow ? 16.0 : 24.0;
                      final vPadTop = isCompactHeight ? 10.0 : 12.0;
                      final vPadBottom = isCompactHeight ? 12.0 : 16.0;

                      return Padding(
                        padding: EdgeInsets.fromLTRB(
                          hPad,
                          vPadTop,
                          hPad,
                          vPadBottom,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _PosterTopChrome(
                              controller: controller,
                              stageId: stageId,
                              compactMotion: compactMotion,
                              onOpenCities: onOpenCities,
                              onOpenSettings:
                                  showTopSettings ? onOpenSettings : null,
                            ),
                            Expanded(
                              child: Center(
                                child: SingleChildScrollView(
                                  physics: const ClampingScrollPhysics(),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      SizedBox(
                                        height: isCompactHeight ? 6 : 14,
                                      ),
                                      Center(
                                        child: StageEmblem(
                                          stageId: stageId,
                                          size: emblemSize,
                                          motionPaused: controller.motionPaused,
                                          parallaxX: px,
                                          parallaxY: py,
                                        ),
                                      ),
                                      SizedBox(
                                        height: isCompactHeight ? 8 : 16,
                                      ),
                                      _PosterStageHeader(
                                        stage: stage,
                                        dayIndex: safeIdx,
                                        dayMeta: dayMeta,
                                        isPreview: isPreview,
                                        lang: lang,
                                        strings: strings,
                                        ink: ink,
                                        inkMuted: inkMuted,
                                        divider: divider,
                                        titleFontSize: titleFontSize,
                                        motionPaused: controller.motionPaused,
                                        hapticsEnabled:
                                            controller.hapticsEnabled,
                                        interactiveHex: true,
                                      ),
                                      SizedBox(
                                        height: isCompactHeight ? 8 : 16,
                                      ),
                                      _PosterReadoutBlock(
                                        weather: weather,
                                        day: day,
                                        dayIndex: safeIdx,
                                        stage: stage,
                                        unit: controller.unit,
                                        lang: lang,
                                        strings: strings,
                                        ink: ink,
                                        inkMuted: inkMuted,
                                        tempFontSize: tempFontSize,
                                      ),
                                      SizedBox(
                                        height: isCompactHeight ? 6 : 12,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            _PosterBottomActions(
                              stageId: stageId,
                              strings: strings,
                              hapticsEnabled: controller.hapticsEnabled,
                              onOpenCamera: onOpenCamera,
                              onSharePoster: onSharePoster,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Pure chrome-free editorial poster canvas ideal for `RepaintBoundary` PNG export.
class PosterShareCanvas extends StatelessWidget {
  const PosterShareCanvas({
    super.key,
    required this.controller,
    required this.dayIndex,
    this.showBrandFooter = true,
  });

  final WeatherController controller;
  final int dayIndex;
  final bool showBrandFooter;

  @override
  Widget build(BuildContext context) {
    final weather = controller.weather;
    if (weather == null || weather.daily.isEmpty) {
      return const ColoredBox(color: ArenaTheme.bgDark);
    }

    final safeIdx = dayIndex.clamp(0, weather.daily.length - 1);
    final stageId = _resolveStageForDay(controller, safeIdx);
    final stage = stageDefinitionFor(stageId);
    final lang = controller.resolvedLocale;
    final strings = controller.strings;
    final day = weather.daily[safeIdx];
    final dayMeta = localizedDayMeta(day, safeIdx, lang: lang);
    final isPreview =
        safeIdx == controller.selectedDayIndex && controller.stageOverride != null;
    final ink = ArenaTheme.posterInk(stageId);
    final inkMuted = ArenaTheme.posterInkMuted(stageId);
    final divider = ArenaTheme.posterDivider(stageId);

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: ArenaTheme.bgDark,
        border: Border.fromBorderSide(BorderSide(color: ArenaTheme.border)),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AtmosphericScene(
            stageId: stageId,
            motionPaused: true,
            showGrain: true,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            controller.location.name.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ArenaTheme.displayStyle(
                              size: 13,
                              weight: FontWeight.w800,
                              color: ink,
                              letterSpacing: 1.6,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatCoordsLabel(
                              controller.location.lat,
                              controller.location.lon,
                              lang: lang,
                            ),
                            style: ArenaTheme.bodyStyle(
                              size: 11,
                              color: inkMuted,
                              tabular: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MoodtimeIsotype(size: 26, color: ink),
                        const SizedBox(height: 4),
                        Text(
                          'MOODTIME',
                          style: ArenaTheme.displayStyle(
                            size: 8.5,
                            weight: FontWeight.w700,
                            color: ink,
                            letterSpacing: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Spacer(),
                Center(
                  child: StageEmblem(
                    stageId: stageId,
                    size: 184,
                    motionPaused: true,
                  ),
                ),
                const SizedBox(height: 22),
                _PosterStageHeader(
                  stage: stage,
                  dayIndex: safeIdx,
                  dayMeta: dayMeta,
                  isPreview: isPreview,
                  lang: lang,
                  strings: strings,
                  ink: ink,
                  inkMuted: inkMuted,
                  divider: divider,
                  titleFontSize: 44,
                  motionPaused: true,
                  hapticsEnabled: false,
                  interactiveHex: false,
                ),
                const SizedBox(height: 20),
                _PosterReadoutBlock(
                  weather: weather,
                  day: day,
                  dayIndex: safeIdx,
                  stage: stage,
                  unit: controller.unit,
                  lang: lang,
                  strings: strings,
                  ink: ink,
                  inkMuted: inkMuted,
                  tempFontSize: 64,
                ),
                const Spacer(),
                if (showBrandFooter)
                  Container(
                    padding: const EdgeInsets.only(top: 12),
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: divider)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          AppStrings.brandStudio.toUpperCase(),
                          style: ArenaTheme.bodyStyle(
                            size: 10,
                            weight: FontWeight.w600,
                            color: inkMuted,
                            letterSpacing: 1.0,
                          ),
                        ),
                        Text(
                          'brusan.ar/moodtime',
                          style: ArenaTheme.bodyStyle(
                            size: 10,
                            weight: FontWeight.w600,
                            color: ink,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PosterTopChrome extends StatelessWidget {
  const _PosterTopChrome({
    required this.controller,
    required this.stageId,
    required this.compactMotion,
    required this.onOpenCities,
    this.onOpenSettings,
  });

  final WeatherController controller;
  final StageId stageId;
  final bool compactMotion;
  final VoidCallback onOpenCities;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final ink = ArenaTheme.posterInk(stageId);
    final chipBg = ArenaTheme.posterChipBg(stageId);
    final chipBorder = ArenaTheme.posterChipBorder(stageId);
    final strings = controller.strings;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: _PosterGlassPill(
                  backgroundColor: chipBg,
                  borderColor: chipBorder,
                  semanticLabel:
                      '${strings.citiesTitle}: ${controller.location.name}',
                  onTap: () {
                    if (controller.hapticsEnabled) {
                      HapticFeedback.selectionClick();
                    }
                    onOpenCities();
                  },
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.location_on_outlined, size: 16, color: ink),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          controller.location.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ArenaTheme.bodyStyle(
                            size: 13,
                            weight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              _PosterCircleButton(
                icon: Icons.my_location_rounded,
                color: ink,
                backgroundColor: chipBg,
                borderColor: chipBorder,
                semanticLabel: strings.useGps,
                onTap: () {
                  if (controller.hapticsEnabled) {
                    HapticFeedback.selectionClick();
                  }
                  controller.detectGpsLocation();
                },
              ),
              const SizedBox(width: 6),
              if (compactMotion)
                _PosterCircleButton(
                  icon: controller.motionPaused
                      ? Icons.play_arrow_rounded
                      : Icons.pause_rounded,
                  color: ink,
                  backgroundColor: chipBg,
                  borderColor: chipBorder,
                  semanticLabel: controller.motionPaused
                      ? strings.resumeMotion
                      : strings.pauseMotion,
                  onTap: () {
                    if (controller.hapticsEnabled) {
                      HapticFeedback.selectionClick();
                    }
                    controller.toggleMotionPaused();
                  },
                )
              else
                _PosterGlassPill(
                  backgroundColor: chipBg,
                  borderColor: chipBorder,
                  semanticLabel: controller.motionPaused
                      ? strings.resumeMotion
                      : strings.pauseMotion,
                  onTap: () {
                    if (controller.hapticsEnabled) {
                      HapticFeedback.selectionClick();
                    }
                    controller.toggleMotionPaused();
                  },
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        controller.motionPaused
                            ? Icons.play_arrow_rounded
                            : Icons.pause_rounded,
                        size: 16,
                        color: ink,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        controller.motionPaused
                            ? (strings.isEn ? 'Play' : 'Animar')
                            : (strings.isEn ? 'Pause' : 'Pausar'),
                        style: ArenaTheme.bodyStyle(
                          size: 12,
                          weight: FontWeight.w600,
                          color: ink,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          button: true,
          label: 'Moodtime · ${strings.backToToday}',
          child: InkWell(
            onTap: () {
              if (controller.hapticsEnabled) {
                HapticFeedback.selectionClick();
              }
              controller.resetToToday();
            },
            customBorder: const StadiumBorder(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: ArenaTheme.minTapTarget,
                minHeight: ArenaTheme.minTapTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    MoodtimeIsotype(size: 24, color: ink),
                    const SizedBox(height: 2),
                    Text(
                      'MOODTIME',
                      style: ArenaTheme.displayStyle(
                        size: 8.5,
                        weight: FontWeight.w700,
                        color: ink,
                        letterSpacing: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (onOpenSettings != null) ...[
          const SizedBox(width: 4),
          _PosterCircleButton(
            icon: Icons.tune_rounded,
            color: ink,
            backgroundColor: chipBg,
            borderColor: chipBorder,
            semanticLabel: strings.settingsTitle,
            onTap: () {
              if (controller.hapticsEnabled) {
                HapticFeedback.selectionClick();
              }
              onOpenSettings!();
            },
          ),
        ],
      ],
    );
  }
}

class _PosterStageHeader extends StatelessWidget {
  const _PosterStageHeader({
    required this.stage,
    required this.dayIndex,
    required this.dayMeta,
    required this.isPreview,
    required this.lang,
    required this.strings,
    required this.ink,
    required this.inkMuted,
    required this.divider,
    required this.titleFontSize,
    required this.motionPaused,
    required this.hapticsEnabled,
    required this.interactiveHex,
  });

  final StageDefinition stage;
  final int dayIndex;
  final DayMeta dayMeta;
  final bool isPreview;
  final String lang;
  final AppStrings strings;
  final Color ink;
  final Color inkMuted;
  final Color divider;
  final double titleFontSize;
  final bool motionPaused;
  final bool hapticsEnabled;
  final bool interactiveHex;

  String _kickerText() {
    final upperDay = dayMeta.fullDayLabel.toUpperCase();
    final upperDate = dayMeta.dateLabel.toUpperCase();
    final previewTag = strings.isEn ? 'PREVIEW' : 'VISTA PREVIA';
    final liveTag = strings.isEn ? 'LIVE' : 'EN VIVO';

    if (dayIndex == 0) {
      if (isPreview) return '$upperDay · $previewTag';
      return upperDate.isNotEmpty ? '$upperDay · $upperDate' : '$upperDay · $liveTag';
    }
    if (isPreview) return '$upperDay · $previewTag';
    return upperDate.isNotEmpty ? '$upperDay · $upperDate' : upperDay;
  }

  @override
  Widget build(BuildContext context) {
    final shadows = ArenaTheme.posterTextShadows(stage.id);
    final showLiveDot = dayIndex == 0 && !isPreview;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              '${stage.index} /',
              style: ArenaTheme.displayStyle(
                size: titleFontSize * 0.50,
                weight: FontWeight.w700,
                color: ink.withValues(alpha: 0.85),
                letterSpacing: 0.9,
                tabular: true,
              ),
            ),
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showLiveDot) ...[
                    _LivePulseDot(
                      color: stage.isDarkInk
                          ? ArenaTheme.bgDark
                          : ArenaTheme.accent,
                      paused: motionPaused,
                    ),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      _kickerText(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ArenaTheme.bodyStyle(
                        size: 11.5,
                        weight: FontWeight.w700,
                        color: inkMuted,
                        letterSpacing: 1.5,
                        tabular: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '${stage.titleLine1(lang)}\n${stage.titleLine2(lang)}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: ArenaTheme.displayStyle(
            size: titleFontSize,
            weight: FontWeight.w900,
            color: ink,
            height: 0.94,
            letterSpacing: -1.4,
          ).copyWith(shadows: shadows),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: divider)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (interactiveHex)
                _HexCopyChip(
                  hex: stage.hex,
                  ink: ink,
                  inkMuted: inkMuted,
                  strings: strings,
                  hapticsEnabled: hapticsEnabled,
                )
              else
                Text(
                  stage.hex,
                  style: ArenaTheme.bodyStyle(
                    size: 13,
                    weight: FontWeight.w600,
                    color: inkMuted,
                    letterSpacing: 0.6,
                    tabular: true,
                  ),
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: ink,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    stage.contrast,
                    style: ArenaTheme.bodyStyle(
                      size: 13,
                      weight: FontWeight.w700,
                      color: ink,
                      letterSpacing: 0.5,
                      tabular: true,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HexCopyChip extends StatefulWidget {
  const _HexCopyChip({
    required this.hex,
    required this.ink,
    required this.inkMuted,
    required this.strings,
    required this.hapticsEnabled,
  });

  final String hex;
  final Color ink;
  final Color inkMuted;
  final AppStrings strings;
  final bool hapticsEnabled;

  @override
  State<_HexCopyChip> createState() => _HexCopyChipState();
}

class _HexCopyChipState extends State<_HexCopyChip> {
  bool _copied = false;
  Timer? _resetTimer;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.hex));
    if (widget.hapticsEnabled) {
      unawaited(HapticFeedback.selectionClick());
    }
    if (!mounted) return;
    setState(() => _copied = true);
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) {
        setState(() => _copied = false);
      }
    });
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = _copied ? widget.strings.copiedHex(widget.hex) : widget.hex;

    return Semantics(
      button: true,
      liveRegion: _copied,
      label: _copied ? label : '${widget.hex}, ${widget.strings.copyHex}',
      child: InkWell(
        onTap: _copy,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: ArenaTheme.bodyStyle(
                    size: 13,
                    weight: _copied ? FontWeight.w700 : FontWeight.w500,
                    color: _copied ? widget.ink : widget.inkMuted,
                    letterSpacing: 0.6,
                    tabular: true,
                  ),
                ),
                const SizedBox(width: 5),
                Icon(
                  _copied ? Icons.check_rounded : Icons.copy_rounded,
                  size: 13,
                  color: _copied ? widget.ink : widget.inkMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PosterReadoutBlock extends StatelessWidget {
  const _PosterReadoutBlock({
    required this.weather,
    required this.day,
    required this.dayIndex,
    required this.stage,
    required this.unit,
    required this.lang,
    required this.strings,
    required this.ink,
    required this.inkMuted,
    required this.tempFontSize,
  });

  final WeatherData weather;
  final DailyForecast day;
  final int dayIndex;
  final StageDefinition stage;
  final TempUnit unit;
  final String lang;
  final AppStrings strings;
  final Color ink;
  final Color inkMuted;
  final double tempFontSize;

  @override
  Widget build(BuildContext context) {
    final isToday = dayIndex == 0;
    final shadows = ArenaTheme.posterTextShadows(stage.id);

    final String conditionText;
    final _PosterMetricPair metrics;

    if (isToday) {
      final current = weather.current;
      final condLabel = describeWmoCode(
        current.weatherCode,
        isDay: current.isDay,
        lang: lang,
      );
      final clock = formatClockTime(current.timeIso);
      conditionText = '$condLabel · $clock h';

      final rainVal = current.precipProbability > 0
          ? current.precipProbability
          : day.precipProbMax;
      metrics = _buildStageMetrics(
        stageId: stage.id,
        strings: strings,
        rainStr: '$rainVal%',
        windStr: '${jsRound(current.windSpeed ?? 0)} km/h',
        gustStr: '${jsRound(current.windGusts ?? current.windSpeed ?? 0)} km/h',
        humStr: '${jsRound(current.humidity ?? 0)}%',
        visibility: formatVisibility(current.visibilityMeters, lang: lang),
        feelsLabel: strings.isEn ? 'Feels' : 'Térmica',
        feelsStr: formatTemp(current.feelsLike, unit: unit),
      );
    } else {
      conditionText = describeWmoCode(day.weatherCode, isDay: 1, lang: lang);
      final windMax = day.windMax;
      final gustMax = day.windGustsMax ?? day.windMax;
      final humAvg = day.humidityAvg;
      metrics = _buildStageMetrics(
        stageId: stage.id,
        strings: strings,
        rainStr: '${day.precipProbMax}%',
        windStr: windMax != null ? '${jsRound(windMax)} km/h' : '—',
        gustStr: gustMax != null ? '${jsRound(gustMax)} km/h' : '—',
        humStr: humAvg != null ? '$humAvg%' : '—',
        visibility: formatVisibility(day.visibilityMeters, lang: lang),
        feelsLabel: strings.isEn ? 'Max feels' : 'Máx. térmica',
        feelsStr: formatTemp(day.feelsLikeMax ?? day.tempMax, unit: unit),
      );
    }

    final Widget tempWidget;
    if (isToday) {
      tempWidget = Text(
        formatTemp(weather.current.temp, unit: unit),
        style: ArenaTheme.displayStyle(
          size: tempFontSize,
          weight: FontWeight.w900,
          color: ink,
          height: 0.96,
          letterSpacing: -2.0,
          tabular: true,
        ).copyWith(shadows: shadows),
      );
    } else {
      final maxStr = formatTemp(day.tempMax, unit: unit, includeUnit: false);
      final minStr = formatTemp(day.tempMin, unit: unit, includeUnit: true);
      tempWidget = Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: maxStr,
              style: ArenaTheme.displayStyle(
                size: tempFontSize * 0.86,
                weight: FontWeight.w900,
                color: ink,
                height: 0.96,
                letterSpacing: -1.6,
                tabular: true,
              ).copyWith(shadows: shadows),
            ),
            TextSpan(
              text: ' / $minStr',
              style: ArenaTheme.displayStyle(
                size: tempFontSize * 0.42,
                weight: FontWeight.w700,
                color: inkMuted,
                height: 1.0,
                tabular: true,
              ),
            ),
          ],
        ),
        maxLines: 1,
      );
    }

    final tempBlock = Column(
      crossAxisAlignment:
          stage.isSplitLayout ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        tempWidget,
        const SizedBox(height: 6),
        Text(
          conditionText,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: stage.isSplitLayout ? TextAlign.start : TextAlign.center,
          style: ArenaTheme.bodyStyle(
            size: 13.5,
            weight: FontWeight.w500,
            color: inkMuted,
          ),
        ),
      ],
    );

    final metricsBlock = Column(
      crossAxisAlignment:
          stage.isSplitLayout ? CrossAxisAlignment.end : CrossAxisAlignment.center,
      children: [
        _MetricLine(
          label: metrics.label1,
          value: metrics.value1,
          ink: ink,
          inkMuted: inkMuted,
        ),
        const SizedBox(height: 3),
        _MetricLine(
          label: metrics.label2,
          value: metrics.value2,
          ink: ink,
          inkMuted: inkMuted,
        ),
      ],
    );

    if (stage.isSplitLayout) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(flex: 3, child: tempBlock),
          const SizedBox(width: 12),
          Flexible(flex: 2, child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: metricsBlock,
          )),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        tempBlock,
        const SizedBox(height: 14),
        metricsBlock,
      ],
    );
  }
}

class _MetricLine extends StatelessWidget {
  const _MetricLine({
    required this.label,
    required this.value,
    required this.ink,
    required this.inkMuted,
  });

  final String label;
  final String value;
  final Color ink;
  final Color inkMuted;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label: ',
            style: ArenaTheme.bodyStyle(
              size: 13,
              weight: FontWeight.w400,
              color: inkMuted,
              tabular: true,
            ),
          ),
          TextSpan(
            text: value,
            style: ArenaTheme.bodyStyle(
              size: 13,
              weight: FontWeight.w700,
              color: ink,
              tabular: true,
            ),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _PosterBottomActions extends StatelessWidget {
  const _PosterBottomActions({
    required this.stageId,
    required this.strings,
    required this.hapticsEnabled,
    required this.onOpenCamera,
    required this.onSharePoster,
  });

  final StageId stageId;
  final AppStrings strings;
  final bool hapticsEnabled;
  final VoidCallback onOpenCamera;
  final VoidCallback onSharePoster;

  @override
  Widget build(BuildContext context) {
    final ink = ArenaTheme.posterInk(stageId);
    final chipBg = ArenaTheme.posterChipBg(stageId);
    final chipBorder = ArenaTheme.posterChipBorder(stageId);

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 8,
      children: [
        _PosterGlassPill(
          backgroundColor: chipBg,
          borderColor: chipBorder,
          semanticLabel: strings.skyCameraTitle,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          onTap: () {
            if (hapticsEnabled) HapticFeedback.selectionClick();
            onOpenCamera();
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.photo_camera_outlined, size: 16, color: ink),
              const SizedBox(width: 7),
              Text(
                strings.skyCameraTitle.toUpperCase(),
                style: ArenaTheme.bodyStyle(
                  size: 11.5,
                  weight: FontWeight.w700,
                  color: ink,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
        ),
        _PosterGlassPill(
          backgroundColor: chipBg,
          borderColor: chipBorder,
          semanticLabel: strings.share,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          onTap: () {
            if (hapticsEnabled) HapticFeedback.selectionClick();
            onSharePoster();
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.ios_share_rounded, size: 16, color: ink),
              const SizedBox(width: 7),
              Text(
                strings.share.toUpperCase(),
                style: ArenaTheme.bodyStyle(
                  size: 11.5,
                  weight: FontWeight.w700,
                  color: ink,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PosterGlassPill extends StatelessWidget {
  const _PosterGlassPill({
    required this.child,
    required this.backgroundColor,
    required this.borderColor,
    required this.onTap,
    required this.semanticLabel,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
  });

  final Widget child;
  final Color backgroundColor;
  final Color borderColor;
  final VoidCallback onTap;
  final String semanticLabel;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Material(
        color: backgroundColor,
        shape: StadiumBorder(side: BorderSide(color: borderColor)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: ArenaTheme.minTapTarget,
              minWidth: ArenaTheme.minTapTarget,
            ),
            child: Padding(
              padding: padding,
              child: Center(widthFactor: 1.0, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

class _PosterCircleButton extends StatelessWidget {
  const _PosterCircleButton({
    required this.icon,
    required this.color,
    required this.backgroundColor,
    required this.borderColor,
    required this.semanticLabel,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final Color backgroundColor;
  final Color borderColor;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Material(
        color: backgroundColor,
        shape: StadiumBorder(side: BorderSide(color: borderColor)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: ArenaTheme.minTapTarget,
            child: Icon(icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }
}

class _LivePulseDot extends StatefulWidget {
  const _LivePulseDot({
    required this.color,
    required this.paused,
  });

  final Color color;
  final bool paused;

  @override
  State<_LivePulseDot> createState() => _LivePulseDotState();
}

class _LivePulseDotState extends State<_LivePulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  bool _disableAnimations = false;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
      value: 0.7,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _disableAnimations = MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  @override
  void didUpdateWidget(covariant _LivePulseDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.paused != widget.paused) _sync();
  }

  void _sync() {
    if (widget.paused || _disableAnimations) {
      _pulse.stop();
      _pulse.value = 1.0;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1.0).animate(
        CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
      ),
      child: Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: 0.45),
              blurRadius: 6,
            ),
          ],
        ),
      ),
    );
  }
}

class _PosterLoadingView extends StatelessWidget {
  const _PosterLoadingView({
    required this.controller,
    required this.onOpenCities,
    this.isError = false,
  });

  final WeatherController controller;
  final VoidCallback onOpenCities;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final strings = controller.strings;
    final msg = isError
        ? (controller.banner?.message ?? strings.fetchErrorBanner)
        : strings.loadingWeather;

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: ArenaTheme.bgDark,
        gradient: RadialGradient(
          center: Alignment(0.0, -0.16),
          radius: 0.9,
          colors: [Color(0x14D4A359), Color(0x00121110)],
        ),
        border: Border(bottom: BorderSide(color: ArenaTheme.border)),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MoodtimeIsotype(size: 48, color: ArenaTheme.textLight),
              const SizedBox(height: 12),
              Text(
                'MOODTIME',
                style: ArenaTheme.displayStyle(
                  size: 13,
                  weight: FontWeight.w700,
                  color: ArenaTheme.textMuted,
                  letterSpacing: 3.2,
                ),
              ),
              const SizedBox(height: 22),
              if (!isError)
                const SizedBox.square(
                  dimension: 34,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: ArenaTheme.accent,
                    backgroundColor: Color(0x24F4F1EA),
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                msg,
                textAlign: TextAlign.center,
                style: ArenaTheme.bodyStyle(
                  size: 13.5,
                  color: ArenaTheme.textMuted,
                ),
              ),
              if (isError) ...[
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton(
                      onPressed: controller.refresh,
                      child: Text(strings.retry),
                    ),
                    OutlinedButton(
                      onPressed: onOpenCities,
                      child: Text(strings.citiesTitle),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
