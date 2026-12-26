import SwiftUI

struct NavigationBarView: View {
    @Bindable var viewModel: ExplorerViewModel
    @FocusState private var addressFieldFocused: Bool

    var body: some View {
        HStack(spacing: 10) {
            // Navigation controls (Windows Explorer style: Back, Forward, Up, Refresh)
            HStack(spacing: 2) {
                GlassIconButton(
                    systemName: "chevron.left",
                    helpText: "Back (⌘[)",
                    disabled: !viewModel.activeTab.canGoBack,
                    action: { viewModel.goBack() }
                )
                GlassIconButton(
                    systemName: "chevron.right",
                    helpText: "Forward (⌘])",
                    disabled: !viewModel.activeTab.canGoForward,
                    action: { viewModel.goForward() }
                )
                GlassIconButton(
                    systemName: "arrow.up",
                    helpText: "Up to parent folder (Backspace / ⌘↑)",
                    disabled: !viewModel.activeTab.canGoUp,
                    action: { viewModel.goUp() }
                )
                GlassIconButton(
                    systemName: "arrow.clockwise",
                    helpText: "Refresh (F5 / ⌘R)",
                    action: { viewModel.reloadCurrentDirectory() }
                )
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .liquidGlass(in: Capsule())

            // Address Bar (Clickable Breadcrumbs + Editable Path on click or ⌘L)
            addressBar
                .frame(maxWidth: .infinity)

            // Search Box (Windows Explorer top-right inline search)
            searchBar
                .frame(width: 230)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .onChange(of: viewModel.isEditingAddressBar) { _, editing in
            if editing {
                addressFieldFocused = true
            }
        }
    }

    @ViewBuilder
    private var addressBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "folder")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)

            if viewModel.isEditingAddressBar {
                TextField("Enter a path (e.g. ~/Documents)", text: $viewModel.addressBarText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .focused($addressFieldFocused)
                    .onSubmit {
                        viewModel.commitAddressBar()
                    }
                    .onExitCommand {
                        viewModel.isEditingAddressBar = false
                        viewModel.addressBarText = viewModel.currentURL.path
                    }

                Button {
                    viewModel.commitAddressBar()
                } label: {
                    Image(systemName: "arrow.right.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(Color.accentColor)
                }
                .buttonStyle(.plain)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 2) {
                        ForEach(Array(viewModel.breadcrumbComponents.enumerated()), id: \.offset) { idx, crumb in
                            if idx > 0 {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            Button {
                                viewModel.navigate(to: crumb.url)
                            } label: {
                                Text(crumb.title)
                                    .font(.system(size: 12.5, weight: idx == viewModel.breadcrumbComponents.count - 1 ? .semibold : .regular))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                                            .fill(Color.primary.opacity(0.001))
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture {
                    viewModel.beginEditingAddressBar()
                }

                Button {
                    viewModel.beginEditingAddressBar()
                } label: {
                    Image(systemName: "pencil")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help("Edit path (⌘L)")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .liquidGlass(in: Capsule())
    }

    @ViewBuilder
    private var searchBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

            TextField("Search \(viewModel.activeTab.title)", text: Binding(
                get: { viewModel.activeTab.searchText },
                set: { newValue in
                    viewModel.activeTab.searchText = newValue
                    viewModel.reloadCurrentDirectory()
                }
            ))
            .textFieldStyle(.plain)
            .font(.system(size: 12.5))

            if !viewModel.activeTab.searchText.isEmpty {
                Button {
                    viewModel.activeTab.searchRecursive.toggle()
                    viewModel.reloadCurrentDirectory()
                } label: {
                    Image(systemName: viewModel.activeTab.searchRecursive ? "folder.badge.questionmark" : "folder")
                        .font(.system(size: 11))
                        .foregroundStyle(viewModel.activeTab.searchRecursive ? Color.accentColor : Color.secondary)
                }
                .buttonStyle(.plain)
                .help(viewModel.activeTab.searchRecursive ? "Searching subfolders" : "Search current folder only (click for subfolders)")

                Button {
                    viewModel.activeTab.searchText = ""
                    viewModel.reloadCurrentDirectory()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .liquidGlass(in: Capsule())
    }
}
