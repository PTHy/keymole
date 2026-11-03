import Carbon

@MainActor
enum InputSourceGuard {
    private static var previous: TISInputSource?

    static func useASCII() {
        guard previous == nil else { return }
        let current = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
        let ascii = TISCopyCurrentASCIICapableKeyboardInputSource().takeRetainedValue()
        guard identifier(of: current) != identifier(of: ascii) else { return }
        if TISSelectInputSource(ascii) == noErr {
            previous = current
        }
    }

    static func restore() {
        guard let source = previous else { return }
        previous = nil
        TISSelectInputSource(source)
    }

    private static func identifier(of source: TISInputSource) -> String? {
        guard let raw = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else { return nil }
        return Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String
    }
}
