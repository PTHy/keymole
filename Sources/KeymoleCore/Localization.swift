import Foundation

public enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system, ko, en

    public var id: String { rawValue }

    public nonisolated(unsafe) static var current: AppLanguage = .system

    public static var isKorean: Bool {
        switch current {
        case .ko: return true
        case .en: return false
        case .system: return Locale.preferredLanguages.first?.hasPrefix("ko") ?? false
        }
    }

    public static var replyLanguageName: String {
        switch current {
        case .ko: return "Korean"
        case .en: return "English"
        case .system:
            let code = Locale(identifier: Locale.preferredLanguages.first ?? "en").language.languageCode?.identifier ?? "en"
            return Locale(identifier: "en").localizedString(forLanguageCode: code) ?? "English"
        }
    }
}

public func L(_ ko: String, _ en: String) -> String {
    AppLanguage.isKorean ? ko : en
}
