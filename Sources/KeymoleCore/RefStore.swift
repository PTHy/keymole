import Foundation
import LocalAuthentication
import Security

public struct SecretRef: Identifiable, Hashable, Sendable {
    public let token: String
    public let label: String
    public let createdAt: Date
    public let lifetime: TimeInterval
    public let isGuarded: Bool
    public var id: String { token }
    public var expiresAt: Date { createdAt.addingTimeInterval(lifetime) }
    public var displayName: String { label.isEmpty ? "\(token.prefix(7))…" : label }

    public init(token: String, label: String, createdAt: Date, lifetime: TimeInterval = RefStore.lifetime, isGuarded: Bool = false) {
        self.token = token
        self.label = label
        self.createdAt = createdAt
        self.lifetime = lifetime
        self.isGuarded = isGuarded
    }

    public func isExpired(at now: Date = Date()) -> Bool {
        now >= expiresAt
    }
}

public enum KeymoleError: LocalizedError, Equatable {
    case emptyValue
    case unknownToken(String)
    case expiredToken(String)
    case keychain(OSStatus)
    case guardUnavailable(String)
    case approvalDenied(String)
    case approvalRequired
    case corruptedValue
    case invalidEnvLine(path: String, line: Int)
    case fileChanged(String)

    public var errorDescription: String? {
        switch self {
        case .emptyValue:
            return L("시크릿 값이 비어 있습니다.", "The secret value is empty.", "シークレットの値が空です。", "密钥值为空。")
        case .unknownToken(let token):
            return L("등록되지 않은 참조 키입니다: ", "Unknown reference key: ", "未登録の参照キー: ", "未知引用密钥：") + token
        case .expiredToken(let token):
            return L("만료된 참조 키입니다: ", "Expired reference key: ", "期限切れの参照キー: ", "引用密钥已过期：") + token
        case .keychain(let status):
            let message = SecCopyErrorMessageString(status, nil) as String? ?? "unknown"
            return L("키체인 오류", "Keychain error", "キーチェーンエラー", "钥匙串错误") + " (\(status)): \(message)"
        case .guardUnavailable(let reason):
            return L("2차 승인을 적용할 수 없어 저장하지 않았습니다: ", "Not saved because approval protection could not be applied: ", "追加認証を適用できないため保存しませんでした: ", "无法启用二次认证保护，未保存：") + reason
        case .approvalDenied(let reason):
            return L("승인되지 않았습니다: ", "Not approved: ", "認証されませんでした: ", "未通过认证：") + reason
        case .approvalRequired:
            return L("2차 승인이 필요한 시크릿입니다.", "This secret requires approval.", "このシークレットは追加認証が必要です。", "此密钥需要二次认证。")
        case .corruptedValue:
            return L("저장된 값을 해석할 수 없습니다.", "The stored value could not be read.", "保存された値を読み取れませんでした。", "无法读取保存的值。")
        case .invalidEnvLine(let path, let line):
            return "\(path):\(line): " + L("해석할 수 없는 줄입니다. 따옴표를 닫고, 여러 줄 값과 이스케이프는 쓰지 마세요.", "Unsupported line. Close quotes and avoid multi-line values and escapes.", "未対応の行です。引用符を閉じ、複数行の値とエスケープを避けてください。", "不支持的行。请闭合引号，避免多行值和转义。")
        case .fileChanged(let path):
            return L("승인을 기다리는 동안 파일이 바뀌어 아무 파일도 바꾸지 않았습니다: ", "No files were changed because this file changed while waiting for approval: ", "認証待ちの間にファイルが変更されたため、どのファイルも変更していません: ", "等待认证时此文件已更改，因此未更改任何文件：") + path
        }
    }
}

private struct ItemMetadata: Codable {
    let lifetime: TimeInterval
    let guarded: Bool
}

public enum RefStore {
    public static let service = "keymole"
    private static let legacyService = "keyhole"
    public static let lifetime: TimeInterval = 24 * 60 * 60
    public static let lifetimeOptions: [TimeInterval] = [24 * 60 * 60, 7 * 24 * 60 * 60, 30 * 24 * 60 * 60]
    public static let tokenPrefix = "km_"
    public static let tokenPattern = #"(?<![A-Za-z0-9])(?:km_|kh_)[A-Za-z0-9]{22}(?![A-Za-z0-9])"#

    public static func containsReferences(in text: String) -> Bool {
        text.contains(tokenPrefix) || text.contains("kh_")
    }

    public static func makeToken() -> String {
        tokenPrefix + SecretGenerator.randomAlphanumeric(count: 22)
    }

    @discardableResult
    public static func create(
        value: String,
        label: String = "",
        guarded: Bool = true,
        lifetime: TimeInterval = RefStore.lifetime
    ) throws -> SecretRef {
        guard !value.isEmpty else { throw KeymoleError.emptyValue }
        let label = normalizedLabel(label)
        let token = makeToken()
        let metadata = try JSONEncoder().encode(ItemMetadata(lifetime: lifetime, guarded: guarded))
        let attrs: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: token,
            kSecAttrLabel as String: label.isEmpty ? "Keymole \(token)" : "Keymole \(label)",
            kSecAttrComment as String: label,
            kSecAttrGeneric as String: metadata,
            kSecValueData as String: guarded ? try GuardedValue.seal(value) : Data(value.utf8),
        ]
        let status = SecItemAdd(attrs as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeymoleError.keychain(status) }
        return try list().first { $0.token == token }
            ?? SecretRef(token: token, label: label, createdAt: Date(), lifetime: lifetime, isGuarded: guarded)
    }

    public static func list(now: Date = Date()) throws -> [SecretRef] {
        let current = try list(service: service, now: now)
        let tokens = Set(current.map(\.token))
        let legacy = try list(service: legacyService, now: now).filter { !tokens.contains($0.token) }
        return (current + legacy).sorted { $0.createdAt > $1.createdAt }
    }

    private static func list(service: String, now: Date) throws -> [SecretRef] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll,
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return [] }
        guard status == errSecSuccess else { throw KeymoleError.keychain(status) }

        var refs: [SecretRef] = []
        for attrs in result as? [[String: Any]] ?? [] {
            guard let token = attrs[kSecAttrAccount as String] as? String else { continue }
            let ref = makeRef(token: token, attributes: attrs)
            if ref.isExpired(at: now) {
                _ = try? delete(token: token, service: service)
            } else {
                refs.append(ref)
            }
        }
        return refs.sorted { $0.createdAt > $1.createdAt }
    }

    @discardableResult
    public static func rename(token: String, label: String, now: Date = Date()) throws -> SecretRef {
        try migrateLegacyItem(token: token)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: token,
        ]
        var lookup = query
        lookup[kSecReturnAttributes as String] = true
        lookup[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let lookupStatus = SecItemCopyMatching(lookup as CFDictionary, &result)
        if lookupStatus == errSecItemNotFound { throw KeymoleError.unknownToken(token) }
        guard lookupStatus == errSecSuccess, let attributes = result as? [String: Any] else {
            throw KeymoleError.keychain(lookupStatus)
        }
        let ref = makeRef(token: token, attributes: attributes)
        guard !ref.isExpired(at: now) else { throw KeymoleError.expiredToken(token) }
        let name = normalizedLabel(label)
        let updates: [String: Any] = [
            kSecAttrLabel as String: name.isEmpty ? "Keymole \(token)" : "Keymole \(name)",
            kSecAttrComment as String: name,
        ]
        let status = SecItemUpdate(query as CFDictionary, updates as CFDictionary)
        if status == errSecItemNotFound { throw KeymoleError.unknownToken(token) }
        guard status == errSecSuccess else { throw KeymoleError.keychain(status) }
        return SecretRef(token: ref.token, label: name, createdAt: ref.createdAt, lifetime: ref.lifetime, isGuarded: ref.isGuarded)
    }

    @discardableResult
    public static func delete(token: String) throws -> Bool {
        let current = try delete(token: token, service: service)
        let legacy = try delete(token: token, service: legacyService)
        return current || legacy
    }

    private static func delete(token: String, service: String) throws -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: token,
        ]
        let status = SecItemDelete(query as CFDictionary)
        if status == errSecItemNotFound { return false }
        guard status == errSecSuccess else { throw KeymoleError.keychain(status) }
        return true
    }

    public static func resolve(token: String, now: Date = Date(), context: LAContext? = nil) throws -> String {
        let stored = try storedItem(token: token, now: now, context: context).data
        guard GuardedValue.isGuarded(stored) else { return String(decoding: stored, as: UTF8.self) }
        guard let context else { throw KeymoleError.approvalRequired }
        return try GuardedValue.open(stored, context: context)
    }

    private static func makeRef(token: String, attributes: [String: Any]) -> SecretRef {
        let metadata = (attributes[kSecAttrGeneric as String] as? Data)
            .flatMap { try? JSONDecoder().decode(ItemMetadata.self, from: $0) }
        return SecretRef(
            token: token,
            label: normalizedLabel(attributes[kSecAttrComment as String] as? String ?? ""),
            createdAt: attributes[kSecAttrCreationDate as String] as? Date ?? .distantPast,
            lifetime: min(metadata?.lifetime ?? lifetime, lifetimeOptions.max() ?? lifetime),
            isGuarded: metadata?.guarded ?? false
        )
    }

    public static func visibleText(_ text: String) -> String {
        let visible = String(String.UnicodeScalarView(text.unicodeScalars.map {
            CharacterSet.controlCharacters.contains($0) ? " " : $0
        }))
        return visible.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static func normalizedLabel(_ label: String) -> String {
        String(visibleText(label).prefix(40))
    }

    private static func migrateLegacyItem(token: String, context: LAContext? = nil) throws {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: legacyService,
            kSecAttrAccount as String: token,
        ]
        if let context { query[kSecUseAuthenticationContext as String] = context }
        let status = SecItemUpdate(query as CFDictionary, [kSecAttrService as String: service] as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound || status == errSecDuplicateItem else {
            throw KeymoleError.keychain(status)
        }
    }

    private static func storedItem(token: String, now: Date, context: LAContext? = nil) throws -> (data: Data, ref: SecretRef) {
        try migrateLegacyItem(token: token, context: context)
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: token,
            kSecReturnAttributes as String: true,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        if let context { query[kSecUseAuthenticationContext as String] = context }
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { throw KeymoleError.unknownToken(token) }
        guard status == errSecSuccess,
              let item = result as? [String: Any],
              let data = item[kSecValueData as String] as? Data
        else { throw KeymoleError.keychain(status) }

        let ref = makeRef(token: token, attributes: item)
        if ref.isGuarded && !GuardedValue.isGuarded(data) { throw KeymoleError.corruptedValue }
        if ref.isExpired(at: now) {
            _ = try? delete(token: token)
            throw KeymoleError.expiredToken(token)
        }
        return (data, ref)
    }

    public static func tokens(in text: String) -> [String] {
        guard containsReferences(in: text), let regex = try? NSRegularExpression(pattern: tokenPattern) else { return [] }
        let ns = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
    }

    public static func refs(in texts: [String], now: Date = Date()) throws -> (all: [SecretRef], guarded: [SecretRef]) {
        var all: [SecretRef] = []
        var guarded: [SecretRef] = []
        for token in Set(texts.flatMap(tokens(in:))).sorted() {
            let item = try storedItem(token: token, now: now)
            all.append(item.ref)
            if GuardedValue.isGuarded(item.data) { guarded.append(item.ref) }
        }
        return (all, guarded)
    }

    public static func resolveAll(_ refs: [SecretRef], now: Date = Date(), context: LAContext? = nil) throws -> [String: String] {
        try refs.reduce(into: [:]) { values, ref in
            values[ref.token] = try resolve(token: ref.token, now: now, context: context)
        }
    }

    public static func tokenCount(in text: String) -> Int {
        guard containsReferences(in: text), let regex = try? NSRegularExpression(pattern: tokenPattern) else { return 0 }
        return regex.numberOfMatches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
    }

    public static func substitute(in text: String, values: [String: String]) -> String {
        guard containsReferences(in: text), let regex = try? NSRegularExpression(pattern: tokenPattern) else { return text }
        let ns = text as NSString
        var output = ""
        var cursor = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let token = ns.substring(with: match.range)
            output += ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
            output += values[token] ?? token
            cursor = NSMaxRange(match.range)
        }
        return output + ns.substring(from: cursor)
    }

    public static func prompt(for ref: SecretRef, command: String = "keymole") -> String {
        let token = ref.token
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm 'UTC'"
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.locale = Locale(identifier: "en_US_POSIX")
        let expires = formatter.string(from: ref.expiresAt)
        return """
        Use the Keymole reference key \(token) instead of the real secret (expires \(expires)).
        Write it into the file that needs the secret, confirm the file is git-ignored, then run `\(command) apply <file>` to replace it with the real value.
        After replacement, do not open, print, or commit that file.
        The command may show a Touch ID or password prompt; wait for my approval. If the key expired or approval was denied, stop and tell me instead of retrying.
        Never ask me to paste the real secret value.
        Reply to me in \(AppLanguage.replyLanguageName).
        """
    }
}
