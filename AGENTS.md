# System Icons Bar

- Native macOS 13+ app; prefer public AppKit/SwiftUI/Accessibility APIs.
- Do not use global event taps, screen capture, private frameworks, or automatic grants of privacy permissions.
- Distinguish application icons, accessible status menu entries, and genuine system menu bar icons. Never label app icons as tray icons.
- Native hiding is a reversible, opt-in geometry experiment, disabled on macOS 27+. Always start expanded and provide a recovery path.
- User-facing behavior changes belong in CHANGELOG.md and the Russian project note. Use SemVer; increment CFBundleVersion for releases.
- Run `./build.sh`, validate plist/codesign and exercise the real app on macOS before claiming acceptance. Windows-only inspection is not macOS runtime testing.

- Favorite keys must not use a PID or menu row index; ambiguous/unavailable status menu pins stay inactive. Run ./test.sh before publishing favorites changes. Do not mix pin and primary activation into a nested button.
