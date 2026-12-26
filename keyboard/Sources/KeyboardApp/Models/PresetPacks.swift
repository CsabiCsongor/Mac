import Foundation

struct PresetPack: Identifiable, Sendable {
    let id: String
    let title: String
    let subtitle: String
    let systemImage: String
    let rules: [KeyMappingRule]
}

struct CommonActionPreset: Identifiable, Sendable {
    let id: String
    let title: String
    let targetKeyCode: UInt16
    let targetCharacter: String?
    let targetModifiers: ModifierSpec
    let passThroughShift: Bool
}

enum PresetCatalog {
    static let altGrMod = ModifierSpec(option: .right)
    static let ctrlMod = ModifierSpec(control: .any)
    static let cmdMod = ModifierSpec(command: .any)
    static let cmdShiftMod = ModifierSpec(shift: .any, command: .any)
    static let optMod = ModifierSpec(option: .any)

    // MARK: - Starter Rules (Shown on First Launch)

    static func defaultRules() -> [KeyMappingRule] {
        [
            // Windows-style AltGr + V -> @
            KeyMappingRule(
                name: "At Sign (@) via AltGr + V",
                isEnabled: true,
                trigger: KeyStroke(keyCode: KeyCatalog.v, character: "v", modifiers: altGrMod, matchMode: .layoutCharacter),
                action: .typeText("@"),
                groupTag: "Windows AltGr"
            ),
            // Windows Action Shortcuts: Copy, Paste, Cut, Select All, Undo, Redo, Save, Find
            KeyMappingRule(
                name: "Copy (Ctrl + C)",
                isEnabled: true,
                trigger: KeyStroke(keyCode: KeyCatalog.c, character: "c", modifiers: ctrlMod, matchMode: .layoutCharacter),
                action: .sendShortcut(targetKeyCode: KeyCatalog.c, targetCharacter: "c", targetModifiers: cmdMod, passThroughShift: false),
                groupTag: "Windows Shortcuts"
            ),
            KeyMappingRule(
                name: "Paste (Ctrl + V)",
                isEnabled: true,
                trigger: KeyStroke(keyCode: KeyCatalog.v, character: "v", modifiers: ctrlMod, matchMode: .layoutCharacter),
                action: .sendShortcut(targetKeyCode: KeyCatalog.v, targetCharacter: "v", targetModifiers: cmdMod, passThroughShift: false),
                groupTag: "Windows Shortcuts"
            ),
            KeyMappingRule(
                name: "Cut (Ctrl + X)",
                isEnabled: true,
                trigger: KeyStroke(keyCode: KeyCatalog.x, character: "x", modifiers: ctrlMod, matchMode: .layoutCharacter),
                action: .sendShortcut(targetKeyCode: KeyCatalog.x, targetCharacter: "x", targetModifiers: cmdMod, passThroughShift: false),
                groupTag: "Windows Shortcuts"
            ),
            KeyMappingRule(
                name: "Select All (Ctrl + A)",
                isEnabled: true,
                trigger: KeyStroke(keyCode: KeyCatalog.a, character: "a", modifiers: ctrlMod, matchMode: .layoutCharacter),
                action: .sendShortcut(targetKeyCode: KeyCatalog.a, targetCharacter: "a", targetModifiers: cmdMod, passThroughShift: false),
                groupTag: "Windows Shortcuts"
            ),
            KeyMappingRule(
                name: "Undo (Ctrl + Z)",
                isEnabled: true,
                trigger: KeyStroke(keyCode: KeyCatalog.z, character: "z", modifiers: ctrlMod, matchMode: .layoutCharacter),
                action: .sendShortcut(targetKeyCode: KeyCatalog.z, targetCharacter: "z", targetModifiers: cmdMod, passThroughShift: false),
                groupTag: "Windows Shortcuts"
            ),
            KeyMappingRule(
                name: "Redo (Ctrl + Y)",
                isEnabled: true,
                trigger: KeyStroke(keyCode: KeyCatalog.y, character: "y", modifiers: ctrlMod, matchMode: .layoutCharacter),
                action: .sendShortcut(targetKeyCode: KeyCatalog.z, targetCharacter: "z", targetModifiers: cmdShiftMod, passThroughShift: false),
                groupTag: "Windows Shortcuts"
            ),
            KeyMappingRule(
                name: "Save (Ctrl + S)",
                isEnabled: true,
                trigger: KeyStroke(keyCode: KeyCatalog.s, character: "s", modifiers: ctrlMod, matchMode: .layoutCharacter),
                action: .sendShortcut(targetKeyCode: KeyCatalog.s, targetCharacter: "s", targetModifiers: cmdMod, passThroughShift: false),
                groupTag: "Windows Shortcuts"
            ),
            KeyMappingRule(
                name: "Find (Ctrl + F)",
                isEnabled: true,
                trigger: KeyStroke(keyCode: KeyCatalog.f, character: "f", modifiers: ctrlMod, matchMode: .layoutCharacter),
                action: .sendShortcut(targetKeyCode: KeyCatalog.f, targetCharacter: "f", targetModifiers: cmdMod, passThroughShift: false),
                groupTag: "Windows Shortcuts"
            )
        ]
    }

    // MARK: - One-Click Preset Packs

    static let presetPacks: [PresetPack] = [
        PresetPack(
            id: "windows-shortcuts",
            title: "Windows Ctrl Shortcuts",
            subtitle: "Ctrl+C/V/X/A/Z/Y/S/F/N/T/W/P/R/L & word jumps",
            systemImage: "command.square",
            rules: [
                makeCtrlShortcut("Copy", KeyCatalog.c, "c"),
                makeCtrlShortcut("Paste", KeyCatalog.v, "v"),
                makeCtrlShortcut("Cut", KeyCatalog.x, "x"),
                makeCtrlShortcut("Select All", KeyCatalog.a, "a"),
                makeCtrlShortcut("Undo", KeyCatalog.z, "z"),
                KeyMappingRule(
                    name: "Redo (Ctrl + Y)",
                    trigger: KeyStroke(keyCode: KeyCatalog.y, character: "y", modifiers: ctrlMod, matchMode: .layoutCharacter),
                    action: .sendShortcut(targetKeyCode: KeyCatalog.z, targetCharacter: "z", targetModifiers: cmdShiftMod, passThroughShift: false),
                    groupTag: "Windows Shortcuts"
                ),
                makeCtrlShortcut("Save", KeyCatalog.s, "s"),
                makeCtrlShortcut("Find", KeyCatalog.f, "f"),
                makeCtrlShortcut("New", KeyCatalog.n, "n"),
                makeCtrlShortcut("New Tab", KeyCatalog.t, "t"),
                makeCtrlShortcut("Close Tab", KeyCatalog.w, "w"),
                makeCtrlShortcut("Print", KeyCatalog.p, "p"),
                makeCtrlShortcut("Reload", KeyCatalog.r, "r"),
                makeCtrlShortcut("Address Bar", KeyCatalog.l, "l"),
                KeyMappingRule(
                    name: "Delete Word (Ctrl + ⌫)",
                    trigger: KeyStroke(keyCode: KeyCatalog.delete, modifiers: ctrlMod, matchMode: .physicalKey),
                    action: .sendShortcut(targetKeyCode: KeyCatalog.delete, targetCharacter: nil, targetModifiers: optMod, passThroughShift: false),
                    groupTag: "Windows Shortcuts"
                ),
                KeyMappingRule(
                    name: "Previous Word (Ctrl + ←)",
                    trigger: KeyStroke(keyCode: KeyCatalog.leftArrow, modifiers: ctrlMod, matchMode: .physicalKey),
                    action: .sendShortcut(targetKeyCode: KeyCatalog.leftArrow, targetCharacter: nil, targetModifiers: optMod, passThroughShift: true),
                    groupTag: "Windows Shortcuts"
                ),
                KeyMappingRule(
                    name: "Next Word (Ctrl + →)",
                    trigger: KeyStroke(keyCode: KeyCatalog.rightArrow, modifiers: ctrlMod, matchMode: .physicalKey),
                    action: .sendShortcut(targetKeyCode: KeyCatalog.rightArrow, targetCharacter: nil, targetModifiers: optMod, passThroughShift: true),
                    groupTag: "Windows Shortcuts"
                )
            ]
        ),
        PresetPack(
            id: "windows-altgr-hu",
            title: "Windows AltGr Symbols",
            subtitle: "AltGr+V → @, F/G → [ ], B/N → { }, Q → \\, W → |, X → #, C → &, U → €",
            systemImage: "at.badge.plus",
            rules: [
                makeAltGrChar("At Sign (@)", KeyCatalog.v, "v", "@"),
                makeAltGrChar("Left Bracket ([)", KeyCatalog.f, "f", "["),
                makeAltGrChar("Right Bracket (])", KeyCatalog.g, "g", "]"),
                makeAltGrChar("Left Brace ({)", KeyCatalog.b, "b", "{"),
                makeAltGrChar("Right Brace (})", KeyCatalog.n, "n", "}"),
                makeAltGrChar("Backslash (\\)", KeyCatalog.q, "q", "\\"),
                makeAltGrChar("Pipe (|)", KeyCatalog.w, "w", "|"),
                makeAltGrChar("Hash (#)", KeyCatalog.x, "x", "#"),
                makeAltGrChar("Ampersand (&)", KeyCatalog.c, "c", "&"),
                makeAltGrChar("Less Than (<)", KeyCatalog.isoSection, "í", "<"),
                makeAltGrChar("Greater Than (>)", KeyCatalog.z, "y", ">"),
                makeAltGrChar("Semicolon (;)", KeyCatalog.comma, ",", ";"),
                makeAltGrChar("Euro (€)", KeyCatalog.u, "u", "€"),
                makeAltGrChar("Dollar ($)", KeyCatalog.semicolon, "é", "$"),
                makeAltGrChar("Tilde (~)", KeyCatalog.num1, "1", "~"),
                makeAltGrChar("Caret (^)", KeyCatalog.num3, "3", "^"),
                makeAltGrChar("Backtick (`)", KeyCatalog.num7, "7", "`"),
                makeAltGrChar("Asterisk (*)", KeyCatalog.minus, "-", "*")
            ]
        ),
        PresetPack(
            id: "swap-y-z",
            title: "Swap Y ⇄ Z Keys",
            subtitle: "Fix physically swapped Y and Z keys (QWERTY ↔ QWERTZ)",
            systemImage: "arrow.left.arrow.right.square",
            rules: [
                KeyMappingRule(
                    name: "Swap Y ⇄ Z",
                    trigger: KeyStroke(keyCode: KeyCatalog.y, character: "y", modifiers: .none, matchMode: .physicalKey),
                    action: .remapKey(targetKeyCode: KeyCatalog.z, targetCharacter: "z", bidirectional: true),
                    groupTag: "Key Swaps"
                )
            ]
        ),
        PresetPack(
            id: "swap-0-iso",
            title: "Swap Top-Left ⇄ ISO Key (0 / Í / §)",
            subtitle: "Fix swapped top-left (` / 0) and left-of-Z (í / §) keys on EU keyboards",
            systemImage: "keyboard.badge.ellipsis",
            rules: [
                KeyMappingRule(
                    name: "Swap Top-Left ⇄ ISO Key",
                    trigger: KeyStroke(keyCode: KeyCatalog.grave, modifiers: .none, matchMode: .physicalKey),
                    action: .remapKey(targetKeyCode: KeyCatalog.isoSection, targetCharacter: nil, bidirectional: true),
                    groupTag: "Key Swaps"
                )
            ]
        )
    ]

    // MARK: - Quick Action Targets inside the Rule Editor

    static let commonActions: [CommonActionPreset] = [
        CommonActionPreset(id: "copy", title: "Copy (⌘C)", targetKeyCode: KeyCatalog.c, targetCharacter: "c", targetModifiers: cmdMod, passThroughShift: false),
        CommonActionPreset(id: "paste", title: "Paste (⌘V)", targetKeyCode: KeyCatalog.v, targetCharacter: "v", targetModifiers: cmdMod, passThroughShift: false),
        CommonActionPreset(id: "cut", title: "Cut (⌘X)", targetKeyCode: KeyCatalog.x, targetCharacter: "x", targetModifiers: cmdMod, passThroughShift: false),
        CommonActionPreset(id: "selectAll", title: "Select All (⌘A)", targetKeyCode: KeyCatalog.a, targetCharacter: "a", targetModifiers: cmdMod, passThroughShift: false),
        CommonActionPreset(id: "undo", title: "Undo (⌘Z)", targetKeyCode: KeyCatalog.z, targetCharacter: "z", targetModifiers: cmdMod, passThroughShift: false),
        CommonActionPreset(id: "redo", title: "Redo (⌘⇧Z)", targetKeyCode: KeyCatalog.z, targetCharacter: "z", targetModifiers: cmdShiftMod, passThroughShift: false),
        CommonActionPreset(id: "save", title: "Save (⌘S)", targetKeyCode: KeyCatalog.s, targetCharacter: "s", targetModifiers: cmdMod, passThroughShift: false),
        CommonActionPreset(id: "find", title: "Find (⌘F)", targetKeyCode: KeyCatalog.f, targetCharacter: "f", targetModifiers: cmdMod, passThroughShift: false),
        CommonActionPreset(id: "newTab", title: "New Tab (⌘T)", targetKeyCode: KeyCatalog.t, targetCharacter: "t", targetModifiers: cmdMod, passThroughShift: false),
        CommonActionPreset(id: "closeTab", title: "Close Tab (⌘W)", targetKeyCode: KeyCatalog.w, targetCharacter: "w", targetModifiers: cmdMod, passThroughShift: false),
        CommonActionPreset(id: "reload", title: "Reload (⌘R)", targetKeyCode: KeyCatalog.r, targetCharacter: "r", targetModifiers: cmdMod, passThroughShift: false),
        CommonActionPreset(id: "deleteWord", title: "Delete Word (⌥⌫)", targetKeyCode: KeyCatalog.delete, targetCharacter: nil, targetModifiers: optMod, passThroughShift: false),
        CommonActionPreset(id: "lineStart", title: "Line Start (⌘←)", targetKeyCode: KeyCatalog.leftArrow, targetCharacter: nil, targetModifiers: cmdMod, passThroughShift: true),
        CommonActionPreset(id: "lineEnd", title: "Line End (⌘→)", targetKeyCode: KeyCatalog.rightArrow, targetCharacter: nil, targetModifiers: cmdMod, passThroughShift: true)
    ]

    static let suggestedTerminalExclusions: [ExcludedApp] = [
        ExcludedApp(bundleIdentifier: "com.apple.Terminal", displayName: "Terminal", shortcutsOnly: true),
        ExcludedApp(bundleIdentifier: "com.googlecode.iterm2", displayName: "iTerm2", shortcutsOnly: true),
        ExcludedApp(bundleIdentifier: "dev.warp.Warp-Stable", displayName: "Warp", shortcutsOnly: true),
        ExcludedApp(bundleIdentifier: "net.kovidgoyal.kitty", displayName: "kitty", shortcutsOnly: true)
    ]

    private static func makeCtrlShortcut(_ label: String, _ keyCode: UInt16, _ char: String) -> KeyMappingRule {
        KeyMappingRule(
            name: "\(label) (Ctrl + \(char.uppercased()))",
            trigger: KeyStroke(keyCode: keyCode, character: char, modifiers: ctrlMod, matchMode: .layoutCharacter),
            action: .sendShortcut(targetKeyCode: keyCode, targetCharacter: char, targetModifiers: cmdMod, passThroughShift: false),
            groupTag: "Windows Shortcuts"
        )
    }

    private static func makeAltGrChar(_ label: String, _ keyCode: UInt16, _ char: String, _ output: String) -> KeyMappingRule {
        KeyMappingRule(
            name: label,
            trigger: KeyStroke(keyCode: keyCode, character: char, modifiers: altGrMod, matchMode: .layoutCharacter),
            action: .typeText(output),
            groupTag: "Windows AltGr"
        )
    }
}
