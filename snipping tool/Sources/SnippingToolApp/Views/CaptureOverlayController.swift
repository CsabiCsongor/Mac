import AppKit
import SwiftUI

/// Manages full-screen Liquid Glass selection overlays across all connected displays.
@MainActor
final class CaptureOverlayController {
    private var panels: [OverlayPanel] = []
    private var selectionViews: [CaptureSelectionNSView] = []
    private var keyMonitor: Any?
    private var currentMode: CaptureMode = .rectangle
    private var completion: ((CGImage?) -> Void)?

    func present(
        frames: [CapturedDisplayFrame],
        windows: [CapturableWindowInfo],
        initialMode: CaptureMode,
        completion: @escaping (CGImage?) -> Void
    ) {
        dismiss()
        self.currentMode = initialMode
        self.completion = completion

        let primaryFrame = frames.first(where: { $0.screenFrame.origin == .zero }) ?? frames.first

        for frame in frames {
            let panel = OverlayPanel(
                contentRect: frame.screenFrame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.level = .screenSaver
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.ignoresMouseEvents = false
            panel.acceptsMouseMovedEvents = true

            let selectionView = CaptureSelectionNSView(
                frame: CGRect(origin: .zero, size: frame.screenFrame.size),
                displayFrame: frame,
                windows: windows,
                mode: initialMode
            )
            selectionView.onComplete = { [weak self] capturedImage in
                self?.finish(with: capturedImage)
            }
            selectionView.onCancel = { [weak self] in
                self?.finish(with: nil)
            }

            // Show the floating Liquid Glass capture toolbar on the primary display (or every display if desired; primary is cleanest).
            if frame.displayID == primaryFrame?.displayID {
                let toolbarView = CaptureFloatingToolbarView(
                    initialMode: initialMode,
                    onSelectMode: { [weak self] newMode in
                        self?.setMode(newMode)
                    },
                    onCancel: { [weak self] in
                        self?.finish(with: nil)
                    }
                )
                let hosting = NSHostingView(rootView: toolbarView)
                hosting.translatesAutoresizingMaskIntoConstraints = false
                selectionView.addSubview(hosting)
                NSLayoutConstraint.activate([
                    hosting.topAnchor.constraint(equalTo: selectionView.topAnchor, constant: 22),
                    hosting.centerXAnchor.constraint(equalTo: selectionView.centerXAnchor)
                ])
                selectionView.toolbarHostingView = hosting
            }

            panel.contentView = selectionView
            panel.orderFrontRegardless()
            panels.append(panel)
            selectionViews.append(selectionView)
        }

        if let firstPanel = panels.first {
            firstPanel.makeKeyAndOrderFront(nil)
            firstPanel.makeFirstResponder(selectionViews.first)
        }

        NSCursor.crosshair.push()

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape
                self?.finish(with: nil)
                return nil
            }
            return event
        }
    }

    private func setMode(_ mode: CaptureMode) {
        currentMode = mode
        for view in selectionViews {
            view.mode = mode
        }
    }

    private func finish(with image: CGImage?) {
        let cb = completion
        completion = nil
        dismiss()
        cb?(image)
    }

    func dismiss() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
        if !panels.isEmpty {
            NSCursor.pop()
        }
        for panel in panels {
            panel.orderOut(nil)
        }
        panels.removeAll()
        selectionViews.removeAll()
    }
}

private final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Interactive AppKit drawing surface for Rectangle, Window, Full Screen, and Freeform snips.
private final class CaptureSelectionNSView: NSView {
    let displayFrame: CapturedDisplayFrame
    let windows: [CapturableWindowInfo]
    var mode: CaptureMode {
        didSet {
            dragStart = nil
            dragCurrent = nil
            freeformPoints = []
            needsDisplay = true
        }
    }
    weak var toolbarHostingView: NSView?

    var onComplete: ((CGImage?) -> Void)?
    var onCancel: (() -> Void)?

    private var dragStart: CGPoint?
    private var dragCurrent: CGPoint?
    private var freeformPoints: [CGPoint] = []
    private var hoveredWindow: CapturableWindowInfo?
    private var isMouseInside = false
    private var trackingArea: NSTrackingArea?

    init(frame: CGRect, displayFrame: CapturedDisplayFrame, windows: [CapturableWindowInfo], mode: CaptureMode) {
        self.displayFrame = displayFrame
        self.windows = windows
        self.mode = mode
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingArea {
            removeTrackingArea(trackingArea)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.activeAlways, .mouseMoved, .mouseEnteredAndExited, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        isMouseInside = true
        updateHover(at: convert(event.locationInWindow, from: nil))
    }

    override func mouseExited(with event: NSEvent) {
        isMouseInside = false
        hoveredWindow = nil
        needsDisplay = true
    }

    override func mouseMoved(with event: NSEvent) {
        isMouseInside = true
        updateHover(at: convert(event.locationInWindow, from: nil))
    }

    private func updateHover(at localPoint: CGPoint) {
        guard mode == .window else {
            if mode == .fullScreen {
                needsDisplay = true
            }
            return
        }

        let screenPoint = CGPoint(
            x: displayFrame.screenFrame.origin.x + localPoint.x,
            y: displayFrame.screenFrame.origin.y + localPoint.y
        )
        hoveredWindow = windows.first { $0.screenFrame.contains(screenPoint) }
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        let localPoint = convert(event.locationInWindow, from: nil)

        // Ignore clicks inside the floating Liquid Glass toolbar.
        if let toolbar = toolbarHostingView, toolbar.frame.contains(localPoint) {
            return
        }

        switch mode {
        case .rectangle:
            dragStart = localPoint
            dragCurrent = localPoint
            needsDisplay = true

        case .freeform:
            freeformPoints = [localPoint]
            needsDisplay = true

        case .window:
            updateHover(at: localPoint)
            if let target = hoveredWindow {
                let localRect = CGRect(
                    x: target.screenFrame.origin.x - displayFrame.screenFrame.origin.x,
                    y: target.screenFrame.origin.y - displayFrame.screenFrame.origin.y,
                    width: target.screenFrame.width,
                    height: target.screenFrame.height
                )
                let cropped = SnipRenderer.crop(displayFrame: displayFrame, localAppKitRect: localRect)
                onComplete?(cropped)
            } else {
                onComplete?(displayFrame.cgImage)
            }

        case .fullScreen:
            onComplete?(displayFrame.cgImage)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let localPoint = convert(event.locationInWindow, from: nil)
        switch mode {
        case .rectangle:
            dragCurrent = localPoint
            needsDisplay = true
        case .freeform:
            if let last = freeformPoints.last {
                if hypot(localPoint.x - last.x, localPoint.y - last.y) >= 3.0 {
                    freeformPoints.append(localPoint)
                    needsDisplay = true
                }
            } else {
                freeformPoints = [localPoint]
                needsDisplay = true
            }
        case .window, .fullScreen:
            break
        }
    }

    override func mouseUp(with event: NSEvent) {
        let localPoint = convert(event.locationInWindow, from: nil)
        switch mode {
        case .rectangle:
            guard let start = dragStart else { return }
            let rect = normalizedRect(from: start, to: localPoint)
            dragStart = nil
            dragCurrent = nil
            if rect.width >= 4 && rect.height >= 4 {
                let cropped = SnipRenderer.crop(displayFrame: displayFrame, localAppKitRect: rect)
                onComplete?(cropped)
            } else {
                needsDisplay = true
            }

        case .freeform:
            if freeformPoints.count >= 4 {
                let clipped = SnipRenderer.clipFreeform(displayFrame: displayFrame, localAppKitPoints: freeformPoints)
                freeformPoints = []
                onComplete?(clipped)
            } else {
                freeformPoints = []
                needsDisplay = true
            }

        case .window, .fullScreen:
            break
        }
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape
            onCancel?()
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        // 1. Draw the frozen display frame.
        ctx.draw(displayFrame.cgImage, in: bounds)

        // 2. Draw translucent dark scrim across the display.
        ctx.setFillColor(NSColor.black.withAlphaComponent(0.38).cgColor)
        ctx.fill(bounds)

        // 3. Draw mode-specific bright cutout & glass border.
        switch mode {
        case .rectangle:
            if let start = dragStart, let current = dragCurrent {
                let selRect = normalizedRect(from: start, to: current)
                if selRect.width >= 2 && selRect.height >= 2 {
                    drawBrightCutout(ctx: ctx, rect: selRect)
                    drawSelectionBorder(ctx: ctx, rect: selRect, cornerRadius: 2)
                    let pixelW = Int((selRect.width * displayFrame.scaleFactor).rounded())
                    let pixelH = Int((selRect.height * displayFrame.scaleFactor).rounded())
                    drawBadge(
                        text: "\(pixelW) × \(pixelH)",
                        near: CGPoint(x: selRect.midX, y: selRect.minY - 28)
                    )
                }
            }

        case .window:
            if let hovered = hoveredWindow {
                let localRect = CGRect(
                    x: hovered.screenFrame.origin.x - displayFrame.screenFrame.origin.x,
                    y: hovered.screenFrame.origin.y - displayFrame.screenFrame.origin.y,
                    width: hovered.screenFrame.width,
                    height: hovered.screenFrame.height
                ).intersection(bounds)

                if localRect.width >= 4 && localRect.height >= 4 {
                    drawBrightCutout(ctx: ctx, rect: localRect)
                    drawSelectionBorder(ctx: ctx, rect: localRect, cornerRadius: 10)
                    let pixelW = Int((localRect.width * displayFrame.scaleFactor).rounded())
                    let pixelH = Int((localRect.height * displayFrame.scaleFactor).rounded())
                    drawBadge(
                        text: "\(hovered.ownerName)  •  \(pixelW) × \(pixelH)",
                        near: CGPoint(x: localRect.midX, y: localRect.maxY - 34)
                    )
                }
            }

        case .fullScreen:
            if isMouseInside {
                let insetRect = bounds.insetBy(dx: 4, dy: 4)
                drawBrightCutout(ctx: ctx, rect: bounds)
                drawSelectionBorder(ctx: ctx, rect: insetRect, cornerRadius: 8)
                drawBadge(
                    text: "Click to capture Full Screen (\(displayFrame.cgImage.width) × \(displayFrame.cgImage.height))",
                    near: CGPoint(x: bounds.midX, y: bounds.midY)
                )
            }

        case .freeform:
            if freeformPoints.count >= 2 {
                ctx.saveGState()
                ctx.beginPath()
                for (index, pt) in freeformPoints.enumerated() {
                    if index == 0 {
                        ctx.move(to: pt)
                    } else {
                        ctx.addLine(to: pt)
                    }
                }
                ctx.closePath()
                ctx.clip()
                ctx.draw(displayFrame.cgImage, in: bounds)
                ctx.restoreGState()

                ctx.saveGState()
                ctx.beginPath()
                for (index, pt) in freeformPoints.enumerated() {
                    if index == 0 {
                        ctx.move(to: pt)
                    } else {
                        ctx.addLine(to: pt)
                    }
                }
                ctx.setStrokeColor(NSColor.controlAccentColor.cgColor)
                ctx.setLineWidth(2.5)
                ctx.setLineCap(.round)
                ctx.setLineJoin(.round)
                ctx.strokePath()
                ctx.restoreGState()
            }
        }
    }

    private func drawBrightCutout(ctx: CGContext, rect: CGRect) {
        ctx.saveGState()
        ctx.clip(to: rect)
        ctx.draw(displayFrame.cgImage, in: bounds)
        ctx.restoreGState()
    }

    private func drawSelectionBorder(ctx: CGContext, rect: CGRect, cornerRadius: CGFloat) {
        let path = CGPath(
            roundedRect: rect,
            cornerWidth: cornerRadius,
            cornerHeight: cornerRadius,
            transform: nil
        )
        ctx.saveGState()
        ctx.addPath(path)
        ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.92).cgColor)
        ctx.setLineWidth(2.0)
        ctx.strokePath()

        ctx.addPath(path)
        ctx.setStrokeColor(NSColor.controlAccentColor.withAlphaComponent(0.9).cgColor)
        ctx.setLineWidth(1.0)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func drawBadge(text: String, near point: CGPoint) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold),
            .foregroundColor: NSColor.white
        ]
        let attrString = NSAttributedString(string: text, attributes: attrs)
        let textSize = attrString.size()
        let padX: CGFloat = 12
        let padY: CGFloat = 5
        let pillW = textSize.width + padX * 2
        let pillH = textSize.height + padY * 2

        let clampedX = min(max(point.x - pillW / 2, 16), bounds.width - pillW - 16)
        let clampedY = min(max(point.y - pillH / 2, 16), bounds.height - pillH - 80)
        let pillRect = CGRect(x: clampedX, y: clampedY, width: pillW, height: pillH)

        let path = NSBezierPath(roundedRect: pillRect, xRadius: pillH / 2, yRadius: pillH / 2)
        NSColor.black.withAlphaComponent(0.72).setFill()
        path.fill()
        NSColor.white.withAlphaComponent(0.28).setStroke()
        path.lineWidth = 0.8
        path.stroke()

        attrString.draw(at: CGPoint(x: pillRect.minX + padX, y: pillRect.minY + padY))
    }

    private func normalizedRect(from a: CGPoint, to b: CGPoint) -> CGRect {
        CGRect(
            x: min(a.x, b.x),
            y: min(a.y, b.y),
            width: abs(b.x - a.x),
            height: abs(b.y - a.y)
        )
    }
}

/// Top-center floating Liquid Glass capture bar displayed over the frozen screen during selection.
private struct CaptureFloatingToolbarView: View {
    @ViewState private var selectedMode: CaptureMode
    let onSelectMode: (CaptureMode) -> Void
    let onCancel: () -> Void

    init(initialMode: CaptureMode, onSelectMode: @escaping (CaptureMode) -> Void, onCancel: @escaping () -> Void) {
        self._selectedMode = ViewState(initialValue: initialMode)
        self.onSelectMode = onSelectMode
        self.onCancel = onCancel
    }

    var body: some View {
        HStack(spacing: 6) {
            ForEach(CaptureMode.allCases) { mode in
                Button {
                    selectedMode = mode
                    onSelectMode(mode)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: mode.systemImage)
                            .font(.system(size: 13, weight: .semibold))
                        Text(mode.shortLabel)
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(selectedMode == mode ? Color.white : Color.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background {
                        if selectedMode == mode {
                            Capsule()
                                .fill(Color.accentColor)
                        }
                    }
                }
                .buttonStyle(.plain)
            }

            Divider()
                .frame(height: 18)
                .padding(.horizontal, 2)

            Button {
                onCancel()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Esc")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
            }
            .buttonStyle(.plain)
            .help("Cancel Snip (Esc)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .liquidGlass(in: Capsule(), interactive: true)
        .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
    }
}
