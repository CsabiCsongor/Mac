import SwiftUI
import AppKit

struct FileContentView: View {
    @Bindable var viewModel: ExplorerViewModel
    @FocusState private var isContentFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.items.isEmpty {
                emptyStateView
            } else {
                switch viewModel.viewMode {
                case .details:
                    detailsView
                case .largeIcons:
                    iconGridView(iconSize: 68, minColumnWidth: 112)
                case .mediumIcons:
                    iconGridView(iconSize: 44, minColumnWidth: 88)
                case .list:
                    compactListView
                case .tiles:
                    tilesView
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.regularMaterial.opacity(0.65))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75)
                }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .focusable()
        .focusEffectDisabled()
        .focused($isContentFocused)
        .onTapGesture {
            isContentFocused = true
            viewModel.clearSelection()
        }
        .onKeyPress { press in
            handleKeyPress(press)
        }
        .contextMenu {
            backgroundContextMenu
        }
        .dropDestination(for: URL.self) { droppedURLs, _ in
            viewModel.moveDroppedURLs(droppedURLs, into: viewModel.currentURL)
            return true
        }
        .onAppear {
            isContentFocused = true
        }
    }

    // MARK: - Windows-Like Keyboard Handling

    private func handleKeyPress(_ press: KeyPress) -> KeyPress.Result {
        guard !viewModel.isEditingAddressBar, viewModel.renamingItem == nil else {
            return .ignored
        }

        // Return / Enter -> Open selected item (Windows Explorer behavior!)
        if press.key == .return {
            viewModel.openSelectedItems()
            return .handled
        }

        // Backspace -> Go Up to parent folder (Windows Explorer behavior!)
        if press.key == .delete {
            if press.modifiers.contains(.command) {
                viewModel.moveSelectedToTrash()
            } else {
                viewModel.goUp()
            }
            return .handled
        }

        // Forward Delete -> Move to Trash (or Shift+Delete -> Permanent Delete)
        if press.key == .deleteForward {
            if press.modifiers.contains(.shift) {
                viewModel.requestPermanentDeleteSelected()
            } else {
                viewModel.moveSelectedToTrash()
            }
            return .handled
        }

        // Space -> macOS Quick Look
        if press.key == .space {
            viewModel.quickLookSelected()
            return .handled
        }

        // F2 -> Rename (Windows Explorer behavior!)
        if press.key == KeyEquivalent(Character(UnicodeScalar(NSF2FunctionKey)!)) {
            viewModel.beginRenameSelected()
            return .handled
        }

        // F5 -> Refresh (Windows Explorer behavior!)
        if press.key == KeyEquivalent(Character(UnicodeScalar(NSF5FunctionKey)!)) {
            viewModel.reloadCurrentDirectory()
            return .handled
        }

        // Up / Down arrow selection navigation
        if press.key == .downArrow {
            moveSelection(by: 1)
            return .handled
        }
        if press.key == .upArrow {
            moveSelection(by: -1)
            return .handled
        }

        return .ignored
    }

    private func moveSelection(by delta: Int) {
        guard !viewModel.items.isEmpty else { return }
        if let firstID = viewModel.activeTab.selectedIDs.first,
           let currentIndex = viewModel.items.firstIndex(where: { $0.id == firstID }) {
            let nextIndex = min(max(0, currentIndex + delta), viewModel.items.count - 1)
            viewModel.activeTab.selectedIDs = [viewModel.items[nextIndex].id]
        } else {
            viewModel.activeTab.selectedIDs = [viewModel.items[0].id]
        }
    }

    // MARK: - Details View (Default Windows Explorer Layout)

    private var detailsView: some View {
        VStack(spacing: 0) {
            // Sortable Column Header
            HStack(spacing: 8) {
                columnHeader(title: "Name", field: .name)
                    .frame(maxWidth: .infinity, alignment: .leading)
                columnHeader(title: "Date Modified", field: .dateModified)
                    .frame(width: 155, alignment: .leading)
                columnHeader(title: "Type", field: .type)
                    .frame(width: 135, alignment: .leading)
                columnHeader(title: "Size", field: .size)
                    .frame(width: 82, alignment: .trailing)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(0.04))

            Divider().opacity(0.45)

            ScrollView {
                LazyVStack(spacing: 1) {
                    ForEach(Array(viewModel.items.enumerated()), id: \.element.id) { index, item in
                        DetailsRowView(
                            item: item,
                            isSelected: viewModel.activeTab.selectedIDs.contains(item.id),
                            isCut: viewModel.clipboard.isCut(item.url),
                            isEvenRow: index % 2 == 1,
                            onSelect: { extending, range in
                                isContentFocused = true
                                viewModel.selectItem(item, extending: extending, range: range)
                            },
                            onOpen: { viewModel.openItem(item) },
                            onDropURLs: item.isFolder ? { urls in
                                viewModel.moveDroppedURLs(urls, into: item.url)
                            } : nil
                        )
                        .contextMenu { itemContextMenu(for: item) }
                    }
                }
                .padding(.vertical, 4)
                .padding(.horizontal, 6)
            }
        }
    }

    private func columnHeader(title: String, field: SortField) -> some View {
        Button {
            viewModel.setSort(field: field)
        } label: {
            HStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                if viewModel.sortField == field {
                    Image(systemName: viewModel.sortDirection == .ascending ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Color.accentColor)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Large / Medium Icons View

    private func iconGridView(iconSize: CGFloat, minColumnWidth: CGFloat) -> some View {
        let columns = [GridItem(.adaptive(minimum: minColumnWidth, maximum: minColumnWidth + 32), spacing: 10)]
        return ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(viewModel.items) { item in
                    IconGridItemView(
                        item: item,
                        iconSize: iconSize,
                        isSelected: viewModel.activeTab.selectedIDs.contains(item.id),
                        isCut: viewModel.clipboard.isCut(item.url),
                        onSelect: { extending, range in
                            isContentFocused = true
                            viewModel.selectItem(item, extending: extending, range: range)
                        },
                        onOpen: { viewModel.openItem(item) },
                        onDropURLs: item.isFolder ? { urls in
                            viewModel.moveDroppedURLs(urls, into: item.url)
                        } : nil
                    )
                    .contextMenu { itemContextMenu(for: item) }
                }
            }
            .padding(14)
        }
    }

    // MARK: - Compact List View

    private var compactListView: some View {
        let columns = [GridItem(.adaptive(minimum: 220, maximum: 280), spacing: 6)]
        return ScrollView {
            LazyVGrid(columns: columns, spacing: 4) {
                ForEach(viewModel.items) { item in
                    CompactListItemView(
                        item: item,
                        isSelected: viewModel.activeTab.selectedIDs.contains(item.id),
                        isCut: viewModel.clipboard.isCut(item.url),
                        onSelect: { extending, range in
                            isContentFocused = true
                            viewModel.selectItem(item, extending: extending, range: range)
                        },
                        onOpen: { viewModel.openItem(item) }
                    )
                    .contextMenu { itemContextMenu(for: item) }
                }
            }
            .padding(10)
        }
    }

    // MARK: - Tiles View (Windows Explorer Tiles)

    private var tilesView: some View {
        let columns = [GridItem(.adaptive(minimum: 230, maximum: 290), spacing: 10)]
        return ScrollView {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(viewModel.items) { item in
                    TileItemView(
                        item: item,
                        isSelected: viewModel.activeTab.selectedIDs.contains(item.id),
                        isCut: viewModel.clipboard.isCut(item.url),
                        onSelect: { extending, range in
                            isContentFocused = true
                            viewModel.selectItem(item, extending: extending, range: range)
                        },
                        onOpen: { viewModel.openItem(item) },
                        onDropURLs: item.isFolder ? { urls in
                            viewModel.moveDroppedURLs(urls, into: item.url)
                        } : nil
                    )
                    .contextMenu { itemContextMenu(for: item) }
                }
            }
            .padding(14)
        }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 10) {
            Image(systemName: viewModel.activeTab.searchText.isEmpty ? "folder" : "magnifyingglass")
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(.tertiary)
            Text(viewModel.activeTab.searchText.isEmpty ? "This folder is empty" : "No items match \"\(viewModel.activeTab.searchText)\"")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Windows-Style Context Menus

    @ViewBuilder
    private func itemContextMenu(for item: FileItem) -> some View {
        let targets = viewModel.activeTab.selectedIDs.contains(item.id)
            ? viewModel.selectedItems
            : [item]

        Button {
            if targets.count == 1 {
                viewModel.openItem(item)
            } else {
                viewModel.openSelectedItems()
            }
        } label: {
            Label("Open", systemImage: "arrow.up.forward.app")
        }

        if item.isFolder {
            Button {
                viewModel.addNewTab(at: item.url)
            } label: {
                Label("Open in New Tab", systemImage: "plus.rectangle.on.folder")
            }
        }

        Button {
            viewModel.activeTab.selectedIDs = [item.id]
            viewModel.quickLookSelected()
        } label: {
            Label("Quick Look", systemImage: "eye")
        }

        Divider()

        Button {
            viewModel.activeTab.selectedIDs = Set(targets.map(\.id))
            viewModel.cutSelected()
        } label: {
            Label("Cut", systemImage: "scissors")
        }

        Button {
            viewModel.activeTab.selectedIDs = Set(targets.map(\.id))
            viewModel.copySelected()
        } label: {
            Label("Copy", systemImage: "doc.on.doc")
        }

        if item.isFolder && !viewModel.clipboard.isEmpty {
            Button {
                viewModel.paste(into: item.url)
            } label: {
                Label("Paste into \"\(item.name)\"", systemImage: "doc.on.clipboard")
            }
        }

        Button {
            viewModel.activeTab.selectedIDs = Set(targets.map(\.id))
            viewModel.duplicateSelected()
        } label: {
            Label("Duplicate", systemImage: "plus.square.on.square")
        }

        Divider()

        Button {
            viewModel.beginRename(item: item)
        } label: {
            Label("Rename", systemImage: "pencil")
        }

        Button {
            viewModel.copyPathsToPasteboard(targets.map(\.url))
        } label: {
            Label("Copy as Path", systemImage: "link")
        }

        Button {
            viewModel.revealInFinder(targets.map(\.url))
        } label: {
            Label("Show in Finder", systemImage: "macwindow")
        }

        if item.isFolder {
            Button {
                viewModel.openInTerminal(at: item.url)
            } label: {
                Label("Open in Terminal", systemImage: "terminal")
            }
        }

        Divider()

        Button(role: .destructive) {
            viewModel.activeTab.selectedIDs = Set(targets.map(\.id))
            viewModel.moveSelectedToTrash()
        } label: {
            Label("Move to Trash", systemImage: "trash")
        }

        Button(role: .destructive) {
            viewModel.activeTab.selectedIDs = Set(targets.map(\.id))
            viewModel.requestPermanentDeleteSelected()
        } label: {
            Label("Delete Permanently…", systemImage: "trash.slash")
        }
    }

    @ViewBuilder
    private var backgroundContextMenu: some View {
        Menu("New") {
            Button("Folder") { viewModel.createNewFolder() }
            Divider()
            Button("Text Document (.txt)") { viewModel.createNewFile(named: "New Text Document.txt") }
            Button("Markdown Document (.md)") { viewModel.createNewFile(named: "Notes.md", content: "# Notes\n\n") }
            Button("Shell Script (.sh)") { viewModel.createNewFile(named: "script.sh", content: "#!/bin/zsh\n\n") }
        }

        if !viewModel.clipboard.isEmpty {
            Button("Paste") { viewModel.pasteIntoCurrentDirectory() }
        }

        Divider()

        Button("Refresh") { viewModel.reloadCurrentDirectory() }
        Button("Select All") { viewModel.selectAll() }

        Divider()

        Menu("Sort By") {
            ForEach(SortField.allCases) { field in
                Button(field.rawValue) { viewModel.setSort(field: field) }
            }
        }

        Menu("View") {
            ForEach(ViewMode.allCases) { mode in
                Button(mode.rawValue) { viewModel.viewMode = mode }
            }
        }

        Divider()

        Button(viewModel.showHiddenFiles ? "Hide Hidden Files" : "Show Hidden Files") {
            viewModel.toggleHiddenFiles()
        }
        Button("Open in Terminal") { viewModel.openInTerminal() }
        Button("Copy Folder Path") { viewModel.copyPathsToPasteboard([viewModel.currentURL]) }
    }
}

// MARK: - Item Cell Views

private struct DetailsRowView: View {
    let item: FileItem
    let isSelected: Bool
    let isCut: Bool
    let isEvenRow: Bool
    let onSelect: (_ extending: Bool, _ range: Bool) -> Void
    let onOpen: () -> Void
    let onDropURLs: (([URL]) -> Void)?

    @ViewState private var isHovered = false
    @ViewState private var isDropTargeted = false

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(nsImage: FileIconCache.shared.icon(for: item.url, size: 20))
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 20, height: 20)

                Text(item.name)
                    .font(.system(size: 13))
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(item.formattedModifiedDate)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(width: 155, alignment: .leading)
                .lineLimit(1)

            Text(item.typeDescription)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(width: 135, alignment: .leading)
                .lineLimit(1)

            Text(item.formattedSize)
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 82, alignment: .trailing)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .opacity(isCut ? 0.45 : (item.isHidden ? 0.65 : 1.0))
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(rowBackground)
        }
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2) { onOpen() }
        .onTapGesture(count: 1) {
            let flags = NSEvent.modifierFlags
            onSelect(flags.contains(.command), flags.contains(.shift))
        }
        .draggable(item.url)
        .dropDestination(for: URL.self) { items, _ in
            guard let onDropURLs else { return false }
            onDropURLs(items)
            return true
        } isTargeted: { targeted in
            isDropTargeted = onDropURLs != nil && targeted
        }
    }

    private var rowBackground: Color {
        if isDropTargeted { return Color.accentColor.opacity(0.32) }
        if isSelected { return Color.accentColor.opacity(0.22) }
        if isHovered { return Color.primary.opacity(0.06) }
        return isEvenRow ? Color.primary.opacity(0.02) : Color.clear
    }
}

private struct IconGridItemView: View {
    let item: FileItem
    let iconSize: CGFloat
    let isSelected: Bool
    let isCut: Bool
    let onSelect: (_ extending: Bool, _ range: Bool) -> Void
    let onOpen: () -> Void
    let onDropURLs: (([URL]) -> Void)?

    @ViewState private var isHovered = false
    @ViewState private var isDropTargeted = false

    var body: some View {
        VStack(spacing: 6) {
            Group {
                if item.isImage, let thumb = FileIconCache.shared.thumbnail(for: item, maxPixelSize: iconSize * 2) {
                    Image(nsImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                } else {
                    Image(nsImage: FileIconCache.shared.icon(for: item.url, size: iconSize))
                        .resizable()
                        .interpolation(.high)
                }
            }
            .frame(width: iconSize, height: iconSize)

            Text(item.name)
                .font(.system(size: 12))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .truncationMode(.middle)
                .frame(height: 30, alignment: .top)
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .opacity(isCut ? 0.45 : (item.isHidden ? 0.65 : 1.0))
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    isDropTargeted ? Color.accentColor.opacity(0.32) :
                    isSelected ? Color.accentColor.opacity(0.22) :
                    isHovered ? Color.primary.opacity(0.06) : Color.clear
                )
        }
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2) { onOpen() }
        .onTapGesture(count: 1) {
            let flags = NSEvent.modifierFlags
            onSelect(flags.contains(.command), flags.contains(.shift))
        }
        .draggable(item.url)
        .dropDestination(for: URL.self) { items, _ in
            guard let onDropURLs else { return false }
            onDropURLs(items)
            return true
        } isTargeted: { targeted in
            isDropTargeted = onDropURLs != nil && targeted
        }
    }
}

private struct CompactListItemView: View {
    let item: FileItem
    let isSelected: Bool
    let isCut: Bool
    let onSelect: (_ extending: Bool, _ range: Bool) -> Void
    let onOpen: () -> Void

    @ViewState private var isHovered = false

    var body: some View {
        HStack(spacing: 8) {
            Image(nsImage: FileIconCache.shared.icon(for: item.url, size: 18))
                .resizable()
                .frame(width: 18, height: 18)

            Text(item.name)
                .font(.system(size: 12.5))
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .opacity(isCut ? 0.45 : (item.isHidden ? 0.65 : 1.0))
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    isSelected ? Color.accentColor.opacity(0.22) :
                    isHovered ? Color.primary.opacity(0.06) : Color.clear
                )
        }
        .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2) { onOpen() }
        .onTapGesture(count: 1) {
            let flags = NSEvent.modifierFlags
            onSelect(flags.contains(.command), flags.contains(.shift))
        }
        .draggable(item.url)
    }
}

private struct TileItemView: View {
    let item: FileItem
    let isSelected: Bool
    let isCut: Bool
    let onSelect: (_ extending: Bool, _ range: Bool) -> Void
    let onOpen: () -> Void
    let onDropURLs: (([URL]) -> Void)?

    @ViewState private var isHovered = false
    @ViewState private var isDropTargeted = false

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: FileIconCache.shared.icon(for: item.url, size: 42))
                .resizable()
                .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(item.typeDescription)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if !item.formattedSize.isEmpty {
                    Text(item.formattedSize)
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer()
        }
        .padding(10)
        .opacity(isCut ? 0.45 : (item.isHidden ? 0.65 : 1.0))
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(
                    isDropTargeted ? Color.accentColor.opacity(0.32) :
                    isSelected ? Color.accentColor.opacity(0.22) :
                    isHovered ? Color.primary.opacity(0.06) : Color.primary.opacity(0.025)
                )
        }
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2) { onOpen() }
        .onTapGesture(count: 1) {
            let flags = NSEvent.modifierFlags
            onSelect(flags.contains(.command), flags.contains(.shift))
        }
        .draggable(item.url)
        .dropDestination(for: URL.self) { items, _ in
            guard let onDropURLs else { return false }
            onDropURLs(items)
            return true
        } isTargeted: { targeted in
            isDropTargeted = onDropURLs != nil && targeted
        }
    }
}
