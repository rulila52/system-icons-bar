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
SDK=$(xcrun --sdk macosx --show-sdk-path)
SDK_VERSION=$(xcrun --sdk macosx --show-sdk-version)
echo "Building with macOS SDK $SDK_VERSION (deployment target macOS 13)"
xcrun --sdk macosx swiftc -sdk "$SDK" -swift-version 5 -parse-as-library -target "$ARCH-apple-macosx13.0" \
  Favorites.swift FavoritePreferences.swift PanelGeometry.swift CompactStatusIcon.swift SystemIconsBar.swift -o "$BUNDLE/Contents/MacOS/SystemIconsBar"
codesign --force --sign - "$BUNDLE"
codesign --verify --strict "$BUNDLE"
# Do not quit the installed app when building. Avoid replacing a running build copy.
if pgrep -f '/build/SystemIconsBar\.app/Contents/MacOS/SystemIconsBar$' >/dev/null; then
  echo "Quit the build copy of System Icons Bar before replacing it." >&2; exit 1
fi
rm -rf "$APP"
mv "$BUNDLE" "$APP"
echo "Built $APP"
echo "Run ./install.sh to install and launch it."
