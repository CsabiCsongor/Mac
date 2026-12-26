import SwiftUI

struct MappingsListView: View {
    @Bindable var viewModel: KeyboardViewModel

    var body: some View {
        VStack(spacing: 12) {
            topActionBar

            if !viewModel.hasAccessibilityPermission {
                accessibilityBanner
            }

            if viewModel.filteredRules.isEmpty {
                emptyStateView
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(viewModel.filteredRules) { rule in
                            RuleCardRow(rule: rule, viewModel: viewModel)
                        }
                    }
                    .padding(.horizontal, 2)
                    .padding(.bottom, 16)
                }
            }
        }
    }

    private var currentTitle: String {
        switch viewModel.selection {
        case .allMappings: return "All Mappings"
        case .category(let cat): return cat.title
        default: return "Mappings"
        }
    }

    private var topActionBar: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(currentTitle)
                    .font(.system(size: 18, weight: .bold))
                Text("\(viewModel.filteredRules.filter(\.isEnabled).count) of \(viewModel.filteredRules.count) enabled")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Search bar
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                TextField("Search mappings…", text: $viewModel.searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                if !viewModel.searchText.isEmpty {
                    Button {
                        viewModel.searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(width: 205)
            .liquidGlass(in: Capsule())

            // Import / Export menu
            Menu {
                Button("Import Mappings (JSON)…", systemImage: "square.and.arrow.down") {
                    viewModel.importConfiguration()
                }
                Button("Export Mappings (JSON)…", systemImage: "square.and.arrow.up") {
                    viewModel.exportConfiguration()
                }
                Divider()
                Button("Restore Starter Mappings", systemImage: "arrow.counterclockwise") {
                    viewModel.resetToDefaultRules()
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 32, height: 32)
                    .liquidGlass(in: Circle(), interactive: true)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()

            // Primary Add button
            Button {
                viewModel.openNewRuleSheet()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                    Text("Add Mapping")
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.accentColor))
                .shadow(color: Color.accentColor.opacity(0.32), radius: 6, y: 2)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var accessibilityBanner: some View {
        HStack(spacing: 14) {
            Image(systemName: "hand.raised.shield.fill")
                .font(.system(size: 24))
                .foregroundStyle(.orange)

            VStack(alignment: .leading, spacing: 3) {
                Text("Accessibility Permission Required")
                    .font(.system(size: 13.5, weight: .semibold))
                Text("macOS requires Accessibility access so Keyboard can intercept and remap your keys across all apps. Enable Keyboard in System Settings → Privacy & Security → Accessibility.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            Button {
                viewModel.requestAccessibilityPermission()
            } label: {
                Text("Open Settings")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Color.orange))
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .liquidGlass(
            in: RoundedRectangle(cornerRadius: 15, style: .continuous),
            tint: .orange
        )
    }

    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "keyboard.badge.ellipsis")
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(.secondary)

            Text(viewModel.searchText.isEmpty ? "No Mappings Yet" : "No Matching Mappings")
                .font(.system(size: 16, weight: .semibold))

            Text(viewModel.searchText.isEmpty
                 ? "Create a custom character combo (like AltGr + V → @), swap two keys (like Y ⇄ Z), or map Windows Ctrl shortcuts."
                 : "Try clearing your search filter or add a new mapping.")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)

            HStack(spacing: 10) {
                Button {
                    viewModel.openNewRuleSheet()
                } label: {
                    Label("Add Mapping", systemImage: "plus")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.accentColor))
                }
                .buttonStyle(.plain)

                if !viewModel.searchText.isEmpty {
                    Button("Clear Search") {
                        viewModel.searchText = ""
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .liquidGlass(in: Capsule(), interactive: true)
                }
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct RuleCardRow: View {
    let rule: KeyMappingRule
    @Bindable var viewModel: KeyboardViewModel

    @ViewState private var isHovered = false

    var body: some View {
        HStack(spacing: 12) {
            // Category badge icon
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(rule.category.accentColor.opacity(rule.isEnabled ? 0.16 : 0.06))
                Image(systemName: rule.category.systemImage)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(rule.isEnabled ? rule.category.accentColor : .secondary)
            }
            .frame(width: 34, height: 34)

            // Name & metadata
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(rule.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(rule.isEnabled ? .primary : .secondary)
                        .lineLimit(1)

                    if let tag = rule.groupTag, !tag.isEmpty {
                        Text(tag)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.primary.opacity(0.06)))
                    }
                }

                HStack(spacing: 6) {
                    Image(systemName: rule.trigger.matchMode == .physicalKey ? "cpu" : "globe")
                        .font(.system(size: 9.5))
                        .foregroundStyle(.tertiary)
                    Text(rule.trigger.matchMode == .physicalKey ? "Physical key" : "Layout-aware")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            // Trigger -> Action visual keycaps
            HStack(spacing: 8) {
                KeycapComboView(tokens: viewModel.layoutSnapshot.keyCapTokens(for: rule.trigger))

                Image(systemName: arrowIconName)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(rule.category.accentColor)

                outputView
            }
            .opacity(rule.isEnabled ? 1.0 : 0.45)

            // Action buttons
            HStack(spacing: 2) {
                GlassIconButton(systemName: "pencil", helpText: "Edit mapping") {
                    viewModel.openEditRuleSheet(rule)
                }
                GlassIconButton(systemName: "doc.on.doc", helpText: "Duplicate mapping") {
                    viewModel.duplicateRule(rule)
                }
                GlassIconButton(systemName: "trash", helpText: "Delete mapping", tint: .red) {
                    viewModel.deleteRule(rule)
                }
            }
            .opacity(isHovered ? 1.0 : 0.55)

            Toggle("", isOn: Binding(
                get: { rule.isEnabled },
                set: { _ in viewModel.toggleRule(rule) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.small)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .liquidGlass(
            in: RoundedRectangle(cornerRadius: 14, style: .continuous),
            interactive: true
        )
        .onHover { isHovered = $0 }
        .onTapGesture(count: 2) {
            viewModel.openEditRuleSheet(rule)
        }
    }

    private var arrowIconName: String {
        if case let .remapKey(_, _, bidirectional) = rule.action, bidirectional {
            return "arrow.left.arrow.right"
        }
        return "arrow.right"
    }

    @ViewBuilder
    private var outputView: some View {
        switch rule.action {
        case let .typeText(text):
            KeycapTokenView(label: text, accent: .blue, prominent: true)

        case let .remapKey(targetKeyCode, targetCharacter, _):
            let label = (rule.trigger.matchMode == .layoutCharacter ? targetCharacter?.uppercased() : nil)
                ?? viewModel.layoutSnapshot.displayLabel(for: targetKeyCode)
            KeycapTokenView(label: label, accent: .purple, prominent: true)

        case let .sendShortcut(targetKeyCode, targetCharacter, targetModifiers, passThroughShift):
            let stroke = KeyStroke(
                keyCode: targetKeyCode,
                character: targetCharacter,
                modifiers: targetModifiers,
                matchMode: targetCharacter != nil ? .layoutCharacter : .physicalKey
            )
            HStack(spacing: 4) {
                KeycapComboView(tokens: viewModel.layoutSnapshot.keyCapTokens(for: stroke), accent: .orange)
                if passThroughShift {
                    Text("+⇧")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }

        case .block:
            HStack(spacing: 4) {
                Image(systemName: "hand.raised.slash.fill")
                    .font(.system(size: 10.5, weight: .semibold))
                Text("Disabled")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(.red)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.red.opacity(0.14))
                    .overlay {
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(Color.red.opacity(0.32), lineWidth: 0.75)
                    }
            }
        }
    }
}
