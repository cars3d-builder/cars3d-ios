#!/usr/bin/env bash
# Builds Cars3D.apk without Gradle, using the Android SDK command line tools.
set -euo pipefail
cd "$(dirname "$0")"

GAME_URL="${GAME_URL:-https://cars-loop.pages.dev/}"
VERSION_CODE="${VERSION_CODE:-3}"
VERSION_NAME="${VERSION_NAME:-1.2}"

SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}}"
BT="$(ls -d "$SDK"/build-tools/* | sort -V | tail -1)"
PLATFORM="$(ls -d "$SDK"/platforms/android-* | sort -V | tail -1)"
JAR="$PLATFORM/android.jar"
echo "game url:    $GAME_URL"
echo "version:     $VERSION_NAME ($VERSION_CODE)"
echo "build-tools: $BT"
echo "platform:    $PLATFORM"
test -f "$JAR"

rm -rf build
mkdir -p build/res build/obj build/dex build/gen/com/khairy/cars3d

cat > build/gen/com/khairy/cars3d/GameConfig.java <<GEN
package com.khairy.cars3d;

public final class GameConfig {
    public static final String GAME_URL = "$GAME_URL";
}
GEN

# aapt2 link keeps the version declared in the manifest, so write a copy with the
# build's version numbers substituted.
sed -e "s/android:versionCode=\"[0-9]*\"/android:versionCode=\"$VERSION_CODE\"/" \
    -e "s/android:versionName=\"[^\"]*\"/android:versionName=\"$VERSION_NAME\"/" \
    AndroidManifest.xml > build/AndroidManifest.xml

"$BT/aapt2" compile --dir res -o build/res.zip
"$BT/aapt2" link \
  -o build/base.apk \
  -I "$JAR" \
  --manifest build/AndroidManifest.xml \
  -R build/res.zip \
  --min-sdk-version 24 \
  --target-sdk-version 34 \
  --version-code "$VERSION_CODE" \
  --version-name "$VERSION_NAME" \
  --auto-add-overlay

javac -encoding UTF-8 --release 11 -classpath "$JAR" -d build/obj \
  src/com/khairy/cars3d/MainActivity.java \
  build/gen/com/khairy/cars3d/GameConfig.java

"$BT/d8" --lib "$JAR" --min-api 24 --output build/dex build/obj/com/khairy/cars3d/*.class

cp build/base.apk build/app.apk
(cd build/dex && zip -q ../app.apk classes.dex)

"$BT/zipalign" -f -p 4 build/app.apk build/aligned.apk

# Signing. CI provides a fixed keystore (ANDROID_KEYSTORE_B64 + ANDROID_KEYSTORE_PASS)
# so every build shares one signature and updates install over each other.
# Without it, fall back to a throwaway debug key (local experiments only).
if [ -n "${ANDROID_KEYSTORE_B64:-}" ]; then
  echo "signing:     fixed keystore"
  printf '%s' "$ANDROID_KEYSTORE_B64" | base64 -d > build/cars3d-release.jks
  KS=build/cars3d-release.jks
  KS_PASS="${ANDROID_KEYSTORE_PASS:?ANDROID_KEYSTORE_PASS is required with ANDROID_KEYSTORE_B64}"
  KEY_ALIAS="${ANDROID_KEY_ALIAS:-cars3d}"
  KEY_PASS="${ANDROID_KEY_PASS:-$KS_PASS}"
else
  echo "signing:     throwaway debug key (no keystore provided)"
  keytool -genkeypair -keystore build/debug.keystore -storepass android -keypass android \
    -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1
  KS=build/debug.keystore
  KS_PASS=android
  KEY_ALIAS=androiddebugkey
  KEY_PASS=android
fi

"$BT/apksigner" sign \
  --ks "$KS" --ks-pass "pass:$KS_PASS" --key-pass "pass:$KEY_PASS" \
  --ks-key-alias "$KEY_ALIAS" \
  --out Cars3D.apk build/aligned.apk

"$BT/apksigner" verify --print-certs Cars3D.apk | head -6
"$BT/aapt2" dump badging Cars3D.apk | head -12
ls -lh Cars3D.apk
