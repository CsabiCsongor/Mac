import Foundation
import CoreGraphics

// MARK: - Modifier Specification (Supports Left / Right / Any — including AltGr = Right Option)

enum ModifierSide: String, Codable, Hashable, Sendable, CaseIterable, Identifiable {
    case any
    case left
    case right

    var id: String { rawValue }

    var label: String {
        switch self {
        case .any: return "Any"
        case .left: return "Left"
        case .right: return "Right"
        }
    }
}

struct ModifierSpec: Codable, Hashable, Sendable {
    var control: ModifierSide?
    var option: ModifierSide?
    var shift: ModifierSide?
    var command: ModifierSide?

    static let none = ModifierSpec()

    var isEmpty: Bool {
        control == nil && option == nil && shift == nil && command == nil
    }

    /// Standard device-independent CGEventFlags for synthesizing output events.
    var cgEventFlags: CGEventFlags {
        var flags: CGEventFlags = []
        if control != nil { flags.insert(.maskControl) }
        if option != nil { flags.insert(.maskAlternate) }
        if shift != nil { flags.insert(.maskShift) }
        if command != nil { flags.insert(.maskCommand) }
        return flags
    }

    /// Compact symbols for keycap badges (e.g. "AltGr", "Ctrl", "⌘", "⇧").
    var badges: [String] {
        var list: [String] = []
        if let control {
            switch control {
            case .any: list.append("⌃ Ctrl")
            case .left: list.append("L⌃ Ctrl")
            case .right: list.append("R⌃ Ctrl")
            }
        }
        if let option {
            switch option {
            case .any: list.append("⌥ Opt")
            case .left: list.append("L⌥ Opt")
            case .right: list.append("AltGr ⌥")
            }
        }
        if let shift {
            switch shift {
            case .any: list.append("⇧ Shift")
            case .left: list.append("L⇧ Shift")
            case .right: list.append("R⇧ Shift")
            }
        }
        if let command {
            switch command {
            case .any: list.append("⌘ Cmd")
            case .left: list.append("L⌘ Cmd")
            case .right: list.append("R⌘ Cmd")
            }
        }
        return list
    }

    var shortSymbols: [String] {
        var list: [String] = []
        if let control {
            list.append(control == .right ? "R⌃" : (control == .left ? "L⌃" : "⌃"))
        }
        if let option {
            list.append(option == .right ? "AltGr" : (option == .left ? "L⌥" : "⌥"))
        }
        if let shift {
            list.append(shift == .right ? "R⇧" : (shift == .left ? "L⇧" : "⇧"))
        }
        if let command {
            list.append(command == .right ? "R⌘" : (command == .left ? "L⌘" : "⌘"))
        }
        return list
    }

    var displayString: String {
        shortSymbols.joined(separator: " + ")
    }
}

/// Live state of currently held modifiers, distinguishing left vs right physical modifier keys.
struct HeldModifiersState: Sendable, Equatable {
    var leftControl = false
    var rightControl = false
    var leftOption = false
    var rightOption = false
    var leftShift = false
    var rightShift = false
    var leftCommand = false
    var rightCommand = false

    // Device-dependent modifier masks from IOKit/hidsystem/IOLLEvent.h
    static let nxDeviceLCtlMask: UInt64   = 0x0000_0001
    static let nxDeviceLShiftMask: UInt64 = 0x0000_0002
    static let nxDeviceRShiftMask: UInt64 = 0x0000_0004
    static let nxDeviceLCmdMask: UInt64   = 0x0000_0008
    static let nxDeviceRCmdMask: UInt64   = 0x0000_0010
    static let nxDeviceLAltMask: UInt64   = 0x0000_0020
    static let nxDeviceRAltMask: UInt64   = 0x0000_0040
    static let nxDeviceRCtlMask: UInt64   = 0x0000_2000

    static func from(flags: CGEventFlags, tracked: HeldModifiersState) -> HeldModifiersState {
        let raw = flags.rawValue
        var state = HeldModifiersState()

        if flags.contains(.maskControl) {
            let l = (raw & nxDeviceLCtlMask) != 0
            let r = (raw & nxDeviceRCtlMask) != 0
            if l || r {
                state.leftControl = l
                state.rightControl = r
            } else if tracked.leftControl || tracked.rightControl {
                state.leftControl = tracked.leftControl
                state.rightControl = tracked.rightControl
            } else {
                state.leftControl = true
            }
        }

        if flags.contains(.maskAlternate) {
            let l = (raw & nxDeviceLAltMask) != 0
            let r = (raw & nxDeviceRAltMask) != 0
            if l || r {
                state.leftOption = l
                state.rightOption = r
            } else if tracked.leftOption || tracked.rightOption {
                state.leftOption = tracked.leftOption
                state.rightOption = tracked.rightOption
            } else {
                state.leftOption = true
            }
        }

        if flags.contains(.maskShift) {
            let l = (raw & nxDeviceLShiftMask) != 0
            let r = (raw & nxDeviceRShiftMask) != 0
            if l || r {
                state.leftShift = l
                state.rightShift = r
            } else if tracked.leftShift || tracked.rightShift {
                state.leftShift = tracked.leftShift
                state.rightShift = tracked.rightShift
            } else {
                state.leftShift = true
            }
        }

        if flags.contains(.maskCommand) {
            let l = (raw & nxDeviceLCmdMask) != 0
            let r = (raw & nxDeviceRCmdMask) != 0
            if l || r {
                state.leftCommand = l
                state.rightCommand = r
            } else if tracked.leftCommand || tracked.rightCommand {
                state.leftCommand = tracked.leftCommand
                state.rightCommand = tracked.rightCommand
            } else {
                state.leftCommand = true
            }
        }

        return state
    }

    var hasControl: Bool { leftControl || rightControl }
    var hasOption: Bool { leftOption || rightOption }
    var hasShift: Bool { leftShift || rightShift }
    var hasCommand: Bool { leftCommand || rightCommand }

    func matches(_ spec: ModifierSpec, allowExtraShift: Bool = false) -> Bool {
        if !Self.matchSide(spec.control, left: leftControl, right: rightControl) {
            return false
        }
        if !Self.matchSide(spec.option, left: leftOption, right: rightOption) {
            return false
        }
        if !Self.matchSide(spec.command, left: leftCommand, right: rightCommand) {
            return false
        }
        if allowExtraShift && spec.shift == nil {
            // Shift may optionally be held (e.g. Ctrl+Shift+Left for word selection)
            return true
        }
        return Self.matchSide(spec.shift, left: leftShift, right: rightShift)
    }

    private static func matchSide(_ required: ModifierSide?, left: Bool, right: Bool) -> Bool {
        switch required {
        case nil:
            return !left && !right
        case .any:
            return left || right
        case .left:
            return left && !right
        case .right:
            return right && !left
        }
    }

    func toRecordedSpec(preferExactAltGr: Bool = true) -> ModifierSpec {
        var spec = ModifierSpec()
        if leftControl && !rightControl {
            spec.control = .any
        } else if rightControl && !leftControl {
            spec.control = .any
        } else if leftControl && rightControl {
            spec.control = .any
        }

        if rightOption && !leftOption {
            spec.option = preferExactAltGr ? .right : .any
        } else if leftOption && !rightOption {
            spec.option = .any
        } else if leftOption && rightOption {
            spec.option = .any
        }

        if hasShift {
            spec.shift = .any
        }
        if rightCommand && !leftCommand {
            spec.command = .right
        } else if leftCommand && !rightCommand {
            spec.command = .any
        } else if leftCommand && rightCommand {
            spec.command = .any
        }
        return spec
    }
}

// MARK: - Key Representation

enum KeyMatchMode: String, Codable, Hashable, Sendable, CaseIterable, Identifiable {
    case physicalKey
    case layoutCharacter

    var id: String { rawValue }

    var title: String {
        switch self {
        case .physicalKey: return "Physical Key"
        case .layoutCharacter: return "Layout Character"
        }
    }

    var subtitle: String {
        switch self {
        case .physicalKey:
            return "Matches the exact hardware key position regardless of keyboard language."
        case .layoutCharacter:
            return "Follows the character printed by your currently active macOS keyboard layout."
        }
    }
}

struct KeyStroke: Codable, Hashable, Sendable {
    /// macOS hardware virtual keyCode (CGKeyCode / UInt16).
    var keyCode: UInt16
    /// Optional lowercase character on the active layout (for layout-aware matching across languages).
    var character: String?
    /// Required modifiers.
    var modifiers: ModifierSpec
    /// Whether to match by hardware key position or active layout character.
    var matchMode: KeyMatchMode

    init(
        keyCode: UInt16,
        character: String? = nil,
        modifiers: ModifierSpec = .none,
        matchMode: KeyMatchMode = .physicalKey
    ) {
        self.keyCode = keyCode
        self.character = character?.lowercased()
        self.modifiers = modifiers
        self.matchMode = matchMode
    }
}

// MARK: - Mapping Rule

enum RuleCategory: String, Codable, Hashable, Sendable, CaseIterable, Identifiable {
    case character
    case keySwap
    case shortcut
    case block

    var id: String { rawValue }

    var title: String {
        switch self {
        case .character: return "Characters & Symbols"
        case .keySwap: return "Key Swaps & Remaps"
        case .shortcut: return "Action Shortcuts"
        case .block: return "Blocked Actions"
        }
    }

    var shortTitle: String {
        switch self {
        case .character: return "Character"
        case .keySwap: return "Key Swap"
        case .shortcut: return "Shortcut"
        case .block: return "Block"
        }
    }

    var systemImage: String {
        switch self {
        case .character: return "at"
        case .keySwap: return "arrow.left.arrow.right"
        case .shortcut: return "command"
        case .block: return "hand.raised.slash"
        }
    }
}

enum RuleAction: Codable, Hashable, Sendable {
    /// Emits arbitrary Unicode character(s) or text (e.g. "@" from AltGr + V).
    case typeText(String)
    /// Remaps a single key to another physical key (optionally swapping both directions).
    case remapKey(targetKeyCode: UInt16, targetCharacter: String?, bidirectional: Bool)
    /// Remaps a key combination to a target action shortcut (e.g. Ctrl+C -> Cmd+C).
    case sendShortcut(targetKeyCode: UInt16, targetCharacter: String?, targetModifiers: ModifierSpec, passThroughShift: Bool)
    /// Completely blocks/disables an existing key or macOS action shortcut.
    case block

    var category: RuleCategory {
        switch self {
        case .typeText: return .character
        case .remapKey: return .keySwap
        case .sendShortcut: return .shortcut
        case .block: return .block
        }
    }
}

struct KeyMappingRule: Codable, Hashable, Sendable, Identifiable {
    var id: UUID
    var name: String
    var isEnabled: Bool
    var trigger: KeyStroke
    var action: RuleAction
    var groupTag: String?

    init(
        id: UUID = UUID(),
        name: String,
        isEnabled: Bool = true,
        trigger: KeyStroke,
        action: RuleAction,
        groupTag: String? = nil
    ) {
        self.id = id
        self.name = name
        self.isEnabled = isEnabled
        self.trigger = trigger
        self.action = action
        self.groupTag = groupTag
    }

    var category: RuleCategory {
        action.category
    }
}

// MARK: - App Exception & Configuration

struct ExcludedApp: Codable, Hashable, Sendable, Identifiable {
    var id: String { bundleIdentifier }
    var bundleIdentifier: String
    var displayName: String
    /// If true, only Action Shortcuts (like Ctrl+C) are skipped; character & key swaps still work.
    var shortcutsOnly: Bool
}

struct KeyboardConfig: Codable, Sendable {
    var engineEnabled: Bool
    var rules: [KeyMappingRule]
    var excludedApps: [ExcludedApp]
    var launchMenuBarHintShown: Bool

    static let currentVersion = 1
}

// MARK: - Live Event Log Entry (for Built-in Tester)

struct RemapEventLogItem: Identifiable, Sendable {
    let id = UUID()
    let timestamp: Date
    let inputDescription: String
    let outputDescription: String
    let ruleName: String?
    let wasRemapped: Bool
}
