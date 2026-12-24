# Changelog

## 0.1.3 · 25.12.2026

- Show and Hide now dismiss the anchored popover consistently on a successful action, while the independent recovery window stays available.
- Status menus and running applications have separate bounded scroll areas, with visible section labels, counts and shared search. Small recovery windows retain access to all controls.

## 0.1.2 · 25.12.2026

- Build against the current macOS SDK (26 or later in CI), while retaining the macOS 13 deployment target. Native appearance on Tahoe needs interactive verification.
- Validate live separator placement when Hide is pressed; remove the separate Check placement button and explain unsafe placement inline.

## 0.1.1 · 24.12.2026

- Make build.sh a build-only operation, without launching or quitting the installed app. Installation remains explicit.
- Refresh Launch Services and reset stale Accessibility grants for this app during installation and updates, matching MouseInvert. Clarified the optional permission setup.
- Added uninstall.sh and bundled both install and uninstall scripts alongside the app in release ZIPs.
- Added an independent recovery window for first use, inaccessible menu bar geometry and application reopening; it no longer needs a visible popover anchor.
- Made the refresh control plain and gave search the initial focus. Reserved a trailing gutter inside the scrollable list to avoid overlay scroll indicator overlap.
- Clarified the distinction between Accessibility status menus and advanced native hiding. Added explicit placement guidance/checks and recovery if the control moves off-screen or into the camera housing.
- Native macOS build and interactive validation of this update are pending; Windows static checks only.

## 0.1.0 · 24.12.2026 (prototype)

- Added a menu bar popover with a running application grid and optional Accessibility status-menu discovery.
- Added experimental opt-in native menu bar hiding on macOS 13–26 and login item management.
- Added local build, install and ZIP packaging scripts. macOS validation is pending.
