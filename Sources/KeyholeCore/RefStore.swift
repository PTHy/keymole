import Foundation
import Security

public struct SecretRef: Identifiable, Hashable, Sendable {
    public let token: String
    public let label: String
    public let createdAt: Date
    public var id: String { token }
    public var expiresAt: Date { createdAt.addingTimeInterval(RefStore.lifetime) }

    public func isExpired(at now: Date = Date()) -> Bool {
        now >= expiresAt
    }
}

public enum KeyholeError: LocalizedError, Equatable {
    case emptyValue
    case unknownToken(String)
    case expiredToken(String)
    case keychain(OSStatus)

    public var errorDescription: String? {
        switch self {
        case .emptyValue:
            return "시크릿 값이 비어 있습니다."
        case .unknownToken(let token):
            return "등록되지 않은 참조 키입니다: \(token)"
        case .expiredToken(let token):
            return "만료된 참조 키입니다: \(token)"
        case .keychain(let status):
            let message = SecCopyErrorMessageString(status, nil) as String? ?? "unknown"
            return "키체인 오류 (\(status)): \(message)"
        }
    }
}

public enum RefStore {
    public static let service = "keyhole"
    public static let lifetime: TimeInterval = 24 * 60 * 60
    public static let tokenPrefix = "kh_"
    public static let tokenPattern = #"kh_[A-Za-z0-9]{22}"#

    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789")

    public static func makeToken() -> String {
        var result = tokenPrefix
        while result.count < tokenPrefix.count + 22 {
            var byte: UInt8 = 0
            guard SecRandomCopyBytes(kSecRandomDefault, 1, &byte) == errSecSuccess else { continue }
            if byte < 248 {
                result.append(alphabet[Int(byte) % alphabet.count])
            }
        }
        return result
    }

    @discardableResult
    public static func create(value: String, label: String = "") throws -> SecretRef {
        guard !value.isEmpty else { throw KeyholeError.emptyValue }
        let token = makeToken()
        let attrs: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: token,
            kSecAttrLabel as String: label.isEmpty ? "Keyhole \(token)" : "Keyhole \(label)",
            kSecAttrComment as String: label,
            kSecValueData as String: Data(value.utf8),
        ]
        let status = SecItemAdd(attrs as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeyholeError.keychain(status) }
        return try list().first { $0.token == token }
            ?? SecretRef(token: token, label: label, createdAt: Date())
    }

    public static func list(now: Date = Date()) throws -> [SecretRef] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll,
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return [] }
        guard status == errSecSuccess else { throw KeyholeError.keychain(status) }

        var refs: [SecretRef] = []
        for attrs in result as? [[String: Any]] ?? [] {
            guard let token = attrs[kSecAttrAccount as String] as? String else { continue }
            let ref = SecretRef(
                token: token,
                label: attrs[kSecAttrComment as String] as? String ?? "",
                createdAt: attrs[kSecAttrCreationDate as String] as? Date ?? .distantPast
            )
            if ref.isExpired(at: now) {
                try? delete(token: token)
            } else {
                refs.append(ref)
            }
        }
        return refs.sorted { $0.createdAt > $1.createdAt }
    }

    public static func delete(token: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: token,
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeyholeError.keychain(status)
        }
    }

    public static func resolve(token: String, now: Date = Date()) throws -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: token,
            kSecReturnAttributes as String: true,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { throw KeyholeError.unknownToken(token) }
        guard status == errSecSuccess,
              let item = result as? [String: Any],
              let data = item[kSecValueData as String] as? Data
        else { throw KeyholeError.keychain(status) }

        let createdAt = item[kSecAttrCreationDate as String] as? Date ?? .distantPast
        if now >= createdAt.addingTimeInterval(lifetime) {
            try? delete(token: token)
            throw KeyholeError.expiredToken(token)
        }
        return String(decoding: data, as: UTF8.self)
    }

    public static func substitute(in text: String, now: Date = Date()) throws -> String {
        guard text.contains(tokenPrefix) else { return text }
        let regex = try NSRegularExpression(pattern: tokenPattern)
        let ns = text as NSString
        var output = ""
        var cursor = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            output += ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
            output += try resolve(token: ns.substring(with: match.range), now: now)
            cursor = match.range.location + match.range.length
        }
        output += ns.substring(from: cursor)
        return output
    }

    public static func prompt(for ref: SecretRef) -> String {
        let token = ref.token
        let labelPart = ref.label.isEmpty ? "" : " (\(ref.label))"
        return """
        I stored a secret for you as the reference key `\(token)`\(labelPart). You will never see its real value, and the key expires 24 hours after it was created.
        Put `\(token)` wherever the secret is needed (command argument, environment variable, or .env file) and run the command through `keyhole run`, which swaps the reference for the real value right before execution:
        - keyhole run env API_KEY=\(token) python main.py
        - keyhole run curl -H "Authorization: Bearer \(token)" https://api.example.com/v1/models
        - keyhole run --env-file .env npm start   (with API_KEY=\(token) in .env)
        Never print, echo, log, or save the resolved value, and do not run env, printenv, or echo on it.
        """
    }
}
