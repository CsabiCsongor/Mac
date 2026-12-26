import Foundation

final class ConfigStore: Sendable {
    private let configURL: URL
    private let backupURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let folder = appSupport.appendingPathComponent("Keyboard", isDirectory: true)
        self.configURL = folder.appendingPathComponent("config.json")
        self.backupURL = folder.appendingPathComponent("config.backup.json")
    }

    func load() -> KeyboardConfig {
        let decoder = JSONDecoder()

        if FileManager.default.fileExists(atPath: configURL.path),
           let data = try? Data(contentsOf: configURL),
           let decoded = try? decoder.decode(KeyboardConfig.self, from: data) {
            return decoded
        }

        if FileManager.default.fileExists(atPath: backupURL.path),
           let data = try? Data(contentsOf: backupURL),
           let decoded = try? decoder.decode(KeyboardConfig.self, from: data) {
            return decoded
        }

        return KeyboardConfig(
            engineEnabled: true,
            rules: PresetCatalog.defaultRules(),
            excludedApps: [],
            launchMenuBarHintShown: false
        )
    }

    func save(_ config: KeyboardConfig) {
        do {
            let folder = configURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(config)
            try data.write(to: configURL, options: [.atomic])
            try? data.write(to: backupURL, options: [.atomic])
        } catch {
            // Non-fatal persistence error
        }
    }

    func exportData(_ config: KeyboardConfig) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(config)
    }

    func importData(_ data: Data) throws -> KeyboardConfig {
        let decoder = JSONDecoder()
        return try decoder.decode(KeyboardConfig.self, from: data)
    }
}
