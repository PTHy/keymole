import AppKit
import KeymoleCore

enum HandoffDialog {
    @MainActor
    static func ask(label: String, request: HandoffRequest) -> String? {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        if let iconURL = Preferences.appBundle.url(forResource: "Keymole", withExtension: "icns") {
            alert.icon = NSImage(contentsOf: iconURL)
        }
        alert.messageText = L("Keymole에 시크릿 저장", "Save a secret to Keymole", "Keymole にシークレットを保存", "将密钥保存到 Keymole")
        alert.informativeText = label.isEmpty
            ? L("값은 Keychain에만 저장되고, LLM에게는 참조 키만 전달됩니다.", "The value stays in Keychain. The LLM receives only a reference key.", "値はキーチェーンにのみ保存され、LLM には参照キーだけが渡されます。", "值仅保存在钥匙串中，LLM 只会收到引用密钥。")
            : L("\(label) 값을 입력하세요. LLM에게는 참조 키만 전달됩니다.", "Enter the value for \(label). The LLM receives only a reference key.", "\(label) の値を入力してください。LLM には参照キーだけが渡されます。", "请输入 \(label) 的值。LLM 只会收到引用密钥。")
        alert.informativeText += "\n\n" + (request.guarded
            ? L("2차 승인 켜짐: 암호화하여 저장하고 사용할 때 인증합니다.", "Approval on: stored encrypted; authentication is required to use it.", "追加認証オン：暗号化して保存し、使用時に認証します。", "二次认证已开启：加密保存，使用时需要认证。")
            : L("2차 승인이 꺼져 있어 새 시크릿은 승인 없이 쓰입니다. 값이 Keychain에 평문으로 저장됩니다.", "Approval is off, so new secrets are used without approval. The value is stored as plaintext in Keychain.", "追加認証が無効です。新しいシークレットは認証なしで使われ、キーチェーンに平文で保存されます。", "二次认证已关闭，新密钥无需认证即可使用，并以明文保存在钥匙串中。"))
        alert.informativeText += "\n\n" + L("요청: ", "Request: ", "リクエスト: ", "请求：") + request.id
        alert.informativeText += "\n" + L("5분 뒤 저장 없이 만료됩니다.", "Expires after 5 minutes without saving.", "5 分後に保存せず期限切れになります。", "5 分钟后过期，不会保存。")
        let save = alert.addButton(withTitle: L("저장", "Save", "保存", "保存"))
        alert.addButton(withTitle: L("취소", "Cancel", "キャンセル", "取消"))
        let confirmation = HandoffConfirmation(save: save)
        if !request.guarded {
            alert.showsSuppressionButton = true
            alert.suppressionButton?.title = L("보호 없이 저장하는 데 동의합니다", "I confirm saving without protection", "保護なしで保存することに同意します", "我确认不启用保护保存")
            alert.suppressionButton?.target = confirmation
            alert.suppressionButton?.action = #selector(HandoffConfirmation.changed(_:))
            save.isEnabled = false
        }
        let field = HandoffSecureTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
        field.placeholderString = L("시크릿 값", "Secret value", "シークレットの値", "密钥值")
        alert.accessoryView = field
        alert.window.level = .floating
        alert.window.initialFirstResponder = field

        let timer = Timer(timeInterval: 0.25, repeats: true) { _ in
            MainActor.assumeIsolated {
                if request.isExpired() { app.abortModal() }
            }
        }
        RunLoop.main.add(timer, forMode: .modalPanel)
        defer { timer.invalidate(); alert.window.orderOut(nil) }
        let response = withExtendedLifetime(confirmation) { alert.runModal() }
        let value = field.stringValue
        field.stringValue = ""
        return response == .alertFirstButtonReturn
            && request.canSave(confirmedUnprotected: alert.suppressionButton?.state == .on) ? value : nil
    }
}

@MainActor
private final class HandoffConfirmation: NSObject {
    let save: NSButton
    init(save: NSButton) { self.save = save }
    @objc func changed(_ sender: NSButton) { save.isEnabled = sender.state == .on }
}

private final class HandoffSecureTextField: NSSecureTextField {
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if isEnabled,
           modifiers == .command || modifiers == .control,
           event.charactersIgnoringModifiers?.lowercased() == "v",
           let editor = currentEditor() {
            editor.paste(self)
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}
