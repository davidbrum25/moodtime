import SwiftUI
import WidgetKit

// MARK: - Palette (BRUSAN Arena & Silicio v1.2)

private enum ArenaPalette {
  static let carbon = Color(red: 18.0 / 255.0, green: 17.0 / 255.0, blue: 16.0 / 255.0) // #121110
  static let surface = Color(red: 36.0 / 255.0, green: 32.0 / 255.0, blue: 27.0 / 255.0) // #24201B
  static let arena = Color(red: 244.0 / 255.0, green: 241.0 / 255.0, blue: 234.0 / 255.0) // #F4F1EA
  static let dorado = Color(red: 212.0 / 255.0, green: 163.0 / 255.0, blue: 89.0 / 255.0) // #D4A359
  static let cobalto = Color(red: 37.0 / 255.0, green: 137.0 / 255.0, blue: 189.0 / 255.0) // #2589BD

  static func accent(forStageHex hex: String?) -> Color {
    guard let hex = hex else { return dorado }
    let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
    guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else { return dorado }
    if cleaned.uppercased() == "121110" || cleaned.uppercased() == "1E1B17" {
      return cobalto
    }
    return Color(
      red: Double((value >> 16) & 0xFF) / 255.0,
      green: Double((value >> 8) & 0xFF) / 255.0,
      blue: Double(value & 0xFF) / 255.0
    )
  }
}

// MARK: - Shared Widget Data Model

struct MoodtimeWidgetData: Codable {
  let city: String
  let temp: Int?
  let stageId: String
  let stageIndex: String
  let stageTitle: String
  let condition: String
  let minTemp: Int?
  let maxTemp: Int?
  let wind: Int
  let rainProb: Int
  let unit: String
  let lang: String
  let updatedAt: String
  let hex: String

  static let placeholder = MoodtimeWidgetData(
    city: "Gualeguaychú",
    temp: 22,
    stageId: "despejado",
    stageIndex: "02",
    stageTitle: "DÍA DESPEJADO",
    condition: "Despejado",
    minTemp: 14,
    maxTemp: 25,
    wind: 12,
    rainProb: 10,
    unit: "C",
    lang: "es",
    updatedAt: "--:--",
    hex: "#D4A359"
  )

  private static func parseOptionalInt(_ value: Any?) -> Int? {
    if let number = value as? NSNumber {
      if CFGetTypeID(number) == CFBooleanGetTypeID() {
        return nil
      }
      return number.doubleValue.isFinite ? Int(number.doubleValue.rounded()) : nil
    }
    if let text = value as? String {
      let cleaned = text
        .replacingOccurrences(of: "°C", with: "")
        .replacingOccurrences(of: "°F", with: "")
        .replacingOccurrences(of: "°", with: "")
        .replacingOccurrences(of: "%", with: "")
        .replacingOccurrences(of: "km/h", with: "")
        .trimmingCharacters(in: .whitespacesAndNewlines)
      if cleaned.isEmpty || cleaned == "--" || cleaned == "—" {
        return nil
      }
      if let parsed = Int(cleaned) {
        return parsed
      }
      if let parsedDouble = Double(cleaned), parsedDouble.isFinite {
        return Int(parsedDouble.rounded())
      }
    }
    return nil
  }

  private static func parseInt(_ value: Any?, fallback: Int) -> Int {
    return parseOptionalInt(value) ?? fallback
  }

  static func loadFromAppGroup() -> MoodtimeWidgetData {
    guard let defaults = UserDefaults(suiteName: "group.ar.brusan.moodtime") else {
      return .placeholder
    }
    let rawData: Data?
    if let jsonString = defaults.string(forKey: "moodtime_widget_data") {
      rawData = jsonString.data(using: .utf8)
    } else {
      rawData = defaults.data(forKey: "moodtime_widget_data")
    }
    guard let data = rawData,
          let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
    else {
      return .placeholder
    }

    let parsedTemp: Int? = json.keys.contains("temp")
      ? parseOptionalInt(json["temp"])
      : placeholder.temp
    let parsedMinTemp: Int? = json.keys.contains("minTemp")
      ? parseOptionalInt(json["minTemp"])
      : placeholder.minTemp
    let parsedMaxTemp: Int? = json.keys.contains("maxTemp")
      ? parseOptionalInt(json["maxTemp"])
      : placeholder.maxTemp

    return MoodtimeWidgetData(
      city: (json["city"] as? String) ?? placeholder.city,
      temp: parsedTemp,
      stageId: (json["stageId"] as? String) ?? placeholder.stageId,
      stageIndex: (json["stageIndex"] as? String) ?? placeholder.stageIndex,
      stageTitle: (json["stageTitle"] as? String) ?? placeholder.stageTitle,
      condition: (json["condition"] as? String) ?? placeholder.condition,
      minTemp: parsedMinTemp,
      maxTemp: parsedMaxTemp,
      wind: parseInt(json["wind"], fallback: placeholder.wind),
      rainProb: parseInt(json["rainProb"], fallback: placeholder.rainProb),
      unit: (json["unit"] as? String) ?? placeholder.unit,
      lang: (json["lang"] as? String) ?? placeholder.lang,
      updatedAt: (json["updatedAt"] as? String) ?? placeholder.updatedAt,
      hex: (json["hex"] as? String) ?? placeholder.hex
    )
  }

  var stageAccent: Color {
    if stageId == "lluvia" || stageId == "parcial" || stageId == "tormenta" {
      return ArenaPalette.cobalto
    }
    if stageId == "despejado" || stageId == "amanecer" {
      return ArenaPalette.dorado
    }
    if stageId == "nieve" {
      return ArenaPalette.arena
    }
    return ArenaPalette.accent(forStageHex: hex)
  }

  var tempDisplay: String { temp.map { "\($0)°" } ?? "--°" }
  var rangeDisplay: String {
    let minStr = minTemp.map { "\($0)°" } ?? "--°"
    let maxStr = maxTemp.map { "\($0)°" } ?? "--°"
    return "\(minStr) / \(maxStr)"
  }
  var windDisplay: String { "\(wind) km/h" }
  var rainDisplay: String { "\(rainProb)%" }
  var isEnglish: Bool { lang.lowercased().hasPrefix("en") }
}

// MARK: - Timeline Provider

struct MoodtimeWidgetEntry: TimelineEntry {
  let date: Date
  let data: MoodtimeWidgetData
}

struct MoodtimeWidgetProvider: TimelineProvider {
  func placeholder(in context: Context) -> MoodtimeWidgetEntry {
    MoodtimeWidgetEntry(date: Date(), data: .placeholder)
  }

  func getSnapshot(in context: Context, completion: @escaping (MoodtimeWidgetEntry) -> Void) {
    let data = context.isPreview ? .placeholder : MoodtimeWidgetData.loadFromAppGroup()
    completion(MoodtimeWidgetEntry(date: Date(), data: data))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<MoodtimeWidgetEntry>) -> Void) {
    let entry = MoodtimeWidgetEntry(date: Date(), data: MoodtimeWidgetData.loadFromAppGroup())
    let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
    completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
  }
}

// MARK: - Views (Strict 0px Arena & Silicio Geometry)

struct MoodtimeWidgetEntryView: View {
  @Environment(\.widgetFamily) private var family
  let entry: MoodtimeWidgetEntry

  var body: some View {
    switch family {
    case .systemMedium:
      MediumWidgetView(data: entry.data)
    case .systemSmall:
      SmallWidgetView(data: entry.data)
    default:
      if #available(iOSApplicationExtension 16.0, *), family == .accessoryRectangular {
        AccessoryRectangularWidgetView(data: entry.data)
      } else {
        SmallWidgetView(data: entry.data)
      }
    }
  }
}

private struct SmallWidgetView: View {
  let data: MoodtimeWidgetData

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Rectangle()
        .fill(data.stageAccent)
        .frame(height: 3)

      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 4) {
          Text(data.stageIndex)
            .font(.system(size: 10, weight: .black, design: .monospaced))
            .foregroundColor(data.stageAccent)
          Text(data.city.uppercased())
            .font(.system(size: 10, weight: .bold))
            .tracking(0.8)
            .foregroundColor(ArenaPalette.arena.opacity(0.85))
            .lineLimit(1)
        }

        Spacer(minLength: 0)

        Text(data.tempDisplay)
          .font(.system(size: 46, weight: .black))
          .foregroundColor(ArenaPalette.arena)
          .minimumScaleFactor(0.75)
          .lineLimit(1)

        Text(data.condition.uppercased())
          .font(.system(size: 9, weight: .bold))
          .tracking(0.6)
          .foregroundColor(ArenaPalette.arena.opacity(0.72))
          .lineLimit(1)

        HStack {
          Text(data.rangeDisplay)
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundColor(ArenaPalette.arena.opacity(0.75))
          Spacer()
          Text(data.rainDisplay)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundColor(ArenaPalette.cobalto)
        }
      }
      .moodtimeLegacyPadding(12)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(ArenaPalette.carbon)
    .overlay(
      Rectangle()
        .stroke(ArenaPalette.dorado.opacity(0.28), lineWidth: 1)
    )
    .widgetURL(URL(string: "moodtime://stage/\(data.stageId)"))
    .moodtimeWidgetBackground(ArenaPalette.carbon)
  }
}

private struct MediumWidgetView: View {
  let data: MoodtimeWidgetData

  var body: some View {
    VStack(spacing: 0) {
      Rectangle()
        .fill(data.stageAccent)
        .frame(height: 3)

      HStack(alignment: .top, spacing: 14) {
        VStack(alignment: .leading, spacing: 4) {
          HStack(spacing: 6) {
            Text(data.stageIndex)
              .font(.system(size: 10, weight: .black, design: .monospaced))
              .padding(.horizontal, 5)
              .padding(.vertical, 2)
              .background(data.stageAccent)
              .foregroundColor(ArenaPalette.carbon)
            Text(data.city.uppercased())
              .font(.system(size: 11, weight: .bold))
              .tracking(1.0)
              .foregroundColor(ArenaPalette.arena)
              .lineLimit(1)
          }

          Spacer(minLength: 0)

          Text(data.tempDisplay)
            .font(.system(size: 52, weight: .black))
            .foregroundColor(ArenaPalette.arena)
            .minimumScaleFactor(0.75)
            .lineLimit(1)

          Text(data.stageTitle)
            .font(.system(size: 10, weight: .bold))
            .tracking(0.9)
            .foregroundColor(data.stageAccent)
            .lineLimit(1)
        }

        Spacer(minLength: 4)

        VStack(alignment: .trailing, spacing: 8) {
          Text(data.condition)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(ArenaPalette.arena.opacity(0.9))
            .lineLimit(1)

          Rectangle()
            .fill(ArenaPalette.arena.opacity(0.14))
            .frame(height: 1)

          MetricRow(
            label: data.isEnglish ? "RANGE" : "RANGO",
            value: data.rangeDisplay,
            accent: ArenaPalette.arena
          )
          MetricRow(
            label: data.isEnglish ? "WIND" : "VIENTO",
            value: data.windDisplay,
            accent: ArenaPalette.dorado
          )
          MetricRow(
            label: data.isEnglish ? "RAIN" : "LLUVIA",
            value: data.rainDisplay,
            accent: ArenaPalette.cobalto
          )

          Spacer(minLength: 0)

          Text(data.updatedAt)
            .font(.system(size: 9, weight: .medium, design: .monospaced))
            .foregroundColor(ArenaPalette.arena.opacity(0.45))
        }
        .frame(width: 118)
      }
      .moodtimeLegacyPadding(14)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(ArenaPalette.carbon)
    .overlay(
      Rectangle()
        .stroke(ArenaPalette.dorado.opacity(0.28), lineWidth: 1)
    )
    .widgetURL(URL(string: "moodtime://stage/\(data.stageId)"))
    .moodtimeWidgetBackground(ArenaPalette.carbon)
  }
}

private struct MetricRow: View {
  let label: String
  let value: String
  let accent: Color

  var body: some View {
    HStack {
      Text(label)
        .font(.system(size: 9, weight: .bold))
        .tracking(0.6)
        .foregroundColor(ArenaPalette.arena.opacity(0.55))
      Spacer()
      Text(value)
        .font(.system(size: 11, weight: .bold, design: .monospaced))
        .foregroundColor(accent)
        .lineLimit(1)
    }
  }
}

@available(iOSApplicationExtension 16.0, *)
private struct AccessoryRectangularWidgetView: View {
  let data: MoodtimeWidgetData

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 4) {
        Text(data.stageIndex)
          .font(.system(size: 10, weight: .black, design: .monospaced))
        Text(data.city.uppercased())
          .font(.system(size: 10, weight: .bold))
          .lineLimit(1)
      }
      HStack(alignment: .firstTextBaseline, spacing: 6) {
        Text(data.tempDisplay)
          .font(.system(size: 22, weight: .black))
        Text(data.condition)
          .font(.system(size: 11, weight: .medium))
          .lineLimit(1)
      }
      Text("\(data.rangeDisplay) · \(data.rainDisplay)")
        .font(.system(size: 10, weight: .medium, design: .monospaced))
        .opacity(0.85)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .widgetURL(URL(string: "moodtime://stage/\(data.stageId)"))
  }
}

// MARK: - Widget Definition

struct MoodtimeWidget: Widget {
  let kind: String = "MoodtimeWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: MoodtimeWidgetProvider()) { entry in
      MoodtimeWidgetEntryView(entry: entry)
    }
    .configurationDisplayName("Moodtime")
    .description("Arena & Silicio live weather stage, temperature, and forecast metrics.")
    .supportedFamilies(Self.supportedFamilies)
  }

  private static var supportedFamilies: [WidgetFamily] {
    if #available(iOSApplicationExtension 16.0, *) {
      return [.systemSmall, .systemMedium, .accessoryRectangular]
    }
    return [.systemSmall, .systemMedium]
  }
}

// MARK: - Availability Helpers

private extension View {
  @ViewBuilder
  func moodtimeWidgetBackground(_ color: Color) -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      self.containerBackground(color, for: .widget)
    } else {
      self.background(color)
    }
  }

  @ViewBuilder
  func moodtimeLegacyPadding(_ amount: CGFloat) -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      self
    } else {
      self.padding(amount)
    }
  }
}
