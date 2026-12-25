import AppKit

// Same compact, content-based status item sizing in System Icons Bar and Winter Desk.
// A shared point-sized canvas prevents different SF Symbol aspect ratios from changing the slot.
enum CompactStatusIcon {
    static let canvasSize = NSSize(width: 16, height: 16)

    static func make(_ name: String, description: String) -> NSImage? {
        guard let original = NSImage(systemSymbolName: name, accessibilityDescription: description) else { return nil }
        let configuration = NSImage.SymbolConfiguration(pointSize: 14, weight: .regular, scale: .medium)
        let symbol = original.withSymbolConfiguration(configuration) ?? original
        guard symbol.size.width > 0, symbol.size.height > 0 else { return nil }

        // Draw at the destination display's resolution, preserving the symbol's proportions.
        let image = NSImage(size: canvasSize, flipped: false) { rect in
            let scale = min(1, min(rect.width / symbol.size.width, rect.height / symbol.size.height))
            let size = NSSize(width: symbol.size.width * scale, height: symbol.size.height * scale)
            let destination = NSRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2,
                                     width: size.width, height: size.height)
            symbol.draw(in: destination, from: .zero, operation: .sourceOver, fraction: 1)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = description
        return image
    }
}
