import Foundation
import Carbon.HIToolbox

/// Immutable, Sendable snapshot of the currently active macOS keyboard layout.
struct KeyboardLayoutSnapshot: Sendable, Equatable {
    let sourceID: String
    let localizedName: String
    let keyCodeToChar: [UInt16: String]
    let keyCodeToShiftedChar: [UInt16: String]
    let charToKeyCode: [String: UInt16]

    static let empty = KeyboardLayoutSnapshot(
        sourceID: "unknown",
        localizedName: "System Layout",
        keyCodeToChar: [:],
        keyCodeToShiftedChar: [:],
        charToKeyCode: [:]
    )

    /// Human-readable key label for UI keycaps (e.g. "Z", "Ö", "Í", "⌫", "Space").
    func displayLabel(for keyCode: UInt16) -> String {
        if let special = KeyCatalog.specialKeyNames[keyCode] {
            return special
        }
        if let ch = keyCodeToChar[keyCode], !ch.isEmpty {
            let trimmed = ch.trimmingCharacters(in: .controlCharacters)
            if !trimmed.isEmpty {
                return trimmed.uppercased()
            }
        }
        return KeyCatalog.fallbackName(for: keyCode)
    }

    /// Lowercase unshifted character for layout-aware matching.
    func lowercaseCharacter(for keyCode: UInt16) -> String? {
        guard !KeyCatalog.isModifier(keyCode), KeyCatalog.specialKeyNames[keyCode] == nil else {
            return nil
        }
        guard let ch = keyCodeToChar[keyCode], !ch.isEmpty else { return nil }
        return ch.lowercased()
    }

    func shiftedLabel(for keyCode: UInt16) -> String? {
        guard let ch = keyCodeToShiftedChar[keyCode], !ch.isEmpty else { return nil }
        let normal = keyCodeToChar[keyCode] ?? ""
        if ch.lowercased() == normal.lowercased() {
            return nil
        }
        return ch
    }

    func keyCode(forCharacter char: String) -> UInt16? {
        charToKeyCode[char.lowercased()]
    }

    func describeKeyStroke(_ stroke: KeyStroke) -> String {
        var parts = stroke.modifiers.shortSymbols
        if stroke.matchMode == .layoutCharacter, let char = stroke.character, !char.isEmpty {
            parts.append(char.uppercased())
        } else {
            parts.append(displayLabel(for: stroke.keyCode))
        }
        return parts.joined(separator: " + ")
    }

    func keyCapTokens(for stroke: KeyStroke) -> [String] {
        var tokens = stroke.modifiers.shortSymbols
        if stroke.matchMode == .layoutCharacter, let char = stroke.character, !char.isEmpty {
            tokens.append(char.uppercased())
        } else {
            tokens.append(displayLabel(for: stroke.keyCode))
        }
        return tokens
    }
}

/// Reads the active macOS keyboard layout (Hungarian, English, German, French, etc.) safely on MainActor.
@MainActor
final class KeyboardLayoutService {
    private(set) var snapshot: KeyboardLayoutSnapshot = .empty
    var onLayoutChanged: ((KeyboardLayoutSnapshot) -> Void)?
    nonisolated(unsafe) private var observer: NSObjectProtocol?

    init() {
        refresh()
        let name = NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String)
        observer = DistributedNotificationCenter.default().addObserver(
            forName: name,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
    }

    deinit {
        if let observer {
            DistributedNotificationCenter.default().removeObserver(observer)
        }
    }

    func refresh() {
        let newSnapshot = Self.captureCurrentLayout()
        if newSnapshot != snapshot {
            snapshot = newSnapshot
            onLayoutChanged?(newSnapshot)
        }
    }

    private static func captureCurrentLayout() -> KeyboardLayoutSnapshot {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue() else {
            return .empty
        }

        let sourceID: String
        if let rawID = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) {
            sourceID = Unmanaged<CFString>.fromOpaque(rawID).takeUnretainedValue() as String
        } else {
            sourceID = "unknown"
        }

        let localizedName: String
        if let rawName = TISGetInputSourceProperty(source, kTISPropertyLocalizedName) {
            localizedName = Unmanaged<CFString>.fromOpaque(rawName).takeUnretainedValue() as String
        } else {
            localizedName = sourceID
        }

        guard let rawLayoutData = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else {
            return KeyboardLayoutSnapshot(
                sourceID: sourceID,
                localizedName: localizedName,
                keyCodeToChar: [:],
                keyCodeToShiftedChar: [:],
                charToKeyCode: [:]
            )
        }

        let cfData = Unmanaged<CFData>.fromOpaque(rawLayoutData).takeUnretainedValue()
        guard let bytePtr = CFDataGetBytePtr(cfData) else {
            return KeyboardLayoutSnapshot(
                sourceID: sourceID,
                localizedName: localizedName,
                keyCodeToChar: [:],
                keyCodeToShiftedChar: [:],
                charToKeyCode: [:]
            )
        }

        let layoutPtr = bytePtr.withMemoryRebound(to: UCKeyboardLayout.self, capacity: 1) { $0 }
        let keyboardType = UInt32(LMGetKbdType())
        let shiftModState = UInt32((shiftKey >> 8) & 0xFF)

        var keyCodeToChar: [UInt16: String] = [:]
        var keyCodeToShiftedChar: [UInt16: String] = [:]
        var charToKeyCode: [String: UInt16] = [:]

        // Scan primary keys first (0...50) so they win reverse lookup over numpad keys (65...92).
        let primaryOrder: [UInt16] = Array(0...50) + Array(51..<128)

        for keyCode in primaryOrder {
            if KeyCatalog.isModifier(keyCode) || KeyCatalog.specialKeyNames[keyCode] != nil {
                continue
            }

            if let normal = translate(keyCode: keyCode, modifierKeyState: 0, keyboardType: keyboardType, layoutPtr: layoutPtr),
               !normal.isEmpty {
                keyCodeToChar[keyCode] = normal
                let lowered = normal.lowercased()
                if charToKeyCode[lowered] == nil {
                    charToKeyCode[lowered] = keyCode
                }
            }

            if let shifted = translate(keyCode: keyCode, modifierKeyState: shiftModState, keyboardType: keyboardType, layoutPtr: layoutPtr),
               !shifted.isEmpty {
                keyCodeToShiftedChar[keyCode] = shifted
            }
        }

        return KeyboardLayoutSnapshot(
            sourceID: sourceID,
            localizedName: localizedName,
            keyCodeToChar: keyCodeToChar,
            keyCodeToShiftedChar: keyCodeToShiftedChar,
            charToKeyCode: charToKeyCode
        )
    }

    private static func translate(
        keyCode: UInt16,
        modifierKeyState: UInt32,
        keyboardType: UInt32,
        layoutPtr: UnsafePointer<UCKeyboardLayout>
    ) -> String? {
        var deadKeyState: UInt32 = 0
        var chars = [UniChar](repeating: 0, count: 8)
        var actualLength: Int = 0

        let status = UCKeyTranslate(
            layoutPtr,
            keyCode,
            UInt16(kUCKeyActionDisplay),
            modifierKeyState,
            keyboardType,
            OptionBits(kUCKeyTranslateNoDeadKeysBit),
            &deadKeyState,
            chars.count,
            &actualLength,
            &chars
        )

        if status == noErr && actualLength > 0 {
            let str = String(utf16CodeUnits: chars, count: actualLength)
            return str.trimmingCharacters(in: .controlCharacters)
        }

        // Fallback for dead keys (e.g. accent keys on Hungarian/German/US-Intl layouts)
        if deadKeyState != 0 {
            var resolvedLength: Int = 0
            let deadStatus = UCKeyTranslate(
                layoutPtr,
                UInt16(kVK_Space),
                UInt16(kUCKeyActionDown),
                0,
                keyboardType,
                0,
                &deadKeyState,
                chars.count,
                &resolvedLength,
                &chars
            )
            if deadStatus == noErr && resolvedLength > 0 {
                return String(utf16CodeUnits: chars, count: resolvedLength)
                    .trimmingCharacters(in: .controlCharacters)
            }
        }

        return nil
    }
}
