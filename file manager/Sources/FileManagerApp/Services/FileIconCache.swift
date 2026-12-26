import AppKit
import Foundation

@MainActor
final class FileIconCache {
    static let shared = FileIconCache()

    private let iconCache = NSCache<NSString, NSImage>()
    private let thumbCache = NSCache<NSString, NSImage>()

    private init() {
        iconCache.countLimit = 600
        thumbCache.countLimit = 200
    }

    func icon(for url: URL, size: CGFloat = 32) -> NSImage {
        let key = "\(url.path):\(Int(size))" as NSString
        if let cached = iconCache.object(forKey: key) {
            return cached
        }
        let img = NSWorkspace.shared.icon(forFile: url.path)
        img.size = NSSize(width: size, height: size)
        iconCache.setObject(img, forKey: key)
        return img
    }

    func thumbnail(for item: FileItem, maxPixelSize: CGFloat = 240) -> NSImage? {
        guard item.isImage else { return nil }
        let key = "\(item.url.path):\(Int(maxPixelSize))" as NSString
        if let cached = thumbCache.object(forKey: key) {
            return cached
        }
        guard let image = NSImage(contentsOf: item.url) else { return nil }
        thumbCache.setObject(image, forKey: key)
        return image
    }
}
