import SwiftUI

struct CommandBarView: View {
    @Bindable var viewModel: ExplorerViewModel

    private var hasSelection: Bool {
        !viewModel.selectedItems.isEmpty
    }

    private var canPaste: Bool {
        !viewModel.clipboard.isEmpty ||
        (NSPasteboard.general.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]))
    }

    var body: some View {
        HStack(spacing: 8) {
            // Left group: Sidebar toggle + New menu
            HStack(spacing: 4) {
                GlassIconButton(
                    systemName: "sidebar.left",
                    helpText: "Toggle Navigation Pane",
                    active: viewModel.showSidebar,
                    action: { withAnimation(.snappy) { viewModel.showSidebar.toggle() } }
                )

                Menu {
                    Button {
                        viewModel.createNewFolder()
                    } label: {
                        Label("Folder", systemImage: "folder.badge.plus")
                    }
                    Divider()
                    Button {
                        viewModel.createNewFile(named: "New Text Document.txt")
                    } label: {
                        Label("Text Document (.txt)", systemImage: "doc.text")
                    }
                    Button {
                        viewModel.createNewFile(named: "Notes.md", content: "# Notes\n\n")
                    } label: {
                        Label("Markdown Document (.md)", systemImage: "doc.richtext")
                    }
                    Button {
                        viewModel.createNewFile(named: "script.sh", content: "#!/bin/zsh\n\n")
                    } label: {
                        Label("Shell Script (.sh)", systemImage: "terminal")
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(Color.accentColor)
                        Text("New")
                            .font(.system(size: 12.5, weight: .medium))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .liquidGlass(in: Capsule())

            // Center-left group: Windows Explorer File Actions (Cut, Copy, Paste, Rename, Delete, Quick Look)
            HStack(spacing: 2) {
                GlassIconButton(
                    systemName: "scissors",
                    helpText: "Cut (⌘X)",
                    disabled: !hasSelection,
                    action: { viewModel.cutSelected() }
                )
                GlassIconButton(
                    systemName: "doc.on.doc",
                    helpText: "Copy (⌘C)",
                    disabled: !hasSelection,
                    action: { viewModel.copySelected() }
                )
                GlassIconButton(
                    systemName: "doc.on.clipboard",
                    helpText: "Paste (⌘V)",
                    disabled: !canPaste,
                    action: { viewModel.pasteIntoCurrentDirectory() }
                )
                Divider()
                    .frame(height: 16)
                    .padding(.horizontal, 4)
                GlassIconButton(
                    systemName: "pencil.line",
                    helpText: "Rename (F2)",
                    disabled: viewModel.selectedItems.count != 1,
                    action: { viewModel.beginRenameSelected() }
                )
                GlassIconButton(
                    systemName: "trash",
                    helpText: "Move to Trash (Delete)",
                    disabled: !hasSelection,
                    action: { viewModel.moveSelectedToTrash() }
                )
                Divider()
                    .frame(height: 16)
                    .padding(.horizontal, 4)
                GlassIconButton(
                    systemName: "eye",
                    helpText: "Quick Look (Space)",
                    disabled: viewModel.selectedItems.count != 1,
                    action: { viewModel.quickLookSelected() }
                )
                GlassIconButton(
                    systemName: "terminal",
                    helpText: "Open in Terminal",
                    action: { viewModel.openInTerminal() }
                )
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .liquidGlass(in: Capsule())

            Spacer()

            // Right group: Sort, View Mode, Hidden Files, Details Pane
            HStack(spacing: 4) {
                Menu {
                    ForEach(SortField.allCases) { field in
                        Button {
                            viewModel.setSort(field: field)
                        } label: {
                            HStack {
                                Text(field.rawValue)
                                if viewModel.sortField == field {
                                    Image(systemName: viewModel.sortDirection == .ascending ? "chevron.up" : "chevron.down")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 12))
                        Text("Sort")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Menu {
                    ForEach(ViewMode.allCases) { mode in
                        Button {
                            viewModel.viewMode = mode
                        } label: {
                            Label(
                                mode.rawValue,
                                systemImage: viewModel.viewMode == mode ? "checkmark" : mode.symbolName
                            )
                        }
                    }
                    Divider()
                    Toggle("Show Hidden Files", isOn: Binding(
                        get: { viewModel.showHiddenFiles },
                        set: { _ in viewModel.toggleHiddenFiles() }
                    ))
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: viewModel.viewMode.symbolName)
                            .font(.system(size: 12))
                        Text("View")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Divider()
                    .frame(height: 16)
                    .padding(.horizontal, 2)

                GlassIconButton(
                    systemName: "sidebar.right",
                    helpText: "Toggle Details & Preview Pane",
                    active: viewModel.showDetailsPane,
                    action: { withAnimation(.snappy) { viewModel.showDetailsPane.toggle() } }
                )
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .liquidGlass(in: Capsule())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }
}
