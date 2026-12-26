#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP="RouxKit.app"
SRC="Sources/RouxKit.swift"
PLIST="Resources/info.plist"
LOGO="Resources/RouxKitLogo.jpg"
BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/RouxKit.XXXXXX")"
trap 'rm -rf "$BUILD_DIR"' EXIT

[ -f "$SRC" ]   || { echo "missing $SRC"; exit 1; }
[ -f "$PLIST" ] || { echo "missing $PLIST"; exit 1; }
[ -f "$LOGO" ]  || { echo "missing $LOGO"; exit 1; }

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$PLIST" "$APP/Contents/Info.plist"
cp "$LOGO" "$APP/Contents/Resources/"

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
