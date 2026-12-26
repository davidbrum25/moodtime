/// Platform channel bridge to native Android/iOS sensors, widgets, gallery, and sync.
///
/// Safe no-op on web, tests, and platforms without the native plugin registered.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/sensor_models.dart';

class NativeBridge {
  NativeBridge({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  })  : _methodChannel = methodChannel ?? const MethodChannel(methodChannelName),
        _eventChannel = eventChannel ?? const EventChannel(sensorChannelName);

  static const String methodChannelName = 'ar.brusan.moodtime/native';
  static const String sensorChannelName = 'ar.brusan.moodtime/sensors';

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;

  Future<SensorCapabilities> getSensorCapabilities() async {
    if (kIsWeb) return const SensorCapabilities();
    try {
      final raw = await _methodChannel
          .invokeMapMethod<dynamic, dynamic>('getSensorCapabilities');
      return SensorCapabilities.fromMap(raw);
    } on MissingPluginException {
      return const SensorCapabilities();
    } on PlatformException {
      return const SensorCapabilities();
    } catch (_) {
      return const SensorCapabilities();
    }
  }

  Stream<SensorSnapshot> sensorStream() {
    if (kIsWeb) return const Stream<SensorSnapshot>.empty();
    try {
      return _eventChannel.receiveBroadcastStream().transform(
        StreamTransformer<dynamic, SensorSnapshot>.fromHandlers(
          handleData: (data, sink) {
            if (data is Map) {
              sink.add(SensorSnapshot.fromMap(data));
            }
          },
          handleError: (error, stackTrace, sink) {
            // Suppress missing-plugin / unsupported hardware errors cleanly.
          },
        ),
      );
    } on MissingPluginException {
      return const Stream<SensorSnapshot>.empty();
    } on PlatformException {
      return const Stream<SensorSnapshot>.empty();
    } catch (_) {
      return const Stream<SensorSnapshot>.empty();
    }
  }

  Future<bool> updateWidgetData(Map<String, dynamic> payload) async {
    if (kIsWeb) return false;
    try {
      final result = await _methodChannel.invokeMethod<bool>(
        'updateWidgetData',
        payload,
      );
      return result ?? true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> saveImageToGallery(Uint8List pngBytes, String filename) async {
    if (kIsWeb) return false;
    try {
      final result = await _methodChannel.invokeMethod<bool>(
        'saveImageToGallery',
        {
          'bytes': pngBytes,
          'filename': filename,
        },
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> scheduleBackgroundSync(Map<String, dynamic> config) async {
    if (kIsWeb) return false;
    try {
      final result = await _methodChannel.invokeMethod<bool>(
        'scheduleBackgroundSync',
        config,
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPinWidget() async {
    if (kIsWeb) return false;
    try {
      final result = await _methodChannel.invokeMethod<bool>('requestPinWidget');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Build canonical payload map expected by Android AppWidget and iOS WidgetKit.
  static Map<String, dynamic> buildWidgetPayload({
    required String city,
    required String temp,
    required String stageId,
    required String stageIndex,
    required String stageTitle,
    required String condition,
    required String minTemp,
    required String maxTemp,
    required int wind,
    required int rainProb,
    required String unit,
    required String lang,
    required double lat,
    required double lon,
    required String updatedAt,
    required String hex,
  }) {
    return {
      'city': city,
      'temp': temp,
      'stageId': stageId,
      'stageIndex': stageIndex,
      'stageTitle': stageTitle,
      'condition': condition,
      'minTemp': minTemp,
      'maxTemp': maxTemp,
      'wind': wind,
      'rainProb': rainProb,
      'unit': unit,
      'lang': lang,
      'lat': lat,
      'lon': lon,
      'updatedAt': updatedAt,
      'hex': hex,
    };
  }
}
