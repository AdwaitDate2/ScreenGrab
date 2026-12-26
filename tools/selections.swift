import AppKit
// Crops tight selections out of a tools/accuracy.swift page and prints what is read from each:
// selections <app binary> <page.png> <scale>
let a = CommandLine.arguments, scale = Double(a[3])!
let page = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: a[2])))!.cgImage!
let areas: [(String, CGRect)] = [
    ("paragraph", CGRect(x: 56, y: 78, width: 420, height: 84)), ("code", CGRect(x: 796, y: 78, width: 340, height: 124)),
    ("table", CGRect(x: 56, y: 418, width: 230, height: 84)), ("one word", CGRect(x: 58, y: 441, width: 40, height: 18)),
    ("one number", CGRect(x: 138, y: 461, width: 30, height: 18)), ("tiny label", CGRect(x: 798, y: 500, width: 80, height: 16))]
for (name, r) in areas {
    let crop = page.cropping(to: CGRect(x: r.minX * scale, y: r.minY * scale, width: r.width * scale, height: r.height * scale))!
    let path = NSTemporaryDirectory() + "sel-\(getpid()).png"
    try! NSBitmapImageRep(cgImage: crop).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: a[1]); p.arguments = ["--ocr", path, a[3]]; p.standardOutput = pipe
    try! p.run(); let out = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
    print("[\(name)]\n" + String(decoding: out, as: UTF8.self), terminator: "")
}
