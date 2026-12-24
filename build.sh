#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP=build/SystemIconsBar.app
STAGE=$(mktemp -d "$PWD/build-stage.XXXXXX")
trap 'rm -rf "$STAGE"' EXIT
BUNDLE="$STAGE/SystemIconsBar.app"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources" build
cp Info.plist "$BUNDLE/Contents/Info.plist"
cp AppIcon.icns "$BUNDLE/Contents/Resources/AppIcon.icns"
plutil -lint "$BUNDLE/Contents/Info.plist"
export CLANG_MODULE_CACHE_PATH="$PWD/build/.modulecache"
ARCH=$(uname -m)
xcrun swiftc -swift-version 5 -parse-as-library -target "$ARCH-apple-macosx13.0" \
  SystemIconsBar.swift -o "$BUNDLE/Contents/MacOS/SystemIconsBar"
codesign --force --sign - "$BUNDLE"
codesign --verify --strict "$BUNDLE"
# Stop only our app, after successful compilation.
pkill -TERM -f '/SystemIconsBar.app/Contents/MacOS/SystemIconsBar$' 2>/dev/null || true
# macOS pgrep may truncate long process names; the exact executable path avoids that.
for i in 1 2 3 4 5; do
  pgrep -f '/SystemIconsBar.app/Contents/MacOS/SystemIconsBar$' >/dev/null || break
  sleep 0.3
done
if pgrep -f '/SystemIconsBar.app/Contents/MacOS/SystemIconsBar$' >/dev/null; then
  echo "Quit System Icons Bar before replacing the bundle." >&2; exit 1
fi
rm -rf "$APP"
mv "$BUNDLE" "$APP"
echo "Built $APP"
if [ "${1:-}" != "--no-launch" ]; then open "$APP"; fi
