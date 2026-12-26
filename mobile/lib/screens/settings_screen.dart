/// Arena & Silicio v1.2 grouped settings, alerts, live Home Screen Widget
/// showcase, privacy links, and BRUSAN credits.
library;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../engine/stage_engine.dart';
import '../l10n/app_strings.dart';
import '../models/stage.dart';
import '../models/weather_models.dart';
import '../services/weather_controller.dart';
import '../theme/arena_theme.dart';
import '../widgets/mini_weather_icon.dart';
import '../widgets/moodtime_isotype.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
    this.scrollToWidgets = false,
  });

  final WeatherController controller;
  final bool scrollToWidgets;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _widgetsSectionKey = GlobalKey();
  bool _hasAutoScrolled = false;

  @override
  void initState() {
    super.initState();
    if (widget.scrollToWidgets) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToWidgets());
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToWidgets() {
    if (_hasAutoScrolled || !mounted) return;
    final ctx = _widgetsSectionKey.currentContext;
    if (ctx != null) {
      _hasAutoScrolled = true;
      Scrollable.ensureVisible(
        ctx,
        duration: Duration.zero,
        alignment: 0.04,
      );
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: ArenaTheme.surfaceElevated,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.zero,
            side: BorderSide(
              color: isError ? ArenaTheme.error : ArenaTheme.borderAccent,
              width: 1,
            ),
          ),
          content: Text(
            message,
            style: TextStyle(
              fontFamily: ArenaTheme.fontBody,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isError ? ArenaTheme.error : ArenaTheme.textLight,
            ),
          ),
        ),
      );
  }

  Future<void> _openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return;
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        _showSnack(rawUrl, isError: false);
      }
    } catch (_) {
      if (mounted) {
        _showSnack(rawUrl, isError: true);
      }
    }
  }

  Future<void> _pickDailyBriefTime(WeatherController ctrl) async {
    final current = ctrl.alertSettings;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: current.dailyBriefHour,
        minute: current.dailyBriefMinute,
      ),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: ArenaTheme.accent,
              onPrimary: ArenaTheme.bgDark,
              surface: ArenaTheme.surfaceElevated,
              onSurface: ArenaTheme.textLight,
            ),
            dialogTheme: const DialogThemeData(
              backgroundColor: ArenaTheme.bgDark,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.zero),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;
    if (ctrl.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    await ctrl.updateAlertSettings(
      current.copyWith(
        dailyBriefHour: picked.hour,
        dailyBriefMinute: picked.minute,
        dailyBriefEnabled: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final s = ctrl.strings;
        final lang = ctrl.resolvedLocale;
        final alerts = ctrl.alertSettings;
        final canPop = Navigator.of(context).canPop();
        final sysLang = Localizations.localeOf(context).languageCode;

        return Scaffold(
          backgroundColor: ArenaTheme.bgDark,
          appBar: AppBar(
            backgroundColor: ArenaTheme.bgDark,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            scrolledUnderElevation: 0,
            automaticallyImplyLeading: false,
            leading: canPop
                ? IconButton(
                    tooltip: s.back,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: ArenaTheme.textLight,
                    ),
                  )
                : null,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.isEn ? 'PREFERENCES' : 'CONFIGURACIÓN',
                  style: const TextStyle(
                    fontFamily: ArenaTheme.fontBody,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.0,
                    color: ArenaTheme.accent,
                  ),
                ),
                Text(
                  s.settingsTitle,
                  style: const TextStyle(
                    fontFamily: ArenaTheme.fontDisplay,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: ArenaTheme.textLight,
                  ),
                ),
              ],
            ),
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(
                height: 1,
                thickness: 1,
                color: ArenaTheme.border,
              ),
            ),
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                    // Language & Temperature Unit
                    _GroupLabel(label: s.languageLabel),
                    _SegmentedBar<AppLocalePref>(
                      value: ctrl.localePref,
                      items: [
                        (value: AppLocalePref.auto, label: s.langAuto),
                        (value: AppLocalePref.es, label: s.langEs),
                        (value: AppLocalePref.en, label: s.langEn),
                      ],
                      onSelected: (pref) {
                        if (ctrl.hapticsEnabled) {
                          HapticFeedback.selectionClick();
                        }
                        ctrl.setLocalePref(pref, systemLanguageCode: sysLang);
                      },
                    ),

                    const SizedBox(height: 18),
                    _GroupLabel(label: s.unitLabel),
                    _SegmentedBar<TempUnit>(
                      value: ctrl.unit,
                      items: [
                        (value: TempUnit.c, label: '${s.unitCelsius} · Celsius'),
                        (value: TempUnit.f, label: '${s.unitFahrenheit} · Fahrenheit'),
                      ],
                      onSelected: (unit) {
                        if (ctrl.hapticsEnabled) {
                          HapticFeedback.selectionClick();
                        }
                        ctrl.setUnit(unit);
                      },
                    ),

                    // Experience Toggles
                    const SizedBox(height: 26),
                    _GroupLabel(label: s.appearanceSection),
                    _SettingsPanel(
                      children: [
                        _ToggleRow(
                          icon: Icons.motion_photos_on_rounded,
                          title: s.motionLabel,
                          subtitle: ctrl.motionPaused
                              ? s.motionPaused
                              : s.motionActive,
                          value: !ctrl.motionPaused,
                          onChanged: (val) {
                            if (ctrl.hapticsEnabled) {
                              HapticFeedback.selectionClick();
                            }
                            ctrl.setMotionPaused(!val);
                          },
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: ArenaTheme.border,
                        ),
                        _ToggleRow(
                          icon: Icons.screen_rotation_alt_rounded,
                          title: s.parallaxLabel,
                          subtitle: s.isEn
                              ? 'Subtle depth responding to device tilt'
                              : 'Profundidad sutil al inclinar el dispositivo',
                          value: ctrl.parallaxEnabled,
                          onChanged: (val) {
                            if (ctrl.hapticsEnabled) {
                              HapticFeedback.selectionClick();
                            }
                            ctrl.setParallaxEnabled(val);
                          },
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: ArenaTheme.border,
                        ),
                        _ToggleRow(
                          icon: Icons.vibration_rounded,
                          title: s.hapticsLabel,
                          subtitle: s.isEn
                              ? 'Tactile feedback on controls and stage switches'
                              : 'Respuesta táctil en controles y cambio de etapa',
                          value: ctrl.hapticsEnabled,
                          onChanged: (val) => ctrl.setHapticsEnabled(val),
                        ),
                      ],
                    ),

                    // Alerts & Daily Brief
                    const SizedBox(height: 26),
                    _GroupLabel(
                      label: s.alertsTitle,
                      caption: s.alertsSubtitle,
                    ),
                    _SettingsPanel(
                      children: [
                        _ToggleRow(
                          icon: Icons.thunderstorm_rounded,
                          title: s.stormAlertsLabel,
                          subtitle: s.stormAlertsDesc,
                          value: alerts.stormAlerts,
                          onChanged: (val) => ctrl.updateAlertSettings(
                            alerts.copyWith(stormAlerts: val),
                          ),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: ArenaTheme.border,
                        ),
                        _ToggleRow(
                          icon: Icons.water_drop_rounded,
                          title: s.rainAlertsLabel,
                          subtitle: s.rainAlertsDesc,
                          value: alerts.rainAlerts,
                          onChanged: (val) => ctrl.updateAlertSettings(
                            alerts.copyWith(rainAlerts: val),
                          ),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: ArenaTheme.border,
                        ),
                        _ToggleRow(
                          icon: Icons.wb_sunny_rounded,
                          title: s.highUvAlertsLabel,
                          subtitle: s.highUvAlertsDesc,
                          value: alerts.highUvAlerts,
                          onChanged: (val) => ctrl.updateAlertSettings(
                            alerts.copyWith(highUvAlerts: val),
                          ),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: ArenaTheme.border,
                        ),
                        _ToggleRow(
                          icon: Icons.schedule_rounded,
                          title: s.dailyBriefLabel,
                          subtitle: s.dailyBriefDesc,
                          value: alerts.dailyBriefEnabled,
                          onChanged: (val) => ctrl.updateAlertSettings(
                            alerts.copyWith(dailyBriefEnabled: val),
                          ),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: ArenaTheme.border,
                        ),
                        _ActionRow(
                          icon: Icons.access_time_rounded,
                          title: s.dailyBriefTimeLabel,
                          trailingText: alerts.formattedDailyBriefTime,
                          onTap: () => _pickDailyBriefTime(ctrl),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: ArenaTheme.border,
                        ),
                        _ActionRow(
                          icon: Icons.notifications_active_outlined,
                          title: s.sendTestNotification,
                          accentColor: ArenaTheme.accent,
                          onTap: () async {
                            if (ctrl.hapticsEnabled) {
                              HapticFeedback.selectionClick();
                            }
                            final sent = await ctrl.sendTestNotification();
                            _showSnack(
                              sent
                                  ? s.testNotificationSent
                                  : s.testNotificationUnavailable,
                              isError: !sent,
                            );
                          },
                        ),
                      ],
                    ),

                    // Home Screen Widgets Showcase
                    const SizedBox(height: 26),
                    Container(
                      key: _widgetsSectionKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _GroupLabel(
                            label: s.widgetsTitle,
                            caption: s.widgetsSubtitle,
                          ),
                          _WidgetShowcaseCard(
                            controller: ctrl,
                            lang: lang,
                            onSync: () async {
                              if (ctrl.hapticsEnabled) {
                                HapticFeedback.selectionClick();
                              }
                              await ctrl.syncWidgetData();
                              _showSnack(s.widgetSynced);
                            },
                            onPin: () async {
                              if (ctrl.hapticsEnabled) {
                                HapticFeedback.selectionClick();
                              }
                              final ok = !kIsWeb && await ctrl.requestPinWidget();
                              _showSnack(
                                ok
                                    ? s.widgetPinRequested
                                    : s.widgetPinUnsupported,
                              );
                            },
                          ),
                        ],
                      ),
                    ),

                    // Data & Cache
                    const SizedBox(height: 26),
                    _GroupLabel(label: s.dataSection),
                    _SettingsPanel(
                      children: [
                        _ActionRow(
                          icon: Icons.delete_sweep_outlined,
                          title: s.clearCacheLabel,
                          onTap: () async {
                            await ctrl.clearCache();
                            _showSnack(s.cacheCleared);
                          },
                        ),
                      ],
                    ),

                    // Privacy & About
                    const SizedBox(height: 26),
                    _GroupLabel(label: s.aboutSection),
                    _SettingsPanel(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            s.privacySummary,
                            style: const TextStyle(
                              fontFamily: ArenaTheme.fontBody,
                              fontSize: 13,
                              height: 1.45,
                              color: ArenaTheme.textMuted,
                            ),
                          ),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: ArenaTheme.border,
                        ),
                        _ActionRow(
                          icon: Icons.privacy_tip_outlined,
                          title: s.privacyPolicyLabel,
                          trailingText: 'brusan.ar',
                          onTap: () => _openUrl(AppStrings.privacyUrl),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: ArenaTheme.border,
                        ),
                        _ActionRow(
                          icon: Icons.public_rounded,
                          title: s.websiteLabel,
                          trailingText: 'brusan.ar',
                          onTap: () => _openUrl(AppStrings.websiteUrl),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: ArenaTheme.border,
                        ),
                        _ActionRow(
                          icon: Icons.mail_outline_rounded,
                          title: s.contactSupportLabel,
                          subtitleText: AppStrings.contactEmail,
                          onTap: () => _openUrl('mailto:${AppStrings.contactEmail}'),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 1,
                          color: ArenaTheme.border,
                        ),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              const MoodtimeIsotype(
                                size: 22,
                                color: ArenaTheme.textLight,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      AppStrings.brandStudio,
                                      style: TextStyle(
                                        fontFamily: ArenaTheme.fontDisplay,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: ArenaTheme.textLight,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${s.dataAttribution} · ${s.versionLabel} ${AppStrings.appVersionLabel}',
                                      style: const TextStyle(
                                        fontFamily: ArenaTheme.fontBody,
                                        fontSize: 11.5,
                                        color: ArenaTheme.textDim,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _GroupLabel extends StatelessWidget {
  const _GroupLabel({
    required this.label,
    this.caption,
  });

  final String label;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontFamily: ArenaTheme.fontBody,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.8,
              color: ArenaTheme.accent,
            ),
          ),
          if (caption != null) ...[
            const SizedBox(height: 3),
            Text(
              caption!,
              style: const TextStyle(
                fontFamily: ArenaTheme.fontBody,
                fontSize: 12,
                color: ArenaTheme.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ArenaTheme.surfaceElevated,
        border: Border.all(color: ArenaTheme.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _SegmentedBar<T> extends StatelessWidget {
  const _SegmentedBar({
    required this.value,
    required this.items,
    required this.onSelected,
  });

  final T value;
  final List<({T value, String label})> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ArenaTheme.surfaceElevated,
        border: Border.all(color: ArenaTheme.border, width: 1),
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Container(
                width: 1,
                height: 46,
                color: ArenaTheme.border,
              ),
            Expanded(
              child: InkWell(
                onTap: () => onSelected(items[i].value),
                child: Container(
                  height: 46,
                  color: items[i].value == value
                      ? ArenaTheme.accent
                      : Colors.transparent,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    items[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: ArenaTheme.fontBody,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: items[i].value == value
                          ? ArenaTheme.bgDark
                          : ArenaTheme.textLight,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Icon(icon, size: 19, color: ArenaTheme.textMuted),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontFamily: ArenaTheme.fontBody,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ArenaTheme.textLight,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontFamily: ArenaTheme.fontBody,
                      fontSize: 11.5,
                      color: ArenaTheme.textDim,
                    ),
                  ),
                ],
              ),
            ),
            Switch.adaptive(
              value: value,
              activeThumbColor: ArenaTheme.accent,
              activeTrackColor: ArenaTheme.accent.withValues(alpha: 0.35),
              inactiveThumbColor: ArenaTheme.textDim,
              inactiveTrackColor: ArenaTheme.bgDark,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitleText,
    this.trailingText,
    this.accentColor,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final String? subtitleText;
  final String? trailingText;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final color = accentColor ?? ArenaTheme.textLight;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 19, color: accentColor ?? ArenaTheme.textMuted),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: ArenaTheme.fontBody,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: color,
                    ),
                  ),
                  if (subtitleText != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitleText!,
                      style: const TextStyle(
                        fontFamily: ArenaTheme.fontBody,
                        fontSize: 12,
                        color: ArenaTheme.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailingText != null) ...[
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  trailingText!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: ArenaTheme.fontBody,
                    fontSize: 12,
                    color: ArenaTheme.textMuted,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
            const SizedBox(width: 6),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: ArenaTheme.textDim,
            ),
          ],
        ),
      ),
    );
  }
}

class _WidgetShowcaseCard extends StatelessWidget {
  const _WidgetShowcaseCard({
    required this.controller,
    required this.lang,
    required this.onSync,
    required this.onPin,
  });

  final WeatherController controller;
  final String lang;
  final VoidCallback onSync;
  final VoidCallback onPin;

  @override
  Widget build(BuildContext context) {
    final s = controller.strings;
    final stage = controller.activeStage;
    final weather = controller.weather;
    final current = weather?.current;
    final today = (weather?.daily.isNotEmpty ?? false) ? weather!.daily.first : null;
    final unit = controller.unit;

    final tempVal = formatTemp(current?.temp, unit: unit, includeUnit: false);
    final minVal = formatTemp(today?.tempMin, unit: unit, includeUnit: false);
    final maxVal = formatTemp(today?.tempMax, unit: unit, includeUnit: false);
    final condition = current != null
        ? describeWmoCode(current.weatherCode, isDay: current.isDay, lang: lang)
        : stage.shortLabel(lang);
    final windKmh = jsRound(current?.windSpeed ?? 0);
    final rainProb = (current?.precipProbability ?? 0) > 0
        ? current!.precipProbability
        : (today?.precipProbMax ?? 0);
    final updatedAt = formatClockTime(current?.timeIso);

    final isClear = stage.id == StageId.despejado;
    final badgeAccent = isClear ? ArenaTheme.accent : Color(stage.colorValue == 0xFF121110 ? 0xFFD4A359 : stage.colorValue);

    return Container(
      decoration: BoxDecoration(
        color: ArenaTheme.surfaceElevated,
        border: Border.all(color: ArenaTheme.border, width: 1),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 4x2 Medium Preview matching Android moodtime_widget.xml / iOS WidgetKit
          Text(
            s.widgetMedium.toUpperCase(),
            style: const TextStyle(
              fontFamily: ArenaTheme.fontBody,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.6,
              color: ArenaTheme.textDim,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: ArenaTheme.bgDark,
              border: Border.all(
                color: ArenaTheme.borderStrong.withValues(alpha: 0.25),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top accent bar matching stage hex.
                Container(
                  height: 3,
                  color: badgeAccent,
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const MoodtimeIsotype(
                                  size: 14,
                                  color: ArenaTheme.textLight,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    controller.location.name.toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontFamily: ArenaTheme.fontBody,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.4,
                                      color: ArenaTheme.textMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  tempVal,
                                  style: const TextStyle(
                                    fontFamily: ArenaTheme.fontDisplay,
                                    fontSize: 42,
                                    fontWeight: FontWeight.w900,
                                    height: 0.92,
                                    color: ArenaTheme.textLight,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: MiniWeatherIcon(
                                    weatherCode: current?.weatherCode ?? 0,
                                    isDay: current?.isDay ?? 1,
                                    size: 20,
                                    color: badgeAccent,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              condition,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: ArenaTheme.fontBody,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: ArenaTheme.textLight,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: ArenaTheme.surface,
                              border: Border.all(
                                color: badgeAccent.withValues(alpha: 0.6),
                                width: 1,
                              ),
                            ),
                            child: Text(
                              '${stage.index} / ${stage.shortLabel(lang).toUpperCase()}',
                              style: TextStyle(
                                fontFamily: ArenaTheme.fontBody,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                                color: badgeAccent,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '$minVal / $maxVal${unit.code}',
                            style: const TextStyle(
                              fontFamily: ArenaTheme.fontBody,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: ArenaTheme.textLight,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$rainProb% · $windKmh km/h',
                            style: const TextStyle(
                              fontFamily: ArenaTheme.fontBody,
                              fontSize: 11,
                              color: ArenaTheme.textMuted,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            updatedAt,
                            style: const TextStyle(
                              fontFamily: ArenaTheme.fontBody,
                              fontSize: 10,
                              color: ArenaTheme.textDim,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 2x2 Small Preview
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.widgetSmall.toUpperCase(),
                    style: const TextStyle(
                      fontFamily: ArenaTheme.fontBody,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.6,
                      color: ArenaTheme.textDim,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: 142,
                    height: 142,
                    decoration: BoxDecoration(
                      color: ArenaTheme.bgDark,
                      border: Border.all(
                        color: ArenaTheme.borderStrong.withValues(alpha: 0.25),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(height: 3, color: badgeAccent),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      stage.index,
                                      style: TextStyle(
                                        fontFamily: ArenaTheme.fontDisplay,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: badgeAccent,
                                      ),
                                    ),
                                    MiniWeatherIcon(
                                      weatherCode: current?.weatherCode ?? 0,
                                      isDay: current?.isDay ?? 1,
                                      size: 16,
                                      color: ArenaTheme.textLight,
                                    ),
                                  ],
                                ),
                                Text(
                                  tempVal,
                                  style: const TextStyle(
                                    fontFamily: ArenaTheme.fontDisplay,
                                    fontSize: 36,
                                    fontWeight: FontWeight.w900,
                                    height: 0.95,
                                    color: ArenaTheme.textLight,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                                Text(
                                  controller.location.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontFamily: ArenaTheme.fontBody,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: ArenaTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ElevatedButton.icon(
                        onPressed: onPin,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: ArenaTheme.accent,
                          foregroundColor: ArenaTheme.bgDark,
                          minimumSize: const Size(0, 44),
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.zero,
                          ),
                          elevation: 0,
                        ),
                        icon: const Icon(Icons.widgets_outlined, size: 17),
                        label: Text(
                          s.pinWidgetButton,
                          style: const TextStyle(
                            fontFamily: ArenaTheme.fontBody,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: onSync,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: ArenaTheme.textLight,
                          minimumSize: const Size(0, 44),
                          side: const BorderSide(
                            color: ArenaTheme.borderStrong,
                            width: 1,
                          ),
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.zero,
                          ),
                        ),
                        icon: const Icon(Icons.sync_rounded, size: 17),
                        label: Text(
                          s.syncWidgetNow,
                          style: const TextStyle(
                            fontFamily: ArenaTheme.fontBody,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
