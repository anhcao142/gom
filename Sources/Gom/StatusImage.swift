import AppKit

@MainActor
enum StatusImage {
    private static let height: CGFloat = 22
    private static let spacing: CGFloat = 5
    private static let glyphCrop = NSRect(x: 16, y: 10, width: 72, height: 78)
    private static let glyphHeight: CGFloat = 18
    private static let wattsFont = NSFont.monospacedDigitSystemFont(ofSize: 9, weight: .semibold)
    private static let wattsLineGap: CGFloat = 3

    static func image(isAwake: Bool, watts: [String]) -> NSImage {
        let glyphWidth = glyphCrop.width * glyphHeight / glyphCrop.height
        // Room for two digits keeps the item still when the power goes from one digit to two.
        let wattsWidth = (watts + ["+00W"]).map(width).max() ?? 0
        let wattsColumn = watts.isEmpty ? 0 : wattsWidth + spacing
        let size = NSSize(width: ceil(glyphWidth + wattsColumn), height: height)

        let image = NSImage(size: size, flipped: true) { _ in
            drawGlyph(isFilled: isAwake)
            let lineHeight = wattsFont.capHeight + wattsLineGap
            let firstMiddle = height / 2 - lineHeight * CGFloat(watts.count - 1) / 2
            for (index, line) in watts.enumerated() {
                draw(line, x: size.width - width(of: line), middle: firstMiddle + lineHeight * CGFloat(index))
            }
            return true
        }
        image.isTemplate = true
        let name = isAwake ? "Gom, awake" : "Gom"
        image.accessibilityDescription = ([name] + watts).joined(separator: ", ")
        return image
    }

    private static func width(of text: String) -> CGFloat {
        ceil(NSAttributedString(string: text, attributes: [.font: wattsFont]).size().width)
    }

    private static func draw(_ text: String, x: CGFloat, middle: CGFloat) {
        let top = middle + wattsFont.capHeight / 2 - wattsFont.ascender
        NSAttributedString(string: text, attributes: [.font: wattsFont]).draw(at: NSPoint(x: x, y: top))
    }

    private static func drawGlyph(isFilled: Bool) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        let transform = NSAffineTransform()
        transform.translateX(by: 0, yBy: (height - glyphHeight) / 2)
        transform.scale(by: glyphHeight / glyphCrop.height)
        transform.translateX(by: -glyphCrop.minX, yBy: -glyphCrop.minY)
        transform.concat()

        NSColor.black.set()
        let tray = trayPath()
        tray.lineWidth = 7
        tray.lineJoinStyle = .round
        tray.stroke()
        if isFilled {
            tray.fill()
        }
        boltPath().fill()
    }

    private static func trayPath() -> NSBezierPath {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 22, y: 52))
        path.line(to: NSPoint(x: 38, y: 52))
        path.line(to: NSPoint(x: 44, y: 61))
        path.line(to: NSPoint(x: 60, y: 61))
        path.line(to: NSPoint(x: 66, y: 52))
        path.line(to: NSPoint(x: 82, y: 52))
        path.appendArc(from: NSPoint(x: 82, y: 83), to: NSPoint(x: 75, y: 83), radius: 7)
        path.appendArc(from: NSPoint(x: 22, y: 83), to: NSPoint(x: 22, y: 76), radius: 7)
        path.close()
        return path
    }

    private static func boltPath() -> NSBezierPath {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 56, y: 12))
        for point in [(41, 33), (51, 33), (47, 48), (63, 27), (53, 27)] {
            path.line(to: NSPoint(x: point.0, y: point.1))
        }
        path.close()
        return path
    }
}
