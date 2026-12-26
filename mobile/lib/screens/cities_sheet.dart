/// Arena & Silicio v1.2 city selector with GPS, debounced search, favorites,
/// recents, and the 9 curated reference cities.
library;

import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/weather_normalizer.dart';
import '../models/location_models.dart';
import '../services/weather_controller.dart';
import '../theme/arena_theme.dart';

class CitiesSheet extends StatefulWidget {
  const CitiesSheet({
    super.key,
    required this.controller,
    this.embedded = false,
  });

  final WeatherController controller;
  final bool embedded;

  static Future<void> show(
    BuildContext context, {
    required WeatherController controller,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: ArenaTheme.bgDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.zero,
        side: BorderSide(color: ArenaTheme.borderAccent, width: 1),
      ),
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.90,
        child: CitiesSheet(controller: controller),
      ),
    );
  }

  @override
  State<CitiesSheet> createState() => _CitiesSheetState();
}

class _CitiesSheetState extends State<CitiesSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  Timer? _debounce;
  bool _isLocatingGps = false;
  String? _gpsStatusText;
  bool _gpsStatusIsWarning = false;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchFocus.removeListener(_onFocusChange);
    _searchCtrl.dispose();
    _searchFocus.dispose();
    widget.controller.clearSearch();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    setState(() {});
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      widget.controller.clearSearch();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 320), () {
      if (!mounted) return;
      unawaited(widget.controller.searchCities(trimmed));
    });
  }

  void _clearSearchInput() {
    _debounce?.cancel();
    _searchCtrl.clear();
    widget.controller.clearSearch();
    setState(() {});
  }

  Future<void> _handleGpsTap() async {
    if (_isLocatingGps) return;
    final ctrl = widget.controller;
    if (ctrl.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _isLocatingGps = true;
      _gpsStatusText = ctrl.strings.loadingLocation;
      _gpsStatusIsWarning = false;
    });

    final ok = await ctrl.detectGpsLocation(userInitiated: true);
    if (!mounted) return;
    if (ok) {
      setState(() {
        _isLocatingGps = false;
        _gpsStatusText = null;
      });
      if (!widget.embedded) {
        Navigator.of(context).pop();
      }
    } else {
      setState(() {
        _isLocatingGps = false;
        _gpsStatusText = ctrl.banner?.message ?? ctrl.strings.gpsUnavailable;
        _gpsStatusIsWarning = true;
      });
    }
  }

  Future<void> _handleSelectCity(LocationInfo city) async {
    final ctrl = widget.controller;
    if (ctrl.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    await ctrl.selectCity(city, mode: LocationMode.manual);
    if (!mounted) return;
    if (!widget.embedded) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _handleToggleFavorite(LocationInfo city) async {
    if (widget.controller.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    await widget.controller.toggleFavorite(city);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final s = ctrl.strings;
        final lang = ctrl.resolvedLocale;
        final hasQuery = _searchCtrl.text.trim().length >= 2;
        final activeKey = ctrl.location.identityKey;

        final content = ColoredBox(
          color: ArenaTheme.bgDark,
          child: SafeArea(
            top: widget.embedded,
            bottom: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 18, 12, 16),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: ArenaTheme.border, width: 1),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.isEn ? 'LOCATION INDEX' : 'ÍNDICE DE CIUDADES',
                              style: const TextStyle(
                                fontFamily: ArenaTheme.fontBody,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2.0,
                                color: ArenaTheme.accent,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.citiesTitle,
                              style: const TextStyle(
                                fontFamily: ArenaTheme.fontDisplay,
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                height: 1.05,
                                color: ArenaTheme.textLight,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              s.citiesSubtitle,
                              style: const TextStyle(
                                fontFamily: ArenaTheme.fontBody,
                                fontSize: 12.5,
                                color: ArenaTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!widget.embedded)
                        IconButton(
                          tooltip: s.close,
                          onPressed: () => Navigator.of(context).pop(),
                          style: IconButton.styleFrom(
                            minimumSize: const Size(44, 44),
                            shape: const CircleBorder(
                              side: BorderSide(
                                color: ArenaTheme.border,
                                width: 1,
                              ),
                            ),
                          ),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: ArenaTheme.textLight,
                            size: 20,
                          ),
                        ),
                    ],
                  ),
                ),

                // Search + GPS Controls
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: ArenaTheme.surfaceElevated,
                          border: Border.all(
                            color: _searchFocus.hasFocus
                                ? ArenaTheme.borderAccent
                                : ArenaTheme.borderStrong.withValues(alpha: 0.25),
                            width: 1,
                          ),
                        ),
                        child: TextField(
                          controller: _searchCtrl,
                          focusNode: _searchFocus,
                          onChanged: _onSearchChanged,
                          textInputAction: TextInputAction.search,
                          style: const TextStyle(
                            fontFamily: ArenaTheme.fontBody,
                            fontSize: 14,
                            color: ArenaTheme.textLight,
                          ),
                          cursorColor: ArenaTheme.accent,
                          decoration: InputDecoration(
                            hintText: s.citySearchHint,
                            hintStyle: const TextStyle(
                              fontFamily: ArenaTheme.fontBody,
                              fontSize: 14,
                              color: ArenaTheme.textDim,
                            ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 14,
                            ),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: ArenaTheme.textMuted,
                              size: 20,
                            ),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    tooltip: s.cancel,
                                    onPressed: _clearSearchInput,
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      color: ArenaTheme.textMuted,
                                      size: 18,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: _isLocatingGps ? null : _handleGpsTap,
                        child: Container(
                          constraints: const BoxConstraints(minHeight: 46),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: ArenaTheme.surface,
                            border: Border.all(
                              color: ArenaTheme.borderAccent,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              if (_isLocatingGps)
                                const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.8,
                                    color: ArenaTheme.accent,
                                  ),
                                )
                              else
                                const Icon(
                                  Icons.my_location_rounded,
                                  color: ArenaTheme.accent,
                                  size: 18,
                                ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  s.useGps,
                                  style: const TextStyle(
                                    fontFamily: ArenaTheme.fontBody,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: ArenaTheme.textLight,
                                  ),
                                ),
                              ),
                              Text(
                                'GPS',
                                style: const TextStyle(
                                  fontFamily: ArenaTheme.fontDisplay,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.6,
                                  color: ArenaTheme.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_gpsStatusText != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: ArenaTheme.surfaceElevated,
                            border: Border.all(
                              color: _gpsStatusIsWarning
                                  ? ArenaTheme.error.withValues(alpha: 0.55)
                                  : ArenaTheme.borderCobalt,
                              width: 1,
                            ),
                          ),
                          child: Text(
                            _gpsStatusText!,
                            style: TextStyle(
                              fontFamily: ArenaTheme.fontBody,
                              fontSize: 12,
                              color: _gpsStatusIsWarning
                                  ? ArenaTheme.error
                                  : ArenaTheme.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Scrollable lists
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                    children: [
                      if (hasQuery) ...[
                        _SectionHeader(
                          title: s.searchResultsHeading,
                          trailing: ctrl.searchStatusMessage,
                        ),
                        if (ctrl.isSearching)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: ArenaTheme.accent,
                                ),
                              ),
                            ),
                          )
                        else if (ctrl.searchResults.isEmpty)
                          _EmptyHint(text: s.cityNoResults)
                        else
                          ...ctrl.searchResults.map(
                            (city) => _CityRow(
                              city: city,
                              lang: lang,
                              isActive: city.identityKey == activeKey,
                              isFavorite: ctrl.isFavorite(city),
                              leadingIcon: Icons.location_city_rounded,
                              onTap: () => _handleSelectCity(city),
                              onToggleFavorite: () =>
                                  _handleToggleFavorite(city),
                              pinTooltip: ctrl.isFavorite(city)
                                  ? s.unpinCity
                                  : s.pinCity,
                            ),
                          ),
                        const SizedBox(height: 18),
                      ],

                      // Pinned Favorites
                      _SectionHeader(
                        title: s.favoritesHeading,
                        trailing: ctrl.favorites.isNotEmpty
                            ? '${ctrl.favorites.length}'
                            : null,
                      ),
                      if (ctrl.favorites.isEmpty)
                        _EmptyHint(text: s.noFavoritesHint)
                      else
                        ...ctrl.favorites.map(
                          (city) => _CityRow(
                            city: city,
                            lang: lang,
                            isActive: city.identityKey == activeKey,
                            isFavorite: true,
                            leadingIcon: Icons.push_pin_rounded,
                            onTap: () => _handleSelectCity(city),
                            onToggleFavorite: () =>
                                _handleToggleFavorite(city),
                            pinTooltip: s.unpinCity,
                          ),
                        ),

                      // Recent cities (max 5)
                      if (ctrl.recents.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        _SectionHeader(
                          title: s.recentsHeading,
                          trailing: '${ctrl.recents.take(5).length}',
                        ),
                        ...ctrl.recents.take(5).map(
                          (city) => _CityRow(
                            city: city,
                            lang: lang,
                            isActive: city.identityKey == activeKey,
                            isFavorite: ctrl.isFavorite(city),
                            leadingIcon: Icons.history_rounded,
                            onTap: () => _handleSelectCity(city),
                            onToggleFavorite: () =>
                                _handleToggleFavorite(city),
                            pinTooltip: ctrl.isFavorite(city)
                                ? s.unpinCity
                                : s.pinCity,
                          ),
                        ),
                      ],

                      // 9 Curated Reference Cities
                      const SizedBox(height: 20),
                      _SectionHeader(
                        title: s.quickCitiesHeading,
                        trailing:
                            ctrl.quickCities.length.toString().padLeft(2, '0'),
                      ),
                      for (var i = 0; i < ctrl.quickCities.length; i++)
                        _CityRow(
                          city: ctrl.quickCities[i],
                          indexTag: (i + 1).toString().padLeft(2, '0'),
                          lang: lang,
                          isActive:
                              ctrl.quickCities[i].identityKey == activeKey,
                          isFavorite: ctrl.isFavorite(ctrl.quickCities[i]),
                          onTap: () =>
                              _handleSelectCity(ctrl.quickCities[i]),
                          onToggleFavorite: () =>
                              _handleToggleFavorite(ctrl.quickCities[i]),
                          pinTooltip: ctrl.isFavorite(ctrl.quickCities[i])
                              ? s.unpinCity
                              : s.pinCity,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

        if (widget.embedded) {
          return Scaffold(
            backgroundColor: ArenaTheme.bgDark,
            body: content,
          );
        }
        return content;
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.trailing,
  });

  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: const TextStyle(
                fontFamily: ArenaTheme.fontBody,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.8,
                color: ArenaTheme.textMuted,
              ),
            ),
          ),
          if (trailing != null && trailing!.isNotEmpty)
            Text(
              trailing!,
              style: const TextStyle(
                fontFamily: ArenaTheme.fontBody,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: ArenaTheme.accent,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: ArenaTheme.surfaceElevated,
        border: Border.all(color: ArenaTheme.border, width: 1),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: ArenaTheme.fontBody,
          fontSize: 12.5,
          color: ArenaTheme.textDim,
        ),
      ),
    );
  }
}

class _CityRow extends StatelessWidget {
  const _CityRow({
    required this.city,
    required this.lang,
    required this.isActive,
    required this.isFavorite,
    required this.onTap,
    required this.onToggleFavorite,
    required this.pinTooltip,
    this.indexTag,
    this.leadingIcon,
  });

  final LocationInfo city;
  final String lang;
  final bool isActive;
  final bool isFavorite;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;
  final String pinTooltip;
  final String? indexTag;
  final IconData? leadingIcon;

  @override
  Widget build(BuildContext context) {
    final subtitle = city.subtitle;
    final coords = formatCoordsLabel(city.lat, city.lon, lang: lang);

    return Container(
      margin: const EdgeInsets.only(bottom: 1),
      decoration: BoxDecoration(
        color: isActive ? ArenaTheme.surface : ArenaTheme.surfaceElevated,
        border: Border.all(
          color: isActive ? ArenaTheme.borderAccent : ArenaTheme.border,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
            child: Row(
              children: [
                SizedBox(
                  width: 30,
                  child: indexTag != null
                      ? Text(
                          indexTag!,
                          style: TextStyle(
                            fontFamily: ArenaTheme.fontDisplay,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: isActive
                                ? ArenaTheme.accent
                                : ArenaTheme.textDim,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        )
                      : Icon(
                          leadingIcon ?? Icons.place_rounded,
                          size: 16,
                          color: isActive
                              ? ArenaTheme.accent
                              : ArenaTheme.textMuted,
                        ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              city.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: ArenaTheme.fontDisplay,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: isActive
                                    ? ArenaTheme.accent
                                    : ArenaTheme.textLight,
                              ),
                            ),
                          ),
                          if (isActive) ...[
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.check_rounded,
                              size: 14,
                              color: ArenaTheme.accent,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle.isNotEmpty ? '$subtitle · $coords' : coords,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: ArenaTheme.fontBody,
                          fontSize: 11.5,
                          color: ArenaTheme.textMuted,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: pinTooltip,
                  onPressed: onToggleFavorite,
                  style: IconButton.styleFrom(
                    minimumSize: const Size(44, 44),
                  ),
                  icon: Icon(
                    isFavorite
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    size: 20,
                    color:
                        isFavorite ? ArenaTheme.accent : ArenaTheme.textDim,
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
