#!/usr/bin/env bash
# Builds pressure-log.apk without Gradle: aapt2 -> javac -> d8 -> zipalign -> apksigner.
# Requires: JDK 11+, Android build-tools 34 and platform 35 (android.jar).
#   BT=/path/to/build-tools/34.0.0 AJ=/path/to/platforms/android-35/android.jar ./build.sh
set -euo pipefail
cd "$(dirname "$0")"
BT=${BT:?set BT to the build-tools directory}
AJ=${AJ:?set AJ to android.jar of a platform}
OUT=${OUT:-build}
VERSION=${VERSION:-1.0.0}

rm -rf "$OUT"; mkdir -p "$OUT/gen" "$OUT/classes" "$OUT/dex"

"$BT/aapt2" compile --dir res -o "$OUT/res.zip"
"$BT/aapt2" link -o "$OUT/base.apk" -I "$AJ" --manifest AndroidManifest.xml \
  -A assets --java "$OUT/gen" "$OUT/res.zip" \
  --min-sdk-version 21 --target-sdk-version 35 \
  --version-code 1 --version-name "$VERSION"

javac -encoding UTF-8 -source 8 -target 8 -bootclasspath "$AJ" -d "$OUT/classes" \
  $(find "$OUT/gen" src -name '*.java')

"$BT/d8" --release --lib "$AJ" --min-api 21 --output "$OUT/dex" \
  $(find "$OUT/classes" -name '*.class')

(cd "$OUT/dex" && zip -q ../base.apk classes.dex)
"$BT/zipalign" -f 4 "$OUT/base.apk" "$OUT/aligned.apk"

if [ ! -f keystore.jks ]; then
  keytool -genkeypair -keystore keystore.jks -alias pressure-log -keyalg RSA -keysize 2048 \
    -validity 10000 -storepass pressure-log2026 -keypass pressure-log2026 \
    -dname "CN=Obida Aboseeria, O=pressure-log, C=PS"
fi

"$BT/apksigner" sign --ks keystore.jks --ks-pass pass:pressure-log2026 \
  --key-pass pass:pressure-log2026 --out "$OUT/pressure-log-$VERSION.apk" "$OUT/aligned.apk"
"$BT/apksigner" verify --print-certs "$OUT/pressure-log-$VERSION.apk" | head -5
ls -l "$OUT/pressure-log-$VERSION.apk"
