/// Arena & Silicio v1.2 editorial forecast, quote, stage explorer, hourly
/// timeline, 7-day thermal range list, and 6-cell atmosphere telemetry grid.
library;

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/stage_engine.dart';
import '../engine/weather_normalizer.dart';
import '../models/stage.dart';
import '../services/weather_controller.dart';
import '../theme/arena_theme.dart';
import 'mini_weather_icon.dart';

/// Inline status banner for offline mode, fetch errors, or GPS guidance.
class StatusBannerView extends StatelessWidget {
  const StatusBannerView({
    super.key,
    required this.controller,
    this.onOpenCities,
  });

  final WeatherController controller;
  final VoidCallback? onOpenCities;

  @override
  Widget build(BuildContext context) {
    final banner = controller.banner;
    if (banner == null) return const SizedBox.shrink();

    final accentColor = switch (banner.tone) {
      BannerTone.error => ArenaTheme.error,
      BannerTone.warning => ArenaTheme.accent,
      BannerTone.ok => ArenaTheme.secondaryPeak,
      BannerTone.info => ArenaTheme.secondary,
    };

    VoidCallback? actionCallback;
    switch (banner.actionType) {
      case BannerAction.retry:
        actionCallback = controller.refresh;
      case BannerAction.openCities:
        actionCallback = onOpenCities;
      case BannerAction.requestGps:
        actionCallback = controller.detectGpsLocation;
      case BannerAction.none:
        actionCallback = null;
    }

    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: ArenaTheme.glassSurface,
          border: Border(
            top: const BorderSide(color: ArenaTheme.borderStrong),
            right: const BorderSide(color: ArenaTheme.borderStrong),
            bottom: const BorderSide(color: ArenaTheme.borderStrong),
            left: BorderSide(color: accentColor, width: 3),
          ),
          boxShadow: ArenaTheme.shadowPaperMd,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    banner.message,
                    style: ArenaTheme.bodyStyle(
                      size: 13.5,
                      color: ArenaTheme.textLight,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  label: controller.strings.close,
                  excludeSemantics: true,
                  child: InkWell(
                    onTap: controller.dismissBanner,
                    customBorder: const StadiumBorder(),
                    child: const SizedBox.square(
                      dimension: 36,
                      child: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: ArenaTheme.textMuted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (banner.actionLabel != null && actionCallback != null) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  onPressed: actionCallback,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: accentColor.withValues(alpha: 0.7)),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Text(banner.actionLabel!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Editorial brief mirroring `.brief-section` with stage tag & `Back to today` pill.
class EditorialBriefCard extends StatelessWidget {
  const EditorialBriefCard({
    super.key,
    required this.controller,
  });

  final WeatherController controller;

  @override
  Widget build(BuildContext context) {
    final weather = controller.weather;
    if (weather == null) return const SizedBox.shrink();

    final strings = controller.strings;
    final lang = controller.resolvedLocale;
    final stage = controller.activeStage;
    final dayIdx = controller.selectedDayIndex;
    final isPreview = !controller.isLiveStage;
    final selectedDay = controller.selectedDay;
    final showBackToToday = dayIdx > 0 || isPreview;

    final String eyebrow;
    final String updatedText;
    if (dayIdx == 0) {
      final liveText = strings.isEn ? 'LIVE' : 'EN VIVO';
      final previewText = strings.isEn ? 'PREVIEW' : 'VISTA PREVIA';
      final stageWord = strings.stageLabel.toUpperCase();
      eyebrow = '$stageWord ${stage.index} · ${isPreview ? previewText : liveText}';
      final clock = formatClockTime(weather.current.timeIso);
      final tz = weather.meta.timezoneAbbreviation.isNotEmpty
          ? weather.meta.timezoneAbbreviation
          : 'auto';
      updatedText = strings.isEn
          ? 'Local time $clock ($tz)'
          : 'Hora local $clock ($tz)';
    } else if (selectedDay != null) {
      final meta = localizedDayMeta(selectedDay, dayIdx, lang: lang);
      final dayUpper = meta.fullDayLabel.toUpperCase();
      final dateUpper = meta.dateLabel.toUpperCase();
      final stageWord = strings.stageLabel.toUpperCase();
      eyebrow = isPreview
          ? '$stageWord ${stage.index} · $dayUpper · ${strings.isEn ? 'PREVIEW' : 'VISTA PREVIA'}'
          : '$stageWord ${stage.index} · $dayUpper${dateUpper.isNotEmpty ? ' · $dateUpper' : ''}';
      updatedText = strings.isEn
          ? 'Forecast · ${meta.dateLabel}'
          : 'Pronóstico · ${meta.dateLabel}';
    } else {
      eyebrow = '${strings.stageLabel.toUpperCase()} ${stage.index}';
      updatedText = '';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: ArenaTheme.accent,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(color: ArenaTheme.accentGlow, blurRadius: 8),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    eyebrow,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ArenaTheme.bodyStyle(
                      size: 12,
                      weight: FontWeight.w700,
                      color: ArenaTheme.accent,
                      letterSpacing: 1.4,
                      tabular: true,
                    ),
                  ),
                ),
              ],
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                if (updatedText.isNotEmpty)
                  Text(
                    updatedText,
                    style: ArenaTheme.bodyStyle(
                      size: 12,
                      color: ArenaTheme.textDim,
                      tabular: true,
                    ),
                  ),
                if (showBackToToday)
                  Semantics(
                    button: true,
                    label: strings.backToToday,
                    excludeSemantics: true,
                    child: Material(
                      color: ArenaTheme.accent.withValues(alpha: 0.14),
                      shape: const StadiumBorder(
                        side: BorderSide(color: ArenaTheme.borderAccent),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          if (controller.hapticsEnabled) {
                            HapticFeedback.selectionClick();
                          }
                          controller.resetToToday();
                        },
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 36),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: ArenaTheme.accent,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  strings.backToToday.toUpperCase(),
                                  style: ArenaTheme.bodyStyle(
                                    size: 11,
                                    weight: FontWeight.w700,
                                    color: ArenaTheme.textLight,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          controller.editorialBrief,
          style: ArenaTheme.bodyStyle(
            size: 17,
            weight: FontWeight.w300,
            color: ArenaTheme.textLight,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

/// Shared BRUSAN daily quote card with gold left rule and cobalt attribution.
class DailyQuoteCard extends StatelessWidget {
  const DailyQuoteCard({
    super.key,
    required this.controller,
  });

  final WeatherController controller;

  @override
  Widget build(BuildContext context) {
    final strings = controller.strings;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: const BoxDecoration(
        color: ArenaTheme.glassSurface,
        border: Border(
          top: BorderSide(color: ArenaTheme.border),
          right: BorderSide(color: ArenaTheme.border),
          bottom: BorderSide(color: ArenaTheme.border),
          left: BorderSide(color: ArenaTheme.accent, width: 2),
        ),
        boxShadow: ArenaTheme.shadowPaperMd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.dailyQuoteHeading.toUpperCase(),
            style: ArenaTheme.bodyStyle(
              size: 11,
              weight: FontWeight.w700,
              color: ArenaTheme.accent,
              letterSpacing: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '“${controller.quoteText}”',
            style: ArenaTheme.displayStyle(
              size: 18,
              weight: FontWeight.w700,
              color: ArenaTheme.textLight,
              height: 1.28,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            controller.quoteAuthor.toUpperCase(),
            style: ArenaTheme.bodyStyle(
              size: 11.5,
              weight: FontWeight.w600,
              color: ArenaTheme.secondary,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Horizontal scrollable explorer bar for Live + all 10 atmospheric stages.
class StageExplorerBar extends StatelessWidget {
  const StageExplorerBar({
    super.key,
    required this.controller,
  });

  final WeatherController controller;

  @override
  Widget build(BuildContext context) {
    final strings = controller.strings;
    final lang = controller.resolvedLocale;
    final override = controller.stageOverride;
    final activeStage = controller.activeStage;

    final String hintText;
    if (override != null) {
      hintText = strings.isEn
          ? 'Preview: Stage ${activeStage.index} (${activeStage.shortLabel(lang)})'
          : 'Vista previa: Etapa ${activeStage.index} (${activeStage.shortLabel(lang)})';
    } else if (controller.selectedDayIndex > 0 && controller.selectedDay != null) {
      final meta = localizedDayMeta(
        controller.selectedDay!,
        controller.selectedDayIndex,
        lang: lang,
      );
      hintText = strings.isEn
          ? 'Synced to ${meta.fullDayLabel}'
          : 'Sincronizado a ${meta.fullDayLabel}';
    } else {
      hintText = strings.isEn
          ? 'Synced to live weather'
          : 'Sincronizado al clima real';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: ArenaTheme.glassSurface,
        border: Border.fromBorderSide(BorderSide(color: ArenaTheme.border)),
        boxShadow: ArenaTheme.shadowPaperMd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                strings.stagesTitle.toUpperCase(),
                style: ArenaTheme.bodyStyle(
                  size: 11.5,
                  weight: FontWeight.w700,
                  color: ArenaTheme.textDim,
                  letterSpacing: 1.5,
                ),
              ),
              Text(
                hintText,
                style: ArenaTheme.bodyStyle(
                  size: 12,
                  color: ArenaTheme.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _StagePillChip(
                  label: strings.live,
                  selected: override == null,
                  onTap: () {
                    if (controller.hapticsEnabled) {
                      HapticFeedback.selectionClick();
                    }
                    controller.setStageOverride(null);
                  },
                ),
                const SizedBox(width: 8),
                ...kStagesOrder.map((id) {
                  final stage = stageDefinitionFor(id);
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _StagePillChip(
                      label: '${stage.index} · ${stage.shortLabel(lang)}',
                      selected: override == id,
                      onTap: () {
                        if (controller.hapticsEnabled) {
                          HapticFeedback.selectionClick();
                        }
                        controller.setStageOverride(id);
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StagePillChip extends StatelessWidget {
  const _StagePillChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected
            ? ArenaTheme.accent.withValues(alpha: 0.16)
            : const Color(0x8C121110),
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? ArenaTheme.accent : ArenaTheme.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                widthFactor: 1.0,
                child: Text(
                  label,
                  style: ArenaTheme.bodyStyle(
                    size: 13,
                    weight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected
                        ? ArenaTheme.textLight
                        : ArenaTheme.textMuted,
                    tabular: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 24-hour horizontal scrolling forecast strip with prev/next arrow controls.
class HourlyTimelineSection extends StatefulWidget {
  const HourlyTimelineSection({
    super.key,
    required this.controller,
  });

  final WeatherController controller;

  @override
  State<HourlyTimelineSection> createState() => _HourlyTimelineSectionState();
}

class _HourlyTimelineSectionState extends State<HourlyTimelineSection> {
  final ScrollController _scrollController = ScrollController();
  bool _canScrollBack = false;
  bool _canScrollForward = true;
  int _lastDayIndex = 0;

  @override
  void initState() {
    super.initState();
    _lastDayIndex = widget.controller.selectedDayIndex;
    _scrollController.addListener(_updateScrollBounds);
    widget.controller.addListener(_onControllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollBounds());
  }

  void _onControllerChanged() {
    final dayIdx = widget.controller.selectedDayIndex;
    if (dayIdx != _lastDayIndex) {
      _lastDayIndex = dayIdx;
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollBounds());
    }
  }

  void _updateScrollBounds() {
    if (!mounted || !_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final back = pos.pixels > 2;
    final forward = pos.pixels < pos.maxScrollExtent - 2;
    if (back != _canScrollBack || forward != _canScrollForward) {
      setState(() {
        _canScrollBack = back;
        _canScrollForward = forward;
      });
    }
  }

  void _scrollBy(double delta) {
    if (!_scrollController.hasClients) return;
    final target = (_scrollController.offset + delta).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    unawaited(
      _scrollController.animateTo(
        target,
        duration: widget.controller.motionPaused
            ? Duration.zero
            : const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _scrollController.removeListener(_updateScrollBounds);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final weather = widget.controller.weather;
    if (weather == null) return const SizedBox.shrink();

    final strings = widget.controller.strings;
    final lang = controllerLang(widget.controller);
    final dayIdx = widget.controller.selectedDayIndex;
    final day = widget.controller.selectedDay;
    final items = dayIdx == 0 ? weather.hourly : (day?.hourly ?? const []);

    final String headingPrefix;
    final String headingAccent;
    final String metaText;
    if (dayIdx == 0) {
      headingPrefix = strings.isEn ? 'Next ' : 'Próximas ';
      headingAccent = strings.isEn ? '24 hours' : '24 horas';
      metaText = strings.isEn
          ? 'Next ${items.length}h'
          : 'Próximas ${items.length}h';
    } else if (day != null) {
      final meta = localizedDayMeta(day, dayIdx, lang: lang);
      headingPrefix = strings.isEn ? 'Hours for ' : 'Horas de ';
      headingAccent = meta.fullDayLabel.toLowerCase();
      metaText = '${meta.dateLabel} · ${items.length}h';
    } else {
      headingPrefix = '';
      headingAccent = strings.hourlyHeading;
      metaText = '';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: headingPrefix,
                      style: ArenaTheme.displayStyle(
                        size: 22,
                        weight: FontWeight.w400,
                        color: ArenaTheme.textLight,
                        letterSpacing: -0.4,
                      ),
                    ),
                    TextSpan(
                      text: headingAccent,
                      style: ArenaTheme.displayStyle(
                        size: 22,
                        weight: FontWeight.w800,
                        color: ArenaTheme.accent,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (metaText.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                metaText,
                style: ArenaTheme.bodyStyle(
                  size: 12,
                  color: ArenaTheme.textDim,
                  tabular: true,
                ),
              ),
            ],
            const SizedBox(width: 8),
            _SectionArrowButton(
              icon: Icons.chevron_left_rounded,
              semanticLabel: strings.scrollEarlier,
              enabled: _canScrollBack,
              onTap: () => _scrollBy(-240),
            ),
            const SizedBox(width: 6),
            _SectionArrowButton(
              icon: Icons.chevron_right_rounded,
              semanticLabel: strings.scrollLater,
              enabled: _canScrollForward,
              onTap: () => _scrollBy(240),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          height: 132,
          decoration: const BoxDecoration(
            color: ArenaTheme.glassSurface,
            border: Border.fromBorderSide(BorderSide(color: ArenaTheme.border)),
            boxShadow: ArenaTheme.shadowPaperMd,
          ),
          child: items.isEmpty
              ? Center(
                  child: Text(
                    strings.noData,
                    style: ArenaTheme.bodyStyle(
                      size: 13,
                      color: ArenaTheme.textDim,
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  itemCount: items.length,
                  itemBuilder: (context, idx) {
                    final h = items[idx];
                    final isLast = idx == items.length - 1;
                    final tempStr = formatTemp(
                      h.temp,
                      unit: widget.controller.unit,
                      includeUnit: false,
                    );
                    final cond = describeWmoCode(
                      h.weatherCode,
                      isDay: h.isDay,
                      lang: lang,
                    );
                    return Semantics(
                      label:
                          '${h.displayHourLabel(lang)}, $cond, $tempStr, ${h.precipProb}%',
                      excludeSemantics: true,
                      child: Container(
                        width: 78,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 14,
                        ),
                        decoration: BoxDecoration(
                          color: h.isNow
                              ? ArenaTheme.accent.withValues(alpha: 0.10)
                              : Colors.transparent,
                          border: Border(
                            right: isLast
                                ? BorderSide.none
                                : const BorderSide(color: ArenaTheme.border),
                            bottom: h.isNow
                                ? const BorderSide(
                                    color: ArenaTheme.accent,
                                    width: 2,
                                  )
                                : BorderSide.none,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              h.displayHourLabel(lang),
                              maxLines: 1,
                              style: ArenaTheme.bodyStyle(
                                size: 12,
                                weight: FontWeight.w600,
                                color: h.isNow
                                    ? ArenaTheme.accent
                                    : ArenaTheme.textMuted,
                                tabular: true,
                              ),
                            ),
                            MiniWeatherIcon(
                              weatherCode: h.weatherCode,
                              isDay: h.isDay,
                              size: 21,
                              color: h.isNow
                                  ? ArenaTheme.accent
                                  : ArenaTheme.textLight,
                            ),
                            Text(
                              tempStr,
                              style: ArenaTheme.displayStyle(
                                size: 17,
                                weight: FontWeight.w700,
                                color: ArenaTheme.textLight,
                                tabular: true,
                              ),
                            ),
                            Text(
                              h.precipProb > 0 ? '${h.precipProb}%' : '',
                              style: ArenaTheme.bodyStyle(
                                size: 11.5,
                                weight: FontWeight.w600,
                                color: ArenaTheme.secondaryPeak,
                                tabular: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  String controllerLang(WeatherController c) => c.resolvedLocale;
}

class _SectionArrowButton extends StatelessWidget {
  const _SectionArrowButton({
    required this.icon,
    required this.semanticLabel,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: semanticLabel,
      excludeSemantics: true,
      child: Material(
        color: enabled ? ArenaTheme.glassPillBg : Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(
            color: enabled
                ? ArenaTheme.textLight.withValues(alpha: 0.14)
                : ArenaTheme.border,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: SizedBox.square(
            dimension: ArenaTheme.minTapTarget,
            child: Icon(
              icon,
              size: 20,
              color: enabled
                  ? ArenaTheme.textLight
                  : ArenaTheme.textDim.withValues(alpha: 0.35),
            ),
          ),
        ),
      ),
    );
  }
}

/// 7-day editorial forecast list with proportional thermal range bars.
class DailyForecastSection extends StatelessWidget {
  const DailyForecastSection({
    super.key,
    required this.controller,
    this.onDaySelected,
  });

  final WeatherController controller;
  final ValueChanged<int>? onDaySelected;

  @override
  Widget build(BuildContext context) {
    final weather = controller.weather;
    if (weather == null || weather.daily.isEmpty) {
      return const SizedBox.shrink();
    }

    final strings = controller.strings;
    final lang = controller.resolvedLocale;
    final span = (weather.weekMax - weather.weekMin).abs() < 0.01
        ? 1.0
        : (weather.weekMax - weather.weekMin);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: strings.isEn ? '7-day ' : 'Pronóstico ',
                style: ArenaTheme.displayStyle(
                  size: 22,
                  weight: FontWeight.w400,
                  color: ArenaTheme.textLight,
                  letterSpacing: -0.4,
                ),
              ),
              TextSpan(
                text: strings.isEn ? 'forecast' : '7 días',
                style: ArenaTheme.displayStyle(
                  size: 22,
                  weight: FontWeight.w800,
                  color: ArenaTheme.accent,
                  letterSpacing: -0.4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: const BoxDecoration(
            color: ArenaTheme.glassSurface,
            border: Border.fromBorderSide(BorderSide(color: ArenaTheme.border)),
            boxShadow: ArenaTheme.shadowPaperMd,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final showCondition = constraints.maxWidth >= 460;
              return Column(
                children: List.generate(weather.daily.length, (idx) {
                  final day = weather.daily[idx];
                  final selected = idx == controller.selectedDayIndex;
                  final isLast = idx == weather.daily.length - 1;
                  final meta = localizedDayMeta(day, idx, lang: lang);
                  final cond = describeWmoCode(
                    day.weatherCode,
                    isDay: 1,
                    lang: lang,
                  );
                  final minC = day.tempMin ?? weather.weekMin;
                  final maxC = day.tempMax ?? weather.weekMax;
                  final startFrac =
                      ((minC - weather.weekMin) / span).clamp(0.0, 0.92);
                  final widthFrac =
                      ((maxC - minC) / span).clamp(0.08, 1.0 - startFrac);

                  return Semantics(
                    button: true,
                    selected: selected,
                    label:
                        '${meta.fullDayLabel} ${meta.dateLabel}, $cond, ${strings.minTemp} ${formatTemp(day.tempMin, unit: controller.unit)}, ${strings.maxTemp} ${formatTemp(day.tempMax, unit: controller.unit)}',
                    excludeSemantics: true,
                    child: Material(
                      color: selected
                          ? ArenaTheme.accent.withValues(alpha: 0.09)
                          : Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          if (controller.hapticsEnabled) {
                            HapticFeedback.selectionClick();
                          }
                          controller.selectDay(idx);
                          onDaySelected?.call(idx);
                        },
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: ArenaTheme.minTapTarget + 12,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            border: Border(
                              left: BorderSide(
                                color: selected
                                    ? ArenaTheme.accent
                                    : Colors.transparent,
                                width: 2,
                              ),
                              bottom: isLast
                                  ? BorderSide.none
                                  : const BorderSide(color: ArenaTheme.border),
                            ),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 88,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      meta.dayLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: ArenaTheme.displayStyle(
                                        size: 15,
                                        weight: FontWeight.w700,
                                        color: selected
                                            ? ArenaTheme.accent
                                            : ArenaTheme.textLight,
                                      ),
                                    ),
                                    Text(
                                      meta.dateLabel,
                                      maxLines: 1,
                                      style: ArenaTheme.bodyStyle(
                                        size: 12,
                                        color: ArenaTheme.textDim,
                                        tabular: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              MiniWeatherIcon(
                                weatherCode: day.weatherCode,
                                isDay: 1,
                                size: 20,
                                color: selected
                                    ? ArenaTheme.accent
                                    : ArenaTheme.textLight,
                              ),
                              if (showCondition) ...[
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    cond,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: ArenaTheme.bodyStyle(
                                      size: 13.5,
                                      color: ArenaTheme.textMuted,
                                    ),
                                  ),
                                ),
                              ] else
                                const SizedBox(width: 14),
                              if (!showCondition)
                                Expanded(
                                  child: _ThermalRangeBarRow(
                                    minLabel: formatTemp(
                                      day.tempMin,
                                      unit: controller.unit,
                                      includeUnit: false,
                                    ),
                                    maxLabel: formatTemp(
                                      day.tempMax,
                                      unit: controller.unit,
                                      includeUnit: false,
                                    ),
                                    startFrac: startFrac,
                                    widthFrac: widthFrac,
                                  ),
                                )
                              else
                                SizedBox(
                                  width: 184,
                                  child: _ThermalRangeBarRow(
                                    minLabel: formatTemp(
                                      day.tempMin,
                                      unit: controller.unit,
                                      includeUnit: false,
                                    ),
                                    maxLabel: formatTemp(
                                      day.tempMax,
                                      unit: controller.unit,
                                      includeUnit: false,
                                    ),
                                    startFrac: startFrac,
                                    widthFrac: widthFrac,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ThermalRangeBarRow extends StatelessWidget {
  const _ThermalRangeBarRow({
    required this.minLabel,
    required this.maxLabel,
    required this.startFrac,
    required this.widthFrac,
  });

  final String minLabel;
  final String maxLabel;
  final double startFrac;
  final double widthFrac;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 34,
          child: Text(
            minLabel,
            textAlign: TextAlign.end,
            style: ArenaTheme.bodyStyle(
              size: 13.5,
              color: ArenaTheme.textDim,
              tabular: true,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: SizedBox(
            height: 4,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final totalW = constraints.maxWidth;
                final left = totalW * startFrac;
                final width = (totalW * widthFrac).clamp(4.0, totalW);
                return Stack(
                  children: [
                    Positioned.fill(
                      child: ColoredBox(
                        color: ArenaTheme.textLight.withValues(alpha: 0.10),
                      ),
                    ),
                    Positioned(
                      left: left,
                      width: width,
                      top: 0,
                      bottom: 0,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [ArenaTheme.secondary, ArenaTheme.accent],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 36,
          child: Text(
            maxLabel,
            textAlign: TextAlign.end,
            style: ArenaTheme.displayStyle(
              size: 15,
              weight: FontWeight.w700,
              color: ArenaTheme.textLight,
              tabular: true,
            ),
          ),
        ),
      ],
    );
  }
}

/// Responsive 6-cell atmospheric telemetry grid (2-col phone / 3-col tablet).
class AtmosphereGridSection extends StatelessWidget {
  const AtmosphereGridSection({
    super.key,
    required this.controller,
  });

  final WeatherController controller;

  @override
  Widget build(BuildContext context) {
    final weather = controller.weather;
    if (weather == null) return const SizedBox.shrink();

    final strings = controller.strings;
    final lang = controller.resolvedLocale;
    final loc = controller.location;
    final dayIdx = controller.selectedDayIndex;
    final day = controller.selectedDay;
    final isToday = dayIdx == 0 || day == null;

    final coordsLabel = formatCoordsLabel(loc.lat, loc.lon, lang: lang);
    final String headerMeta;
    final List<_TelemetryCellData> cells;

    if (isToday) {
      final current = weather.current;
      final rainVal = current.precipProbability > 0
          ? current.precipProbability
          : (day?.precipProbMax ?? 0);
      final vis = formatVisibility(current.visibilityMeters, lang: lang);
      final uv = formatUvLevel(current.uvIndex, lang: lang);
      final rise = formatClockTime(day?.sunriseIso);
      final set = formatClockTime(day?.sunsetIso);
      final gusts = jsRound(current.windGusts ?? current.windSpeed ?? 0);

      headerMeta = coordsLabel;
      cells = [
        _TelemetryCellData(
          label: strings.feelsLike.toUpperCase(),
          value: formatTemp(current.feelsLike, unit: controller.unit),
          detail: day != null
              ? '${strings.minTemp} ${formatTemp(day.tempMin, unit: controller.unit)} · ${strings.maxTemp} ${formatTemp(day.tempMax, unit: controller.unit)}'
              : describeWmoCode(
                  current.weatherCode,
                  isDay: current.isDay,
                  lang: lang,
                ),
        ),
        _TelemetryCellData(
          label: strings.wind.toUpperCase(),
          value:
              '${jsRound(current.windSpeed ?? 0)} km/h ${formatWindDir(current.windDirection, lang: lang)}',
          detail: strings.gustsLabel(gusts),
        ),
        _TelemetryCellData(
          label: strings.humidity.toUpperCase(),
          value: '${jsRound(current.humidity ?? 0)}%',
          detail:
              '${strings.cloudCover} ${jsRound(current.cloudCover ?? 0)}% · ${strings.isEn ? 'Rain' : 'Lluvia'} $rainVal%',
        ),
        _TelemetryCellData(
          label: strings.uvIndex.toUpperCase(),
          value: '${uv.value} · ${uv.label}',
          detail: day?.uvMax != null
              ? (strings.isEn
                  ? 'Daily peak UV ${jsRound(day!.uvMax!)}'
                  : 'Pico diario UV ${jsRound(day!.uvMax!)}')
              : strings.noData,
        ),
        _TelemetryCellData(
          label: strings.visibility.toUpperCase(),
          value: vis.label,
          detail: strings.isEn ? 'Range ${vis.detail}' : 'Alcance ${vis.detail}',
        ),
        _TelemetryCellData(
          label: strings.solarCycle.toUpperCase(),
          value: '$rise / $set',
          detail:
              '${strings.pressure} ${jsRound(current.pressure ?? 0)} hPa',
        ),
      ];
    } else {
      final meta = localizedDayMeta(day, dayIdx, lang: lang);
      headerMeta = '${meta.fullDayLabel} ${meta.dateLabel} · $coordsLabel';
      final feelsMin = day.feelsLikeMin ?? day.tempMin;
      final feelsMax = day.feelsLikeMax ?? day.tempMax;
      final minStr = formatTemp(feelsMin, unit: controller.unit, includeUnit: false);
      final maxStr = formatTemp(feelsMax, unit: controller.unit);
      final windDir = formatWindDir(day.windDirection, lang: lang);
      final windStr = day.windMax != null
          ? '${jsRound(day.windMax!)} km/h${windDir != '—' ? ' $windDir' : ''}'
          : '—';
      final gustVal = day.windGustsMax ?? day.windMax;
      final uv = formatUvLevel(day.uvMax, lang: lang);
      final vis = formatVisibility(day.visibilityMeters, lang: lang);
      final rise = formatClockTime(day.sunriseIso);
      final set = formatClockTime(day.sunsetIso);
      final cloudPart = day.cloudCoverAvg != null
          ? '${strings.cloudCover} ${day.cloudCoverAvg}%'
          : (strings.isEn ? 'Daily average' : 'Promedio diario');
      final precipPart = day.precipSum >= 0.1
          ? ' · ${day.precipSum.toStringAsFixed(1)} mm'
          : '';

      cells = [
        _TelemetryCellData(
          label: strings.feelsLike.toUpperCase(),
          value: '$minStr / $maxStr',
          detail:
              '${strings.minTemp} ${formatTemp(day.tempMin, unit: controller.unit)} · ${strings.maxTemp} ${formatTemp(day.tempMax, unit: controller.unit)}',
        ),
        _TelemetryCellData(
          label: strings.wind.toUpperCase(),
          value: windStr,
          detail: gustVal != null
              ? strings.gustsLabel(jsRound(gustVal))
              : strings.noData,
        ),
        _TelemetryCellData(
          label: strings.humidity.toUpperCase(),
          value: day.humidityAvg != null ? '${day.humidityAvg}%' : '—',
          detail:
              '$cloudPart · ${strings.isEn ? 'Rain' : 'Lluvia'} ${day.precipProbMax}%$precipPart',
        ),
        _TelemetryCellData(
          label: strings.uvIndex.toUpperCase(),
          value: '${uv.value} · ${uv.label}',
          detail: day.uvMax != null
              ? (strings.isEn
                  ? 'Daily peak UV ${jsRound(day.uvMax!)}'
                  : 'Pico diario UV ${jsRound(day.uvMax!)}')
              : strings.noData,
        ),
        _TelemetryCellData(
          label: strings.visibility.toUpperCase(),
          value: vis.label,
          detail: vis.detail != strings.noData
              ? (strings.isEn ? 'Range ${vis.detail}' : 'Alcance ${vis.detail}')
              : strings.noData,
        ),
        _TelemetryCellData(
          label: strings.solarCycle.toUpperCase(),
          value: '$rise / $set',
          detail: day.pressureAvg != null
              ? '${strings.pressure} ${day.pressureAvg} hPa'
              : strings.solarCycle,
        ),
      ];
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: strings.isEn ? 'Atmospheric ' : 'Telemetría ',
                    style: ArenaTheme.displayStyle(
                      size: 22,
                      weight: FontWeight.w400,
                      color: ArenaTheme.textLight,
                      letterSpacing: -0.4,
                    ),
                  ),
                  TextSpan(
                    text: strings.isEn ? 'telemetry' : 'atmosférica',
                    style: ArenaTheme.displayStyle(
                      size: 22,
                      weight: FontWeight.w800,
                      color: ArenaTheme.accent,
                      letterSpacing: -0.4,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              headerMeta,
              style: ArenaTheme.bodyStyle(
                size: 12,
                color: ArenaTheme.textDim,
                tabular: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final columns = width >= 680 ? 3 : (width >= 300 ? 2 : 1);
            const spacing = 10.0;
            final cellWidth =
                (width - spacing * (columns - 1)) / columns;

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: cells.map((cell) {
                return SizedBox(
                  width: cellWidth,
                  child: _TelemetryCell(data: cell),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

class _TelemetryCellData {
  const _TelemetryCellData({
    required this.label,
    required this.value,
    required this.detail,
  });

  final String label;
  final String value;
  final String detail;
}

class _TelemetryCell extends StatelessWidget {
  const _TelemetryCell({required this.data});

  final _TelemetryCellData data;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 112),
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: ArenaTheme.glassSurface,
        border: Border.fromBorderSide(BorderSide(color: ArenaTheme.border)),
        boxShadow: ArenaTheme.shadowPaperMd,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            data.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: ArenaTheme.bodyStyle(
              size: 11,
              weight: FontWeight.w700,
              color: ArenaTheme.accent,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              data.value,
              maxLines: 1,
              style: ArenaTheme.displayStyle(
                size: 22,
                weight: FontWeight.w700,
                color: ArenaTheme.textLight,
                height: 1.15,
                tabular: true,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            data.detail,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ArenaTheme.bodyStyle(
              size: 12.5,
              color: ArenaTheme.textMuted,
              tabular: true,
            ),
          ),
        ],
      ),
    );
  }
}
