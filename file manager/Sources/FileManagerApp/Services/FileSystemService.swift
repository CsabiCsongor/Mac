import Foundation
import AppKit

enum FileSystemError: LocalizedError {
    case directoryUnreadable(URL, Error)
    case operationFailed(String, Error)
    case invalidName(String)
    case destinationExists(URL)

    var errorDescription: String? {
        switch self {
        case .directoryUnreadable(let url, let err):
            return "Could not open \"\(url.lastPathComponent)\": \(err.localizedDescription)"
        case .operationFailed(let action, let err):
            return "\(action) failed: \(err.localizedDescription)"
        case .invalidName(let name):
            return "\"\(name)\" is not a valid file or folder name."
        case .destinationExists(let url):
            return "An item named \"\(url.lastPathComponent)\" already exists."
        }
    }
}

final class FileSystemService: Sendable {
    static let shared = FileSystemService()

    private let resourceKeys: [URLResourceKey] = [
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

    func listDirectory(
        at url: URL,
        showHidden: Bool,
        sortField: SortField,
        sortDirection: SortDirection
    ) throws -> [FileItem] {
        let fm = FileManager.default
        let options: FileManager.DirectoryEnumerationOptions = showHidden ? [] : [.skipsHiddenFiles]
        let urls: [URL]
        do {
            urls = try fm.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: resourceKeys,
                options: options
            )
        } catch {
            throw FileSystemError.directoryUnreadable(url, error)
        }

        let items = urls.compactMap { FileItem.from(url: $0) }
        return sort(items: items, by: sortField, direction: sortDirection)
    }

    func searchDirectory(
        at rootURL: URL,
        query: String,
        recursive: Bool,
        showHidden: Bool,
        sortField: SortField,
        sortDirection: SortDirection,
        limit: Int = 400
    ) throws -> [FileItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return try listDirectory(at: rootURL, showHidden: showHidden, sortField: sortField, sortDirection: sortDirection)
        }

        if !recursive {
            let all = try listDirectory(at: rootURL, showHidden: showHidden, sortField: sortField, sortDirection: sortDirection)
            return all.filter { $0.name.localizedCaseInsensitiveContains(trimmed) }
        }

        let fm = FileManager.default
        var options: FileManager.DirectoryEnumerationOptions = [.skipsPackageDescendants]
        if !showHidden {
            options.insert(.skipsHiddenFiles)
        }

        guard let enumerator = fm.enumerator(
            at: rootURL,
            includingPropertiesForKeys: resourceKeys,
            options: options
        ) else {
            return []
        }

        var results: [FileItem] = []
        for case let fileURL as URL in enumerator {
            if fileURL.lastPathComponent.localizedCaseInsensitiveContains(trimmed) {
                if let item = FileItem.from(url: fileURL) {
                    results.append(item)
                    if results.count >= limit { break }
                }
            }
        }
        return sort(items: results, by: sortField, direction: sortDirection)
    }

    /// Windows Explorer convention: folders always appear before files, then sorted by active column.
    func sort(items: [FileItem], by field: SortField, direction: SortDirection) -> [FileItem] {
        items.sorted { lhs, rhs in
            if lhs.isFolder != rhs.isFolder {
                return lhs.isFolder && !rhs.isFolder
            }

            let ordered: ComparisonResult
            switch field {
            case .name:
                ordered = lhs.name.localizedStandardCompare(rhs.name)
            case .dateModified:
                let lDate = lhs.modifiedDate ?? .distantPast
                let rDate = rhs.modifiedDate ?? .distantPast
                if lDate == rDate {
                    ordered = lhs.name.localizedStandardCompare(rhs.name)
                } else {
                    ordered = lDate < rDate ? .orderedAscending : .orderedDescending
                }
            case .type:
                let typeCmp = lhs.typeDescription.localizedStandardCompare(rhs.typeDescription)
                ordered = typeCmp == .orderedSame ? lhs.name.localizedStandardCompare(rhs.name) : typeCmp
            case .size:
                if lhs.size == rhs.size {
                    ordered = lhs.name.localizedStandardCompare(rhs.name)
                } else {
                    ordered = lhs.size < rhs.size ? .orderedAscending : .orderedDescending
                }
            }

            return direction == .ascending ? (ordered == .orderedAscending) : (ordered == .orderedDescending)
        }
    }

    func subdirectories(at url: URL, showHidden: Bool = false) -> [URL] {
        let fm = FileManager.default
        let options: FileManager.DirectoryEnumerationOptions = showHidden ? [] : [.skipsHiddenFiles]
        guard let urls = try? fm.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
            options: options
        ) else {
            return []
        }

        return urls.filter { child in
            let vals = try? child.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            return (vals?.isDirectory ?? false) && !(vals?.isPackage ?? false)
        }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    func mountedVolumes() -> [VolumeInfo] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey,
            .volumeIsInternalKey,
            .volumeIsRemovableKey,
            .volumeIsBrowsableKey
        ]
        guard let urls = fm.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: [.skipHiddenVolumes]
        ) else {
            return []
        }

        return urls.compactMap { url in
            guard let vals = try? url.resourceValues(forKeys: Set(keys)) else { return nil }
            let name = vals.volumeName ?? (url.path == "/" ? "Macintosh HD" : url.lastPathComponent)
            let total = Int64(vals.volumeTotalCapacity ?? 0)
            let avail = vals.volumeAvailableCapacityForImportantUsage ?? Int64(vals.volumeAvailableCapacity ?? 0)
            return VolumeInfo(
                id: url,
                url: url,
                name: name,
                totalCapacity: total,
                availableCapacity: avail,
                isInternal: vals.volumeIsInternal ?? (url.path == "/"),
                isRemovable: vals.volumeIsRemovable ?? false
            )
        }
    }

    func quickAccessItems() -> [QuickAccessItem] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        var items: [QuickAccessItem] = [
            QuickAccessItem(id: "home", title: "Home", symbolName: "house", url: home)
        ]

        let standardDirs: [(String, String, String, FileManager.SearchPathDirectory)] = [
            ("desktop", "Desktop", "menubar.dock.rectangle", .desktopDirectory),
            ("documents", "Documents", "doc.text", .documentDirectory),
            ("downloads", "Downloads", "arrow.down.circle", .downloadsDirectory),
            ("pictures", "Pictures", "photo", .picturesDirectory),
            ("music", "Music", "music.note", .musicDirectory),
            ("movies", "Movies", "film", .moviesDirectory)
        ]

        for (id, title, symbol, dir) in standardDirs {
            if let url = fm.urls(for: dir, in: .userDomainMask).first, fm.fileExists(atPath: url.path) {
                items.append(QuickAccessItem(id: id, title: title, symbolName: symbol, url: url))
            }
        }

        let appsURL = URL(fileURLWithPath: "/Applications")
        if fm.fileExists(atPath: appsURL.path) {
            items.append(QuickAccessItem(id: "applications", title: "Applications", symbolName: "square.grid.2x2", url: appsURL))
        }

        return items
    }

    func createFolder(named baseName: String, in directory: URL) throws -> URL {
        let sanitized = baseName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sanitized.isEmpty, !sanitized.contains("/") else {
            throw FileSystemError.invalidName(baseName)
        }
        let target = uniqueURL(for: directory.appendingPathComponent(sanitized), isFolder: true)
        do {
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
            return target
        } catch {
            throw FileSystemError.operationFailed("Create folder", error)
        }
    }

    func createFile(named baseName: String, content: String = "", in directory: URL) throws -> URL {
        let sanitized = baseName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sanitized.isEmpty, !sanitized.contains("/") else {
            throw FileSystemError.invalidName(baseName)
        }
        let target = uniqueURL(for: directory.appendingPathComponent(sanitized), isFolder: false)
        do {
            try content.write(to: target, atomically: true, encoding: .utf8)
            return target
        } catch {
            throw FileSystemError.operationFailed("Create file", error)
        }
    }

    func rename(itemAt url: URL, to newName: String) throws -> URL {
        let sanitized = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sanitized.isEmpty, !sanitized.contains("/") else {
            throw FileSystemError.invalidName(newName)
        }
        let destination = url.deletingLastPathComponent().appendingPathComponent(sanitized)
        if destination.standardizedFileURL == url.standardizedFileURL {
            return url
        }
        if FileManager.default.fileExists(atPath: destination.path) {
            throw FileSystemError.destinationExists(destination)
        }
        do {
            try FileManager.default.moveItem(at: url, to: destination)
            return destination
        } catch {
            throw FileSystemError.operationFailed("Rename", error)
        }
    }

    func moveToTrash(urls: [URL]) throws {
        let fm = FileManager.default
        for url in urls {
            do {
                try fm.trashItem(at: url, resultingItemURL: nil)
            } catch {
                throw FileSystemError.operationFailed("Move to Trash", error)
            }
        }
    }

    func permanentlyDelete(urls: [URL]) throws {
        let fm = FileManager.default
        for url in urls {
            do {
                try fm.removeItem(at: url)
            } catch {
                throw FileSystemError.operationFailed("Delete", error)
            }
        }
    }

    func paste(urls: [URL], operation: ClipboardOperation, into destinationDirectory: URL) throws -> [URL] {
        let fm = FileManager.default
        var resultingURLs: [URL] = []

        for source in urls {
            guard fm.fileExists(atPath: source.path) else { continue }
            let isDir = (try? source.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            var target = destinationDirectory.appendingPathComponent(source.lastPathComponent)

            if operation == .moveEquivalent(for: source, destination: target) {
                continue
            }

            if fm.fileExists(atPath: target.path) {
                target = uniqueCopyURL(for: target, isFolder: isDir)
            }

            do {
                switch operation {
                case .copy:
                    try fm.copyItem(at: source, to: target)
                case .cut:
                    try fm.moveItem(at: source, to: target)
                }
                resultingURLs.append(target)
            } catch {
                throw FileSystemError.operationFailed(operation == .copy ? "Copy" : "Move", error)
            }
        }
        return resultingURLs
    }

    func duplicate(urls: [URL]) throws -> [URL] {
        var created: [URL] = []
        let fm = FileManager.default
        for url in urls {
            let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            let target = uniqueCopyURL(for: url, isFolder: isDir)
            do {
                try fm.copyItem(at: url, to: target)
                created.append(target)
            } catch {
                throw FileSystemError.operationFailed("Duplicate", error)
            }
        }
        return created
    }

    func uniqueURL(for proposed: URL, isFolder: Bool) -> URL {
        let fm = FileManager.default
        if !fm.fileExists(atPath: proposed.path) {
            return proposed
        }
        let parent = proposed.deletingLastPathComponent()
        let ext = isFolder ? "" : proposed.pathExtension
        let stem = ext.isEmpty ? proposed.lastPathComponent : proposed.deletingPathExtension().lastPathComponent

        var counter = 2
        while true {
            let candidateName = ext.isEmpty ? "\(stem) (\(counter))" : "\(stem) (\(counter)).\(ext)"
            let candidate = parent.appendingPathComponent(candidateName)
            if !fm.fileExists(atPath: candidate.path) {
                return candidate
            }
            counter += 1
        }
    }

    func uniqueCopyURL(for proposed: URL, isFolder: Bool) -> URL {
        let fm = FileManager.default
        let parent = proposed.deletingLastPathComponent()
        let ext = isFolder ? "" : proposed.pathExtension
        let stem = ext.isEmpty ? proposed.lastPathComponent : proposed.deletingPathExtension().lastPathComponent

        let firstName = ext.isEmpty ? "\(stem) - Copy" : "\(stem) - Copy.\(ext)"
        let firstCandidate = parent.appendingPathComponent(firstName)
        if !fm.fileExists(atPath: firstCandidate.path) {
            return firstCandidate
        }

        var counter = 2
        while true {
            let candidateName = ext.isEmpty ? "\(stem) - Copy (\(counter))" : "\(stem) - Copy (\(counter)).\(ext)"
            let candidate = parent.appendingPathComponent(candidateName)
            if !fm.fileExists(atPath: candidate.path) {
                return candidate
            }
            counter += 1
        }
    }

    func resolveUserPath(_ rawPath: String) -> URL? {
        let trimmed = rawPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let expanded = (trimmed as NSString).expandingTildeInPath
        let url = URL(fileURLWithPath: expanded).standardizedFileURL
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            return url
        }
        return nil
    }
}

private extension ClipboardOperation {
    static func moveEquivalent(for source: URL, destination: URL) -> ClipboardOperation {
        if source.standardizedFileURL == destination.standardizedFileURL {
            return .cut
        }
        return .copy
    }
}
