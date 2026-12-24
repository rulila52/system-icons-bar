# System Icons Bar

A small native macOS menu bar utility inspired by the Windows notification-area overflow menu. Built with AppKit and SwiftUI, using the same single-source/bundle approach as MouseInvert.

## Features (0.1.1 prototype)

- Click the menu bar icon to open a compact searchable grid of running regular applications. Clicking a tile activates the running application.
- Optional Accessibility access enables a separate **Status menus** section: where supported, selecting an entry invokes that original menu via AXPress. The app does not capture status item pixels, intercept input or simulate arbitrary clicks. A running application tile is not a status icon.
- Experimental native hiding for macOS 13–26. This is separate from Accessibility status-menu discovery: see the setup and recovery steps below.
- An independent recovery window is offered on first use of 0.1.1, when the status item's geometry appears inaccessible, and when you reopen the application from Applications or Spotlight. It does not depend on the status item as an anchor.
- Optional launch at login through SMAppService. No background network calls.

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
3. Open the utility again or press **Check placement** in the setup section. The Hide button is enabled only after position checks pass. If the geometry is unsafe after collapsing, the app expands the bar again and offers its recovery window. macOS can still hide a status item because of crowding; these checks are deliberately conservative rather than a guarantee.
4. Choose **Hide menu bar icons**; choose **Show hidden menu bar icons**, disable the feature, or reopen the application to expand. The utility always starts expanded. On macOS 27+ this feature is intentionally unavailable.

No Accessibility permission is needed for this experiment. **Status menus** is a separate optional feature requiring Accessibility: selecting an entry attempts to open its original menu. It does not hide/rearrange icons.

## Build / install

Requires macOS 13+ and Xcode Command Line Tools. If needed: `xcode-select --install`.

```bash
chmod +x build.sh install.sh release.sh
./build.sh
# Install and update the app at a stable path:
./build.sh --no-launch && ./install.sh
# Package local ZIP; no notarization is configured:
./release.sh
```

The build produces `build/SystemIconsBar.app` and uses an ad-hoc signature. Grant Accessibility only if you want the Status menus section; regular application switching and native hiding do not need it. After granting access, click Refresh. Do not remove quarantine or change system security settings to run untrusted builds. For distribution, configure Developer ID signing and notarization separately.

## Platform limitations

The official NSStatusBar API manages only our own status items; there is no universal public API to move other apps' live status icons into our popover. [NSStatusItem.isVisible](https://developer.apple.com/documentation/appkit/nsstatusitem/isvisible) can remain true when the item is temporarily hidden for lack of space. [NSScreen](https://developer.apple.com/documentation/appkit/nsscreen) provides safe-area geometry used for a conservative guard around the camera housing, not a way to place status items programmatically. Status discovery is best-effort: some apps do not expose AXExtrasMenuBar, and accessibility behavior varies by macOS version. The 3-second scan is bounded and asynchronous; menus are opened only on explicit click. The native hiding experiment displaces icons, not applications, and may be limited by display size, notch, fullscreen, or OS changes. It is disabled on macOS 27+ where the older size technique is no longer reliable. No screenshot or screen-recording permission is requested.

## Validation

This source was prepared on Windows. The native SwiftUI/AppKit build and interactive test require a real Mac. See TESTING.md for the acceptance checklist.
