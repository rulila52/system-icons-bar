import Foundation
import CoreGraphics

@main
struct FavoritesTests {
    static func main() {
        PanelGeometryTests.run()
        CompactStatusIconTests.run()
        let suite = "SystemIconsBar.tests." + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let app = FavoriteItem.application(title: "Example", bundleIdentifier: "com.example.app", bundlePath: "/Applications/Example.app")!
        let relocated = FavoriteItem.application(title: "Example 2", bundleIdentifier: "com.example.app", bundlePath: "/Applications/Example 2.app")!
        let pathOnly = FavoriteItem.application(title: "Local", bundleIdentifier: nil, bundlePath: "/Applications/Local.app")!
        let status = FavoriteItem.status(title: "Menu", appName: "Example", bundleIdentifier: "com.example.app", bundlePath: "/Applications/Example.app", axIdentifier: "menu", stableTitle: nil)!
        let changingTitle = FavoriteItem.status(title: "Updated Menu", appName: "Example", bundleIdentifier: "com.example.app", bundlePath: nil, axIdentifier: "menu", stableTitle: "different")!
        let fallback = FavoriteItem.status(title: "Distinct", appName: "Example", bundleIdentifier: "com.example.app", bundlePath: nil, axIdentifier: nil, stableTitle: "Distinct")!
        let fallbackRenamed = FavoriteItem.status(title: "Renamed", appName: "Example", bundleIdentifier: "com.example.app", bundlePath: nil, axIdentifier: nil, stableTitle: "Renamed")!

        precondition(FavoriteStore.load(from: defaults).isEmpty)
        precondition(app.key == relocated.key)
        precondition(app.key != status.key)
        precondition(pathOnly.key.applicationIdentity == "path:/Applications/Local.app")
        precondition(status.key == changingTitle.key)
        let temporarilyMissingPath = FavoriteStore.refreshingMetadata([status], from: [changingTitle])
        precondition(temporarilyMissingPath.first?.bundlePath == status.bundlePath)
        precondition(temporarilyMissingPath.first?.title == changingTitle.title)
        precondition(fallback.key != fallbackRenamed.key)
        precondition(FavoriteItem.status(title: "Unnamed", appName: "Example", bundleIdentifier: "com.example.app", bundlePath: nil, axIdentifier: nil, stableTitle: nil) == nil)
        precondition(FavoriteItem.application(title: "Unknown", bundleIdentifier: nil, bundlePath: nil) == nil)
        precondition(FavoriteStore.uniqueKeys([status, changingTitle, fallback]) == Set([fallback.key]))

        var items = FavoriteStore.toggling(app, in: [])
        items = FavoriteStore.toggling(status, in: items)
        items = FavoriteStore.toggling(pathOnly, in: items)
        precondition(items.map(\.key) == [app.key, status.key, pathOnly.key])
        precondition(FavoriteStore.normalized([app, relocated, status]).map(\.key) == [app.key, status.key])
        items = FavoriteStore.moving(pathOnly.key, to: app.key, in: items)
        precondition(items.map(\.key) == [pathOnly.key, app.key, status.key])
        items = FavoriteStore.moving(pathOnly.key, to: status.key, in: items)
        precondition(items.map(\.key) == [app.key, status.key, pathOnly.key])
        precondition(FavoriteStore.moving(fallback.key, to: app.key, in: items) == items)

        // Grip gestures and context menu use the same stable-key move rule.
        let viewport = CGRect(x: 0, y: 0, width: 220, height: 150)
        let frames = [app.key: CGRect(x: 0, y: 0, width: 100, height: 70),
                      status.key: CGRect(x: 110, y: 0, width: 100, height: 70),
                      pathOnly.key: CGRect(x: 0, y: 80, width: 100, height: 70)]
        // SwiftUI combines sibling preferences, including the implicit default.
        // Exercise the real UI reducers rather than a duplicate model implementation.
        var mergedViewport = FavoriteViewportPreference.defaultValue
        FavoriteViewportPreference.reduce(value: &mergedViewport) { viewport }
        FavoriteViewportPreference.reduce(value: &mergedViewport) { FavoriteViewportPreference.defaultValue }
        precondition(mergedViewport == viewport)
        let shiftedViewport = CGRect(x: 10, y: 20, width: 180, height: 100)
        FavoriteViewportPreference.reduce(value: &mergedViewport) { shiftedViewport }
        FavoriteViewportPreference.reduce(value: &mergedViewport) { .zero }
        precondition(mergedViewport == shiftedViewport)
        var mergedFrames = FavoriteFramesPreference.defaultValue
        FavoriteFramesPreference.reduce(value: &mergedFrames) { frames }
        FavoriteFramesPreference.reduce(value: &mergedFrames) { FavoriteFramesPreference.defaultValue }
        precondition(mergedFrames == frames)

        // A valid drop must still succeed after default preference contributions.
        FavoriteViewportPreference.reduce(value: &mergedViewport) { viewport }
        FavoriteViewportPreference.reduce(value: &mergedViewport) { .zero }
        precondition(FavoriteStore.reorderTarget(source: app.key, location: CGPoint(x: 120, y: 35),
                                                  frames: mergedFrames, viewport: mergedViewport,
                                                  search: "", in: items) == status.key)

        func target(_ source: FavoriteItem, _ x: CGFloat, _ y: CGFloat,
                    search: String = "", current: [FavoriteItem]? = nil,
                    visible: CGRect? = nil, measured: [FavoriteKey: CGRect]? = nil) -> FavoriteKey? {
            FavoriteStore.reorderTarget(source: source.key, location: CGPoint(x: x, y: y),
                                        frames: measured ?? frames, viewport: visible ?? viewport,
                                        search: search, in: current ?? items)
        }
        precondition(target(app, 120, 35) == status.key) // same-row forward
        precondition(target(status, 50, 100) == pathOnly.key) // next row
        precondition(target(pathOnly, 50, 35) == app.key) // previous row
        precondition(target(app, 50, 35) == nil) // own cell
        precondition(target(app, 105, 35) == nil) // gutter
        precondition(target(app, 120, 35, search: "example") == nil) // filtering
        precondition(target(app, 120, 35, current: [app, pathOnly]) == nil) // target removed
        precondition(target(app, 120, 35, current: [status, pathOnly]) == nil) // source removed
        precondition(target(app, 50, 100, visible: CGRect(x: 0, y: 0, width: 220, height: 75)) == nil) // clipped row
        precondition(target(app, 120, 35, measured: [app.key: frames[app.key]!, status.key: .zero]) == nil)
        precondition(target(app, 50, 35, measured: [app.key: frames[app.key]!, status.key: frames[app.key]!]) == nil) // overlap
        let dragged = FavoriteStore.moving(app.key, to: target(app, 50, 100)!, in: items)
        precondition(dragged.map(\.key) == [status.key, pathOnly.key, app.key]) // last cell is reachable
        precondition(FavoriteStore.moving(app.key, to: app.key, in: items) == items)
        precondition(FavoriteStore.moving(fallback.key, to: app.key, in: items) == items)

        // Missing status menu must survive refresh; duplicate/ambiguous matches never replace it.
        items = FavoriteStore.refreshingMetadata(items, from: [relocated])
        precondition(items[0] == relocated && items[1] == status && items[2] == pathOnly)
        items = FavoriteStore.refreshingMetadata(items, from: [status, changingTitle])
        precondition(items[1] == status)
        items = FavoriteStore.refreshingMetadata(items, from: [changingTitle])
        precondition(items[1] == temporarilyMissingPath[0])
        FavoriteStore.save(items, to: defaults)
        precondition(FavoriteStore.load(from: defaults) == items)
        items = FavoriteStore.toggling(changingTitle, in: items)
        precondition(items.map(\.key) == [app.key, pathOnly.key])
        FavoriteStore.save(items, to: defaults)
        precondition(FavoriteStore.load(from: defaults) == items)
        defaults.set(Data("corrupt json".utf8), forKey: FavoriteStore.storageKey)
        precondition(FavoriteStore.load(from: defaults).isEmpty)
        print("PASS: identities, toggle, duplicates, order, missing entries, metadata, persistence, grip hit-testing, reorder and corrupt data")
    }
}
