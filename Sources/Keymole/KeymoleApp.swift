import AppKit
import Combine
import KeymoleCore
import LocalAuthentication
import ServiceManagement
import SwiftUI

private final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor
final class KeymoleApp: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let model = RefViewModel()
    private var statusItem: NSStatusItem!
    private var hostingView: NSHostingView<AnyView>!
    private var panel: KeyPanel!
    private var panelSizeAnimator: PanelSizeAnimator!
    private var collapsedHeight: CGFloat = 0
    private var pendingPanelFit: DispatchWorkItem?
    private var animateNextFit = false
    private var sizeObserver: AnyCancellable?
    private var guideObserver: AnyCancellable?
    private var floatingGuide: FloatingGuidePanel!
    private var guideTargets: [GuideTarget: CGRect] = [:]
    private var clickMonitor: Any?
    private var keyMonitor: Any?
    private var activationObserver: NSObjectProtocol?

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

    private func makeEditMenu() -> NSMenu {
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

    @objc private func togglePanel() {
        if panel.isVisible {
            closePanel()
        } else {
            openPanel()
        }
    }

    private func openPanel() {
        guard let button = statusItem.button, let buttonWindow = button.window else { return }
        let anchor = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
        model.prepareForOpen()
        pendingPanelFit?.cancel()
        animateNextFit = false
        panelSizeAnimator.stop()
        hostingView.setFrameSize(hostingView.fittingSize)
        hostingView.layoutSubtreeIfNeeded()
        guard collapsedHeight > 0 else {
            DispatchQueue.main.async { [weak self] in self?.openPanel() }
            return
        }
        let height = model.historyOpen && !model.settingsOpen ? hostingView.fittingSize.height : collapsedHeight
        let size = NSSize(width: 320, height: ceil(height))
        let visible = (buttonWindow.screen ?? NSScreen.main)?.visibleFrame ?? anchor
        let x = min(max(anchor.midX - size.width / 2, visible.minX + 8), visible.maxX - size.width - 8)
        panel.setFrame(NSRect(x: x, y: anchor.minY - 6 - size.height, width: size.width, height: size.height), display: true)
        panel.makeKeyAndOrderFront(nil)
        model.menuOpened()
        updateGuide()

        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let point = NSEvent.mouseLocation
                guard !self.panel.frame.contains(point),
                      !(self.floatingGuide.window.isVisible && self.floatingGuide.window.frame.contains(point)) else { return }
                self.closeUnlessApproving()
            }
        }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return event }
            if self?.model.isApproving == true { return event }
            self?.closePanel()
            return nil
        }
    }

    private func closePanel() {
        guard panel.isVisible else { return }
        pendingPanelFit?.cancel()
        animateNextFit = false
        panelSizeAnimator.stop()
        model.saveLabel()
        secretInput(in: hostingView)?.endFocus()
        panel.makeFirstResponder(nil)
        floatingGuide.hide()
        panel.orderOut(nil)
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        clickMonitor = nil
        keyMonitor = nil
        model.menuClosed()
    }

    private func closeUnlessApproving() {
        if !model.isApproving { closePanel() }
    }

    func windowDidResignKey(_ notification: Notification) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self, self.panel.isVisible, self.model.guideStep == nil,
                  !self.panel.isKeyWindow, !self.floatingGuide.window.isKeyWindow else { return }
            self.closeUnlessApproving()
        }
    }

    func windowDidMove(_ notification: Notification) {
        if notification.object as? NSWindow === panel { updateGuide(animated: false) }
    }

    func windowDidResize(_ notification: Notification) {
        if notification.object as? NSWindow === panel { updateGuide(animated: false) }
    }

    private func updateGuide(animated: Bool = true) {
        guard let floatingGuide else { return }
        guard panel.isVisible, let step = model.guideStep, !model.settingsOpen else { floatingGuide.hide(); return }
        let anchor: NSRect
        if step == .reopen, let button = statusItem.button, let window = button.window {
            anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
        } else {
            let target: GuideTarget = step == .label ? .label : (step == .save || step == .prompt ? .action : .input)
            if var rect = guideTargets[target] ?? guideTargets[.input] {
                if !hostingView.isFlipped { rect.origin.y = hostingView.bounds.height - rect.maxY }
                anchor = panel.convertToScreen(hostingView.convert(rect, to: nil))
            } else {
                anchor = NSRect(x: panel.frame.minX + 16, y: panel.frame.maxY - 56, width: 288, height: 40)
            }
        }
        floatingGuide.present(from: panel, anchor: anchor, animated: animated)
    }

    private func secretInput(in view: NSView) -> SecretInputView? {
        if let input = view as? SecretInputView { return input }
        return view.subviews.lazy.compactMap { self.secretInput(in: $0) }.first
    }

    private func schedulePanelFit(animated: Bool = false) {
        guard panel?.isVisible == true else { return }
        animateNextFit = animateNextFit || animated
        pendingPanelFit?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let animated = self.animateNextFit
            self.animateNextFit = false
            self.pendingPanelFit = nil
            self.fitPanelToContent(animated: animated)
        }
        pendingPanelFit = work
        DispatchQueue.main.async(execute: work)
    }

    private func fitPanelToContent(animated: Bool) {
        guard panel.isVisible, collapsedHeight > 0 else { return }
        hostingView.layoutSubtreeIfNeeded()
        let size = hostingView.fittingSize
        if hostingView.frame.size != size { hostingView.setFrameSize(size) }
        let height = model.historyOpen && !model.settingsOpen ? size.height : collapsedHeight
        panelSizeAnimator.resize(to: height, animated: animated || panelSizeAnimator.isAnimating)
        updateGuide(animated: animated)
    }
}

@MainActor
final class RefViewModel: ObservableObject {
    @Published private(set) var refs: [SecretRef] = []
    @Published var errorMessage: String?
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled
    @Published var guardSecrets = Preferences.guardSecrets
    @Published var cliInstalled = Preferences.isCLIInstalled
    @Published private(set) var isApproving = false
    @Published var secret = ""
    @Published var label = "" {
        didSet { if label != oldValue { labelError = nil } }
    }
    @Published var saved: SecretRef?
    @Published var historyOpen = Preferences.historyExpanded
    @Published var settingsOpen = false
    @Published private(set) var revealedToken: String?
    @Published private(set) var revealedValue: String?
    private var revealTask: Task<Void, Never>?
    private var revealGeneration = UUID()
    @Published private(set) var hasCopiedPrompt = false
    @Published var flashToken = 0
    @Published var focusToken = 0
    @Published var isRevealed = false
    @Published private(set) var labelError: String?
    @Published private(set) var guideStep: GuideStep?
    private static let guideExample = "keymole-example-not-a-real-key"
    private let guideToken = RefStore.makeToken()

    private let updateLabel: (String, String) throws -> SecretRef
    private let announce: (String) -> Void
    var quit: () -> Void = {}
    var approvalEnded: () -> Void = {}

    init(
        initialRefs: [SecretRef] = [],
        updateLabel: @escaping (String, String) throws -> SecretRef = { try RefStore.rename(token: $0, label: $1) },
        announce: @escaping (String) -> Void = { AccessibilityNotification.Announcement($0).post() }
    ) {
        self.refs = initialRefs
        self.updateLabel = updateLabel
        self.announce = announce
    }

    func prepareForOpen() {
        settingsOpen = false
        guardSecrets = Preferences.guardSecrets
        cliInstalled = Preferences.isCLIInstalled
        reload()
    }

    func menuOpened() {
        focusToken += 1
    }

    func menuClosed() {
        if guideStep == nil {
            resetInput()
        } else {
            hideValue()
            isRevealed = false
        }
        historyOpen = guideStep == nil && Preferences.historyExpanded
    }

    var guideNextTitle: String {
        if guideStep == .input && secret.isEmpty && saved == nil { return L("예시 넣기", "Use example") }
        return guideStep == .reopen ? L("시작하기", "Get started") : L("다음", "Next")
    }

    var canAdvanceGuide: Bool { guideStep != nil }

    func beginGuide() {
        guard guideStep == nil else { settingsOpen = false; return }
        historyOpen = false
        settingsOpen = false
        previewGuideStep(.input)
    }

    func nextGuideStep() {
        guard let step = guideStep else { return }
        switch step {
        case .input:
            if secret.isEmpty { secret = Self.guideExample }
            guideStep = .save
            focusToken += 1
        case .save:
            previewGuideStep(.label)
        case .label:
            if saved?.label.isEmpty == true {
                if label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { label = L("예시 API 키", "Example API key") }
                _ = saveLabel()
            }
            guideStep = .prompt
        case .prompt:
            copySavedPrompt()
        case .reopen:
            finishGuide()
        default:
            guideStep = GuideStep(rawValue: step.rawValue + 1)
        }
    }

    func previousGuideStep() {
        guard let step = guideStep, let previous = GuideStep(rawValue: step.rawValue - 1) else { return }
        previewGuideStep(previous)
    }

    private func guideReference(label: String = "") -> SecretRef {
        SecretRef(token: guideToken, label: label, createdAt: Date(), isGuarded: true)
    }

    private func previewGuideStep(_ step: GuideStep) {
        resetInput()
        switch step {
        case .input:
            break
        case .save:
            secret = Self.guideExample
        case .label:
            saved = guideReference()
        default:
            saved = guideReference(label: L("예시 API 키", "Example API key"))
            label = L("예시 API 키", "Example API key")
            hasCopiedPrompt = step.rawValue >= GuideStep.paste.rawValue
        }
        guideStep = step
        focusToken += 1
    }

    func finishGuide() {
        guard guideStep != nil else { return }
        Preferences.store.set(true, forKey: Preferences.guideCompletedKey)
        guideStep = nil
        historyOpen = Preferences.historyExpanded
        resetInput()
        focusToken += 1
    }

    private func resetInput() {
        hideValue()
        secret = ""
        label = ""
        saved = nil
        hasCopiedPrompt = false
        isRevealed = false
        labelError = nil
        errorMessage = nil
    }

    func newSecret() {
        saveLabel()
        resetInput()
        focusToken += 1
    }

    @discardableResult
    func saveLabel() -> Bool {
        guard let saved else { return false }
        guard String(label.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40)) != saved.label else { return false }
        if guideStep != nil {
            let name = String(label.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
            self.saved = guideReference(label: name)
            label = name
            labelError = nil
            announce(L("이름표 저장 동작 예시입니다", "Label save example"))
            if guideStep == .label { guideStep = .prompt }
            return true
        }
        do {
            let updated = try updateLabel(saved.token, label)
            self.saved = updated
            label = updated.label
            refs = refs.map { $0.token == updated.token ? updated : $0 }
            labelError = nil
            announce(L("이름표를 저장했습니다", "Label saved"))
            return true
        } catch {
            labelError = error.localizedDescription
            return false
        }
    }

    func copySavedPrompt() {
        guard let saved else { return }
        if guideStep == nil { copyText(RefStore.prompt(for: saved, command: Self.cliCommand())) }
        hasCopiedPrompt = true
        flashToken += 1
        announce(guideStep == nil ? L("프롬프트를 복사했습니다", "Prompt copied") : L("프롬프트 복사 동작 예시입니다", "Prompt copy example"))
        if guideStep == .prompt { guideStep = .paste }
    }

    func submit() {
        if primaryAction() {
            announce(guideStep == nil ? L("시크릿을 저장했습니다. 프롬프트 아이콘을 눌러 복사할 수 있습니다", "Secret saved. Click the prompt icon to copy it") : L("저장 동작 예시입니다", "Save example"))
        }
    }

    func primaryAction() -> Bool {
        guard saved == nil, !secret.isEmpty else { return false }
        if guideStep != nil {
            previewGuideStep(.label)
            return true
        }
        guard let ref = create(value: secret) else { return false }
        saved = ref
        secret = ""
        label = ""
        hasCopiedPrompt = false
        isRevealed = false
        labelError = nil
        return true
    }

    func reload() {
        do {
            refs = try RefStore.list()
            if let revealedToken, !refs.contains(where: { $0.token == revealedToken }) { hideValue() }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func create(value: String) -> SecretRef? {
        do {
            let ref = try RefStore.create(
                value: value,
                label: String(label.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40)),
                guarded: Preferences.guardSecrets,
                lifetime: Preferences.lifetime
            )
            errorMessage = nil
            reload()
            return ref
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    @discardableResult
    func copy(_ ref: SecretRef) -> Bool {
        copyText(RefStore.prompt(for: ref, command: Self.cliCommand()))
        announce(L("\(ref.displayName) 프롬프트를 복사했습니다", "Copied prompt for \(ref.displayName)"))
        return true
    }

    static func cliCommand() -> String {
        let installed = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/keymole")
        let own = Bundle.main.executableURL?.resolvingSymlinksInPath()
        if let own, installed.resolvingSymlinksInPath() == own {
            return "~/.local/bin/keymole"
        }
        guard let path = own?.path else { return "keymole" }
        let home = FileManager.default.homeDirectoryForCurrentUser.path + "/"
        if path.hasPrefix(home) {
            let relative = String(path.dropFirst(home.count))
            let quoted = relative.replacingOccurrences(of: "'", with: "'\\''")
            return "~/'\(quoted)'"
        }
        return path.contains(" ") ? "\"\(path)\"" : path
    }

    func copyText(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    func hideValue() {
        revealGeneration = UUID()
        revealTask?.cancel()
        revealTask = nil
        revealedToken = nil
        revealedValue = nil
    }

    func revealValue(_ ref: SecretRef) {
        guard !isApproving else { return }
        if revealedToken == ref.token { hideValue(); return }
        hideValue()
        let generation = revealGeneration
        isApproving = true
        Task { @MainActor in
            defer {
                approvalEnded()
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(300))
                    isApproving = false
                }
            }
            do {
                let context = LAContext()
                context.localizedReason = L("\(Approval.describe([ref.displayName])) 시크릿 값을 표시합니다.", "Show the secret value for \(Approval.describe([ref.displayName])).")
                let value = try await Task.detached(priority: .userInitiated) {
                    try RefStore.resolve(token: ref.token, context: context)
                }.value
                guard generation == revealGeneration, historyOpen, !settingsOpen,
                      refs.contains(where: { $0.token == ref.token }) else { return }
                revealedToken = ref.token
                revealedValue = value
                errorMessage = nil
                revealTask = Task { @MainActor in
                    try? await Task.sleep(for: .seconds(min(30, max(0, ref.expiresAt.timeIntervalSinceNow))))
                    guard !Task.isCancelled else { return }
                    hideValue()
                }
            } catch {
                if generation == revealGeneration { errorMessage = error.localizedDescription }
            }
        }
    }

    func copyRevealedValue(_ ref: SecretRef) -> Bool {
        guard revealedToken == ref.token, let revealedValue else { return false }
        guard !ref.isExpired(at: Date()) else {
            hideValue()
            errorMessage = KeymoleError.expiredToken(ref.token).localizedDescription
            return false
        }
        SecretClipboard.copy(revealedValue)
        announce(L("시크릿 값을 복사했습니다", "Secret value copied"))
        return true
    }

    func rename(_ ref: SecretRef, to name: String) {
        guard String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40)) != ref.label else { return }
        do {
            let updated = try updateLabel(ref.token, name)
            refs = refs.map { $0.token == updated.token ? updated : $0 }
            if saved?.token == updated.token {
                saved = updated
                label = updated.label
            }
            errorMessage = nil
            announce(L("이름표를 바꿨습니다", "Label changed"))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func revoke(_ ref: SecretRef) {
        do {
            try RefStore.delete(token: ref.token)
            if revealedToken == ref.token { hideValue() }
            errorMessage = nil
            reload()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func setGuardSecrets(_ enabled: Bool) {
        guard !isApproving else { return }
        guard !enabled else {
            applyGuard(true)
            return
        }
        isApproving = true
        Approval.request(reason: L("새로 저장하는 시크릿의 2차 승인을 끕니다.", "Turn off approval for newly saved secrets.")) { [weak self] error in
            let message = error?.localizedDescription
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.isApproving = false
                    if let message {
                        self.errorMessage = message
                    } else {
                        self.applyGuard(false)
                    }
                    self.approvalEnded()
                }
            }
        }
    }

    private func applyGuard(_ enabled: Bool) {
        Preferences.guardSecrets = enabled
        guardSecrets = enabled
        errorMessage = nil
    }

    func installCLI() {
        do {
            try Preferences.installCLI()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        cliInstalled = Preferences.isCLIInstalled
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
