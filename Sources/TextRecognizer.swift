import AppKit
import Vision

/// A piece of recognized text. `box` is in image pixels, origin at the top left.
struct TextLine {
    var text: String
    var box: CGRect
}

enum TextRecognizer {
    /// Vision shrinks large images, which blurs small UI text, so the screen is
    /// read in overlapping tiles at full resolution.
    private static let overlap: CGFloat = 200

    /// `scale` is the display's pixels per point: 2 on Retina, 1 on standard monitors,
    /// where text has fewer pixels and needs smaller tiles.
    static func recognize(_ image: CGImage, scale: CGFloat) async throws -> String {
        let text = TextLayout.assemble(try await lines(in: image, tileSize: scale >= 2 ? 1600 : 1000))
        return text.isEmpty ? try await qrCode(in: image) : text
    }

    private static func qrCode(in image: CGImage) async throws -> String {
        var request = DetectBarcodesRequest()
        request.symbologies = [.qr]
        return try await request.perform(on: image).compactMap(\.payloadString).joined(separator: "\n")
    }

    /// The first recognition after installing can take many seconds while macOS prepares
    /// its text model. Doing it at launch keeps the first real grab quick.
    static func warmUp() async {
        guard let context = CGContext(data: nil, width: 400, height: 100, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return }
        context.setFillColor(.white)
        context.fill(CGRect(x: 0, y: 0, width: 400, height: 100))
        let text = NSAttributedString(string: "Hello ScreenGrab", attributes: [.font: NSFont.systemFont(ofSize: 36)])
        context.textPosition = CGPoint(x: 20, y: 35)
        CTLineDraw(CTLineCreateWithAttributedString(text), context)
        if let image = context.makeImage() { _ = try? await recognize(image, scale: 2) }
    }

    static func lines(in image: CGImage, tileSize: CGFloat) async throws -> [TextLine] {
        // The whole-image pass keeps long lines intact; tiles recover small text.
        let full = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        var tiles: [CGRect] = []
        for y in starts(full.height, tileSize) {
            for x in starts(full.width, tileSize) {
                tiles.append(CGRect(x: x, y: y, width: min(tileSize, full.width - x),
                                    height: min(tileSize, full.height - y)))
            }
        }
        if tiles.count == 1 { return try await read(image, full) }

        // Vision requests are independent, so run all passes at once.
        let (whole, tiled) = try await withThrowingTaskGroup(of: (Int, [TextLine]).self) { group in
            group.addTask { (-1, try await read(image, full)) }
            for (index, tile) in tiles.enumerated() {
                guard let crop = image.cropping(to: tile) else { continue }
                group.addTask {
                    // Text touching an inner tile edge may be cut in half.
                    (index, try await read(crop, tile).filter { line in
                        !(tile.minX > 0 && line.box.minX < tile.minX + 6
                            || tile.maxX < full.maxX && line.box.maxX > tile.maxX - 6
                            || tile.minY > 0 && line.box.minY < tile.minY + 3
                            || tile.maxY < full.maxY && line.box.maxY > tile.maxY - 3)
                    })
                }
            }
            var passes: [Int: [TextLine]] = [:]
            for try await (index, lines) in group { passes[index] = lines }
            return (passes[-1] ?? [], tiles.indices.flatMap { passes[$0] ?? [] })
        }
        return merge(whole: whole, tiled: tiled)
    }

    /// Tiles are sharper, so they win unless they only caught part of a longer line.
    private static func merge(whole: [TextLine], tiled: [TextLine]) -> [TextLine] {
        var sharp: [TextLine] = []
        for line in tiled.sorted(by: { $0.box.width > $1.box.width })
        where !sharp.contains(where: { covers($0.box, line.box) }) { sharp.append(line) }

        var kept: [TextLine] = []
        for line in whole {
            let pieces = sharp.filter { covers($0.box, line.box) }
            let covered = pieces.reduce(0) { $0 + $1.box.intersection(line.box).width }
            if covered < 0.8 * line.box.width {
                sharp.removeAll { covers($0.box, line.box) }
                kept.append(line)
            }
        }
        return kept + sharp
    }

    private static func starts(_ length: CGFloat, _ tileSize: CGFloat) -> [CGFloat] {
        guard length > tileSize else { return [0] }
        let count = Int(((length - overlap) / (tileSize - overlap)).rounded(.up))
        let step = (length - tileSize) / CGFloat(count - 1)
        return (0..<count).map { (CGFloat($0) * step).rounded() }
    }

    private static func covers(_ a: CGRect, _ b: CGRect) -> Bool {
        let hit = a.intersection(b)
        guard !hit.isNull else { return false }
        return hit.width * hit.height > 0.4 * min(a.width * a.height, b.width * b.height)
    }

    private static func read(_ image: CGImage, _ frame: CGRect) async throws -> [TextLine] {
        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate
        // Off: it "fixes" code, prices and file names, and didn't improve prose in tests.
        request.usesLanguageCorrection = false
        request.automaticallyDetectsLanguage = true
        request.minimumTextHeightFraction = 0
        let lines = try await perform(request, on: image, frame)
        guard lines.contains(where: { $0.text.contains(doubtfulPrice) }) else { return lines }

        // The default model confuses ₹, ¥, · and sometimes $. The Hindi one tells them apart, so take
        // its symbol when it agrees on everything else in the line.
        request.automaticallyDetectsLanguage = false
        request.recognitionLanguages = [Locale.Language(identifier: "hi-IN"), Locale.Language(identifier: "en-US")]
        let second = try await perform(request, on: image, frame)
        return lines.map { line in
            guard line.text.contains(doubtfulPrice),
                  let match = second.first(where: { covers($0.box, line.box) && skeleton($0.text) == skeleton(line.text) })
            else { return line }
            return TextLine(text: match.text, box: line.box)
        }
    }

    private static var doubtfulPrice: Regex<Substring> { /[·•¥₹$]\s?\d/ }

    private static func skeleton(_ text: String) -> String {
        text.filter { !"·•¥₹$".contains($0) && !$0.isWhitespace }
    }

    private static func perform(_ request: RecognizeTextRequest, on image: CGImage, _ frame: CGRect) async throws -> [TextLine] {
        try await request.perform(on: image).compactMap { item in
            guard let best = item.topCandidates(1).first, best.confidence >= 0.3 else { return nil }
            let text = best.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return nil }
            let box = item.boundingBox.toImageCoordinates(frame.size, origin: .upperLeft)
            return TextLine(text: text, box: box.offsetBy(dx: frame.minX, dy: frame.minY))
        }
    }
}
