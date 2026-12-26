import SwiftUI

/// Windows Snipping Tool-inspired top command bar rendered in native macOS Liquid Glass pills.
struct ToolbarView: View {
    @Bindable var viewModel: SnipViewModel
    @ViewState private var showStylePopover = false

    var body: some View {
        HStack(spacing: 10) {
            // Reserve space for the native macOS traffic lights on the leading edge.
            Color.clear
                .frame(width: 68, height: 1)

            // 1. Primary "+ New" Snip Button + Mode + Delay Pill
            liquidGlassGroup(spacing: 8) {
                HStack(spacing: 6) {
                    Button {
                        viewModel.startNewSnip()
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "plus")
                                .font(.system(size: 12, weight: .bold))
                            Text("New")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(Color.accentColor)
                        )
                        .fixedSize()
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.isCapturing)
                    .help("New Snip (⌘N)")

                    // Capture Mode Menu
                    Menu {
                        ForEach(CaptureMode.allCases) { mode in
                            Button {
                                viewModel.captureMode = mode
                            } label: {
                                Label(mode.rawValue, systemImage: mode.systemImage)
                            }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: viewModel.captureMode.systemImage)
                                .font(.system(size: 13, weight: .medium))
                            Text(viewModel.captureMode.shortLabel)
                                .font(.system(size: 12, weight: .medium))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .help("Snipping Mode")

                    Divider()
                        .frame(height: 16)

                    // Delay Timer Menu
                    Menu {
                        ForEach(CaptureDelay.allCases) { delay in
                            Button {
                                viewModel.captureDelay = delay
                            } label: {
                                if viewModel.captureDelay == delay {
                                    Label(delay.label, systemImage: "checkmark")
                                } else {
                                    Text(delay.label)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "timer")
                                .font(.system(size: 13, weight: .medium))
                            Text(viewModel.captureDelay.shortLabel)
                                .font(.system(size: 12, weight: .medium))
                                .monospacedDigit()
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .help("Capture Delay")
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .liquidGlass(in: Capsule(), interactive: true)
            }

            Spacer(minLength: 4)

            // 2. Center Markup & Crop Tools Pill (when a snip is loaded)
            if viewModel.hasSnip {
                HStack(spacing: 2) {
                    ForEach(AnnotationTool.allCases) { tool in
                        GlassIconButton(
                            systemName: tool.systemImage,
                            helpText: tool.rawValue,
                            disabled: viewModel.isCropping,
                            active: !viewModel.isCropping && viewModel.activeTool == tool
                        ) {
                            viewModel.activeTool = tool
                        }
                    }

                    // Color & Stroke Width Picker Button
                    Button {
                        showStylePopover.toggle()
                    } label: {
                        ZStack {
                            Circle()
                                .fill(viewModel.selectedColorPreset.color)
                                .frame(width: 14, height: 14)
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.white.opacity(0.8), lineWidth: 1.5)
                                )
                        }
                        .frame(width: 28, height: 26)
                        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.isCropping)
                    .help("Ink Color & Size")
                    .popover(isPresented: $showStylePopover, arrowEdge: .bottom) {
                        MarkupStylePopover(viewModel: viewModel)
                    }

                    Divider()
                        .frame(height: 16)
                        .padding(.horizontal, 3)

                    GlassIconButton(
                        systemName: "crop",
                        helpText: "Crop Snip",
                        active: viewModel.isCropping
                    ) {
                        viewModel.toggleCropMode()
                    }

                    GlassIconButton(
                        systemName: "arrow.uturn.backward",
                        helpText: "Undo (⌘Z)",
                        disabled: !viewModel.canUndo || viewModel.isCropping
                    ) {
                        viewModel.undo()
                    }

                    GlassIconButton(
                        systemName: "arrow.uturn.forward",
                        helpText: "Redo (⌘⇧Z)",
                        disabled: !viewModel.canRedo || viewModel.isCropping
                    ) {
                        viewModel.redo()
                    }

                    GlassIconButton(
                        systemName: "eraser.line.dashed",
                        helpText: "Clear All Markup",
                        disabled: viewModel.annotations.isEmpty || viewModel.isCropping
                    ) {
                        viewModel.clearAnnotations()
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .liquidGlass(in: Capsule(), interactive: true)
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }

            Spacer(minLength: 4)

            // 3. Right Action Pill: Copy, Save (explicit manual save!), Discard
            HStack(spacing: 6) {
                Button {
                    viewModel.copyToClipboard()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 12, weight: .medium))
                        Text("Copy")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.hasSnip)
                .foregroundStyle(viewModel.hasSnip ? .primary : .tertiary)
                .help("Copy Snip to Clipboard (⌘C)")

                Divider()
                    .frame(height: 16)

                // Explicit Save Button — the ONLY way a snip is saved to disk!
                Button {
                    viewModel.saveSnip()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.down")
                            .font(.system(size: 12, weight: .semibold))
                        Text(viewModel.savedFileURL != nil && !viewModel.hasUnsavedChanges ? "Saved" : "Save")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(viewModel.hasSnip ? .white : .secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background {
                        Capsule()
                            .fill(
                                !viewModel.hasSnip ? Color.primary.opacity(0.08) :
                                (viewModel.hasUnsavedChanges ? Color.accentColor : Color.green.opacity(0.85))
                            )
                    }
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.hasSnip)
                .help("Save Snip to Disk (⌘S)")

                GlassIconButton(
                    systemName: "trash",
                    helpText: "Discard Snip without Saving (⌘⌫)",
                    disabled: !viewModel.hasSnip
                ) {
                    viewModel.discardSnip()
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .liquidGlass(in: Capsule(), interactive: true)
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }
}

private struct MarkupStylePopover: View {
    @Bindable var viewModel: SnipViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ink Color")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                ForEach(MarkupColorPreset.presets) { preset in
                    Button {
                        viewModel.selectedColorPreset = preset
                    } label: {
                        Circle()
                            .fill(preset.color)
                            .frame(width: 22, height: 22)
                            .overlay {
                                if viewModel.selectedColorPreset == preset {
                                    Circle()
                                        .strokeBorder(Color.white, lineWidth: 2.5)
                                        .shadow(color: .black.opacity(0.35), radius: 2)
                                } else {
                                    Circle()
                                        .strokeBorder(Color.primary.opacity(0.18), lineWidth: 1)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .help(preset.name)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(viewModel.activeTool == .highlighter ? "Highlighter Size" : "Stroke Width")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(Int(viewModel.currentStrokeWidth)) pt")
                        .font(.system(size: 11, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                if viewModel.activeTool == .highlighter {
                    Slider(value: $viewModel.highlighterWidth, in: 8...36, step: 1)
                } else {
                    Slider(value: $viewModel.penWidth, in: 1.5...16, step: 0.5)
                }
            }
        }
        .padding(14)
        .frame(width: 248)
    }
}
