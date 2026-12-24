#!/bin/bash
set -euo pipefail

APP="SystemIconsBar"
DEST="/Applications/$APP.app"
BUNDLE_ID="com.local.$APP"
PROCESS_PATTERN="/$APP\\.app/Contents/MacOS/$APP$"

if [ -L "$DEST" ]; then
  echo "Refusing to remove a symbolic link at $DEST." >&2
  exit 1
fi
if [ ! -e "$DEST" ]; then
  echo "$APP is not installed at $DEST."
  exit 0
fi
[ -d "$DEST" ] || { echo "Unexpected item at $DEST." >&2; exit 1; }
ID=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$DEST/Contents/Info.plist")
[ "$ID" = "$BUNDLE_ID" ] || { echo "Destination belongs to another application." >&2; exit 1; }

# Stop installed and development copies of this app; never force-kill.
pkill -TERM -f "$PROCESS_PATTERN" 2>/dev/null || true
for i in 1 2 3 4 5; do
  pgrep -f "$PROCESS_PATTERN" >/dev/null || break
  sleep 0.3
done
if pgrep -f "$PROCESS_PATTERN" >/dev/null; then
  echo "Quit $APP before uninstalling. Nothing was removed." >&2
  exit 1
fi

# Reset only our grant before unregistering the installed bundle.
if ! tccutil reset Accessibility "$BUNDLE_ID"; then
  echo "Warning: Accessibility reset failed; remove only $APP from Accessibility settings if it remains." >&2
fi
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
if ! "$LSREGISTER" -u "$DEST"; then
  echo "Warning: could not unregister the app from Launch Services." >&2
fi
rm -rf -- "$DEST"
[ ! -e "$DEST" ] || { echo "Could not remove $DEST." >&2; exit 1; }
echo "Uninstalled $APP. User preferences and project files were preserved."
