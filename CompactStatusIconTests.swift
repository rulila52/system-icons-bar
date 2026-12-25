import AppKit

enum CompactStatusIconTests {
    static func run() {
        let cases = [
            ("chevron.up.square", "System Icons Bar"),
            ("snowflake", "Winter Desk"),
            ("paintbrush.pointed.fill", "Winter Desk: interaction active")
        ]
        for (symbol, description) in cases {
            guard let image = CompactStatusIcon.make(symbol, description: description) else {
                preconditionFailure("Missing menu bar symbol: \(symbol)")
            }
            precondition(image.size == NSSize(width: 16, height: 16))
            precondition(image.isTemplate)
            precondition(image.accessibilityDescription == description)
        }
        print("PASS: common compact menu bar canvas, template icons and accessibility descriptions")
    }
}
