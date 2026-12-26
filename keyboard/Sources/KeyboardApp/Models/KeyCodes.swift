import Foundation
import Carbon.HIToolbox

/// Comprehensive catalog of macOS virtual keyCodes and special key names.
enum KeyCatalog {
    // Letter & digit physical ANSI keycodes (their actual printed character comes from KeyboardLayoutService)
    static let a: UInt16 = UInt16(kVK_ANSI_A)               // 0
    static let s: UInt16 = UInt16(kVK_ANSI_S)               // 1
    static let d: UInt16 = UInt16(kVK_ANSI_D)               // 2
    static let f: UInt16 = UInt16(kVK_ANSI_F)               // 3
    static let h: UInt16 = UInt16(kVK_ANSI_H)               // 4
    static let g: UInt16 = UInt16(kVK_ANSI_G)               // 5
    static let z: UInt16 = UInt16(kVK_ANSI_Z)               // 6
    static let x: UInt16 = UInt16(kVK_ANSI_X)               // 7
    static let c: UInt16 = UInt16(kVK_ANSI_C)               // 8
    static let v: UInt16 = UInt16(kVK_ANSI_V)               // 9
    static let isoSection: UInt16 = UInt16(kVK_ISO_Section) // 10 (left of Z/Y on ISO keyboards, e.g. 'í' on HU, '§' on EN-ISO)
    static let b: UInt16 = UInt16(kVK_ANSI_B)               // 11
    static let q: UInt16 = UInt16(kVK_ANSI_Q)               // 12
    static let w: UInt16 = UInt16(kVK_ANSI_W)               // 13
    static let e: UInt16 = UInt16(kVK_ANSI_E)               // 14
    static let r: UInt16 = UInt16(kVK_ANSI_R)               // 15
    static let y: UInt16 = UInt16(kVK_ANSI_Y)               // 16
    static let t: UInt16 = UInt16(kVK_ANSI_T)               // 17
    static let num1: UInt16 = UInt16(kVK_ANSI_1)            // 18
    static let num2: UInt16 = UInt16(kVK_ANSI_2)            // 19
    static let num3: UInt16 = UInt16(kVK_ANSI_3)            // 20
    static let num4: UInt16 = UInt16(kVK_ANSI_4)            // 21
    static let num6: UInt16 = UInt16(kVK_ANSI_6)            // 22
    static let num5: UInt16 = UInt16(kVK_ANSI_5)            // 23
    static let equal: UInt16 = UInt16(kVK_ANSI_Equal)       // 24
    static let num9: UInt16 = UInt16(kVK_ANSI_9)            // 25
    static let num7: UInt16 = UInt16(kVK_ANSI_7)            // 26
    static let minus: UInt16 = UInt16(kVK_ANSI_Minus)       // 27
    static let num8: UInt16 = UInt16(kVK_ANSI_8)            // 28
    static let num0: UInt16 = UInt16(kVK_ANSI_0)            // 29
    static let rightBracket: UInt16 = UInt16(kVK_ANSI_RightBracket) // 30
    static let o: UInt16 = UInt16(kVK_ANSI_O)               // 31
    static let u: UInt16 = UInt16(kVK_ANSI_U)               // 32
    static let leftBracket: UInt16 = UInt16(kVK_ANSI_LeftBracket)   // 33
    static let i: UInt16 = UInt16(kVK_ANSI_I)               // 34
    static let p: UInt16 = UInt16(kVK_ANSI_P)               // 35
    static let returnKey: UInt16 = UInt16(kVK_Return)       // 36
    static let l: UInt16 = UInt16(kVK_ANSI_L)               // 37
    static let j: UInt16 = UInt16(kVK_ANSI_J)               // 38
    static let quote: UInt16 = UInt16(kVK_ANSI_Quote)       // 39
    static let k: UInt16 = UInt16(kVK_ANSI_K)               // 40
    static let semicolon: UInt16 = UInt16(kVK_ANSI_Semicolon) // 41
    static let backslash: UInt16 = UInt16(kVK_ANSI_Backslash) // 42
    static let comma: UInt16 = UInt16(kVK_ANSI_Comma)       // 43
    static let slash: UInt16 = UInt16(kVK_ANSI_Slash)       // 44
    static let n: UInt16 = UInt16(kVK_ANSI_N)               // 45
    static let m: UInt16 = UInt16(kVK_ANSI_M)               // 46
    static let period: UInt16 = UInt16(kVK_ANSI_Period)     // 47
    static let tab: UInt16 = UInt16(kVK_Tab)                // 48
    static let space: UInt16 = UInt16(kVK_Space)            // 49
    static let grave: UInt16 = UInt16(kVK_ANSI_Grave)       // 50
    static let delete: UInt16 = UInt16(kVK_Delete)          // 51 (Backspace)
    static let escape: UInt16 = UInt16(kVK_Escape)          // 53
    static let forwardDelete: UInt16 = UInt16(kVK_ForwardDelete) // 117
    static let home: UInt16 = UInt16(kVK_Home)              // 115
    static let end: UInt16 = UInt16(kVK_End)                // 119
    static let pageUp: UInt16 = UInt16(kVK_PageUp)          // 116
    static let pageDown: UInt16 = UInt16(kVK_PageDown)      // 121
    static let leftArrow: UInt16 = UInt16(kVK_LeftArrow)    // 123
    static let rightArrow: UInt16 = UInt16(kVK_RightArrow)  // 124
    static let downArrow: UInt16 = UInt16(kVK_DownArrow)    // 125
    static let upArrow: UInt16 = UInt16(kVK_UpArrow)        // 126

    // Modifier keyCodes
    static let rightCommand: UInt16 = UInt16(kVK_RightCommand) // 54
    static let command: UInt16 = UInt16(kVK_Command)           // 55
    static let shift: UInt16 = UInt16(kVK_Shift)               // 56
    static let capsLock: UInt16 = UInt16(kVK_CapsLock)         // 57
    static let option: UInt16 = UInt16(kVK_Option)             // 58
    static let control: UInt16 = UInt16(kVK_Control)           // 59
    static let rightShift: UInt16 = UInt16(kVK_RightShift)     // 60
    static let rightOption: UInt16 = UInt16(kVK_RightOption)   // 61
    static let rightControl: UInt16 = UInt16(kVK_RightControl) // 62
    static let functionKey: UInt16 = UInt16(kVK_Function)      // 63

    static let modifierKeyCodes: Set<UInt16> = [
        rightCommand, command, shift, capsLock, option, control,
        rightShift, rightOption, rightControl, functionKey
    ]

    static let specialKeyNames: [UInt16: String] = [
        UInt16(kVK_Return): "Return",
        UInt16(kVK_Tab): "Tab",
        UInt16(kVK_Space): "Space",
        UInt16(kVK_Delete): "⌫",
        UInt16(kVK_Escape): "Esc",
        UInt16(kVK_ForwardDelete): "⌦",
        UInt16(kVK_Home): "Home",
        UInt16(kVK_End): "End",
        UInt16(kVK_PageUp): "PgUp",
        UInt16(kVK_PageDown): "PgDn",
        UInt16(kVK_LeftArrow): "←",
        UInt16(kVK_RightArrow): "→",
        UInt16(kVK_DownArrow): "↓",
        UInt16(kVK_UpArrow): "↑",
        UInt16(kVK_F1): "F1",
        UInt16(kVK_F2): "F2",
        UInt16(kVK_F3): "F3",
        UInt16(kVK_F4): "F4",
        UInt16(kVK_F5): "F5",
        UInt16(kVK_F6): "F6",
        UInt16(kVK_F7): "F7",
        UInt16(kVK_F8): "F8",
        UInt16(kVK_F9): "F9",
        UInt16(kVK_F10): "F10",
        UInt16(kVK_F11): "F11",
        UInt16(kVK_F12): "F12",
        UInt16(kVK_F13): "F13",
        UInt16(kVK_F14): "F14",
        UInt16(kVK_F15): "F15",
        UInt16(kVK_F16): "F16",
        UInt16(kVK_F17): "F17",
        UInt16(kVK_F18): "F18",
        UInt16(kVK_F19): "F19",
        UInt16(kVK_F20): "F20",
        UInt16(kVK_CapsLock): "Caps Lock",
        UInt16(kVK_ANSI_Keypad0): "Num 0",
        UInt16(kVK_ANSI_Keypad1): "Num 1",
        UInt16(kVK_ANSI_Keypad2): "Num 2",
        UInt16(kVK_ANSI_Keypad3): "Num 3",
        UInt16(kVK_ANSI_Keypad4): "Num 4",
        UInt16(kVK_ANSI_Keypad5): "Num 5",
        UInt16(kVK_ANSI_Keypad6): "Num 6",
        UInt16(kVK_ANSI_Keypad7): "Num 7",
        UInt16(kVK_ANSI_Keypad8): "Num 8",
        UInt16(kVK_ANSI_Keypad9): "Num 9",
        UInt16(kVK_ANSI_KeypadDecimal): "Num .",
        UInt16(kVK_ANSI_KeypadMultiply): "Num *",
        UInt16(kVK_ANSI_KeypadPlus): "Num +",
        UInt16(kVK_ANSI_KeypadClear): "Clear",
        UInt16(kVK_ANSI_KeypadDivide): "Num /",
        UInt16(kVK_ANSI_KeypadEnter): "Enter",
        UInt16(kVK_ANSI_KeypadMinus): "Num -",
        UInt16(kVK_ANSI_KeypadEquals): "Num ="
    ]

    static let fallbackUSNames: [UInt16: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
        10: "§", 11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T",
        18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9",
        26: "7", 27: "-", 28: "8", 29: "0", 30: "]", 31: "O", 32: "U", 33: "[",
        34: "I", 35: "P", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";", 42: "\\",
        43: ",", 44: "/", 45: "N", 46: "M", 47: ".", 50: "`"
    ]

    static func isModifier(_ keyCode: UInt16) -> Bool {
        modifierKeyCodes.contains(keyCode)
    }

    static func fallbackName(for keyCode: UInt16) -> String {
        if let special = specialKeyNames[keyCode] { return special }
        if let us = fallbackUSNames[keyCode] { return us }
        return "Key \(keyCode)"
    }
}

/// Visual keyboard layout row definition (supports ISO key next to Left Shift so Hungarian/EU keyboards render authentically).
struct VisualKeyDef: Identifiable, Hashable {
    let id: String
    let keyCode: UInt16
    let width: CGFloat
    let fixedLabel: String?
    let isModifier: Bool

    init(_ keyCode: UInt16, width: CGFloat = 1.0, fixedLabel: String? = nil, isModifier: Bool = false) {
        self.id = "\(keyCode)-\(fixedLabel ?? "")"
        self.keyCode = keyCode
        self.width = width
        self.fixedLabel = fixedLabel
        self.isModifier = isModifier
    }

    static let keyboardRows: [[VisualKeyDef]] = [
        // Row 1: Number row
        [
            VisualKeyDef(KeyCatalog.grave, width: 1.0),
            VisualKeyDef(KeyCatalog.num1),
            VisualKeyDef(KeyCatalog.num2),
            VisualKeyDef(KeyCatalog.num3),
            VisualKeyDef(KeyCatalog.num4),
            VisualKeyDef(KeyCatalog.num5),
            VisualKeyDef(KeyCatalog.num6),
            VisualKeyDef(KeyCatalog.num7),
            VisualKeyDef(KeyCatalog.num8),
            VisualKeyDef(KeyCatalog.num9),
            VisualKeyDef(KeyCatalog.num0),
            VisualKeyDef(KeyCatalog.minus),
            VisualKeyDef(KeyCatalog.equal),
            VisualKeyDef(KeyCatalog.delete, width: 1.8, fixedLabel: "⌫")
        ],
        // Row 2: Top alpha row
        [
            VisualKeyDef(KeyCatalog.tab, width: 1.45, fixedLabel: "Tab"),
            VisualKeyDef(KeyCatalog.q),
            VisualKeyDef(KeyCatalog.w),
            VisualKeyDef(KeyCatalog.e),
            VisualKeyDef(KeyCatalog.r),
            VisualKeyDef(KeyCatalog.t),
            VisualKeyDef(KeyCatalog.y),
            VisualKeyDef(KeyCatalog.u),
            VisualKeyDef(KeyCatalog.i),
            VisualKeyDef(KeyCatalog.o),
            VisualKeyDef(KeyCatalog.p),
            VisualKeyDef(KeyCatalog.leftBracket),
            VisualKeyDef(KeyCatalog.rightBracket),
            VisualKeyDef(KeyCatalog.backslash, width: 1.35)
        ],
        // Row 3: Home row
        [
            VisualKeyDef(KeyCatalog.capsLock, width: 1.75, fixedLabel: "Caps", isModifier: true),
            VisualKeyDef(KeyCatalog.a),
            VisualKeyDef(KeyCatalog.s),
            VisualKeyDef(KeyCatalog.d),
            VisualKeyDef(KeyCatalog.f),
            VisualKeyDef(KeyCatalog.g),
            VisualKeyDef(KeyCatalog.h),
            VisualKeyDef(KeyCatalog.j),
            VisualKeyDef(KeyCatalog.k),
            VisualKeyDef(KeyCatalog.l),
            VisualKeyDef(KeyCatalog.semicolon),
            VisualKeyDef(KeyCatalog.quote),
            VisualKeyDef(KeyCatalog.returnKey, width: 2.05, fixedLabel: "Return")
        ],
        // Row 4: Bottom alpha row (includes ISO key next to Left Shift for HU/DE/EU keyboards!)
        [
            VisualKeyDef(KeyCatalog.shift, width: 1.25, fixedLabel: "⇧", isModifier: true),
            VisualKeyDef(KeyCatalog.isoSection, width: 1.0),
            VisualKeyDef(KeyCatalog.z),
            VisualKeyDef(KeyCatalog.x),
            VisualKeyDef(KeyCatalog.c),
            VisualKeyDef(KeyCatalog.v),
            VisualKeyDef(KeyCatalog.b),
            VisualKeyDef(KeyCatalog.n),
            VisualKeyDef(KeyCatalog.m),
            VisualKeyDef(KeyCatalog.comma),
            VisualKeyDef(KeyCatalog.period),
            VisualKeyDef(KeyCatalog.slash),
            VisualKeyDef(KeyCatalog.rightShift, width: 2.55, fixedLabel: "⇧", isModifier: true)
        ],
        // Row 5: Modifiers & arrows
        [
            VisualKeyDef(KeyCatalog.control, width: 1.3, fixedLabel: "⌃ Ctrl", isModifier: true),
            VisualKeyDef(KeyCatalog.option, width: 1.2, fixedLabel: "⌥ Opt", isModifier: true),
            VisualKeyDef(KeyCatalog.command, width: 1.4, fixedLabel: "⌘ Cmd", isModifier: true),
            VisualKeyDef(KeyCatalog.space, width: 5.2, fixedLabel: "Space"),
            VisualKeyDef(KeyCatalog.rightCommand, width: 1.35, fixedLabel: "⌘", isModifier: true),
            VisualKeyDef(KeyCatalog.rightOption, width: 1.55, fixedLabel: "AltGr ⌥", isModifier: true),
            VisualKeyDef(KeyCatalog.leftArrow, width: 0.95, fixedLabel: "←"),
            VisualKeyDef(KeyCatalog.upArrow, width: 0.95, fixedLabel: "↑"),
            VisualKeyDef(KeyCatalog.downArrow, width: 0.95, fixedLabel: "↓"),
            VisualKeyDef(KeyCatalog.rightArrow, width: 0.95, fixedLabel: "→")
        ]
    ]
}
