#!/usr/bin/env bash
# Builds Cars3D.apk without Gradle, using the Android SDK command line tools.
set -euo pipefail
cd "$(dirname "$0")"

SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}}"
BT="$(ls -d "$SDK"/build-tools/* | sort -V | tail -1)"
PLATFORM="$(ls -d "$SDK"/platforms/android-* | sort -V | tail -1)"
JAR="$PLATFORM/android.jar"
echo "build-tools: $BT"
echo "platform:    $PLATFORM"
test -f "$JAR"

rm -rf build
mkdir -p build/res build/obj build/dex

"$BT/aapt2" compile --dir res -o build/res.zip
"$BT/aapt2" link \
  -o build/base.apk \
  -I "$JAR" \
  --manifest AndroidManifest.xml \
  -R build/res.zip \
  --min-sdk-version 24 \
  --target-sdk-version 34 \
  --version-code 3 \
  --version-name 1.2 \
  --auto-add-overlay

javac -encoding UTF-8 --release 11 -classpath "$JAR" -d build/obj src/com/khairy/cars3d/MainActivity.java

"$BT/d8" --lib "$JAR" --min-api 24 --output build/dex build/obj/com/khairy/cars3d/*.class

cp build/base.apk build/app.apk
(cd build/dex && zip -q ../app.apk classes.dex)

"$BT/zipalign" -f -p 4 build/app.apk build/aligned.apk

keytool -genkeypair -keystore build/debug.keystore -storepass android -keypass android \
  -alias androiddebugkey -keyalg RSA -keysize 2048 -validity 10000 \
  -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1

"$BT/apksigner" sign \
  --ks build/debug.keystore --ks-pass pass:android --key-pass pass:android \
  --ks-key-alias androiddebugkey \
  --out Cars3D.apk build/aligned.apk

"$BT/apksigner" verify --print-certs Cars3D.apk | head -6
"$BT/aapt2" dump badging Cars3D.apk | head -12
ls -lh Cars3D.apk
