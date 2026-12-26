/// Root Moodtime application widget with localization, lifecycle hooks,
/// deep link routing, and deterministic demo screenshot support.
library;

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/cities_sheet.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/sky_camera_screen.dart';
import 'services/deep_link_service.dart';
import 'services/weather_controller.dart';
import 'theme/arena_theme.dart';

/// Reads `demo` and `lang` from URL query parameters (standard or hash-routed)
/// with optional `--dart-define=DEMO_VIEW=...` / `DEMO_LANG=...` fallback.
({String? demoView, String demoLang}) readDemoLaunchConfig() {
  const envView = String.fromEnvironment('DEMO_VIEW');
  const envLang = String.fromEnvironment('DEMO_LANG');

  String? qpDemo;
  String? qpLang;
  try {
    final base = Uri.base;
    qpDemo = base.queryParameters['demo'];
    qpLang = base.queryParameters['lang'];

    if ((qpDemo == null || qpDemo.isEmpty) && base.fragment.contains('?')) {
      final fragUri = Uri.tryParse('https://local/${base.fragment}');
      if (fragUri != null) {
        qpDemo = fragUri.queryParameters['demo'] ?? qpDemo;
        qpLang = fragUri.queryParameters['lang'] ?? qpLang;
      }
    }
  } catch (_) {
    // Safe fallback on platforms without a URL base.
  }

  final resolvedView = (qpDemo != null && qpDemo.trim().isNotEmpty)
      ? qpDemo.trim().toLowerCase()
      : (envView.trim().isNotEmpty ? envView.trim().toLowerCase() : null);

  final rawLang = (qpLang != null && qpLang.trim().isNotEmpty)
      ? qpLang.trim().toLowerCase()
      : (envLang.trim().isNotEmpty ? envLang.trim().toLowerCase() : 'es');

  return (
    demoView: resolvedView,
    demoLang: rawLang.startsWith('en') ? 'en' : 'es',
  );
}

class MoodtimeApp extends StatefulWidget {
  const MoodtimeApp({
    super.key,
    required this.controller,
    this.demoView,
    this.deepLinks,
    this.autoInitialize = true,
  });

  final WeatherController controller;
  final String? demoView;
  final DeepLinkService? deepLinks;
  final bool autoInitialize;

  @override
  State<MoodtimeApp> createState() => _MoodtimeAppState();
}

class _MoodtimeAppState extends State<MoodtimeApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final DeepLinkService _deepLinks;
  StreamSubscription<MoodtimeDeepLink>? _deepLinkSub;
  bool _cameraRouteOpen = false;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _deepLinks = widget.deepLinks ?? DeepLinkService();
    WidgetsBinding.instance.addObserver(this);

    final hasDemo = widget.demoView != null && widget.demoView!.isNotEmpty;
    if (widget.autoInitialize && !hasDemo && !widget.controller.isDemoMode) {
      unawaited(_bootstrapLiveApp());
    }
  }

  Future<void> _bootstrapLiveApp() async {
    if (_initialized) return;
    _initialized = true;

    final systemLang = WidgetsBinding
        .instance.platformDispatcher.locale.languageCode;

    // Handle deep links in MoodtimeApp so camera navigation pushes over
    // the loaded weather screen instead of skipping initial weather load.
    _deepLinkSub = _deepLinks.linkStream.listen((link) {
      unawaited(_handleDeepLink(link));
    });

    await widget.controller.initialize(
      systemLanguageCode: systemLang,
      listenDeepLinks: false,
    );

    if (!mounted) return;
    final initialLink = await _deepLinks.getInitialLink();
    if (initialLink != null && mounted) {
      await _handleDeepLink(initialLink);
    }
  }

  Future<void> _handleDeepLink(MoodtimeDeepLink link) async {
    if (!mounted) return;
    if (link.type == DeepLinkType.camera) {
      if (_cameraRouteOpen) return;
      final nav = _navigatorKey.currentState;
      if (nav == null) return;
      _cameraRouteOpen = true;
      try {
        await nav.push(
          MaterialPageRoute<void>(
            builder: (_) => SkyCameraScreen(controller: widget.controller),
          ),
        );
      } finally {
        _cameraRouteOpen = false;
      }
      return;
    }
    await widget.controller.applyDeepLink(link);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        widget.controller.onAppLifecyclePaused();
        break;
      case AppLifecycleState.resumed:
        widget.controller.onAppLifecycleResumed();
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        break;
    }
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    final code = locales != null && locales.isNotEmpty
        ? locales.first.languageCode
        : null;
    widget.controller.onSystemLocaleChanged(code);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_deepLinkSub?.cancel());
    super.dispose();
  }

  Widget _buildHome() {
    final view = widget.demoView?.trim().toLowerCase();
    switch (view) {
      case 'camera':
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: SkyCameraScreen(
            controller: widget.controller,
            demoMode: true,
          ),
        );
      case 'widgets':
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: SettingsScreen(
            controller: widget.controller,
            scrollToWidgets: true,
          ),
        );
      case 'cities':
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: Scaffold(
            backgroundColor: ArenaTheme.bgDark,
            body: SafeArea(
              child: CitiesSheet(
                controller: widget.controller,
                embedded: true,
              ),
            ),
          ),
        );
      case 'forecast':
        return HomeScreen(
          controller: widget.controller,
          demoSection: DemoScreenHint.forecast,
        );
      case 'atmosphere':
        return HomeScreen(
          controller: widget.controller,
          demoSection: DemoScreenHint.atmosphere,
        );
      case 'sensors':
        return HomeScreen(
          controller: widget.controller,
          demoSection: DemoScreenHint.sensors,
        );
      default:
        return HomeScreen(controller: widget.controller);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ArenaTheme.buildDarkTheme();
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        return MaterialApp(
          navigatorKey: _navigatorKey,
          title: 'Moodtime',
          debugShowCheckedModeBanner: false,
          theme: theme,
          darkTheme: theme,
          themeMode: ThemeMode.dark,
          locale: Locale(widget.controller.resolvedLocale),
          supportedLocales: const [
            Locale('es'),
            Locale('en'),
          ],
          localizationsDelegates: const [
            // ignore: deprecated_member_use
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            // ignore: deprecated_member_use
            GlobalCupertinoLocalizations.delegate,
          ],
          home: _buildHome(),
        );
      },
    );
  }
}
