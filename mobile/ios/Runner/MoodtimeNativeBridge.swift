import BackgroundTasks
import CoreLocation
import CoreMotion
import Flutter
import Photos
import QuartzCore
import UIKit
import UniformTypeIdentifiers
import UserNotifications
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Native iOS bridge exposing sensors, App Group WidgetKit sync, Photo Library export,
/// and BGAppRefreshTask weather updates to Flutter via MethodChannel and EventChannel.
final class MoodtimeNativeBridge: NSObject, FlutterStreamHandler, CLLocationManagerDelegate {
  static let shared = MoodtimeNativeBridge()

  static let methodChannelName = "ar.brusan.moodtime/native"
  static let sensorChannelName = "ar.brusan.moodtime/sensors"
  static let appGroupId = "group.ar.brusan.moodtime"
  static let widgetDataKey = "moodtime_widget_data"
  static let syncConfigKey = "moodtime_sync_config"
  static let lastAlertTimestampKey = "moodtime_last_alert_ts"
  static let refreshTaskIdentifier = "ar.brusan.moodtime.weather-refresh"

  private let motionManager = CMMotionManager()
  private let altimeter = CMAltimeter()
  private var locationManager: CLLocationManager?

  private var methodChannel: FlutterMethodChannel?
  private var sensorChannel: FlutterEventChannel?
  private var eventSink: FlutterEventSink?
  private var isRegistered = false
  private var didRegisterBgTask = false
  private var isObservingLifecycle = false
  private var sensorsActive = false

  private var latestPressureHpa: Double?
  private var latestHeadingDeg: Double?
  private var tiltX: Double = 0.0
  private var tiltY: Double = 0.0
  private var lastEmitTime: CFTimeInterval = 0.0
  private let minEmitInterval: CFTimeInterval = 1.0 / 30.0
  private let tiltSmoothingAlpha: Double = 0.2

  private override init() {
    super.init()
  }

  func register(with registry: FlutterPluginRegistry) {
    guard !isRegistered else { return }
    guard let registrar = registry.registrar(forPlugin: "MoodtimeNativeBridge") else { return }
    let messenger = registrar.messenger()

    let method = FlutterMethodChannel(
      name: Self.methodChannelName,
      binaryMessenger: messenger
    )
    method.setMethodCallHandler { [weak self] call, result in
      self?.handleMethodCall(call, result: result)
    }

    let events = FlutterEventChannel(
      name: Self.sensorChannelName,
      binaryMessenger: messenger
    )
    events.setStreamHandler(self)

    self.methodChannel = method
    self.sensorChannel = events
    self.isRegistered = true
    observeLifecycleNotifications()
  }

  func registerBackgroundTasks() {
    guard !didRegisterBgTask else { return }
    didRegisterBgTask = true
    BGTaskScheduler.shared.register(
      forTaskWithIdentifier: Self.refreshTaskIdentifier,
      using: nil
    ) { [weak self] task in
      guard let refreshTask = task as? BGAppRefreshTask else {
        task.setTaskCompleted(success: false)
        return
      }
      self?.handleWeatherRefreshTask(refreshTask)
    }
  }

  // MARK: - MethodChannel

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getSensorCapabilities":
      result([
        "hasBarometer": CMAltimeter.isRelativeAltitudeAvailable(),
        "hasCompass": CLLocationManager.headingAvailable(),
        "hasGyroscope": motionManager.isDeviceMotionAvailable,
        "hasLight": false,
      ])

    case "updateWidgetData":
      guard let args = call.arguments as? [String: Any] else {
        result(false)
        return
      }
      let ok = saveWidgetPayload(args)
      if ok {
        reloadAllWidgetTimelines()
      }
      result(ok)

    case "saveImageToGallery":
      guard let args = call.arguments as? [String: Any],
            let typedData = args["bytes"] as? FlutterStandardTypedData
      else {
        result(false)
        return
      }
      let filename = (args["filename"] as? String) ?? "moodtime-capture.png"
      saveImageToPhotoLibrary(data: typedData.data, filename: filename) { success in
        DispatchQueue.main.async {
          result(success)
        }
      }

    case "scheduleBackgroundSync":
      guard let config = call.arguments as? [String: Any] else {
        result(false)
        return
      }
      let ok = updateBackgroundSync(config: config)
      result(ok)

    case "requestPinWidget":
      result(false)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - EventChannel (Sensors)

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    eventSink = events
    startSensors()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    eventSink = nil
    stopSensors()
    return nil
  }

  private func startSensors() {
    guard !sensorsActive, eventSink != nil else { return }
    sensorsActive = true
    lastEmitTime = 0.0

    if CMAltimeter.isRelativeAltitudeAvailable() {
      altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] data, _ in
        guard let self = self, let pressureKpa = data?.pressure.doubleValue else { return }
        self.latestPressureHpa = pressureKpa * 10.0
        self.emitSensorSnapshotIfDue()
      }
    }

    if motionManager.isDeviceMotionAvailable {
      motionManager.deviceMotionUpdateInterval = minEmitInterval
      motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
        guard let self = self, let attitude = motion?.attitude else { return }
        let normalizedX = Self.clamp(attitude.roll / (.pi / 4.0), min: -1.0, max: 1.0)
        let normalizedY = Self.clamp(attitude.pitch / (.pi / 4.0), min: -1.0, max: 1.0)
        self.tiltX += (normalizedX - self.tiltX) * self.tiltSmoothingAlpha
        self.tiltY += (normalizedY - self.tiltY) * self.tiltSmoothingAlpha
        self.emitSensorSnapshotIfDue()
      }
    }

    if CLLocationManager.headingAvailable() {
      if locationManager == nil {
        let manager = CLLocationManager()
        manager.delegate = self
        manager.headingFilter = 1.0
        locationManager = manager
      }
      locationManager?.startUpdatingHeading()
    }
  }

  private func stopSensors() {
    guard sensorsActive else { return }
    sensorsActive = false
    altimeter.stopRelativeAltitudeUpdates()
    motionManager.stopDeviceMotionUpdates()
    locationManager?.stopUpdatingHeading()
  }

  private func emitSensorSnapshotIfDue() {
    guard let sink = eventSink else { return }
    let now = CACurrentMediaTime()
    guard now - lastEmitTime >= minEmitInterval else { return }
    lastEmitTime = now

    var payload: [String: Any] = [
      "tiltX": tiltX,
      "tiltY": tiltY,
      "timestamp": Int64(Date().timeIntervalSince1970 * 1000.0),
    ]
    payload["pressureHpa"] = latestPressureHpa ?? NSNull()
    payload["headingDeg"] = latestHeadingDeg ?? NSNull()
    payload["lux"] = NSNull()
    sink(payload)
  }

  func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
    let raw = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
    guard raw >= 0 else { return }
    let normalized = raw.truncatingRemainder(dividingBy: 360.0)
    latestHeadingDeg = normalized >= 0 ? normalized : normalized + 360.0
    emitSensorSnapshotIfDue()
  }

  func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
    return false
  }

  private func observeLifecycleNotifications() {
    guard !isObservingLifecycle else { return }
    isObservingLifecycle = true
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleDidEnterBackground),
      name: UIApplication.didEnterBackgroundNotification,
      object: nil
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleWillEnterForeground),
      name: UIApplication.willEnterForegroundNotification,
      object: nil
    )
  }

  @objc private func handleDidEnterBackground() {
    stopSensors()
  }

  @objc private func handleWillEnterForeground() {
    if eventSink != nil {
      startSensors()
    }
  }

  // MARK: - App Group Widget Storage

  private func sharedDefaults() -> UserDefaults? {
    return UserDefaults(suiteName: Self.appGroupId)
  }

  private func saveWidgetPayload(_ dict: [String: Any]) -> Bool {
    guard let defaults = sharedDefaults(),
          JSONSerialization.isValidJSONObject(dict),
          let data = try? JSONSerialization.data(withJSONObject: dict, options: []),
          let jsonString = String(data: data, encoding: .utf8)
    else {
      return false
    }
    defaults.set(jsonString, forKey: Self.widgetDataKey)
    return true
  }

  private func loadJsonDictionary(forKey key: String) -> [String: Any]? {
    guard let defaults = sharedDefaults(),
          let raw = defaults.string(forKey: key),
          let data = raw.data(using: .utf8),
          let dict = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
    else {
      return nil
    }
    return dict
  }

  private func reloadAllWidgetTimelines() {
    #if canImport(WidgetKit)
    if #available(iOS 14.0, *) {
      WidgetCenter.shared.reloadAllTimelines()
    }
    #endif
  }

  // MARK: - Photo Library Export

  private func saveImageToPhotoLibrary(
    data: Data,
    filename: String,
    completion: @escaping (Bool) -> Void
  ) {
    let performSave = {
      PHPhotoLibrary.shared().performChanges({
        let request = PHAssetCreationRequest.forAsset()
        let options = PHAssetResourceCreationOptions()
        options.originalFilename = filename.isEmpty ? "moodtime-capture.png" : filename
        options.uniformTypeIdentifier = UTType.png.identifier
        request.addResource(with: .photo, data: data, options: options)
      }) { success, _ in
        completion(success)
      }
    }

    let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
    switch status {
    case .authorized, .limited:
      performSave()
    case .notDetermined:
      PHPhotoLibrary.requestAuthorization(for: .addOnly) { newStatus in
        if newStatus == .authorized || newStatus == .limited {
          performSave()
        } else {
          completion(false)
        }
      }
    default:
      completion(false)
    }
  }

  // MARK: - Background Refresh (BGTaskScheduler)

  private func updateBackgroundSync(config: [String: Any]) -> Bool {
    guard let defaults = sharedDefaults() else { return false }
    if JSONSerialization.isValidJSONObject(config),
       let data = try? JSONSerialization.data(withJSONObject: config, options: []),
       let jsonString = String(data: data, encoding: .utf8)
    {
      defaults.set(jsonString, forKey: Self.syncConfigKey)
    }

    let enabled = (config["enabled"] as? Bool) ?? true
    if !enabled {
      BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.refreshTaskIdentifier)
      return true
    }
    return scheduleNextWeatherRefresh()
  }

  @discardableResult
  private func scheduleNextWeatherRefresh() -> Bool {
    let request = BGAppRefreshTaskRequest(identifier: Self.refreshTaskIdentifier)
    request.earliestBeginDate = Date(timeIntervalSinceNow: 30 * 60)
    do {
      try BGTaskScheduler.shared.submit(request)
      return true
    } catch {
      return false
    }
  }

  private func handleWeatherRefreshTask(_ task: BGAppRefreshTask) {
    scheduleNextWeatherRefresh()

    let config = loadJsonDictionary(forKey: Self.syncConfigKey) ?? [:]
    let previous = loadJsonDictionary(forKey: Self.widgetDataKey) ?? [:]

    let lat = (config["lat"] as? NSNumber)?.doubleValue
      ?? (previous["lat"] as? NSNumber)?.doubleValue
    let lon = (config["lon"] as? NSNumber)?.doubleValue
      ?? (previous["lon"] as? NSNumber)?.doubleValue

    guard let latitude = lat, let longitude = lon else {
      task.setTaskCompleted(success: false)
      return
    }

    let urlString = String(
      format: "https://api.open-meteo.com/v1/forecast?latitude=%.4f&longitude=%.4f&current=temperature_2m,apparent_temperature,relative_humidity_2m,is_day,weather_code,cloud_cover,pressure_msl,wind_speed_10m,wind_direction_10m,wind_gusts_10m,uv_index&hourly=temperature_2m,relative_humidity_2m,precipitation_probability,weather_code,is_day,cloud_cover,pressure_msl,visibility&daily=weather_code,temperature_2m_max,temperature_2m_min,apparent_temperature_max,apparent_temperature_min,sunrise,sunset,uv_index_max,precipitation_probability_max,precipitation_sum,wind_speed_10m_max,wind_gusts_10m_max,wind_direction_10m_dominant&timezone=auto&forecast_days=7",
      latitude,
      longitude
    )
    guard let url = URL(string: urlString) else {
      task.setTaskCompleted(success: false)
      return
    }

    let lock = NSLock()
    var didComplete = false
    let completeOnce: (Bool) -> Void = { success in
      lock.lock()
      defer { lock.unlock() }
      guard !didComplete else { return }
      didComplete = true
      task.setTaskCompleted(success: success)
    }

    let sessionTask = URLSession.shared.dataTask(with: url) { [weak self] data, response, error in
      guard let self = self,
            error == nil,
            let http = response as? HTTPURLResponse,
            (200...299).contains(http.statusCode),
            let data = data,
            let root = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
            let updated = self.buildWidgetPayload(
              from: root,
              previous: previous,
              config: config,
              lat: latitude,
              lon: longitude
            )
      else {
        completeOnce(false)
        return
      }

      let saved = self.saveWidgetPayload(updated)
      if saved {
        self.reloadAllWidgetTimelines()
        self.maybePostWeatherAlert(from: root, payload: updated, config: config)
      }
      completeOnce(saved)
    }

    task.expirationHandler = {
      sessionTask.cancel()
      completeOnce(false)
    }
    sessionTask.resume()
  }

  private func buildWidgetPayload(
    from root: [String: Any],
    previous: [String: Any],
    config: [String: Any],
    lat: Double,
    lon: Double
  ) -> [String: Any]? {
    guard let current = root["current"] as? [String: Any],
          let daily = root["daily"] as? [String: Any],
          let hourly = root["hourly"] as? [String: Any]
    else {
      return nil
    }

    let tempC = (current["temperature_2m"] as? NSNumber)?.doubleValue ?? 0.0
    let wmo = (current["weather_code"] as? NSNumber)?.intValue ?? 0
    let isDay = (current["is_day"] as? NSNumber)?.intValue ?? 1
    let wind = (current["wind_speed_10m"] as? NSNumber)?.doubleValue ?? 0.0
    let gusts = (current["wind_gusts_10m"] as? NSNumber)?.doubleValue ?? 0.0
    let currentTime = (current["time"] as? String) ?? ""

    let dailyMax = (daily["temperature_2m_max"] as? [NSNumber])?.first?.doubleValue ?? tempC
    let dailyMin = (daily["temperature_2m_min"] as? [NSNumber])?.first?.doubleValue ?? tempC
    let sunrise = (daily["sunrise"] as? [String])?.first
    let sunset = (daily["sunset"] as? [String])?.first

    let hourlyTimes = (hourly["time"] as? [String]) ?? []
    let hourlyRain = (hourly["precipitation_probability"] as? [NSNumber]) ?? []
    let prefix = String(currentTime.prefix(13))
    let curIdx = hourlyTimes.firstIndex(where: { $0.hasPrefix(prefix) }) ?? 0
    let rainProb = curIdx < hourlyRain.count ? hourlyRain[curIdx].intValue : 0

    let lang = ((config["lang"] as? String) ?? (previous["lang"] as? String) ?? "es")
      .lowercased()
      .hasPrefix("en") ? "en" : "es"
    let unit = ((config["unit"] as? String) ?? (previous["unit"] as? String) ?? "C").uppercased()
    let city = (config["city"] as? String) ?? (previous["city"] as? String) ?? "Gualeguaychú"

    let stageId = Self.resolveStage(
      weatherCode: wmo,
      isDay: isDay,
      localTimeIso: currentTime,
      sunriseIso: sunrise,
      sunsetIso: sunset,
      windSpeed: wind,
      windGusts: gusts
    )
    let stageMeta = Self.stageMetadata(for: stageId, lang: lang)
    let convertTemp: (Double) -> Int = { celsius in
      if unit == "F" {
        return Int((celsius * 9.0 / 5.0 + 32.0).rounded())
      }
      return Int(celsius.rounded())
    }

    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: lang == "en" ? "en_US_POSIX" : "es_AR")
    formatter.dateFormat = "HH:mm"
    let updatedAt = formatter.string(from: Date())

    return [
      "city": city,
      "temp": convertTemp(tempC),
      "stageId": stageId,
      "stageIndex": stageMeta.index,
      "stageTitle": stageMeta.title,
      "condition": Self.conditionLabel(wmo: wmo, isDay: isDay, lang: lang),
      "minTemp": convertTemp(dailyMin),
      "maxTemp": convertTemp(dailyMax),
      "wind": Int(wind.rounded()),
      "rainProb": rainProb,
      "unit": unit,
      "lang": lang,
      "lat": lat,
      "lon": lon,
      "updatedAt": updatedAt,
      "hex": stageMeta.hex,
    ]
  }

  private func maybePostWeatherAlert(
    from root: [String: Any],
    payload: [String: Any],
    config: [String: Any]
  ) {
    guard let current = root["current"] as? [String: Any],
          let defaults = sharedDefaults()
    else {
      return
    }
    let lastAlert = defaults.double(forKey: Self.lastAlertTimestampKey)
    let now = Date().timeIntervalSince1970
    guard now - lastAlert >= 3 * 3600 else { return }

    let wmo = (current["weather_code"] as? NSNumber)?.intValue ?? 0
    let uv = (current["uv_index"] as? NSNumber)?.doubleValue ?? 0.0
    let rainProb = (payload["rainProb"] as? NSNumber)?.intValue ?? 0
    let city = (payload["city"] as? String) ?? "Moodtime"
    let lang = (payload["lang"] as? String) ?? "es"

    let stormEnabled = (config["stormAlerts"] as? Bool) ?? false
    let rainEnabled = (config["rainAlerts"] as? Bool) ?? false
    let uvEnabled = (config["highUvAlerts"] as? Bool) ?? false

    var body: String?
    if stormEnabled && [95, 96, 99].contains(wmo) {
      body = lang == "en"
        ? "Thunderstorm detected near \(city)."
        : "Tormenta eléctrica detectada cerca de \(city)."
    } else if rainEnabled && rainProb >= 70 {
      body = lang == "en"
        ? "High rain probability (\(rainProb)%) in \(city)."
        : "Alta probabilidad de lluvia (\(rainProb)%) en \(city)."
    } else if uvEnabled && uv >= 8.0 {
      body = lang == "en"
        ? "Extreme UV index (\(Int(uv.rounded()))) in \(city)."
        : "Índice UV extremo (\(Int(uv.rounded()))) en \(city)."
    }

    guard let alertBody = body else { return }

    let center = UNUserNotificationCenter.current()
    center.getNotificationSettings { settings in
      guard settings.authorizationStatus == .authorized
        || settings.authorizationStatus == .provisional
      else {
        return
      }
      let content = UNMutableNotificationContent()
      content.title = "Moodtime · \(city)"
      content.body = alertBody
      content.sound = .default
      let request = UNNotificationRequest(
        identifier: "moodtime-bg-alert-\(Int(now))",
        content: content,
        trigger: nil
      )
      center.add(request) { error in
        if error == nil {
          defaults.set(now, forKey: Self.lastAlertTimestampKey)
        }
      }
    }
  }

  // MARK: - Stage Resolution Parity

  private static func parseMinutes(_ iso: String?) -> Int? {
    guard let iso = iso, let tRange = iso.range(of: "T") else { return nil }
    let afterT = iso[tRange.upperBound...]
    let parts = afterT.prefix(5).split(separator: ":")
    guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]) else {
      return nil
    }
    return hour * 60 + minute
  }

  private static func resolveStage(
    weatherCode: Int,
    isDay: Int,
    localTimeIso: String?,
    sunriseIso: String?,
    sunsetIso: String?,
    windSpeed: Double,
    windGusts: Double
  ) -> String {
    if [95, 96, 99].contains(weatherCode) { return "tormenta" }
    if [71, 73, 75, 77, 85, 86].contains(weatherCode) { return "nieve" }
    if [51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82].contains(weatherCode) { return "lluvia" }
    if [45, 48].contains(weatherCode) { return "niebla" }
    if windSpeed >= 38.0 || windGusts >= 55.0 { return "viento" }
    if weatherCode == 3 { return "cubierto" }

    let nowMin = parseMinutes(localTimeIso)
    let riseMin = parseMinutes(sunriseIso)
    let setMin = parseMinutes(sunsetIso)

    if isDay == 0 {
      if let nowMin = nowMin, let riseMin = riseMin, nowMin >= riseMin - 45 && nowMin < riseMin {
        return "amanecer"
      }
      return "noche"
    }
    if let nowMin = nowMin, let riseMin = riseMin, nowMin >= riseMin && nowMin <= riseMin + 105 {
      return "amanecer"
    }
    if weatherCode == 0 { return "despejado" }
    if weatherCode == 1, let nowMin = nowMin, let setMin = setMin, nowMin >= setMin - 150 {
      return "despejado"
    }
    if weatherCode == 1 || weatherCode == 2 { return "parcial" }
    return "cubierto"
  }

  private static func stageMetadata(for stageId: String, lang: String) -> (index: String, title: String, hex: String) {
    let en = lang == "en"
    switch stageId {
    case "amanecer": return ("01", en ? "SERENE DAWN" : "AMANECER SERENO", "#24201B")
    case "despejado": return ("02", en ? "CLEAR DAY" : "DÍA DESPEJADO", "#D4A359")
    case "parcial": return ("03", en ? "SCATTERED CLOUDS" : "NUBES DISPERSAS", "#2589BD")
    case "cubierto": return ("04", en ? "OVERCAST SKY" : "CIELO CUBIERTO", "#1E1B17")
    case "niebla": return ("05", en ? "DENSE FOG" : "NIEBLA DENSA", "#24201B")
    case "lluvia": return ("06", en ? "STEADY RAIN" : "LLUVIA CONSTANTE", "#2589BD")
    case "tormenta": return ("07", en ? "THUNDERSTORM" : "TORMENTA ELÉCTRICA", "#121110")
    case "nieve": return ("08", en ? "HEAVY SNOW" : "NEVADA INTENSA", "#F4F1EA")
    case "viento": return ("09", en ? "STRONG WIND" : "VIENTO FUERTE", "#24201B")
    default: return ("10", en ? "CLEAR NIGHT" : "NOCHE DESPEJADA", "#121110")
    }
  }

  private static func conditionLabel(wmo: Int, isDay: Int, lang: String) -> String {
    let en = lang == "en"
    switch wmo {
    case 0: return en ? (isDay == 0 ? "Clear night" : "Clear") : (isDay == 0 ? "Noche despejada" : "Despejado")
    case 1: return en ? "Mainly clear" : "Mayormente despejado"
    case 2: return en ? "Partly cloudy" : "Parcialmente nublado"
    case 3: return en ? "Overcast" : "Cubierto"
    case 45, 48: return en ? "Fog" : "Niebla"
    case 51, 53, 55, 56, 57: return en ? "Drizzle" : "Llovizna"
    case 61, 63, 65, 66, 67, 80, 81, 82: return en ? "Rain" : "Lluvia"
    case 71, 73, 75, 77, 85, 86: return en ? "Snow" : "Nieve"
    case 95, 96, 99: return en ? "Thunderstorm" : "Tormenta eléctrica"
    default: return en ? "Variable" : "Variable"
    }
  }

  private static func clamp(_ value: Double, min lower: Double, max upper: Double) -> Double {
    return Swift.max(lower, Swift.min(upper, value))
  }
}
