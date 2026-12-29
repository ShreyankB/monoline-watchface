#!/usr/bin/env bash
set -euo pipefail

# Builds & signs the Monoline Black Watch Face Format (WFF) APK without Android Studio.
# Requirements: JDK (keytool), Android SDK platform-tools (adb), build-tools (aapt2, zipalign, apksigner), platforms/android-35/android.jar.

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
SDK_ROOT="${ANDROID_HOME:-$HOME/.gemini/antigravity/scratch/android-toolchain/sdk}"
if [[ ! -d "$SDK_ROOT/build-tools" && -d "$HOME/Library/Android/sdk/build-tools" ]]; then
  SDK_ROOT="$HOME/Library/Android/sdk"
fi

if [[ -z "${JAVA_HOME:-}" && -d "$HOME/.gemini/antigravity/scratch/android-toolchain/jdk/Contents/Home" ]]; then
  export JAVA_HOME="$HOME/.gemini/antigravity/scratch/android-toolchain/jdk/Contents/Home"
  export PATH="$JAVA_HOME/bin:$PATH"
fi

if [[ ! -d "$SDK_ROOT/build-tools" ]]; then
  echo "Error: Android build-tools not found under $SDK_ROOT/build-tools"
  echo "Install Android SDK command-line tools first (see README.md)."
  exit 1
fi

BUILD_TOOLS="$(ls -1d "$SDK_ROOT"/build-tools/* | sort -V | tail -n 1)"
ANDROID_JAR="$(ls -1 "$SDK_ROOT"/platforms/android-*/android.jar | sort -V | tail -n 1)"

AAPT2="$BUILD_TOOLS/aapt2"
ZIPALIGN="$BUILD_TOOLS/zipalign"
APKSIGNER="$BUILD_TOOLS/apksigner"

BUILD_DIR="$PROJECT_DIR/build"
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR/compiled"

echo "1/4 Compiling resources with aapt2..."
"$AAPT2" compile --dir "$PROJECT_DIR/res" -o "$BUILD_DIR/compiled.zip"

echo "2/4 Linking APK..."
"$AAPT2" link \
  -o "$BUILD_DIR/monoline-unsigned.apk" \
  -I "$ANDROID_JAR" \
  --manifest "$PROJECT_DIR/AndroidManifest.xml" \
  "$BUILD_DIR/compiled.zip" \
  --auto-add-overlay

echo "3/4 Aligning APK..."
"$ZIPALIGN" -f 4 "$BUILD_DIR/monoline-unsigned.apk" "$BUILD_DIR/monoline-aligned.apk"

KEYSTORE="$BUILD_DIR/debug.keystore"
if [[ ! -f "$PROJECT_DIR/debug.keystore" ]]; then
  keytool -genkeypair -v \
    -keystore "$PROJECT_DIR/debug.keystore" \
    -storepass android -keypass android \
    -alias androiddebugkey \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1
fi
KEYSTORE="$PROJECT_DIR/debug.keystore"

echo "4/4 Signing APK..."
"$APKSIGNER" sign \
  --ks "$KEYSTORE" \
  --ks-pass pass:android \
  --key-pass pass:android \
  --ks-key-alias androiddebugkey \
  --out "$PROJECT_DIR/monoline-watchface.apk" \
  "$BUILD_DIR/monoline-aligned.apk"

echo "Done! Built: $PROJECT_DIR/monoline-watchface.apk"

if [[ "${1:-}" == "--install" ]]; then
  "$SDK_ROOT/platform-tools/adb" install -r "$PROJECT_DIR/monoline-watchface.apk"
fi
