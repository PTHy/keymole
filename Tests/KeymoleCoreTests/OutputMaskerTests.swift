import Foundation
import Testing
@testable import KeymoleCore

private func masked(_ chunks: [String], secrets: [String]) -> String {
    var masker = OutputMasker(secrets: secrets)
    var output = chunks.flatMap { masker.process(Array($0.utf8)) }
    output += masker.finish()
    return String(decoding: output, as: UTF8.self)
}

private let hidden = String(decoding: OutputMasker.replacement, as: UTF8.self)

@Suite struct OutputMaskerTests {
    @Test func concealsEveryOccurrence() {
        #expect(masked(["a=sekret b=sekret\n"], secrets: ["sekret"]) == "a=\(hidden) b=\(hidden)\n")
    }

    @Test func concealsValueSplitAcrossChunks() {
        #expect(masked(["key=se", "kr", "et;"], secrets: ["sekret"]) == "key=\(hidden);")
    }

    @Test func emitsHeldPrefixWhenStreamEnds() {
        #expect(masked(["key=sek"], secrets: ["sekret"]) == "key=sek")
    }

    @Test func releasesHeldPrefixThatDoesNotMatch() {
        #expect(masked(["sek", "tion"], secrets: ["sekret"]) == "sektion")
    }

    @Test func prefersLongestOverlappingSecret() {
        #expect(masked(["abcdef"], secrets: ["abc", "abcdef"]) == hidden)
    }

    @Test func handlesMultibyteValues() {
        #expect(masked(["값=비밀번호"], secrets: ["비밀"]) == "값=\(hidden)번호")
    }

    @Test func leavesOutputAloneWithoutSecrets() {
        #expect(masked(["plain"], secrets: [""]) == "plain")
    }
}
