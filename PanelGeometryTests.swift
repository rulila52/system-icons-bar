import Foundation
import CoreGraphics

enum PanelGeometryTests {
    static func run() {
        let chrome = CGSize(width: 0, height: 28)
        // Retina/notch and Dock are already excluded by visibleFrame; values are points.
        let main = CGRect(x: 0, y: 38, width: 1440, height: 830)
        let standard = PanelGeometry.recoveryContentSize(visible: main, chrome: chrome)!
        precondition(standard == CGSize(width: 340, height: 620))
        let full = CGSize(width: standard.width, height: standard.height + chrome.height)
        let centered = PanelGeometry.recoveryFrame(size: full, visible: main, proposedOrigin: nil)
        precondition(main.contains(centered) && centered.midX == main.midX && centered.midY == main.midY)
        // No lower height floor that can push the title bar above a small display.
        let short = CGRect(x: -950, y: 300, width: 800, height: 400)
        let compact = PanelGeometry.recoveryContentSize(visible: short, chrome: chrome)!
        precondition(compact.height == 356 && compact.height < PanelGeometry.compactHeight)
        let shortFrame = PanelGeometry.recoveryFrame(size: CGSize(width: compact.width, height: compact.height + 28),
                                                     visible: short, proposedOrigin: CGPoint(x: -4000, y: 9000))
        precondition(short.contains(shortFrame) && shortFrame.minX == short.minX + 8 && shortFrame.maxY == short.maxY - 8)
        let moved = PanelGeometry.recoveryFrame(size: full, visible: main, proposedOrigin: centered.origin)
        precondition(moved == centered)
        let narrow = CGRect(x: 100, y: -700, width: 280, height: 300)
        let narrower = PanelGeometry.recoveryContentSize(visible: narrow, chrome: CGSize(width: 4, height: 28))!
        precondition(narrower == CGSize(width: 260, height: 256))
        precondition(PanelGeometry.recoveryContentSize(visible: CGRect(x: 0, y: 0, width: 2, height: 10), chrome: chrome) == nil)

        let anchor = CGRect(x: 1320, y: 875, width: 24, height: 26)
        precondition(PanelGeometry.popoverContentSize(visible: main, anchor: anchor) == CGSize(width: 340, height: 560))
        let shortAnchor = CGRect(x: -240, y: 704, width: 24, height: 26)
        precondition(PanelGeometry.popoverContentSize(visible: short, anchor: shortAnchor) == CGSize(width: 340, height: 376))
        // Anchor below normal menu bar or a screen nearly covered by Dock: use recovery instead.
        precondition(PanelGeometry.popoverContentSize(visible: main, anchor: CGRect(x: 40, y: 220, width: 24, height: 26)) == nil)
        precondition(PanelGeometry.popoverContentSize(visible: CGRect(x: 0, y: 0, width: 250, height: 900), anchor: anchor) == nil)
        precondition(PanelGeometry.containsContent(centered, visible: main))
        precondition(!PanelGeometry.containsContent(centered.offsetBy(dx: 0, dy: 300), visible: main))
        print("PASS: panel sizing, title-bar containment, compact mode, non-primary display origins, popup fallback and visible bounds")
    }
}
