# Acceptance checklist

- [ ] `./test.sh`: Favorites persistence, identity, actual SwiftUI preference reducer regression, reorder hit-testing and panel geometry tests.
- [ ] 0.2.4: Recheck grip reorder on physical Mac in both surfaces. Observe source fade and target outline separately: if source fades but target never outlines, report a hit-test/measurement issue; if both are absent, report a gesture issue. Verify the chosen tile order changes on valid release and remains after restart.
- [ ] 0.2.3: On both the popover and recovery window, drag the grip over a different visible pinned tile, check source fade and target highlight, then release. Verify horizontal/vertical and first/last moves, same tile and gutter do nothing, release outside list or clipped viewport does nothing, cancellation does not persist anything, filtering disables reordering, and a right-click Move earlier/later still works. Confirm pin/unpin and activation remain independent and the order survives restart.
- [ ] 0.2.2: Verify menu-bar popover and independent recovery window with many pinned items/errors, notch, auto-hidden and placed Dock, high and low display scaling; header/search/Apps-Status switch always reachable. Drag the recovery window between monitors (including negative/vertical origins), disconnect a monitor and reopen; the title bar must remain inside that display's visible area. For short screens, confirm one scroll and footer remains reachable.
- [ ] Pin/unpin app and status row; one click on pin must not activate app or open menu. Pin section is absent when empty, topmost after search when populated, part of the single shared scroll area and counted. Unpin a disabled favorite; drag reorder and context menu move persist after app restart; shared search hides nonmatching pins.
- [ ] Close a pinned app and reopen it by clicking the pin tile. Unavailable status menu (Accessibility revoked, app terminated, item disabled in macOS or ambiguous identifier) stays pinned but disabled until the matching status returns. Verify distinct status/application pins for one bundle, no change to Advanced visibility or native status-item order.

Run on macOS 13/14/15/26 if available and macOS 27 separately. The owner manually reported that ordinary application activation works in 0.1.0; the following 0.1.1 acceptance checks are pending on macOS.

- [ ] `./build.sh`: compile, plist validation, codesign; verify the installed instance stays running and the build copy does not launch. Launch it explicitly with `open build/SystemIconsBar.app` only if testing the build copy.
- [ ] First launch of 0.1.1 opens an independent recovery window; repeated opening from Applications/Spotlight or `open /Applications/SystemIconsBar.app` works even with icon under notch/crowded out; closing only the window keeps the app running, without duplicate process.
- [ ] Switch to Finder/free space, then ⌘-drag the utility to an unobscured position. Visible icon opens the normal popover; recovery window is independent of popover. Check keyboard and outside-click; verify light/dark, VoiceOver, multiple monitors and notched displays.
- [ ] Refresh control has no initial focus outline; search receives initial focus. Keyboard navigation still works and outer edge/right-side glyphs of a long list remain visible when scrolling, with automatic and always-visible macOS scroll indicator settings.
- [ ] Search app name; activate a running app; launch and quit apps while panel remains open; stale tile gracefully recovers.
- [ ] With many statuses, apps and pins, switch lists without scrolling to another section; verify one vertical scrollbar and no nested scrolling. Scroll with wheel/trackpad and keyboard, switch and search reset to top; pins stay first in both views. Check counts, empty/loading/permission states, small recovery windows, footer, always-visible scroll indicators, light/dark, and pin hit areas. Confirm the header shows the installed version.
- [ ] Accessibility denied: no request at launch, app grid works. Click Enable Accessibility, grant in System Settings and Refresh. Revoke / deny, refresh, confirm graceful empty state.
- [ ] Actual accessible status menu opens on explicit selection; unsupported/terminated app and failed AXPress show a fallback; no input is injected automatically.
- [ ] Native hiding initially off. Enable, follow inline steps, move separator with Command, rearrange icons, then click Hide directly. With separator on the right, inaccessible icon or different displays, Hide must leave all icons visible and show a useful inline explanation; correcting the order and retrying should work without any separate check. Collapse and expand repeatedly; both successful Hide and Show close an anchored popover but leave the independent recovery window available. A rejected Hide keeps its hint visible; verify automatic undo/recovery window if the control moves into notch/off-screen. All actual icons recover when disable/quit/reopen.
- [ ] macOS 27+: no native hiding option; app grid and supported AX menus remain available.
- [ ] Multiple monitors, fullscreen, switching Spaces, disconnect display; make sure trigger stays available and recovery works.
- [ ] Login item enabled/disabled via OS; restart app; confirm no duplicate processes and startup expanded.
- [ ] Install/update at /Applications; existing unrelated app must never be replaced. ZIP contains .app, install.sh and uninstall.sh, with intact signature.
- [ ] Extract ZIP in a clean folder and run bash install.sh without a build directory; run bash uninstall.sh. Confirm the running app stops, only its own grant and installed bundle are removed, preferences remain, and repeated uninstall reports not installed. Wrong bundle ID or a stuck process must prevent removal.
- [ ] With Accessibility previously granted, rebuild and install. The installed bundle is registered before the installer resets only `com.local.SystemIconsBar` and launches it. Grant access again, Refresh/relaunch, and check that the status menus work; confirm MouseInvert and other apps retain their permissions. If reset fails, installation should still launch with a clear warning. With access denied, app switching and advanced native hiding still work.

## Windows static checks — 24.12.2026

0.1.1 check results are recorded below; the 0.1.0 icon file and packaging scripts are unchanged.

- PASS: Bash syntax (`bash -n`) for build.sh, install.sh and release.sh.
- PASS: Info.plist XML parse, bundle ID and version inspected.
- PASS: Node syntax for generate-icon.cjs and ICNS container structure; 128, 256, 512 and 1024 px PNG representations.
- NOT RUN: Swift type-check/build, signing, install and interactive behavior (no macOS host available).

## Build/install/uninstall script simulation — 24.12.2026

- PASS: Bash syntax and 18 simulated scenarios covering build only, source/release install, reset/register failures, foreign bundle ID, invalid signature, uninstall (including stuck process and symlink), and ZIP layout with identical scripts. Native macOS commands were mocked; physical Mac verification remains pending.

## Unreleased first feedback acceptance

Pin a Winter Desk status menu, quit/reinstall that app, reopen; verify app icon remains recoverable from the matching bundle even if AX menu disappears; it remains inactive until the correct menu is discoverable. Test no repinning or order changes and the metadata preservation test. Mac build and physical acceptance pending.

## Unreleased compact menu-bar icon acceptance

- [ ] Compare the icon in the same menu bar as MouseInvert and the other utility (light/dark mode, standard/Retina displays and Tahoe with/not without a notch). Verify native click target, accessibility, and no truncation. Exact SwiftUI MenuBarExtra spacing may vary by macOS.
- [ ] Native tests verify the 16-point shared canvas, templating and accessibility descriptions for the square chevron and snowflake.
- [ ] System Icons Bar: the separate Advanced 14-point separator still expands, rejects invalid placement, hides and restores items safely. Winter Desk: the snowflake should remain unchanged during interaction; the tooltip and accessibility label should report interaction state, without moving neighboring menu-bar items.

## Native ARM64 runner fallback

The release workflow uses macos-26 by default. If GitHub cannot allocate a runner, dispatch with arm_runner=macos-15 to run natively on Apple Silicon using the installed Xcode 26.3. The workflow retains its SDK >=26, minOS 13, architecture, test, signing and archive checks. This fallback does not test the Tahoe UI; verify it on a physical Mac. See https://github.com/actions/runner-images/blob/main/images/macos/macos-15-arm64-Readme.md.
