# System Icons Bar

A small native macOS menu bar utility inspired by the Windows notification-area overflow menu. Built with AppKit and SwiftUI, using the same single-source/bundle approach as MouseInvert.

## Features (0.2.1 prototype)

- Click the menu bar icon to open a compact searchable grid of running regular applications. Clicking a tile activates the running application. Switch between Apps and Status menus with one shared scroll area; the search and switch stay visible, and pinned items appear first in either view.
- Optional Accessibility access enables a separate **Status menus** section: where supported, selecting an entry invokes that original menu via AXPress. The app does not capture status item pixels, intercept input or simulate arbitrary clicks. A running application tile is not a status icon.
- Experimental native hiding for macOS 13–26. This is separate from Accessibility status-menu discovery: see the setup and recovery steps below.
- An independent recovery window is offered on first use of 0.1.1, when the status item's geometry appears inaccessible, and when you reopen the application from Applications or Spotlight. It does not depend on the status item as an anchor. Both surfaces fit the visible bounds of the current display (including notch and Dock exclusions); when the anchored popover cannot fit, the independent window opens instead. On very short screens, the footer controls join the same scroll area while search and the list switch remain fixed.
- Optional launch at login through SMAppService. No background network calls.

The control icon uses native adaptive status-item width with a compact 16-point image canvas, matching Winter Desk. Advanced's draggable separator remains a separate control.

## Pinned items

Pin an app with the visible pin button above its tile, or pin an available status menu with the separate pin button next to its row. The top Pinned section appears only when there are pins. Use its filled pin to remove an item, drag the grip onto another visible pinned tile to reorder (the destination highlights), or choose Move earlier/later in its context menu. Clear the search before reordering; to move to a distant row, use the context menu or scroll first. The viewport and tile measurements use the same coordinate space; the gesture never accepts clipped or hidden destinations. Pinning, unpinning, and dragging do not activate the app or open the status menu.

Pinned applications open/activate even when not already running. A pinned status entry opens the original menu only if macOS currently exposes that exact entry; it displays a small Menu label rather than a live status icon. If it disappears or Accessibility is denied, the pin remains temporarily unavailable and can still be removed. Menus without a unique persistent identity cannot be pinned. System menu settings and Advanced hiding remain independent; pinning does not change any native icon visibility or position.

## If the menu bar icon is hidden

1. Reopen **System Icons Bar** from Applications or Spotlight (or run `open /Applications/SystemIconsBar.app` if installed). This opens the utility in a normal window independently of the status item and expands native hiding.
2. If the icon is behind the camera housing or crowded out, free some space in the menu bar. Try using Finder, which usually has fewer application menus, or temporarily remove an unnecessary menu bar item using System Settings or the item's own preferences.
3. When the icon is visible, hold **Command (⌘)** and drag it to an unobscured position. See [Apple's menu bar guide](https://support.apple.com/en-afri/guide/mac-help/mchlp1446/mac). macOS decides what can be displayed; the app cannot reliably set the order or move a hidden icon past the notch using the public status-item API.
4. Close the recovery window to return to normal background/menu-bar operation; reopening it does not start another process. Activity Monitor → Quit SystemIconsBar is an additional recovery option.

## Advanced: native menu bar hiding (macOS 13–26)

This opt-in experiment moves icons out of view; it does not copy them into the application grid. Start with both the utility icon and `|` separator visible on the same display:

1. Turn on **Advanced: hide native menu bar icons (experimental)**.
2. Hold ⌘ and drag the separator to the left of the utility icon. Position status icons you want hidden to the left of the separator. Keep visible icons on its right.
   `hidden icons  |  [System Icons Bar]  visible icons`
3. Choose **Hide menu bar icons**. It checks the current placement at the moment you click. If the separator is on the right, or either icon is inaccessible or on another display, nothing is hidden and the panel explains what to fix. If geometry becomes unsafe after collapsing, the app expands the bar again and offers its recovery window. macOS can still hide a status item because of crowding; these checks are deliberately conservative rather than a guarantee.
4. Choose **Show hidden menu bar icons**, disable the feature, or reopen the application to expand. The utility always starts expanded. Successful Show and Hide close the anchored popover so menu bar geometry can change safely; the independent recovery window stays open. Invalid Hide placement leaves the panel open with a hint. On macOS 27+ this feature is intentionally unavailable.

No Accessibility permission is needed for this experiment. **Status menus** is a separate optional feature requiring Accessibility: selecting an entry attempts to open its original menu. It does not hide/rearrange icons.

## Build / install

Requires macOS 13+ and Xcode Command Line Tools. If needed: `xcode-select --install`.

```bash
chmod +x build.sh install.sh uninstall.sh release.sh
./build.sh
# Install and update the app at a stable path:
./build.sh && ./install.sh
# Package local ZIP; no notarization is configured:
./release.sh
```

The build only produces `build/SystemIconsBar.app` and uses an ad-hoc signature. It does not launch the app or quit the installed copy. To run a development build explicitly: `open build/SystemIconsBar.app`. The old `--no-launch` argument is still accepted but unnecessary. The installer closes the old instance, verifies and installs the new bundle, refreshes Launch Services and resets stale Accessibility permission for **System Icons Bar only** before opening the installed copy. Rebuilding with an ad-hoc signature may invalidate an old permission even when the Settings switch still appears enabled.

Grant Accessibility only if you want the Status menus section; regular application switching and native hiding do not need it. After every installation or update, grant access again in System Settings → Privacy & Security → Accessibility, then click Refresh. If Refresh does not pick it up, quit and relaunch the installed copy in `/Applications`. Prefer the installed copy over launching a separate build copy. If the installer reports a reset failure, remove only the System Icons Bar entry in Accessibility settings and grant it again. The installer does not grant permissions automatically and does not change other apps' permissions.

To update from the checkout:

```bash
git pull --ff-only
./build.sh && ./install.sh
```

Do not remove quarantine or change system security settings to run untrusted builds. For distribution, configure Developer ID signing and notarization separately.

Release ZIPs contain the app, `install.sh` and `uninstall.sh` at the archive root. Extract the ZIP and run `bash install.sh` to install; source files and a compiler are not needed.

## Uninstall

Disable **Launch at login** in System Icons Bar before uninstalling (or remove the login item in System Settings → General → Login Items). From the repository:

```bash
./uninstall.sh
```

The script verifies the installed bundle identifier, stops the app and waits for it to exit, resets only its Accessibility grant, unregisters it from Launch Services and removes `/Applications/SystemIconsBar.app`. It aborts rather than force-killing a stuck process. Preferences, source files and build artifacts are preserved. No administrator privileges are requested; if the directory is not writable, remove the verified app manually via Finder.

## Platform limitations

The official NSStatusBar API manages only our own status items; there is no universal public API to move other apps' live status icons into our popover. [NSStatusItem.isVisible](https://developer.apple.com/documentation/appkit/nsstatusitem/isvisible) can remain true when the item is temporarily hidden for lack of space. [NSScreen](https://developer.apple.com/documentation/appkit/nsscreen) provides safe-area geometry used for a conservative guard around the camera housing, not a way to place status items programmatically. Status discovery is best-effort: some apps do not expose AXExtrasMenuBar, and accessibility behavior varies by macOS version. The 3-second scan is bounded and asynchronous; menus are opened only on explicit click. The native hiding experiment displaces icons, not applications, and may be limited by display size, notch, fullscreen, or OS changes. It is disabled on macOS 27+ where the older size technique is no longer reliable. No screenshot or screen-recording permission is requested.

## Validation

This source was prepared on Windows. The native SwiftUI/AppKit build and interactive test require a real Mac. See TESTING.md for the acceptance checklist.

## SDK selection and release compatibility

For release builds use macOS SDK 26 or newer while leaving the deployment target at macOS 13. This preserves current SwiftUI/AppKit appearance on Tahoe without unnecessarily dropping older macOS versions. The build script uses the SDK and compiler of the active Xcode or Command Line Tools together via `xcrun`; it does not silently select an older SDK.

```bash
xcode-select -p
xcrun --sdk macosx --show-sdk-version
./build.sh
xcrun vtool -show-build build/SystemIconsBar.app/Contents/MacOS/SystemIconsBar
```

If several Xcodes are installed, choose the desired one for this command only (adjust the path to the installed version):

```bash
DEVELOPER_DIR="/Applications/Xcode_26.6.app/Contents/Developer" ./build.sh
```

The executable should report SDK 26+ and minos 13.0. GitHub Actions uses `macos-26` and `macos-26-intel`, checks the linked SDK, minimum target, architecture, signature and ZIP content, and publishes only after both pass. In Actions → Build macOS release → Run workflow, choose publish=true and prerelease=false for an accepted stable release, or prerelease=true for a test release. Existing release tags and assets are not overwritten.
