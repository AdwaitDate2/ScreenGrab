import AppKit
import Carbon.HIToolbox
import OSLog
import ServiceManagement

let log = Logger(subsystem: "local.screengrab.app", category: "grab")
let ignoreLineBreaksKey = "IgnoreLineBreaks"

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private var hotKey: HotKey?
    private let loginItem = NSMenuItem(title: "Open at Login", action: #selector(toggleLogin), keyEquivalent: "")
    private let lineBreaksItem = NSMenuItem(title: "Ignore Line Breaks", action: #selector(toggleLineBreaks), keyEquivalent: "")
    private let toast = Toast()
    private var busy = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "text.viewfinder", accessibilityDescription: "ScreenGrab")

        let menu = NSMenu()
        menu.delegate = self
        let grabItem = NSMenuItem(title: "Grab Text", action: #selector(grabFromMenu), keyEquivalent: "2")
        grabItem.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(grabItem)
        menu.addItem(.separator())
        menu.addItem(lineBreaksItem)
        menu.addItem(loginItem)
        menu.addItem(NSMenuItem(title: "Quit ScreenGrab", action: #selector(NSApplication.terminate), keyEquivalent: "q"))
        statusItem.menu = menu

        hotKey = HotKey(keyCode: kVK_ANSI_2, modifiers: cmdKey | shiftKey) { [weak self] in
            log.notice("Hotkey pressed")
            self?.grab()
        }
        if hotKey == nil {
            alert("⌘⇧2 is not available", "Another app is using this shortcut. Quit that app and reopen ScreenGrab, or grab text from the menu bar icon.")
        }
        log.notice("Launched. Screen access: \(CGPreflightScreenCaptureAccess()), hotkey: \(self.hotKey != nil)")
        Task.detached(priority: .utility) { await TextRecognizer.warmUp() }
        if !CGPreflightScreenCaptureAccess() { CGRequestScreenCaptureAccess() }

        // `--region x,y,w,h` grabs a fixed area at launch, to test the whole path.
        if let flag = CommandLine.arguments.firstIndex(of: "--region"), flag + 1 < CommandLine.arguments.count {
            grab(region: CommandLine.arguments[flag + 1])
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        lineBreaksItem.state = UserDefaults.standard.bool(forKey: ignoreLineBreaksKey) ? .on : .off
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc private func grabFromMenu() {
        // Let the menu finish closing so it isn't on screen.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.grab() }
    }

    private func grab(region: String? = nil) {
        guard !busy else { return }
        guard CGPreflightScreenCaptureAccess() else {
            log.error("No screen access")
            return explainPermission()
        }
        busy = true
        Task {
            var progress: Task<Void, Error>?
            defer { busy = false; progress?.cancel() }
            do {
                guard let (image, scale) = try await ScreenCapture.select(region: region) else {
                    return log.notice("Selection cancelled")
                }
                progress = Task {
                    try await Task.sleep(for: .seconds(1.5))
                    toast.show("Reading text…", symbol: "ellipsis.circle")
                }
                var text = try await TextRecognizer.recognize(image, scale: scale)
                progress?.cancel()
                guard !text.isEmpty else {
                    log.notice("No text found in \(image.width)x\(image.height)")
                    return toast.show("No text found", symbol: "text.magnifyingglass")
                }
                if UserDefaults.standard.bool(forKey: ignoreLineBreaksKey) {
                    text = text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
                }
                NSPasteboard.general.clearContents()
                guard NSPasteboard.general.setString(text, forType: .string) else {
                    log.error("Clipboard write failed")
                    return toast.show("Couldn’t copy the text", symbol: "exclamationmark.triangle")
                }
                log.notice("Copied \(text.count) characters")
                toast.show("Text copied", detail: text.split(separator: "\n").first.map { $0.trimmingCharacters(in: .whitespaces) },
                           symbol: "checkmark.circle.fill")
            } catch {
                log.error("Failed: \(error.localizedDescription)")
                toast.show("Couldn’t read the text", detail: error.localizedDescription, symbol: "exclamationmark.triangle")
            }
        }
    }

    private func explainPermission() {
        if alert("Allow ScreenGrab to see your screen",
                 "Turn on ScreenGrab in System Settings → Privacy & Security → Screen & System Audio Recording, then reopen it. Everything is read on this Mac; nothing is saved or sent.",
                 confirm: "Open Settings") {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
        }
    }

    @objc private func toggleLineBreaks() {
        UserDefaults.standard.set(!UserDefaults.standard.bool(forKey: ignoreLineBreaksKey), forKey: ignoreLineBreaksKey)
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            else { try SMAppService.mainApp.register() }
        } catch {
            alert("Couldn’t change Open at Login", error.localizedDescription)
        }
    }

    @discardableResult
    private func alert(_ title: String, _ message: String, confirm: String? = nil) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: confirm ?? "OK")
        if confirm != nil { alert.addButton(withTitle: "Not Now") }
        NSApp.activate()
        return alert.runModal() == .alertFirstButtonReturn && confirm != nil
    }
}

// `ScreenGrab --ocr image.png [scale]` prints an image's text; used to check accuracy.
if CommandLine.arguments.count >= 3, CommandLine.arguments[1] == "--ocr" {
    guard let image = NSImage(contentsOfFile: CommandLine.arguments[2])?
        .cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        FileHandle.standardError.write(Data("Can't open image\n".utf8))
        exit(1)
    }
    print(try await TextRecognizer.recognize(image, scale: CommandLine.arguments.count > 3 ? Double(CommandLine.arguments[3]) ?? 2 : 2))
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
