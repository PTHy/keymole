import Testing
@testable import KeymoleCore

@Suite struct LocalizationTests {
    @Test func resolvesFirstSystemLanguage() {
        #expect(AppLanguage.system.resolved(preferredLanguages: ["ko-KR", "en-US"]) == .ko)
        #expect(AppLanguage.system.resolved(preferredLanguages: ["ja-JP", "en-US"]) == .ja)
        #expect(AppLanguage.system.resolved(preferredLanguages: ["zh-Hans-CN"]) == .zhHans)
        #expect(AppLanguage.system.resolved(preferredLanguages: ["zh-Hant-TW"]) == .zhHans)
        #expect(AppLanguage.system.resolved(preferredLanguages: ["en-GB", "ko-KR"]) == .en)
        #expect(AppLanguage.system.resolved(preferredLanguages: ["fr-FR", "ja-JP"]) == .en)
        #expect(AppLanguage.system.resolved(preferredLanguages: []) == .en)
    }

    @Test func explicitSelectionOverridesSystemLanguage() {
        for language in [AppLanguage.ko, .en, .ja, .zhHans] {
            #expect(language.resolved(preferredLanguages: ["fr-FR"]) == language)
            #expect(AppLanguage(rawValue: language.rawValue) == language)
        }
        #expect(AppLanguage(rawValue: "system") == .system)
    }

    @Test func selectsTranslationAndPreservesInterpolatedText() {
        let name = "example-key"
        #expect(AppLanguage.ko.localized("저장 \(name)", "Save \(name)", "保存 \(name)", "保存 \(name)") == "저장 \(name)")
        #expect(AppLanguage.en.localized("저장", "Save", "保存", "保存") == "Save")
        #expect(AppLanguage.ja.localized("다음", "Next", "次へ", "下一步") == "次へ")
        #expect(AppLanguage.zhHans.localized("다음", "Next", "次へ", "下一步") == "下一步")
    }

    @Test func promptReplyLanguageFollowsSelection() {
        #expect(AppLanguage.ko.replyLanguageName() == "Korean")
        #expect(AppLanguage.en.replyLanguageName() == "English")
        #expect(AppLanguage.ja.replyLanguageName() == "Japanese")
        #expect(AppLanguage.zhHans.replyLanguageName() == "Simplified Chinese")
        #expect(AppLanguage.system.replyLanguageName(preferredLanguages: ["ja-JP"]) == "Japanese")
        #expect(AppLanguage.system.replyLanguageName(preferredLanguages: ["zh-CN"]) == "Simplified Chinese")
        #expect(AppLanguage.system.replyLanguageName(preferredLanguages: ["fr-FR"]) == "French")
        #expect(AppLanguage.system.replyLanguageName(preferredLanguages: []) == "English")
    }

    @Test func languageNamesRemainRecognizable() {
        #expect(AppLanguage.ko.title == "한국어")
        #expect(AppLanguage.en.title == "English")
        #expect(AppLanguage.ja.title == "日本語")
        #expect(AppLanguage.zhHans.title == "简体中文")
    }
}
