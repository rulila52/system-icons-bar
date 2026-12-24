#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [ -d "$PWD/build/SystemIconsBar.app" ]; then
  SRC="$PWD/build/SystemIconsBar.app"
else
  SRC="$PWD/SystemIconsBar.app"
fi
DEST=/Applications/SystemIconsBar.app
BUNDLE_ID=com.local.SystemIconsBar
[ -d "$SRC" ] || { echo "Application bundle not found. Run ./build.sh or extract the release ZIP." >&2; exit 1; }
codesign --verify --strict "$SRC"
SRC_ID=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$SRC/Contents/Info.plist")
[ "$SRC_ID" = "$BUNDLE_ID" ] || { echo "Unexpected source bundle identifier." >&2; exit 1; }
if [ -e "$DEST" ]; then
  ID=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$DEST/Contents/Info.plist")
  [ "$ID" = "$BUNDLE_ID" ] || { echo "Destination belongs to another application." >&2; exit 1; }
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
# Refresh Launch Services before resetting the old, signature-bound grant.
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
if ! "$LSREGISTER" -f "$DEST"; then
  echo "Warning: could not refresh Launch Services registration." >&2
fi
echo "Resetting old Accessibility permission for $BUNDLE_ID..."
if ! tccutil reset Accessibility "$BUNDLE_ID"; then
  echo "Warning: Accessibility reset failed. If the permission appears stale, remove the System Icons Bar entry in System Settings and grant access again." >&2
fi
open "$DEST"
cat <<'NOTE'
Installed /Applications/SystemIconsBar.app.
Updates: ./build.sh && ./install.sh
Accessibility permission is optional. If you use Status menus, grant it
again to the installed copy in System Settings → Privacy & Security →
Accessibility, then click Refresh (or quit and relaunch the installed app).
No other application's permissions are reset.
NOTE
