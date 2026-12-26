import AppKit

/// The ScreenGrab mark: a letter inside a selection whose last corner is the
/// screenshot crosshair. Shared by the menu bar and the app icon (tools/icon.swift).
enum Mark {
    /// Draws in a square of side `size` with its origin at the bottom left.
    static func draw(size: CGFloat, weight: CGFloat, frame: NSColor, letter: NSColor, crosshair: NSColor) {
        let w = size * weight, low = w / 2, high = size - w / 2, arm = size * 0.25, bend = size * 0.09
        func stroke(_ color: NSColor, _ build: (NSBezierPath) -> Void) {
            let path = NSBezierPath()
            path.lineWidth = w
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            build(path)
            color.setStroke()
            path.stroke()
        }
        func corner(_ x: CGFloat, _ y: CGFloat, _ dx: CGFloat, _ dy: CGFloat) {
            stroke(frame) {
                $0.move(to: NSPoint(x: x + dx * arm, y: y))
                $0.line(to: NSPoint(x: x + dx * bend, y: y))
                $0.curve(to: NSPoint(x: x, y: y + dy * bend), controlPoint1: NSPoint(x: x + dx * bend * 0.45, y: y),
                         controlPoint2: NSPoint(x: x, y: y + dy * bend * 0.45))
                $0.line(to: NSPoint(x: x, y: y + dy * arm))
            }
        }
        corner(low, high, 1, -1)
        corner(high, high, -1, -1)
        corner(low, low, 1, 1)

        let reach = size * 0.14, center = high - reach + w * 0.1
        stroke(crosshair) {
            let y = size - center
            $0.move(to: NSPoint(x: center - reach, y: y)); $0.line(to: NSPoint(x: center + reach, y: y))
            $0.move(to: NSPoint(x: center, y: y - reach)); $0.line(to: NSPoint(x: center, y: y + reach))
        }
        stroke(letter) {
            let mid = size * 0.47
            $0.move(to: NSPoint(x: mid - size * 0.18, y: size * 0.72)); $0.line(to: NSPoint(x: mid + size * 0.18, y: size * 0.72))
            $0.move(to: NSPoint(x: mid, y: size * 0.72)); $0.line(to: NSPoint(x: mid, y: size * 0.36))
        }
    }

    /// Template image, so macOS colors it for light and dark menu bars.
    static var menuBarImage: NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSGraphicsContext.current?.cgContext.translateBy(x: 1.5, y: 1.5)
            draw(size: 15, weight: 0.105, frame: .black, letter: .black, crosshair: .black)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "ScreenGrab"
        return image
    }
}
