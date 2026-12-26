import SwiftUI

struct StatusBarView: View {
    @Bindable var viewModel: ExplorerViewModel

    var body: some View {
        HStack(spacing: 12) {
            // Item count (Windows Explorer bottom-left)
            Text("\(viewModel.items.count) \(viewModel.items.count == 1 ? "item" : "items")")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)

            if !viewModel.selectedItems.isEmpty {
                Divider().frame(height: 12)
                let sizeText = viewModel.totalSelectedSize > 0
                    ? " (\(ByteCountFormatter.string(fromByteCount: viewModel.totalSelectedSize, countStyle: .file)))"
                    : ""
                Text("\(viewModel.selectedItems.count) selected\(sizeText)")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.primary)
            }

            if !viewModel.clipboard.isEmpty {
                Divider().frame(height: 12)
                HStack(spacing: 4) {
                    Image(systemName: viewModel.clipboard.operation == .cut ? "scissors" : "doc.on.doc")
                        .font(.system(size: 10))
                    Text(
                        viewModel.clipboard.operation == .cut
                            ? "\(viewModel.clipboard.urls.count) ready to move"
                            : "\(viewModel.clipboard.urls.count) copied"
                    )
                    .font(.system(size: 11.5))
                }
                .foregroundStyle(Color.accentColor)
            }

            if let toast = viewModel.statusToast {
                Divider().frame(height: 12)
                Text(toast)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.primary)
                    .transition(.opacity)
            }

            Spacer()

            // Quick View Switcher (Windows Explorer bottom-right Details / Large Icons toggle)
            HStack(spacing: 4) {
                GlassIconButton(
                    systemName: "list.bullet.rectangle",
                    helpText: "Details View",
                    active: viewModel.viewMode == .details,
                    action: { viewModel.viewMode = .details }
                )
                GlassIconButton(
                    systemName: "square.grid.2x2",
                    helpText: "Large Icons View",
                    active: viewModel.viewMode == .largeIcons,
                    action: { viewModel.viewMode = .largeIcons }
                )
                GlassIconButton(
                    systemName: "rectangle.grid.2x2",
                    helpText: "Tiles View",
                    active: viewModel.viewMode == .tiles,
                    action: { viewModel.viewMode = .tiles }
                )
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
        .liquidGlass(in: Capsule())
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }
}
