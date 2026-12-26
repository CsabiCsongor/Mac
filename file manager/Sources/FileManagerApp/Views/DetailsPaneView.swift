import SwiftUI

struct DetailsPaneView: View {
    @Bindable var viewModel: ExplorerViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if viewModel.selectedItems.isEmpty {
                    folderOverview
                } else if viewModel.selectedItems.count == 1, let item = viewModel.primarySelectedItem {
                    singleItemDetails(item)
                } else {
                    multiSelectionDetails
                }
            }
            .padding(14)
        }
        .frame(minWidth: 230, idealWidth: 265, maxWidth: 320)
        .liquidGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var folderOverview: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Spacer()
                Image(nsImage: FileIconCache.shared.icon(for: viewModel.currentURL, size: 72))
                    .resizable()
                    .frame(width: 72, height: 72)
                Spacer()
            }
            .padding(.top, 8)

            Text(viewModel.activeTab.title)
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(2)

            Text("Current Folder")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)

            Divider().opacity(0.4)

            detailRow(label: "Items", value: "\(viewModel.items.count)")
            detailRow(label: "Location", value: viewModel.currentURL.path)
        }
    }

    private func singleItemDetails(_ item: FileItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Preview header (image preview, text snippet, or crisp large icon)
            previewArea(for: item)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.system(size: 14.5, weight: .semibold))
                    .textSelection(.enabled)
                Text(item.typeDescription)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            // Quick Actions
            HStack(spacing: 6) {
                Button {
                    viewModel.openItem(item)
                } label: {
                    Label("Open", systemImage: "arrow.up.forward.app")
                        .font(.system(size: 11.5, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.plain)
                .liquidGlass(in: Capsule(), interactive: true, tint: Color.accentColor.opacity(0.25))

                Button {
                    viewModel.quickLookSelected()
                } label: {
                    Label("Preview", systemImage: "eye")
                        .font(.system(size: 11.5, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.plain)
                .liquidGlass(in: Capsule(), interactive: true)
            }

            Divider().opacity(0.4)

            VStack(alignment: .leading, spacing: 8) {
                if !item.isFolder {
                    detailRow(label: "Size", value: item.formattedSize)
                }
                detailRow(label: "Modified", value: item.formattedModifiedDate)
                detailRow(label: "Created", value: item.formattedCreatedDate)
                if !item.fileExtension.isEmpty {
                    detailRow(label: "Extension", value: ".\(item.fileExtension)")
                }
                detailRow(label: "Path", value: item.url.path)
            }

            Divider().opacity(0.4)

            HStack(spacing: 8) {
                Button {
                    viewModel.copyPathsToPasteboard([item.url])
                } label: {
                    Label("Copy Path", systemImage: "doc.on.doc")
                        .font(.system(size: 11.5))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)

                Spacer()

                Button {
                    viewModel.revealInFinder([item.url])
                } label: {
                    Label("Finder", systemImage: "macwindow")
                        .font(.system(size: 11.5))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func previewArea(for item: FileItem) -> some View {
        if item.isImage, let img = FileIconCache.shared.thumbnail(for: item, maxPixelSize: 400) {
            Image(nsImage: img)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: 165)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.2), lineWidth: 0.75)
                }
        } else if item.isTextLike, let snippet = textPreviewSnippet(for: item.url) {
            Text(snippet)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: 135, alignment: .topLeading)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )
                .clipped()
        } else {
            HStack {
                Spacer()
                Image(nsImage: FileIconCache.shared.icon(for: item.url, size: 78))
                    .resizable()
                    .frame(width: 78, height: 78)
                Spacer()
            }
            .padding(.vertical, 10)
        }
    }

    private var multiSelectionDetails: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Spacer()
                Image(systemName: "doc.on.doc.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(Color.accentColor.opacity(0.8))
                Spacer()
            }
            .padding(.top, 12)

            Text("\(viewModel.selectedItems.count) items selected")
                .font(.system(size: 15, weight: .semibold))

            Divider().opacity(0.4)

            let folderCount = viewModel.selectedItems.filter(\.isFolder).count
            let fileCount = viewModel.selectedItems.count - folderCount
            detailRow(label: "Folders", value: "\(folderCount)")
            detailRow(label: "Files", value: "\(fileCount)")
            detailRow(
                label: "Total Size",
                value: ByteCountFormatter.string(fromByteCount: viewModel.totalSelectedSize, countStyle: .file)
            )
        }
    }

    private func detailRow(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.tertiary)
                .textCase(.uppercase)
            Text(value)
                .font(.system(size: 12))
                .foregroundStyle(.primary)
                .textSelection(.enabled)
                .lineLimit(3)
        }
    }

    private func textPreviewSnippet(for url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: 1024),
              let text = String(data: data, encoding: .utf8),
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return text
    }
}
