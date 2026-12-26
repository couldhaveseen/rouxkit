#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP="RouxKit.app"
SRC="Sources/RouxKit.swift"
PLIST="Resources/info.plist"
LOGO="Resources/RouxKitLogo.jpg"
ICON_SCRIPT="Resources/make_icon.swift"
BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/RouxKit.XXXXXX")"
trap 'rm -rf "$BUILD_DIR"' EXIT

[ -f "$SRC" ]   || { echo "missing $SRC"; exit 1; }
[ -f "$PLIST" ] || { echo "missing $PLIST"; exit 1; }
[ -f "$LOGO" ]  || { echo "missing $LOGO"; exit 1; }
[ -f "$ICON_SCRIPT" ] || { echo "missing $ICON_SCRIPT"; exit 1; }

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$PLIST" "$APP/Contents/Info.plist"
cp "$LOGO" "$APP/Contents/Resources/"

ICONSET="$BUILD_DIR/RouxKit.iconset"
mkdir -p "$ICONSET"
swift "$ICON_SCRIPT" "$LOGO" "$BUILD_DIR/RouxKitIcon.png"
make_icon() {
  local name="$1"
  local size="$2"
  sips -z "$size" "$size" "$BUILD_DIR/RouxKitIcon.png" \
    --out "$ICONSET/$name" >/dev/null
}
make_icon icon_16x16.png 16
make_icon icon_16x16@2x.png 32
make_icon icon_32x32.png 32
make_icon icon_32x32@2x.png 64
make_icon icon_128x128.png 128
make_icon icon_128x128@2x.png 256
make_icon icon_256x256.png 256
make_icon icon_256x256@2x.png 512
make_icon icon_512x512.png 512
make_icon icon_512x512@2x.png 1024
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/RouxKit.icns"

build_arch() {
  local arch="$1"
  swiftc -O -parse-as-library \
    -target "${arch}-apple-macos13.0" \
    -framework SwiftUI -framework AppKit -framework Carbon \
    -framework ApplicationServices -framework QuartzCore \
    "$SRC" -o "$BUILD_DIR/RouxKit-${arch}"
}

build_arch arm64
build_arch x86_64
lipo -create \
  "$BUILD_DIR/RouxKit-arm64" \
  "$BUILD_DIR/RouxKit-x86_64" \
  -output "$APP/Contents/MacOS/RouxKit"
lipo -info "$APP/Contents/MacOS/RouxKit"

codesign --force --sign - "$APP"
echo "Built $(pwd)/$APP"

if [ "${1:-}" = "test" ]; then
  echo "--- self-test ---"
  "$APP/Contents/MacOS/RouxKit" --self-test
fi
