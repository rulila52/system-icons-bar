#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP=build/SystemIconsBar.app
[ -d "$APP" ] || { echo "Run ./build.sh --no-launch first." >&2; exit 1; }
codesign --verify --strict "$APP"
VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")
ZIP="SystemIconsBar-$VERSION.zip"
[ ! -e "$ZIP" ] || { echo "$ZIP exists; move it before packaging." >&2; exit 1; }
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"
echo "Created $ZIP (local, ad-hoc signed; not notarized)"
