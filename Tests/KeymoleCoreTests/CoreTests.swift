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
    @Test func parsesCommentsExportAndQuotes() throws {
        let parsed = try EnvFile.parse("# note\n\nexport A=1\nB=\"two words\"\nC='x'\nnot a pair\n=skip\n")
        #expect(parsed.map(\.0) == ["A", "B", "C"])
        #expect(parsed.map(\.1) == ["1", "two words", "x"])
    }

    @Test func stripsInlineCommentsOutsideQuotes() throws {
        let parsed = try EnvFile.parse("A=km_abcdefghijklmnopqrstuv # prod\nB=\"x # y\" # note\nC=a#b\nexport\tD=4\r\nE= # empty\n")
        #expect(parsed.map(\.0) == ["A", "B", "C", "D", "E"])
        #expect(parsed.map(\.1) == ["km_abcdefghijklmnopqrstuv", "x # y", "a#b", "4", ""])
    }

    @Test func keepsOnlyTheLastDuplicateKey() throws {
        let parsed = try EnvFile.parse("A=km_abcdefghijklmnopqrstuv\nB=2\nA=3\n")
        #expect(parsed.map(\.0) == ["B", "A"])
        #expect(parsed.map(\.1) == ["2", "3"])
    }

    @Test func rejectsUnclosedQuotesWithLineNumber() {
        #expect(throws: KeymoleError.invalidEnvLine(path: "x.env", line: 2)) {
            try EnvFile.parse("A=1\nKEY=\"-----BEGIN\nabc==\n-----END\"\n", path: "x.env")
        }
        #expect(throws: KeymoleError.invalidEnvLine(path: ".env", line: 1)) {
            try EnvFile.parse("A=\"a\" trailing\n")
        }
    }
}

@Suite struct SubstitutionTests {
    @Test func doesNotRescanInsertedValues() {
        let a = "km_aaaaaaaaaaaaaaaaaaaaaa"
        let b = "km_bbbbbbbbbbbbbbbbbbbbbb"
        let values = [a: "x \(b) y", b: "SECRET"]
        #expect(RefStore.substitute(in: "\(a)|\(b)", values: values) == "x \(b) y|SECRET")
    }

    @Test func ignoresTokensEmbeddedInLongerWords() {
        let embedded = "Zkm_abcdefghijklmnopqrstuvZ"
        #expect(RefStore.tokens(in: embedded).isEmpty)
        #expect(RefStore.tokens(in: "x=km_abcdefghijklmnopqrstuv;").count == 1)
        #expect(RefStore.substitute(in: embedded, values: ["km_abcdefghijklmnopqrstuv": "v"]) == embedded)
    }
}

@Suite struct FileReplacementTests {
    private func makeDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("keymole-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func leftovers(in directory: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.contains(".keymole-") }
    }

    @Test func replacesAllFilesAndKeepsMode() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let a = directory.appendingPathComponent("a.env")
        let b = directory.appendingPathComponent("b.env")
        try "A=ref".write(to: a, atomically: true, encoding: .utf8)
        try "B=ref".write(to: b, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o640], ofItemAtPath: a.path)

        try FileReplacement.replace([
            .init(url: a, original: "A=ref", replacement: "A=one"),
            .init(url: b, original: "B=ref", replacement: "B=two"),
        ])

        #expect(try String(contentsOf: a, encoding: .utf8) == "A=one")
        #expect(try String(contentsOf: b, encoding: .utf8) == "B=two")
        let mode = try FileManager.default.attributesOfItem(atPath: a.path)[.posixPermissions] as? NSNumber
        #expect(mode?.intValue == 0o640)
        #expect(try leftovers(in: directory).isEmpty)
    }

    @Test func changesNothingWhenAnyFileChangedSinceRead() throws {
        let directory = try makeDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let a = directory.appendingPathComponent("a.env")
        let b = directory.appendingPathComponent("b.env")
        try "A=ref".write(to: a, atomically: true, encoding: .utf8)
        try "B=edited".write(to: b, atomically: true, encoding: .utf8)

        #expect(throws: KeymoleError.fileChanged(b.path)) {
            try FileReplacement.replace([
                .init(url: a, original: "A=ref", replacement: "A=one"),
                .init(url: b, original: "B=ref", replacement: "B=two"),
            ])
        }
        #expect(try String(contentsOf: a, encoding: .utf8) == "A=ref")
        #expect(try String(contentsOf: b, encoding: .utf8) == "B=edited")
        #expect(try leftovers(in: directory).isEmpty)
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

    @Test func requiresApprovalForGuardedOrUnmaskedOnly() {
        let ref = SecretRef(token: "t", label: "", createdAt: Date())
        #expect(!Approval.isRequired(guarded: [], all: [], masked: false))
        #expect(!Approval.isRequired(guarded: [], all: [ref], masked: true))
        #expect(Approval.isRequired(guarded: [], all: [ref], masked: false))
        #expect(Approval.isRequired(guarded: [ref], all: [ref], masked: true))
    }

    @Test func namesSecretsAndWarnsWhenUnmasked() {
        let ref = SecretRef(token: "t", label: "운영 키", createdAt: Date())
        let reason = Approval.reason(action: "keymole run x", refs: [ref], masked: false)
        #expect(reason.contains("운영 키"))
        #expect(reason.contains(L("출력을 가리지 않습니다", "Output will not be masked", "出力はマスクされません", "输出不会被遮蔽")))
    }
}
