import SwiftUI
import CoreGraphics

struct FavoriteFramesPreference: PreferenceKey {
    static let defaultValue: [FavoriteKey: CGRect] = [:]
    static func reduce(value: inout [FavoriteKey: CGRect], nextValue: () -> [FavoriteKey: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}
struct FavoriteViewportPreference: PreferenceKey {
    static let defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        // Views without this preference produce .zero. A default must not
        // overwrite the actual viewport when SwiftUI combines sibling views.
        let next = nextValue()
        if !next.isEmpty { value = next }
    }
}
