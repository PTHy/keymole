import Foundation

public enum CopyStyle: String, CaseIterable, Identifiable, Sendable {
    case commandAndGuidance
    case commandOnly
    case guidanceOnly

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .commandAndGuidance: return "명령어 + 안내문"
        case .commandOnly: return "명령어만"
        case .guidanceOnly: return "안내문만"
        }
    }
}

public enum Reference {
    public static func command(for entry: SecretEntry) -> String {
        "keyhole run \(entry.namespace) <command>"
    }

    public static func guidance(for entry: SecretEntry) -> String {
        "\(entry.name) is available via `keyhole run \(entry.namespace)`. "
            + "Wrap commands like `keyhole run \(entry.namespace) python main.py`. "
            + "Do not print or echo the value."
    }

    public static func text(for entry: SecretEntry, style: CopyStyle) -> String {
        switch style {
        case .commandAndGuidance: return command(for: entry) + "\n" + guidance(for: entry)
        case .commandOnly: return command(for: entry)
        case .guidanceOnly: return guidance(for: entry)
        }
    }
}
