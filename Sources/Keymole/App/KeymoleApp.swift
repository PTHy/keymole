import AppKit
import Combine
import SwiftUI
import os

let diagLog = Logger(subsystem: "local.keymole.Keymole", category: "diag")

final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor
final class KeymoleApp: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let model = RefViewModel()
    var statusItem: NSStatusItem!
    var hostingView: NSHostingView<AnyView>!
    var panel: KeyPanel!
    var panelSizeAnimator: PanelSizeAnimator!
    var collapsedHeight: CGFloat = 0
    var pendingPanelFit: DispatchWorkItem?
    var animateNextFit = false
    var sizeObserver: AnyCancellable?
    var guideObserver: AnyCancellable?
    var floatingGuide: FloatingGuidePanel!
    var guideTargets: [GuideTarget: CGRect] = [:]
    var clickMonitor: Any?
    var keyMonitor: Any?
    var activationObserver: NSObjectProtocol?

    static func run() -> Never {
        let app = NSApplication.shared
        let delegate = KeymoleApp()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
        exit(0)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = Preferences.store
        NSApp.mainMenu = makeEditMenu()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let image = Bundle.main.url(forResource: "Keymole", withExtension: "png")
            .flatMap { NSImage(contentsOf: $0) }
            ?? NSImage(systemSymbolName: "key.horizontal", accessibilityDescription: "Keymole")
        image?.size = NSSize(width: 24, height: 24)
        image?.accessibilityDescription = "Keymole"
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.target = self
        statusItem.button?.action = #selector(togglePanel)
        statusItem.button?.sendAction(on: [.leftMouseDown])

        model.quit = { [weak self] in
            self?.closePanel()
            DispatchQueue.main.async { NSApp.terminate(nil) }
        }
        model.approvalEnded = { [weak self] in
            guard let self, self.panel.isVisible else { return }
            self.panel.makeKeyAndOrderFront(nil)
        }

        hostingView = NSHostingView(rootView: AnyView(MenuView(
            onCollapsedHeightChange: { [weak self] height in
                guard let self else { return }
                let changed = self.collapsedHeight > 0 && self.collapsedHeight != height
                self.collapsedHeight = height
                self.schedulePanelFit(animated: changed)
            },
            onContentHeightChange: { [weak self] _ in self?.schedulePanelFit() },
            onGuideTargetChange: { [weak self] target, frame in
                self?.guideTargets[target] = frame
                self?.updateGuide()
            }
        ).environmentObject(model)))
        hostingView.sizingOptions = [.intrinsicContentSize]

        panel = KeyPanel(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.contentView = PanelClipView(hostingView: hostingView)
        panel.delegate = self
        panelSizeAnimator = PanelSizeAnimator(window: panel)
        floatingGuide = FloatingGuidePanel(model: model)
        floatingGuide.window.delegate = self

        sizeObserver = model.$historyOpen.dropFirst().removeDuplicates().sink { [weak self] _ in
            self?.schedulePanelFit(animated: true)
        }
        guideObserver = model.$guideStep.combineLatest(model.$settingsOpen).sink { [weak self] _, _ in
            DispatchQueue.main.async { self?.updateGuide() }
        }
        activationObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
            MainActor.assumeIsolated { self?.closeUnlessApproving() }
        }

        if Preferences.shouldShowGuide {
            model.beginGuide()
            DispatchQueue.main.async { [weak self] in self?.openPanel() }
        }

    }

    func makeEditMenu() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let item = NSMenuItem()
        item.submenu = edit
        let menu = NSMenu()
        menu.addItem(item)
        return menu
    }
}
