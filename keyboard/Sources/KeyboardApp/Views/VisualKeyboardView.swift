import SwiftUI

struct VisualKeyboardView: View {
    @Bindable var viewModel: KeyboardViewModel
    @ViewState private var selectedKeyCode: UInt16? = nil
    @ViewState private var isSwapMode: Bool = false
    @ViewState private var swapFirstKeyCode: UInt16? = nil

    var body: some View {
        VStack(spacing: 12) {
            // Header
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Visual Keyboard")
                        .font(.system(size: 18, weight: .bold))
                    Text(headerSubtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(isSwapMode ? .purple : .secondary)
                }

                Spacer()

                // Direct Swap Two Keys Mode toggle
                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        if isSwapMode {
                            exitSwapMode()
                        } else {
                            isSwapMode = true
                            swapFirstKeyCode = nil
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isSwapMode ? "xmark" : "arrow.left.arrow.right")
                            .font(.system(size: 11.5, weight: .bold))
                        Text(isSwapMode ? "Cancel Swap" : "Swap Two Keys")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(isSwapMode ? .white : .purple)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background {
                        Capsule()
                            .fill(isSwapMode ? Color.purple : Color.purple.opacity(0.14))
                            .overlay {
                                Capsule().strokeBorder(Color.purple.opacity(0.35), lineWidth: 0.75)
                            }
                    }
                }
                .buttonStyle(.plain)

                // Add Mapping button
                Button {
                    viewModel.openNewRuleSheet()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                            .font(.system(size: 11.5, weight: .bold))
                        Text("Add Mapping")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Color.accentColor))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .liquidGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            // Swap Mode Helper Banner
            if isSwapMode {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.left.arrow.right.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.purple)

                    if let first = swapFirstKeyCode {
                        let firstLabel = viewModel.layoutSnapshot.displayLabel(for: first)
                        Text("Selected ")
                            .font(.system(size: 12.5))
                        + Text(firstLabel)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(.purple)
                        + Text(" — now click the second key on the keyboard to swap with it.")
                            .font(.system(size: 12.5))
                    } else {
                        Text("Click the first key on the keyboard below, then click the second key to swap them (e.g. Y ⇄ Z).")
                            .font(.system(size: 12.5))
                    }
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .liquidGlass(in: RoundedRectangle(cornerRadius: 13, style: .continuous), tint: .purple)
                .transition(.move(edge: .top).combined(with: .opacity))
            }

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
            exitSwapMode()
        }
    }

    private var headerSubtitle: String {
        if isSwapMode {
            if let first = swapFirstKeyCode {
                return "Pick a second key to swap with \(viewModel.layoutSnapshot.displayLabel(for: first))"
            }
            return "Swap Mode: click any two keys to swap them instantly"
        }
        return "Live layout: \(viewModel.layoutSnapshot.localizedName) — click any key to inspect, map, or swap."
    }

    private func exitSwapMode() {
        isSwapMode = false
        swapFirstKeyCode = nil
    }

    private func handleKeyClick(_ key: VisualKeyDef) {
        if isSwapMode {
            guard !key.isModifier else { return }
            if let first = swapFirstKeyCode {
                if first == key.keyCode {
                    swapFirstKeyCode = nil
                } else {
                    viewModel.swapKeysDirectly(firstKeyCode: first, secondKeyCode: key.keyCode)
                    selectedKeyCode = key.keyCode
                    withAnimation(.snappy(duration: 0.2)) {
                        exitSwapMode()
                    }
                }
            } else {
                swapFirstKeyCode = key.keyCode
                selectedKeyCode = key.keyCode
            }
        } else {
            selectedKeyCode = key.keyCode
        }
    }

    private func visualKeyCap(_ key: VisualKeyDef, width: CGFloat) -> some View {
        let label = key.fixedLabel ?? viewModel.layoutSnapshot.displayLabel(for: key.keyCode)
        let shifted = key.fixedLabel == nil ? viewModel.layoutSnapshot.shiftedLabel(for: key.keyCode) : nil
        let isPressed = viewModel.pressedKeyCodes.contains(key.keyCode)
        let isSwapSource = isSwapMode && swapFirstKeyCode == key.keyCode
        let isSelected = !isSwapMode && selectedKeyCode == key.keyCode
        let affectingRules = viewModel.rulesAffecting(keyCode: key.keyCode).filter(\.isEnabled)
        let hasMapping = !affectingRules.isEmpty

        let tintColor: Color? = isSwapSource ? .purple : (isPressed ? .green : (isSelected ? .accentColor : (hasMapping ? affectingRules.first?.category.accentColor : nil)))

        return Button {
            handleKeyClick(key)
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
                        .foregroundStyle(isSwapSource ? .purple : (isPressed ? .green : (isSelected ? Color.accentColor : .primary)))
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
                            ? tintColor!.opacity(isPressed || isSwapSource ? 0.28 : 0.16)
                            : Color.primary.opacity(key.isModifier ? 0.09 : 0.055)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(
                                tintColor != nil ? tintColor!.opacity(0.6) : Color.primary.opacity(0.14),
                                lineWidth: isSelected || isPressed || isSwapSource ? 1.6 : 0.75
                            )
                    }
            }
            .opacity(isSwapMode && key.isModifier ? 0.45 : 1.0)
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
                                quickActionButton("Swap With…", icon: "arrow.left.arrow.right", color: .purple) {
                                    withAnimation(.snappy(duration: 0.2)) {
                                        isSwapMode = true
                                        swapFirstKeyCode = keyCode
                                    }
                                }
                                quickActionButton("AltGr Symbol", icon: "at", color: .blue) {
                                    viewModel.openNewRuleSheet(category: .character, keyCode: keyCode)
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
                        Text("No mappings use this key yet. Click \"Swap With…\" to swap it directly on the keyboard, or create a symbol/shortcut rule.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(rules) { rule in
                                    HStack(spacing: 6) {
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
                                        }
                                        .buttonStyle(.plain)

                                        Button {
                                            viewModel.deleteRule(rule)
                                        } label: {
                                            Image(systemName: "xmark.circle.fill")
                                                .font(.system(size: 12))
                                                .foregroundStyle(.tertiary)
                                        }
                                        .buttonStyle(.plain)
                                        .help("Remove mapping")
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background {
                                        Capsule()
                                            .fill(Color.primary.opacity(0.06))
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(14)
                .liquidGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                HStack(spacing: 10) {
                    Image(systemName: "hand.tap")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("Click any key on the keyboard above to inspect its rules, swap it, or add an AltGr symbol / Action shortcut.")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                    Spacer()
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
}
