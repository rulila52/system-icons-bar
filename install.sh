#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
SRC="$PWD/build/SystemIconsBar.app"
DEST=/Applications/SystemIconsBar.app
[ -d "$SRC" ] || { echo "Run ./build.sh --no-launch first." >&2; exit 1; }
codesign --verify --strict "$SRC"
if [ -e "$DEST" ]; then
  ID=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$DEST/Contents/Info.plist")
  [ "$ID" = "com.local.SystemIconsBar" ] || { echo "Destination belongs to another application." >&2; exit 1; }
fi
pkill -TERM -f '/SystemIconsBar.app/Contents/MacOS/SystemIconsBar$' 2>/dev/null || true
for i in 1 2 3 4 5; do
  pgrep -f '/SystemIconsBar.app/Contents/MacOS/SystemIconsBar$' >/dev/null || break
  sleep 0.3
done
if pgrep -f '/SystemIconsBar.app/Contents/MacOS/SystemIconsBar$' >/dev/null; then
  echo "Quit System Icons Bar first." >&2; exit 1
fi
STAGE=$(mktemp -d /Applications/.system-icons-bar.XXXXXX)
# Preserve previous installation on an interrupted replacement.
trap 'if [ -d "$STAGE/previous.app" ] && [ ! -e "$DEST" ]; then mv "$STAGE/previous.app" "$DEST"; fi; rm -rf "$STAGE"' EXIT
ditto "$SRC" "$STAGE/SystemIconsBar.app"
codesign --verify --strict "$STAGE/SystemIconsBar.app"
if [ -d "$DEST" ]; then mv "$DEST" "$STAGE/previous.app"; fi
mv "$STAGE/SystemIconsBar.app" "$DEST"
open "$DEST"
echo "Installed $DEST. Enable Accessibility only if you want to open status menus."
