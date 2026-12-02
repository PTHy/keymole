import Foundation
import Security
import Testing
@testable import KeymoleCore

@Suite struct LabelTests {
    @Test func normalizesControlCharactersInLabels() {
        #expect(RefStore.normalizedLabel("prod\n\u{1B}[2Jkey\t") == "prod [2Jkey")
    }

    @Test func rejectsPlaintextPayloadMarkedAsGuarded() throws {
        let token = RefStore.makeToken()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: RefStore.service,
            kSecAttrAccount as String: token,
        ]
        var item = query
        item[kSecAttrGeneric as String] = Data(#"{"lifetime":3600,"guarded":true}"#.utf8)
        item[kSecValueData as String] = Data("swapped".utf8)
        try #require(SecItemAdd(item as CFDictionary, nil) == errSecSuccess)
        defer {
            #expect(SecItemDelete(query as CFDictionary) == errSecSuccess)
            #expect(SecItemCopyMatching(query as CFDictionary, nil) == errSecItemNotFound)
        }

        #expect(throws: KeymoleError.corruptedValue) { try RefStore.resolve(token: token) }
    }

    @Test func renamesOnlyMetadataAndPreservesProtectedPayload() throws {
        let token = RefStore.makeToken()
        let payload = Data([0xFF, 0x01, 0x00, 0x02, 0x08, 0x09, 0x0A])
        let metadata = Data(#"{"lifetime":3600,"guarded":true}"#.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: RefStore.service,
            kSecAttrAccount as String: token,
        ]
        var item = query
        item[kSecAttrComment as String] = "label-test"
        item[kSecAttrGeneric as String] = metadata
        item[kSecValueData as String] = payload
        let status = SecItemAdd(item as CFDictionary, nil)
        try #require(status == errSecSuccess)
        defer {
            let deletion = SecItemDelete(query as CFDictionary)
            #expect(deletion == errSecSuccess)
            #expect(SecItemCopyMatching(query as CFDictionary, nil) == errSecItemNotFound)
        }

        let original = try attributes(query)
        let ref = try RefStore.rename(token: token, label: " \n" + String(repeating: "가", count: 42) + "\t ")
        #expect(ref.label == String(repeating: "가", count: 40))
        #expect(ref.isGuarded)
        #expect(ref.lifetime == 3600)
        #expect(ref.createdAt == original[kSecAttrCreationDate as String] as? Date)
        let stored = try attributes(query)
        #expect(stored[kSecValueData as String] as? Data == payload)
        #expect(stored[kSecAttrGeneric as String] as? Data == metadata)
        #expect(stored[kSecAttrComment as String] as? String == ref.label)

        #expect(throws: KeymoleError.expiredToken(token)) {
            _ = try RefStore.rename(token: token, label: "should-not-save", now: ref.expiresAt)
        }
        #expect(try attributes(query)[kSecAttrComment as String] as? String == ref.label)

        let cleared = try RefStore.rename(token: token, label: " \n ")
        #expect(cleared.label.isEmpty)
        let clearedAttributes = try attributes(query)
        #expect(clearedAttributes[kSecAttrLabel as String] as? String == "Keymole \(token)")
        #expect(clearedAttributes[kSecValueData as String] as? Data == payload)
    }

    @Test func refusesUnknownReference() {
        let token = RefStore.makeToken()
        #expect(throws: KeymoleError.unknownToken(token)) {
            _ = try RefStore.rename(token: token, label: "missing")
        }
    }

    private func attributes(_ query: [String: Any]) throws -> [String: Any] {
        var lookup = query
        lookup[kSecReturnAttributes as String] = true
        lookup[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(lookup as CFDictionary, &result)
        try #require(status == errSecSuccess)
        return try #require(result as? [String: Any])
    }
}
