/// Responsive Arena & Silicio v1.2 primary screen for Moodtime.
library;

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../models/stage.dart';
import '../services/weather_controller.dart';
import '../theme/arena_theme.dart';
import '../widgets/editorial_sections.dart';
import '../widgets/moodtime_isotype.dart';
import '../widgets/poster_carousel.dart';
import '../widgets/sensor_lab_card.dart';
import 'cities_sheet.dart';
import 'settings_screen.dart';
import 'sky_camera_screen.dart';

/// Breakpoint matching the Moodtime tablet editorial split layout.
const double kTabletBreakpoint = 840.0;

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    this.demoSection,
  });

  final WeatherController controller;
  final DemoScreenHint? demoSection;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _posterKey = GlobalKey(debugLabel: 'home_poster');
  final GlobalKey _forecastKey = GlobalKey(debugLabel: 'home_forecast');
  final GlobalKey _atmosphereKey = GlobalKey(debugLabel: 'home_atmosphere');
  final GlobalKey _sensorsKey = GlobalKey(debugLabel: 'home_sensors');

  int _activeNavIndex = 0;
  bool _appliedInitialDemoScroll = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScroll);
    widget.controller.addListener(_handleControllerUpdate);
    if (widget.demoSection != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _appliedInitialDemoScroll) return;
        _appliedInitialDemoScroll = true;
        _scrollToHint(widget.demoSection!, instant: true);
      });
    }
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerUpdate);
      widget.controller.addListener(_handleControllerUpdate);
    }
    if (oldWidget.demoSection != widget.demoSection &&
        widget.demoSection != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _scrollToHint(widget.demoSection!, instant: true);
      });
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleControllerUpdate);
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _handleControllerUpdate() {
    if (!mounted) return;
    setState(() {});
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final sensorsCtx = _sensorsKey.currentContext;
    var nextIndex = 0;
    if (sensorsCtx != null) {
      final box = sensorsCtx.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        final dy = box.localToGlobal(Offset.zero).dy;
        final viewportH = MediaQuery.sizeOf(context).height;
        if (dy < viewportH * 0.58) {
          nextIndex = 2;
        }
      }
    }
    if (nextIndex != _activeNavIndex) {
      setState(() => _activeNavIndex = nextIndex);
    }
  }

  void _tick() {
    if (widget.controller.hapticsEnabled) {
      unawaited(HapticFeedback.selectionClick());
    }
  }

  Future<void> _scrollToKey(
    GlobalKey key, {
    bool instant = false,
    double alignment = 0.0,
  }) async {
    final targetContext = key.currentContext;
    if (targetContext == null || !_scrollController.hasClients) return;
    final renderObject = targetContext.findRenderObject();
    if (renderObject == null) return;
    final viewport = RenderAbstractViewport.maybeOf(renderObject);
    if (viewport == null) {
      await Scrollable.ensureVisible(
        targetContext,
        alignment: alignment,
        duration: instant ? Duration.zero : const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    final topInset = MediaQuery.paddingOf(context).top;
    final revealed = viewport.getOffsetToReveal(renderObject, alignment).offset;
    final targetOffset = (revealed - topInset - 12).clamp(
      _scrollController.position.minScrollExtent,
      _scrollController.position.maxScrollExtent,
    );
    if (instant) {
      _scrollController.jumpTo(targetOffset);
    } else {
      await _scrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _scrollToHint(DemoScreenHint hint, {bool instant = false}) {
    switch (hint) {
      case DemoScreenHint.forecast:
        unawaited(_scrollToKey(_forecastKey, instant: instant));
        break;
      case DemoScreenHint.atmosphere:
        unawaited(_scrollToKey(_atmosphereKey, instant: instant));
        break;
      case DemoScreenHint.sensors:
        unawaited(_scrollToKey(_sensorsKey, instant: instant));
        if (_activeNavIndex != 2 && mounted) {
          setState(() => _activeNavIndex = 2);
        }
        break;
      case DemoScreenHint.live:
      case DemoScreenHint.camera:
      case DemoScreenHint.widgets:
      case DemoScreenHint.cities:
        if (_scrollController.hasClients) {
          if (instant) {
            _scrollController.jumpTo(0);
          } else {
            unawaited(
              _scrollController.animateTo(
                0,
                duration: const Duration(milliseconds: 360),
                curve: Curves.easeOutCubic,
              ),
            );
          }
        }
        break;
    }
  }

  Future<void> _scrollToTop() async {
    _tick();
    if (_activeNavIndex != 0) {
      setState(() => _activeNavIndex = 0);
    }
    if (_scrollController.hasClients) {
      await _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _scrollToSensors() async {
    _tick();
    setState(() => _activeNavIndex = 2);
    await _scrollToKey(_sensorsKey);
  }

  void _openCities() {
    _tick();
    unawaited(CitiesSheet.show(context, controller: widget.controller));
  }

  void _openCamera({bool startAsPosterCard = false}) {
    _tick();
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SkyCameraScreen(
            controller: widget.controller,
            startAsPosterCard: startAsPosterCard,
          ),
        ),
      ),
    );
  }

  void _openSharePoster() {
    _openCamera(startAsPosterCard: true);
  }

  void _openSettings() {
    _tick();
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SettingsScreen(controller: widget.controller),
        ),
      ),
    );
  }

  void _handleDaySelected(int index) {
    widget.controller.selectDay(index);
    final isTablet = MediaQuery.sizeOf(context).width >= kTabletBreakpoint;
    if (!isTablet && _scrollController.hasClients && _scrollController.offset > 120) {
      unawaited(
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  Future<void> _handleRefresh() async {
    if (widget.controller.isDemoMode) return;
    await widget.controller.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final hasWeather = controller.weather != null;
    final isInitialLoading = controller.isLoading && !hasWeather;
    final isDarkInkStage =
        hasWeather && controller.activeStage.ink == StageInk.dark;

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness:
          isDarkInkStage ? Brightness.dark : Brightness.light,
      statusBarBrightness: isDarkInkStage ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: ArenaTheme.bgDark,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: ArenaTheme.bgDark,
        body: isInitialLoading
            ? _InitialLoadingView(controller: controller)
            : LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= kTabletBreakpoint) {
                    return _buildTabletLayout(context, constraints);
                  }
                  return _buildPhoneLayout(context, constraints);
                },
              ),
        bottomNavigationBar: _BottomActionBar(
          controller: controller,
          activeIndex: _activeNavIndex,
          onTapWeather: _scrollToTop,
          onTapCamera: _openCamera,
          onTapSensors: _scrollToSensors,
          onTapCities: _openCities,
          onTapSettings: _openSettings,
        ),
      ),
    );
  }

  Widget _buildPhoneLayout(BuildContext context, BoxConstraints constraints) {
    final topInset = MediaQuery.paddingOf(context).top;
    final heroHeight = (constraints.maxHeight - 72).clamp(540.0, 820.0);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.controller.weather != null)
          KeyedSubtree(
            key: _posterKey,
            child: PosterCarousel(
              controller: widget.controller,
              height: heroHeight,
              onOpenCities: _openCities,
              onOpenCamera: _openCamera,
              onSharePoster: _openSharePoster,
              onOpenSettings: _openSettings,
            ),
          )
        else
          SizedBox(height: topInset + 16),
        _EditorialWorkspace(
          controller: widget.controller,
          forecastKey: _forecastKey,
          atmosphereKey: _atmosphereKey,
          sensorsKey: _sensorsKey,
          onOpenCities: _openCities,
          onDaySelected: _handleDaySelected,
          horizontalPadding: 16,
          bottomPadding: 28,
        ),
      ],
    );

    return RefreshIndicator(
      color: ArenaTheme.accent,
      backgroundColor: ArenaTheme.surfaceElevated,
      onRefresh: _handleRefresh,
      child: SingleChildScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        child: content,
      ),
    );
  }

  Widget _buildTabletLayout(BuildContext context, BoxConstraints constraints) {
    final topInset = MediaQuery.paddingOf(context).top;
    final leftWidth = (constraints.maxWidth * 0.44).clamp(380.0, 540.0);
    final heroHeight = (constraints.maxHeight - 72).clamp(520.0, 1080.0);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: leftWidth,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: ArenaTheme.bgDark,
              border: Border(
                right: BorderSide(color: ArenaTheme.border, width: 1),
              ),
            ),
            child: widget.controller.weather != null
                ? SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: KeyedSubtree(
                      key: _posterKey,
                      child: PosterCarousel(
                        controller: widget.controller,
                        height: heroHeight,
                        onOpenCities: _openCities,
                        onOpenCamera: _openCamera,
                        onSharePoster: _openSharePoster,
                        onOpenSettings: _openSettings,
                      ),
                    ),
                  )
                : _EmptyWeatherNotice(
                    controller: widget.controller,
                    onOpenCities: _openCities,
                  ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: ArenaTheme.accent,
            backgroundColor: ArenaTheme.surfaceElevated,
            onRefresh: _handleRefresh,
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              child: Padding(
                padding: EdgeInsets.only(top: topInset + 12),
                child: _EditorialWorkspace(
                  controller: widget.controller,
                  forecastKey: _forecastKey,
                  atmosphereKey: _atmosphereKey,
                  sensorsKey: _sensorsKey,
                  onOpenCities: _openCities,
                  onDaySelected: _handleDaySelected,
                  horizontalPadding: 28,
                  bottomPadding: 36,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EditorialWorkspace extends StatelessWidget {
  const _EditorialWorkspace({
    required this.controller,
    required this.forecastKey,
    required this.atmosphereKey,
    required this.sensorsKey,
    required this.onOpenCities,
    required this.onDaySelected,
    required this.horizontalPadding,
    required this.bottomPadding,
  });

  final WeatherController controller;
  final GlobalKey forecastKey;
  final GlobalKey atmosphereKey;
  final GlobalKey sensorsKey;
  final VoidCallback onOpenCities;
  final ValueChanged<int> onDaySelected;
  final double horizontalPadding;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final hasWeather = controller.weather != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        16,
        horizontalPadding,
        bottomPadding,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatusBannerView(
            controller: controller,
            onOpenCities: onOpenCities,
          ),
          if (!hasWeather) ...[
            const SizedBox(height: 16),
            _EmptyWeatherNotice(
              controller: controller,
              onOpenCities: onOpenCities,
            ),
          ] else ...[
            const SizedBox(height: 12),
            KeyedSubtree(
              key: forecastKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  EditorialBriefCard(controller: controller),
                  const SizedBox(height: 12),
                  DailyQuoteCard(controller: controller),
                ],
              ),
            ),
            const SizedBox(height: 16),
            StageExplorerBar(controller: controller),
            const SizedBox(height: 20),
            HourlyTimelineSection(controller: controller),
            const SizedBox(height: 20),
            DailyForecastSection(
              controller: controller,
              onDaySelected: onDaySelected,
            ),
            const SizedBox(height: 24),
            KeyedSubtree(
              key: atmosphereKey,
              child: AtmosphereGridSection(controller: controller),
            ),
          ],
          const SizedBox(height: 24),
          KeyedSubtree(
            key: sensorsKey,
            child: SensorLabCard(controller: controller),
          ),
        ],
      ),
    );
  }
}

class _InitialLoadingView extends StatelessWidget {
  const _InitialLoadingView({required this.controller});

  final WeatherController controller;

  @override
  Widget build(BuildContext context) {
    final strings = controller.strings;
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MoodtimeIsotype(size: 40, color: ArenaTheme.accent),
              const SizedBox(height: 16),
              const Text(
                'MOODTIME',
                style: TextStyle(
                  fontFamily: ArenaTheme.fontDisplay,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 4,
                  color: ArenaTheme.textLight,
                ),
              ),
              const SizedBox(height: 24),
              const SizedBox(
                width: 140,
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: ArenaTheme.accent,
                  backgroundColor: ArenaTheme.surface,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                strings.loadingWeather,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: ArenaTheme.fontBody,
                  fontSize: 13,
                  color: ArenaTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyWeatherNotice extends StatelessWidget {
  const _EmptyWeatherNotice({
    required this.controller,
    required this.onOpenCities,
  });

  final WeatherController controller;
  final VoidCallback onOpenCities;

  @override
  Widget build(BuildContext context) {
    final strings = controller.strings;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ArenaTheme.surface,
        border: Border.all(color: ArenaTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            strings.fetchErrorBanner,
            style: const TextStyle(
              fontFamily: ArenaTheme.fontBody,
              fontSize: 14,
              color: ArenaTheme.textLight,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: () => unawaited(controller.refresh()),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ArenaTheme.accent,
                  side: const BorderSide(color: ArenaTheme.borderAccent),
                  shape: const StadiumBorder(),
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(strings.retry),
              ),
              OutlinedButton.icon(
                onPressed: onOpenCities,
                style: OutlinedButton.styleFrom(
                  foregroundColor: ArenaTheme.textLight,
                  side: const BorderSide(color: ArenaTheme.border),
                  shape: const StadiumBorder(),
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.location_on_outlined, size: 18),
                label: Text(strings.citiesTitle),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({
    required this.controller,
    required this.activeIndex,
    required this.onTapWeather,
    required this.onTapCamera,
    required this.onTapSensors,
    required this.onTapCities,
    required this.onTapSettings,
  });

  final WeatherController controller;
  final int activeIndex;
  final VoidCallback onTapWeather;
  final VoidCallback onTapCamera;
  final VoidCallback onTapSensors;
  final VoidCallback onTapCities;
  final VoidCallback onTapSettings;

  @override
  Widget build(BuildContext context) {
    final strings = controller.strings;
    return Material(
      color: ArenaTheme.bgDark,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: ArenaTheme.border, width: 1),
          ),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 60,
            child: Row(
              children: [
                _NavBarItem(
                  icon: Icons.wb_sunny_outlined,
                  activeIcon: Icons.wb_sunny,
                  label: strings.navPoster,
                  selected: activeIndex == 0,
                  onTap: onTapWeather,
                ),
                _NavBarItem(
                  icon: Icons.photo_camera_outlined,
                  activeIcon: Icons.photo_camera,
                  label: strings.navCamera,
                  selected: false,
                  onTap: onTapCamera,
                ),
                _NavBarItem(
                  icon: Icons.sensors_outlined,
                  activeIcon: Icons.sensors,
                  label: strings.navLab,
                  selected: activeIndex == 2,
                  onTap: onTapSensors,
                ),
                _NavBarItem(
                  icon: Icons.location_on_outlined,
                  activeIcon: Icons.location_on,
                  label: strings.citiesTitle,
                  selected: false,
                  onTap: onTapCities,
                ),
                _NavBarItem(
                  icon: Icons.tune_outlined,
                  activeIcon: Icons.tune,
                  label: strings.navSettings,
                  selected: false,
                  onTap: onTapSettings,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavBarItem extends StatelessWidget {
  const _NavBarItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? ArenaTheme.accent : ArenaTheme.textMuted;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: onTap,
          splashColor: ArenaTheme.accent.withValues(alpha: 0.14),
          highlightColor: ArenaTheme.accent.withValues(alpha: 0.08),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: selected ? ArenaTheme.accent : Colors.transparent,
                  width: 2,
                ),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(selected ? activeIcon : icon, size: 20, color: fg),
                const SizedBox(height: 3),
                Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: ArenaTheme.fontBody,
                    fontSize: 9.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    letterSpacing: 0.6,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
