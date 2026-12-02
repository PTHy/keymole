import Foundation
import Security
import Testing
@testable import KeymoleCore

@Suite struct MigrationTests {
    @Test func movesLegacyItemWithoutChangingPayloadOrLifetime() throws {
        let token = "kh_" + SecretGenerator.randomAlphanumeric(count: 22)
        let payload = Data([0xFF, 0x01, 0x00, 0x02, 0x08, 0x09, 0x0A])
        let metadata = Data(#"{"lifetime":3600,"guarded":true}"#.utf8)
        let legacy: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "keyhole",
            kSecAttrAccount as String: token,
        ]
        var item = legacy
        item[kSecAttrGeneric as String] = metadata
        item[kSecValueData as String] = payload
        #expect(SecItemAdd(item as CFDictionary, nil) == errSecSuccess)
        defer {
            _ = try? RefStore.delete(token: token)
            #expect(SecItemCopyMatching(legacy as CFDictionary, nil) == errSecItemNotFound)
            var currentQuery = legacy
            currentQuery[kSecAttrService as String] = RefStore.service
            #expect(SecItemCopyMatching(currentQuery as CFDictionary, nil) == errSecItemNotFound)
        }

        var originalQuery = legacy
        originalQuery[kSecReturnAttributes as String] = true
        var original: CFTypeRef?
        try #require(SecItemCopyMatching(originalQuery as CFDictionary, &original) == errSecSuccess)
        let created = (original as? [String: Any])?[kSecAttrCreationDate as String] as? Date

        let renamed = try RefStore.rename(token: token, label: "migration-test")
        #expect(renamed.createdAt == created)
        #expect(renamed.lifetime == 3600)
        #expect(renamed.isGuarded)
        #expect(SecItemCopyMatching(legacy as CFDictionary, nil) == errSecItemNotFound)

        var current = originalQuery
        current[kSecAttrService as String] = RefStore.service
        current[kSecReturnData as String] = true
        var result: CFTypeRef?
        try #require(SecItemCopyMatching(current as CFDictionary, &result) == errSecSuccess)
        let stored = try #require(result as? [String: Any])
        #expect(stored[kSecValueData as String] as? Data == payload)
        #expect(stored[kSecAttrGeneric as String] as? Data == metadata)
        #expect(stored[kSecAttrLabel as String] as? String == "Keymole migration-test")
    }
}
