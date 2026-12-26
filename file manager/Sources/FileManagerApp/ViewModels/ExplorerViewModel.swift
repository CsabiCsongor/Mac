import Foundation
import AppKit
import SwiftUI
import QuickLookUI

@MainActor
@Observable
final class ExplorerViewModel {
    // Tabs
    var tabs: [BrowserTab]
    var activeTabID: UUID

    // Active Directory Items
    var items: [FileItem] = []
    var isLoading: Bool = false

    // Sidebar data
    var quickAccess: [QuickAccessItem] = []
    var volumes: [VolumeInfo] = []

    // View & Sort Options
    var viewMode: ViewMode = .details
    var sortField: SortField = .name
    var sortDirection: SortDirection = .ascending
    var showHiddenFiles: Bool = false
    var showDetailsPane: Bool = true
    var showSidebar: Bool = true

    // Windows-style Clipboard
    var clipboard = FileClipboardState()

    // Inline / Sheet Dialogs
    var renamingItem: FileItem?
    var renameText: String = ""
    var isEditingAddressBar: Bool = false
    var addressBarText: String = ""

    // Confirmation & Errors
    var errorMessage: String?
    var pendingPermanentDelete: [FileItem] = []

    // Status notification toast
    var statusToast: String?
    private var toastTask: Task<Void, Never>?

    private let fs = FileSystemService.shared
    private var directoryWatcher: DispatchSourceFileSystemObject?
    private var watchedFileDescriptor: Int32 = -1

    init() {
        let initialURL = FileManager.default.homeDirectoryForCurrentUser
        let firstTab = BrowserTab(url: initialURL)
        self.tabs = [firstTab]
        self.activeTabID = firstTab.id
        self.quickAccess = fs.quickAccessItems()
        self.volumes = fs.mountedVolumes()
        self.addressBarText = initialURL.path
        reloadCurrentDirectory()
    }

    // MARK: - Active Tab Accessors

    var activeTabIndex: Int {
        tabs.firstIndex(where: { $0.id == activeTabID }) ?? 0
    }

    var activeTab: BrowserTab {
        get { tabs[activeTabIndex] }
        set { tabs[activeTabIndex] = newValue }
    }

    var currentURL: URL {
        activeTab.currentURL
    }

    var selectedItems: [FileItem] {
        let ids = activeTab.selectedIDs
        return items.filter { ids.contains($0.id) }
    }

    var primarySelectedItem: FileItem? {
        selectedItems.first
    }

    var totalSelectedSize: Int64 {
        selectedItems.reduce(0) { $0 + ($1.isFolder ? 0 : $1.size) }
    }

    var breadcrumbComponents: [(title: String, url: URL)] {
        var result: [(String, URL)] = []
        let pathComponents = currentURL.pathComponents
        var runningURL = URL(fileURLWithPath: "/")
        for (idx, component) in pathComponents.enumerated() {
            if idx == 0 && component == "/" {
                result.append(("Macintosh HD", runningURL))
            } else {
                runningURL = runningURL.appendingPathComponent(component)
                result.append((component, runningURL))
            }
        }
        return result
    }

    // MARK: - Tab Management

    func addNewTab(at url: URL? = nil) {
        let target = url ?? FileManager.default.homeDirectoryForCurrentUser
        let tab = BrowserTab(url: target)
        tabs.append(tab)
        activeTabID = tab.id
        addressBarText = target.path
        reloadCurrentDirectory()
    }

    func selectTab(_ id: UUID) {
        guard tabs.contains(where: { $0.id == id }) else { return }
        activeTabID = id
        isEditingAddressBar = false
        addressBarText = currentURL.path
        reloadCurrentDirectory()
    }

    func closeTab(_ id: UUID) {
        guard tabs.count > 1, let idx = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs.remove(at: idx)
        if activeTabID == id {
            let nextIdx = min(idx, tabs.count - 1)
            activeTabID = tabs[nextIdx].id
            addressBarText = currentURL.path
            reloadCurrentDirectory()
        }
    }

    // MARK: - Navigation

    func navigate(to url: URL, pushHistory: Bool = true) {
        let standardized = url.standardizedFileURL
        if standardized == currentURL.standardizedFileURL {
            reloadCurrentDirectory()
            return
        }

        if pushHistory {
            activeTab.backStack.append(currentURL)
            activeTab.forwardStack.removeAll()
        }
        activeTab.currentURL = standardized
        activeTab.selectedIDs.removeAll()
        activeTab.searchText = ""
        isEditingAddressBar = false
        addressBarText = standardized.path
        reloadCurrentDirectory()
    }

    func goBack() {
        guard let previous = activeTab.backStack.popLast() else { return }
        activeTab.forwardStack.append(currentURL)
        activeTab.currentURL = previous
        activeTab.selectedIDs.removeAll()
        activeTab.searchText = ""
        isEditingAddressBar = false
        addressBarText = previous.path
        reloadCurrentDirectory()
    }

    func goForward() {
        guard let next = activeTab.forwardStack.popLast() else { return }
        activeTab.backStack.append(currentURL)
        activeTab.currentURL = next
        activeTab.selectedIDs.removeAll()
        activeTab.searchText = ""
        isEditingAddressBar = false
        addressBarText = next.path
        reloadCurrentDirectory()
    }

    func goUp() {
        guard activeTab.canGoUp else { return }
        let parent = currentURL.deletingLastPathComponent()
        navigate(to: parent)
    }

    func commitAddressBar() {
        if let resolved = fs.resolveUserPath(addressBarText) {
            navigate(to: resolved)
        } else {
            showToast("Path not found: \(addressBarText)")
            addressBarText = currentURL.path
        }
        isEditingAddressBar = false
    }

    func beginEditingAddressBar() {
        addressBarText = currentURL.path
        isEditingAddressBar = true
    }

    // MARK: - Loading & Watching

    func reloadCurrentDirectory() {
        let targetURL = currentURL
        let query = activeTab.searchText
        let recursive = activeTab.searchRecursive
        let showHidden = showHiddenFiles
        let sortField = sortField
        let sortDirection = sortDirection

        isLoading = true
        do {
            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                items = try fs.listDirectory(
                    at: targetURL,
                    showHidden: showHidden,
                    sortField: sortField,
                    sortDirection: sortDirection
                )
            } else {
                items = try fs.searchDirectory(
                    at: targetURL,
                    query: query,
                    recursive: recursive,
                    showHidden: showHidden,
                    sortField: sortField,
                    sortDirection: sortDirection
                )
            }
            let validIDs = Set(items.map(\.id))
            activeTab.selectedIDs = activeTab.selectedIDs.intersection(validIDs)
            volumes = fs.mountedVolumes()
            watchDirectory(at: targetURL)
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func watchDirectory(at url: URL) {
        stopWatchingDirectory()
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }
        watchedFileDescriptor = fd

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .delete, .rename, .extend],
            queue: .main
        )
        source.setEventHandler { [weak self] in
            Task { @MainActor [weak self] in
                self?.reloadCurrentDirectory()
            }
        }
        source.setCancelHandler { [fd] in
            close(fd)
        }
        source.resume()
        directoryWatcher = source
    }

    private func stopWatchingDirectory() {
        directoryWatcher?.cancel()
        directoryWatcher = nil
        watchedFileDescriptor = -1
    }

    // MARK: - Sorting & View Options

    func setSort(field: SortField) {
        if sortField == field {
            sortDirection.toggle()
        } else {
            sortField = field
            sortDirection = .ascending
        }
        items = fs.sort(items: items, by: sortField, direction: sortDirection)
    }

    func toggleHiddenFiles() {
        showHiddenFiles.toggle()
        reloadCurrentDirectory()
        showToast(showHiddenFiles ? "Showing hidden files" : "Hiding hidden files")
    }

    // MARK: - Selection

    func selectItem(_ item: FileItem, extending: Bool = false, range: Bool = false) {
        if range, let anchor = activeTab.selectedIDs.first,
           let startIdx = items.firstIndex(where: { $0.id == anchor }),
           let endIdx = items.firstIndex(where: { $0.id == item.id }) {
            let low = min(startIdx, endIdx)
            let high = max(startIdx, endIdx)
            activeTab.selectedIDs = Set(items[low...high].map(\.id))
        } else if extending {
            if activeTab.selectedIDs.contains(item.id) {
                activeTab.selectedIDs.remove(item.id)
            } else {
                activeTab.selectedIDs.insert(item.id)
            }
        } else {
            activeTab.selectedIDs = [item.id]
        }
    }

    func selectAll() {
        activeTab.selectedIDs = Set(items.map(\.id))
    }

    func clearSelection() {
        activeTab.selectedIDs.removeAll()
    }

    // MARK: - Open & Quick Look

    func openItem(_ item: FileItem) {
        if item.isFolder {
            navigate(to: item.url)
        } else {
            NSWorkspace.shared.open(item.url)
        }
    }

    func openSelectedItems() {
        let targets = selectedItems
        guard !targets.isEmpty else { return }
        if targets.count == 1, let first = targets.first {
            openItem(first)
        } else {
            for item in targets {
                if item.isFolder {
                    addNewTab(at: item.url)
                } else {
                    NSWorkspace.shared.open(item.url)
                }
            }
        }
    }

    func revealInFinder(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        NSWorkspace.shared.activateFileViewerSelecting(urls)
    }

    func openInTerminal(at url: URL? = nil) {
        let target = url ?? currentURL
        let folder = target.hasDirectoryPath ? target : target.deletingLastPathComponent()
        let terminalURL = URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app")
        let config = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.open([folder], withApplicationAt: terminalURL, configuration: config)
    }

    func copyPathsToPasteboard(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        let joined = urls.map(\.path).joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(joined, forType: .string)
        showToast(urls.count == 1 ? "Path copied to clipboard" : "\(urls.count) paths copied")
    }

    func quickLookSelected() {
        guard let item = primarySelectedItem else { return }
        QuickLookCoordinator.shared.preview(url: item.url)
    }

    // MARK: - Windows-Style File Operations (Cut, Copy, Paste, New, Rename, Trash)

    func copySelected() {
        let urls = selectedItems.map(\.url)
        guard !urls.isEmpty else { return }
        clipboard = FileClipboardState(urls: urls, operation: .copy)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects(urls as [NSURL])
        showToast("Copied \(urls.count) \(urls.count == 1 ? "item" : "items")")
    }

    func cutSelected() {
        let urls = selectedItems.map(\.url)
        guard !urls.isEmpty else { return }
        clipboard = FileClipboardState(urls: urls, operation: .cut)
        showToast("Cut \(urls.count) \(urls.count == 1 ? "item" : "items") — press ⌘V to move")
    }

    func pasteIntoCurrentDirectory() {
        paste(into: currentURL)
    }

    func paste(into directory: URL) {
        if !clipboard.isEmpty {
            do {
                let created = try fs.paste(urls: clipboard.urls, operation: clipboard.operation, into: directory)
                let wasCut = clipboard.operation == .cut
                if wasCut {
                    clipboard = FileClipboardState()
                }
                reloadCurrentDirectory()
                activeTab.selectedIDs = Set(created)
                showToast(wasCut ? "Moved \(created.count) \(created.count == 1 ? "item" : "items")" : "Pasted \(created.count) \(created.count == 1 ? "item" : "items")")
            } catch {
                errorMessage = error.localizedDescription
            }
            return
        }

        // Fallback: check macOS system pasteboard for files copied from Finder
        if let urls = NSPasteboard.general.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            do {
                let created = try fs.paste(urls: urls, operation: .copy, into: directory)
                reloadCurrentDirectory()
                activeTab.selectedIDs = Set(created)
                showToast("Pasted \(created.count) \(created.count == 1 ? "item" : "items") from clipboard")
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func moveDroppedURLs(_ urls: [URL], into destinationFolder: URL) {
        let valid = urls.filter {
            $0.standardizedFileURL != destinationFolder.standardizedFileURL &&
            $0.deletingLastPathComponent().standardizedFileURL != destinationFolder.standardizedFileURL
        }
        guard !valid.isEmpty else { return }
        do {
            let moved = try fs.paste(urls: valid, operation: .cut, into: destinationFolder)
            reloadCurrentDirectory()
            showToast("Moved \(moved.count) \(moved.count == 1 ? "item" : "items") to \(destinationFolder.lastPathComponent)")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func createNewFolder() {
        do {
            let newURL = try fs.createFolder(named: "New Folder", in: currentURL)
            reloadCurrentDirectory()
            if let item = items.first(where: { $0.url == newURL }) {
                activeTab.selectedIDs = [item.id]
                beginRename(item: item)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func createNewFile(named defaultName: String, content: String = "") {
        do {
            let newURL = try fs.createFile(named: defaultName, content: content, in: currentURL)
            reloadCurrentDirectory()
            if let item = items.first(where: { $0.url == newURL }) {
                activeTab.selectedIDs = [item.id]
                beginRename(item: item)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func beginRenameSelected() {
        guard let item = primarySelectedItem else { return }
        beginRename(item: item)
    }

    func beginRename(item: FileItem) {
        renamingItem = item
        renameText = item.name
    }

    func commitRename() {
        guard let item = renamingItem else { return }
        let newName = renameText
        renamingItem = nil
        do {
            let renamedURL = try fs.rename(itemAt: item.url, to: newName)
            reloadCurrentDirectory()
            activeTab.selectedIDs = [renamedURL]
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func duplicateSelected() {
        let urls = selectedItems.map(\.url)
        guard !urls.isEmpty else { return }
        do {
            let created = try fs.duplicate(urls: urls)
            reloadCurrentDirectory()
            activeTab.selectedIDs = Set(created)
            showToast("Duplicated \(created.count) \(created.count == 1 ? "item" : "items")")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func moveSelectedToTrash() {
        let urls = selectedItems.map(\.url)
        guard !urls.isEmpty else { return }
        do {
            try fs.moveToTrash(urls: urls)
            activeTab.selectedIDs.removeAll()
            reloadCurrentDirectory()
            showToast("Moved \(urls.count) \(urls.count == 1 ? "item" : "items") to Trash")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func requestPermanentDeleteSelected() {
        let targets = selectedItems
        guard !targets.isEmpty else { return }
        pendingPermanentDelete = targets
    }

    func confirmPermanentDelete() {
        let urls = pendingPermanentDelete.map(\.url)
        pendingPermanentDelete = []
        guard !urls.isEmpty else { return }
        do {
            try fs.permanentlyDelete(urls: urls)
            activeTab.selectedIDs.removeAll()
            reloadCurrentDirectory()
            showToast("Permanently deleted \(urls.count) \(urls.count == 1 ? "item" : "items")")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func shareSelected(from view: NSView?) {
        let urls = selectedItems.map(\.url)
        guard !urls.isEmpty, let view else { return }
        let picker = NSSharingServicePicker(items: urls)
        picker.show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
    }

    func showToast(_ message: String) {
        statusToast = message
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(for: .seconds(2.8))
            if !Task.isCancelled {
                statusToast = nil
            }
        }
    }
}

// MARK: - Quick Look Helper

@MainActor
final class QuickLookCoordinator: NSObject, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    static let shared = QuickLookCoordinator()
    private var previewURL: URL?

    func preview(url: URL) {
        self.previewURL = url
        guard let panel = QLPreviewPanel.shared() else { return }
        if panel.isVisible {
            panel.reloadData()
        } else {
            panel.dataSource = self
            panel.delegate = self
            panel.makeKeyAndOrderFront(nil)
        }
    }

    nonisolated func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        MainActor.assumeIsolated { previewURL == nil ? 0 : 1 }
    }

    nonisolated func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! {
        MainActor.assumeIsolated { previewURL as NSURL? }
    }
}
