import AppKit
import Combine
import KeymoleCore
import LocalAuthentication
import ServiceManagement
import SwiftUI

@MainActor
final class RefViewModel: ObservableObject {
    @Published private(set) var refs: [SecretRef] = []
    @Published var errorMessage: String?
    @Published var launchAtLogin = SMAppService.mainApp.status == .enabled
    @Published var guardSecrets = Preferences.guardSecrets
    @Published var cliInstalled = Preferences.isCLIInstalled
    @Published var llmInstalled = LLMIntegration.isInstalled
    @Published private(set) var isApproving = false
    @Published var secret = ""
    @Published var label = "" {
        didSet { if label != oldValue { labelError = nil } }
    }
    @Published var saved: SecretRef?
    @Published var historyOpen = false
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
        llmInstalled = LLMIntegration.isInstalled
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
        historyOpen = false
    }

    var guideNextTitle: String {
        if guideStep == .input && secret.isEmpty && saved == nil { return L("예시 넣기", "Use example", "サンプルを入力", "填入示例") }
        return guideStep == .reopen ? L("시작하기", "Get started", "使い始める", "开始使用") : L("다음", "Next", "次へ", "下一步")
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
                if label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { label = L("예시 API 키", "Example API key", "サンプル API キー", "示例 API 密钥") }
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
            saved = guideReference(label: L("예시 API 키", "Example API key", "サンプル API キー", "示例 API 密钥"))
            label = L("예시 API 키", "Example API key", "サンプル API キー", "示例 API 密钥")
            hasCopiedPrompt = step.rawValue >= GuideStep.paste.rawValue
        }
        guideStep = step
        focusToken += 1
    }

    func finishGuide() {
        guard guideStep != nil else { return }
        Preferences.store.set(true, forKey: Preferences.guideCompletedKey)
        guideStep = nil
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
            announce(L("이름표 저장 동작 예시입니다", "Label save example", "ラベル保存のサンプル", "标签保存示例"))
            if guideStep == .label { guideStep = .prompt }
            return true
        }
        do {
            let updated = try updateLabel(saved.token, label)
            self.saved = updated
            label = updated.label
            refs = refs.map { $0.token == updated.token ? updated : $0 }
            labelError = nil
            announce(L("이름표를 저장했습니다", "Label saved", "ラベルを保存しました", "标签已保存"))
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
        announce(guideStep == nil ? L("프롬프트를 복사했습니다", "Prompt copied", "プロンプトをコピーしました", "提示词已复制") : L("프롬프트 복사 동작 예시입니다", "Prompt copy example", "プロンプトコピーのサンプル", "提示词复制示例"))
        if guideStep == .prompt { guideStep = .paste }
    }

    func submit() {
        if primaryAction() {
            announce(guideStep == nil ? L("시크릿을 저장했습니다. 프롬프트 아이콘을 눌러 복사할 수 있습니다", "Secret saved. Click the prompt icon to copy it", "シークレットを保存しました。プロンプトアイコンでコピーできます", "密钥已保存。点击提示词图标即可复制") : L("저장 동작 예시입니다", "Save example", "保存のサンプル", "保存示例"))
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
        announce(L("\(ref.displayName) 프롬프트를 복사했습니다", "Copied prompt for \(ref.displayName)", "\(ref.displayName) のプロンプトをコピーしました", "已复制 \(ref.displayName) 的提示词"))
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
                context.localizedReason = L("\(Approval.describe([ref.displayName])) 시크릿 값을 표시합니다.", "Show the secret value for \(Approval.describe([ref.displayName])).", "\(Approval.describe([ref.displayName])) のシークレットを表示します。", "显示 \(Approval.describe([ref.displayName])) 的密钥值。")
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
        announce(L("시크릿 값을 복사했습니다", "Secret value copied", "シークレットをコピーしました", "密钥值已复制"))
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
            announce(L("이름표를 바꿨습니다", "Label changed", "ラベルを変更しました", "标签已更改"))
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
        Approval.request(reason: L("새로 저장하는 시크릿의 2차 승인을 끕니다.", "Turn off approval for newly saved secrets.", "新しく保存するシークレットの追加認証を無効にします。", "关闭新保存密钥的二次认证。")) { [weak self] error in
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

    func installLLMIntegration() {
        do {
            try LLMIntegration.install()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        llmInstalled = LLMIntegration.isInstalled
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
