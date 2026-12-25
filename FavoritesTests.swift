import Foundation

@main
struct FavoritesTests {
    static func main() {
        PanelGeometryTests.run()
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

        // Missing status menu must survive refresh; duplicate/ambiguous matches never replace it.
        items = FavoriteStore.refreshingMetadata(items, from: [relocated])
        precondition(items[0] == relocated && items[1] == status && items[2] == pathOnly)
        items = FavoriteStore.refreshingMetadata(items, from: [status, changingTitle])
        precondition(items[1] == status)
        items = FavoriteStore.refreshingMetadata(items, from: [changingTitle])
        precondition(items[1] == changingTitle)
        FavoriteStore.save(items, to: defaults)
        precondition(FavoriteStore.load(from: defaults) == items)
        items = FavoriteStore.toggling(changingTitle, in: items)
        precondition(items.map(\.key) == [app.key, pathOnly.key])
        FavoriteStore.save(items, to: defaults)
        precondition(FavoriteStore.load(from: defaults) == items)
        defaults.set(Data("corrupt json".utf8), forKey: FavoriteStore.storageKey)
        precondition(FavoriteStore.load(from: defaults).isEmpty)
        print("PASS: identities, toggle, duplicates, order, missing entries, metadata, persistence and corrupt data")
    }
}
