import SwiftUI
import AppKit

/// Main workspace area displaying either the Windows Snipping Tool empty welcome card or the interactive snip editor canvas.
struct SnipCanvasView: View {
    @Bindable var viewModel: SnipViewModel

    var body: some View {
        ZStack {
            // Subtle rounded glass container for the canvas stage
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.primary.opacity(0.035))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
                )

            if let cgImage = viewModel.capturedImage {
                SnipEditorStage(viewModel: viewModel, cgImage: cgImage)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                EmptySnipWelcomeView(viewModel: viewModel)
            }

            // Floating Crop confirmation bar when in Crop Mode
            if viewModel.isCropping {
                VStack {
                    Spacer()
                    HStack(spacing: 10) {
                        Text("Drag handles to crop")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)

                        Button("Cancel") {
                            viewModel.cancelCrop()
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.primary.opacity(0.08)))

                        Button("Apply Crop") {
                            viewModel.applyCrop()
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Color.accentColor))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .liquidGlass(in: Capsule(), interactive: true)
                    .padding(.bottom, 16)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            // Countdown Delay HUD
            if let seconds = viewModel.countdownRemaining {
                VStack(spacing: 8) {
                    Text("\(seconds)")
                        .font(.system(size: 56, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("Capturing \(viewModel.captureMode.shortLabel) snip…")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                    Button("Cancel") {
                        viewModel.cancelPendingCountdown()
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Color.primary.opacity(0.10)))
                    .padding(.top, 4)
                }
                .padding(.horizontal, 32)
                .padding(.vertical, 24)
                .liquidGlass(in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .transition(.scale(scale: 0.92).combined(with: .opacity))
            }

            // Screen Recording Permission Guidance Card
            if viewModel.showPermissionPrompt {
                PermissionPromptOverlay(viewModel: viewModel)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }

            // Transient Liquid Glass Toast Notification
            if let toast = viewModel.toastMessage {
                VStack {
                    HStack(spacing: 7) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.accentColor)
                        Text(toast)
                            .font(.system(size: 12, weight: .medium))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .liquidGlass(in: Capsule())
                    .padding(.top, 14)
                    Spacer()
                }
                .allowsHitTesting(false)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }
}

private struct EmptySnipWelcomeView: View {
    @Bindable var viewModel: SnipViewModel

    var body: some View {
        VStack(spacing: 22) {
            VStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.accentColor.opacity(0.26), Color.cyan.opacity(0.16)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 68, height: 68)
                        .liquidGlass(in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                    Image(systemName: "scissors")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }

                Text("Snipping Tool")
                    .font(.system(size: 24, weight: .semibold, design: .rounded))

                Text("Press New (⌘N) to capture your screen. Snips stay in memory and are only saved to disk when you click Save.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }

            // Quick-launch capture mode cards
            HStack(spacing: 10) {
                ForEach(CaptureMode.allCases) { mode in
                    Button {
                        viewModel.startNewSnip(mode: mode)
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: mode.systemImage)
                                .font(.system(size: 20, weight: .medium))
                                .foregroundStyle(viewModel.captureMode == mode ? Color.accentColor : .primary)
                            Text(mode.shortLabel)
                                .font(.system(size: 12, weight: .semibold))
                            Text(mode.description)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                        }
                        .frame(width: 126, height: 92)
                        .padding(.horizontal, 8)
                        .liquidGlass(
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous),
                            interactive: true,
                            tint: viewModel.captureMode == mode ? Color.accentColor : nil
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 16) {
                ShortcutHintPill(keys: "⌘N", label: "New Snip")
                ShortcutHintPill(keys: "⌘C", label: "Copy")
                ShortcutHintPill(keys: "⌘S", label: "Save")
            }
            .padding(.top, 4)
        }
        .padding(32)
    }
}

private struct ShortcutHintPill: View {
    let keys: String
    let label: String

    var body: some View {
        HStack(spacing: 6) {
            Text(keys)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color.primary.opacity(0.09))
                )
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }
}

private struct PermissionPromptOverlay: View {
    @Bindable var viewModel: SnipViewModel

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock.shield")
                .font(.system(size: 32, weight: .medium))
                .foregroundStyle(Color.accentColor)

            Text("Screen Recording Permission Needed")
                .font(.system(size: 16, weight: .semibold))

            Text("Allow Snipping Tool in System Settings → Privacy & Security → Screen & System Audio Recording for the full Liquid Glass capture overlay, or use macOS System Capture immediately (still never saves to disk).")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            HStack(spacing: 10) {
                Button("Open System Settings") {
                    viewModel.openScreenRecordingSettings()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.accentColor))

                Button("Use macOS System Capture") {
                    viewModel.startSystemFallbackCapture()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.primary.opacity(0.10)))

                Button("Dismiss") {
                    viewModel.showPermissionPrompt = false
                }
                .buttonStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
            }
            .padding(.top, 4)
        }
        .padding(24)
        .liquidGlass(in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.22), radius: 24, y: 10)
    }
}

/// Renders the captured snip with zoom, live vector annotations, and interactive crop handles.
private struct SnipEditorStage: View {
    @Bindable var viewModel: SnipViewModel
    let cgImage: CGImage

    var body: some View {
        GeometryReader { geo in
            let imageAspect = CGFloat(cgImage.width) / max(1, CGFloat(cgImage.height))
            let padding: CGFloat = 28
            let availableW = max(120, geo.size.width - padding * 2)
            let availableH = max(120, geo.size.height - padding * 2)

            let fitSize: CGSize = {
                if availableW / availableH > imageAspect {
                    let h = min(availableH, CGFloat(cgImage.height))
                    return CGSize(width: h * imageAspect, height: h)
                } else {
                    let w = min(availableW, CGFloat(cgImage.width))
                    return CGSize(width: w, height: w / imageAspect)
                }
            }()

            let displaySize: CGSize = viewModel.isFitToWindow
                ? fitSize
                : CGSize(
                    width: CGFloat(cgImage.width) * 0.5 * viewModel.zoomScale,
                    height: CGFloat(cgImage.height) * 0.5 * viewModel.zoomScale
                )

            ScrollView([.horizontal, .vertical], showsIndicators: !viewModel.isFitToWindow) {
                ZStack {
                    // Checkerboard background for transparent/freeform snips
                    CheckerboardPattern()
                        .frame(width: displaySize.width, height: displaySize.height)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                    Image(decorative: cgImage, scale: 1.0)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: displaySize.width, height: displaySize.height)

                    // Vector annotations canvas
                    Canvas { context, size in
                        let allAnnotations = viewModel.annotations + (viewModel.activeAnnotation.map { [$0] } ?? [])
                        let dimensionScale = max(size.width, size.height) / 1000.0

                        for annotation in allAnnotations {
                            let color = Color(nsColor: annotation.color).opacity(annotation.opacity)
                            let width = max(1.5, annotation.lineWidth * dimensionScale)
                            let style = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)

                            switch annotation.kind {
                            case .freehand(let points):
                                guard !points.isEmpty else { continue }
                                if points.count == 1 {
                                    let pt = CGPoint(x: points[0].x * size.width, y: points[0].y * size.height)
                                    let dot = Path(ellipseIn: CGRect(x: pt.x - width / 2, y: pt.y - width / 2, width: width, height: width))
                                    context.fill(dot, with: .color(color))
                                } else {
                                    var path = Path()
                                    for (idx, pt) in points.enumerated() {
                                        let mapped = CGPoint(x: pt.x * size.width, y: pt.y * size.height)
                                        if idx == 0 {
                                            path.move(to: mapped)
                                        } else {
                                            path.addLine(to: mapped)
                                        }
                                    }
                                    context.stroke(path, with: .color(color), style: style)
                                }

                            case .arrow(let start, let end):
                                let p1 = CGPoint(x: start.x * size.width, y: start.y * size.height)
                                let p2 = CGPoint(x: end.x * size.width, y: end.y * size.height)
                                var path = Path()
                                path.move(to: p1)
                                path.addLine(to: p2)

                                let angle = atan2(p2.y - p1.y, p2.x - p1.x)
                                let headLen = max(12.0, width * 3.6)
                                let spread: CGFloat = .pi / 6.5
                                let leftWing = CGPoint(
                                    x: p2.x - headLen * cos(angle - spread),
                                    y: p2.y - headLen * sin(angle - spread)
                                )
                                let rightWing = CGPoint(
                                    x: p2.x - headLen * cos(angle + spread),
                                    y: p2.y - headLen * sin(angle + spread)
                                )
                                path.move(to: leftWing)
                                path.addLine(to: p2)
                                path.addLine(to: rightWing)
                                context.stroke(path, with: .color(color), style: style)

                            case .rectangle(let start, let end):
                                let p1 = CGPoint(x: start.x * size.width, y: start.y * size.height)
                                let p2 = CGPoint(x: end.x * size.width, y: end.y * size.height)
                                let rect = CGRect(
                                    x: min(p1.x, p2.x),
                                    y: min(p1.y, p2.y),
                                    width: abs(p2.x - p1.x),
                                    height: abs(p2.y - p1.y)
                                )
                                context.stroke(Path(rect), with: .color(color), style: style)
                            }
                        }
                    }
                    .frame(width: displaySize.width, height: displaySize.height)
                    .allowsHitTesting(false)

                    // Interactive Drawing Gesture Layer
                    if !viewModel.isCropping && viewModel.activeTool != .none {
                        Color.clear
                            .frame(width: displaySize.width, height: displaySize.height)
                            .contentShape(Rectangle())
                            .gesture(
                                DragGesture(minimumDistance: 0)
                                    .onChanged { value in
                                        let norm = CGPoint(
                                            x: min(max(value.location.x / displaySize.width, 0), 1),
                                            y: min(max(value.location.y / displaySize.height, 0), 1)
                                        )
                                        if viewModel.activeAnnotation == nil && viewModel.activeTool != .eraser {
                                            viewModel.beginAnnotation(at: norm)
                                        } else {
                                            viewModel.continueAnnotation(to: norm)
                                        }
                                    }
                                    .onEnded { _ in
                                        viewModel.endAnnotation()
                                    }
                            )
                    }

                    // Interactive Crop Overlay
                    if viewModel.isCropping {
                        CropOverlayView(cropRect: $viewModel.cropRect, canvasSize: displaySize)
                            .frame(width: displaySize.width, height: displaySize.height)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .shadow(color: .black.opacity(0.22), radius: 18, y: 8)
                .frame(
                    minWidth: max(geo.size.width, displaySize.width + padding * 2),
                    minHeight: max(geo.size.height, displaySize.height + padding * 2)
                )
            }
        }
    }
}

private struct CropOverlayView: View {
    @Binding var cropRect: CGRect
    let canvasSize: CGSize

    @ViewState private var dragStartRect: CGRect?

    var body: some View {
        let pixelRect = CGRect(
            x: cropRect.minX * canvasSize.width,
            y: cropRect.minY * canvasSize.height,
            width: cropRect.width * canvasSize.width,
            height: cropRect.height * canvasSize.height
        )

        ZStack(alignment: .topLeading) {
            // Dimmed exterior using even-odd fill
            Path { path in
                path.addRect(CGRect(origin: .zero, size: canvasSize))
                path.addRect(pixelRect)
            }
            .fill(Color.black.opacity(0.48), style: FillStyle(eoFill: true))
            .allowsHitTesting(false)

            // Crop frame border + draggable body
            Rectangle()
                .strokeBorder(Color.white, lineWidth: 2)
                .background(Color.white.opacity(0.001))
                .frame(width: max(20, pixelRect.width), height: max(20, pixelRect.height))
                .offset(x: pixelRect.minX, y: pixelRect.minY)
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            if dragStartRect == nil { dragStartRect = cropRect }
                            guard let start = dragStartRect else { return }
                            let dx = value.translation.width / canvasSize.width
                            let dy = value.translation.height / canvasSize.height
                            let newX = min(max(0, start.origin.x + dx), 1 - start.width)
                            let newY = min(max(0, start.origin.y + dy), 1 - start.height)
                            cropRect = CGRect(x: newX, y: newY, width: start.width, height: start.height)
                        }
                        .onEnded { _ in dragStartRect = nil }
                )

            // 4 Corner Resize Handles
            cropHandle(at: CGPoint(x: pixelRect.minX, y: pixelRect.minY)) { dx, dy, start in
                let newMinX = min(max(0, start.minX + dx), start.maxX - 0.05)
                let newMinY = min(max(0, start.minY + dy), start.maxY - 0.05)
                cropRect = CGRect(x: newMinX, y: newMinY, width: start.maxX - newMinX, height: start.maxY - newMinY)
            }
            cropHandle(at: CGPoint(x: pixelRect.maxX, y: pixelRect.minY)) { dx, dy, start in
                let newMaxX = max(min(1, start.maxX + dx), start.minX + 0.05)
                let newMinY = min(max(0, start.minY + dy), start.maxY - 0.05)
                cropRect = CGRect(x: start.minX, y: newMinY, width: newMaxX - start.minX, height: start.maxY - newMinY)
            }
            cropHandle(at: CGPoint(x: pixelRect.minX, y: pixelRect.maxY)) { dx, dy, start in
                let newMinX = min(max(0, start.minX + dx), start.maxX - 0.05)
                let newMaxY = max(min(1, start.maxY + dy), start.minY + 0.05)
                cropRect = CGRect(x: newMinX, y: start.minY, width: start.maxX - newMinX, height: newMaxY - start.minY)
            }
            cropHandle(at: CGPoint(x: pixelRect.maxX, y: pixelRect.maxY)) { dx, dy, start in
                let newMaxX = max(min(1, start.maxX + dx), start.minX + 0.05)
                let newMaxY = max(min(1, start.maxY + dy), start.minY + 0.05)
                cropRect = CGRect(x: start.minX, y: start.minY, width: newMaxX - start.minX, height: newMaxY - start.minY)
            }
        }
    }

    private func cropHandle(
        at point: CGPoint,
        onDrag: @escaping (_ dx: CGFloat, _ dy: CGFloat, _ start: CGRect) -> Void
    ) -> some View {
        Circle()
            .fill(Color.white)
            .frame(width: 14, height: 14)
            .overlay(Circle().strokeBorder(Color.accentColor, lineWidth: 2))
            .shadow(color: .black.opacity(0.3), radius: 3)
            .position(point)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        if dragStartRect == nil { dragStartRect = cropRect }
                        guard let start = dragStartRect else { return }
                        onDrag(
                            value.translation.width / canvasSize.width,
                            value.translation.height / canvasSize.height,
                            start
                        )
                    }
                    .onEnded { _ in dragStartRect = nil }
            )
    }
}

private struct CheckerboardPattern: View {
    var body: some View {
        Canvas { context, size in
            let tileSize: CGFloat = 10
            let rows = Int(ceil(size.height / tileSize))
            let cols = Int(ceil(size.width / tileSize))
            for r in 0..<rows {
                for c in 0..<cols {
                    let isLight = (r + c).isMultiple(of: 2)
                    let rect = CGRect(x: CGFloat(c) * tileSize, y: CGFloat(r) * tileSize, width: tileSize, height: tileSize)
                    context.fill(Path(rect), with: .color(isLight ? Color.primary.opacity(0.05) : Color.primary.opacity(0.11)))
                }
            }
        }
    }
}
