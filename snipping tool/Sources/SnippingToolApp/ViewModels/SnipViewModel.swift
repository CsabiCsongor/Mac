import SwiftUI
import AppKit
import Observation
import UniformTypeIdentifiers

/// Main application state for Snipping Tool.
/// Captures are kept strictly in memory and are NEVER written to disk unless the user explicitly clicks Save.
@MainActor
@Observable
final class SnipViewModel {
    // MARK: - Capture Settings
    var captureMode: CaptureMode = .rectangle
    var captureDelay: CaptureDelay = .none
    var autoCopyToClipboard: Bool = true
    var exportFormat: ExportFormat = .png
    var instantCaptureOnLaunch: Bool = UserDefaults.standard.object(forKey: "instantCaptureOnLaunch") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(instantCaptureOnLaunch, forKey: "instantCaptureOnLaunch")
        }
    }

    /// Primary editor window reference so Menu Bar & Dock clicks can hide/restore cleanly without terminating.
    weak var mainWindow: NSWindow?

    // MARK: - Active In-Memory Snip State
    var capturedImage: CGImage?
    var annotations: [SnipAnnotation] = []
    var activeAnnotation: SnipAnnotation?
    var undoStack: [[SnipAnnotation]] = []
    var redoStack: [[SnipAnnotation]] = []

    /// Tracks whether the current snip has been manually saved by the user.
    var savedFileURL: URL?
    var hasUnsavedChanges: Bool = false

    // MARK: - Markup & Canvas Controls
    var activeTool: AnnotationTool = .none
    var selectedColorPreset: MarkupColorPreset = MarkupColorPreset.presets[0]
    var penWidth: CGFloat = 4.0
    var highlighterWidth: CGFloat = 18.0
    var zoomScale: CGFloat = 1.0
    var isFitToWindow: Bool = true

    // MARK: - Crop Mode
    var isCropping: Bool = false
    /// Normalized crop rect (0...1 in top-left image space).
    var cropRect: CGRect = CGRect(x: 0.08, y: 0.08, width: 0.84, height: 0.84)

    // MARK: - UI Feedback & Capture Lifecycle
    var isCapturing: Bool = false
    var countdownRemaining: Int?
    var toastMessage: String?
    var errorMessage: String?
    var showPermissionPrompt: Bool = false

    private let captureService = ScreenCaptureService()
    private let overlayController = CaptureOverlayController()
    private var toastTask: Task<Void, Never>?
    private var captureTask: Task<Void, Never>?

    // MARK: - Computed Properties

    var hasSnip: Bool { capturedImage != nil }

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    var imageDimensionsText: String {
        guard let image = capturedImage else { return "No snip" }
        return "\(image.width) × \(image.height) px"
    }

    var currentStrokeWidth: CGFloat {
        activeTool == .highlighter ? highlighterWidth : penWidth
    }

    // MARK: - Capture Flow

    func startNewSnip(mode: CaptureMode? = nil) {
        if let mode {
            captureMode = mode
        }
        guard !isCapturing else { return }

        captureTask?.cancel()
        captureTask = Task { [weak self] in
            guard let self else { return }
            await self.runCapturePipeline()
        }
    }

    func cancelPendingCountdown() {
        captureTask?.cancel()
        captureTask = nil
        countdownRemaining = nil
        isCapturing = false
    }

    private func runCapturePipeline() async {
        isCapturing = true
        showPermissionPrompt = false

        // Optional Windows-style countdown delay before hiding the window & freezing the screen.
        if captureDelay.rawValue > 0 {
            for seconds in stride(from: captureDelay.rawValue, through: 1, by: -1) {
                if Task.isCancelled {
                    countdownRemaining = nil
                    isCapturing = false
                    return
                }
                countdownRemaining = seconds
                try? await Task.sleep(for: .seconds(1))
            }
            countdownRemaining = nil
        }

        if Task.isCancelled {
            isCapturing = false
            return
        }

        // Hide the Snipping Tool window so it never blocks the capture target.
        let windowToRestore = mainWindow ?? NSApp.windows.first(where: { !($0 is NSPanel) })
        windowToRestore?.orderOut(nil)
        try? await Task.sleep(for: .milliseconds(170))

        // Only call ScreenCaptureKit when macOS already reports permission granted;
        // otherwise skip straight to Apple's in-memory `screencapture -c` so macOS never pops up a blocking Settings dialog.
        if !captureService.hasScreenRecordingPermission {
            let fallbackImage = await captureService.captureViaSystemInteractiveFallback(mode: captureMode)
            if let fallbackImage {
                applyCapturedImage(fallbackImage)
            }
            restoreWindow(windowToRestore)
            isCapturing = false
            return
        }

        do {
            let (frames, windows) = try await captureService.captureAllDisplaysInMemory()

            if captureMode == .fullScreen && frames.count == 1 {
                // Single display full-screen capture completes immediately.
                applyCapturedImage(frames[0].cgImage)
                restoreWindow(windowToRestore)
                isCapturing = false
                return
            }

            overlayController.present(
                frames: frames,
                windows: windows,
                initialMode: captureMode
            ) { [weak self] resultImage in
                guard let self else { return }
                if let resultImage {
                    self.applyCapturedImage(resultImage)
                }
                self.restoreWindow(windowToRestore)
                self.isCapturing = false
            }
        } catch ScreenCaptureError.permissionDenied {
            // macOS TCC can reject a freshly rebuilt ad-hoc binary even when the Settings toggle appears ON.
            // Fall back seamlessly to macOS's built-in interactive `screencapture -c` (in-memory only, zero files saved).
            let fallbackImage = await captureService.captureViaSystemInteractiveFallback(mode: captureMode)
            if let fallbackImage {
                applyCapturedImage(fallbackImage)
            }
            restoreWindow(windowToRestore)
            isCapturing = false
        } catch {
            restoreWindow(windowToRestore)
            isCapturing = false
            errorMessage = error.localizedDescription
        }
    }

    /// Fallback capture using macOS's built-in interactive `screencapture -c` directly to memory (never saves to disk).
    func startSystemFallbackCapture() {
        showPermissionPrompt = false
        guard !isCapturing else { return }
        isCapturing = true

        Task { [weak self] in
            guard let self else { return }
            let windowToRestore = self.mainWindow ?? NSApp.windows.first(where: { !($0 is NSPanel) })
            windowToRestore?.orderOut(nil)
            try? await Task.sleep(for: .milliseconds(150))

            let image = await self.captureService.captureViaSystemInteractiveFallback(mode: self.captureMode)
            if let image {
                self.applyCapturedImage(image)
            }
            self.restoreWindow(windowToRestore)
            self.isCapturing = false
        }
    }

    func showMainWindow() {
        let window = mainWindow ?? NSApp.windows.first(where: { !($0 is NSPanel) })
        restoreWindow(window)
    }

    /// Called when the user closes the window: discards any unsaved in-memory snip and hides the window so the Menu Bar icon stays ready for 1-click capture.
    func handleWindowClosedWithoutSaving() {
        if hasUnsavedChanges {
            capturedImage = nil
            annotations = []
            activeAnnotation = nil
            undoStack = []
            redoStack = []
            savedFileURL = nil
            hasUnsavedChanges = false
            isCropping = false
            activeTool = .none
        }
    }

    /// Called when the user clicks the Dock icon while the app is running.
    func handleDockReopen() {
        let window = mainWindow ?? NSApp.windows.first(where: { !($0 is NSPanel) })
        let isHidden = (window?.isVisible == false)
        if instantCaptureOnLaunch && isHidden && !hasSnip && !isCapturing {
            startNewSnip()
        } else {
            restoreWindow(window)
        }
    }

    func openScreenRecordingSettings() {
        captureService.openScreenRecordingSettings()
    }

    private func restoreWindow(_ window: NSWindow?) {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func applyCapturedImage(_ image: CGImage) {
        capturedImage = image
        annotations = []
        activeAnnotation = nil
        undoStack = []
        redoStack = []
        savedFileURL = nil
        hasUnsavedChanges = true
        isCropping = false
        isFitToWindow = true
        zoomScale = 1.0

        if autoCopyToClipboard {
            copyToClipboard(showToast: false)
            showTransientToast("Snip captured & copied — click Save to keep on disk")
        } else {
            showTransientToast("Snip captured — click Save to keep on disk")
        }
    }

    // MARK: - Manual Save (Only writes to disk when the user clicks Save!)

    func saveSnip(forceSaveAs: Bool = false) {
        guard let baseImage = capturedImage else { return }
        let rendered = SnipRenderer.composite(baseImage: baseImage, annotations: annotations)

        if !forceSaveAs, let existingURL = savedFileURL {
            writeRenderedImage(rendered, to: existingURL, format: formatFromURL(existingURL) ?? exportFormat)
            return
        }

        let panel = NSSavePanel()
        panel.title = "Save Snip"
        panel.nameFieldLabel = "Save As:"
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.nameFieldStringValue = defaultFilename(extension: exportFormat.fileExtension)

        switch exportFormat {
        case .png:
            panel.allowedContentTypes = [.png, .jpeg, .tiff]
        case .jpeg:
            panel.allowedContentTypes = [.jpeg, .png, .tiff]
        case .tiff:
            panel.allowedContentTypes = [.tiff, .png, .jpeg]
        }

        let response = panel.runModal()
        guard response == .OK, let url = panel.url else {
            return
        }

        let resolvedFormat = formatFromURL(url) ?? exportFormat
        writeRenderedImage(rendered, to: url, format: resolvedFormat)
    }

    private func writeRenderedImage(_ image: CGImage, to url: URL, format: ExportFormat) {
        guard let data = SnipRenderer.encode(image: image, format: format) else {
            errorMessage = "Could not encode the image as \(format.rawValue)."
            return
        }
        do {
            try data.write(to: url, options: .atomic)
            savedFileURL = url
            hasUnsavedChanges = false
            showTransientToast("Saved to \(url.lastPathComponent)")
        } catch {
            errorMessage = "Failed to save snip: \(error.localizedDescription)"
        }
    }

    private func formatFromURL(_ url: URL) -> ExportFormat? {
        switch url.pathExtension.lowercased() {
        case "png": return .png
        case "jpg", "jpeg": return .jpeg
        case "tif", "tiff": return .tiff
        default: return nil
        }
    }

    private func defaultFilename(extension ext: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH.mm.ss"
        return "Screenshot \(formatter.string(from: Date())).\(ext)"
    }

    // MARK: - Clipboard & Discard

    func copyToClipboard(showToast: Bool = true) {
        guard let baseImage = capturedImage else { return }
        let rendered = SnipRenderer.composite(baseImage: baseImage, annotations: annotations)
        let nsImage = NSImage(cgImage: rendered, size: NSSize(width: rendered.width, height: rendered.height))

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([nsImage])

        if let pngData = SnipRenderer.encode(image: rendered, format: .png) {
            pasteboard.setData(pngData, forType: .png)
        }

        if showToast {
            showTransientToast("Copied to clipboard")
        }
    }

    func discardSnip() {
        capturedImage = nil
        annotations = []
        activeAnnotation = nil
        undoStack = []
        redoStack = []
        savedFileURL = nil
        hasUnsavedChanges = false
        isCropping = false
        activeTool = .none
        showTransientToast("Snip discarded (not saved)")
    }

    // MARK: - Annotations & Undo/Redo

    func beginAnnotation(at normalizedPoint: CGPoint) {
        guard hasSnip, !isCropping else { return }

        if activeTool == .eraser {
            eraseAnnotation(at: normalizedPoint)
            return
        }

        switch activeTool {
        case .pen:
            activeAnnotation = SnipAnnotation(
                tool: .pen,
                kind: .freehand(points: [normalizedPoint]),
                color: selectedColorPreset.nsColor,
                lineWidth: penWidth,
                opacity: 1.0
            )
        case .highlighter:
            activeAnnotation = SnipAnnotation(
                tool: .highlighter,
                kind: .freehand(points: [normalizedPoint]),
                color: selectedColorPreset.nsColor,
                lineWidth: highlighterWidth,
                opacity: 0.38
            )
        case .arrow:
            activeAnnotation = SnipAnnotation(
                tool: .arrow,
                kind: .arrow(start: normalizedPoint, end: normalizedPoint),
                color: selectedColorPreset.nsColor,
                lineWidth: penWidth,
                opacity: 1.0
            )
        case .rectangle:
            activeAnnotation = SnipAnnotation(
                tool: .rectangle,
                kind: .rectangle(start: normalizedPoint, end: normalizedPoint),
                color: selectedColorPreset.nsColor,
                lineWidth: penWidth,
                opacity: 1.0
            )
        case .none, .eraser:
            break
        }
    }

    func continueAnnotation(to normalizedPoint: CGPoint) {
        guard hasSnip, !isCropping else { return }

        if activeTool == .eraser {
            eraseAnnotation(at: normalizedPoint)
            return
        }

        guard var current = activeAnnotation else { return }
        switch current.kind {
        case .freehand(var points):
            if let last = points.last {
                if hypot(normalizedPoint.x - last.x, normalizedPoint.y - last.y) >= 0.002 {
                    points.append(normalizedPoint)
                    current.kind = .freehand(points: points)
                    activeAnnotation = current
                }
            }
        case .arrow(let start, _):
            current.kind = .arrow(start: start, end: normalizedPoint)
            activeAnnotation = current
        case .rectangle(let start, _):
            current.kind = .rectangle(start: start, end: normalizedPoint)
            activeAnnotation = current
        }
    }

    func endAnnotation() {
        guard let finished = activeAnnotation else { return }
        pushUndoState()
        annotations.append(finished)
        activeAnnotation = nil
        hasUnsavedChanges = true
    }

    private func eraseAnnotation(at normalizedPoint: CGPoint) {
        if let hitIndex = annotations.lastIndex(where: { $0.hitTest(normalizedPoint: normalizedPoint) }) {
            pushUndoState()
            annotations.remove(at: hitIndex)
            hasUnsavedChanges = true
        }
    }

    func undo() {
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(annotations)
        annotations = previous
        hasUnsavedChanges = true
    }

    func redo() {
        guard let next = redoStack.popLast() else { return }
        undoStack.append(annotations)
        annotations = next
        hasUnsavedChanges = true
    }

    func clearAnnotations() {
        guard !annotations.isEmpty else { return }
        pushUndoState()
        annotations = []
        hasUnsavedChanges = true
    }

    private func pushUndoState() {
        undoStack.append(annotations)
        if undoStack.count > 40 {
            undoStack.removeFirst()
        }
        redoStack.removeAll()
    }

    // MARK: - Cropping

    func toggleCropMode() {
        guard hasSnip else { return }
        isCropping.toggle()
        if isCropping {
            activeTool = .none
            cropRect = CGRect(x: 0.08, y: 0.08, width: 0.84, height: 0.84)
        }
    }

    func applyCrop() {
        guard let baseImage = capturedImage else { return }
        let composited = SnipRenderer.composite(baseImage: baseImage, annotations: annotations)
        guard let cropped = SnipRenderer.cropNormalized(image: composited, normalizedRect: cropRect) else {
            return
        }
        capturedImage = cropped
        annotations = []
        undoStack = []
        redoStack = []
        isCropping = false
        hasUnsavedChanges = true
        showTransientToast("Cropped to \(cropped.width) × \(cropped.height) px")
    }

    func cancelCrop() {
        isCropping = false
    }

    // MARK: - Zoom

    func zoomIn() {
        isFitToWindow = false
        zoomScale = min(4.0, (zoomScale * 1.25 * 100).rounded() / 100)
    }

    func zoomOut() {
        isFitToWindow = false
        zoomScale = max(0.25, (zoomScale / 1.25 * 100).rounded() / 100)
    }

    func resetZoomFit() {
        isFitToWindow = true
        zoomScale = 1.0
    }

    // MARK: - Toast

    private func showTransientToast(_ message: String) {
        toastTask?.cancel()
        withAnimation(.snappy) {
            toastMessage = message
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.8))
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeOut(duration: 0.25)) {
                    self?.toastMessage = nil
                }
            }
        }
    }
}
