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
    @Published private(set) var latest: SecretRef?
    @Published private(set) var now = Date()
    @Published var errorMessage: String?
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled

    func reload() {
        now = Date()
        do {
            refs = try RefStore.list(now: now)
            if let current = latest, !refs.contains(current) { latest = nil }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func create(value: String, label: String) -> Bool {
        do {
            latest = try RefStore.create(value: value, label: label.trimmingCharacters(in: .whitespaces))
            errorMessage = nil
            reload()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func copy(_ ref: SecretRef) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(RefStore.prompt(for: ref), forType: .string)
    }

    func revoke(_ ref: SecretRef) {
        do {
            try RefStore.delete(token: ref.token)
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func remaining(_ ref: SecretRef) -> String {
        let minutes = max(0, Int(ref.expiresAt.timeIntervalSince(now) / 60))
        if minutes < 1 { return "곧 만료" }
        if minutes < 60 { return "\(minutes)분 남음" }
        return "\(minutes / 60)시간 \(minutes % 60)분 남음"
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
