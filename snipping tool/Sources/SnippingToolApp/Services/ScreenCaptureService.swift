import AppKit
import CoreGraphics
import ScreenCaptureKit

enum ScreenCaptureError: LocalizedError {
    case permissionDenied
    case noDisplaysFound
    case captureFailed(String)

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Screen Recording permission is required to capture your screen. Enable Snipping Tool in System Settings → Privacy & Security → Screen & System Audio Recording, then try again."
        case .noDisplaysFound:
            return "No active displays were found to capture."
        case .captureFailed(let reason):
            return "Screen capture failed: \(reason)"
        }
    }
}

/// Captures displays and windows purely in memory without writing temporary files to disk.
@MainActor
final class ScreenCaptureService {
    /// Checks whether macOS has granted Screen Recording access to this process.
    var hasScreenRecordingPermission: Bool {
        CGPreflightScreenCaptureAccess()
    }

    /// Requests Screen Recording permission (registers the app in System Settings).
    @discardableResult
    func requestScreenRecordingPermission() -> Bool {
        CGRequestScreenCaptureAccess()
    }

    /// Opens macOS Privacy & Security → Screen Recording settings directly.
    func openScreenRecordingSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Captures all currently connected displays in memory along with visible window bounds for Window mode.
    func captureAllDisplaysInMemory() async throws -> (frames: [CapturedDisplayFrame], windows: [CapturableWindowInfo]) {
        let content: SCShareableContent
        do {
            content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        } catch {
            throw ScreenCaptureError.permissionDenied
        }

        guard !content.displays.isEmpty else {
            throw ScreenCaptureError.noDisplaysFound
        }

        let ownPID = ProcessInfo.processInfo.processIdentifier
        let primaryHeight = primaryDisplayHeight()

        // Collect capturable on-screen windows (excluding our own app, menu bar items, and tiny helper windows).
        let windows: [CapturableWindowInfo] = content.windows.compactMap { scWindow in
            guard scWindow.isOnScreen else { return nil }
            if let app = scWindow.owningApplication, app.processID == ownPID {
                return nil
            }
            guard scWindow.windowLayer == 0 else { return nil }
            let quartzFrame = scWindow.frame
            guard quartzFrame.width >= 40, quartzFrame.height >= 40 else { return nil }

            let appKitFrame = CGRect(
                x: quartzFrame.origin.x,
                y: primaryHeight - quartzFrame.origin.y - quartzFrame.height,
                width: quartzFrame.width,
                height: quartzFrame.height
            )
            let owner = scWindow.owningApplication?.applicationName ?? "Window"
            let title = (scWindow.title?.isEmpty == false) ? scWindow.title! : owner
            return CapturableWindowInfo(
                id: scWindow.windowID,
                title: title,
                ownerName: owner,
                screenFrame: appKitFrame
            )
        }

        // Exclude our own app windows from the frozen backdrop capture.
        let excludedApps = content.applications.filter { $0.processID == ownPID }

        var capturedFrames: [CapturedDisplayFrame] = []
        for display in content.displays {
            let matchingScreen = NSScreen.screens.first { screen in
                guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
                    return false
                }
                return CGDirectDisplayID(number.uint32Value) == display.displayID
            }

            let screenFrame: CGRect
            let scaleFactor: CGFloat
            if let matchingScreen {
                screenFrame = matchingScreen.frame
                scaleFactor = matchingScreen.backingScaleFactor
            } else {
                let quartzBounds = CGDisplayBounds(display.displayID)
                screenFrame = CGRect(
                    x: quartzBounds.origin.x,
                    y: primaryHeight - quartzBounds.origin.y - quartzBounds.height,
                    width: quartzBounds.width,
                    height: quartzBounds.height
                )
                scaleFactor = 2.0
            }

            let filter = SCContentFilter(
                display: display,
                excludingApplications: excludedApps,
                exceptingWindows: []
            )
            let config = SCStreamConfiguration()
            config.width = max(1, Int((screenFrame.width * scaleFactor).rounded()))
            config.height = max(1, Int((screenFrame.height * scaleFactor).rounded()))
            config.scalesToFit = false
            config.showsCursor = false

            do {
                let cgImage = try await SCScreenshotManager.captureImage(
                    contentFilter: filter,
                    configuration: config
                )
                capturedFrames.append(
                    CapturedDisplayFrame(
                        displayID: display.displayID,
                        screenFrame: screenFrame,
                        scaleFactor: scaleFactor,
                        cgImage: cgImage
                    )
                )
            } catch {
                throw ScreenCaptureError.captureFailed(error.localizedDescription)
            }
        }

        guard !capturedFrames.isEmpty else {
            throw ScreenCaptureError.noDisplaysFound
        }

        return (capturedFrames, windows)
    }

    /// Fallback capture using macOS's built-in interactive `screencapture -c` (captures directly to memory/clipboard with zero files written to disk).
    func captureViaSystemInteractiveFallback(mode: CaptureMode) async -> CGImage? {
        let pasteboard = NSPasteboard.general
        let previousChangeCount = pasteboard.changeCount

        let arguments: [String]
        switch mode {
        case .rectangle, .freeform:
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

        guard let nsImage = NSImage(pasteboard: pasteboard),
              let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return nil
        }

        return cgImage
    }

    private func primaryDisplayHeight() -> CGFloat {
        if let primary = NSScreen.screens.first(where: { $0.frame.origin == .zero }) {
            return primary.frame.height
        }
        return NSScreen.main?.frame.height ?? CGDisplayBounds(CGMainDisplayID()).height
    }
}
