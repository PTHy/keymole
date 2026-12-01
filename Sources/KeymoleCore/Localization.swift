import Foundation

public enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case system, ko, en, ja
    case zhHans = "zh-Hans"

    public var id: String { rawValue }

    public nonisolated(unsafe) static var current: AppLanguage = .system

    public var title: String {
        switch self {
        case .system: return L("시스템 설정", "System", "システム設定", "系统设置")
        case .ko: return "한국어"
        case .en: return "English"
        case .ja: return "日本語"
        case .zhHans: return "简体中文"
        }
    }

    public func resolved(preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        guard self == .system else { return self }
        let code = Locale(identifier: preferredLanguages.first ?? "en").language.languageCode?.identifier
        switch code {
        case "ko": return .ko
        case "ja": return .ja
        case "zh": return .zhHans
        default: return .en
        }
    }

    public static var isKorean: Bool { current.resolved() == .ko }

    public func localized(_ ko: String, _ en: String, _ ja: String, _ zhHans: String) -> String {
        switch resolved() {
        case .ko: return ko
        case .ja: return ja
        case .zhHans: return zhHans
        case .en, .system: return en
        }
    }

    public func replyLanguageName(preferredLanguages: [String] = Locale.preferredLanguages) -> String {
        switch self {
        case .ko: return "Korean"
        case .en: return "English"
        case .ja: return "Japanese"
        case .zhHans: return "Simplified Chinese"
        case .system:
            let language = resolved(preferredLanguages: preferredLanguages)
            if language != .en { return language.replyLanguageName() }
            let code = Locale(identifier: preferredLanguages.first ?? "en").language.languageCode?.identifier ?? "en"
            return Locale(identifier: "en").localizedString(forLanguageCode: code) ?? "English"
        }
    }

    public static var replyLanguageName: String { current.replyLanguageName() }
}

public func L(_ ko: String, _ en: String, _ ja: String, _ zhHans: String) -> String {
    AppLanguage.current.localized(ko, en, ja, zhHans)
}
