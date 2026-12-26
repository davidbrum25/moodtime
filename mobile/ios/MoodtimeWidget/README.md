# MoodtimeWidget — Xcode Target Wiring (2 Steps)

`mobile/ios/MoodtimeWidget/` contains a complete SwiftUI WidgetKit extension (`.systemSmall`, `.systemMedium`, and iOS 16+ `.accessoryRectangular`) that reads shared weather telemetry from App Group `group.ar.brusan.moodtime` (`moodtime_widget_data`).

It is intentionally kept outside `Runner.xcodeproj/project.pbxproj` until macOS Xcode signing is configured, so Linux/CI `--no-codesign` and single-profile Runner builds stay clean and reproducible.

## Step 1 — Add the Widget Extension Target in Xcode
1. Open `mobile/ios/Runner.xcworkspace` in Xcode on macOS.
2. Choose **File > New > Target... > Widget Extension**, name it `MoodtimeWidget`, set Bundle Identifier to `ar.brusan.moodtime.MoodtimeWidget`, uncheck **Include Configuration App Intent** and **Include Live Activity**, and set **iOS Deployment Target** to `15.0`.
3. Replace the generated Swift / `Info.plist` / entitlements references with the existing files in `mobile/ios/MoodtimeWidget/`:
   - `MoodtimeWidget.swift`
   - `MoodtimeWidgetBundle.swift`
   - `Info.plist`
   - `MoodtimeWidget.entitlements`

## Step 2 — Signing & App Group Capability
1. Select the `MoodtimeWidget` target > **Signing & Capabilities**:
   - Set **Team** to your Apple Developer Team (`$(APPLE_TEAM_ID)`).
   - Add **App Groups** capability and enable `group.ar.brusan.moodtime` (pointing `CODE_SIGN_ENTITLEMENTS` to `MoodtimeWidget/MoodtimeWidget.entitlements`).
2. Confirm the `Runner` target already has `group.ar.brusan.moodtime` in `Runner/Runner.entitlements`, then build/archive on a physical iOS device or simulator.
