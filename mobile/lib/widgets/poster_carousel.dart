/// Swipeable 7-day poster carousel synchronized bidirectionally with
/// [WeatherController.selectedDayIndex], plus day navigation chrome.
library;

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/weather_normalizer.dart';
import '../services/weather_controller.dart';
import '../theme/arena_theme.dart';
import 'poster_card.dart';

class PosterCarousel extends StatefulWidget {
  const PosterCarousel({
    super.key,
    required this.controller,
    required this.onOpenCities,
    required this.onOpenCamera,
    required this.onSharePoster,
    this.onOpenSettings,
    this.height,
  });

  final WeatherController controller;
  final VoidCallback onOpenCities;
  final VoidCallback onOpenCamera;
  final VoidCallback onSharePoster;
  final VoidCallback? onOpenSettings;
  final double? height;

  @override
  State<PosterCarousel> createState() => _PosterCarouselState();
}

class _PosterCarouselState extends State<PosterCarousel> {
  late final PageController _pageController;
  int _lastDayIndex = 0;
  bool _isAnimatingProgrammatically = false;

  @override
  void initState() {
    super.initState();
    _lastDayIndex = widget.controller.selectedDayIndex;
    _pageController = PageController(initialPage: _lastDayIndex);
    widget.controller.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(covariant PosterCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChanged);
      widget.controller.addListener(_handleControllerChanged);
      _lastDayIndex = widget.controller.selectedDayIndex;
      _syncPageToController(animate: false);
    }
  }

  void _handleControllerChanged() {
    final target = widget.controller.selectedDayIndex;
    if (target != _lastDayIndex) {
      _lastDayIndex = target;
      _syncPageToController(animate: !widget.controller.motionPaused);
    }
  }

  void _syncPageToController({required bool animate}) {
    if (!_pageController.hasClients) return;
    final count = widget.controller.weather?.daily.length ?? 0;
    if (count == 0) return;
    final clamped = _lastDayIndex.clamp(0, count - 1);
    final currentPage = _pageController.page?.round() ?? clamped;
    if (currentPage == clamped) return;

    if (!animate) {
      _pageController.jumpToPage(clamped);
      return;
    }

    _isAnimatingProgrammatically = true;
    unawaited(
      _pageController
          .animateToPage(
            clamped,
            duration: const Duration(milliseconds: 360),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
        _isAnimatingProgrammatically = false;
      }),
    );
  }

  void _handlePageChanged(int index) {
    if (_isAnimatingProgrammatically) return;
    if (index == widget.controller.selectedDayIndex) return;
    _lastDayIndex = index;
    if (widget.controller.hapticsEnabled) {
      unawaited(HapticFeedback.selectionClick());
    }
    widget.controller.selectDay(index);
  }

  void _goToDay(int index) {
    final count = widget.controller.weather?.daily.length ?? 0;
    if (count == 0) return;
    final clamped = index.clamp(0, count - 1);
    if (clamped == widget.controller.selectedDayIndex) return;
    if (widget.controller.hapticsEnabled) {
      unawaited(HapticFeedback.selectionClick());
    }
    widget.controller.selectDay(clamped);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerChanged);
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final weather = widget.controller.weather;
        final days = weather?.daily ?? const [];
        final dayCount = days.length;
        final activeIdx =
            dayCount > 0 ? widget.controller.selectedDayIndex.clamp(0, dayCount - 1) : 0;
        final lang = widget.controller.resolvedLocale;
        final strings = widget.controller.strings;

        final screenHeight = MediaQuery.sizeOf(context).height;
        final posterHeight =
            widget.height ?? (screenHeight * 0.72).clamp(500.0, 740.0);

        final Widget carouselSurface = SizedBox(
          height: posterHeight,
          child: dayCount <= 1
              ? PosterCard(
                  controller: widget.controller,
                  dayIndex: 0,
                  onOpenCities: widget.onOpenCities,
                  onOpenCamera: widget.onOpenCamera,
                  onSharePoster: widget.onSharePoster,
                  onOpenSettings: widget.onOpenSettings,
                )
              : PageView.builder(
                  controller: _pageController,
                  itemCount: dayCount,
                  onPageChanged: _handlePageChanged,
                  itemBuilder: (context, index) {
                    return PosterCard(
                      controller: widget.controller,
                      dayIndex: index,
                      onOpenCities: widget.onOpenCities,
                      onOpenCamera: widget.onOpenCamera,
                      onSharePoster: widget.onSharePoster,
                      onOpenSettings: widget.onOpenSettings,
                    );
                  },
                ),
        );

        if (dayCount <= 1) {
          return carouselSurface;
        }

        final activeDay = days[activeIdx];
        final activeMeta = localizedDayMeta(activeDay, activeIdx, lang: lang);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            carouselSurface,
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: const BoxDecoration(
                color: ArenaTheme.bgDark,
                border: Border(
                  bottom: BorderSide(color: ArenaTheme.border),
                ),
              ),
              child: Row(
                children: [
                  _CarouselArrowButton(
                    icon: Icons.chevron_left_rounded,
                    semanticLabel: strings.previousDay,
                    enabled: activeIdx > 0,
                    onTap: () => _goToDay(activeIdx - 1),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              activeMeta.fullDayLabel,
                              style: ArenaTheme.displayStyle(
                                size: 15,
                                weight: FontWeight.w700,
                                color: ArenaTheme.textLight,
                                letterSpacing: -0.2,
                              ),
                            ),
                            if (activeMeta.dateLabel.isNotEmpty) ...[
                              const SizedBox(width: 7),
                              Text(
                                activeMeta.dateLabel,
                                style: ArenaTheme.bodyStyle(
                                  size: 12.5,
                                  color: ArenaTheme.textMuted,
                                  tabular: true,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(dayCount, (idx) {
                            final selected = idx == activeIdx;
                            final meta =
                                localizedDayMeta(days[idx], idx, lang: lang);
                            return Semantics(
                              button: true,
                              selected: selected,
                              label: '${meta.fullDayLabel} ${meta.dateLabel}',
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _goToDay(idx),
                                child: SizedBox(
                                  height: 22,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: Center(
                                      child: AnimatedContainer(
                                        duration: widget.controller.motionPaused
                                            ? Duration.zero
                                            : const Duration(milliseconds: 220),
                                        curve: Curves.easeOutCubic,
                                        width: selected ? 22 : 7,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: selected
                                              ? ArenaTheme.accent
                                              : ArenaTheme.textLight
                                                  .withValues(alpha: 0.36),
                                          borderRadius: BorderRadius.circular(
                                            ArenaTheme.radiusPill,
                                          ),
                                          boxShadow: selected
                                              ? const [
                                                  BoxShadow(
                                                    color:
                                                        ArenaTheme.accentGlow,
                                                    blurRadius: 8,
                                                  ),
                                                ]
                                              : null,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                  _CarouselArrowButton(
                    icon: Icons.chevron_right_rounded,
                    semanticLabel: strings.nextDay,
                    enabled: activeIdx < dayCount - 1,
                    onTap: () => _goToDay(activeIdx + 1),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _CarouselArrowButton extends StatelessWidget {
  const _CarouselArrowButton({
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
                ? ArenaTheme.borderStrong.withValues(alpha: 0.35)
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
              size: 22,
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
