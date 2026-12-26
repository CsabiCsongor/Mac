import Foundation

final class ConfigStore: Sendable {
    private let configURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        let folder = appSupport.appendingPathComponent("Keyboard", isDirectory: true)
        self.configURL = folder.appendingPathComponent("config.json")
    }

    func load() -> KeyboardConfig {
        guard FileManager.default.fileExists(atPath: configURL.path) else {
            return KeyboardConfig(
                engineEnabled: true,
                rules: PresetCatalog.defaultRules(),
                excludedApps: [],
                launchMenuBarHintShown: false
            )
        }
        do {
            let data = try Data(contentsOf: configURL)
            let decoder = JSONDecoder()
            return try decoder.decode(KeyboardConfig.self, from: data)
        } catch {
            return KeyboardConfig(
                engineEnabled: true,
                rules: PresetCatalog.defaultRules(),
                excludedApps: [],
                launchMenuBarHintShown: false
            )
        }
    }

    func save(_ config: KeyboardConfig) {
        do {
            let folder = configURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(config)
            try data.write(to: configURL, options: [.atomic])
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
