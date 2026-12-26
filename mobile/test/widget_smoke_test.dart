// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:moodtime/app.dart';
import 'package:moodtime/l10n/app_strings.dart';
import 'package:moodtime/models/stage.dart';
import 'package:moodtime/models/weather_models.dart';
import 'package:moodtime/screens/cities_sheet.dart';
import 'package:moodtime/screens/settings_screen.dart';
import 'package:moodtime/screens/sky_camera_screen.dart';
import 'package:moodtime/services/storage_service.dart';
import 'package:moodtime/services/weather_controller.dart';
import 'package:moodtime/widgets/sensor_lab_card.dart';
import 'package:moodtime/widgets/wind_solar_compass.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<WeatherController> _createDemoController({
  String scenario = 'tormenta',
  String lang = 'es',
}) async {
  SharedPreferences.setMockInitialValues({});
  final storage = await StorageService.create();
  final controller = WeatherController(storage: storage);
  controller.loadDemoScenario(scenario, lang: lang);
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Home renders city, temp, stage title, forecast and atmosphere sections',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = await _createDemoController(scenario: 'tormenta', lang: 'es');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MoodtimeApp(
        controller: controller,
        demoView: 'tormenta',
        autoInitialize: false,
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('Gualeguaychú'), findsWidgets);
    expect(find.textContaining('TORMENTA'), findsWidgets);
    expect(find.textContaining('19'), findsWidgets);
    expect(find.text(controller.editorialBrief), findsOneWidget);
    expect(find.textContaining('24'), findsWidgets);
    expect(find.textContaining('7'), findsWidgets);
    expect(find.byType(SensorLabCard), findsOneWidget);
  });

  testWidgets('Day selection syncs controller and active stage',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = await _createDemoController(scenario: 'forecast', lang: 'es');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MoodtimeApp(
        controller: controller,
        demoView: 'forecast',
        autoInitialize: false,
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    controller.selectDay(2);
    await tester.pump(const Duration(milliseconds: 200));

    expect(controller.selectedDayIndex, 2);
    expect(controller.isLiveStage, isTrue);
    expect(controller.activeStageId, StageId.despejado);
    expect(find.text(controller.strings.backToToday.toUpperCase()), findsWidgets);
  });

  testWidgets('Stage Explorer override switches stage hero immediately',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = await _createDemoController(scenario: 'tormenta', lang: 'es');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MoodtimeApp(
        controller: controller,
        demoView: 'tormenta',
        autoInitialize: false,
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    controller.setStageOverride(StageId.nieve);
    await tester.pump(const Duration(milliseconds: 200));

    expect(controller.activeStageId, StageId.nieve);
    expect(find.textContaining('NEVADA'), findsWidgets);
  });

  testWidgets('Unit toggle °C <-> °F updates displayed brief and state',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = await _createDemoController(scenario: 'despejado', lang: 'en');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MoodtimeApp(
        controller: controller,
        demoView: 'despejado',
        autoInitialize: false,
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(controller.unit, TempUnit.c);
    expect(controller.editorialBrief, contains('°C'));

    await controller.toggleUnit();
    await tester.pump(const Duration(milliseconds: 200));

    expect(controller.unit, TempUnit.f);
    expect(controller.editorialBrief, contains('°F'));
    expect(find.textContaining('°F'), findsWidgets);
  });

  testWidgets('Language switch ES <-> EN updates localized UI strings',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = await _createDemoController(scenario: 'tormenta', lang: 'es');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MoodtimeApp(
        controller: controller,
        demoView: 'tormenta',
        autoInitialize: false,
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('CIUDADES'), findsOneWidget);

    await controller.setLocalePref(AppLocalePref.en);
    await tester.pump(const Duration(milliseconds: 200));

    expect(controller.resolvedLocale, 'en');
    expect(find.text('CITIES'), findsOneWidget);
  });

  testWidgets('SensorLabCard renders barometer and wind/solar compass',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = await _createDemoController(scenario: 'sensors', lang: 'en');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MoodtimeApp(
        controller: controller,
        demoView: 'sensors',
        autoInitialize: false,
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(SensorLabCard), findsOneWidget);
    expect(find.byType(WindSolarCompass), findsOneWidget);
    expect(find.textContaining('1005.1'), findsWidgets);
  });

  testWidgets('SkyCameraScreen(demoMode: true) mounts cleanly',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = await _createDemoController(scenario: 'camera', lang: 'es');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MoodtimeApp(
        controller: controller,
        demoView: 'camera',
        autoInitialize: false,
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(SkyCameraScreen), findsOneWidget);
    expect(find.textContaining('Gualeguaychú'), findsWidgets);
  });

  testWidgets('SettingsScreen mounts cleanly with Home Widgets preview',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = await _createDemoController(scenario: 'widgets', lang: 'en');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MoodtimeApp(
        controller: controller,
        demoView: 'widgets',
        autoInitialize: false,
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(
      find.textContaining(RegExp('home widgets', caseSensitive: false)),
      findsWidgets,
    );
  });

  testWidgets('CitiesSheet mounts cleanly in embedded demo route',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = await _createDemoController(scenario: 'cities', lang: 'es');
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MoodtimeApp(
        controller: controller,
        demoView: 'cities',
        autoInitialize: false,
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(CitiesSheet), findsOneWidget);
    expect(find.textContaining('Buenos Aires'), findsWidgets);
    expect(find.textContaining('Bariloche'), findsWidgets);
  });
}
