# M18 Bench

Unofficial workbench for Milwaukee M18 battery packs. Windows and Android can read a pack over a 3.3 V USB-serial adapter. iPhone and iPad can play the sample packs, name batteries, and import logs. They cannot open the USB-C port.

Not affiliated with Milwaukee Electric Tool.

The wire protocol is the community map in [mnh-jansson/m18-protocol](https://github.com/mnh-jansson/m18-protocol). This app does not replace that script. It is a bench on top of the same read, checksum, and health rules.

## Windows

1. Install [Node.js 22](https://nodejs.org/).
2. `npm ci`
3. `npm run dev`
4. Open the page in Microsoft Edge or Chrome. A chat preview cannot see USB devices.
5. Install it from the browser menu if you want a taskbar app.
6. Hold the adapter TX line low, then clip J1, J2, and B−. Do not connect the adapter straight to the pack terminals.

Sample packs are on the health screen until a pack is connected: Healthy XC 5.0, Tired HO 8.0, Sagging Forge 12.0.

The Debug tab names the FT232 variant (R, H, 2232H, 4232H, 2232C, B, BM, FT-X), sets the baud clock, and runs a communication test. On iPhone the test stops at the missing port. On Windows and Android it opens the cable and checks reset, 4800 8N2, the latency timer, modem status, a read-only EEPROM word, and break. Nothing is written to EEPROM.

## Native iOS and Android

M18 Bench is a separate native mobile app (`app.m18bench`) for M18 packs and other rechargeable batteries. The desktop Vite / Microsoft Store window stays in this repo for the Chrome USB-C workflow.

- **iOS.** Native SwiftUI project in `ios/M18Bench.xcodeproj`. Bundle id `app.m18bench`, version 1.0.0 (1), iOS 16+, iPhone and iPad. Open `ios/M18Bench.xcodeproj` in Xcode, or `xcodebuild -project ios/M18Bench.xcodeproj -scheme M18Bench -destination 'platform=iOS Simulator,name=iPhone 16' build`.
- **Android.** Native Kotlin / Jetpack Compose project in `android/`. Application id `app.m18bench`, versionName 1.0.0, versionCode 1, compileSdk 36, targetSdk 36, minSdk 26. From `android/`, run `./gradlew :app:assembleDebug`.

Both phone apps keep a named pack inventory, cell-balance health scores, sample packs, JSON/CSV log import and export, and a bench-log history. They do not wrap the web UI. Live USB-C serial reads stay on the desktop bench. Store copy is in `docs/store/` and `store/<locale>/`.

Identity for the iOS build is in `PRODUCT.yaml`.

## Microsoft Store

The Store package is the same bench GUI in its own window. Icons, listing text, and the MSIX manifest are in `store/windows`. It is published on the Microsoft Store as **M18 Battery Bench** (Store ID `9NJL1ZWN820V`): https://apps.microsoft.com/detail/9NJL1ZWN820V. Partner Center confirmed processing on 2026-10-21. iOS and Play are the builds waiting on review.

On a Windows PC, from the repo root:

```
$env:M18_STORE_PUBLISHER = "CN=your-partner-center-publisher"
powershell -File store\windows\build-msix.ps1
```

That builds `store\windows\out\M18Bench-1.0.0.0-x64.msix`. `runFullTrust` is there so the window can open a USB serial port.

## Safety

The adapter is 3.3 V UART. Releasing the line while J2 is high can increment the pack's dumb-charge counter. Do not write registers you do not mean to change.
