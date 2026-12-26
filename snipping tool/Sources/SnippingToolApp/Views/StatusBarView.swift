import SwiftUI

/// Bottom Liquid Glass status bar showing save state, dimensions, auto-copy toggle, format, and zoom controls.
struct StatusBarView: View {
    @Bindable var viewModel: SnipViewModel

    var body: some View {
        HStack(spacing: 12) {
            // Left: Explicit save state indicator
            HStack(spacing: 7) {
                Circle()
                    .fill(statusDotColor)
                    .frame(width: 7, height: 7)

                Text(statusText)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Divider()
                .frame(height: 12)

            // Image pixel dimensions
            Text(viewModel.imageDimensionsText)
                .font(.system(size: 11.5))
                .monospacedDigit()
                .foregroundStyle(.secondary)

            if !viewModel.annotations.isEmpty {
                Text("• \(viewModel.annotations.count) \(viewModel.annotations.count == 1 ? "stroke" : "strokes")")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Auto-copy toggle (mirrors Windows Snipping Tool behavior without saving to disk)
            Toggle(isOn: $viewModel.autoCopyToClipboard) {
                Text("Auto-copy")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            .toggleStyle(.checkbox)
            .controlSize(.small)
            .help("Automatically copy new snips to the clipboard (never saves to disk)")

            Divider()
                .frame(height: 12)

            // Default Save Format picker
            Menu {
                ForEach(ExportFormat.allCases) { format in
                    Button {
                        viewModel.exportFormat = format
                    } label: {
                        if viewModel.exportFormat == format {
                            Label(format.rawValue, systemImage: "checkmark")
                        } else {
                            Text(format.rawValue)
                        }
                    }
                }
            } label: {
                Text(viewModel.exportFormat.rawValue)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Default Save Format")

            Divider()
                .frame(height: 12)

            // Zoom Controls
            HStack(spacing: 2) {
                GlassIconButton(
                    systemName: "minus.magnifyingglass",
                    helpText: "Zoom Out (⌘-)",
                    disabled: !viewModel.hasSnip
                ) {
                    viewModel.zoomOut()
                }

                Button {
                    viewModel.resetZoomFit()
                } label: {
                    Text(viewModel.isFitToWindow ? "Fit" : "\(Int((viewModel.zoomScale * 100).rounded()))%")
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(viewModel.hasSnip ? .primary : .tertiary)
                        .frame(minWidth: 38)
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.hasSnip)
                .help("Fit to Window (⌘0)")

                GlassIconButton(
                    systemName: "plus.magnifyingglass",
                    helpText: "Zoom In (⌘+)",
                    disabled: !viewModel.hasSnip
                ) {
                    viewModel.zoomIn()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 5)
        .liquidGlass(in: Capsule())
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }

    private var statusDotColor: Color {
        guard viewModel.hasSnip else { return Color.secondary.opacity(0.45) }
        return viewModel.hasUnsavedChanges ? Color.orange : Color.green
    }

    private var statusText: String {
        guard viewModel.hasSnip else {
            return "Ready — snips are only saved when you click Save"
        }
        if let url = viewModel.savedFileURL, !viewModel.hasUnsavedChanges {
            return "Saved: \(url.lastPathComponent)"
        }
        return "Unsaved snip — click Save to keep"
    }
}
