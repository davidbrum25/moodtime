/// Daily editorial quotes loader matching `initDailyQuote()` in `js/app.js`.
///
/// Fetches `https://brusan.ar/assets/data/daily-quotes.json` and falls back to
/// the bundled `assets/data/daily-quotes.json` with deterministic UTC day indexing.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

class DailyQuote {
  const DailyQuote({
    required this.id,
    required this.es,
    required this.en,
    required this.author,
  });

  final int id;
  final String es;
  final String en;
  final String author;

  String textFor(String lang) =>
      lang.toLowerCase().startsWith('en') ? (en.isNotEmpty ? en : es) : (es.isNotEmpty ? es : en);

  static DailyQuote? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final es = raw['es'] is String ? (raw['es'] as String).trim() : '';
    final en = raw['en'] is String ? (raw['en'] as String).trim() : '';
    final author =
        raw['author'] is String ? (raw['author'] as String).trim() : '';
    if (es.isEmpty && en.isEmpty) return null;
    final idRaw = raw['id'];
    return DailyQuote(
      id: idRaw is num ? idRaw.toInt() : 0,
      es: es,
      en: en,
      author: author,
    );
  }
}

class QuotesService {
  QuotesService({
    http.Client? client,
    AssetBundle? assetBundle,
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null,
        _assetBundle = assetBundle ?? rootBundle;

  final http.Client _client;
  final bool _ownsClient;
  final AssetBundle _assetBundle;

  static const String remoteQuotesUrl =
      'https://brusan.ar/assets/data/daily-quotes.json';
  static const String bundledAssetPath = 'assets/data/daily-quotes.json';

  static const DailyQuote fallbackQuote = DailyQuote(
    id: 1,
    es: 'Hacer pie con lo propio antes de salir a mirar afuera.',
    en: 'Ground yourself in your own craft before looking outward.',
    author: 'BRUSAN · MANIFIESTO',
  );

  /// Deterministic UTC day index matching `Math.floor(Date.UTC(y, m, d) / 86400000)`.
  static int dayIndexFor(DateTime now) {
    final utcMidnight = DateTime.utc(now.year, now.month, now.day);
    return utcMidnight.millisecondsSinceEpoch ~/ 86400000;
  }

  static DailyQuote selectQuoteForDate(List<DailyQuote> quotes, DateTime now) {
    if (quotes.isEmpty) return fallbackQuote;
    final idx = dayIndexFor(now);
    final safeIdx = ((idx % quotes.length) + quotes.length) % quotes.length;
    return quotes[safeIdx];
  }

  Future<List<DailyQuote>> loadQuotes({
    bool preferRemote = true,
    Duration timeout = const Duration(seconds: 6),
  }) async {
    if (preferRemote) {
      try {
        final res = await _client
            .get(
              Uri.parse(remoteQuotesUrl),
              headers: const {'Cache-Control': 'no-cache'},
            )
            .timeout(timeout);
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final parsed = _parsePayload(utf8.decode(res.bodyBytes));
          if (parsed.isNotEmpty) return parsed;
        }
      } catch (_) {
        // Fall back to bundled asset.
      }
    }

    try {
      final raw = await _assetBundle.loadString(bundledAssetPath);
      final parsed = _parsePayload(raw);
      if (parsed.isNotEmpty) return parsed;
    } catch (_) {
      // Fall back to baked-in quote #1.
    }

    return const [fallbackQuote];
  }

  Future<DailyQuote> getTodayQuote({
    DateTime? now,
    bool preferRemote = true,
  }) async {
    final quotes = await loadQuotes(preferRemote: preferRemote);
    return selectQuoteForDate(quotes, now ?? DateTime.now());
  }

  List<DailyQuote> _parsePayload(String rawJson) {
    try {
      final decoded = jsonDecode(rawJson);
      final list =
          decoded is Map && decoded['quotes'] is List ? decoded['quotes'] as List : const [];
      return list.map(DailyQuote.tryFromJson).whereType<DailyQuote>().toList();
    } catch (_) {
      return const [];
    }
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
