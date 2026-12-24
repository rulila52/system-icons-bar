# Acceptance checklist

Run on macOS 13/14/15/26 if available and macOS 27 separately. No macOS runtime checks have been executed yet.

- [ ] `./build.sh --no-launch`: compile, plist validation, codesign; run `open build/SystemIconsBar.app`.
- [ ] Open/close popover using mouse, keyboard and outside-click; verify light/dark and narrow/notched displays, VoiceOver.
- [ ] Search app name; activate a running app; launch and quit apps while panel remains open; stale tile gracefully recovers.
- [ ] Accessibility denied: no request at launch, app grid works. Click Enable Accessibility, grant in System Settings and Refresh. Revoke / deny, refresh, confirm graceful empty state.
- [ ] Actual accessible status menu opens on explicit selection; unsupported/terminated app and failed AXPress show a fallback; no input is injected automatically.
- [ ] Native hiding initially off. Enable, move separator with Command, rearrange icons, collapse and expand repeatedly. All actual icons recover when disable/quit/reopen; wrong separator ordering must refuse collapse.
- [ ] macOS 27+: no native hiding option; app grid and supported AX menus remain available.
- [ ] Multiple monitors, fullscreen, switching Spaces, disconnect display; make sure trigger stays available and recovery works.
- [ ] Login item enabled/disabled via OS; restart app; confirm no duplicate processes and startup expanded.
- [ ] Install/update at /Applications; existing unrelated app must never be replaced. ZIP contains .app and intact signature.

## Windows static checks — 24.12.2026

- PASS: Bash syntax (`bash -n`) for build.sh, install.sh and release.sh.
- PASS: Info.plist XML parse, bundle ID and version inspected.
- PASS: Node syntax for generate-icon.cjs and ICNS container structure; 128, 256, 512 and 1024 px PNG representations.
- NOT RUN: Swift type-check/build, signing, install and interactive behavior (no macOS host available).
