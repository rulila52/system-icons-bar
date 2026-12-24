#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP=build/SystemIconsBar.app
[ -d "$APP" ] || { echo "Run ./build.sh first." >&2; exit 1; }
codesign --verify --strict "$APP"
VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")
ZIP="SystemIconsBar-$VERSION.zip"
[ ! -e "$ZIP" ] || { echo "$ZIP exists; move it before packaging." >&2; exit 1; }
STAGE=$(mktemp -d "$PWD/release-stage.XXXXXX")
trap 'rm -rf "$STAGE"' EXIT
PAYLOAD="$STAGE/payload"
mkdir "$PAYLOAD"
ditto "$APP" "$PAYLOAD/SystemIconsBar.app"
codesign --verify --strict "$PAYLOAD/SystemIconsBar.app"
cp install.sh uninstall.sh "$PAYLOAD/"
chmod +x "$PAYLOAD/install.sh" "$PAYLOAD/uninstall.sh"
ditto -c -k --sequesterRsrc "$PAYLOAD" "$STAGE/$ZIP"
mv "$STAGE/$ZIP" "$ZIP"
echo "Created $ZIP with the app, install.sh and uninstall.sh (local, ad-hoc signed; not notarized)"
