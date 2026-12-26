import SwiftUI
import AppKit

/// Capture modes mirroring the Windows Snipping Tool.
enum CaptureMode: String, CaseIterable, Identifiable, Sendable {
    case rectangle = "Rectangle"
    case window = "Window"
    case fullScreen = "Full Screen"
    case freeform = "Freeform"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .rectangle: return "rectangle.dashed"
        case .window: return "macwindow"
        case .fullScreen: return "rectangle.inset.filled"
        case .freeform: return "lasso"
        }
    }

    var shortLabel: String {
        switch self {
        case .rectangle: return "Rectangle"
        case .window: return "Window"
        case .fullScreen: return "Full Screen"
        case .freeform: return "Freeform"
        }
    }

    var description: String {
        switch self {
        case .rectangle: return "Drag to select any rectangular area"
        case .window: return "Click any open window to capture it"
        case .fullScreen: return "Capture an entire display"
        case .freeform: return "Draw a freehand shape around an area"
        }
    }
}

/// Optional countdown delay before entering snip capture.
enum CaptureDelay: Int, CaseIterable, Identifiable, Sendable {
    case none = 0
    case threeSeconds = 3
    case fiveSeconds = 5
    case tenSeconds = 10

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .none: return "No delay"
        case .threeSeconds: return "3s delay"
        case .fiveSeconds: return "5s delay"
        case .tenSeconds: return "10s delay"
        }
    }

    var shortLabel: String {
        rawValue == 0 ? "0s" : "\(rawValue)s"
    }
}

/// Markup tools available on the captured snip canvas.
enum AnnotationTool: String, CaseIterable, Identifiable, Sendable {
    case none = "Select"
    case pen = "Pen"
    case highlighter = "Highlighter"
    case arrow = "Arrow"
    case rectangle = "Rectangle"
    case eraser = "Eraser"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .none: return "cursorarrow"
        case .pen: return "pencil.tip"
        case .highlighter: return "highlighter"
        case .arrow: return "arrow.up.right"
        case .rectangle: return "rectangle"
        case .eraser: return "eraser"
        }
    }
}

/// Supported export formats in the manual Save dialog.
enum ExportFormat: String, CaseIterable, Identifiable, Sendable {
    case png = "PNG"
    case jpeg = "JPEG"
    case tiff = "TIFF"

    var id: String { rawValue }

    var fileExtension: String {
        switch self {
        case .png: return "png"
        case .jpeg: return "jpg"
        case .tiff: return "tiff"
        }
    }
}

/// Normalized-coordinate vector annotation stored in image space (0...1 in X and Y).
struct SnipAnnotation: Identifiable, Equatable {
    enum Kind: Equatable {
        case freehand(points: [CGPoint])
        case arrow(start: CGPoint, end: CGPoint)
        case rectangle(start: CGPoint, end: CGPoint)
    }

    let id: UUID
    let tool: AnnotationTool
    var kind: Kind
    let color: NSColor
    let lineWidth: CGFloat
    let opacity: CGFloat

    init(
        id: UUID = UUID(),
        tool: AnnotationTool,
        kind: Kind,
        color: NSColor,
        lineWidth: CGFloat,
        opacity: CGFloat = 1.0
    ) {
        self.id = id
        self.tool = tool
        self.kind = kind
        self.color = color
        self.lineWidth = lineWidth
        self.opacity = opacity
    }

    /// Returns whether a normalized point hits this annotation (used by the Eraser tool).
    func hitTest(normalizedPoint: CGPoint, tolerance: CGFloat = 0.022) -> Bool {
        switch kind {
        case .freehand(let points):
            guard !points.isEmpty else { return false }
            if points.count == 1 {
                return hypot(points[0].x - normalizedPoint.x, points[0].y - normalizedPoint.y) <= tolerance
            }
            for index in 0..<(points.count - 1) {
                if Self.distanceFromPoint(normalizedPoint, toSegment: points[index], points[index + 1]) <= tolerance {
                    return true
                }
            }
            return false

        case .arrow(let start, let end):
            return Self.distanceFromPoint(normalizedPoint, toSegment: start, end) <= tolerance

        case .rectangle(let start, let end):
            let minX = min(start.x, end.x)
            let maxX = max(start.x, end.x)
            let minY = min(start.y, end.y)
            let maxY = max(start.y, end.y)
            let topLeft = CGPoint(x: minX, y: minY)
            let topRight = CGPoint(x: maxX, y: minY)
            let bottomLeft = CGPoint(x: minX, y: maxY)
            let bottomRight = CGPoint(x: maxX, y: maxY)
            return Self.distanceFromPoint(normalizedPoint, toSegment: topLeft, topRight) <= tolerance ||
                Self.distanceFromPoint(normalizedPoint, toSegment: topRight, bottomRight) <= tolerance ||
                Self.distanceFromPoint(normalizedPoint, toSegment: bottomRight, bottomLeft) <= tolerance ||
                Self.distanceFromPoint(normalizedPoint, toSegment: bottomLeft, topLeft) <= tolerance
        }
    }

    private static func distanceFromPoint(_ p: CGPoint, toSegment a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let lengthSquared = dx * dx + dy * dy
        if lengthSquared == 0 {
            return hypot(p.x - a.x, p.y - a.y)
        }
        let t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / lengthSquared))
        let projX = a.x + t * dx
        let projY = a.y + t * dy
        return hypot(p.x - projX, p.y - projY)
    }
}

/// Metadata for a captured display frame held purely in memory during selection.
struct CapturedDisplayFrame {
    let displayID: CGDirectDisplayID
    let screenFrame: CGRect
    let scaleFactor: CGFloat
    let cgImage: CGImage
}

/// Metadata for an on-screen window that can be clicked in Window capture mode.
struct CapturableWindowInfo: Identifiable {
    let id: CGWindowID
    let title: String
    let ownerName: String
    /// Window frame in AppKit screen coordinates (origin bottom-left).
    let screenFrame: CGRect
}

/// Preset markup colors.
struct MarkupColorPreset: Identifiable, Equatable {
    let id: String
    let name: String
    let nsColor: NSColor

    var color: Color { Color(nsColor: nsColor) }

    static let presets: [MarkupColorPreset] = [
        MarkupColorPreset(id: "red", name: "Red", nsColor: NSColor.systemRed),
        MarkupColorPreset(id: "orange", name: "Orange", nsColor: NSColor.systemOrange),
        MarkupColorPreset(id: "yellow", name: "Yellow", nsColor: NSColor.systemYellow),
        MarkupColorPreset(id: "green", name: "Green", nsColor: NSColor.systemGreen),
        MarkupColorPreset(id: "blue", name: "Blue", nsColor: NSColor.systemBlue),
        MarkupColorPreset(id: "purple", name: "Purple", nsColor: NSColor.systemPurple),
        MarkupColorPreset(id: "white", name: "White", nsColor: NSColor.white),
        MarkupColorPreset(id: "black", name: "Black", nsColor: NSColor.black)
    ]
}
