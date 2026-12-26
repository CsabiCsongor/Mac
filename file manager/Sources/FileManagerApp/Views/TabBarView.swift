import SwiftUI

struct TabBarView: View {
    @Bindable var viewModel: ExplorerViewModel

    var body: some View {
        HStack(spacing: 6) {
            // Reserve space for native macOS traffic light window buttons
            Color.clear
                .frame(width: 68, height: 1)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(viewModel.tabs) { tab in
                        TabPillView(
                            title: tab.title,
                            isActive: tab.id == viewModel.activeTabID,
                            canClose: viewModel.tabs.count > 1,
                            onSelect: { viewModel.selectTab(tab.id) },
                            onClose: { viewModel.closeTab(tab.id) }
                        )
                    }
                }
                .padding(.vertical, 2)
            }

            Button {
                viewModel.addNewTab()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
            .liquidGlass(in: Circle(), interactive: true)
            .help("New Tab (⌘T)")

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }
}

private struct TabPillView: View {
    let title: String
    let isActive: Bool
    let canClose: Bool
    let onSelect: () -> Void
    let onClose: () -> Void

    @ViewState private var isHovered = false

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "folder.fill")
                .font(.system(size: 11))
                .foregroundStyle(isActive ? Color.accentColor : Color.secondary)

            Text(title)
                .font(.system(size: 12, weight: isActive ? .semibold : .regular))
                .lineLimit(1)
                .frame(maxWidth: 150, alignment: .leading)

            if canClose {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 16, height: 16)
                        .background(
                            Circle().fill(isHovered ? Color.primary.opacity(0.10) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .opacity(isHovered || isActive ? 1 : 0.45)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .contentShape(Capsule())
        .onTapGesture(perform: onSelect)
        .liquidGlass(
            in: Capsule(),
            interactive: true,
            tint: isActive ? Color.accentColor.opacity(0.22) : nil
        )
        .opacity(isActive ? 1.0 : (isHovered ? 0.92 : 0.72))
        .onHover { isHovered = $0 }
    }
}
