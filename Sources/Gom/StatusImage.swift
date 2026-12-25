import AppKit

@MainActor
enum StatusImage {
    private static let height: CGFloat = 22
    private static let singleLineFont = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
    private static let doubleLineFont = NSFont.monospacedDigitSystemFont(ofSize: 9, weight: .semibold)
    private static let lineGap: CGFloat = 3
    private static let backgroundPadding: CGFloat = 4
    private static let backgroundHeight: CGFloat = 20
    private static let backgroundRadius: CGFloat = 5

    static func image(isAwake: Bool, watts: [String]) -> NSImage {
        let lines = watts.isEmpty ? ["Gom"] : watts
        let font = lines.count == 1 ? singleLineFont : doubleLineFont
        // Room for two digits keeps the item still when the power goes from one digit to two.
        let widestLines = watts.isEmpty ? lines : lines + ["+00W"]
        let textWidth = widestLines.map { text($0, in: font).size().width }.max() ?? 0
        let padding = isAwake ? backgroundPadding : 0
        let size = NSSize(width: ceil(textWidth) + 2 * padding, height: height)

        let image = NSImage(size: size, flipped: true) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.beginTransparencyLayer(auxiliaryInfo: nil)
            if isAwake {
                drawBackground(width: size.width)
                context.setBlendMode(.destinationOut)
            }
            draw(lines, in: font, right: size.width - padding)
            context.endTransparencyLayer()
            return true
        }
        image.isTemplate = true
        let name = isAwake ? "Gom, awake" : "Gom"
        image.accessibilityDescription = ([name] + watts).joined(separator: ", ")
        return image
    }

    private static func text(_ line: String, in font: NSFont) -> NSAttributedString {
        NSAttributedString(string: line, attributes: [.font: font])
    }

    private static func draw(_ lines: [String], in font: NSFont, right: CGFloat) {
        let lineHeight = font.capHeight + lineGap
        let firstMiddle = height / 2 - lineHeight * CGFloat(lines.count - 1) / 2
        for (index, line) in lines.enumerated() {
            let text = text(line, in: font)
            let middle = firstMiddle + lineHeight * CGFloat(index)
            let top = middle + font.capHeight / 2 - font.ascender
            text.draw(at: NSPoint(x: right - text.size().width, y: top))
        }
    }

    private static func drawBackground(width: CGFloat) {
        let area = NSRect(x: 0, y: (height - backgroundHeight) / 2, width: width, height: backgroundHeight)
        NSColor.black.setFill()
        NSBezierPath(roundedRect: area, xRadius: backgroundRadius, yRadius: backgroundRadius).fill()
    }
}
