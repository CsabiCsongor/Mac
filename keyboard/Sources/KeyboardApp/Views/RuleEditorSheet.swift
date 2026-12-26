import SwiftUI

struct RuleEditorSheet: View {
    @Bindable var viewModel: KeyboardViewModel
    let existingRule: KeyMappingRule?
    let initialCategory: RuleCategory
    let initialKeyCode: UInt16?

    @Environment(\.dismiss) private var dismiss

    @ViewState private var category: RuleCategory = .character
    @ViewState private var ruleName: String = ""
    @ViewState private var isEnabled: Bool = true
    @ViewState private var triggerStroke: KeyStroke = KeyStroke(
        keyCode: KeyCatalog.v,
        character: "v",
        modifiers: ModifierSpec(option: .right),
        matchMode: .layoutCharacter
    )

    // Character / Symbol action state
    @ViewState private var outputText: String = "@"

    // Key Swap / Remap action state
    @ViewState private var swapTargetStroke: KeyStroke = KeyStroke(
        keyCode: KeyCatalog.z,
        character: "z",
        modifiers: .none,
        matchMode: .physicalKey
    )
    @ViewState private var isBidirectionalSwap: Bool = true

    // Action Shortcut state
    @ViewState private var shortcutTargetStroke: KeyStroke = KeyStroke(
        keyCode: KeyCatalog.c,
        character: "c",
        modifiers: ModifierSpec(command: .any),
        matchMode: .layoutCharacter
    )
    @ViewState private var passThroughShift: Bool = false

    private let quickSymbols = [
        "@", "[", "]", "{", "}", "\\", "|", "#", "&", "<", ">", "€", "$", "~", "^", "`", ";", "*", "§", "°", "í", "ő", "ű"
    ]

    var body: some View {
        ZStack {
            WindowVibrancyBackground(material: .popover)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                headerBar

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        categorySelector

                        switch category {
                        case .character:
                            characterSection
                        case .keySwap:
                            keySwapSection
                        case .shortcut:
                            shortcutSection
                        case .block:
                            blockSection
                        }

                        matchModeSection
                        nameAndOptionsSection
                    }
                    .padding(20)
                }

                footerBar
            }
        }
        .frame(width: 560, height: 610)
        .onAppear {
            loadInitialValues()
        }
        .onDisappear {
            viewModel.isRecordingKey = false
        }
    }

    // MARK: - Header & Footer

    private var headerBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(existingRule == nil ? "New Keyboard Mapping" : "Edit Keyboard Mapping")
                    .font(.system(size: 16, weight: .semibold))
                Text("Works with \(viewModel.layoutSnapshot.localizedName) and all other macOS keyboard layouts.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            GlassIconButton(systemName: "xmark", helpText: "Close") {
                dismiss()
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(Color.primary.opacity(0.03))
    }

    private var footerBar: some View {
        HStack {
            Toggle("Enabled", isOn: $isEnabled)
                .toggleStyle(.switch)
                .controlSize(.small)

            Spacer()

            Button("Cancel") {
                dismiss()
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .liquidGlass(in: Capsule(), interactive: true)

            Button {
                saveAndClose()
            } label: {
                Text(existingRule == nil ? "Add Mapping" : "Save Changes")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(canSave ? Color.accentColor : Color.gray.opacity(0.4)))
            }
            .buttonStyle(.plain)
            .disabled(!canSave)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(Color.primary.opacity(0.03))
    }

    // MARK: - Category Selector

    private var categorySelector: some View {
        HStack(spacing: 8) {
            ForEach(RuleCategory.allCases) { item in
                let selected = category == item
                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        category = item
                        if item == .keySwap {
                            triggerStroke.modifiers = .none
                            triggerStroke.matchMode = .physicalKey
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: item.systemImage)
                            .font(.system(size: 12, weight: .semibold))
                        Text(item.shortTitle)
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(selected ? item.accentColor : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .liquidGlass(
                        in: RoundedRectangle(cornerRadius: 11, style: .continuous),
                        interactive: true,
                        tint: selected ? item.accentColor : nil
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Mode 1: Character / Symbol

    private var characterSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            KeyRecorderView(
                title: "WHEN I PRESS",
                allowModifiers: true,
                layout: viewModel.layoutSnapshot,
                keyStroke: $triggerStroke,
                onRecordingStateChanged: { viewModel.isRecordingKey = $0 }
            )

            VStack(alignment: .leading, spacing: 8) {
                Text("TYPE THIS CHARACTER OR TEXT")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    TextField("e.g. @, [, ], {, }, \\, #, €, or any text", text: $outputText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .liquidGlass(in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    if !outputText.isEmpty {
                        KeycapTokenView(label: outputText, accent: .blue, prominent: true)
                    }
                }

                // Quick pick common symbols
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 12), spacing: 5) {
                    ForEach(quickSymbols, id: \.self) { symbol in
                        Button {
                            outputText = symbol
                        } label: {
                            Text(symbol)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .frame(maxWidth: .infinity, minHeight: 26)
                                .background {
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(outputText == symbol ? Color.blue.opacity(0.2) : Color.primary.opacity(0.06))
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 2)
            }
        }
    }

    // MARK: - Mode 2: Key Swap / Remap

    private var keySwapSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            KeyRecorderView(
                title: isBidirectionalSwap ? "FIRST KEY (A)" : "PHYSICAL KEY TO REMAP",
                allowModifiers: false,
                layout: viewModel.layoutSnapshot,
                keyStroke: $triggerStroke,
                onRecordingStateChanged: { viewModel.isRecordingKey = $0 }
            )

            HStack {
                Toggle(isOn: $isBidirectionalSwap) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Swap both keys (A ⇄ B)")
                            .font(.system(size: 13, weight: .semibold))
                        Text("When enabled, pressing Key A outputs Key B and pressing Key B outputs Key A (e.g. Y ⇄ Z). Preserves Shift, Caps Lock, and shortcuts.")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .controlSize(.small)
            }
            .padding(12)
            .liquidGlass(in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            KeyRecorderView(
                title: isBidirectionalSwap ? "SECOND KEY (B)" : "OUTPUT KEY",
                allowModifiers: false,
                layout: viewModel.layoutSnapshot,
                keyStroke: $swapTargetStroke,
                onRecordingStateChanged: { viewModel.isRecordingKey = $0 }
            )
        }
    }

    // MARK: - Mode 3: Action Shortcut

    private var shortcutSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            KeyRecorderView(
                title: "WHEN I PRESS (TRIGGER COMBINATION)",
                allowModifiers: true,
                layout: viewModel.layoutSnapshot,
                keyStroke: $triggerStroke,
                onRecordingStateChanged: { viewModel.isRecordingKey = $0 }
            )

            KeyRecorderView(
                title: "SEND ACTION SHORTCUT",
                allowModifiers: true,
                layout: viewModel.layoutSnapshot,
                keyStroke: $shortcutTargetStroke,
                onRecordingStateChanged: { viewModel.isRecordingKey = $0 }
            )

            VStack(alignment: .leading, spacing: 6) {
                Text("QUICK MACOS ACTIONS")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 6)], spacing: 6) {
                    ForEach(PresetCatalog.commonActions) { preset in
                        Button {
                            shortcutTargetStroke = KeyStroke(
                                keyCode: preset.targetKeyCode,
                                character: preset.targetCharacter,
                                modifiers: preset.targetModifiers,
                                matchMode: preset.targetCharacter != nil ? .layoutCharacter : .physicalKey
                            )
                            passThroughShift = preset.passThroughShift
                        } label: {
                            Text(preset.title)
                                .font(.system(size: 11, weight: .medium))
                                .lineLimit(1)
                                .frame(maxWidth: .infinity)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(Color.primary.opacity(0.06))
                                }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Toggle(isOn: $passThroughShift) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Preserve Shift for text selection")
                        .font(.system(size: 12, weight: .medium))
                    Text("Allows adding ⇧ Shift (e.g. Ctrl + Shift + ← to select a word).")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)
            .controlSize(.small)
        }
    }

    // MARK: - Mode 4: Block / Disable Existing Action

    private var blockSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            KeyRecorderView(
                title: "KEY OR SHORTCUT TO DISABLE",
                allowModifiers: true,
                layout: viewModel.layoutSnapshot,
                keyStroke: $triggerStroke,
                onRecordingStateChanged: { viewModel.isRecordingKey = $0 }
            )

            HStack(spacing: 10) {
                Image(systemName: "hand.raised.slash.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(.red)
                Text("Pressing this key or combination will be completely ignored system-wide, disabling any built-in macOS or app action.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .liquidGlass(in: RoundedRectangle(cornerRadius: 12, style: .continuous), tint: .red)

            VStack(alignment: .leading, spacing: 6) {
                Text("QUICK BLOCK COMMON MACOS ACTIONS")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 6)], spacing: 6) {
                    quickBlockButton("⌥ + Q (macOS @)", KeyCatalog.q, "q", ModifierSpec(option: .any))
                    quickBlockButton("AltGr + V", KeyCatalog.v, "v", ModifierSpec(option: .right))
                    quickBlockButton("⌘ + Q (Quit App)", KeyCatalog.q, "q", ModifierSpec(command: .any))
                    quickBlockButton("⌘ + H (Hide App)", KeyCatalog.h, "h", ModifierSpec(command: .any))
                    quickBlockButton("⌘ + M (Minimize)", KeyCatalog.m, "m", ModifierSpec(command: .any))
                    quickBlockButton("⌃ + V", KeyCatalog.v, "v", ModifierSpec(control: .any))
                }
            }
        }
    }

    private func quickBlockButton(_ title: String, _ keyCode: UInt16, _ char: String, _ mods: ModifierSpec) -> some View {
        Button {
            triggerStroke = KeyStroke(keyCode: keyCode, character: char, modifiers: mods, matchMode: .layoutCharacter)
        } label: {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.red.opacity(0.08))
                }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Match Mode & Name

    private var matchModeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("KEYBOARD LAYOUT MATCHING")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                ForEach(KeyMatchMode.allCases) { mode in
                    let active = triggerStroke.matchMode == mode
                    Button {
                        triggerStroke.matchMode = mode
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 5) {
                                Image(systemName: mode == .physicalKey ? "cpu" : "globe")
                                    .font(.system(size: 11, weight: .semibold))
                                Text(mode.title)
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            Text(mode.subtitle)
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .liquidGlass(
                            in: RoundedRectangle(cornerRadius: 11, style: .continuous),
                            interactive: true,
                            tint: active ? .accentColor : nil
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var nameAndOptionsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("MAPPING LABEL (OPTIONAL)")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            TextField(autoGeneratedName, text: $ruleName)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .liquidGlass(in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    // MARK: - Helpers

    private var canSave: Bool {
        switch category {
        case .character:
            return !outputText.isEmpty
        case .keySwap:
            return triggerStroke.keyCode != swapTargetStroke.keyCode
        case .shortcut, .block:
            return true
        }
    }

    private var autoGeneratedName: String {
        let triggerText = viewModel.layoutSnapshot.describeKeyStroke(triggerStroke)
        switch category {
        case .character:
            return "Type \"\(outputText)\" (\(triggerText))"
        case .keySwap:
            let a = viewModel.layoutSnapshot.displayLabel(for: triggerStroke.keyCode)
            let b = viewModel.layoutSnapshot.displayLabel(for: swapTargetStroke.keyCode)
            return isBidirectionalSwap ? "Swap \(a) ⇄ \(b)" : "Remap \(a) → \(b)"
        case .shortcut:
            let targetText = viewModel.layoutSnapshot.describeKeyStroke(shortcutTargetStroke)
            return "\(triggerText) → \(targetText)"
        case .block:
            return "Disable \(triggerText)"
        }
    }

    private func loadInitialValues() {
        if let rule = existingRule {
            category = rule.category
            ruleName = rule.name
            isEnabled = rule.isEnabled
            triggerStroke = rule.trigger

            switch rule.action {
            case let .typeText(text):
                outputText = text
            case let .remapKey(targetKeyCode, targetCharacter, bidirectional):
                swapTargetStroke = KeyStroke(
                    keyCode: targetKeyCode,
                    character: targetCharacter,
                    modifiers: .none,
                    matchMode: rule.trigger.matchMode
                )
                isBidirectionalSwap = bidirectional
            case let .sendShortcut(targetKeyCode, targetCharacter, targetModifiers, passShift):
                shortcutTargetStroke = KeyStroke(
                    keyCode: targetKeyCode,
                    character: targetCharacter,
                    modifiers: targetModifiers,
                    matchMode: rule.trigger.matchMode
                )
                passThroughShift = passShift
            case .block:
                break
            }
        } else {
            category = initialCategory
            isEnabled = true

            if let kc = initialKeyCode {
                let ch = viewModel.layoutSnapshot.lowercaseCharacter(for: kc)
                switch initialCategory {
                case .character:
                    triggerStroke = KeyStroke(keyCode: kc, character: ch, modifiers: ModifierSpec(option: .right), matchMode: .layoutCharacter)
                    outputText = "@"
                case .keySwap:
                    triggerStroke = KeyStroke(keyCode: kc, character: ch, modifiers: .none, matchMode: .physicalKey)
                    let otherKC = (kc == KeyCatalog.y) ? KeyCatalog.z : KeyCatalog.y
                    swapTargetStroke = KeyStroke(keyCode: otherKC, character: viewModel.layoutSnapshot.lowercaseCharacter(for: otherKC), modifiers: .none, matchMode: .physicalKey)
                case .shortcut:
                    triggerStroke = KeyStroke(keyCode: kc, character: ch, modifiers: ModifierSpec(control: .any), matchMode: .layoutCharacter)
                    shortcutTargetStroke = KeyStroke(keyCode: kc, character: ch, modifiers: ModifierSpec(command: .any), matchMode: .layoutCharacter)
                case .block:
                    triggerStroke = KeyStroke(keyCode: kc, character: ch, modifiers: ModifierSpec(option: .any), matchMode: .layoutCharacter)
                }
            } else {
                switch initialCategory {
                case .character:
                    triggerStroke = KeyStroke(keyCode: KeyCatalog.v, character: "v", modifiers: ModifierSpec(option: .right), matchMode: .layoutCharacter)
                    outputText = "@"
                case .keySwap:
                    triggerStroke = KeyStroke(keyCode: KeyCatalog.y, character: "y", modifiers: .none, matchMode: .physicalKey)
                    swapTargetStroke = KeyStroke(keyCode: KeyCatalog.z, character: "z", modifiers: .none, matchMode: .physicalKey)
                    isBidirectionalSwap = true
                case .shortcut:
                    triggerStroke = KeyStroke(keyCode: KeyCatalog.c, character: "c", modifiers: ModifierSpec(control: .any), matchMode: .layoutCharacter)
                    shortcutTargetStroke = KeyStroke(keyCode: KeyCatalog.c, character: "c", modifiers: ModifierSpec(command: .any), matchMode: .layoutCharacter)
                case .block:
                    triggerStroke = KeyStroke(keyCode: KeyCatalog.q, character: "q", modifiers: ModifierSpec(option: .any), matchMode: .layoutCharacter)
                }
            }
        }
    }

    private func saveAndClose() {
        let finalName = ruleName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? autoGeneratedName
            : ruleName.trimmingCharacters(in: .whitespacesAndNewlines)

        let action: RuleAction
        var finalTrigger = triggerStroke

        switch category {
        case .character:
            action = .typeText(outputText)
        case .keySwap:
            finalTrigger.modifiers = .none
            action = .remapKey(
                targetKeyCode: swapTargetStroke.keyCode,
                targetCharacter: swapTargetStroke.character,
                bidirectional: isBidirectionalSwap
            )
        case .shortcut:
            action = .sendShortcut(
                targetKeyCode: shortcutTargetStroke.keyCode,
                targetCharacter: shortcutTargetStroke.character,
                targetModifiers: shortcutTargetStroke.modifiers,
                passThroughShift: passThroughShift
            )
        case .block:
            action = .block
        }

        let rule = KeyMappingRule(
            id: existingRule?.id ?? UUID(),
            name: finalName,
            isEnabled: isEnabled,
            trigger: finalTrigger,
            action: action,
            groupTag: existingRule?.groupTag ?? "Custom"
        )

        viewModel.saveRule(rule)
        dismiss()
    }
}
