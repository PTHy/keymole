import AppKit
import KeymoleCore

enum HandoffDialog {
    @MainActor
    static func ask(label: String) -> String? {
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
        alert.addButton(withTitle: L("저장", "Save", "保存", "保存"))
        alert.addButton(withTitle: L("취소", "Cancel", "キャンセル", "取消"))
        let field = HandoffSecureTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
        field.placeholderString = L("시크릿 값", "Secret value", "シークレットの値", "密钥值")
        alert.accessoryView = field
        alert.window.level = .floating
        alert.window.initialFirstResponder = field

        let response = alert.runModal()
        let value = field.stringValue
        field.stringValue = ""
        return response == .alertFirstButtonReturn ? value : nil
    }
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
