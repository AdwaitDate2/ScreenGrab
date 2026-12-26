import AppKit

enum ScreenCapture {
    /// Lets the user pick an area with macOS's own screenshot crosshair (drag an area,
    /// Space for a window, Esc to cancel). Returns nil if they cancel.
    /// `region` ("x,y,width,height") skips the crosshair; it is used for testing.
    static func select(region: String? = nil) async throws -> (image: CGImage, scale: CGFloat)? {
        let file = FileManager.default.temporaryDirectory.appending(path: "ScreenGrab-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: file) }

        let process = Process()
        process.executableURL = URL(filePath: "/usr/sbin/screencapture")
        // -x: no shutter sound, -o: no window shadow
        process.arguments = ["-x", "-o"] + (region.map { ["-R", $0] } ?? ["-i"]) + [file.path]
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
            process.terminationHandler = { _ in done.resume() }
            do { try process.run() } catch {
                process.terminationHandler = nil
                done.resume(throwing: error)
            }
        }
        guard let data = try? Data(contentsOf: file), let bitmap = NSBitmapImageRep(data: data),
              let image = bitmap.cgImage else { return nil }
        return (image, bitmap.size.width > 0 ? CGFloat(bitmap.pixelsWide) / bitmap.size.width : 2)
    }
}
