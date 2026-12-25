import Foundation
import CoreGraphics

/// Screen geometry in AppKit's global logical points. visibleFrame already
/// excludes the menu bar, Dock and camera housing. Do not mix in pixel sizes.
enum PanelGeometry {
    static let preferredWidth: CGFloat = 340
    static let recoveryHeight: CGFloat = 620
    static let popoverHeight: CGFloat = 560
    static let margin: CGFloat = 8
    // Reserve room for the arrow, border and positioning when anchored below a status item.
    static let popoverAllowance: CGFloat = 24
    static let compactHeight: CGFloat = 360

    static func recoveryContentSize(visible: CGRect, chrome: CGSize) -> CGSize? {
        let width = min(preferredWidth, visible.width - margin * 2 - max(0, chrome.width))
        let height = min(recoveryHeight, visible.height - margin * 2 - max(0, chrome.height))
        guard width > 0, height > 0 else { return nil }
        return CGSize(width: width, height: height)
    }

    static func recoveryFrame(size: CGSize, visible: CGRect, proposedOrigin: CGPoint?) -> CGRect {
        let safe = visible.insetBy(dx: min(margin, visible.width / 2), dy: min(margin, visible.height / 2))
        let width = min(max(0, size.width), safe.width)
        let height = min(max(0, size.height), safe.height)
        let origin = proposedOrigin ?? CGPoint(x: safe.midX - width / 2, y: safe.midY - height / 2)
        return CGRect(x: min(max(origin.x, safe.minX), safe.maxX - width),
                      y: min(max(origin.y, safe.minY), safe.maxY - height), width: width, height: height)
    }

    static func popoverContentSize(visible: CGRect, anchor: CGRect) -> CGSize? {
        let width = min(preferredWidth, visible.width - margin * 2)
        let height = min(popoverHeight, min(visible.maxY, anchor.minY) - visible.minY - popoverAllowance)
        // If a normal panel will not fit, prefer the independent window rather than clipping the picker.
        guard width >= 260, height >= 240 else { return nil }
        return CGSize(width: width, height: height)
    }

    static func containsContent(_ frame: CGRect, visible: CGRect) -> Bool {
        frame.width > 0 && frame.height > 0 && visible.insetBy(dx: -1, dy: -1).contains(frame)
    }
}
