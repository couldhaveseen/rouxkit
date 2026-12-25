#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

APP="RouxKit.app"
SRC="Sources/RouxKit.swift"
PLIST="Resources/info.plist"
ARCH="$(uname -m)"

[ -f "$SRC" ]   || { echo "missing $SRC"; exit 1; }
[ -f "$PLIST" ] || { echo "missing $PLIST"; exit 1; }

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$PLIST" "$APP/Contents/Info.plist"

swiftc -O -parse-as-library \
  -target "${ARCH}-apple-macos13.0" \
  -framework SwiftUI -framework AppKit -framework Carbon \
  -framework ApplicationServices -framework QuartzCore \
  "$SRC" -o "$APP/Contents/MacOS/RouxKit"

codesign --force --sign - "$APP"
echo "Built $(pwd)/$APP"

if [ "${1:-}" = "test" ]; then
  echo "--- self-test ---"
  "$APP/Contents/MacOS/RouxKit" --self-test
fi
