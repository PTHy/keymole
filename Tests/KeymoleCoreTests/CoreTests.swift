import Foundation
import Testing
@testable import KeymoleCore

@Suite struct TokenTests {
    @Test func makesTokensMatchingPattern() {
        let token = RefStore.makeToken()
        #expect(token.hasPrefix("km_"))
        #expect(RefStore.tokens(in: "x \(token) y").count == 1)
    }

    @Test func recognisesCurrentAndLegacyReferencesTogether() {
        let current = "km_abcdefghijklmnopqrstuv"
        let legacy = "kh_abcdefghijklmnopqrstuv"
        let text = "A=\(current) B=\(legacy)"
        #expect(RefStore.tokens(in: text) == [current, legacy])
        #expect(RefStore.tokenCount(in: text) == 2)
        #expect(RefStore.containsReferences(in: "B=\(legacy)"))
        #expect(RefStore.substitute(in: text, values: [current: "one", legacy: "two"]) == "A=one B=two")
    }

    @Test func ignoresShortOrUnprefixedText() {
        #expect(RefStore.tokens(in: "kh_short and sk_AAAAAAAAAAAAAAAAAAAAAA").isEmpty)
    }

    @Test func substitutesKnownValues() {
        let token = RefStore.makeToken()
        #expect(RefStore.substitute(in: "A=\(token)", values: [token: "value"]) == "A=value")
    }

    @Test func refDisplayNamePrefersLabel() {
        let token = "kh_abcdefghijklmnopqrstuv"
        #expect(SecretRef(token: token, label: "운영 키", createdAt: Date()).displayName == "운영 키")
        #expect(SecretRef(token: token, label: "", createdAt: Date()).displayName == "kh_abcd…")
    }

    @Test func refExpiresAfterItsOwnLifetime() {
        let created = Date(timeIntervalSince1970: 0)
        let ref = SecretRef(token: "t", label: "", createdAt: created, lifetime: 3600)
        #expect(!ref.isExpired(at: created.addingTimeInterval(3599)))
        #expect(ref.isExpired(at: created.addingTimeInterval(3600)))
    }
}

@Suite struct EnvFileTests {
    @Test func parsesCommentsExportAndQuotes() {
        let parsed = EnvFile.parse("# note\n\nexport A=1\nB=\"two words\"\nC='x'\nnot a pair\n=skip\n")
        #expect(parsed.map(\.0) == ["A", "B", "C"])
        #expect(parsed.map(\.1) == ["1", "two words", "x"])
    }
}

@Suite struct GuardedValueTests {
    @Test func recognisesMarkerOnly() {
        #expect(GuardedValue.isGuarded(Data([0xFF, 0x02, 0x00])))
        #expect(GuardedValue.isGuarded(Data([0xFF, 0x01, 0x00])))
        #expect(!GuardedValue.isGuarded(Data("plain".utf8)))
    }
}

@Suite struct ApprovalTests {
    @Test func stripsControlCharactersFromDescriptions() {
        #expect(Approval.describe(["a\nb\tc\u{202E}d"]) == "a b c d")
    }

    @Test func limitsLongDescriptions() {
        let text = Approval.describe([String(repeating: "x", count: 200) + "END"])
        #expect(text.contains("43"))
        #expect(text.hasSuffix("END"))
    }

    @Test func namesSecretsAndWarnsWhenUnmasked() {
        let ref = SecretRef(token: "t", label: "운영 키", createdAt: Date())
        let reason = Approval.reason(action: "keymole run x", refs: [ref], masked: false)
        #expect(reason.contains("운영 키"))
        #expect(reason.contains(L("출력을 가리지 않습니다", "Output will not be masked")))
    }
}
