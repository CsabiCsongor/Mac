import SwiftUI

struct VisualKeyboardView: View {
    @Bindable var viewModel: KeyboardViewModel
    @ViewState private var selectedKeyCode: UInt16? = KeyCatalog.v

    var body: some View {
        VStack(spacing: 14) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Visual Keyboard")
                        .font(.system(size: 18, weight: .bold))
                    Text("Live layout: \(viewModel.layoutSnapshot.localizedName) — click any key to inspect or create a mapping, or press keys to see them light up.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                HStack(spacing: 12) {
                    legendDot(color: .blue, label: "Mapped")
                    legendDot(color: .green, label: "Pressed")
                    legendDot(color: .accentColor, label: "Selected")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .liquidGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            // Interactive Keyboard Deck
            GeometryReader { geo in
                let deckWidth = max(geo.size.width - 28, 300)
                let spacing: CGFloat = 6
                VStack(spacing: spacing) {
                    ForEach(Array(VisualKeyDef.keyboardRows.enumerated()), id: \.offset) { _, row in
                        let totalWeight = row.reduce(CGFloat(0)) { $0 + $1.width }
                        let availableWidth = max(deckWidth - spacing * CGFloat(max(row.count - 1, 0)), 100)
                        HStack(spacing: spacing) {
                            ForEach(row) { key in
                                visualKeyCap(key, width: availableWidth * (key.width / totalWeight))
                            }
                        }
                    }
                }
                .padding(14)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
            }
            .frame(height: 282)
            .liquidGlass(in: RoundedRectangle(cornerRadius: 20, style: .continuous))

            // Selected Key Inspector
            selectedKeyInspector

            Spacer(minLength: 0)
        }
        .onAppear {
            viewModel.setLiveObservation(true)
        }
        .onDisappear {
            viewModel.setLiveObservation(false)
        }
    }

    private func visualKeyCap(_ key: VisualKeyDef, width: CGFloat) -> some View {
        let label = key.fixedLabel ?? viewModel.layoutSnapshot.displayLabel(for: key.keyCode)
        let shifted = key.fixedLabel == nil ? viewModel.layoutSnapshot.shiftedLabel(for: key.keyCode) : nil
        let isPressed = viewModel.pressedKeyCodes.contains(key.keyCode)
        let isSelected = selectedKeyCode == key.keyCode
        let affectingRules = viewModel.rulesAffecting(keyCode: key.keyCode).filter(\.isEnabled)
        let hasMapping = !affectingRules.isEmpty

        let tintColor: Color? = isPressed ? .green : (isSelected ? .accentColor : (hasMapping ? .blue : nil))

        return Button {
            selectedKeyCode = key.keyCode
        } label: {
            ZStack(alignment: .topTrailing) {
                VStack(spacing: 1) {
                    if let shifted, !key.isModifier {
                        Text(shifted)
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .foregroundStyle(.tertiary)
                    }
                    Text(label)
                        .font(.system(size: label.count > 3 ? 10.5 : 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(isPressed ? .green : (isSelected ? Color.accentColor : .primary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if hasMapping {
                    Circle()
                        .fill(affectingRules.first?.category.accentColor ?? .blue)
                        .frame(width: 6, height: 6)
                        .padding(5)
                }
            }
            .frame(width: width, height: 46)
            .background {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(
                        tintColor != nil
                            ? tintColor!.opacity(isPressed ? 0.28 : 0.16)
                            : Color.primary.opacity(key.isModifier ? 0.09 : 0.055)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(
                                tintColor != nil ? tintColor!.opacity(0.55) : Color.primary.opacity(0.14),
                                lineWidth: isSelected || isPressed ? 1.5 : 0.75
                            )
                    }
            }
            .scaleEffect(isPressed ? 0.94 : 1.0)
            .animation(.easeOut(duration: 0.08), value: isPressed)
        }
        .buttonStyle(.plain)
    }

    private var selectedKeyInspector: some View {
        Group {
            if let keyCode = selectedKeyCode {
                let label = viewModel.layoutSnapshot.displayLabel(for: keyCode)
                let rules = viewModel.rulesAffecting(keyCode: keyCode)

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        KeycapTokenView(label: label, accent: .accentColor, prominent: true)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Key \"\(label)\"")
                                .font(.system(size: 14, weight: .semibold))
                            Text("Physical KeyCode \(keyCode) • \(rules.count) mapping\(rules.count == 1 ? "" : "s")")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        if !KeyCatalog.isModifier(keyCode) {
                            HStack(spacing: 6) {
                                quickActionButton("AltGr Symbol", icon: "at", color: .blue) {
                                    viewModel.openNewRuleSheet(category: .character, keyCode: keyCode)
                                }
                                quickActionButton("Swap Key", icon: "arrow.left.arrow.right", color: .purple) {
                                    viewModel.openNewRuleSheet(category: .keySwap, keyCode: keyCode)
                                }
                                quickActionButton("Ctrl Shortcut", icon: "command", color: .orange) {
                                    viewModel.openNewRuleSheet(category: .shortcut, keyCode: keyCode)
                                }
                                quickActionButton("Block", icon: "hand.raised.slash", color: .red) {
                                    viewModel.openNewRuleSheet(category: .block, keyCode: keyCode)
                                }
                            }
                        }
                    }

                    if rules.isEmpty {
                        Text("No mappings currently use this key. Use one of the quick buttons above to map it.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(rules) { rule in
                                    Button {
                                        viewModel.openEditRuleSheet(rule)
                                    } label: {
                                        HStack(spacing: 6) {
                                            Circle()
                                                .fill(rule.isEnabled ? rule.category.accentColor : .gray)
                                                .frame(width: 7, height: 7)
                                            Text(rule.name)
                                                .font(.system(size: 12, weight: .semibold))
                                            Text("• \(viewModel.describeAction(rule.action))")
                                                .font(.system(size: 11.5))
                                                .foregroundStyle(.secondary)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background {
                                            Capsule()
                                                .fill(Color.primary.opacity(0.06))
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(14)
                .liquidGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    private func quickActionButton(_ title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .semibold))
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background {
                Capsule()
                    .fill(color.opacity(0.14))
                    .overlay {
                        Capsule().strokeBorder(color.opacity(0.3), lineWidth: 0.75)
                    }
            }
        }
        .buttonStyle(.plain)
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }
}
