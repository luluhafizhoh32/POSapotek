#!/usr/bin/env bash
set -euo pipefail

# Skrip build APK rilis universal PharmaPOS (Mode Lokal — tanpa API_BASE_URL)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

echo "=== PharmaPOS: Build APK Rilis Universal (Mode Lokal) ==="
flutter clean
flutter pub get
flutter build apk --release --android-skip-build-dependency-validation

mkdir -p dist
cp -f build/app/outputs/flutter-apk/app-release.apk dist/PharmaPOS-v1.0.0.apk

SIZE_BYTES=$(stat -c%s dist/PharmaPOS-v1.0.0.apk 2>/dev/null || stat -f%z dist/PharmaPOS-v1.0.0.apk)
SIZE_MB=$(awk "BEGIN {printf \"%.2f\", $SIZE_BYTES / 1048576}")

echo ""
echo "=== Build Berhasil ==="
echo "Lokasi : $SCRIPT_DIR/dist/PharmaPOS-v1.0.0.apk"
echo "Ukuran : ${SIZE_MB} MB (${SIZE_BYTES} bytes)"
