/// Moodtime native Android & iOS entrypoint.
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'models/sensor_models.dart';
import 'services/storage_service.dart';
import 'services/weather_controller.dart';
import 'theme/arena_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb) {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: ArenaTheme.bgDark,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final storage = await StorageService.create();
  final controller = WeatherController(storage: storage);

  final demoConfig = readDemoLaunchConfig();
  if (demoConfig.demoView != null) {
    controller.loadDemoScenario(
      demoConfig.demoView!,
      lang: demoConfig.demoLang,
    );
    if (demoConfig.demoView == 'sensors') {
      controller.sensors.injectDemoTelemetry(
        pressureHpa: 1004.2,
        seaLevelPressureHpa: controller.weather?.current.pressure ?? 1007.0,
        headingDeg: 236,
        tiltX: 0.14,
        tiltY: -0.08,
        lux: 6400,
        trend: BarometerTrend.falling,
      );
    }
  }

  runApp(
    MoodtimeApp(
      controller: controller,
      demoView: demoConfig.demoView,
    ),
  );
}
