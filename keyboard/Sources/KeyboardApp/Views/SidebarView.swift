import SwiftUI

struct SidebarView: View {
    @Bindable var viewModel: KeyboardViewModel

    var body: some View {
        VStack(spacing: 12) {
            // Top traffic-light breathing room
            Spacer().frame(height: 20)

            // Engine Power Card
            engineStatusCard

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    // Primary Visual Keyboard first
                    VStack(alignment: .leading, spacing: 4) {
                        navRow(
                            title: "Visual Keyboard",
                            icon: "keyboard",
                            count: nil,
                            tint: .teal,
                            destination: .visualKeyboard
                        )
                    }

                    // Mappings section
                    VStack(alignment: .leading, spacing: 4) {
                        sectionHeader("MAPPINGS")

                        navRow(
                            title: "All Mappings",
                            icon: "square.grid.2x2",
                            count: viewModel.rules.count,
                            tint: .accentColor,
                            destination: .allMappings
                        )

                        ForEach(RuleCategory.allCases) { category in
                            navRow(
                                title: category.title,
                                icon: category.systemImage,
                                count: viewModel.count(for: category),
                                tint: category.accentColor,
                                destination: .category(category)
                            )
                        }
                    }

                    // Tools section
                    VStack(alignment: .leading, spacing: 4) {
                        sectionHeader("TOOLS")

                        navRow(
                            title: "Live Tester",
                            icon: "waveform.path.ecg",
                            count: nil,
                            tint: .green,
                            destination: .liveTester
                        )

                        navRow(
                            title: "App Exceptions",
                            icon: "app.badge.checkmark",
                            count: viewModel.excludedApps.isEmpty ? nil : viewModel.excludedApps.count,
                            tint: .indigo,
                            destination: .appExceptions
                        )
                    }

                    // Quick Preset Packs
                    VStack(alignment: .leading, spacing: 6) {
                        sectionHeader("QUICK PRESETS")

                        ForEach(PresetCatalog.presetPacks) { pack in
                            Button {
                                viewModel.applyPresetPack(pack)
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: pack.systemImage)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(Color.accentColor)
                                        .frame(width: 22)

                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(pack.title)
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Text(pack.subtitle)
                                            .font(.system(size: 10))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }

                                    Spacer(minLength: 2)

                                    Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 13))
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 9)
                                .padding(.vertical, 7)
                                .background {
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Color.primary.opacity(0.045))
                                }
                            }
                            .buttonStyle(.plain)
                            .help("Add \(pack.title)")
                        }
                    }
                }
                .padding(.horizontal, 2)
            }

            // Active Keyboard Layout Pill
            activeLayoutFooter
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 12)
        .frame(width: 248)
        .liquidGlass(in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var engineStatusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 9, height: 9)
                    .shadow(color: statusColor.opacity(0.6), radius: 4)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Keyboard")
                        .font(.system(size: 14, weight: .bold))
                    Text(statusSubtitle)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Toggle("", isOn: $viewModel.engineEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            if !viewModel.hasAccessibilityPermission {
                Button {
                    viewModel.requestAccessibilityPermission()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 11))
                        Text("Grant Accessibility Access")
                            .font(.system(size: 11, weight: .semibold))
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.orange.opacity(0.14))
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(11)
        .liquidGlass(
            in: RoundedRectangle(cornerRadius: 14, style: .continuous),
            tint: viewModel.engineEnabled && viewModel.isTapActive ? .green : (viewModel.hasAccessibilityPermission ? nil : .orange)
        )
    }

    private var statusColor: Color {
        if !viewModel.hasAccessibilityPermission { return .orange }
        if !viewModel.engineEnabled { return .secondary }
        return viewModel.isTapActive ? .green : .yellow
    }

    private var statusSubtitle: String {
        if !viewModel.hasAccessibilityPermission { return "Permission needed" }
        if !viewModel.engineEnabled { return "Paused" }
        return viewModel.isTapActive
            ? "Active • \(viewModel.enabledRuleCount) rules"
            : "Starting engine…"
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 8)
            .padding(.bottom, 2)
    }

    private func navRow(
        title: String,
        icon: String,
        count: Int?,
        tint: Color,
        destination: SidebarDestination
    ) -> some View {
        let isSelected = viewModel.selection == destination
        return Button {
            viewModel.selection = destination
        } label: {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isSelected ? tint : .secondary)
                    .frame(width: 20)

                Text(title)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)

                Spacer()

                if let count {
                    Text("\(count)")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(isSelected ? tint : .secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background {
                            Capsule()
                                .fill(isSelected ? tint.opacity(0.16) : Color.primary.opacity(0.06))
                        }
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(tint.opacity(0.14))
                        .overlay {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(tint.opacity(0.28), lineWidth: 0.75)
                        }
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var activeLayoutFooter: some View {
        HStack(spacing: 8) {
            Image(systemName: "globe")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 1) {
                Text("ACTIVE INPUT SOURCE")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.tertiary)
                Text(viewModel.layoutSnapshot.localizedName)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        }
    }
}
