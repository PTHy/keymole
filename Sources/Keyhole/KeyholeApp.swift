import AppKit
import KeyholeCore
import ServiceManagement
import SwiftUI

@main
struct KeyholeApp: App {
    @StateObject private var store = EntryStore()

    var body: some Scene {
        MenuBarExtra("Keyhole", systemImage: "key.horizontal") {
            MenuView()
                .environmentObject(store)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class EntryStore: ObservableObject {
    @Published private(set) var entries: [EnvchainEntry] = []
    @Published var message: String?
    @Published var isError = false
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled
    let envchainPath = EnvchainKeychain.envchainPath()

    var grouped: [(namespace: String, entries: [EnvchainEntry])] {
        Dictionary(grouping: entries, by: \.namespace)
            .map { ($0.key, $0.value.sorted { $0.name < $1.name }) }
            .sorted { $0.namespace < $1.namespace }
    }

    func reload() {
        do {
            entries = try EnvchainKeychain.list()
        } catch {
            show(error)
        }
    }

    func save(namespace: String, name: String, value: String) -> Bool {
        do {
            try EnvchainKeychain.save(namespace: namespace, name: name, value: value)
            reload()
            show("\(namespace) / \(name) 저장 완료")
            return true
        } catch {
            show(error)
            return false
        }
    }

    func delete(_ entry: EnvchainEntry) {
        do {
            try EnvchainKeychain.delete(entry)
            reload()
            show("\(entry.namespace) / \(entry.name) 삭제 완료")
        } catch {
            show(error)
        }
    }

    func copy(_ entry: EnvchainEntry, style: CopyStyle) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(Reference.text(for: entry, style: style), forType: .string)
        show("\(entry.name) 참조를 복사했습니다")
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            show(error)
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func show(_ text: String) {
        message = text
        isError = false
    }

    private func show(_ error: Error) {
        message = error.localizedDescription
        isError = true
    }
}
