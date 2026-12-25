import Foundation
import CoreGraphics

enum FavoriteKind: String, Codable, Hashable {
    case application
    case statusMenu
}

// Persistent identities deliberately exclude PIDs, status row positions and AX references.
struct FavoriteKey: Codable, Hashable {
    let kind: FavoriteKind
    let applicationIdentity: String
    let menuIdentity: String?
}

struct FavoriteItem: Codable, Equatable, Identifiable {
    let key: FavoriteKey
    let title: String
    let appName: String
    let bundleIdentifier: String?
    let bundlePath: String?

    var id: FavoriteKey { key }

    static func applicationIdentity(bundleIdentifier: String?, bundlePath: String?) -> String? {
        if let identifier = nonempty(bundleIdentifier) { return "bundle:" + identifier }
        if let path = nonempty(bundlePath) { return "path:" + path }
        return nil
    }

    static func application(title: String, bundleIdentifier: String?, bundlePath: String?) -> FavoriteItem? {
        guard let identity = applicationIdentity(bundleIdentifier: bundleIdentifier, bundlePath: bundlePath) else { return nil }
        return FavoriteItem(key: FavoriteKey(kind: .application, applicationIdentity: identity, menuIdentity: nil),
                            title: title, appName: title, bundleIdentifier: bundleIdentifier, bundlePath: bundlePath)
    }

    static func status(title: String, appName: String, bundleIdentifier: String?, bundlePath: String?,
                       axIdentifier: String?, stableTitle: String?) -> FavoriteItem? {
        guard let identity = applicationIdentity(bundleIdentifier: bundleIdentifier, bundlePath: bundlePath) else { return nil }
        let menuIdentity: String
        if let value = nonempty(axIdentifier) { menuIdentity = "ax:" + value }
        else if let value = nonempty(stableTitle) { menuIdentity = "title:" + value }
        else { return nil } // Never pin an unnamed menu by its transient position.
        return FavoriteItem(key: FavoriteKey(kind: .statusMenu, applicationIdentity: identity, menuIdentity: menuIdentity),
                            title: title, appName: appName, bundleIdentifier: bundleIdentifier, bundlePath: bundlePath)
    }

    private static func nonempty(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }
}

enum FavoriteStore {
    static let storageKey = "favorites.v1"

    static func normalized(_ items: [FavoriteItem]) -> [FavoriteItem] {
        var seen = Set<FavoriteKey>()
        return items.filter { item in
            guard !item.key.applicationIdentity.isEmpty, !item.title.isEmpty,
                  FavoriteItem.applicationIdentity(bundleIdentifier: item.bundleIdentifier, bundlePath: item.bundlePath) == item.key.applicationIdentity,
                  (item.key.kind == .application && item.key.menuIdentity == nil) ||
                    (item.key.kind == .statusMenu && !(item.key.menuIdentity ?? "").isEmpty) else { return false }
            return seen.insert(item.key).inserted
        }
    }

    static func load(from defaults: UserDefaults = .standard) -> [FavoriteItem] {
        guard let data = defaults.data(forKey: storageKey),
              let items = try? JSONDecoder().decode([FavoriteItem].self, from: data) else { return [] }
        return normalized(items)
    }

    static func save(_ items: [FavoriteItem], to defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(normalized(items)) else { return }
        defaults.set(data, forKey: storageKey)
    }

    static func toggling(_ item: FavoriteItem, in items: [FavoriteItem]) -> [FavoriteItem] {
        if items.contains(where: { $0.key == item.key }) {
            return items.filter { $0.key != item.key }
        }
        return normalized(items + [item])
    }

    static func moving(_ source: FavoriteKey, to target: FavoriteKey, in items: [FavoriteItem]) -> [FavoriteItem] {
        guard source != target, let from = items.firstIndex(where: { $0.key == source }),
              let to = items.firstIndex(where: { $0.key == target }) else { return items }
        var result = items
        let item = result.remove(at: from)
        result.insert(item, at: to)
        return result
    }

    // Hit-test the same measured cells used by the local grip gesture. A drop
    // outside the viewport, on the source, in a gutter, or onto an item that
    // disappeared must not reorder anything.
    static func reorderTarget(source: FavoriteKey, location: CGPoint, frames: [FavoriteKey: CGRect],
                              viewport: CGRect, search: String, in items: [FavoriteItem]) -> FavoriteKey? {
        guard search.isEmpty, viewport.contains(location),
              items.contains(where: { $0.key == source }) else { return nil }
        let hits = items.filter { item in
            guard let frame = frames[item.key], !frame.isEmpty else { return false }
            return frame.contains(location)
        }
        guard hits.count == 1, let target = hits.first?.key, target != source else { return nil }
        return target
    }

    static func refreshingMetadata(_ items: [FavoriteItem], from available: [FavoriteItem]) -> [FavoriteItem] {
        let grouped = Dictionary(grouping: available, by: \.key)
        return items.map { item in
            guard let matches = grouped[item.key], matches.count == 1, let match = matches.first else { return item }
            // A transient launch/AX scan can omit the bundle path during reinstall.
            // Retain the last known path without changing the persistent identity.
            return FavoriteItem(key: match.key, title: match.title, appName: match.appName,
                                bundleIdentifier: match.bundleIdentifier, bundlePath: match.bundlePath ?? item.bundlePath)
        }
    }

    static func uniqueKeys(_ items: [FavoriteItem]) -> Set<FavoriteKey> {
        Set(Dictionary(grouping: items, by: \.key).filter { $0.value.count == 1 }.keys)
    }
}
