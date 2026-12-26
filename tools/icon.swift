import SwiftUI
// Draws the app icon: swiftc -parse-as-library tools/icon.swift Sources/Mark.swift -o icon && ./icon out.png
@main enum Icon {
    static func main() throws {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.current = context
        let cg = context.cgContext
        let tile = RoundedRectangle(cornerRadius: 185, style: .continuous).path(in: CGRect(x: 100, y: 100, width: 824, height: 824)).cgPath

        // No shadow: macOS adds its own.
        cg.addPath(tile)
        cg.clip()
        NSGradient(starting: NSColor(red: 1.0, green: 0.45, blue: 0.24, alpha: 1), ending: NSColor(red: 0.90, green: 0.20, blue: 0.16, alpha: 1))!
            .draw(in: NSRect(x: 100, y: 100, width: 824, height: 824), angle: -90)
        cg.translateBy(x: 272, y: 272)
        let ink = NSColor(red: 0.20, green: 0.04, blue: 0.05, alpha: 1)
        Mark.draw(size: 480, weight: 0.115, frame: .white, letter: .white, crosshair: ink)
        try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    }
}
