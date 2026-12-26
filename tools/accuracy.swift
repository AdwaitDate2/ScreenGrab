import AppKit
// Renders fake desktops with known text, OCRs them with the built app and reports
// character accuracy: swift tools/accuracy.swift build/ScreenGrab.app/Contents/MacOS/ScreenGrab
let prose = ["The quarterly review moved to Thursday at 3:30 PM, so please", "update your calendar. Invoice #48213 totals $1,947.60 and is", "due on 14 February 2027. Contact billing@example.com with", "any questions, or call +1 (555) 010-7788 before noon."]
let code = ["func parse(_ input: String) -> [Token] {", "    guard !input.isEmpty else { return [] }", "    let parts = input.split(separator: \",\")", "    return parts.map { Token(raw: $0) }", "}", "npm install --save-dev typescript@5.4.2", "https://example.com/docs/api?id=42&lang=en"]
let small = ["File  Edit  View  Window  Help", "Last saved 2 minutes ago", "Ln 128, Col 14", "UTF-8", "Zoom 100%", "14 files changed, 3 conflicts"]
let table = [["Region", "Orders", "Revenue"], ["North", "1,204", "$88,310"], ["South", "967", "$61,045"], ["West", "2,381", "$140,722"]]

func render(dark: Bool, scale: CGFloat, to path: String) {
    let w = 1512.0, h = 982.0
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w * scale), pixelsHigh: Int(h * scale), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)
    (dark ? NSColor(white: 0.12, alpha: 1) : .white).setFill()
    NSRect(x: 0, y: 0, width: w, height: h).fill()
    let ink = dark ? NSColor(white: 0.85, alpha: 1) : NSColor(white: 0.1, alpha: 1)
    func put(_ s: String, _ x: Double, _ top: Double, _ font: NSFont, _ color: NSColor? = nil) {
        (s as NSString).draw(at: NSPoint(x: x, y: h - top - font.pointSize * 1.3), withAttributes: [.font: font, .foregroundColor: color ?? ink])
    }
    for (i, s) in prose.enumerated() { put(s, 60, 80 + Double(i) * 20, .systemFont(ofSize: 14)) }
    for (i, s) in code.enumerated() { put(s, 800, 80 + Double(i) * 17, .monospacedSystemFont(ofSize: 12, weight: .regular)) }
    for (r, row) in table.enumerated() { for (c, s) in row.enumerated() { put(s, 60 + Double(c) * 80, 420 + Double(r) * 20, .systemFont(ofSize: 13)) } }
    for (i, s) in small.enumerated() { put(s, 800, 420 + Double(i) * 40, .systemFont(ofSize: 10), .gray) }
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}
func distance(_ a: [Character], _ b: [Character]) -> Int {
    var row = Array(0...b.count)
    for i in 0..<a.count { var prev = row[0]; row[0] = i + 1
        for j in 0..<b.count { let t = row[j + 1]; row[j + 1] = min(t + 1, row[j] + 1, prev + (a[i] == b[j] ? 0 : 1)); prev = t } }
    return row[b.count]
}
func norm(_ s: String) -> [Character] { Array(s.split(whereSeparator: \.isWhitespace).joined(separator: " ")) }
let truth = prose + code + small + table.map { $0.joined(separator: " ") }
for (name, dark, scale) in [("light-retina", false, 2.0), ("dark-retina", true, 2.0), ("light-1x", false, 1.0), ("dark-1x", true, 1.0)] {
    let path = NSTemporaryDirectory() + "sg-\(getpid())-\(name).png"
    render(dark: dark, scale: scale, to: path)
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: CommandLine.arguments[1]); p.arguments = ["--ocr", path, "\(scale)"]; p.standardOutput = pipe
    let start = Date(); try! p.run()
    let out = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self); p.waitUntilExit()
    let got = out.split(separator: "\n").map { norm(String($0)) }
    var errors = 0, total = 0; var misses: [String] = []
    for t in truth { let want = norm(t); let best = got.min { distance(want, $0) < distance(want, $1) } ?? []
        let d = min(want.count, distance(want, best)); errors += d; total += want.count
        if d > 0 { misses.append("   want \(String(want))\n    got \(String(best))") } }
    print(String(format: "%@: %.1f%% of characters correct, %.1fs, %d lines (expected %d)", name, 100 * (1 - Double(errors) / Double(total)), Date().timeIntervalSince(start), got.count, truth.count))
    misses.forEach { print($0) }
    if CommandLine.arguments.contains("-v") { print(out) }
}
