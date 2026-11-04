import AppKit
import Carbon
import SwiftUI

struct SecretInput: NSViewRepresentable {
    let placeholder: String
    @Binding var text: String
    var isEnabled = true
    var focusToken = 0
    @Binding var isFocused: Bool
    var onSubmit: () -> Void

    func makeNSView(context: Context) -> SecretInputView {
        SecretInputView()
    }

    func updateNSView(_ view: SecretInputView, context: Context) {
        view.onChange = { text = $0 }
        view.onSubmit = onSubmit
        view.onFocusChange = { focused in
            DispatchQueue.main.async { isFocused = focused }
        }
        view.placeholder = placeholder
        view.isEnabled = isEnabled
        view.setText(text)
        view.requestFocus(token: focusToken)
    }
}

final class SecretInputView: NSView {
    var onChange: (String) -> Void = { _ in }
    var onSubmit: () -> Void = {}
    var onFocusChange: (Bool) -> Void = { _ in }
    var placeholder = "" { didSet { if placeholder != oldValue { needsDisplay = true } } }
    var isEnabled = true {
        didSet {
            guard isEnabled != oldValue else { return }
            needsDisplay = true
            updateSecureInput()
        }
    }

    private var characters: [Character] = []
    private var caret = 0
    private var allSelected = false
    private var caretVisible = true
    private var blinkTimer: Timer?
    private var focusToken: Int?
    private var hasFocus = false
    private var secureInputEnabled = false

    private let textFont = NSFont.systemFont(ofSize: NSFont.systemFontSize)
    private let bullet = "•"

    override var acceptsFirstResponder: Bool { isEnabled }
    override var isFlipped: Bool { true }
    override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: 20) }

    func setText(_ text: String) {
        guard String(characters) != text else { return }
        characters = Array(text)
        caret = characters.count
        allSelected = false
        needsDisplay = true
    }

    func requestFocus(token: Int) {
        guard focusToken != token, window != nil else { return }
        focusToken = token
        focus()
    }

    private func focus() {
        guard isEnabled else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self, let window = self.window else { return }
            window.makeFirstResponder(self)
            if window.firstResponder === self { self.beginFocus() }
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { focus() } else { endFocus() }
    }

    private func updateSecureInput() {
        let wanted = hasFocus && isEnabled
        guard wanted != secureInputEnabled else { return }
        secureInputEnabled = wanted
        if wanted { EnableSecureEventInput() } else { DisableSecureEventInput() }
    }

    private func beginFocus() {
        guard !hasFocus else { return }
        hasFocus = true
        updateSecureInput()
        setCaretBlinking(true)
        onFocusChange(true)
    }

    func endFocus() {
        guard hasFocus else { return }
        hasFocus = false
        updateSecureInput()
        setCaretBlinking(false)
        allSelected = false
        onFocusChange(false)
    }

    override func becomeFirstResponder() -> Bool {
        beginFocus()
        return true
    }

    override func resignFirstResponder() -> Bool {
        endFocus()
        return true
    }

    private func setCaretBlinking(_ on: Bool) {
        blinkTimer?.invalidate()
        blinkTimer = nil
        caretVisible = true
        needsDisplay = true
        guard on else { return }
        let timer = Timer(timeInterval: 0.55, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.caretVisible.toggle()
                self.needsDisplay = true
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        blinkTimer = timer
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        window?.makeFirstResponder(self)
        beginFocus()
        if event.clickCount >= 2 {
            allSelected = !characters.isEmpty
        } else {
            allSelected = false
            caret = caretIndex(forX: convert(event.locationInWindow, from: nil).x)
        }
        showCaret()
    }

    override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if !isEnabled {
            if event.keyCode == 36 || event.keyCode == 76 { onSubmit() }
            if event.keyCode == 53 { enclosingMenuItem?.menu?.cancelTracking() }
            return
        }
        if flags.contains(.command) {
            handleCommand(event.charactersIgnoringModifiers?.lowercased() ?? "")
            return
        }
        switch event.keyCode {
        case 36, 76:
            onSubmit()
        case 53:
            enclosingMenuItem?.menu?.cancelTracking()
        case 51:
            deleteBackward()
        case 117:
            deleteForward()
        case 123:
            moveCaret(to: allSelected ? 0 : caret - 1)
        case 124:
            moveCaret(to: allSelected ? characters.count : caret + 1)
        default:
            insert(event.characters ?? "")
        }
    }

    private func handleCommand(_ key: String) {
        let pasteboard = NSPasteboard.general
        switch key {
        case "v":
            let text = pasteboard.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            insert(text)
        case "a":
            allSelected = !characters.isEmpty
            showCaret()
        case "c":
            guard allSelected else { return }
            pasteboard.clearContents()
            pasteboard.setString(String(characters), forType: .string)
        case "x":
            guard allSelected else { return }
            pasteboard.clearContents()
            pasteboard.setString(String(characters), forType: .string)
            replaceAll(with: [])
        default:
            break
        }
    }

    private func insert(_ text: String) {
        let accepted = text.filter { character in
            character.unicodeScalars.allSatisfy { scalar in
                !CharacterSet.controlCharacters.contains(scalar) && !(0xF700...0xF8FF).contains(scalar.value)
            }
        }
        guard !accepted.isEmpty else { return }
        if allSelected {
            replaceAll(with: Array(accepted))
            return
        }
        characters.insert(contentsOf: accepted, at: caret)
        caret += accepted.count
        textChanged()
    }

    private func deleteBackward() {
        if allSelected {
            replaceAll(with: [])
        } else if caret > 0 {
            caret -= 1
            characters.remove(at: caret)
            textChanged()
        }
    }

    private func deleteForward() {
        if allSelected {
            replaceAll(with: [])
        } else if caret < characters.count {
            characters.remove(at: caret)
            textChanged()
        }
    }

    private func replaceAll(with replacement: [Character]) {
        characters = replacement
        caret = replacement.count
        allSelected = false
        textChanged()
    }

    private func textChanged() {
        showCaret()
        onChange(String(characters))
    }

    private func moveCaret(to position: Int) {
        caret = max(0, min(characters.count, position))
        allSelected = false
        showCaret()
    }

    private func showCaret() {
        caretVisible = true
        needsDisplay = true
    }

    private var attributes: [NSAttributedString.Key: Any] {
        [.font: textFont, .foregroundColor: NSColor.labelColor]
    }

    private var bulletWidth: CGFloat {
        (bullet as NSString).size(withAttributes: attributes).width
    }

    private var scrollOffset: CGFloat {
        max(0, CGFloat(caret) * bulletWidth - bounds.width + 3)
    }

    private func caretIndex(forX x: CGFloat) -> Int {
        let index = Int(((x + scrollOffset) / bulletWidth).rounded())
        return max(0, min(characters.count, index))
    }

    override func draw(_ dirtyRect: NSRect) {
        let height = ceil(textFont.ascender - textFont.descender)
        let top = (bounds.height - height) / 2
        NSBezierPath(rect: bounds).addClip()

        if characters.isEmpty {
            (placeholder as NSString).draw(
                at: NSPoint(x: 0, y: top),
                withAttributes: [.font: textFont, .foregroundColor: NSColor.placeholderTextColor]
            )
        } else {
            let offset = scrollOffset
            if allSelected {
                NSColor.selectedTextBackgroundColor.setFill()
                let width = CGFloat(characters.count) * bulletWidth
                NSBezierPath(roundedRect: NSRect(x: -offset, y: top - 1, width: width, height: height + 2), xRadius: 3, yRadius: 3).fill()
            }
            let dots = String(repeating: bullet, count: characters.count)
            (dots as NSString).draw(at: NSPoint(x: -offset, y: top), withAttributes: attributes)
        }

        if isEnabled, window?.firstResponder === self, caretVisible, !allSelected {
            NSColor.labelColor.setFill()
            let x = characters.isEmpty ? 0 : CGFloat(caret) * bulletWidth - scrollOffset
            NSRect(x: x, y: top, width: 1, height: height).fill()
        }
    }
}
