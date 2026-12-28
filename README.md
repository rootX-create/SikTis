# ROOTX Flutter App (0.3.1)

This directory contains the Flutter/Dart application source added on top of the
existing ROOTX 0.2 web prototype.

## What is included

- Seven responsive Flutter screens: Home, Device Center, Root Manager, Unlock
  Lab, Performance, Security, and Settings.
- iPhone-inspired Liquid Glass surfaces, gradient ambient background, and a
  three-state floating appearance selector (light / dark / auto).
- Persisted theme, glass intensity, blur, motion, transparency, contrast,
  language, sample-data preference, and activity log.
- Settings sanitization that mirrors `web/js/rootx-core.js` schema version 1:
  glass `0.55..1.35`, blur `0..48`, strict booleans, known enum values only.
- Explicit sample data mode. All sample values are marked `SAMPLE`.
- Platform adapter contract. Android's supplied bridge reads Android build
  information and checks whether known root-manager app packages are visible.
- A manager-app presence check is deliberately not described as proof of root.

## Requirements

- Flutter 3.41 or newer
- Dart 3.11 or newer
- Network access for the first `flutter pub get`

`shared_preferences` 2.5.6 is used through `SharedPreferencesAsync`, the newer
asynchronous key-value API. It is suitable for UI preferences and activity
history, not secrets or critical records.

## Generate platform runner folders

The ZIP includes Dart sources and a small native integration source patch. It
does not include the large generated Flutter runner folders. Generate them with
Flutter's own project generator from this directory:

```bash
./tool/bootstrap_platforms.sh
flutter pub get
flutter test
```

The bootstrap scripts create runner folders supported by the current host by
default: Android + Windows on Windows, Android on Linux, and Android + iOS +
macOS on macOS. Set `ROOTX_FLUTTER_PLATFORMS` to override the list explicitly.
The scripts copy generated runner folders here, then install the ROOTX Android
`MainActivity.kt` and manifest when Android is included. On Windows PowerShell
run `./tool/bootstrap_platforms.ps1`; on macOS/Linux run
`./tool/bootstrap_platforms.sh`.

## Run and build

```bash
flutter run
flutter build apk --debug
flutter build windows
```

For iOS, run on macOS with Xcode configured:

```bash
flutter build ios --no-codesign
```

For macOS, build on macOS:

```bash
flutter build macos
```

## Native capability status

| Target | Current implementation |
| --- | --- |
| Android | On-device build info + manager-app package visibility check via MethodChannel |
| Windows | Flutter UI + read-only ADB discovery if `adb` is installed and on PATH |
| macOS | Flutter UI + read-only ADB discovery if `adb` is installed and on PATH |
| iOS | Flutter UI; platform sandbox does not expose general root/jailbreak controls; no native adapter wired yet |
| Web | Existing fully working web prototype remains in `../web/` |

Telemetry and bootloader status are reported as unsupported. No firmware writes,
flashing, bootloader unlock, exploit, jailbreak, or privileged shell execution is
implemented.

## Notes

The source was authored in an environment without Flutter/Dart, Android SDK,
Gradle, or Xcode. Therefore the Dart tests are included but were not executed
here, and no APK/desktop binary is claimed. Run the commands above in a Flutter
3.41+ environment before treating this app source as build-verified.
