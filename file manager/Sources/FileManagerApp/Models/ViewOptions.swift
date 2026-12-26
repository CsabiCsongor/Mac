import Foundation

enum ViewMode: String, CaseIterable, Identifiable {
    case details = "Details"
    case largeIcons = "Large Icons"
    case mediumIcons = "Medium Icons"
    case list = "List"
    case tiles = "Tiles"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .details: return "list.bullet.rectangle"
        case .largeIcons: return "square.grid.2x2"
        case .mediumIcons: return "square.grid.3x3"
        case .list: return "list.bullet"
        case .tiles: return "rectangle.grid.2x2"
        }
    }
}

enum SortField: String, CaseIterable, Identifiable {
    case name = "Name"
    case dateModified = "Date Modified"
    case type = "Type"
    case size = "Size"

    var id: String { rawValue }
}

enum SortDirection: String {
    case ascending
    case descending

    mutating func toggle() {
        self = self == .ascending ? .descending : .ascending
    }
}

enum ClipboardOperation: Equatable {
    case copy
    case cut
}

struct FileClipboardState: Equatable {
    var urls: [URL] = []
    var operation: ClipboardOperation = .copy

    var isEmpty: Bool { urls.isEmpty }

    func isCut(_ url: URL) -> Bool {
        operation == .cut && urls.contains(url)
    }
}

struct BrowserTab: Identifiable {
    let id: UUID
    var currentURL: URL
    var backStack: [URL] = []
    var forwardStack: [URL] = []
    var selectedIDs: Set<URL> = []
    var searchText: String = ""
    var searchRecursive: Bool = false

    init(id: UUID = UUID(), url: URL) {
        self.id = id
        self.currentURL = url
    }

    var title: String {
        let name = currentURL.lastPathComponent
        if name.isEmpty || name == "/" {
            return "Macintosh HD"
        }
        return name
    }

    var canGoBack: Bool { !backStack.isEmpty }
    var canGoForward: Bool { !forwardStack.isEmpty }
    var canGoUp: Bool { currentURL.path != "/" }
}
