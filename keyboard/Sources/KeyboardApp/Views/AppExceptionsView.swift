import SwiftUI

struct AppExceptionsView: View {
    @Bindable var viewModel: KeyboardViewModel

    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("App Exceptions")
                        .font(.system(size: 18, weight: .bold))
                    Text("Optionally keep native Ctrl shortcuts (like Ctrl+C to cancel commands) or pause all remapping in specific apps.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    viewModel.pickAppFromDisk()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .bold))
                        Text("Choose App…")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.accentColor))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .liquidGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            // Quick Terminal Suggestions
            VStack(alignment: .leading, spacing: 8) {
                Text("QUICK ADD TERMINAL APPS (KEEP NATIVE CTRL+C)")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    ForEach(PresetCatalog.suggestedTerminalExclusions) { suggested in
                        let alreadyAdded = viewModel.excludedApps.contains { $0.bundleIdentifier == suggested.bundleIdentifier }
                        Button {
                            viewModel.addExcludedApp(suggested)
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: alreadyAdded ? "checkmark.circle.fill" : "terminal")
                                    .font(.system(size: 12))
                                    .foregroundStyle(alreadyAdded ? .green : Color.accentColor)
                                Text(suggested.displayName)
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .liquidGlass(
                                in: Capsule(),
                                interactive: !alreadyAdded,
                                tint: alreadyAdded ? .green : nil
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(alreadyAdded)
                    }
                    Spacer()
                }
            }
            .padding(14)
            .liquidGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            // Active Exceptions List
            if viewModel.excludedApps.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "app.badge.checkmark")
                        .font(.system(size: 36, weight: .light))
                        .foregroundStyle(.secondary)
                    Text("No App Exceptions")
                        .font(.system(size: 15, weight: .semibold))
                    Text("Your mappings are currently active across every macOS application.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(viewModel.excludedApps) { app in
                            HStack(spacing: 12) {
                                Image(systemName: "app.fill")
                                    .font(.system(size: 18))
                                    .foregroundStyle(.indigo)
                                    .frame(width: 32, height: 32)
                                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.indigo.opacity(0.14)))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(app.displayName)
                                        .font(.system(size: 13.5, weight: .semibold))
                                    Text(app.bundleIdentifier)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Button {
                                    viewModel.toggleExcludedAppScope(app)
                                } label: {
                                    Text(app.shortcutsOnly ? "Skip Action Shortcuts Only" : "Pause All Mappings")
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(app.shortcutsOnly ? .orange : .red)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background {
                                            Capsule()
                                                .fill((app.shortcutsOnly ? Color.orange : Color.red).opacity(0.14))
                                        }
                                }
                                .buttonStyle(.plain)
                                .help("Click to switch between skipping Action Shortcuts only or pausing all remapping in this app")

                                GlassIconButton(systemName: "trash", helpText: "Remove exception", tint: .red) {
                                    viewModel.removeExcludedApp(app)
                                }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .liquidGlass(in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
            }
        }
    }
}
