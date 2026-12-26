import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Pure in-memory image cropping, freeform clipping, annotation compositing, and export encoding.
enum SnipRenderer {
    /// Crops a display CGImage using a selection rectangle in the display's local AppKit coordinates (bottom-left origin).
    static func crop(displayFrame: CapturedDisplayFrame, localAppKitRect: CGRect) -> CGImage? {
        let fullW = CGFloat(displayFrame.cgImage.width)
        let fullH = CGFloat(displayFrame.cgImage.height)
        guard displayFrame.screenFrame.width > 0, displayFrame.screenFrame.height > 0 else { return nil }

        let scaleX = fullW / displayFrame.screenFrame.width
        let scaleY = fullH / displayFrame.screenFrame.height

        let clampedRect = localAppKitRect.intersection(
            CGRect(origin: .zero, size: displayFrame.screenFrame.size)
        )
        guard clampedRect.width >= 2, clampedRect.height >= 2 else { return nil }

        let pixelRect = CGRect(
            x: (clampedRect.minX * scaleX).rounded(.down),
            y: ((displayFrame.screenFrame.height - clampedRect.maxY) * scaleY).rounded(.down),
            width: (clampedRect.width * scaleX).rounded(.up),
            height: (clampedRect.height * scaleY).rounded(.up)
        ).intersection(CGRect(x: 0, y: 0, width: fullW, height: fullH))

        guard pixelRect.width >= 1, pixelRect.height >= 1 else { return nil }
        return displayFrame.cgImage.cropping(to: pixelRect)
    }

    /// Clips a display CGImage to a freeform polygon in the display's local AppKit coordinates (bottom-left origin).
    static func clipFreeform(displayFrame: CapturedDisplayFrame, localAppKitPoints: [CGPoint]) -> CGImage? {
        guard localAppKitPoints.count >= 3 else { return nil }

        var minX = CGFloat.greatestFiniteMagnitude
        var minY = CGFloat.greatestFiniteMagnitude
        var maxX = -CGFloat.greatestFiniteMagnitude
        var maxY = -CGFloat.greatestFiniteMagnitude
        for pt in localAppKitPoints {
            minX = min(minX, pt.x)
            minY = min(minY, pt.y)
            maxX = max(maxX, pt.x)
            maxY = max(maxY, pt.y)
        }

        let boundingRect = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
            .intersection(CGRect(origin: .zero, size: displayFrame.screenFrame.size))
        guard boundingRect.width >= 4, boundingRect.height >= 4 else { return nil }

        guard let cropped = crop(displayFrame: displayFrame, localAppKitRect: boundingRect) else {
            return nil
        }

        let width = cropped.width
        let height = cropped.height
        let scaleX = CGFloat(width) / boundingRect.width
        let scaleY = CGFloat(height) / boundingRect.height

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return cropped
        }

        // CGContext has bottom-left origin, matching localAppKitPoints shifted by boundingRect.origin.
        ctx.beginPath()
        for (index, point) in localAppKitPoints.enumerated() {
            let x = (point.x - boundingRect.minX) * scaleX
            let y = (point.y - boundingRect.minY) * scaleY
            if index == 0 {
                ctx.move(to: CGPoint(x: x, y: y))
            } else {
                ctx.addLine(to: CGPoint(x: x, y: y))
            }
        }
        ctx.closePath()
        ctx.clip()

        ctx.draw(cropped, in: CGRect(x: 0, y: 0, width: width, height: height))
        return ctx.makeImage()
    }

    /// Crops a CGImage using a normalized rectangle in top-left image coordinates (0...1).
    static func cropNormalized(image: CGImage, normalizedRect: CGRect) -> CGImage? {
        let clamped = normalizedRect.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
        guard clamped.width > 0.005, clamped.height > 0.005 else { return nil }

        let pixelRect = CGRect(
            x: (clamped.minX * CGFloat(image.width)).rounded(.down),
            y: (clamped.minY * CGFloat(image.height)).rounded(.down),
            width: (clamped.width * CGFloat(image.width)).rounded(.up),
            height: (clamped.height * CGFloat(image.height)).rounded(.up)
        ).intersection(CGRect(x: 0, y: 0, width: CGFloat(image.width), height: CGFloat(image.height)))

        guard pixelRect.width >= 1, pixelRect.height >= 1 else { return nil }
        return image.cropping(to: pixelRect)
    }

    /// Renders the base CGImage with all vector annotations composited at full pixel resolution.
    static func composite(baseImage: CGImage, annotations: [SnipAnnotation]) -> CGImage {
        guard !annotations.isEmpty else { return baseImage }

        let width = baseImage.width
        let height = baseImage.height
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let ctx = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return baseImage
        }

        let fullRect = CGRect(x: 0, y: 0, width: width, height: height)
        ctx.draw(baseImage, in: fullRect)

        // Flip to top-left coordinates to match SwiftUI Canvas normalized coordinates.
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)

        // Scale line widths proportionally to image pixel dimensions (reference 1000px).
        let dimensionScale = max(CGFloat(width), CGFloat(height)) / 1000.0

        for annotation in annotations {
            ctx.saveGState()
            let strokeColor = annotation.color.withAlphaComponent(annotation.opacity).cgColor
            ctx.setStrokeColor(strokeColor)
            ctx.setFillColor(strokeColor)
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)

            let scaledWidth = max(1.5, annotation.lineWidth * dimensionScale)
            ctx.setLineWidth(scaledWidth)

            switch annotation.kind {
            case .freehand(let points):
                guard !points.isEmpty else { break }
                if points.count == 1 {
                    let pt = CGPoint(x: points[0].x * CGFloat(width), y: points[0].y * CGFloat(height))
                    let dotRect = CGRect(x: pt.x - scaledWidth / 2, y: pt.y - scaledWidth / 2, width: scaledWidth, height: scaledWidth)
                    ctx.fillEllipse(in: dotRect)
                } else {
                    ctx.beginPath()
                    for (index, pt) in points.enumerated() {
                        let mapped = CGPoint(x: pt.x * CGFloat(width), y: pt.y * CGFloat(height))
                        if index == 0 {
                            ctx.move(to: mapped)
                        } else {
                            ctx.addLine(to: mapped)
                        }
                    }
                    ctx.strokePath()
                }

            case .arrow(let start, let end):
                let p1 = CGPoint(x: start.x * CGFloat(width), y: start.y * CGFloat(height))
                let p2 = CGPoint(x: end.x * CGFloat(width), y: end.y * CGFloat(height))

                ctx.beginPath()
                ctx.move(to: p1)
                ctx.addLine(to: p2)
                ctx.strokePath()

                let angle = atan2(p2.y - p1.y, p2.x - p1.x)
                let headLength = max(14.0, scaledWidth * 3.6)
                let spread: CGFloat = .pi / 6.5

                let leftWing = CGPoint(
                    x: p2.x - headLength * cos(angle - spread),
                    y: p2.y - headLength * sin(angle - spread)
                )
                let rightWing = CGPoint(
                    x: p2.x - headLength * cos(angle + spread),
                    y: p2.y - headLength * sin(angle + spread)
                )

                ctx.beginPath()
                ctx.move(to: leftWing)
                ctx.addLine(to: p2)
                ctx.addLine(to: rightWing)
                ctx.strokePath()

            case .rectangle(let start, let end):
                let p1 = CGPoint(x: start.x * CGFloat(width), y: start.y * CGFloat(height))
                let p2 = CGPoint(x: end.x * CGFloat(width), y: end.y * CGFloat(height))
                let rect = CGRect(
                    x: min(p1.x, p2.x),
                    y: min(p1.y, p2.y),
                    width: abs(p2.x - p1.x),
                    height: abs(p2.y - p1.y)
                )
                ctx.stroke(rect)
            }

            ctx.restoreGState()
        }

        return ctx.makeImage() ?? baseImage
    }

    /// Encodes a CGImage into PNG, JPEG, or TIFF bytes for manual user saving.
    static func encode(image: CGImage, format: ExportFormat) -> Data? {
        let utType: UTType
        switch format {
        case .png: utType = .png
        case .jpeg: utType = .jpeg
        case .tiff: utType = .tiff
        }

        let mutableData = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            mutableData,
            utType.identifier as CFString,
            1,
            nil
        ) else {
            return nil
        }

        var options: [CFString: Any] = [:]
        if format == .jpeg {
            options[kCGImageDestinationLossyCompressionQuality] = 0.92
        }

        CGImageDestinationAddImage(destination, image, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            return nil
        }
        return mutableData as Data
    }
}
