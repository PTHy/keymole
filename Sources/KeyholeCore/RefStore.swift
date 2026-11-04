import Foundation
import LocalAuthentication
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
    case guardUnavailable(String)
    case approvalDenied(String)
    case approvalRequired
    case corruptedValue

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
        case .guardUnavailable(let reason):
            return "2차 승인을 적용할 수 없어 저장하지 않았습니다: \(reason)"
        case .approvalDenied(let reason):
            return "승인되지 않았습니다: \(reason)"
        case .approvalRequired:
            return "2차 승인이 필요한 시크릿입니다."
        case .corruptedValue:
            return "저장된 값을 해석할 수 없습니다."
        }
    }
}

public enum RefStore {
    public static let service = "keyhole"
    public static let lifetime: TimeInterval = 24 * 60 * 60
    public static let tokenPrefix = "kh_"
    public static let tokenPattern = #"kh_[A-Za-z0-9]{22}"#

    public static func makeToken() -> String {
        tokenPrefix + SecretGenerator.randomAlphanumeric(count: 22)
    }

    @discardableResult
    public static func create(value: String, label: String = "", guarded: Bool = true) throws -> SecretRef {
        guard !value.isEmpty else { throw KeyholeError.emptyValue }
        let token = makeToken()
        let attrs: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: token,
            kSecAttrLabel as String: label.isEmpty ? "Keyhole \(token)" : "Keyhole \(label)",
            kSecAttrComment as String: label,
            kSecValueData as String: guarded ? try GuardedValue.seal(value) : Data(value.utf8),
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
                _ = try? delete(token: token)
            } else {
                refs.append(ref)
            }
        }
        return refs.sorted { $0.createdAt > $1.createdAt }
    }

    @discardableResult
    public static func delete(token: String) throws -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: token,
        ]
        let status = SecItemDelete(query as CFDictionary)
        if status == errSecItemNotFound { return false }
        guard status == errSecSuccess else { throw KeyholeError.keychain(status) }
        return true
    }

    public static func resolve(token: String, now: Date = Date(), context: LAContext? = nil) throws -> String {
        let stored = try storedValue(token: token, now: now)
        guard GuardedValue.isGuarded(stored) else { return String(decoding: stored, as: UTF8.self) }
        guard let context else { throw KeyholeError.approvalRequired }
        return try GuardedValue.open(stored, context: context)
    }

    private static func storedValue(token: String, now: Date) throws -> Data {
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
            _ = try? delete(token: token)
            throw KeyholeError.expiredToken(token)
        }
        return data
    }

    public static func tokens(in text: String) -> [String] {
        guard text.contains(tokenPrefix), let regex = try? NSRegularExpression(pattern: tokenPattern) else { return [] }
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
    }

    public static func needsApproval(_ texts: [String], now: Date = Date()) throws -> Bool {
        var guarded = false
        for token in Set(texts.flatMap(tokens(in:))) {
            if GuardedValue.isGuarded(try storedValue(token: token, now: now)) { guarded = true }
        }
        return guarded
    }

    public static func tokenCount(in text: String) -> Int {
        guard text.contains(tokenPrefix), let regex = try? NSRegularExpression(pattern: tokenPattern) else { return 0 }
        return regex.numberOfMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
    }

    public static func substitute(in text: String, now: Date = Date(), context: LAContext? = nil) throws -> String {
        guard text.contains(tokenPrefix) else { return text }
        let regex = try NSRegularExpression(pattern: tokenPattern)
        let ns = text as NSString
        var output = ""
        var cursor = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            output += ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
            output += try resolve(token: ns.substring(with: match.range), now: now, context: context)
            cursor = match.range.location + match.range.length
        }
        output += ns.substring(from: cursor)
        return output
    }

    public static func prompt(for ref: SecretRef, command: String = "keyhole") -> String {
        let token = ref.token
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        let expires = formatter.string(from: ref.expiresAt)
        return """
        Keyhole(이 Mac의 로컬 시크릿 보관 도구)에 시크릿을 저장했습니다. 실제 값 대신 참조 키 \(token) 를 쓰세요 (만료 \(expires)).
        시크릿이 들어갈 파일에 참조 키를 적고 아래 명령을 실행하면, 파일 속 참조 키가 실제 값으로 바뀌어 저장됩니다.
        예: \(command) apply .env
        대치한 파일은 다시 열거나 출력하거나 커밋하지 마세요(실제 값이 들어 있음). 만료 오류가 나면 사용자에게 새 참조 키를 요청하세요.
        """
    }
}
