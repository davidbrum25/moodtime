/// Local notifications for severe weather alerts and daily editorial briefs.
///
/// Uses `flutter_local_notifications` + `timezone`. Completely safe no-op on
/// web, desktop test runners, and platforms without plugin support.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../engine/stage_engine.dart';
import '../l10n/app_strings.dart';
import '../models/alert_settings.dart';
import '../models/location_models.dart';
import '../models/weather_models.dart';
import 'storage_service.dart';

enum WeatherAlertKind { storm, rain, highUv }

class WeatherAlertCandidate {
  const WeatherAlertCandidate({
    required this.kind,
    required this.id,
    required this.title,
    required this.body,
    required this.cooldown,
  });

  final WeatherAlertKind kind;
  final int id;
  final String title;
  final String body;
  final Duration cooldown;
}

class NotificationService {
  NotificationService({
    StorageService? storage,
    FlutterLocalNotificationsPlugin? plugin,
  })  : _storage = storage,
        _plugin = plugin;

  final StorageService? _storage;
  FlutterLocalNotificationsPlugin? _plugin;

  static const String alertChannelId = 'moodtime_alerts';
  static const String dailyBriefChannelId = 'moodtime_daily_brief';

  static const int _stormNotifId = 7001;
  static const int _rainNotifId = 7002;
  static const int _uvNotifId = 7003;
  static const int _dailyBriefNotifId = 7100;
  static const int _testNotifId = 7999;

  bool _initialized = false;
  bool _available = false;

  bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  bool get isAvailable => _available;

  Future<void> initialize({String lang = 'es'}) async {
    if (_initialized) return;
    _initialized = true;

    try {
      tz_data.initializeTimeZones();
    } catch (_) {
      // Timezone initialization can safely be retried or ignored in fallback.
    }

    if (!_isMobilePlatform && _plugin == null) {
      _available = false;
      return;
    }

    try {
      final plugin = _plugin ??= FlutterLocalNotificationsPlugin();
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const settings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
      );
      await plugin.initialize(settings);

      final strings = AppStrings.of(lang);
      final androidImpl = plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl != null) {
        await androidImpl.createNotificationChannel(
          AndroidNotificationChannel(
            alertChannelId,
            strings.alertChannelName,
            description: strings.alertChannelDesc,
            importance: Importance.high,
          ),
        );
        await androidImpl.createNotificationChannel(
          AndroidNotificationChannel(
            dailyBriefChannelId,
            strings.dailyChannelName,
            description: strings.dailyChannelDesc,
            importance: Importance.defaultImportance,
          ),
        );
      }

      _available = true;
    } on MissingPluginException {
      _available = false;
    } on PlatformException {
      _available = false;
    } catch (_) {
      _available = false;
    }
  }

  Future<bool> requestPermissions() async {
    if (!_initialized) await initialize();
    if (!_available || _plugin == null) return false;

    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidImpl = _plugin!.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        return (await androidImpl?.requestNotificationsPermission()) ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosImpl = _plugin!.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        return (await iosImpl?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            )) ??
            false;
      }
      return false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Pure alert evaluation for unit tests and background/foreground checks.
  List<WeatherAlertCandidate> evaluateAlerts({
    required WeatherData weather,
    required LocationInfo location,
    required AlertSettings settings,
    required String lang,
    required TempUnit unit,
  }) {
    final strings = AppStrings.of(lang);
    final candidates = <WeatherAlertCandidate>[];
    final today = weather.daily.isNotEmpty ? weather.daily.first : null;

    if (settings.stormAlerts) {
      final currentStorm = kThunderCodes.contains(weather.current.weatherCode);
      final soonStorm = weather.hourly
          .take(4)
          .any((h) => kThunderCodes.contains(h.weatherCode));
      if (currentStorm || soonStorm) {
        final code = currentStorm
            ? weather.current.weatherCode
            : weather.hourly
                .take(4)
                .firstWhere((h) => kThunderCodes.contains(h.weatherCode))
                .weatherCode;
        final condition = describeWmoCode(
          code,
          isDay: weather.current.isDay,
          lang: lang,
        );
        candidates.add(
          WeatherAlertCandidate(
            kind: WeatherAlertKind.storm,
            id: _stormNotifId,
            title: strings.stormAlertTitle(location.name),
            body: strings.stormAlertBody(condition),
            cooldown: const Duration(hours: 3),
          ),
        );
      }
    }

    if (settings.rainAlerts) {
      var peakProb = weather.current.precipProbability;
      for (final h in weather.hourly.take(6)) {
        if (h.precipProb > peakProb) peakProb = h.precipProb;
      }
      if (peakProb >= 70) {
        final condition = describeWmoCode(
          weather.current.weatherCode,
          isDay: weather.current.isDay,
          lang: lang,
        ).toLowerCase();
        candidates.add(
          WeatherAlertCandidate(
            kind: WeatherAlertKind.rain,
            id: _rainNotifId,
            title: strings.rainAlertTitle(location.name, peakProb),
            body: strings.rainAlertBody(condition),
            cooldown: const Duration(hours: 3),
          ),
        );
      }
    }

    if (settings.highUvAlerts) {
      final currentUv = weather.current.uvIndex ?? 0;
      final maxUv = today?.uvMax ?? 0;
      final peakUv = currentUv > maxUv ? currentUv : maxUv;
      if (peakUv >= 8) {
        candidates.add(
          WeatherAlertCandidate(
            kind: WeatherAlertKind.highUv,
            id: _uvNotifId,
            title: strings.uvAlertTitle(location.name, jsRound(peakUv)),
            body: strings.uvAlertBody(),
            cooldown: const Duration(hours: 12),
          ),
        );
      }
    }

    return candidates;
  }

  /// Checks severe weather conditions, applies persisted cooldown deduplication,
  /// and dispatches local notifications. Returns number of alerts fired.
  Future<int> checkAndNotify({
    required WeatherData weather,
    required LocationInfo location,
    required AlertSettings settings,
    required String lang,
    required TempUnit unit,
    DateTime? now,
  }) async {
    if (!_initialized) await initialize(lang: lang);
    final candidates = evaluateAlerts(
      weather: weather,
      location: location,
      settings: settings,
      lang: lang,
      unit: unit,
    );
    if (candidates.isEmpty) return 0;

    final timestamp = now ?? DateTime.now();
    var sentCount = 0;

    for (final candidate in candidates) {
      final cooldownKey = '${location.cacheKey}:${candidate.kind.name}';
      final lastSent = _storage?.loadAlertLastSent(cooldownKey);
      if (lastSent != null && timestamp.difference(lastSent) < candidate.cooldown) {
        continue;
      }

      if (_available && _plugin != null) {
        final strings = AppStrings.of(lang);
        try {
          await _plugin!.show(
            candidate.id,
            candidate.title,
            candidate.body,
            NotificationDetails(
              android: AndroidNotificationDetails(
                alertChannelId,
                strings.alertChannelName,
                channelDescription: strings.alertChannelDesc,
                importance: Importance.high,
                priority: Priority.high,
              ),
              iOS: const DarwinNotificationDetails(),
            ),
          );
          sentCount += 1;
          await _storage?.saveAlertLastSent(cooldownKey, timestamp);
        } catch (_) {
          // Keep app functional if notification dispatch fails.
        }
      }
    }

    return sentCount;
  }

  Future<void> syncDailyBrief({
    required AlertSettings settings,
    required LocationInfo location,
    required String lang,
    required TempUnit unit,
    WeatherData? weather,
  }) async {
    if (!_initialized) await initialize(lang: lang);
    if (!_available || _plugin == null) return;

    try {
      await _plugin!.cancel(_dailyBriefNotifId);
      if (!settings.dailyBriefEnabled) return;

      final strings = AppStrings.of(lang);
      final body = weather != null
          ? buildEditorialBrief(
              weather.current,
              weather.daily.isNotEmpty ? weather.daily.first : null,
              unit: unit,
              lang: lang,
            )
          : strings.testNotifBody(location.name);

      final scheduled = _nextBriefTime(
        hour: settings.dailyBriefHour,
        minute: settings.dailyBriefMinute,
        timezoneName: weather?.meta.timezone ?? location.timezone,
      );

      await _plugin!.zonedSchedule(
        _dailyBriefNotifId,
        strings.dailyBriefNotifTitle(location.name),
        body,
        scheduled,
        NotificationDetails(
          android: AndroidNotificationDetails(
            dailyBriefChannelId,
            strings.dailyChannelName,
            channelDescription: strings.dailyChannelDesc,
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (_) {
      // Ignore scheduling failures on unsupported targets.
    }
  }

  Future<bool> sendTestNotification({
    required String lang,
    LocationInfo? location,
    WeatherData? weather,
    TempUnit unit = TempUnit.c,
  }) async {
    if (!_initialized) await initialize(lang: lang);
    if (!_available || _plugin == null) return false;

    final strings = AppStrings.of(lang);
    final cityName = location?.name ?? kDefaultCity.name;
    final body = weather != null
        ? buildEditorialBrief(
            weather.current,
            weather.daily.isNotEmpty ? weather.daily.first : null,
            unit: unit,
            lang: lang,
          )
        : strings.testNotifBody(cityName);

    try {
      await _plugin!.show(
        _testNotifId,
        strings.testNotifTitle,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            alertChannelId,
            strings.alertChannelName,
            channelDescription: strings.alertChannelDesc,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: const DarwinNotificationDetails(),
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  tz.TZDateTime _nextBriefTime({
    required int hour,
    required int minute,
    String? timezoneName,
  }) {
    tz.Location location;
    if (timezoneName != null && timezoneName.isNotEmpty) {
      try {
        location = tz.getLocation(timezoneName);
      } catch (_) {
        location = tz.local;
      }
    } else {
      location = tz.local;
    }
    final now = tz.TZDateTime.now(location);
    var scheduled = tz.TZDateTime(
      location,
      now.year,
      now.month,
      now.day,
      hour.clamp(0, 23),
      minute.clamp(0, 59),
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}
