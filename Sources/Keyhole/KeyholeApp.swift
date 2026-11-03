import AppKit
import KeyholeCore
import ServiceManagement
import SwiftUI

struct KeyholeApp: App {
    @StateObject private var store = RefViewModel()

    var body: some Scene {
        MenuBarExtra("Keyhole", systemImage: "key.horizontal") {
            MenuView()
                .environmentObject(store)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class RefViewModel: ObservableObject {
    @Published private(set) var refs: [SecretRef] = []
    @Published var errorMessage: String?
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled

    func reload() {
        do {
            refs = try RefStore.list()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func create(value: String) -> SecretRef? {
        do {
            let ref = try RefStore.create(value: value)
            errorMessage = nil
            copy(ref)
            reload()
            return ref
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func copy(_ ref: SecretRef) {
        copyText(RefStore.prompt(for: ref, command: Self.cliCommand()))
    }

    static func cliCommand() -> String {
        let installed = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/keyhole")
        let own = Bundle.main.executableURL?.resolvingSymlinksInPath()
        if let own, installed.resolvingSymlinksInPath() == own {
            return installed.path.contains(" ") ? "\"\(installed.path)\"" : installed.path
        }
        guard let path = own?.path else { return "keyhole" }
        return path.contains(" ") ? "\"\(path)\"" : path
    }

    func copyText(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}
