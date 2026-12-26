import Foundation
import AppKit
import UniformTypeIdentifiers

struct FileItem: Identifiable, Hashable, Sendable {
    let id: URL
    let url: URL
    let name: String
    let isDirectory: Bool
    let isPackage: Bool
    let isHidden: Bool
    let isSymlink: Bool
    let size: Int64
    let modifiedDate: Date?
    let createdDate: Date?
    let contentType: UTType?
    let typeDescription: String

    var isFolder: Bool {
        isDirectory && !isPackage
    }

    var formattedSize: String {
        if isFolder { return "" }
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    var formattedModifiedDate: String {
        guard let date = modifiedDate else { return "—" }
        return FileItem.dateFormatter.string(from: date)
    }

    var formattedCreatedDate: String {
        guard let date = createdDate else { return "—" }
        return FileItem.dateFormatter.string(from: date)
    }

    var fileExtension: String {
        url.pathExtension.lowercased()
    }

    var isImage: Bool {
        guard let contentType else { return false }
        return contentType.conforms(to: .image)
    }

    var isTextLike: Bool {
        guard let contentType else { return false }
        return contentType.conforms(to: .text)
            || contentType.conforms(to: .sourceCode)
            || contentType.conforms(to: .json)
            || contentType.conforms(to: .xml)
            || contentType.conforms(to: .propertyList)
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    static func from(url: URL) -> FileItem? {
        let keys: Set<URLResourceKey> = [
            .nameKey,
            .isDirectoryKey,
            .isPackageKey,
            .isHiddenKey,
            .isSymbolicLinkKey,
            .fileSizeKey,
            .contentModificationDateKey,
            .creationDateKey,
            .contentTypeKey,
            .localizedTypeDescriptionKey
        ]

        guard let values = try? url.resourceValues(forKeys: keys) else {
            return nil
        }

        let isDir = values.isDirectory ?? false
        let isPkg = values.isPackage ?? false
        let name = values.name ?? url.lastPathComponent
        let typeDesc = values.localizedTypeDescription ?? (isDir && !isPkg ? "File folder" : "File")

        return FileItem(
            id: url,
            url: url,
            name: name,
            isDirectory: isDir,
            isPackage: isPkg,
            isHidden: values.isHidden ?? name.hasPrefix("."),
            isSymlink: values.isSymbolicLink ?? false,
            size: Int64(values.fileSize ?? 0),
            modifiedDate: values.contentModificationDate,
            createdDate: values.creationDate,
            contentType: values.contentType,
            typeDescription: typeDesc
        )
    }
}

struct VolumeInfo: Identifiable, Hashable, Sendable {
    let id: URL
    let url: URL
    let name: String
    let totalCapacity: Int64
    let availableCapacity: Int64
    let isInternal: Bool
    let isRemovable: Bool

    var usedCapacity: Int64 {
        max(0, totalCapacity - availableCapacity)
    }

    var usedFraction: Double {
        guard totalCapacity > 0 else { return 0 }
        return min(1.0, max(0.0, Double(usedCapacity) / Double(totalCapacity)))
    }

    var capacitySummary: String {
        let free = ByteCountFormatter.string(fromByteCount: availableCapacity, countStyle: .file)
        let total = ByteCountFormatter.string(fromByteCount: totalCapacity, countStyle: .file)
        return "\(free) free of \(total)"
    }
}

struct QuickAccessItem: Identifiable, Hashable {
    let id: String
    let title: String
    let symbolName: String
    let url: URL
}

struct FolderTreeNode: Identifiable, Hashable {
    let id: URL
    let url: URL
    let name: String
    var children: [FolderTreeNode]?
}
