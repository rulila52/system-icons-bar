# Changelog

## 0.2.6 - 25.12.2026

- Use a compact content-width menu-bar icon consistent with Winter Desk and closer to MouseInvert; keep the Advanced divider and hiding geometry unchanged.

## 0.2.5 - 25.12.2026

- Retain the last known bundle path during a transient scan; resolve a pinned status menu's owning application icon even when the menu is temporarily unavailable. Unavailable menus remain inactive.

## 0.2.4 - 25.12.2026

- Preserve the measured pinned-list viewport when SwiftUI merges default layout preferences; use the same coordinate space for the viewport, tiles and grip.

## 0.2.3 - 25.12.2026

- Correct pinned-item reordering with a local grip gesture and clear target highlight; move only after a valid drop on another visible pinned tile.
- Keep Move earlier / Move later as a context-menu alternative. Reordering remains disabled while filtering.

## 0.2.2 - 25.12.2026

- Fit the menu-bar popover and recovery window to the current display's safe visible bounds; keep the list switch visible and use the recovery window if the popover cannot fit.
- Keep a single list scrollbar; on very short displays, footer controls move into the same scroll area. Move the version label beside Quit.

## 0.2.1 - 25.12.2026

- Replaced nested scrolling with one scroll area and an Apps / Status menus switch; pins remain at the top of either list.
- Made pin buttons larger and visibly separate from opening an application or menu. Added the current version to the header.

## 0.2.0 · 25.12.2026

- Added persistent favorites for running applications and uniquely identifiable status menus, fixed at the top with independent pin/unpin controls and reorder grips.
- Favorite applications can launch even when not running; unavailable status pins stay visible and removable. Pinning does not change native hiding or menu bar settings.
- Added automatic tests for persistent keys, duplicates, order, metadata refresh and corrupted storage.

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
