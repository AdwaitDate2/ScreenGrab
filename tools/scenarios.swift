import AppKit
import CoreImage.CIFilterBuiltins
// Runs the built app's reader over many kinds of selections and checks the exact text:
// swiftc -O tools/scenarios.swift -o /tmp/s && /tmp/s build/ScreenGrab.app/Contents/MacOS/ScreenGrab
struct Case { var name: String; var want: String; var scale = 2.0; var size: NSSize; var draw: () -> Void }
func text(_ s: String, _ font: NSFont = .systemFont(ofSize: 14), _ ink: NSColor = .black, x: Double = 12, top: Double = 10, gap: Double = 1.4) {
    let h = NSGraphicsContext.current!.cgContext.boundingBoxOfClipPath.height
    for (i, line) in s.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
        (line as NSString).draw(at: NSPoint(x: x, y: h - top - font.pointSize * (1.2 + gap * Double(i))), withAttributes: [.font: font, .foregroundColor: ink])
    }
}
func fill(_ c: NSColor) { c.setFill(); NSGraphicsContext.current!.cgContext.boundingBoxOfClipPath.fill() }
func f(_ n: String, _ s: Double) -> NSFont { NSFont(name: n, size: s)! }
let line = "Meet me at 10:45 on Friday, room B12."
let wide = NSSize(width: 420, height: 50)
func simple(_ n: String, _ s: String = line, _ font: NSFont = .systemFont(ofSize: 14), ink: NSColor = .black, bg: NSColor = .white, scale: Double = 2, size: NSSize = wide) -> Case {
    Case(name: n, want: s, scale: scale, size: size) { fill(bg); text(s, font, ink) }
}
func qr(_ s: String) -> CGImage {
    let q = CIFilter.qrCodeGenerator(); q.message = Data(s.utf8)
    let big = q.outputImage!.transformed(by: .init(scaleX: 8, y: 8)); return CIContext().createCGImage(big, from: big.extent)!
}
let left = "The harbour was quiet that\nmorning, and only two boats\nhad gone out before dawn.\nNobody expected the wind\nto turn so quickly."
let right = "By noon the whole town had\ngathered along the sea wall\nto watch the first sails come\nback through the narrow\nchannel, one by one."
let list = "1. Preheat the oven to 220°C\n2. Mix 350 g flour with 7 g salt\n3. Rest the dough for 45 minutes"
let python = "def total(items):\n    result = 0\n    for item in items:\n        result += item.price\n    return result"
let cases: [Case] = [
    simple("9pt text", line, .systemFont(ofSize: 9)), simple("9pt text, standard display", line, .systemFont(ofSize: 9), scale: 1),
    simple("11pt text, standard display", line, .systemFont(ofSize: 11), scale: 1),
    simple("large heading", "Quarterly Results", .boldSystemFont(ofSize: 72), size: NSSize(width: 760, height: 120)),
    simple("huge word", "Hello", .boldSystemFont(ofSize: 300), size: NSSize(width: 900, height: 400)),
    simple("serif", line, f("Times New Roman", 14)), simple("italic", line, f("Georgia-Italic", 14)), simple("condensed", line, f("HelveticaNeue-CondensedBold", 14)),
    simple("handwriting font", line, f("Noteworthy-Light", 16)), simple("all caps", "TERMS AND CONDITIONS APPLY"),
    simple("light grey on white", ink: NSColor(white: 0.72, alpha: 1)), simple("dark grey on black", ink: NSColor(white: 0.35, alpha: 1), bg: .black),
    simple("red on blue", ink: .red, bg: .blue), simple("white on yellow", ink: .white, bg: NSColor(red: 1, green: 0.8, blue: 0, alpha: 1)),
    Case(name: "over a busy gradient", want: line, size: wide) { NSGradient(colors: [.systemPink, .systemTeal, .systemOrange])!.draw(in: NSRect(origin: .zero, size: wide), angle: 20); text(line, .boldSystemFont(ofSize: 14), .white) },
    simple("prices", "$1,299.00  €45.50  £7.99  ₹12,500  15%"), simple("rupees", "Total ₹1,299.00"), simple("rupees, dark", "Balance: ₹84,250", ink: .white, bg: .black),
    simple("rupees, standard display", "Total ₹1,299.00", scale: 1), simple("rupee list", "Rent ₹18,000\nFood ₹6,450\nTravel ₹2,300", size: NSSize(width: 200, height: 80)),
    simple("dollars", "Total $1,299.00"), simple("dollars, dark", "Balance: $84,250", ink: .white, bg: .black), simple("dollars, standard display", "Total $1,299.00", scale: 1),
    simple("rupees 11pt, standard display", "Paid ₹2,450 today", .systemFont(ofSize: 11), scale: 1), simple("dollars 11pt, standard display", "Paid $2,450 today", .systemFont(ofSize: 11), scale: 1),
    simple("shell variables", "echo $1 $HOME", f("Menlo", 12)), simple("yen", "Total ¥12,500"), simple("bullets with numbers", "• 12 eggs\n• 3 lemons", size: NSSize(width: 200, height: 60)), simple("email", "first.last+tag@mail.example.org"), simple("web address", "https://example.com/a/b-c_d?x=1&y=2#top"),
    simple("file path", "/usr/local/bin/python3.12 --version", f("Menlo", 12)), simple("look-alike characters", "O0 Il1 S5 B8 Z2", f("Menlo", 14)),
    simple("hash", "e3b0c44298fc1c149afbf4c8996fb924", f("Menlo", 12)), simple("single character", "7", size: NSSize(width: 34, height: 34)), simple("two letters", "OK", size: NSSize(width: 44, height: 34)),
    simple("numbered list", list, size: NSSize(width: 320, height: 80)), simple("indented Python", python, f("Menlo", 12), size: NSSize(width: 320, height: 110)),
    simple("dark Python", python, f("Menlo", 12), ink: NSColor(white: 0.85, alpha: 1), bg: NSColor(white: 0.12, alpha: 1), size: NSSize(width: 320, height: 110)),
    Case(name: "two columns of prose", want: left + "\n" + right, size: NSSize(width: 480, height: 130)) { fill(.white); text(left); text(right, x: 250) },
    Case(name: "table", want: "Item\tQty\tPrice\nPencil\t12\t$3.40\nStapler\t1\t$14.99\nPaper\t5\t$22.00", size: NSSize(width: 330, height: 100)) {
        fill(.white); for (c, s) in ["Item\nPencil\nStapler\nPaper", "Qty\n12\n1\n5", "Price\n$3.40\n$14.99\n$22.00"].enumerated() { text(s, x: 12 + Double(c) * 110) } },
    Case(name: "text cut off at the edge", want: "This sentence is complete.", size: NSSize(width: 300, height: 42)) { fill(.white); text("This sentence is complete.\nThis one is sliced in half", top: 8, gap: 1.9) },
    simple("French", "Où êtes-vous allé cet été ? Ça coûte 5 €."), simple("German", "Größe prüfen: Über 30 Füße, süß."), simple("Spanish", "¿Dónde está el niño? ¡Mañana!"),
    simple("Russian", "Привет, как дела сегодня?"), simple("Chinese", "今天天气很好，我们去公园吧"), simple("Japanese", "明日の会議は午後三時からです"), simple("Korean", "내일 회의는 오후 세 시입니다"), simple("Arabic", "مرحبا كيف حالك اليوم"),
    simple("Hindi", "नमस्ते आप कैसे हैं"),
    Case(name: "tilted 5 degrees", want: line, size: NSSize(width: 420, height: 100)) { fill(.white); let c = NSGraphicsContext.current!.cgContext; c.rotate(by: 5 * .pi / 180); (line as NSString).draw(at: NSPoint(x: 20, y: 25), withAttributes: [.font: NSFont.systemFont(ofSize: 14)]) },
    Case(name: "blank area", want: "", size: wide) { fill(.white) },
    Case(name: "icon only", want: "", size: NSSize(width: 60, height: 60)) { fill(.white); NSImage(systemSymbolName: "gearshape.fill", accessibilityDescription: nil)!.draw(in: NSRect(x: 10, y: 10, width: 40, height: 40)) },
    Case(name: "one-pixel sliver", want: "", scale: 1, size: NSSize(width: 1, height: 1)) { fill(.white) },
    Case(name: "3-pixel-high strip", want: "", scale: 1, size: NSSize(width: 400, height: 3)) { fill(.white) },
    Case(name: "QR code", want: "https://example.com/menu?table=4", size: NSSize(width: 260, height: 260)) { fill(.white); NSGraphicsContext.current!.cgContext.draw(qr("https://example.com/menu?table=4"), in: NSRect(x: 20, y: 20, width: 220, height: 220)) },
    Case(name: "6K display, text in each corner", want: "Top left note\nTop right note\nBottom left note\nBottom right note", size: NSSize(width: 3008, height: 1692)) {
        fill(.white); text("Top left note"); text("Top right note", x: 2800); text("Bottom left note", top: 1650); text("Bottom right note", x: 2800, top: 1650) },
]
func norm(_ s: String) -> String { s.precomposedStringWithCompatibilityMapping.split(separator: "\n").map { l in
    let t = String(l.reversed().drop { $0 == " " }.reversed()); let indent = t.prefix { $0 == " " }
    return indent + t.dropFirst(indent.count).split(separator: " ").joined(separator: " ") }.joined(separator: "\n") }
let app = CommandLine.arguments[1], dir = NSTemporaryDirectory()
let results = try await withThrowingTaskGroup(of: (Int, String, Int32).self) { group in
    var out: [Int: (String, Int32)] = [:], next = 0
    func start() {
        let i = next, c = cases[i], path = dir + "scenario-\(getpid())-\(i).png"; next += 1
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(c.size.width * c.scale), pixelsHigh: Int(c.size.height * c.scale), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep); let g = NSGraphicsContext.current!.cgContext
        g.scaleBy(x: c.scale, y: c.scale); g.clip(to: CGRect(origin: .zero, size: c.size)); c.draw()
        try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
        let scale = "\(c.scale)"
        group.addTask {
            let p = Process(), pipe = Pipe(); p.executableURL = URL(fileURLWithPath: app); p.arguments = ["--ocr", path, scale]; p.standardOutput = pipe; p.standardError = pipe
            try p.run(); let d = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
            try? FileManager.default.removeItem(atPath: path)
            return (i, String(decoding: d, as: UTF8.self), p.terminationStatus)
        }
    }
    while next < min(4, cases.count) { start() }
    for try await (i, s, code) in group { out[i] = (s, code); if next < cases.count { start() } }
    return out
}
var passed = 0
for (i, c) in cases.enumerated() {
    let (got, code) = results[i]!
    if code == 0, norm(got) == norm(c.want) { passed += 1; print("pass  \(c.name)") }
    else { print("FAIL  \(c.name)\(code == 0 ? "" : " (exit \(code))")\n  want \(norm(c.want).debugDescription)\n  got  \(norm(got).debugDescription)") }
}
print("\(passed) of \(cases.count) exact")
