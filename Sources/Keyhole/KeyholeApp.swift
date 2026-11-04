import AppKit
import Combine
import KeyholeCore
import ServiceManagement
import SwiftUI

@MainActor
final class KeyholeApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let model = RefViewModel()
    private var statusItem: NSStatusItem!
    private var hostingView: NSHostingView<AnyView>!
    private var sizeObserver: AnyCancellable?

    static func run() -> Never {
        let app = NSApplication.shared
        let delegate = KeyholeApp()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
        exit(0)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let image = NSImage(systemSymbolName: "key.horizontal", accessibilityDescription: "Keyhole")
        image?.isTemplate = true
        statusItem.button?.image = image

        model.quit = { [weak self] in
            self?.statusItem.menu?.cancelTracking()
            DispatchQueue.main.async {
                InputSourceGuard.restore()
                NSApp.terminate(nil)
            }
        }

        hostingView = NSHostingView(rootView: AnyView(MenuView().environmentObject(model)))
        hostingView.frame.size = hostingView.fittingSize

        let item = NSMenuItem()
        item.view = hostingView
        item.isEnabled = false
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(item)
        menu.delegate = self
        statusItem.menu = menu

        sizeObserver = model.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async { self?.fitMenuToContent() }
        }
    }

    private func secretInput(in view: NSView) -> SecretInputView? {
        if let input = view as? SecretInputView { return input }
        return view.subviews.lazy.compactMap { self.secretInput(in: $0) }.first
    }

    private func fitMenuToContent() {
        let size = hostingView.fittingSize
        if hostingView.frame.size != size { hostingView.setFrameSize(size) }
    }

    func menuWillOpen(_ menu: NSMenu) {
        InputSourceGuard.useASCII()
        model.menuOpened()
        fitMenuToContent()
    }

    func menuDidClose(_ menu: NSMenu) {
        secretInput(in: hostingView)?.endFocus()
        hostingView.window?.makeFirstResponder(nil)
        model.menuClosed()
        InputSourceGuard.restore()
    }
}

enum GuardSetting {
    static let key = "guardSecrets"

    static var isOn: Bool {
        UserDefaults.standard.object(forKey: key) as? Bool ?? true
    }
}

@MainActor
final class RefViewModel: ObservableObject {
    @Published private(set) var refs: [SecretRef] = []
    @Published var errorMessage: String?
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled
    @Published var secret = ""
    @Published var saved: SecretRef?
    @Published var historyOpen = false
    @Published var settingsOpen = false
    @Published var flashToken = 0
    @Published var focusToken = 0
    private(set) var isMenuOpen = false
    var quit: () -> Void = {}

    func menuOpened() {
        isMenuOpen = true
        settingsOpen = false
        reload()
        focusToken += 1
    }

    func menuClosed() {
        isMenuOpen = false
        secret = ""
        saved = nil
        historyOpen = false
    }

    func submit() {
        if primaryAction() { flashToken += 1 }
    }

    func primaryAction() -> Bool {
        if let saved {
            copy(saved)
            return true
        }
        guard !secret.isEmpty, let ref = create(value: secret) else { return false }
        secret = ""
        saved = ref
        return true
    }

    func reload() {
        do {
            refs = try RefStore.list()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func create(value: String) -> SecretRef? {
        do {
            let ref = try RefStore.create(value: value, guarded: GuardSetting.isOn)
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

    func copyText(_ text: String, concealed: Bool = false) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        if concealed {
            pasteboard.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
        }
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
