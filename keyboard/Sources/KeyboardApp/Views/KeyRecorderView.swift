import SwiftUI
import AppKit

/// Interactive key & shortcut recorder that pauses the remapping engine while recording
/// and accurately distinguishes Right Option (AltGr) from Left Option.
struct KeyRecorderView: View {
    let title: String
    let allowModifiers: Bool
    let layout: KeyboardLayoutSnapshot
    @Binding var keyStroke: KeyStroke?
    var onRecordingStateChanged: (Bool) -> Void

    @ViewState private var isListening = false
    @ViewState private var localMonitor: Any? = nil
    @ViewState private var trackedMods = HeldModifiersState()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !title.isEmpty || isListening {
                HStack {
                    if !title.isEmpty {
                        Text(title)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if isListening {
                        Text("Press a key\(allowModifiers ? " or combo" : "")… (Esc to cancel)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Color.accentColor)
                    }
                }
            }

            HStack(spacing: 8) {
                Button {
                    if isListening {
                        stopListening()
                    } else {
                        startListening()
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: isListening ? "record.circle.fill" : "keyboard")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(isListening ? Color.red : Color.accentColor)
                            .symbolEffect(.pulse, isActive: isListening)

                        if isListening {
                            Text("Listening for key press…")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.primary)
                        } else if let stroke = keyStroke {
                            KeycapComboView(
                                tokens: allowModifiers
                                    ? layout.keyCapTokens(for: stroke)
                                    : [displaySingleKey(for: stroke)],
                                accent: .accentColor
                            )
                        } else {
                            Text("Click Record and press a key\(allowModifiers ? " or combo" : "")…")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Text(isListening ? "Cancel" : "Record")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(isListening ? .red : .secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.primary.opacity(0.07)))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .liquidGlass(
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous),
                        interactive: true,
                        tint: isListening ? .accentColor : nil
                    )
                }
                .buttonStyle(.plain)

                if keyStroke != nil && !isListening {
                    GlassIconButton(systemName: "xmark", helpText: "Clear") {
                        keyStroke = nil
                    }
                }
            }

            // Quick modifier refinement chips when in combo mode and a key is recorded
            if allowModifiers, let stroke = keyStroke {
                HStack(spacing: 6) {
                    modifierToggleChip(
                        label: "⌃ Ctrl",
                        isOn: stroke.modifiers.control != nil
                    ) {
                        var updated = stroke
                        updated.modifiers.control = updated.modifiers.control == nil ? .any : nil
                        keyStroke = updated
                    }

                    modifierToggleChip(
                        label: stroke.modifiers.option == .right ? "AltGr (R⌥)" : (stroke.modifiers.option == .left ? "Left ⌥" : "⌥ Option"),
                        isOn: stroke.modifiers.option != nil,
                        highlight: stroke.modifiers.option == .right ? .blue : .accentColor
                    ) {
                        var updated = stroke
                        switch updated.modifiers.option {
                        case nil: updated.modifiers.option = .right
                        case .right: updated.modifiers.option = .any
                        case .any: updated.modifiers.option = .left
                        case .left: updated.modifiers.option = nil
                        }
                        keyStroke = updated
                    }

                    modifierToggleChip(
                        label: "⇧ Shift",
                        isOn: stroke.modifiers.shift != nil
                    ) {
                        var updated = stroke
                        updated.modifiers.shift = updated.modifiers.shift == nil ? .any : nil
                        keyStroke = updated
                    }

                    modifierToggleChip(
                        label: stroke.modifiers.command == .right ? "Right ⌘" : (stroke.modifiers.command == .left ? "Left ⌘" : "⌘ Cmd"),
                        isOn: stroke.modifiers.command != nil,
                        highlight: stroke.modifiers.command == .right ? .purple : .accentColor
                    ) {
                        var updated = stroke
                        switch updated.modifiers.command {
                        case nil: updated.modifiers.command = .right
                        case .right: updated.modifiers.command = .any
                        case .any: updated.modifiers.command = .left
                        case .left: updated.modifiers.command = nil
                        }
                        keyStroke = updated
                    }

                    Spacer()

                    Text("KeyCode \(stroke.keyCode)")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .onDisappear {
            stopListening()
        }
    }

    private func displaySingleKey(for stroke: KeyStroke) -> String {
        if stroke.matchMode == .layoutCharacter, let ch = stroke.character, !ch.isEmpty {
            return ch.uppercased()
        }
        return layout.displayLabel(for: stroke.keyCode)
    }

    private func modifierToggleChip(
        label: String,
        isOn: Bool,
        highlight: Color = .accentColor,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(isOn ? highlight : .secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background {
                    Capsule()
                        .fill(isOn ? highlight.opacity(0.16) : Color.primary.opacity(0.06))
                        .overlay {
                            Capsule()
                                .strokeBorder(isOn ? highlight.opacity(0.4) : Color.primary.opacity(0.1), lineWidth: 0.75)
                        }
                }
        }
        .buttonStyle(.plain)
    }

    private func startListening() {
        isListening = true
        trackedMods = HeldModifiersState()
        onRecordingStateChanged(true)

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { event in
            if event.type == .flagsChanged {
                let kc = event.keyCode
                let cgFlags = event.cgEvent?.flags ?? CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue))
                updateTracked(keyCode: kc, flags: cgFlags)
                return nil
            }

            if event.type == .keyDown {
                let kc = event.keyCode
                if KeyCatalog.isModifier(kc) {
                    return nil
                }

                let cgFlags = event.cgEvent?.flags ?? CGEventFlags(rawValue: UInt64(event.modifierFlags.rawValue))
                let held = HeldModifiersState.from(flags: cgFlags, tracked: trackedMods)

                // Plain Escape cancels recording; Escape with modifiers records the combo
                if kc == KeyCatalog.escape && !held.hasControl && !held.hasOption && !held.hasShift && !held.hasCommand {
                    stopListening()
                    return nil
                }

                let char = layout.lowercaseCharacter(for: kc)
                let currentMatchMode = keyStroke?.matchMode ?? (allowModifiers ? .physicalKey : .physicalKey)
                if allowModifiers {
                    keyStroke = KeyStroke(
                        keyCode: kc,
                        character: char,
                        modifiers: held.toRecordedSpec(preferExactAltGr: true),
                        matchMode: currentMatchMode
                    )
                } else {
                    keyStroke = KeyStroke(
                        keyCode: kc,
                        character: char,
                        modifiers: .none,
                        matchMode: .physicalKey
                    )
                }

                stopListening()
                return nil
            }

            return event
        }
    }

    private func stopListening() {
        if let monitor = localMonitor {
            NSEvent.removeMonitor(monitor)
            localMonitor = nil
        }
        if isListening {
            isListening = false
            onRecordingStateChanged(false)
        }
    }

    private func updateTracked(keyCode: UInt16, flags: CGEventFlags) {
        if !flags.contains(.maskControl) { trackedMods.leftControl = false; trackedMods.rightControl = false }
        if !flags.contains(.maskAlternate) { trackedMods.leftOption = false; trackedMods.rightOption = false }
        if !flags.contains(.maskShift) { trackedMods.leftShift = false; trackedMods.rightShift = false }
        if !flags.contains(.maskCommand) { trackedMods.leftCommand = false; trackedMods.rightCommand = false }

        switch keyCode {
        case KeyCatalog.control: trackedMods.leftControl = flags.contains(.maskControl)
        case KeyCatalog.rightControl: trackedMods.rightControl = flags.contains(.maskControl)
        case KeyCatalog.option: trackedMods.leftOption = flags.contains(.maskAlternate)
        case KeyCatalog.rightOption: trackedMods.rightOption = flags.contains(.maskAlternate)
        case KeyCatalog.shift: trackedMods.leftShift = flags.contains(.maskShift)
        case KeyCatalog.rightShift: trackedMods.rightShift = flags.contains(.maskShift)
        case KeyCatalog.command: trackedMods.leftCommand = flags.contains(.maskCommand)
        case KeyCatalog.rightCommand: trackedMods.rightCommand = flags.contains(.maskCommand)
        default: break
        }
    }
}
