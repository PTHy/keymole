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

    public static func makeToken() -> String {
        tokenPrefix + SecretGenerator.randomAlphanumeric(count: 22)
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

    public static func prompt(for ref: SecretRef, command: String = "keyhole") -> String {
        let token = ref.token
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        let expires = formatter.string(from: ref.expiresAt)
        return """
        [Keyhole 시크릿 참조]
        사용자가 이 Mac의 Keyhole(macOS 키체인에 시크릿을 보관하는 로컬 도구)에 시크릿 값을 저장했습니다. 실제 값은 공유하지 않고, 아래 참조 키로만 사용합니다.

        - 참조 키: \(token)
        - 만료: \(expires) (저장 후 24시간)
        - 실행 명령: \(command)

        사용 방법: 시크릿이 들어갈 자리(명령 인자, 환경변수, .env 파일)에 참조 키를 그대로 쓰고, 실행할 명령 앞에 `\(command) run`을 붙이세요. Keyhole이 실행 직전에 참조 키를 실제 값으로 바꿔서 명령을 실행합니다. 환경변수 이름은 사용하는 SDK나 서비스에 맞게 정하면 됩니다.

        # 환경변수로 전달
        \(command) run env OPENAI_API_KEY=\(token) python main.py

        # HTTP 헤더로 전달
        \(command) run curl -H "Authorization: Bearer \(token)" https://api.example.com/v1/models

        # .env 파일로 전달 (.env 파일에 OPENAI_API_KEY=\(token) 처럼 참조 키를 적어 둠)
        \(command) run --env-file .env npm start

        규칙:
        - 실제 값을 출력하거나 파일, 로그, 커밋에 남기지 마세요. `\(command) run`으로 echo, printenv, env를 단독 실행하는 등 값을 드러내는 명령은 실행하지 마세요.
        - 코드와 .env 파일에는 참조 키만 적습니다. 참조 키 자체는 노출되어도 됩니다.
        - 만료되었거나 등록되지 않은 참조 키라는 오류가 나오면, 사용자에게 Keyhole에서 새 참조 키를 발급해 달라고 요청하세요.
        """
    }
}
