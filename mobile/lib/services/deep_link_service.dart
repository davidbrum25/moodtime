/// Deep link parser and stream wrapper for `moodtime://` and `https://brusan.ar/moodtime/`.
library;

import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../engine/weather_normalizer.dart';
import '../models/location_models.dart';
import '../models/stage.dart';

enum DeepLinkType {
  stage,
  city,
  camera,
  home,
  unknown,
}

class MoodtimeDeepLink {
  const MoodtimeDeepLink({
    required this.type,
    required this.rawUri,
    this.stageId,
    this.location,
  });

  final DeepLinkType type;
  final Uri rawUri;
  final StageId? stageId;
  final LocationInfo? location;

  @override
  String toString() =>
      'MoodtimeDeepLink(type: $type, stageId: $stageId, location: ${location?.name})';
}

class DeepLinkService {
  DeepLinkService({AppLinks? appLinks}) : _appLinks = appLinks;

  AppLinks? _appLinks;

  AppLinks get _instance => _appLinks ??= AppLinks();

  /// Parse `moodtime://stage/<id>`, `moodtime://city?lat=..&lon=..&name=..`,
  /// `moodtime://camera`, and `https://brusan.ar/moodtime/...`.
  static MoodtimeDeepLink? parseUri(Uri? uri) {
    if (uri == null) return null;
    final scheme = uri.scheme.toLowerCase();

    if (scheme == 'moodtime') {
      final host = uri.host.toLowerCase();
      final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      return _parseRoute(
        uri: uri,
        route: host.isNotEmpty ? host : (segments.isNotEmpty ? segments.first.toLowerCase() : ''),
        tailSegments: host.isNotEmpty
            ? segments
            : (segments.length > 1 ? segments.sublist(1) : const []),
      );
    }

    if ((scheme == 'https' || scheme == 'http') &&
        (uri.host.toLowerCase() == 'brusan.ar' ||
            uri.host.toLowerCase() == 'www.brusan.ar')) {
      final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      if (segments.isEmpty || segments.first.toLowerCase() != 'moodtime') {
        return null;
      }
      final sub = segments.length > 1 ? segments.sublist(1) : const <String>[];
      return _parseRoute(
        uri: uri,
        route: sub.isNotEmpty ? sub.first.toLowerCase() : '',
        tailSegments: sub.length > 1 ? sub.sublist(1) : const <String>[],
      );
    }

    return null;
  }

  static MoodtimeDeepLink _parseRoute({
    required Uri uri,
    required String route,
    required List<String> tailSegments,
  }) {
    final qp = uri.queryParameters;

    if (route == 'stage' || (route.isEmpty && qp.containsKey('stage'))) {
      final rawStage = tailSegments.isNotEmpty ? tailSegments.first : qp['id'] ?? qp['stage'];
      final stageId = parseStageId(rawStage);
      if (stageId != null) {
        return MoodtimeDeepLink(
          type: DeepLinkType.stage,
          rawUri: uri,
          stageId: stageId,
        );
      }
      return MoodtimeDeepLink(type: DeepLinkType.unknown, rawUri: uri);
    }

    if (route == 'camera' || route == 'skycam' || route == 'sky-camera') {
      return MoodtimeDeepLink(type: DeepLinkType.camera, rawUri: uri);
    }

    if (route == 'city' || (route.isEmpty && qp.containsKey('lat') && qp.containsKey('lon'))) {
      final lat = double.tryParse(qp['lat'] ?? '');
      final lon = double.tryParse(qp['lon'] ?? '');
      if (lat != null &&
          lon != null &&
          lat.isFinite &&
          lon.isFinite &&
          lat >= -90 &&
          lat <= 90 &&
          lon >= -180 &&
          lon <= 180) {
        final rawName = cleanPlaceName(qp['name']);
        final name =
            rawName.isNotEmpty ? rawName : formatCoordsLabel(lat, lon);
        return MoodtimeDeepLink(
          type: DeepLinkType.city,
          rawUri: uri,
          location: LocationInfo(
            name: name,
            region: cleanPlaceName(qp['region']),
            country: cleanPlaceName(qp['country']),
            countryCode: cleanPlaceName(qp['countryCode'] ?? qp['cc']).toUpperCase(),
            lat: lat,
            lon: lon,
            timezone: cleanPlaceName(qp['tz'] ?? qp['timezone']),
            mode: LocationMode.manual,
          ),
        );
      }
      return MoodtimeDeepLink(type: DeepLinkType.unknown, rawUri: uri);
    }

    if (route.isEmpty || route == 'home' || route == 'live') {
      return MoodtimeDeepLink(type: DeepLinkType.home, rawUri: uri);
    }

    return MoodtimeDeepLink(type: DeepLinkType.unknown, rawUri: uri);
  }

  Future<MoodtimeDeepLink?> getInitialLink() async {
    if (kIsWeb) return null;
    try {
      final uri = await _instance.getInitialLink();
      return parseUri(uri);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Stream<MoodtimeDeepLink> get linkStream {
    if (kIsWeb) return const Stream<MoodtimeDeepLink>.empty();
    try {
      return _instance.uriLinkStream.transform(
        StreamTransformer<Uri, MoodtimeDeepLink>.fromHandlers(
          handleData: (uri, sink) {
            final parsed = parseUri(uri);
            if (parsed != null) sink.add(parsed);
          },
          handleError: (error, stackTrace, sink) {
            // Suppress platform stream errors cleanly.
          },
        ),
      );
    } on MissingPluginException {
      return const Stream<MoodtimeDeepLink>.empty();
    } on PlatformException {
      return const Stream<MoodtimeDeepLink>.empty();
    } catch (_) {
      return const Stream<MoodtimeDeepLink>.empty();
    }
  }
}
