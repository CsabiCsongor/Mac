import AppKit
import CoreGraphics

/// Captures screenshots purely in memory using macOS's built-in `/usr/sbin/screencapture -c`.
/// Never writes temporary files to disk and never triggers macOS Screen Recording TCC prompts.
@MainActor
final class ScreenCaptureService {
    func captureInMemory(mode: CaptureMode) async -> CGImage? {
        let pasteboard = NSPasteboard.general
        let previousChangeCount = pasteboard.changeCount

        let arguments: [String]
        switch mode {
        case .rectangle:
            arguments = ["-i", "-c", "-x"]
        case .window:
            arguments = ["-i", "-W", "-c", "-x"]
        case .fullScreen:
            arguments = ["-c", "-x"]
        }

        let succeeded: Bool = await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = arguments
            process.terminationHandler = { proc in
                continuation.resume(returning: proc.terminationStatus == 0)
            }
            do {
                try process.run()
            } catch {
                continuation.resume(returning: false)
            }
        }

        guard succeeded, pasteboard.changeCount != previousChangeCount else {
            return nil
        }

        // Prefer raw PNG/TIFF bytes from the pasteboard for full Retina pixel fidelity.
        if let pngData = pasteboard.data(forType: .png),
           let source = CGImageSourceCreateWithData(pngData as CFData, nil),
           let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) {
            return cgImage
        }

        if let tiffData = pasteboard.data(forType: .tiff),
           let source = CGImageSourceCreateWithData(tiffData as CFData, nil),
           let cgImage = CGImageSourceCreateImageAtIndex(source, 0, nil) {
            return cgImage
        }

        if let nsImage = NSImage(pasteboard: pasteboard),
           let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            return cgImage
        }

        return nil
    }
}
