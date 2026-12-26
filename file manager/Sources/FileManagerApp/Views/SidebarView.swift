import SwiftUI
import UniformTypeIdentifiers

struct SidebarView: View {
    @Bindable var viewModel: ExplorerViewModel

    @ViewState private var expandedQuickAccess = true
    @ViewState private var expandedThisMac = true

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // Quick Access (Windows Explorer style)
                DisclosureGroup(isExpanded: $expandedQuickAccess) {
                    VStack(spacing: 2) {
                        ForEach(viewModel.quickAccess) { item in
                            SidebarRowButton(
                                title: item.title,
                                symbolName: item.symbolName,
                                isSelected: viewModel.currentURL.standardizedFileURL == item.url.standardizedFileURL,
                                onSelect: { viewModel.navigate(to: item.url) },
                                onDropURLs: { urls in
                                    viewModel.moveDroppedURLs(urls, into: item.url)
                                }
                            )
                        }
                    }
                    .padding(.top, 4)
                } label: {
                    Text("Quick Access")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                }

                Divider().opacity(0.4)

                // This Mac — Volumes with capacity bars + expandable folder tree
                DisclosureGroup(isExpanded: $expandedThisMac) {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(viewModel.volumes) { volume in
                            VolumeSidebarRow(
                                volume: volume,
                                isSelected: viewModel.currentURL.standardizedFileURL == volume.url.standardizedFileURL,
                                onSelect: { viewModel.navigate(to: volume.url) }
                            )
                        }

                        Divider().opacity(0.3).padding(.vertical, 4)

                        // Expandable folder tree rooted at User Home (classic Windows navigation tree)
                        FolderTreeRowView(
                            url: FileManager.default.homeDirectoryForCurrentUser,
                            title: FileManager.default.homeDirectoryForCurrentUser.lastPathComponent,
                            depth: 0,
                            viewModel: viewModel
                        )
                    }
                    .padding(.top, 4)
                } label: {
                    Text("This Mac")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                }
            }
            .padding(12)
        }
        .frame(minWidth: 200, idealWidth: 230, maxWidth: 280)
        .liquidGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct SidebarRowButton: View {
    let title: String
    let symbolName: String
    let isSelected: Bool
    let onSelect: () -> Void
    let onDropURLs: ([URL]) -> Void

    @ViewState private var isHovered = false
    @ViewState private var isTargeted = false

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 8) {
                Image(systemName: symbolName)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .frame(width: 18)

                Text(title)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .lineLimit(1)

                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        isTargeted ? Color.accentColor.opacity(0.28) :
                        isSelected ? Color.accentColor.opacity(0.16) :
                        isHovered ? Color.primary.opacity(0.06) : Color.clear
                    )
            }
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .dropDestination(for: URL.self) { items, _ in
            onDropURLs(items)
            return true
        } isTargeted: { targeted in
            isTargeted = targeted
        }
    }
}

private struct VolumeSidebarRow: View {
    let volume: VolumeInfo
    let isSelected: Bool
    let onSelect: () -> Void

    @ViewState private var isHovered = false

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Image(systemName: volume.isRemovable ? "externaldrive.fill" : "internaldrive.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                        .frame(width: 18)

                    Text(volume.name)
                        .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                        .lineLimit(1)

                    Spacer()
                }

                if volume.totalCapacity > 0 {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.primary.opacity(0.10))
                            Capsule()
                                .fill(volume.usedFraction > 0.88 ? Color.red.opacity(0.8) : Color.accentColor.opacity(0.85))
                                .frame(width: max(4, geo.size.width * volume.usedFraction))
                        }
                    }
                    .frame(height: 4)
                    .padding(.leading, 26)

                    Text(volume.capacitySummary)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 26)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(
                        isSelected ? Color.accentColor.opacity(0.16) :
                        isHovered ? Color.primary.opacity(0.06) : Color.clear
                    )
            }
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

private struct FolderTreeRowView: View {
    let url: URL
    let title: String
    let depth: Int
    @Bindable var viewModel: ExplorerViewModel

    @ViewState private var isExpanded = false
    @ViewState private var children: [URL]? = nil
    @ViewState private var isHovered = false

    private var isSelected: Bool {
        viewModel.currentURL.standardizedFileURL == url.standardizedFileURL
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                Button {
                    toggleExpand()
                } label: {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 14, height: 18)
                }
                .buttonStyle(.plain)

                Button {
                    viewModel.navigate(to: url)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isExpanded ? "folder.fill" : "folder")
                            .font(.system(size: 12))
                            .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                        Text(title)
                            .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                            .lineLimit(1)
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.leading, CGFloat(depth) * 12 + 4)
            .padding(.trailing, 6)
            .padding(.vertical, 4)
            .background {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(
                        isSelected ? Color.accentColor.opacity(0.16) :
                        isHovered ? Color.primary.opacity(0.05) : Color.clear
                    )
            }
            .onHover { isHovered = $0 }

            if isExpanded, let children {
                ForEach(children.prefix(40), id: \.self) { childURL in
                    FolderTreeRowView(
                        url: childURL,
                        title: childURL.lastPathComponent,
                        depth: depth + 1,
                        viewModel: viewModel
                    )
                }
            }
        }
    }

    private func toggleExpand() {
        if !isExpanded && children == nil {
            children = FileSystemService.shared.subdirectories(at: url, showHidden: viewModel.showHiddenFiles)
        }
        withAnimation(.snappy(duration: 0.18)) {
            isExpanded.toggle()
        }
    }
}
