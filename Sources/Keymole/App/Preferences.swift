import Foundation
import KeymoleCore

enum Preferences {
    static let lifetimeKey = "referenceLifetime"
    static let guardKey = "guardSecrets"
    static let guideCompletedKey = "didCompleteGuide"
    static let languageKey = "appLanguage"
    static let defaultLifetime: TimeInterval = 7 * 24 * 60 * 60

    static var shouldShowGuide: Bool { !store.bool(forKey: guideCompletedKey) }

    // Run through the ~/.local/bin symlink, Bundle.main is not the app, so its settings need looking up explicitly.
    static let appBundle: Bundle = {
        guard let executable = Bundle.main.executableURL?.resolvingSymlinksInPath() else { return .main }
        let root = executable.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return Bundle(url: root) ?? .main
    }()

    static let store: UserDefaults = {
        let identifier = appBundle.bundleIdentifier ?? "com.eoadal.keymole"
        let store = identifier == Bundle.main.bundleIdentifier
            ? UserDefaults.standard
            : UserDefaults(suiteName: identifier) ?? .standard
        let localMigrationKey = "didMigrateLocalKeymolePreferences"
        if !store.bool(forKey: localMigrationKey) {
            let previous = UserDefaults.standard.persistentDomain(forName: "local.keymole.Keymole") ?? [:]
            for (key, value) in previous where store.object(forKey: key) == nil { store.set(value, forKey: key) }
            store.set(true, forKey: localMigrationKey)
        }
        let migrationKey = "didMigrateKeyholePreferences"
        if !store.bool(forKey: migrationKey) {
            let legacy = UserDefaults.standard.persistentDomain(forName: "local.keyhole.Keyhole") ?? [:]
            for key in [lifetimeKey, guardKey, "generatorFormat", "generatorBytes"] {
                if store.object(forKey: key) == nil, let value = legacy[key] { store.set(value, forKey: key) }
            }
            store.set(true, forKey: migrationKey)
        }
        AppLanguage.current = AppLanguage(rawValue: store.string(forKey: languageKey) ?? "") ?? .system
        return store
    }()

    static var guardSecrets: Bool {
        get { store.object(forKey: guardKey) as? Bool ?? true }
        set { store.set(newValue, forKey: guardKey) }
    }

    static var version: String {
        appBundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    static var lifetime: TimeInterval {
        let stored = store.double(forKey: lifetimeKey)
        return RefStore.lifetimeOptions.contains(stored) ? stored : defaultLifetime
    }

    static var cliLink: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/keymole")
    }

    static var isCLIInstalled: Bool {
        guard let own = Bundle.main.executableURL?.resolvingSymlinksInPath() else { return false }
        return FileManager.default.fileExists(atPath: cliLink.path) && cliLink.resolvingSymlinksInPath() == own
    }

    static func installCLI() throws {
        guard let own = Bundle.main.executableURL?.resolvingSymlinksInPath() else { return }
        let manager = FileManager.default
        try manager.createDirectory(at: cliLink.deletingLastPathComponent(), withIntermediateDirectories: true)
        if (try? manager.destinationOfSymbolicLink(atPath: cliLink.path)) != nil {
            try manager.removeItem(at: cliLink)
        }
        try manager.createSymbolicLink(at: cliLink, withDestinationURL: own)
    }
}
