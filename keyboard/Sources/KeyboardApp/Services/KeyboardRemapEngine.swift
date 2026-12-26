import Foundation
import CoreGraphics
import ApplicationServices
import os

struct EngineSnapshot: Sendable {
    var enabled: Bool = true
    var pausedForRecording: Bool = false
    var rules: [KeyMappingRule] = []
    var excludedApps: [ExcludedApp] = []
    var frontmostBundleID: String = ""
    var layout: KeyboardLayoutSnapshot = .empty
    var observeLiveKeys: Bool = false
}

struct LiveKeyFeedback: Sendable {
    let keyCode: UInt16
    let isKeyDown: Bool
    let logItem: RemapEventLogItem?
}

/// Low-latency system-wide keyboard remapping engine backed by a dedicated-thread CGEventTap.
final class KeyboardRemapEngine: @unchecked Sendable {
    /// Custom marker stamped onto every synthetic CGEvent we emit so our tap never re-processes its own output.
    private static let syntheticEventMarker: Int64 = 0x4B42_5244_4D41_5050 // "KBRDMAPP"

    private let snapshotLock = OSAllocatedUnfairLock(initialState: EngineSnapshot())
    private var tapThread: Thread?
    private var tapRunLoop: CFRunLoop?
    private var eventTap: CFMachPort?
    private var isRunning = false

    // Tap-thread-only state (only accessed on tapThread inside handleEvent)
    private var trackedModifiers = HeldModifiersState()
    private enum ActiveKeyOutcome {
        case suppressOnly
        case remappedKey(targetKeyCode: UInt16, fixedFlags: CGEventFlags?)
    }
    private var activeRemaps: [UInt16: ActiveKeyOutcome] = [:]

    var onFeedback: (@Sendable (LiveKeyFeedback) -> Void)?
    var onTapStateChanged: (@Sendable (Bool, String?) -> Void)?

    func updateSnapshot(_ transform: @Sendable (inout EngineSnapshot) -> Void) {
        snapshotLock.withLock(transform)
    }

    func start() {
        guard !isRunning else { return }
        guard AXIsProcessTrusted() else {
            onTapStateChanged?(false, "Accessibility permission is required to remap keys system-wide.")
            return
        }

        isRunning = true
        let thread = Thread { [weak self] in
            self?.runEventTapLoop()
        }
        thread.name = "com.csabicsongor.mac.keyboard.eventtap"
        thread.qualityOfService = .userInteractive
        tapThread = thread
        thread.start()
    }

    func stop() {
        isRunning = false
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let rl = tapRunLoop {
            CFRunLoopStop(rl)
        }
        tapThread = nil
        tapRunLoop = nil
        eventTap = nil
        onTapStateChanged?(false, nil)
    }

    private func runEventTapLoop() {
        let mask: CGEventMask =
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.keyUp.rawValue) |
            (1 << CGEventType.flagsChanged.rawValue)

        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        let callback: CGEventTapCallBack = { proxy, type, event, refcon in
            guard let refcon else {
                return Unmanaged.passUnretained(event)
            }
            let engine = Unmanaged<KeyboardRemapEngine>.fromOpaque(refcon).takeUnretainedValue()
            return engine.handleEvent(proxy: proxy, type: type, event: event)
        }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: userInfo
        ) else {
            isRunning = false
            onTapStateChanged?(false, "Could not start keyboard tap. Please grant Accessibility permission and toggle the engine on.")
            return
        }

        eventTap = tap
        let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        let currentLoop = CFRunLoopGetCurrent()
        tapRunLoop = currentLoop
        CFRunLoopAddSource(currentLoop, runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        onTapStateChanged?(true, nil)

        CFRunLoopRun()

        CFMachPortInvalidate(tap)
        eventTap = nil
        tapRunLoop = nil
        isRunning = false
    }

    // MARK: - Event Processing (Tap Thread)

    private func handleEvent(
        proxy: CGEventTapProxy,
        type: CGEventType,
        event: CGEvent
    ) -> Unmanaged<CGEvent>? {
        // Automatically re-enable if macOS disables the tap due to momentary load
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap, isRunning {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        // Never re-process synthetic events we generated
        if event.getIntegerValueField(.eventSourceUserData) == Self.syntheticEventMarker {
            return Unmanaged.passUnretained(event)
        }

        let rawKeyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))

        // Track exact left/right physical modifier keys on flagsChanged
        if type == .flagsChanged {
            updateTrackedModifiers(keyCode: rawKeyCode, flags: event.flags)
            let snap = snapshotLock.withLock { $0 }
            if snap.observeLiveKeys {
                let isDown = isModifierKeyDown(keyCode: rawKeyCode)
                onFeedback?(LiveKeyFeedback(keyCode: rawKeyCode, isKeyDown: isDown, logItem: nil))
            }
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown || type == .keyUp else {
            return Unmanaged.passUnretained(event)
        }

        let snapshot = snapshotLock.withLock { $0 }

        // Always handle keyUp for previously remapped keys so no key ever gets stuck,
        // even if the user released modifiers early or switched state mid-press.
        if type == .keyUp {
            if snapshot.observeLiveKeys {
                onFeedback?(LiveKeyFeedback(keyCode: rawKeyCode, isKeyDown: false, logItem: nil))
            }
            if let active = activeRemaps.removeValue(forKey: rawKeyCode) {
                switch active {
                case .suppressOnly:
                    return nil
                case let .remappedKey(targetKeyCode, fixedFlags):
                    if let fixedFlags {
                        postKeyEvent(
                            keyCode: targetKeyCode,
                            keyDown: false,
                            flags: fixedFlags,
                            isAutorepeat: false,
                            keyboardType: event.getIntegerValueField(.keyboardEventKeyboardType)
                        )
                        return nil
                    } else {
                        event.setIntegerValueField(.keyboardEventKeycode, value: Int64(targetKeyCode))
                        return Unmanaged.passUnretained(event)
                    }
                }
            }
            return Unmanaged.passUnretained(event)
        }

        // From here on, type == .keyDown
        let currentMods = HeldModifiersState.from(flags: event.flags, tracked: trackedModifiers)
        let isAutorepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0

        // If disabled or paused while recording a key inside our UI, pass straight through
        if !snapshot.enabled || snapshot.pausedForRecording {
            if snapshot.observeLiveKeys {
                let inputDesc = describeInput(keyCode: rawKeyCode, mods: currentMods, layout: snapshot.layout)
                let item = RemapEventLogItem(
                    timestamp: Date(),
                    inputDescription: inputDesc,
                    outputDescription: inputDesc,
                    ruleName: nil,
                    wasRemapped: false
                )
                onFeedback?(LiveKeyFeedback(keyCode: rawKeyCode, isKeyDown: true, logItem: item))
            }
            return Unmanaged.passUnretained(event)
        }

        // Check app exclusion rules
        let exclusion = snapshot.excludedApps.first { $0.bundleIdentifier == snapshot.frontmostBundleID }
        if let exclusion, !exclusion.shortcutsOnly {
            if snapshot.observeLiveKeys {
                let inputDesc = describeInput(keyCode: rawKeyCode, mods: currentMods, layout: snapshot.layout)
                onFeedback?(LiveKeyFeedback(
                    keyCode: rawKeyCode,
                    isKeyDown: true,
                    logItem: RemapEventLogItem(
                        timestamp: Date(),
                        inputDescription: inputDesc,
                        outputDescription: "\(inputDesc) (App excluded)",
                        ruleName: nil,
                        wasRemapped: false
                    )
                ))
            }
            return Unmanaged.passUnretained(event)
        }
        let skipShortcuts = exclusion?.shortcutsOnly ?? false

        // --- STAGE 1: Single-key Hardware Remap / Bidirectional Swap ---
        var effectiveKeyCode = rawKeyCode
        var stage1Rule: KeyMappingRule? = nil

        for rule in snapshot.rules where rule.isEnabled {
            guard case let .remapKey(targetKeyCode, targetCharacter, bidirectional) = rule.action else {
                continue
            }
            if matchesSingleKey(
                keyCode: rawKeyCode,
                ruleKeyCode: rule.trigger.keyCode,
                ruleChar: rule.trigger.character,
                matchMode: rule.trigger.matchMode,
                layout: snapshot.layout
            ) {
                effectiveKeyCode = resolveTargetKeyCode(
                    targetKeyCode: targetKeyCode,
                    targetCharacter: targetCharacter,
                    matchMode: rule.trigger.matchMode,
                    layout: snapshot.layout
                )
                stage1Rule = rule
                break
            } else if bidirectional && matchesSingleKey(
                keyCode: rawKeyCode,
                ruleKeyCode: targetKeyCode,
                ruleChar: targetCharacter,
                matchMode: rule.trigger.matchMode,
                layout: snapshot.layout
            ) {
                effectiveKeyCode = resolveTargetKeyCode(
                    targetKeyCode: rule.trigger.keyCode,
                    targetCharacter: rule.trigger.character,
                    matchMode: rule.trigger.matchMode,
                    layout: snapshot.layout
                )
                stage1Rule = rule
                break
            }
        }

        // --- STAGE 2: Character / Symbol & Action Shortcut Combos ---
        // Check both the swapped logical key AND the raw physical key so Action shortcuts
        // and AltGr symbols can be layered on top of swapped keys seamlessly.
        let stage2Match: KeyMappingRule?
        if effectiveKeyCode == rawKeyCode {
            stage2Match = findBestComboRule(
                rules: snapshot.rules,
                keyCode: effectiveKeyCode,
                mods: currentMods,
                layout: snapshot.layout,
                skipShortcuts: skipShortcuts
            )
        } else {
            let swappedMatch = findBestComboRule(
                rules: snapshot.rules,
                keyCode: effectiveKeyCode,
                mods: currentMods,
                layout: snapshot.layout,
                skipShortcuts: skipShortcuts
            )
            let rawMatch = findBestComboRule(
                rules: snapshot.rules,
                keyCode: rawKeyCode,
                mods: currentMods,
                layout: snapshot.layout,
                skipShortcuts: skipShortcuts
            )
            if let rawMatch, let swappedMatch {
                // If a rule is explicitly bound to the physical key, prefer it; otherwise prefer the swapped layout character match.
                if rawMatch.trigger.matchMode == .physicalKey && swappedMatch.trigger.matchMode != .physicalKey {
                    stage2Match = rawMatch
                } else {
                    stage2Match = swappedMatch
                }
            } else {
                stage2Match = swappedMatch ?? rawMatch
            }
        }

        if let rule = stage2Match {
            switch rule.action {
            case let .typeText(text):
                activeRemaps[rawKeyCode] = .suppressOnly
                postUnicodeText(text)
                if snapshot.observeLiveKeys {
                    let inputDesc = describeInput(keyCode: rawKeyCode, mods: currentMods, layout: snapshot.layout)
                    let item = RemapEventLogItem(
                        timestamp: Date(),
                        inputDescription: inputDesc,
                        outputDescription: "Type \"\(text)\"",
                        ruleName: rule.name,
                        wasRemapped: true
                    )
                    onFeedback?(LiveKeyFeedback(keyCode: rawKeyCode, isKeyDown: true, logItem: item))
                }
                return nil

            case let .sendShortcut(targetKeyCode, targetCharacter, targetModifiers, passThroughShift):
                let resolvedTarget = resolveTargetKeyCode(
                    targetKeyCode: targetKeyCode,
                    targetCharacter: targetCharacter,
                    matchMode: rule.trigger.matchMode,
                    layout: snapshot.layout
                )
                var outFlags = targetModifiers.cgEventFlags
                if passThroughShift && currentMods.hasShift {
                    outFlags.insert(.maskShift)
                }

                activeRemaps[rawKeyCode] = .remappedKey(targetKeyCode: resolvedTarget, fixedFlags: outFlags)
                postKeyEvent(
                    keyCode: resolvedTarget,
                    keyDown: true,
                    flags: outFlags,
                    isAutorepeat: isAutorepeat,
                    keyboardType: event.getIntegerValueField(.keyboardEventKeyboardType)
                )
                if snapshot.observeLiveKeys {
                    let inputDesc = describeInput(keyCode: rawKeyCode, mods: currentMods, layout: snapshot.layout)
                    var outMods = targetModifiers
                    if passThroughShift && currentMods.hasShift && outMods.shift == nil {
                        outMods.shift = .any
                    }
                    let outStroke = KeyStroke(
                        keyCode: resolvedTarget,
                        character: targetCharacter,
                        modifiers: outMods,
                        matchMode: .physicalKey
                    )
                    let outDesc = snapshot.layout.describeKeyStroke(outStroke)
                    let item = RemapEventLogItem(
                        timestamp: Date(),
                        inputDescription: inputDesc,
                        outputDescription: outDesc,
                        ruleName: rule.name,
                        wasRemapped: true
                    )
                    onFeedback?(LiveKeyFeedback(keyCode: rawKeyCode, isKeyDown: true, logItem: item))
                }
                return nil

            case .block:
                activeRemaps[rawKeyCode] = .suppressOnly
                if snapshot.observeLiveKeys {
                    let inputDesc = describeInput(keyCode: rawKeyCode, mods: currentMods, layout: snapshot.layout)
                    let item = RemapEventLogItem(
                        timestamp: Date(),
                        inputDescription: inputDesc,
                        outputDescription: "Blocked",
                        ruleName: rule.name,
                        wasRemapped: true
                    )
                    onFeedback?(LiveKeyFeedback(keyCode: rawKeyCode, isKeyDown: true, logItem: item))
                }
                return nil

            case .remapKey:
                break
            }
        }

        // --- Apply Stage 1 Key Swap / Remap if no Stage 2 combo overrode it ---
        if let stage1Rule, effectiveKeyCode != rawKeyCode {
            activeRemaps[rawKeyCode] = .remappedKey(targetKeyCode: effectiveKeyCode, fixedFlags: nil)
            event.setIntegerValueField(.keyboardEventKeycode, value: Int64(effectiveKeyCode))
            if snapshot.observeLiveKeys {
                let inputDesc = describeInput(keyCode: rawKeyCode, mods: currentMods, layout: snapshot.layout)
                let outputDesc = describeInput(keyCode: effectiveKeyCode, mods: currentMods, layout: snapshot.layout)
                let item = RemapEventLogItem(
                    timestamp: Date(),
                    inputDescription: inputDesc,
                    outputDescription: outputDesc,
                    ruleName: stage1Rule.name,
                    wasRemapped: true
                )
                onFeedback?(LiveKeyFeedback(keyCode: rawKeyCode, isKeyDown: true, logItem: item))
            }
            return Unmanaged.passUnretained(event)
        }

        // No rule matched — pass through untouched
        if snapshot.observeLiveKeys {
            let inputDesc = describeInput(keyCode: rawKeyCode, mods: currentMods, layout: snapshot.layout)
            let item = RemapEventLogItem(
                timestamp: Date(),
                inputDescription: inputDesc,
                outputDescription: inputDesc,
                ruleName: nil,
                wasRemapped: false
            )
            onFeedback?(LiveKeyFeedback(keyCode: rawKeyCode, isKeyDown: true, logItem: item))
        }
        return Unmanaged.passUnretained(event)
    }

    // MARK: - Matching Helpers

    private func matchesSingleKey(
        keyCode: UInt16,
        ruleKeyCode: UInt16,
        ruleChar: String?,
        matchMode: KeyMatchMode,
        layout: KeyboardLayoutSnapshot
    ) -> Bool {
        switch matchMode {
        case .physicalKey:
            return keyCode == ruleKeyCode
        case .layoutCharacter:
            if let ruleChar, !ruleChar.isEmpty,
               let activeChar = layout.lowercaseCharacter(for: keyCode) {
                return activeChar == ruleChar.lowercased()
            }
            return keyCode == ruleKeyCode
        }
    }

    private func resolveTargetKeyCode(
        targetKeyCode: UInt16,
        targetCharacter: String?,
        matchMode: KeyMatchMode,
        layout: KeyboardLayoutSnapshot
    ) -> UInt16 {
        if matchMode == .layoutCharacter,
           let targetCharacter, !targetCharacter.isEmpty,
           let mapped = layout.keyCode(forCharacter: targetCharacter) {
            return mapped
        }
        return targetKeyCode
    }

    private func findBestComboRule(
        rules: [KeyMappingRule],
        keyCode: UInt16,
        mods: HeldModifiersState,
        layout: KeyboardLayoutSnapshot,
        skipShortcuts: Bool
    ) -> KeyMappingRule? {
        var bestRule: KeyMappingRule?
        var bestScore = -1

        for rule in rules where rule.isEnabled {
            let allowExtraShift: Bool
            switch rule.action {
            case .typeText, .block:
                allowExtraShift = false
            case let .sendShortcut(_, _, _, passThroughShift):
                if skipShortcuts { continue }
                allowExtraShift = passThroughShift
            case .remapKey:
                continue
            }

            guard matchesSingleKey(
                keyCode: keyCode,
                ruleKeyCode: rule.trigger.keyCode,
                ruleChar: rule.trigger.character,
                matchMode: rule.trigger.matchMode,
                layout: layout
            ) else {
                continue
            }

            guard mods.matches(rule.trigger.modifiers, allowExtraShift: allowExtraShift) else {
                continue
            }

            // Score specificity:
            // - Active output rules (.typeText, .sendShortcut) always override .block rules on the same combo
            // - Exact left/right side beats "any", more modifiers beats fewer
            var score = 0
            switch rule.action {
            case .typeText, .sendShortcut:
                score += 100
            case .block:
                score += 0
            case .remapKey:
                break
            }
            for side in [rule.trigger.modifiers.control, rule.trigger.modifiers.option, rule.trigger.modifiers.shift, rule.trigger.modifiers.command] {
                if let side {
                    score += (side == .any) ? 2 : 3
                }
            }
            if !allowExtraShift {
                score += 1
            }

            if score > bestScore {
                bestScore = score
                bestRule = rule
            }
        }

        return bestRule
    }

    // MARK: - Synthetic Event Emission

    private func postKeyEvent(
        keyCode: UInt16,
        keyDown: Bool,
        flags: CGEventFlags,
        isAutorepeat: Bool,
        keyboardType: Int64 = 0
    ) {
        guard let source = CGEventSource(stateID: .privateState) else {
            return
        }
        if keyboardType != 0 {
            source.keyboardType = CGEventSourceKeyboardType(keyboardType)
        }
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(keyCode), keyDown: keyDown) else {
            return
        }
        if keyboardType != 0 {
            event.setIntegerValueField(.keyboardEventKeyboardType, value: keyboardType)
        }
        event.flags = flags
        event.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
        if isAutorepeat && keyDown {
            event.setIntegerValueField(.keyboardEventAutorepeat, value: 1)
        }
        event.post(tap: .cgSessionEventTap)
    }

    private func postUnicodeText(_ text: String) {
        guard !text.isEmpty,
              let source = CGEventSource(stateID: .privateState) else {
            return
        }

        let utf16 = Array(text.utf16)
        let chunkSize = 16
        var offset = 0

        while offset < utf16.count {
            let end = min(offset + chunkSize, utf16.count)
            var slice = Array(utf16[offset..<end])

            if let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true) {
                down.flags = []
                down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
                down.keyboardSetUnicodeString(stringLength: slice.count, unicodeString: &slice)
                down.post(tap: .cgSessionEventTap)
            }
            if let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false) {
                up.flags = []
                up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
                up.keyboardSetUnicodeString(stringLength: slice.count, unicodeString: &slice)
                up.post(tap: .cgSessionEventTap)
            }

            offset = end
        }
    }

    // MARK: - Modifier Side Tracking

    private func updateTrackedModifiers(keyCode: UInt16, flags: CGEventFlags) {
        let raw = flags.rawValue

        // Synchronize high-level clear first so stuck modifier states never persist
        if !flags.contains(.maskControl) {
            trackedModifiers.leftControl = false
            trackedModifiers.rightControl = false
        }
        if !flags.contains(.maskAlternate) {
            trackedModifiers.leftOption = false
            trackedModifiers.rightOption = false
        }
        if !flags.contains(.maskShift) {
            trackedModifiers.leftShift = false
            trackedModifiers.rightShift = false
        }
        if !flags.contains(.maskCommand) {
            trackedModifiers.leftCommand = false
            trackedModifiers.rightCommand = false
        }

        switch keyCode {
        case KeyCatalog.control:
            trackedModifiers.leftControl = flags.contains(.maskControl) && ((raw & HeldModifiersState.nxDeviceLCtlMask) != 0 || !trackedModifiers.rightControl)
        case KeyCatalog.rightControl:
            trackedModifiers.rightControl = flags.contains(.maskControl) && ((raw & HeldModifiersState.nxDeviceRCtlMask) != 0 || !trackedModifiers.leftControl)
        case KeyCatalog.option:
            trackedModifiers.leftOption = flags.contains(.maskAlternate) && ((raw & HeldModifiersState.nxDeviceLAltMask) != 0 || !trackedModifiers.rightOption)
        case KeyCatalog.rightOption:
            trackedModifiers.rightOption = flags.contains(.maskAlternate) && ((raw & HeldModifiersState.nxDeviceRAltMask) != 0 || !trackedModifiers.leftOption)
        case KeyCatalog.shift:
            trackedModifiers.leftShift = flags.contains(.maskShift) && ((raw & HeldModifiersState.nxDeviceLShiftMask) != 0 || !trackedModifiers.rightShift)
        case KeyCatalog.rightShift:
            trackedModifiers.rightShift = flags.contains(.maskShift) && ((raw & HeldModifiersState.nxDeviceRShiftMask) != 0 || !trackedModifiers.leftShift)
        case KeyCatalog.command:
            trackedModifiers.leftCommand = flags.contains(.maskCommand) && ((raw & HeldModifiersState.nxDeviceLCmdMask) != 0 || !trackedModifiers.rightCommand)
        case KeyCatalog.rightCommand:
            trackedModifiers.rightCommand = flags.contains(.maskCommand) && ((raw & HeldModifiersState.nxDeviceRCmdMask) != 0 || !trackedModifiers.leftCommand)
        default:
            break
        }
    }

    private func isModifierKeyDown(keyCode: UInt16) -> Bool {
        switch keyCode {
        case KeyCatalog.control: return trackedModifiers.leftControl
        case KeyCatalog.rightControl: return trackedModifiers.rightControl
        case KeyCatalog.option: return trackedModifiers.leftOption
        case KeyCatalog.rightOption: return trackedModifiers.rightOption
        case KeyCatalog.shift: return trackedModifiers.leftShift
        case KeyCatalog.rightShift: return trackedModifiers.rightShift
        case KeyCatalog.command: return trackedModifiers.leftCommand
        case KeyCatalog.rightCommand: return trackedModifiers.rightCommand
        default: return false
        }
    }

    private func describeInput(keyCode: UInt16, mods: HeldModifiersState, layout: KeyboardLayoutSnapshot) -> String {
        var parts: [String] = []
        if mods.leftControl && mods.rightControl { parts.append("⌃") }
        else if mods.rightControl { parts.append("R⌃") }
        else if mods.leftControl { parts.append("⌃") }

        if mods.rightOption && !mods.leftOption { parts.append("AltGr") }
        else if mods.leftOption && !mods.rightOption { parts.append("L⌥") }
        else if mods.hasOption { parts.append("⌥") }

        if mods.hasShift { parts.append("⇧") }
        if mods.hasCommand { parts.append("⌘") }

        parts.append(layout.displayLabel(for: keyCode))
        return parts.joined(separator: " + ")
    }
}
