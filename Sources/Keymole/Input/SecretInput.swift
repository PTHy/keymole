import KeymoleCore
import AppKit
import Carbon
import SwiftUI

struct SecretInput: NSViewRepresentable {
    let placeholder: String
    @Binding var text: String
    var isEnabled = true
    var focusToken = 0
    var isRevealed = false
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
        view.isRevealed = isRevealed
        view.setText(text)
        view.requestFocus(token: focusToken)
    }
}

@MainActor
enum SecretClipboard {
    static let clearDelay: TimeInterval = 60

    static func copy(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        pasteboard.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
        let written = pasteboard.changeCount
        DispatchQueue.main.asyncAfter(deadline: .now() + clearDelay) {
            if pasteboard.changeCount == written { pasteboard.clearContents() }
        }
    }
}

final class SecretInputView: NSView {
    var onChange: (String) -> Void = { _ in }
    var onSubmit: () -> Void = {}
    var onFocusChange: (Bool) -> Void = { _ in }
    var placeholder = "" { didSet { if placeholder != oldValue { needsDisplay = true } } }
    var isRevealed = false { didSet { if isRevealed != oldValue { needsDisplay = true } } }
    var isEnabled = true {
        didSet {
            guard isEnabled != oldValue else { return }
            needsDisplay = true
            window?.invalidateCursorRects(for: self)
            if isEnabled { updateSecureInput() } else { endFocus() }
        }
    }

    private var characters: [Character] = []
    private var caret = 0
    private var selectionAnchor = 0
    private var selection: Range<Int> { min(selectionAnchor, caret)..<max(selectionAnchor, caret) }
    private var caretVisible = true
    private var blinkTimer: Timer?
    private var focusToken: Int?
    private var hasFocus = false
    private var secureInputEnabled = false

    private let textFont = NSFont.systemFont(ofSize: NSFont.systemFontSize)
    private let bullet = "•"

    override var acceptsFirstResponder: Bool { isEnabled }
    override func isAccessibilityElement() -> Bool { true }
    override func isAccessibilityEnabled() -> Bool { isEnabled }
    override func accessibilityRole() -> NSAccessibility.Role? { isEnabled ? .textField : .staticText }
    override func accessibilitySubrole() -> NSAccessibility.Subrole? { isEnabled && !isRevealed ? .secureTextField : nil }
    override func accessibilityLabel() -> String? { isEnabled ? L("시크릿 값", "Secret value", "シークレットの値", "密钥值") : placeholder }
    override func accessibilityValue() -> Any? { displayedText }
    override var isFlipped: Bool { true }
    override func resetCursorRects() {
        if isEnabled { addCursorRect(bounds, cursor: .iBeam) }
    }
    override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: 20) }

    func setText(_ text: String) {
        guard String(characters) != text else { return }
        characters = Array(text)
        caret = characters.count
        selectionAnchor = caret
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
            guard let self, let window = self.window, window.isVisible else { return }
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
        InputSourceGuard.useASCII()
        updateSecureInput()
        setCaretBlinking(true)
        onFocusChange(true)
    }

    func endFocus() {
        guard hasFocus else { return }
        hasFocus = false
        updateSecureInput()
        InputSourceGuard.restore()
        setCaretBlinking(false)
        selectionAnchor = caret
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
            selectionAnchor = 0
            caret = characters.count
        } else {
            let index = caretIndex(forX: convert(event.locationInWindow, from: nil).x)
            if !event.modifierFlags.contains(.shift) { selectionAnchor = index }
            caret = index
        }
        showCaret()
    }

    override func mouseDragged(with event: NSEvent) {
        guard isEnabled else { return }
        caret = caretIndex(forX: convert(event.locationInWindow, from: nil).x)
        showCaret()
    }

    override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if !isEnabled {
            if event.keyCode == 36 || event.keyCode == 76 { onSubmit() }
            return
        }
        if flags.contains(.command) {
            handleCommand(event.charactersIgnoringModifiers?.lowercased() ?? "")
            return
        }
        switch event.keyCode {
        case 36, 76:
            onSubmit()
        case 48:
            if flags.contains(.shift) { window?.selectPreviousKeyView(nil) } else { window?.selectNextKeyView(nil) }
        case 51:
            deleteBackward()
        case 117:
            deleteForward()
        case 123:
            moveCaret(to: selection.isEmpty || flags.contains(.shift) ? caret - 1 : selection.lowerBound, extending: flags.contains(.shift))
        case 124:
            moveCaret(to: selection.isEmpty || flags.contains(.shift) ? caret + 1 : selection.upperBound, extending: flags.contains(.shift))
        default:
            insert(event.characters ?? "")
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self, isEnabled,
              event.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.command)
        else { return super.performKeyEquivalent(with: event) }
        handleCommand(event.charactersIgnoringModifiers?.lowercased() ?? "")
        return true
    }

    private func handleCommand(_ key: String) {
        let pasteboard = NSPasteboard.general
        switch key {
        case "v":
            let text = pasteboard.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            insert(text)
        case "a":
            selectionAnchor = 0
            caret = characters.count
            showCaret()
        case "c":
            guard isRevealed, !selection.isEmpty else { return }
            SecretClipboard.copy(String(characters[selection]))
        case "x":
            guard isRevealed, !selection.isEmpty else { return }
            SecretClipboard.copy(String(characters[selection]))
            replaceSelection(with: [])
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
        replaceSelection(with: Array(accepted))
    }

    private func deleteBackward() {
        if !selection.isEmpty {
            replaceSelection(with: [])
        } else if caret > 0 {
            caret -= 1
            characters.remove(at: caret)
            selectionAnchor = caret
            textChanged()
        }
    }

    private func deleteForward() {
        if !selection.isEmpty {
            replaceSelection(with: [])
        } else if caret < characters.count {
            characters.remove(at: caret)
            selectionAnchor = caret
            textChanged()
        }
    }

    private func replaceSelection(with replacement: [Character]) {
        let range = selection
        characters.replaceSubrange(range, with: replacement)
        caret = range.lowerBound + replacement.count
        selectionAnchor = caret
        textChanged()
    }

    private func textChanged() {
        showCaret()
        onChange(String(characters))
    }

    private func moveCaret(to position: Int, extending: Bool = false) {
        caret = max(0, min(characters.count, position))
        if !extending { selectionAnchor = caret }
        showCaret()
    }

    private func showCaret() {
        caretVisible = true
        needsDisplay = true
    }

    private var attributes: [NSAttributedString.Key: Any] {
        [.font: textFont, .foregroundColor: NSColor.labelColor]
    }

    private var displayedText: String {
        isRevealed ? String(characters) : String(repeating: bullet, count: characters.count)
    }

    private func textOffset(at index: Int) -> CGFloat {
        let prefix = isRevealed ? String(characters.prefix(index)) : String(repeating: bullet, count: index)
        return (prefix as NSString).size(withAttributes: attributes).width
    }

    private var scrollOffset: CGFloat {
        max(0, textOffset(at: caret) - bounds.width + 3)
    }

    private func caretIndex(forX x: CGFloat) -> Int {
        let target = x + scrollOffset
        var lower = 0
        var upper = characters.count
        while lower < upper {
            let middle = (lower + upper) / 2
            if textOffset(at: middle) < target { lower = middle + 1 } else { upper = middle }
        }
        guard lower > 0 else { return 0 }
        return abs(textOffset(at: lower) - target) < abs(textOffset(at: lower - 1) - target) ? lower : lower - 1
    }

    override func draw(_ dirtyRect: NSRect) {
        let height = ceil(textFont.ascender - textFont.descender)
        let top = (bounds.height - height) / 2
        NSBezierPath(rect: bounds).addClip()

        if characters.isEmpty {
            (placeholder as NSString).draw(
                at: NSPoint(x: 0, y: top),
                withAttributes: [.font: textFont, .foregroundColor: isEnabled ? NSColor.placeholderTextColor : NSColor.labelColor]
            )
        } else {
            let offset = scrollOffset
            if !selection.isEmpty {
                NSColor.selectedTextBackgroundColor.setFill()
                let start = textOffset(at: selection.lowerBound)
                let width = textOffset(at: selection.upperBound) - start
                NSBezierPath(roundedRect: NSRect(x: start - offset, y: top - 1, width: width, height: height + 2), xRadius: 3, yRadius: 3).fill()
            }
            (displayedText as NSString).draw(at: NSPoint(x: -offset, y: top), withAttributes: attributes)
        }

        if isEnabled, window?.firstResponder === self, caretVisible, selection.isEmpty {
            NSColor.labelColor.setFill()
            let x = characters.isEmpty ? 0 : textOffset(at: caret) - scrollOffset
            NSRect(x: x, y: top, width: 1, height: height).fill()
        }
    }
}
