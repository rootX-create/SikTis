#!/usr/bin/env bash
set -euo pipefail

# Generate official Flutter runner folders without replacing ROOTX Dart sources.
command -v flutter >/dev/null 2>&1 || {
  echo "Flutter SDK is not on PATH. Install Flutter 3.41+ first." >&2
  exit 1
}

ROOT="$(pwd)"
if [[ ! -f "$ROOT/pubspec.yaml" || ! -f "$ROOT/lib/main.dart" ]]; then
  echo "Run this script from the ROOTX app/ directory." >&2
  exit 1
fi

# Optional override, e.g. ROOTX_FLUTTER_PLATFORMS=android,ios,macos.
if [[ -n "${ROOTX_FLUTTER_PLATFORMS:-}" ]]; then
  PLATFORMS="$ROOTX_FLUTTER_PLATFORMS"
else
  case "$(uname -s)" in
    Darwin) PLATFORMS="android,ios,macos" ;;
    MINGW*|MSYS*|CYGWIN*) PLATFORMS="android,windows" ;;
    *) PLATFORMS="android" ;;
  esac
fi

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

flutter create \
  --platforms="$PLATFORMS" \
  --org dev.rootx \
  --project-name rootx_app \
  "$TMP/rootx_app"

IFS=',' read -r -a TARGETS <<< "$PLATFORMS"
for platform in "${TARGETS[@]}"; do
  if [[ -e "$ROOT/$platform" ]]; then
    echo "Refusing to overwrite existing $platform/ directory. Back it up or integrate the generated runner manually." >&2
    exit 1
  fi
done

for platform in "${TARGETS[@]}"; do
  cp -R "$TMP/rootx_app/$platform" "$ROOT/$platform"
done

if [[ ",${PLATFORMS}," == *",android,"* ]]; then
  mkdir -p "$ROOT/android/app/src/main/kotlin/dev/rootx/rootx_app"
  cp "$ROOT/native/android/MainActivity.kt" \
    "$ROOT/android/app/src/main/kotlin/dev/rootx/rootx_app/MainActivity.kt"
  cp "$ROOT/native/android/AndroidManifest.xml" \
    "$ROOT/android/app/src/main/AndroidManifest.xml"
fi

echo "Generated Flutter runners: $PLATFORMS"
echo "Next: flutter pub get && flutter analyze && flutter test"
