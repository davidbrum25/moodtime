/// User preferences for severe weather alerts and daily morning briefs.
library;

class AlertSettings {
  const AlertSettings({
    this.stormAlerts = true,
    this.rainAlerts = true,
    this.highUvAlerts = true,
    this.dailyBriefEnabled = false,
    this.dailyBriefHour = 7,
    this.dailyBriefMinute = 30,
  });

  final bool stormAlerts;
  final bool rainAlerts;
  final bool highUvAlerts;
  final bool dailyBriefEnabled;
  final int dailyBriefHour;
  final int dailyBriefMinute;

  String get formattedDailyBriefTime {
    final hh = dailyBriefHour.clamp(0, 23).toString().padLeft(2, '0');
    final mm = dailyBriefMinute.clamp(0, 59).toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  bool get anyEnabled =>
      stormAlerts || rainAlerts || highUvAlerts || dailyBriefEnabled;

  AlertSettings copyWith({
    bool? stormAlerts,
    bool? rainAlerts,
    bool? highUvAlerts,
    bool? dailyBriefEnabled,
    int? dailyBriefHour,
    int? dailyBriefMinute,
  }) {
    return AlertSettings(
      stormAlerts: stormAlerts ?? this.stormAlerts,
      rainAlerts: rainAlerts ?? this.rainAlerts,
      highUvAlerts: highUvAlerts ?? this.highUvAlerts,
      dailyBriefEnabled: dailyBriefEnabled ?? this.dailyBriefEnabled,
      dailyBriefHour: (dailyBriefHour ?? this.dailyBriefHour).clamp(0, 23),
      dailyBriefMinute:
          (dailyBriefMinute ?? this.dailyBriefMinute).clamp(0, 59),
    );
  }

  Map<String, dynamic> toJson() => {
        'stormAlerts': stormAlerts,
        'rainAlerts': rainAlerts,
        'highUvAlerts': highUvAlerts,
        'dailyBriefEnabled': dailyBriefEnabled,
        'dailyBriefHour': dailyBriefHour,
        'dailyBriefMinute': dailyBriefMinute,
      };

  factory AlertSettings.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AlertSettings();
    final hour = json['dailyBriefHour'];
    final minute = json['dailyBriefMinute'];
    return AlertSettings(
      stormAlerts: json['stormAlerts'] != false,
      rainAlerts: json['rainAlerts'] != false,
      highUvAlerts: json['highUvAlerts'] != false,
      dailyBriefEnabled: json['dailyBriefEnabled'] == true,
      dailyBriefHour: hour is num ? hour.toInt().clamp(0, 23) : 7,
      dailyBriefMinute: minute is num ? minute.toInt().clamp(0, 59) : 30,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AlertSettings &&
        other.stormAlerts == stormAlerts &&
        other.rainAlerts == rainAlerts &&
        other.highUvAlerts == highUvAlerts &&
        other.dailyBriefEnabled == dailyBriefEnabled &&
        other.dailyBriefHour == dailyBriefHour &&
        other.dailyBriefMinute == dailyBriefMinute;
  }

  @override
  int get hashCode => Object.hash(
        stormAlerts,
        rainAlerts,
        highUvAlerts,
        dailyBriefEnabled,
        dailyBriefHour,
        dailyBriefMinute,
      );
}
