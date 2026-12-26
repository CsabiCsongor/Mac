import Foundation
import AppKit
import ApplicationServices
import Observation
import UniformTypeIdentifiers

enum SidebarDestination: Hashable, Identifiable {
    case allMappings
    case category(RuleCategory)
    case visualKeyboard
    case liveTester
    case appExceptions

    var id: String {
        switch self {
        case .allMappings: return "all"
        case .category(let cat): return "cat-\(cat.rawValue)"
        case .visualKeyboard: return "visualKeyboard"
        case .liveTester: return "liveTester"
        case .appExceptions: return "appExceptions"
        }
    }
}

@Observable
@MainActor
final class KeyboardViewModel {
    // Persistent configuration state
    var engineEnabled: Bool = true {
        didSet {
            syncAndSave()
            updateEngineRunningState()
        }
    }
    var rules: [KeyMappingRule] = []
    var excludedApps: [ExcludedApp] = []

    // UI navigation & filtering
    var selection: SidebarDestination = .visualKeyboard
    var searchText: String = ""
    var editingRule: KeyMappingRule? = nil
    var isPresentingRuleEditor: Bool = false
    var prefilledCategoryForNewRule: RuleCategory = .character
    var prefilledKeyCodeForNewRule: UInt16? = nil

    // Live hardware / layout / permission state
    var hasAccessibilityPermission: Bool = false
    var isTapActive: Bool = false
    var tapErrorMessage: String? = nil
    var layoutSnapshot: KeyboardLayoutSnapshot = .empty
    var pressedKeyCodes: Set<UInt16> = []
    var eventLog: [RemapEventLogItem] = []
    var testerText: String = ""
    var toastMessage: String? = nil
    var isRecordingKey: Bool = false {
        didSet {
            let recording = isRecordingKey
            engine.updateSnapshot { $0.pausedForRecording = recording }
        }
    }

    private let store = ConfigStore()
    private let layoutService = KeyboardLayoutService()
    private let engine = KeyboardRemapEngine()
    private var permissionTimer: Timer?
    private var workspaceObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?
    private var toastDismissTask: Task<Void, Never>?

    init() {
        let config = store.load()
        self.engineEnabled = config.engineEnabled
        self.rules = config.rules
        self.excludedApps = config.excludedApps
        self.layoutSnapshot = layoutService.snapshot

        layoutService.onLayoutChanged = { [weak self] newLayout in
            guard let self else { return }
            self.layoutSnapshot = newLayout
            self.pushSnapshotToEngine()
        }

        engine.onTapStateChanged = { [weak self] active, error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isTapActive = active
                self.tapErrorMessage = error
            }
        }

        engine.onFeedback = { [weak self] feedback in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if feedback.isKeyDown {
                    self.pressedKeyCodes.insert(feedback.keyCode)
                } else {
                    self.pressedKeyCodes.remove(feedback.keyCode)
                }
                if let logItem = feedback.logItem {
                    self.eventLog.insert(logItem, at: 0)
                    if self.eventLog.count > 40 {
                        self.eventLog.removeLast(self.eventLog.count - 40)
                    }
                }
            }
        }

        observeFrontmostApp()
        observeAppTermination()
        pushSnapshotToEngine()
        refreshAccessibilityStatus()
        startPermissionMonitor()
    }

    // MARK: - Derived Properties

    var enabledRuleCount: Int {
        rules.filter(\.isEnabled).count
    }

    var filteredRules: [KeyMappingRule] {
        let categoryFiltered: [KeyMappingRule]
        switch selection {
        case .category(let cat):
            categoryFiltered = rules.filter { $0.category == cat }
        default:
            categoryFiltered = rules
        }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return categoryFiltered }

        return categoryFiltered.filter { rule in
            if rule.name.lowercased().contains(query) { return true }
            if let tag = rule.groupTag, tag.lowercased().contains(query) { return true }
            if layoutSnapshot.describeKeyStroke(rule.trigger).lowercased().contains(query) { return true }
            if describeAction(rule.action).lowercased().contains(query) { return true }
            return false
        }
    }

    func count(for category: RuleCategory) -> Int {
        rules.filter { $0.category == category }.count
    }

    func isKeySwapped(_ keyCode: UInt16) -> Bool {
        rules.contains { rule in
            guard rule.isEnabled, case let .remapKey(targetKC, _, bidirectional) = rule.action else {
                return false
            }
            return rule.trigger.keyCode == keyCode || (bidirectional && targetKC == keyCode)
        }
    }

    func rulesAffecting(keyCode: UInt16) -> [KeyMappingRule] {
        let activeChar = layoutSnapshot.lowercaseCharacter(for: keyCode)
        return rules.filter { rule in
            if rule.trigger.keyCode == keyCode { return true }
            if rule.trigger.matchMode == .layoutCharacter,
               let rChar = rule.trigger.character,
               let activeChar,
               rChar == activeChar {
                return true
            }
            if case let .remapKey(targetKeyCode, targetChar, bidirectional) = rule.action, bidirectional {
                if targetKeyCode == keyCode { return true }
                if rule.trigger.matchMode == .layoutCharacter,
                   let targetChar, let activeChar, targetChar == activeChar {
                    return true
                }
            }
            return false
        }
    }

    func describeAction(_ action: RuleAction) -> String {
        switch action {
        case let .typeText(text):
            return text
        case let .remapKey(targetKeyCode, targetCharacter, bidirectional):
            let label = targetCharacter?.uppercased() ?? layoutSnapshot.displayLabel(for: targetKeyCode)
            return bidirectional ? "⇄ \(label)" : "→ \(label)"
        case let .sendShortcut(targetKeyCode, targetCharacter, targetModifiers, passThroughShift):
            let stroke = KeyStroke(
                keyCode: targetKeyCode,
                character: targetCharacter,
                modifiers: targetModifiers,
                matchMode: targetCharacter != nil ? .layoutCharacter : .physicalKey
            )
            let base = layoutSnapshot.describeKeyStroke(stroke)
            return passThroughShift ? "\(base) (+⇧)" : base
        case .block:
            return "Blocked"
        }
    }

    // MARK: - Rule CRUD

    func openNewRuleSheet(category: RuleCategory? = nil, keyCode: UInt16? = nil) {
        if let category {
            prefilledCategoryForNewRule = category
        } else if case .category(let selectedCat) = selection {
            prefilledCategoryForNewRule = selectedCat
        } else {
            prefilledCategoryForNewRule = .character
        }
        prefilledKeyCodeForNewRule = keyCode
        editingRule = nil
        isPresentingRuleEditor = true
    }

    func openEditRuleSheet(_ rule: KeyMappingRule) {
        editingRule = rule
        prefilledCategoryForNewRule = rule.category
        prefilledKeyCodeForNewRule = nil
        isPresentingRuleEditor = true
    }

    func saveRule(_ rule: KeyMappingRule) {
        if let idx = rules.firstIndex(where: { $0.id == rule.id }) {
            rules[idx] = rule
            showToast("Updated \"\(rule.name)\"")
        } else {
            rules.insert(rule, at: 0)
            showToast("Added \"\(rule.name)\"")
        }
        syncAndSave()
    }

    func toggleRule(_ rule: KeyMappingRule) {
        guard let idx = rules.firstIndex(where: { $0.id == rule.id }) else { return }
        rules[idx].isEnabled.toggle()
        syncAndSave()
    }

    func duplicateRule(_ rule: KeyMappingRule) {
        var copy = rule
        copy.id = UUID()
        copy.name = "\(rule.name) Copy"
        if let idx = rules.firstIndex(where: { $0.id == rule.id }) {
            rules.insert(copy, at: idx + 1)
        } else {
            rules.append(copy)
        }
        syncAndSave()
        showToast("Duplicated rule")
    }

    func deleteRule(_ rule: KeyMappingRule) {
        rules.removeAll { $0.id == rule.id }
        syncAndSave()
        showToast("Deleted \"\(rule.name)\"")
    }

    /// Creates a bidirectional hardware key swap directly from the Visual Keyboard.
    func swapKeysDirectly(firstKeyCode: UInt16, secondKeyCode: UInt16) {
        guard firstKeyCode != secondKeyCode else { return }

        // If an identical swap already exists, just enable it
        if let idx = rules.firstIndex(where: { rule in
            guard case let .remapKey(targetKC, _, true) = rule.action else { return false }
            return (rule.trigger.keyCode == firstKeyCode && targetKC == secondKeyCode)
                || (rule.trigger.keyCode == secondKeyCode && targetKC == firstKeyCode)
        }) {
            rules[idx].isEnabled = true
            syncAndSave()
            showToast("Enabled \"\(rules[idx].name)\"")
            return
        }

        let labelA = layoutSnapshot.displayLabel(for: firstKeyCode)
        let labelB = layoutSnapshot.displayLabel(for: secondKeyCode)
        let charA = layoutSnapshot.lowercaseCharacter(for: firstKeyCode)
        let charB = layoutSnapshot.lowercaseCharacter(for: secondKeyCode)

        let rule = KeyMappingRule(
            name: "Swap \(labelA) ⇄ \(labelB)",
            isEnabled: true,
            trigger: KeyStroke(keyCode: firstKeyCode, character: charA, modifiers: .none, matchMode: .physicalKey),
            action: .remapKey(targetKeyCode: secondKeyCode, targetCharacter: charB, bidirectional: true),
            groupTag: "Key Swaps"
        )
        rules.insert(rule, at: 0)
        syncAndSave()
        showToast("Swapped \(labelA) ⇄ \(labelB)")
    }

    func applyPresetPack(_ pack: PresetPack) {
        var added = 0
        for presetRule in pack.rules {
            let duplicate = rules.contains { existing in
                existing.trigger == presetRule.trigger && existing.action == presetRule.action
            }
            if !duplicate {
                var newRule = presetRule
                newRule.id = UUID()
                rules.append(newRule)
                added += 1
            }
        }
        syncAndSave()
        if added > 0 {
            showToast("Added \(added) mapping\(added == 1 ? "" : "s") from \(pack.title)")
        } else {
            showToast("\(pack.title) is already added")
        }
    }

    func resetToDefaultRules() {
        rules = PresetCatalog.defaultRules()
        syncAndSave()
        showToast("Restored default starter mappings")
    }

    // MARK: - App Exceptions

    func addExcludedApp(_ app: ExcludedApp) {
        guard !excludedApps.contains(where: { $0.bundleIdentifier == app.bundleIdentifier }) else {
            return
        }
        excludedApps.append(app)
        syncAndSave()
        showToast("Added exception for \(app.displayName)")
    }

    func toggleExcludedAppScope(_ app: ExcludedApp) {
        guard let idx = excludedApps.firstIndex(where: { $0.bundleIdentifier == app.bundleIdentifier }) else { return }
        excludedApps[idx].shortcutsOnly.toggle()
        syncAndSave()
    }

    func removeExcludedApp(_ app: ExcludedApp) {
        excludedApps.removeAll { $0.bundleIdentifier == app.bundleIdentifier }
        syncAndSave()
    }

    func pickAppFromDisk() {
        let panel = NSOpenPanel()
        panel.title = "Choose Application"
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        if panel.runModal() == .OK, let url = panel.url, let bundle = Bundle(url: url),
           let bundleID = bundle.bundleIdentifier {
            let name = (bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
                ?? (bundle.object(forInfoDictionaryKey: "CFBundleName") as? String)
                ?? url.deletingPathExtension().lastPathComponent
            addExcludedApp(ExcludedApp(bundleIdentifier: bundleID, displayName: name, shortcutsOnly: true))
        }
    }

    // MARK: - Import / Export

    func exportConfiguration() {
        let panel = NSSavePanel()
        panel.title = "Export Keyboard Mappings"
        panel.nameFieldStringValue = "keyboard-mappings.json"
        panel.allowedContentTypes = [.json]

        if panel.runModal() == .OK, let url = panel.url {
            let config = KeyboardConfig(
                engineEnabled: engineEnabled,
                rules: rules,
                excludedApps: excludedApps,
                launchMenuBarHintShown: true
            )
            do {
                let data = try store.exportData(config)
                try data.write(to: url, options: [.atomic])
                showToast("Exported \(rules.count) mappings")
            } catch {
                showToast("Export failed: \(error.localizedDescription)")
            }
        }
    }

    func importConfiguration() {
        let panel = NSOpenPanel()
        panel.title = "Import Keyboard Mappings"
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false

        if panel.runModal() == .OK, let url = panel.url {
            do {
                let data = try Data(contentsOf: url)
                let imported = try store.importData(data)
                rules = imported.rules
                excludedApps = imported.excludedApps
                syncAndSave()
                showToast("Imported \(rules.count) mappings")
            } catch {
                showToast("Import failed: invalid JSON file")
            }
        }
    }

    // MARK: - Accessibility & Engine Lifecycle

    func refreshAccessibilityStatus() {
        let trusted = AXIsProcessTrusted()
        let changed = trusted != hasAccessibilityPermission
        hasAccessibilityPermission = trusted
        if trusted {
            tapErrorMessage = nil
            if engineEnabled && !isTapActive {
                engine.start()
            }
        } else if changed {
            engine.stop()
        }
    }

    func requestAccessibilityPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        openAccessibilitySettings()
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func setLiveObservation(_ active: Bool) {
        engine.updateSnapshot { $0.observeLiveKeys = active }
        if !active {
            pressedKeyCodes.removeAll()
        }
    }

    func clearEventLog() {
        eventLog.removeAll()
    }

    private func updateEngineRunningState() {
        if engineEnabled {
            refreshAccessibilityStatus()
            if hasAccessibilityPermission && !isTapActive {
                engine.start()
            }
        } else {
            // Keep tap running only if live keyboard observation is open? Better to pause cleanly.
            engine.updateSnapshot { $0.enabled = false }
        }
    }

    private func syncAndSave() {
        pushSnapshotToEngine()
        let config = KeyboardConfig(
            engineEnabled: engineEnabled,
            rules: rules,
            excludedApps: excludedApps,
            launchMenuBarHintShown: true
        )
        store.save(config)
    }

    private func pushSnapshotToEngine() {
        let frontBundle = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
        let enabledCopy = engineEnabled
        let rulesCopy = rules
        let excludedCopy = excludedApps
        let layoutCopy = layoutSnapshot
        engine.updateSnapshot { snapshot in
            snapshot.enabled = enabledCopy
            snapshot.rules = rulesCopy
            snapshot.excludedApps = excludedCopy
            snapshot.frontmostBundleID = frontBundle
            snapshot.layout = layoutCopy
        }
    }

    private func observeFrontmostApp() {
        workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let bundleID = (notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier ?? ""
            Task { @MainActor [weak self] in
                self?.engine.updateSnapshot { $0.frontmostBundleID = bundleID }
            }
        }
    }

    private func observeAppTermination() {
        terminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.syncAndSave()
            }
        }
    }

    private func startPermissionMonitor() {
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshAccessibilityStatus()
            }
        }
    }

    func showToast(_ message: String) {
        toastMessage = message
        toastDismissTask?.cancel()
        toastDismissTask = Task {
            try? await Task.sleep(for: .seconds(2.6))
            if !Task.isCancelled {
                toastMessage = nil
            }
        }
    }
}
